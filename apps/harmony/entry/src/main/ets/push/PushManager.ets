// Huawei Push Kit token registration, HUKS-sealed X25519 Notice keypair management,
// @kit.CryptoArchitectureKit NoticeCryptoProvider implementation (RFC 9180 HPKE),
// @kit.NotificationKit slot, badge, avatar, quick-reply & retraction management,
// and @kit.BackgroundTasksKit suspend delay.

import { DEBUG } from '../../../../build/default/generated/profile/default/BuildProfile';
import { fileIo as fs } from '@kit.CoreFileKit';
import { common, Want, wantAgent } from '@kit.AbilityKit';
import { backgroundTaskManager } from '@kit.BackgroundTasksKit';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { image } from '@kit.ImageKit';
import { resourceManager } from '@kit.LocalizationKit';
import { notificationManager } from '@kit.NotificationKit';
import { pushService } from '@kit.PushKit';
import {
  applyNoticeToBadgeItems,
  badgeItemForDelivery,
  badgeItemsFromWorld,
  buildNotificationWantParams,
  decryptAndFormatSealedNotice,
  extractSealedNoticeFromPushPayload,
  FormattedNoticeContent,
  HermeshEngine,
  isNoticeDeliverySettled,
  L,
  MachineDto,
  NoticeCryptoProvider,
  NoticeDeliveryRecord,
  noticeDeliveryRecordFromFormatted,
  notifyIdForThread,
  PairingDto,
  relayNotices,
  SessionCardDto,
} from '../gen/hermesh_sdk';
import {
  huksUnwrapSecret,
  huksWrapSecret,
  readBinaryFile,
  writeBinaryFileAtomic,
} from '../security/HuksSigner';

// RFC 8410 ASN.1 DER prefixes for X25519 32-byte raw keys
const X25519_PKCS8_PREFIX: Uint8Array = new Uint8Array([
  0x30, 0x2e, 0x02, 0x01, 0x00, 0x30, 0x05, 0x06,
  0x03, 0x2b, 0x65, 0x6e, 0x04, 0x22, 0x04, 0x20,
]);
const X25519_SPKI_PREFIX: Uint8Array = new Uint8Array([
  0x30, 0x2a, 0x30, 0x05, 0x06, 0x03, 0x2b, 0x65,
  0x6e, 0x03, 0x21, 0x00,
]);

function concatTwo(a: Uint8Array, b: Uint8Array): Uint8Array {
  const out = new Uint8Array(a.length + b.length);
  out.set(a, 0);
  out.set(b, a.length);
  return out;
}

export class HarmonyNoticeCrypto implements NoticeCryptoProvider {
  async x25519PublicFromPrivate(priv32: Uint8Array): Promise<Uint8Array> {
    if (priv32.length === 64) {
      return priv32.slice(32, 64);
    }
    const gen = cryptoFramework.createAsyKeyGenerator('X25519');
    const pkcs8 = concatTwo(X25519_PKCS8_PREFIX, priv32);
    const pair = await gen.convertKey(null, { data: pkcs8 });
    const spki = pair.pubKey.getEncoded();
    return new Uint8Array(spki.data.slice(spki.data.length - 32));
  }

  async x25519Dh(priv32: Uint8Array, peerPub32: Uint8Array): Promise<Uint8Array> {
    const rawPriv = priv32.length === 64 ? priv32.slice(0, 32) : priv32;
    const gen = cryptoFramework.createAsyKeyGenerator('X25519');
    const pkcs8 = concatTwo(X25519_PKCS8_PREFIX, rawPriv);
    const spki = concatTwo(X25519_SPKI_PREFIX, peerPub32);
    const privPair = await gen.convertKey(null, { data: pkcs8 });
    const pubPair = await gen.convertKey({ data: spki }, null);
    const ka = cryptoFramework.createKeyAgreement('X25519');
    const secret = await ka.generateSecret(privPair.priKey, pubPair.pubKey);
    return new Uint8Array(secret.data);
  }

