// HarmonyOS Push Kit RemoteNotificationExtensionAbility (< 10s isolated child process).
// Decrypts end-to-end RFC 9180 HPKE SealedNotice payloads (`hermesh.n`) offline using the
// HUKS-wrapped EL2 X25519 keypair and returns localized notification title, body, avatar
// overlayIcon, shared desktop badge count, and deep-link RemoteWantAgent without ever
// waking libhermeshcore.so or exposing plaintext to the Relay or Huawei Push servers.

import { common, contextConstant } from '@kit.AbilityKit';
import { RemoteNotificationExtensionAbility, pushCommon } from '@kit.PushKit';
import {
  buildNotificationWantParams,
  decryptAndFormatSealedNotice,
  extractSealedNoticeFromPushPayload,
  L,
  NoticeCryptoProvider,
} from '../gen/hermesh_sdk';
import { bootstrapRuntime } from '../model/Bootstrap';
import {
  HarmonyNoticeCrypto,
  loadNoticeAvatarPixelMap,
  loadNoticeKeyForExtension,
  noteNoticeInBadgeStore,
  NoticeKeyBundle,
  readHerEnvironmentsCount,
  retractNoticeNotification,
  syncRelayNotices,
  toWantAgentParameters,
} from './PushManager';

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

export default class RemoteNotificationExtAbility extends RemoteNotificationExtensionAbility {
  override async onReceiveMessage(
    remoteNotificationInfo: pushCommon.RemoteNotificationInfo
  ): Promise<pushCommon.RemoteNotificationContent> {
    try {
      const extCtx: common.ExtensionContext = (this.context as Object) as common.ExtensionContext;
      bootstrapRuntime(extCtx.resourceManager, false);
      extCtx.area = contextConstant.AreaMode.EL2;
      const el2Dir: string = extCtx.filesDir;

      const raw = remoteNotificationInfo.data ?? '';
      if (await syncRelayNotices(el2Dir, raw)) {
        return { title: '', text: '' };
      }
      const sealedB64: string = extractSealedNoticeFromPushPayload(raw);
      if (sealedB64.length === 0) {
        return {
          title: 'Hermesh',
          text: L('Open the session to review the request.'),
        };
      }

      const keyBundle: NoticeKeyBundle | null = await loadNoticeKeyForExtension(el2Dir);
      if (keyBundle === null) {
        return {
          title: 'Hermesh',
          text: L('Open the session to review the request.'),
        };
      }

      const herEnvironments = readHerEnvironmentsCount(el2Dir);
      const crypto = new PreloadedPubNoticeCrypto(keyBundle.pub32);
      const formatted = await decryptAndFormatSealedNotice(sealedB64, keyBundle.priv32, crypto, herEnvironments);
      if (formatted.silent) {
        await retractNoticeNotification(formatted.threadId);
        return {
          title: '',
          text: '',
        };
      }

      await syncRelayNotices(el2Dir, raw, formatted);
      const badgeCount = noteNoticeInBadgeStore(el2Dir, formatted);
      const overlayIcon = await loadNoticeAvatarPixelMap(extCtx.resourceManager, formatted.avatarName);
      const wantParams = toWantAgentParameters(buildNotificationWantParams(formatted));

      const title =
        formatted.subtitle.length > 0 ? `${formatted.title} · ${formatted.subtitle}` : formatted.title;
      const body = formatted.body.length > 0 ? formatted.body : formatted.subtitle;
      const out: pushCommon.RemoteNotificationContent = {
        title: title.length > 0 ? title : 'Hermesh',
        text: body.length > 0 ? body : L('Open the session to review the request.'),
        setBadgeNumber: Math.min(99, badgeCount),
        wantAgent: {
          abilityName: 'EntryAbility',
          parameters: wantParams,
        },
      };
      if (overlayIcon !== undefined) {
        out.overlayIcon = overlayIcon;
      }
      return out;
    } catch {
      return {
        title: 'Hermesh',
        text: L('Open the session to review the request.'),
      };
    }
  }

  override onDestroy(): void {
    // Stateless child process cleanup
  }
}