  async aes128GcmOpen(key16: Uint8Array, nonce12: Uint8Array, ciphertextAndTag: Uint8Array): Promise<Uint8Array> {
    if (ciphertextAndTag.length < 16) {
      throw new Error('ciphertext shorter than GCM tag');
    }
    const ct = ciphertextAndTag.slice(0, ciphertextAndTag.length - 16);
    const tag = ciphertextAndTag.slice(ciphertextAndTag.length - 16);
    const symGen = cryptoFramework.createSymKeyGenerator('AES128');
    const symKey = await symGen.convertKey({ data: key16 });
    const gcmParams: cryptoFramework.GcmParamsSpec = {
      iv: { data: nonce12 },
      aad: { data: new Uint8Array(0) },
      authTag: { data: tag },
      algName: 'GcmParamsSpec',
    };
    const cipher = cryptoFramework.createCipher('AES128|GCM|NoPadding');
    await cipher.init(cryptoFramework.CryptoMode.DECRYPT_MODE, symKey, gcmParams);
    const plainBlob = await cipher.doFinal({ data: ct });
    return new Uint8Array(plainBlob.data);
  }
}

class PreloadedPubNoticeCrypto extends HarmonyNoticeCrypto implements NoticeCryptoProvider {
  private readonly pubKey32: Uint8Array;

  constructor(pubKey32: Uint8Array) {
    super();
    this.pubKey32 = pubKey32;
  }

  override async x25519PublicFromPrivate(_priv32: Uint8Array): Promise<Uint8Array> {
    return this.pubKey32;
  }
}

export interface NoticeKeyBundle {
  priv32: Uint8Array;
  pub32: Uint8Array;
}

export async function ensureNoticeKeyPair(el2FilesDir: string): Promise<NoticeKeyBundle> {
  const path = `${el2FilesDir}/notice-key.bin`;
  const existing = readBinaryFile(path);
  if (existing !== null) {
    const raw64 = await huksUnwrapSecret(existing);
    if (raw64.length === 64) {
      return {
        priv32: raw64.slice(0, 32),
        pub32: raw64.slice(32, 64),
      };
    }
  }
  const gen = cryptoFramework.createAsyKeyGenerator('X25519');
  const pair = await gen.generateKeyPair();
  const priDer = pair.priKey.getEncoded().data;
  const pubDer = pair.pubKey.getEncoded().data;
  const priv32 = new Uint8Array(priDer.slice(priDer.length - 32));
  const pub32 = new Uint8Array(pubDer.slice(pubDer.length - 32));
  const combined = concatTwo(priv32, pub32);
  const wrapped = await huksWrapSecret(combined);
  writeBinaryFileAtomic(path, wrapped);
  return { priv32, pub32 };
}

/** Loads the HUKS-wrapped X25519 notice keypair from EL2 storage for RemoteNotificationExtAbility. */
export async function loadNoticeKeyForExtension(el2FilesDir: string): Promise<NoticeKeyBundle | null> {
  const path = `${el2FilesDir}/notice-key.bin`;
  const existing = readBinaryFile(path);
  if (existing === null) {
    return null;
  }
  const raw64 = await huksUnwrapSecret(existing);
  if (raw64.length !== 64) {
    return null;
  }
  return {
    priv32: raw64.slice(0, 32),
    pub32: raw64.slice(32, 64),
  };
}

// --- Shared EL2 State: Her Environment Count & Desktop Badge Items ---

const HER_ENVIRONMENTS_FILE = 'her-environments.txt';
const BADGE_ITEMS_FILE = 'badge-items.txt';

function writeTextFileSync(path: string, text: string): void {
  try {
    const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
    try {
      fs.writeSync(file.fd, text);
    } finally {
      fs.closeSync(file);
    }
  } catch {
    // Best-effort EL2 persistence
  }
}

export function readHerEnvironmentsCount(el2Dir: string): number {
  if (el2Dir.length === 0) return 1;
  try {
    const raw = fs.readTextSync(`${el2Dir}/${HER_ENVIRONMENTS_FILE}`).trim();
    const parsed = Number.parseInt(raw, 10);
    return Number.isFinite(parsed) && parsed >= 0 ? parsed : 1;
  } catch {
    return 1;
  }
}

export function writeHerEnvironmentsCount(el2Dir: string, count: number): void {
  if (el2Dir.length === 0) return;
  const normalized = count >= 0 ? Math.trunc(count) : 0;
  if (readHerEnvironmentsCount(el2Dir) === normalized) return;
  writeTextFileSync(`${el2Dir}/${HER_ENVIRONMENTS_FILE}`, String(normalized));
}

export function readBadgeItems(el2Dir: string): string[] {
  if (el2Dir.length === 0) return [];
  try {
    const raw = fs.readTextSync(`${el2Dir}/${BADGE_ITEMS_FILE}`);
    const lines = raw.split('\n');
    const out: string[] = [];
    for (let i = 0; i < lines.length; i++) {
      const trimmed = lines[i].trim();
      if (trimmed.length > 0 && !out.includes(trimmed)) {
        out.push(trimmed);
      }
    }
    return out.sort();
  } catch {
    return [];
  }
}

export function writeBadgeItems(el2Dir: string, items: string[]): void {
  if (el2Dir.length === 0) return;
  const sorted = items.filter((x: string) => x.length > 0).sort();
  const path = `${el2Dir}/${BADGE_ITEMS_FILE}`;
  if (sorted.length === 0) {
    try {
      fs.unlinkSync(path);
    } catch {
      // File may not exist
    }
    return;
  }
  writeTextFileSync(path, sorted.join('\n'));
}

let lastSyncedBadgeKey: string = '__unset__';

export async function applyDesktopBadgeCount(count: number): Promise<void> {
  const safeCount = count > 0 ? Math.min(99, Math.trunc(count)) : 0;
  try {
    await notificationManager.setBadgeNumber(safeCount);
  } catch {
    // Badge API may fail if notification permission is disabled
  }
}

export function syncDesktopBadge(
  el2Dir: string,
  sessions: SessionCardDto[],
  pairings: PairingDto[],
  machines: MachineDto[],
  force: boolean = false
): void {
  const items = badgeItemsFromWorld(sessions, pairings, machines);
  const key = items.join('\n');
  if (!force && key === lastSyncedBadgeKey) {
    return;
  }
  lastSyncedBadgeKey = key;
  writeBadgeItems(el2Dir, items);
  void applyDesktopBadgeCount(items.length);
}

export function resolveBadgeItemInStore(el2Dir: string, itemKey: string): void {
  if (itemKey.length === 0) return;
  const current = readBadgeItems(el2Dir);
  const next = current.filter((x: string) => x !== itemKey);
  if (next.length === current.length) return;
  lastSyncedBadgeKey = next.join('\n');
  writeBadgeItems(el2Dir, next);
  void applyDesktopBadgeCount(next.length);
}

export function clearDesktopBadge(el2Dir: string): void {
  lastSyncedBadgeKey = '';
  writeBadgeItems(el2Dir, []);
  void applyDesktopBadgeCount(0);
}

export function noteNoticeInBadgeStore(el2Dir: string, notice: FormattedNoticeContent): number {
  const current = readBadgeItems(el2Dir);
  const next = applyNoticeToBadgeItems(
    current,
    notice.kind,
    notice.info['session'] ?? '',
    notice.info['her'] ?? notice.info['machine'] ?? '',
    notice.info['pairing'] ?? ''
  );
  lastSyncedBadgeKey = next.join('\n');
  writeBadgeItems(el2Dir, next);
  return next.length;
}

// --- Character Avatar Loading (NoticeAvatars PNG -> PixelMap) ---

export async function loadNoticeAvatarPixelMap(
  resMgr: resourceManager.ResourceManager | null | undefined,
  avatarName: string
): Promise<image.PixelMap | undefined> {
  if (!resMgr || avatarName.length === 0) return undefined;
  try {
    const rawBytes = await resMgr.getRawFileContent(`notice_avatars/${avatarName}.png`);
    const ab = rawBytes.buffer.slice(rawBytes.byteOffset, rawBytes.byteOffset + rawBytes.byteLength);
    const imgSrc = image.createImageSource(ab);
    try {
      const opts: image.DecodingOptions = {
        desiredSize: { width: 96, height: 96 },
      };
      return await imgSrc.createPixelMap(opts);
    } finally {
      await imgSrc.release();
    }
  } catch {
    return undefined;
  }
}

export function toWantAgentParameters(strParams: Record<string, string>): Record<string, Object> {
  const out: Record<string, Object> = {};
  const keys = Object.keys(strParams);
  for (let i = 0; i < keys.length; i++) {
    const k = keys[i];
    out[k] = strParams[k];
  }
  return out;
}

// --- Structured Delivery Records & Retraction ---

let pushSetupInFlight: boolean = false;
let slotsConfigured: boolean = false;
let lastRegisteredToken: string = '';
let lastRegisteredPubHex: string = '';
let registeredAt: number = 0;
let retryRegistration: (() => void) | null = null;
let retryRequestPermission: boolean = false;

export function invalidatePushRegistration(): void {
  lastRegisteredToken = '';
  lastRegisteredPubHex = '';
  registeredAt = 0;
}

function bytesToHexLower(bytes: Uint8Array): string {
  let out = '';
  for (let i = 0; i < bytes.length; i++) {
    out += bytes[i].toString(16).padStart(2, '0');
  }
  return out;
}

function readDeliveryRecord(path: string): NoticeDeliveryRecord | null {
  try {
    const parsed = JSON.parse(fs.readTextSync(path)) as NoticeDeliveryRecord;
    if (typeof parsed.id !== 'number') {
      return null;
    }
    return {
      id: parsed.id,
      thread: typeof parsed.thread === 'string' ? parsed.thread : '',
      seq: typeof parsed.seq === 'number' ? parsed.seq : 0,
      kind: typeof parsed.kind === 'string' ? parsed.kind : '',
      sessionId: typeof parsed.sessionId === 'string' ? parsed.sessionId : '',
      machineId: typeof parsed.machineId === 'string' ? parsed.machineId : '',
      botId: typeof parsed.botId === 'string' ? parsed.botId : '',
      pairingCode: typeof parsed.pairingCode === 'string' ? parsed.pairingCode : '',
      tag: typeof parsed.tag === 'string' ? parsed.tag : '',
    };
  } catch {
    return null;
  }
}

function writeDeliveryRecord(dir: string, record: NoticeDeliveryRecord): void {
  const path = `${dir}/notice-${record.id}`;
  writeTextFileSync(path, JSON.stringify(record));
}

export async function syncRelayNotices(
  dir: string,
  raw: string,
  notice: FormattedNoticeContent | null = null
): Promise<boolean> {
  const notices = relayNotices(raw);
  let retractedAny = false;
  const retractedBadgeKeys: string[] = [];
  for (let i = 0; i < notices.length; i++) {
    const n = notices[i];
    const path = `${dir}/notice-${n.id}`;
    const prev = readDeliveryRecord(path);
    if (n.retract) {
      if (prev !== null && prev.thread === n.thread && prev.seq <= n.seq) {
        retractedAny = true;
        const bKey = badgeItemForDelivery(prev);
        if (bKey.length > 0) {
          retractedBadgeKeys.push(bKey);
        }
        try {
          await notificationManager.cancel(n.id);
        } catch {
          // Best-effort (RemoteNotificationExtAbility cannot invoke notificationManager)
        }
        try {
          if (readDeliveryRecord(path)?.seq === prev.seq) {
            fs.unlinkSync(path);
          }
        } catch {
          // Ignore unlink race
        }
      }
    } else if (notice !== null && (!prev || prev.seq <= n.seq)) {
      const record = noticeDeliveryRecordFromFormatted(n.id, n.thread, n.seq, notice);
      writeDeliveryRecord(dir, record);
    }
  }
  if (retractedAny && retractedBadgeKeys.length > 0) {
    const remaining = readBadgeItems(dir).filter((item: string) => !retractedBadgeKeys.includes(item));
    lastSyncedBadgeKey = remaining.join('\n');
    writeBadgeItems(dir, remaining);
    void applyDesktopBadgeCount(remaining.length);
  }
  return notices.length > 0 && notices[0].retract;
}

export async function tidyNotifications(
  dir: string,
  sessions: SessionCardDto[],
  machines: MachineDto[] = [],
  pairings: PairingDto[] = []
): Promise<void> {
  try {
    const active = await notificationManager.getActiveNotifications();
    for (let i = 0; i < active.length; i++) {
      const item = active[i];
      if (item.id === undefined) continue;
      const path = `${dir}/notice-${item.id}`;
      const saved = readDeliveryRecord(path);
      const record: NoticeDeliveryRecord = saved ?? {
        id: item.id,
        thread: '',
        seq: 0,
        kind: '',
        sessionId: '',
        machineId: '',
        botId: '',
        pairingCode: '',
        tag: item.groupName ?? '',
      };
      if (isNoticeDeliverySettled(record, sessions, machines, pairings)) {
        try {
          await notificationManager.cancel(item.id, item.label ?? '');
          if (saved !== null && readDeliveryRecord(path)?.seq === saved.seq) {
            fs.unlinkSync(path);
          }
        } catch {
          // Ignore cancel race
        }
      }
    }
  } catch {
    // Ignore if NotificationKit unavailable
  }
  syncDesktopBadge(dir, sessions, pairings, machines, false);
}

export function alertsEnabled(): boolean {
  try {
    return notificationManager.isNotificationEnabledSync();
  } catch {
    return false;
  }
}

export async function decryptPushPayloadNotice(
  el2Dir: string,
  rawPayload: string,
  herEnvironmentsOverride: number = -1
): Promise<FormattedNoticeContent | null> {
  const sealedB64 = extractSealedNoticeFromPushPayload(rawPayload);
  if (sealedB64.length === 0) {
    return null;
  }
  const keyBundle = await loadNoticeKeyForExtension(el2Dir);
  if (keyBundle === null) {
    return null;
  }
  const herEnvs = herEnvironmentsOverride >= 0 ? herEnvironmentsOverride : readHerEnvironmentsCount(el2Dir);
  const crypto = new PreloadedPubNoticeCrypto(keyBundle.pub32);
  return await decryptAndFormatSealedNotice(sealedB64, keyBundle.priv32, crypto, herEnvs);
}

export async function setupNotificationSlotsAndPush(
  ctx: common.UIAbilityContext,
  el2FilesDir: string,
  engine: HermeshEngine,
  owner: string,
  kinds: string[],
  onlyInUse: boolean,
  herEnvironmentCount: number = 1,
  requestPermission: boolean = false
): Promise<void> {
  writeHerEnvironmentsCount(el2FilesDir, herEnvironmentCount);
  if (pushSetupInFlight) {
    retryRequestPermission = retryRequestPermission || requestPermission;
    retryRegistration = () => {
      const askPermission = retryRequestPermission;
      retryRequestPermission = false;
      void setupNotificationSlotsAndPush(
        ctx,
        el2FilesDir,
        engine,
        owner,
        kinds,
        onlyInUse,
        herEnvironmentCount,
        askPermission
      );
    };
    return;
  }
  pushSetupInFlight = true;
  try {
    if (!slotsConfigured) {
      try {
        await notificationManager.addSlot(notificationManager.SlotType.SOCIAL_COMMUNICATION);
        await notificationManager.addSlot(notificationManager.SlotType.SERVICE_INFORMATION);
        slotsConfigured = true;
      } catch {
        // Slot setup is best-effort
      }
    }

    if (requestPermission) {
      try {
        await notificationManager.requestEnableNotification(ctx);
      } catch {
        // Non-fatal on headless emulator or if already answered
      }
    }
    try {
      const enabled = await notificationManager.isNotificationEnabled();
      if (!enabled) {
        return;
      }
    } catch {
      // Best-effort permission probe; never pop OS permission prompt unprompted
      return;
    }

    if (engine.isDemo) {
      return;
    }

    try {
      const keys = await ensureNoticeKeyPair(el2FilesDir);
      const token = await pushService.getToken();
      if (token && token.length > 0) {
        const pubHex =
          owner +
          '|' +
          String(DEBUG) +
          '|' +
          bytesToHexLower(keys.pub32) +
          '|' +
          kinds.join(',') +
          '|' +
          String(onlyInUse);
        if (token === lastRegisteredToken && pubHex === lastRegisteredPubHex && Date.now() - registeredAt < 600000) {
          return;
        }
        await engine.registerHuaweiPush(token, keys.pub32, DEBUG, kinds, onlyInUse);
        registeredAt = Date.now();
        lastRegisteredToken = token;
        lastRegisteredPubHex = pubHex;
      }
    } catch {
      // Huawei Push service unavailable on unsigned / emulator images without HMS login
    }
  } finally {
    pushSetupInFlight = false;
    const retry = retryRegistration;
    retryRegistration = null;
    if (retry) retry();
  }
}

async function createEntryWantAgent(
  bundleName: string,
  params: Record<string, Object>,
  reqCode: number
): Promise<Object> {
  const w: Want = {
    bundleName: bundleName,
    abilityName: 'EntryAbility',
    parameters: params,
  };
  const info: wantAgent.WantAgentInfo = {
    wants: [w],
    actionType: wantAgent.OperationType.START_ABILITY,
    requestCode: reqCode,
    actionFlags: [wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG],
  };
  return await wantAgent.getWantAgent(info);
}

export async function publishNoticeNotification(
  ctx: common.UIAbilityContext,
  el2Dir: string,
  notice: FormattedNoticeContent,
  rawPayload: string = ''
): Promise<void> {
  if (notice.silent) {
    if (notice.threadId.length > 0) {
      await retractNoticeNotification(notice.threadId);
    }
    return;
  }
  const bundleName = ctx.abilityInfo.bundleName;
  const tag = notice.threadId.length > 0 ? notice.threadId : `notice-${Date.now()}`;
  const relayEntries = rawPayload.length > 0 ? relayNotices(rawPayload) : [];
  const relayFirst = relayEntries.length > 0 && !relayEntries[0].retract ? relayEntries[0] : null;
  const id = relayFirst !== null ? relayFirst.id : notifyIdForThread(tag);

  const strParams = buildNotificationWantParams(notice);
  const tapAgent = await createEntryWantAgent(bundleName, toWantAgentParameters(strParams), id);

  const buttons: Array<notificationManager.NotificationActionButton> = [];
  if (notice.kind === 'question') {
    const sessionParam = notice.info['session'] ?? '';
    const questionParam = notice.info['question'] ?? '';
    const itemParam = notice.info['item'] ?? '';
    const addOptionButton = async (optLabel: string, idx: number): Promise<void> => {
      const optParams: Record<string, Object> = {};
      optParams['hermesh_kind'] = 'question';
      optParams['hermesh_session'] = sessionParam;
      optParams['hermesh_question'] = questionParam;
      optParams['hermesh_item'] = itemParam;
      optParams['hermesh_answer'] = optLabel;
      const optAgent = await createEntryWantAgent(bundleName, optParams, id + idx + 1);
      buttons.push({
        title: optLabel,
        wantAgent: optAgent,
      });
    };
    const addReplyButton = async (idx: number): Promise<void> => {
      const replyParams: Record<string, Object> = {};
      replyParams['hermesh_kind'] = 'question';
      replyParams['hermesh_session'] = sessionParam;
      replyParams['hermesh_question'] = questionParam;
      replyParams['hermesh_item'] = itemParam;
      const replyAgent = await createEntryWantAgent(bundleName, replyParams, id + idx + 10);
      buttons.push({
        title: L('Answer…'),
        wantAgent: replyAgent,
        userInput: {
          inputKey: 'hermesh_reply_text',
        },
      });
    };

    // HarmonyOS NotificationRequest supports up to 2 actionButtons on phone.
    if (notice.quickAnswerable && notice.options.length > 0) {
      if (notice.options.length === 2) {
        if (notice.options[0].length > 0) await addOptionButton(notice.options[0], 0);
        if (notice.options[1].length > 0) await addOptionButton(notice.options[1], 1);
      } else {
        if (notice.options[0].length > 0) await addOptionButton(notice.options[0], 0);
        await addReplyButton(1);
      }
    } else {
      await addReplyButton(0);
    }
  }

  const avatar = await loadNoticeAvatarPixelMap(ctx.resourceManager, notice.avatarName);
  const isPassive = notice.interruption === 'Passive' || notice.kind === 'session_started';
  const req: notificationManager.NotificationRequest = {
    id: id,
    notificationSlotType: isPassive
      ? notificationManager.SlotType.SERVICE_INFORMATION
      : notificationManager.SlotType.SOCIAL_COMMUNICATION,
    isAlertOnce: isPassive,
    groupName: tag,
    wantAgent: tapAgent,
    largeIcon: avatar,
    actionButtons: buttons.length > 0 ? buttons : undefined,
    content: {
      notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
      normal: {
        title: notice.title.length > 0 ? notice.title : 'Hermesh',
        text: notice.body.length > 0 ? notice.body : notice.subtitle,
        additionalText: notice.subtitle,
      },
    },
  };

  if (relayFirst !== null) {
    writeDeliveryRecord(el2Dir, noticeDeliveryRecordFromFormatted(id, relayFirst.thread, relayFirst.seq, notice));
  } else {
    writeDeliveryRecord(el2Dir, noticeDeliveryRecordFromFormatted(id, '', 0, notice));
  }
  const badgeCount = noteNoticeInBadgeStore(el2Dir, notice);
  try {
    await notificationManager.publish(req);
    await applyDesktopBadgeCount(badgeCount);
  } catch {
    // Notification permission may be disabled by user
  } finally {
    if (avatar !== undefined) {
      try {
        await avatar.release();
      } catch {
        // Best-effort PixelMap cleanup
      }
    }
  }
}

export async function retractNoticeNotification(tag: string): Promise<void> {
  if (tag.length === 0) return;
  try {
    await notificationManager.cancel(notifyIdForThread(tag));
  } catch {
    // Ignore if already dismissed
  }
}

export async function runWithTransientBackgroundTask<T>(reason: string, task: () => Promise<T>): Promise<T> {
  let requestId: number = -1;
  try {
    const delayInfo = backgroundTaskManager.requestSuspendDelay(reason, () => {
      if (requestId >= 0) {
        try {
          backgroundTaskManager.cancelSuspendDelay(requestId);
        } catch {
          // Already expired
        }
        requestId = -1;
      }
    });
    requestId = delayInfo.requestId;
  } catch {
    requestId = -1;
  }
  try {
    return await task();
  } finally {
    if (requestId >= 0) {
      try {
        backgroundTaskManager.cancelSuspendDelay(requestId);
      } catch {
        // Ignore cleanup failure
      }
    }
  }
}
