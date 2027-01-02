import { machineVisualKind } from "@hermesh/core/machines";
import { quotaCards, quotaItem } from "./linksAndStats.ts";
import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import crypto from "node:crypto";
import fs from "node:fs";
import os from "node:os";
import { stripTypeScriptTypes } from "node:module";
import { runInNewContext } from "node:vm";
import path from "node:path";
import { describe, test } from "node:test";
import { fileURLToPath } from "node:url";
import { create, toBinary, type MessageInitShape } from "@bufbuild/protobuf";
import { TimestampSchema } from "@bufbuild/protobuf/wkt";
import {
  AdminCommandSchema,
  AgentDefaultsSchema,
  AgentSpeed,
  CustodialPolicy,
  EraseOrderSchema,
  GrantSchema,
  MachineCertSchema,
  MaintainProviderSchema,
  OwnerDeviceCertSchema,
  PairingKind,
  PairingRequestSchema,
  ProjectGroupMemberSchema,
  RootCertSchema,
  RootKeySchema,
  RuntimeMode,
  ShareRole,
  ShareSchema,
  TaskVisibility,
  UpdateMachineSchema,
  Workspace,
} from "@hermesh/proto/identity";
import {
  ClientSchema,
  DeviceSchema,
  GetHerConversationResponseSchema,
  SetHerAssistantModeRequestSchema,
  ApproveMachinePairingResponseSchema,
  GetHerConsoleResponseSchema,
  GetStatusResponseSchema,
  GrantSpecSchema,
  HerCallRequestSchema,
  HerDownloadRequestSchema,
  HerDownloadResponseSchema,
  HerOpenRequestSchema,
  HerSendResponseSchema,
  InviteForMeSchema,
  MachineSchema,
  MaintainProviderRequestSchema,
  SetHerCommandConnectorResponseSchema,
  SetProjectGroupRequestSchema,
  PairingDetailsSchema,
  ChangeShareRequestSchema,
  ChangeShareResponseSchema,
  InviteShareByEmailRequestSchema,
  InviteShareByEmailResponseSchema,
  ProjectRefSchema,
  ProjectSchema,
  PublishedSessionsSchema,
  QueryWorkResponseSchema,
  TurnCountSchema,
  WorkGroupSchema,
  SharedSessionSchema,
  SharePersonSchema,
  ShareRequestSchema,
  SharingSchema,
  SigningRequestSchema,
  TunnelHealthSchema,
  WatchResponseSchema,
  type SigningRequest,
} from "@hermesh/proto/local";
import { PublishedSessionSchema, PublishMode, PublishedViewerState } from "@hermesh/proto/publish";
import {
  ClipboardSchema,
  FormatSchema,
  InputSchema,
  Paste,
  ScreenEventSchema,
  StateSchema,
} from "@hermesh/proto/screen";
import {
  ActorKind,
  ActorSchema,
  AttachmentRefSchema,
  DiffStatSchema,
  DispatchIntent,
  DispatchMessageRequestSchema,
  DispatchMessageResponseSchema,
  InteractionMode,
  InterruptSessionRequestSchema,
  InterruptSessionResponseSchema,
  ManageQueueRequestSchema,
  ManageQueueResponseSchema,
  MemberWorktreeSchema,
  MessageProposalSchema,
  MessageQuoteSchema,
  ModelSelectionSchema,
  ProposalStatus,
  UpdateProposalRequestSchema,
  UpdateProposalResponseSchema,
  UpdateSessionRequestSchema,
  UpdateSessionResponseSchema,
  WorkspaceStrategySchema,
  FailureKind,
  FailureSchema,
  ForkSessionRequestSchema,
  ForkSessionResponseSchema,
  GitState,
  GitStatusSchema,
  HerSourceSchema,
  NoticeSchema,
  PlanReviewPayloadSchema,
  PullRequestState,
  QuestionItemSchema,
  QuestionOptionSchema,
  QuestionSchema,
  RefreshGitStatusRequestSchema,
  RefreshGitStatusResponseSchema,
  RespondRuntimeRequestRequestSchema,
  RespondRuntimeRequestResponseSchema,
  RuntimeRequestKind,
  RuntimeRequestSchema,
  RuntimeRequestStatus,
  SessionCursorSchema,
  SessionProjectionSchema,
  GetSessionResponseSchema,
  ListOutboxResponseSchema,
  RunStatus,
  SessionProgressSchema,
  SessionLineageSchema,
  SessionPullRequestSchema,
  SessionSchema,
  SessionStatus,
  StartSessionRequestSchema,
  StartSessionResponseSchema,
  TurnItemKind,
  TurnItemSchema,
  type ForkSessionRequest,
  type RespondRuntimeRequestRequest,
} from "@hermesh/proto/session";
import {
  AgentLimitsSchema,
  AgentModelSchema,
  AgentStatusSchema,
  HerStatusSchema,
  ListFoldersResponseSchema,
  MachineProblemKind,
  MachineStatusSchema,
  ScreenStatusSchema,
} from "@hermesh/proto/machine";
import { ErasedSchema } from "@hermesh/proto/local";
import { CallResponseSchema as HerProtoCallResponseSchema, OpenEventSchema, ResponseSchema as HerProtoResponseSchema } from "@hermesh/proto/her";
import { fromBinary } from "@bufbuild/protobuf";
import {
  HER_CURATED_CONNECTOR_CATALOG,
  HARMONY_BEARER_BLUETOOTH,
  projectUsageView,
  gitHttpsUrl,
  gitRepoBaseUrl,
  gitEncodeRefPath,
  gitOpenBranchUrl,
  gitCompareUrl,
  resolveRelativeSessionAssetPath,
  relativeAssetRequestPath,
  referencedRelativeAssetPaths,
  refersToOwnFiles,
  pageTabTitle,
  assetMimeType,
  archiveToastText,
  archiveKeptToastText,
  migrationBlockedMessage,
  migrationShortReason,
  connectionNoticeFor,
  isRetryingConnectionNotice,
  shouldShowStepWait,
  formatStepClock,
  herReadingKey,
  herReadPercent,
  parseHerModelReference,
  herThinkingForModel,
  herChannelAccountLine,
  herChannelPlaceLine,
  herChannelStateText,
  browserAllSitesEdits,
  browserExtensionEdits,
  browserInstallProgressText,
  browserSiteEdits,
  browserSiteKey,
  buildSidePanelTab,
  closeSidePanelTab,
  combineQueuedRunsPayload,
  extractHerReturnedInput,
  formatSingleProjectBranches,
  listedProjects,
  grantsReaching,
  folderCrumbs,
  isUnchoosableFolderRoot,
  joinFolderPath,
  normalizeBrowserPath,
  openSidePanelTab,
  resolveNewSessionWorkspace,
  isHeadlessLinuxBrowser,
  liveBrowserFrameMatches,
  screenLinkTransition,
  screenResumeAllowed,
  HARMONY_BEARER_CELLULAR,
  HARMONY_BEARER_ETHERNET,
  HARMONY_BEARER_VPN,
  HARMONY_BEARER_WIFI,
  HARMONY_NET_CAP_INTERNET,
  HARMONY_NET_CAP_PORTAL,
  HARMONY_NET_CAP_VALIDATED,
  HerController,
  HermeshEngine,
  cachedEnvironmentCards,
  cachedLinkMap,
  NetworkMonitorTracker,
  isCellularOnlySignature,
  networkSignatureFromCapabilities,
  sideCommand,
  sideAnswerQuote,
  L,
  NamedKey,
  SCRATCH_PROJECT,
  STRING_BUNDLES,
  SUPPORTED_LANGUAGES,
  SigningRefusalBatchError,
  SigningRefusalError,
  applyNoticeToBadgeItems,
  badgeItemForDelivery,
  badgeItemsFromWorld,
  buildHostedLoginUrl,
  buildJoinInviteUrl,
  buildMarkdownBlocks,
  decoratedRuns,
  preserveHistory,
  type RichSessionDetailDto,
  buildNotificationWantParams,
  chooseLanguage,
  currentLanguage,
  clampMenuWidth, sidebarFits, validEnvironmentName, privacyPolicyUrl,
  ROLE_SWIPE_SPACING,
  roleSwipeRubberBand,
  roleSwipeRawProgress,
  roleSwipeDragProgress,
  roleSwipeLandsOnHer,
  roleSwipeInitialSpringVelocity,
  roleSwipeHapticDetent,
  cleanClientDisplayLabel,
  computeActivityAlerts,
  computeAgentLimits,
  AgentLimitsController,
  type AgentQuotaDto,
  computeEnvironmentCards,
  computeReminders,
  createPkcePair,
  herCacheFilePath,
  herFilePreviewKind,
  usesSystemPreview,
  moveWebSearchSourceOrder,
  parseHerChannelMessage,
  visibleModelGroups,
  decodeScreenEventToDto,
  decryptAndFormatSealedNotice,
  defaultGrantScope,
  emptyWorld,
  encodeScreenClipboard,
  encodeScreenKey,
  encodeScreenText,
  encodeScreenView,
  ScreenTyping,
  encodeScreenShowPointer,
  screenKeyBarInsertDelta,
  screenViewportFraction,
  extractSealedNoticeFromPushPayload,
  formatNoticeContent,
  hasHiddenBidiChars,
  herL,
  hexToBytes,
  installArkJsPolyfills,
  inspectRunnableShell,
  isDestructiveShell,
  isFirstSetupBatch,
  isGrantScopeComplete,
  isNoticeDeliverySettled,
  isPlainHttpAddress,
  joinMatch,
  kitL,
  liftMath,
  maskSecrets,
  normalizeNetworkProxyUrl,
  noticeAvatarName,
  noticeDeliveryRecordFromFormatted,
  notifyIdForThread,
  openSealedNotice,
  parseHermeshDeepLink,
  parseProxyBypassEntries,
  hostedAccountDeletionBrowserUrl,
  providerEffortAfterModelChange,
  providerEffortChoices,
  providerHasEffortPicker,
  providerModelsStateView,
  providerModelTitle,
  EnvironmentOrderStabilizer,
  environmentSortTierRank,
  resolveEnvironmentConnectionState,
  computeLinkMap,
  codingAgentTitle,
  parseRelayConnectAddress,
  parseTerminalLines,
  parseUnifiedDiff,
  previewSigningBatch,
  previewSingleRequest,
  projectIdFromFolder,
  memberProjectId,
  hasProviderUpdate,
  relayNotices,
  registerStringTable,
  resolveConnectUrlFromWellKnown,
  resolveSenderLabel,
  sanitizeStreamingMarkdown,
  selectLanguage,
  sessionsL,
  signingInput,
  splitWakeWebhookPaste,
  stripTerminalEscapes,
  translate,
  useLanguage,
  mailLocale,
  verificationCode,
  withoutSolvedReminders,
  type FfiTransport,
  type MigrationProgressDto,
  type NoticeCryptoProvider,
  type PutOffReminderDto,
  type SigningBatchDto,
} from "./index.ts";
import { teamState } from "@hermesh/core/team";
import type { World } from "@hermesh/core/world";
import { projectRichSessionDetail, projectSessionSections } from "./sessionsController.ts";
import { SIGNING_TYPES, matchesSigningExpectation } from "./signingPreview.ts";
import { emailErrorText, inviteErrorText, publishErrorText } from "./shareErrors.ts";

const here = path.dirname(fileURLToPath(import.meta.url));
const appDir = path.resolve(here, "..");
const rawStringsDir = path.join(appDir, "entry/src/main/resources/rawfile/strings");
const harmonyJsonPath = path.join(appDir, "strings/harmony.json");
const etsRootDir = path.join(appDir, "entry/src/main/ets");

function loadAllSyncedStringTables(): Map<string, Record<string, string | Record<string, string>>> {
  const map = new Map<string, Record<string, string | Record<string, string>>>();
  if (!fs.existsSync(rawStringsDir)) {
    execFileSync(process.execPath, [path.join(appDir, "scripts/sync-assets.mjs"), "--strings-only"], {
      stdio: "inherit",
    });
  }
  assert.equal(fs.existsSync(rawStringsDir), true, "Expected synced rawfile/strings directory");
  for (const bundle of Object.values(STRING_BUNDLES)) {
    for (const lang of SUPPORTED_LANGUAGES) {
      const p = path.join(rawStringsDir, bundle, `${lang}.json`);
      assert.equal(fs.existsSync(p), true, `missing ${p}`);
      const parsed = JSON.parse(fs.readFileSync(p, "utf8")) as Record<string, string | Record<string, string>>;
      registerStringTable(bundle, lang, parsed);
      map.set(`${bundle}/${lang}`, parsed);
    }
  }
  return map;
}

const PRINTF_SPEC_RE = /%(\d+\$)?([-+ 0#]*)(\d*)(\.\d+)?(ll|l|hh|h|q|z|t|j)?([@dDiuUxXoOfFeEgGcCsSaAp%])/g;
const LEAKED_APPLE_TERMS_RE = /\b(Face ID|Touch ID|Secure Enclave|iPhone|iPad|Safari|Apple Keychain)\b/i;
const L_CALL_RE = /\b(L|kitL|sessionsL|herL)\(\s*(["'])((?:\\.|(?!\2).)*)\2/g;

function extractPlaceholderSignature(template: string): string {
  const specs: string[] = [];
  PRINTF_SPEC_RE.lastIndex = 0;
  let m: RegExpExecArray | null;
  while ((m = PRINTF_SPEC_RE.exec(template)) !== null) {
    const conv = m[6] ?? "";
    if (conv === "%") continue;
    specs.push(conv);
  }
  return specs.sort().join(",");
}

function unescapeJsStringLiteral(raw: string): string {
  return raw
    .replace(/\\n/g, "\n")
    .replace(/\\r/g, "\r")
    .replace(/\\t/g, "\t")
    .replace(/\\"/g, '"')
    .replace(/\\'/g, "'")
    .replace(/\\\\/g, "\\");
}

function walkFilesWithExt(rootDir: string, ext: string, ignoreDirs: ReadonlySet<string> = new Set(["gen"])): string[] {
  const out: string[] = [];
  if (!fs.existsSync(rootDir)) return out;
  for (const ent of fs.readdirSync(rootDir, { withFileTypes: true })) {
    if (ent.isDirectory()) {
      if (!ignoreDirs.has(ent.name)) {
        out.push(...walkFilesWithExt(path.join(rootDir, ent.name), ext, ignoreDirs));
      }
    } else if (ent.name.endsWith(ext) && !ent.name.endsWith(".test.ts") && !ent.name.endsWith(".d.ts")) {
      out.push(path.join(rootDir, ent.name));
    }
  }
  return out.sort();
}

export interface LocalizationAuditIssue {
  file: string;
  fn: string;
  key: string;
  lang: string;
  reason: string;
}

export function scanDirectoryLocalizationCoverage(
  rootDir: string,
  ext: string,
): { scannedFiles: number; callSites: number; uniqueKeys: number; issues: LocalizationAuditIssue[] } {
  loadAllSyncedStringTables();
  const prevLang = selectLanguage(["en"]);
  const files = walkFilesWithExt(rootDir, ext);
  const issues: LocalizationAuditIssue[] = [];
  const seenKeys = new Set<string>();
  let callSites = 0;

  const fnToBundle: Record<string, string> = {
    L: STRING_BUNDLES.APP,
    kitL: STRING_BUNDLES.KIT,
    sessionsL: STRING_BUNDLES.SESSIONS,
    herL: STRING_BUNDLES.HER,
  };

  try {
    for (const filePath of files) {
      const rel = path.relative(appDir, filePath);
      const src = fs.readFileSync(filePath, "utf8");
      L_CALL_RE.lastIndex = 0;
      let m: RegExpExecArray | null;
      while ((m = L_CALL_RE.exec(src)) !== null) {
        callSites++;
        const fn = m[1] ?? "L";
        const key = unescapeJsStringLiteral(m[3] ?? "");
        seenKeys.add(`${fn}:${key}`);
        const bundle = fnToBundle[fn] ?? STRING_BUNDLES.APP;

        selectLanguage(["en"]);
        const enTemplate = translate(bundle, key);
        const enSig = extractPlaceholderSignature(enTemplate);
        if (LEAKED_APPLE_TERMS_RE.test(enTemplate)) {
          issues.push({
            file: rel,
            fn,
            key,
            lang: "en",
            reason: `leaked Apple-only term in "${enTemplate}"`,
          });
        }

        for (const lang of SUPPORTED_LANGUAGES) {
          if (lang === "en") continue;
          selectLanguage([lang === "zh-Hans" ? "zh-CN" : lang]);
          const localized = translate(bundle, key);
          // Universal technical nouns identical across languages (e.g. "Her", "Token", "GitHub", "Claude")
          // or keys explicitly present in rawfile/supplemental tables must resolve cleanly.
          if (LEAKED_APPLE_TERMS_RE.test(localized)) {
            issues.push({
              file: rel,
              fn,
              key,
              lang,
              reason: `leaked Apple-only term in "${localized}"`,
            });
          }
          const locSig = extractPlaceholderSignature(localized);
          if (locSig !== enSig) {
            issues.push({
              file: rel,
              fn,
              key,
              lang,
              reason: `printf placeholder mismatch: expected [${enSig}] but got [${locSig}] in "${localized}"`,
            });
          }
        }
      }
    }
  } finally {
    selectLanguage([prevLang]);
  }

  return {
    scannedFiles: files.length,
    callSites,
    uniqueKeys: seenKeys.size,
    issues,
  };
}

// Node:crypto provider implementing X25519 + AES-128-GCM for RFC 9180 HPKE Notice decryption tests
const nodeNoticeCrypto: NoticeCryptoProvider = {
  x25519PublicFromPrivate(priv32: Uint8Array): Promise<Uint8Array> {
    const pkcs8Prefix = Buffer.from("302e020100300506032b656e04220420", "hex");
    const privKey = crypto.createPrivateKey({
      key: Buffer.concat([pkcs8Prefix, Buffer.from(priv32)]),
      format: "der",
      type: "pkcs8",
    });
    const spki = crypto.createPublicKey(privKey).export({ format: "der", type: "spki" });
    return Promise.resolve(new Uint8Array(spki.subarray(spki.length - 32)));
  },
  x25519Dh(priv32: Uint8Array, peerPub32: Uint8Array): Promise<Uint8Array> {
    const pkcs8Prefix = Buffer.from("302e020100300506032b656e04220420", "hex");
    const spkiPrefix = Buffer.from("302a300506032b656e032100", "hex");
    const privateKey = crypto.createPrivateKey({
      key: Buffer.concat([pkcs8Prefix, Buffer.from(priv32)]),
      format: "der",
      type: "pkcs8",
    });
    const publicKey = crypto.createPublicKey({
      key: Buffer.concat([spkiPrefix, Buffer.from(peerPub32)]),
      format: "der",
      type: "spki",
    });
    return Promise.resolve(new Uint8Array(crypto.diffieHellman({ privateKey, publicKey })));
  },
  aes128GcmOpen(key16: Uint8Array, nonce12: Uint8Array, ciphertextAndTag: Uint8Array): Promise<Uint8Array> {
    const ct = ciphertextAndTag.subarray(0, ciphertextAndTag.length - 16);
    const tag = ciphertextAndTag.subarray(ciphertextAndTag.length - 16);
    const decipher = crypto.createDecipheriv("aes-128-gcm", key16, nonce12);
    decipher.setAuthTag(tag);
    const p1 = decipher.update(ct);
    const p2 = decipher.final();
    return Promise.resolve(new Uint8Array(Buffer.concat([p1, p2])));
  },
};

function makeSignReq(type: string, body: Uint8Array, requestId: string = "req-1") {
  return create(SigningRequestSchema, {
    requestId,
    type,
    body,
    message: signingInput(type, body),
  });
}

describe("Notice RFC 9180 HPKE & Localized Formatting", () => {
  test("decrypts cross-language SealedNotice test vector from KitTests.swift", async () => {
    const skR = hexToBytes("e9a02f20d8bc86953f80f7bba05ab60bf736c5d7cc74bba86a7ef7672d2c2370");
    const sealed = hexToBytes(
      "dbc8510e4f35c4fbdaac8c74445d34ab2ac75dce8edf8f0bb366045bb2a4f069590d84200a8a738ae79065f6af1cd0c502b3134c1792cf640fb1f1fccd34d0dfae2177c644bc5bf76b85",
    );
    const notice = await openSealedNotice(sealed, skR, nodeNoticeCrypto);
    assert.equal(notice.kind, "question");
    assert.equal(notice.title, "选颜色");
    assert.equal(notice.sessionId, "s_1");

    useLanguage(["en"]);
    const formatted = formatNoticeContent(notice);
    assert.equal(formatted.title, "Waiting for your answer");
    assert.equal(formatted.subtitle, "选颜色");
    assert.equal(formatted.threadId, "s_1");
    assert.equal(formatted.interruption, "TimeSensitive");
  });

  test("rejects tampered SealedNotice ciphertext", async () => {
    const skR = hexToBytes("e9a02f20d8bc86953f80f7bba05ab60bf736c5d7cc74bba86a7ef7672d2c2370");
    const sealed = hexToBytes(
      "dbc8510e4f35c4fbdaac8c74445d34ab2ac75dce8edf8f0bb366045bb2a4f069590d84200a8a738ae79065f6af1cd0c502b3134c1792cf640fb1f1fccd34d0dfae2177c644bc5bf76b85",
    );
    sealed[40] ^= 0xff;
    await assert.rejects(() => openSealedNotice(sealed, skR, nodeNoticeCrypto));
  });
});

describe("SigningPreview Strict Validation & Refusal", () => {
  const samplePub = new Uint8Array(32).fill(0x42);

  test("previews all 8 signed message types and detects first setup batch", () => {
    useLanguage(["en"]);
    const rootBody = toBinary(
      RootCertSchema,
      create(RootCertSchema, {
        ownerId: "o_abc123",
        version: 1n,
        custodialPolicy: CustodialPolicy.ALLOWED,
        rootKeys: [create(RootKeySchema, { publicKey: samplePub, label: "Mate 70 Pro" })],
      }),
    );
    const devBody = toBinary(
      OwnerDeviceCertSchema,
      create(OwnerDeviceCertSchema, {
        ownerId: "o_abc123",
        devicePublicKey: samplePub,
        label: "Mate 70 Pro",
      }),
    );
    const pairingBody = toBinary(
      PairingRequestSchema,
      create(PairingRequestSchema, {
        kind: PairingKind.DEVICE,
        ownerId: "o_abc123",
        subjectPublicKey: samplePub,
        label: "MatePad",
      }),
    );
    const machineBody = toBinary(
      MachineCertSchema,
      create(MachineCertSchema, {
        ownerId: "o_abc123",
        machineId: "m_mac01",
        machinePublicKey: samplePub,
      }),
    );
    const grantBody = toBinary(
      GrantSchema,
      create(GrantSchema, {
        ownerId: "o_abc123",
        grantId: "g_1",
        version: 1n,
        clientId: "c_1",
        clientLabel: "Claude",
        clientPublicKey: samplePub,
        machineIds: ["*"],
        projectIds: ["*"],
        agents: ["claude"],
        taskVisibility: TaskVisibility.OWN,
        maxRuntimeMode: RuntimeMode.AUTO,
        expiresAt: create(TimestampSchema, { seconds: 1900000000n, nanos: 0 }),
      }),
    );
    const adminBody = toBinary(
      AdminCommandSchema,
      create(AdminCommandSchema, {
        ownerId: "o_abc123",
        commandId: "cmd_1",
        targetMachineId: "m_mac01",
        command: { case: "updateMachine", value: create(UpdateMachineSchema) },
      }),
    );
    const shareBody = toBinary(
      ShareSchema,
      create(ShareSchema, {
        shareId: "sh_1",
        version: 1n,
        ownerId: "o_abc123",
        machineId: "m_mac01",
        granteeLabel: "Alice",
        role: ShareRole.OBSERVER,
        grantee: { case: "personOwnerId", value: "o_alice" },
        resource: { case: "sessionId", value: "s_shared" },
      }),
    );
    const eraseBody = toBinary(
      EraseOrderSchema,
      create(EraseOrderSchema, {
        ownerId: "o_abc123",
        eraseId: "er_999",
      }),
    );

    const rootReq = makeSignReq(SIGNING_TYPES.ROOT_CERT, rootBody, "r1");
    const devReq = makeSignReq(SIGNING_TYPES.OWNER_DEVICE_CERT, devBody, "r2");
    assert.equal(isFirstSetupBatch([rootReq, devReq]), true);

    const allReqs = [
      rootReq,
      devReq,
      makeSignReq(SIGNING_TYPES.PAIRING_REQUEST, pairingBody, "r3"),
      makeSignReq(SIGNING_TYPES.MACHINE_CERT, machineBody, "r4"),
      makeSignReq(SIGNING_TYPES.GRANT, grantBody, "r5"),
      makeSignReq(SIGNING_TYPES.ADMIN_COMMAND, adminBody, "r6"),
      makeSignReq(SIGNING_TYPES.SHARE, shareBody, "r7"),
      makeSignReq(SIGNING_TYPES.ERASE_ORDER, eraseBody, "r8"),
    ];
    const cards = previewSigningBatch(allReqs);
    assert.equal(cards.length, 8);
    const setup = { firstSetup: true } as const;
    assert.ok(matchesSigningExpectation(setup, [rootReq, devReq], cards.slice(0, 2), true));
    assert.ok(matchesSigningExpectation(setup, [devReq, allReqs[2]], cards.slice(1, 3), false));
    assert.ok(!matchesSigningExpectation(setup, allReqs, cards, false));
    assert.ok(!matchesSigningExpectation(setup, [], [], true));
    assert.ok(matchesSigningExpectation({ code: cards[2].code! }, allReqs, cards, false));
    assert.ok(!matchesSigningExpectation({ code: "wrong" }, allReqs, cards, false));
    assert.ok(!matchesSigningExpectation({ types: [SIGNING_TYPES.GRANT] }, allReqs, cards, false));
    assert.match(verificationCode(PairingKind.MACHINE, samplePub, "o_abc123"), /^[0-9A-Z]{4}-[0-9A-Z]{4}-[0-9A-Z]{4}$/);
    assert.match(joinMatch(rootBody), /^\d{2}$/);
  });

  test("refuses unknown protobuf fields, message mismatch, and unknown signing types", () => {
    const validBody = toBinary(
      EraseOrderSchema,
      create(EraseOrderSchema, { ownerId: "o_1", eraseId: "e_1" }),
    );
    const injected = new Uint8Array(validBody.length + 3);
    injected.set(validBody, 0);
    injected.set([0x98, 0x06, 0x01], validBody.length);

    const badUnknown = makeSignReq(SIGNING_TYPES.ERASE_ORDER, injected);
    assert.throws(
      () => previewSingleRequest(badUnknown),
      (err: unknown) => err instanceof SigningRefusalError && err.kind === "UnknownFields",
    );

    const badMismatch = create(SigningRequestSchema, {
      requestId: "m1",
      type: SIGNING_TYPES.ERASE_ORDER,
      body: validBody,
      message: new Uint8Array([1, 2, 3]),
    });
    assert.throws(
      () => previewSigningBatch([badMismatch]),
      (err: unknown) => err instanceof SigningRefusalBatchError && err.refusals[0]?.kind === "MessageMismatch",
    );

    const badType = makeSignReq("hermesh.identity.v1.FutureMessage", validBody);
    assert.throws(
      () => previewSingleRequest(badType),
      (err: unknown) => err instanceof SigningRefusalError && err.kind === "UnknownType",
    );
  });
});

describe("5-Language Strings, Harmony Overrides & 100% SDK Key Coverage", () => {
  test("chooses language tags and loads all 5 synced localization bundles", () => {
    assert.equal(chooseLanguage(["zh-CN", "en-US"]), "zh-Hans");
    assert.equal(chooseLanguage(["zh-Hant-TW", "ja-JP"]), "ja");
    assert.equal(chooseLanguage(["de-DE"]), "de");
    assert.equal(chooseLanguage(["ko-KR"]), "ko");
    assert.equal(chooseLanguage(["fr-FR"]), "en");

    loadAllSyncedStringTables();
    useLanguage(["zh-CN"]);
    const zhCert = kitL("Issue this iPhone a certificate for end-to-end connections");
    assert.equal(zhCert.includes("iPhone"), false, `expected phone wording in zh-Hans, got: ${zhCert}`);
    assert.ok(L("Waiting for your answer").length > 0);
  });

  test("enforces 100% 5-language resolution, placeholder parity, and zero Apple terms across sdk/*.ts & harmony.json", () => {
    const tables = loadAllSyncedStringTables();
    const harmonyOverrides = JSON.parse(fs.readFileSync(harmonyJsonPath, "utf8")) as Record<
      string,
      string | Record<string, string>
    >;

    // 1. Strict check on all harmony.json keys across en, zh-Hans, ja, ko, de
    for (const [key, byLang] of Object.entries(harmonyOverrides)) {
      if (key === "_comment" || typeof byLang !== "object" || byLang === null) continue;
      selectLanguage(["en"]);
      const enText = L(key);
      const enSig = extractPlaceholderSignature(enText);
      assert.equal(
        LEAKED_APPLE_TERMS_RE.test(enText),
        false,
        `harmony.json en value for "${key}" leaked Apple term: "${enText}"`,
      );
      for (const lang of SUPPORTED_LANGUAGES) {
        if (lang === "en") continue;
        selectLanguage([lang === "zh-Hans" ? "zh-CN" : lang]);
        const val = L(key);
        assert.equal(
          LEAKED_APPLE_TERMS_RE.test(val),
          false,
          `harmony.json ${lang} value for "${key}" leaked Apple term: "${val}"`,
        );
        assert.equal(
          extractPlaceholderSignature(val),
          enSig,
          `harmony.json ${lang} placeholder mismatch for "${key}": "${val}" vs "${enText}"`,
        );
      }
    }

    // 2. Strict check on every L/kitL/sessionsL/herL call across all apps/harmony/sdk/*.ts files
    const sdkReport = scanDirectoryLocalizationCoverage(here, ".ts");
    assert.ok(sdkReport.scannedFiles >= 10, `expected >=10 SDK files, scanned ${sdkReport.scannedFiles}`);
    assert.ok(sdkReport.callSites >= 500, `expected >=500 SDK localization calls, got ${sdkReport.callSites}`);
    assert.deepEqual(sdkReport.issues, []);

    // Verify non-English table resolution explicitly for every SDK key (either in rawfile tables or SDK supplemental)
    const bundlesList = Object.values(STRING_BUNDLES);
    const hasTranslationInAnyBundle = (lang: string, key: string): boolean => {
      if (bundlesList.some((b) => key in (tables.get(`${b}/${lang}`) ?? {}))) {
        return true;
      }
      selectLanguage([lang === "zh-Hans" ? "zh-CN" : lang]);
      return L(key) !== key || herL(key) !== key || sessionsL(key) !== key || kitL(key) !== key;
    };
    const universalIdenticalKeys = new Set(["Her", "Token", "GitHub", "Claude", "Codex", "Diff", "Trackpad", "Session"]);
    for (const filePath of walkFilesWithExt(here, ".ts")) {
      const src = fs.readFileSync(filePath, "utf8");
      L_CALL_RE.lastIndex = 0;
      let m: RegExpExecArray | null;
      while ((m = L_CALL_RE.exec(src)) !== null) {
        const key = unescapeJsStringLiteral(m[3] ?? "");
        if (universalIdenticalKeys.has(key)) continue;
        for (const lang of ["zh-Hans", "ja", "ko", "de"] as const) {
          assert.equal(
            hasTranslationInAnyBundle(lang, key),
            true,
            `Missing ${lang} translation for SDK key "${key}" in ${path.basename(filePath)}`,
          );
        }
      }
    }

    // 3. Strict 100% 5-language coverage & zero Apple-term gate across ALL ArkTS entry/src/main/ets/**/*.ets files
    const etsReport = scanDirectoryLocalizationCoverage(etsRootDir, ".ets");
    assert.ok(etsReport.scannedFiles >= 18, `expected >=18 ArkTS .ets files, scanned ${etsReport.scannedFiles}`);
    assert.ok(etsReport.callSites >= 2000, `expected >=2000 ArkTS localization calls, got ${etsReport.callSites}`);
    assert.deepEqual(etsReport.issues, []);
    useLanguage(["en"]);
  });
});

describe("Strict ArkTS hermesh_sdk.d.ts Hygiene & Parity", () => {
  test("contains zero any/unknown/utility/literal-union/readonly-array types and declares all facade methods", () => {
    const dtsPath = path.join(here, "hermesh_sdk.d.ts");
    const raw = fs.readFileSync(dtsPath, "utf8");
    const codeLines = raw
      .split("\n")
      .map((line) => line.replace(/\/\/.*$/, ""))
      .filter((line) => line.trim().length > 0);
    const stripped = codeLines.join("\n");

    assert.equal(/\bany\b/.test(stripped), false, "hermesh_sdk.d.ts must have zero `any`");
    assert.equal(/\bunknown\b/.test(stripped), false, "hermesh_sdk.d.ts must have zero `unknown`");
    assert.equal(
      /\b(Partial|Pick|Omit|Readonly|ReadonlySet|ReadonlyMap|ReadonlyArray)\s*</.test(stripped),
      false,
      "hermesh_sdk.d.ts must have zero TypeScript utility types",
    );
    assert.equal(/\breadonly\s+[A-Za-z0-9_]+\[\]/.test(stripped), false, "hermesh_sdk.d.ts must have zero `readonly T[]`");
    assert.equal(/["'][^"']*["']\s*\|/.test(stripped), false, "hermesh_sdk.d.ts must have zero string-literal unions");
    assert.equal(/\|\s*["'][^"']*["']/.test(stripped), false, "hermesh_sdk.d.ts must have zero string-literal unions");
    assert.equal(/:\s*\d+\s*\|/.test(stripped), false, "hermesh_sdk.d.ts must have zero number-literal unions");

    const extractPrivateMethods = (tsFile: string): Set<string> => {
      const src = fs.readFileSync(path.join(here, tsFile), "utf8");
      const out = new Set<string>(["constructor"]);
      for (const m of src.matchAll(/^\s+private\s+(?:async\s+)?([A-Za-z0-9_]+)\s*\(/gm)) {
        if (m[1]) out.add(m[1]);
      }
      return out;
    };

    // Verify every public prototype method on HermeshEngine & HerController is declared in hermesh_sdk.d.ts
    const internalEngineMethods = extractPrivateMethods("index.ts");
    internalEngineMethods.add("getWorld");
    internalEngineMethods.add("applyWatchEvent");
    for (const name of Object.getOwnPropertyNames(HermeshEngine.prototype)) {
      if (internalEngineMethods.has(name)) continue;
      const val = (HermeshEngine.prototype as unknown as Record<string, unknown>)[name];
      if (typeof val === "function") {
        assert.equal(
          new RegExp(`\\b${name}\\s*\\(`).test(stripped),
          true,
          `HermeshEngine.${name} missing from hermesh_sdk.d.ts`,
        );
      }
    }
    const internalHerMethods = extractPrivateMethods("herController.ts");
    internalHerMethods.add("updateWorld");
    for (const name of Object.getOwnPropertyNames(HerController.prototype)) {
      if (internalHerMethods.has(name)) continue;
      const val = (HerController.prototype as unknown as Record<string, unknown>)[name];
      if (typeof val === "function") {
        assert.equal(
          new RegExp(`\\b${name}\\s*\\(`).test(stripped),
          true,
          `HerController.${name} missing from hermesh_sdk.d.ts`,
        );
      }
    }
  });
});

describe("Markdown, Math Lifting, Terminal, Deep Links, PKCE & Screen Proto", () => {
  test("lifts inline and display LaTeX math while ignoring code fences and currency", () => {
    const md = [
      "Price is $10 and $20, inline $\\alpha + \\beta = 1$, and `code $not_math$`.",
      "",
      "$$\\int_0^1 x^2 dx = \\frac{1}{3}$$",
      "",
      "```ts",
      "const s = '$$also_not_math$$';",
      "```",
    ].join("\n");

    const lifted = liftMath(md);
    assert.equal(lifted.spans.length, 2);
    assert.equal(lifted.spans[0]?.tex, "\\alpha + \\beta = 1");
    assert.equal(lifted.spans[0]?.display, false);
    assert.equal(lifted.spans[1]?.tex, "\\int_0^1 x^2 dx = \\frac{1}{3}");
    assert.equal(lifted.spans[1]?.display, true);
    assert.ok(lifted.text.includes("$10 and $20"));
    assert.ok(lifted.text.includes("$$also_not_math$$"));
  });

  test("sanitizes streaming markdown open code fences and partial GFM table rows", () => {
    const streamingFence = sanitizeStreamingMarkdown("Hello\n```ts\nconst x = 1;", true);
    assert.ok(streamingFence.endsWith("\n```"));

    const streamingTable = sanitizeStreamingMarkdown("| Col A | Col B |\n| --- | --- |\n| partial", true);
    assert.equal(streamingTable.includes("| partial"), false);
  });

  test("guards runnable shell commands, masks secrets, and parses ANSI & unified diff", () => {
    const safe = inspectRunnableShell("bash", "$ npm test");
    assert.deepEqual(safe, { command: "npm test", destructive: false });

    const dangerous = inspectRunnableShell("sh", "rm -rf build/");
    assert.deepEqual(dangerous, { command: "rm -rf build/", destructive: true });
    assert.equal(isDestructiveShell("git reset --hard HEAD~1"), true);

    assert.equal(hasHiddenBidiChars("echo \u202esafe"), true);
    assert.equal(inspectRunnableShell("bash", "echo \u202esafe"), null);

    const masked = maskSecrets("OPENAI_API_KEY=sk-proj-1234567890abcdefghijklmnop");
    assert.equal(masked.includes("1234567890abcdef"), false);
    assert.ok(masked.includes("••••••••"));

    const ansi = "\u001b[1;32mPASS\u001b[0m src/app.ts";
    assert.equal(stripTerminalEscapes(ansi), "PASS src/app.ts");
    const lines = parseTerminalLines(ansi);
    assert.equal(lines[0]?.spans[0]?.text, "PASS");
    assert.equal(lines[0]?.spans[0]?.style?.bold, true);
    assert.equal(lines[0]?.spans[0]?.style?.color?.kind, "green");

    const diffFiles = parseUnifiedDiff(
      "diff --git a/a.ts b/a.ts\n--- a/a.ts\n+++ b/a.ts\n@@ -1,1 +1,2 @@\n const a = 1;\n+const b = 2;\n",
    );
    assert.equal(diffFiles.length, 1);
    assert.equal(diffFiles[0]?.insertions, 1);
  });

  test("parses all deep link variants, RFC 7636 PKCE S256 pairs, proxy/wake strings, and project IDs", () => {
    assert.equal(parseHermeshDeepLink("abcd-1234-efgh").kind, "pairing");
    assert.equal(parseHermeshDeepLink("abcd-1234-efgh").code, "ABCD-1234-EFGH");
    assert.equal(parseHermeshDeepLink("https://hermesh.io/p/9999-AAAA-BBBB").code, "9999-AAAA-BBBB");
    assert.equal(parseHermeshDeepLink("hermesh://link?code=lc_123&owner=o_abc&account=yi@example.com").kind, "oauthLink");
    assert.equal(parseHermeshDeepLink("hermesh://join?owner=o_123456789012345678901234").kind, "oauthJoin");
    assert.equal(parseHermeshDeepLink("hermesh://wake?code=wk_99").kind, "wake");
    assert.equal(parseHermeshDeepLink("https://hermesh.io/s#offer=of_1&key=secret").kind, "shareInvite");

    const inviteKeyB64 = Buffer.alloc(32, 7).toString("base64url");
    const inviteUrl = buildJoinInviteUrl(
      "https://connect.hermesh.io",
      "o_123456789012345678901234",
      inviteKeyB64,
      "Mate 70 Pro",
      "https://hermesh.io",
    );
    assert.ok(inviteUrl.startsWith("https://hermesh.io/j#"));
    const parsedInvite = parseHermeshDeepLink(inviteUrl);
    assert.equal(parsedInvite.kind, "joinInvite");
    assert.equal(parsedInvite.owner, "o_123456789012345678901234");
    assert.equal(parsedInvite.name, "Mate 70 Pro");

    const seed = new Uint8Array(32).fill(0x5a);
    const pkce = createPkcePair(seed);
    const expectedChallenge = crypto.createHash("sha256").update(pkce.verifier, "utf8").digest("base64url");
    assert.equal(pkce.challenge, expectedChallenge);

    const loginUrl = buildHostedLoginUrl("https://hermesh.io/", pkce.challenge, ["o_prev"], true);
    assert.ok(loginUrl.includes("challenge="));
    assert.ok(loginUrl.includes("owners=o_prev"));
    assert.ok(loginUrl.includes("another=1"));
    assert.equal(
      resolveConnectUrlFromWellKnown("https://hermesh.io", 200, '{"connect_url":"https://relay.hermesh.io"}'),
      "https://relay.hermesh.io",
    );
    assert.deepEqual(parseRelayConnectAddress("relay.example.com/o_123456789012345678901234"), {
      relay: "https://relay.example.com",
      owner: "o_123456789012345678901234",
    });
    assert.equal(isPlainHttpAddress("http://192.168.1.20:8443"), true);
    assert.equal(isPlainHttpAddress("http://127.0.0.1:8443"), false);

    const normProxy = normalizeNetworkProxyUrl("socks5://alice:secret@10.0.0.2:1080");
    assert.equal(normProxy.ok, true);
    assert.equal(normProxy.url, "socks5://10.0.0.2:1080");
    assert.equal(normProxy.username, "alice");
    assert.equal(normProxy.hasEmbeddedAuth, true);
    assert.deepEqual(parseProxyBypassEntries("localhost, *.internal.corp, 10.0.0.0/8"), [
      "*.internal.corp",
      "10.0.0.0/8",
    ]);

    const wakeParts = splitWakeWebhookPaste("POST https://hooks.example.com/wake Bearer wk_secret_123");
    assert.deepEqual(wakeParts, {
      url: "https://hooks.example.com/wake",
      bearerKey: "wk_secret_123",
    });

    assert.equal(projectIdFromFolder("Scratch", ["scratch", "my-app"], true), "scratch-2");
    assert.equal(projectIdFromFolder("My App", ["my-app"], true), "my-app-2");

    const defaultScope = defaultGrantScope();
    assert.equal(isGrantScopeComplete(defaultScope), false);
    assert.equal(isGrantScopeComplete({ ...defaultScope, allProjects: true }), true);
    assert.equal(SCRATCH_PROJECT, "scratch");
    assert.equal(HER_CURATED_CONNECTOR_CATALOG.length, 25);
  });

  function flow(kind: string, at: number, mask: number, report?: object): ArrayBuffer {
    const json = new TextEncoder().encode(report ? JSON.stringify(report) : "");
    const data = new ArrayBuffer(13 + json.length);
    const view = new DataView(data);
    view.setUint8(0, kind.charCodeAt(0));
    view.setBigUint64(1, BigInt(at));
    view.setUint32(9, mask);
    new Uint8Array(data, 13).set(json);
    return data;
  }

  const caret = {
    number: 1, ok: true, x: 100, y: 10, height: 16, size: 14, cell: 8,
    ink: [0, 0, 0], behind: [255, 255, 255],
  };

  test("keyboard sequence numbers are independent of screen transport order", () => {
    const key = fromBinary(InputSchema, encodeScreenKey(NamedKey.RETURN, "", {}, 10, 1));
    const text = fromBinary(InputSchema, encodeScreenText("文", false, 13, 2));
    assert.deepEqual([key.order, key.number, text.order, text.number], [10, 1, 13, 2]);
    assert.equal(fromBinary(InputSchema, encodeScreenText("a")).number, 0);
  });

  test("typing waits for first caret, echoes immediately once caret is known, and clears when that tile arrives", () => {
    const typing = new ScreenTyping();
    const shown = () => typing.echo?.text;
    const at = 1798400000000000;
    typing.typed(1, "A");
    typing.typed(2, "B");
    assert.equal(shown(), undefined);
    typing.take(flow("c", at, 0, caret), 480, 384);
    assert.equal(shown(), "B");
    assert.equal(typing.echo?.x, 108);
    typing.typed(3, "你");
    assert.equal(shown(), "B你");
    assert.equal(typing.echo?.x, 124);
    typing.take(flow("c", at + 1_000_000, 0, { ...caret, number: 2, x: 108 }), 480, 384);
    assert.equal(shown(), "B你");
    typing.take(flow("p", at + 5_000_000, 1), 480, 384);
    assert.equal(shown(), "你");
    typing.take(flow("c", at + 6_000_000, 0, { ...caret, number: 3, x: 124 }), 480, 384);
    assert.equal(shown(), "你");
    typing.take(flow("p", at + 7_000_000, 1), 480, 384);
    assert.equal(shown(), undefined);
  });

  test("typing echoes up to 8 Chinese/multi-character IME commits and ends on longer or control input", () => {
    const at = 1798400000000000;
    const withCaret = (number: number) => {
      const typing = new ScreenTyping();
      typing.take(flow("c", at, 0, { ...caret, number, x: 100 }), 480, 384);
      return typing;
    };
    const multi = withCaret(1);
    multi.typed(2, "你好世界");
    assert.equal(multi.echo?.text, "你好世界");
    assert.equal(multi.echo?.x, 100 + 4 * 16);

    const eight = withCaret(1);
    eight.typed(2, "12345678");
    assert.equal(eight.echo?.text, "12345678");

    const nine = withCaret(1);
    nine.typed(2, "一二三四五六七八九");
    assert.equal(nine.echo, null);
    nine.typed(3, "a");
    assert.equal(nine.echo, null, "after ending, new text waits for a fresh caret");

    for (const bad of ["pasted text", "a\nb", "\t"]) {
      const typing = withCaret(1);
      typing.typed(2, bad);
      assert.equal(typing.echo, null, JSON.stringify(bad));
    }
  });

  test("typing awaits a caret report before echoing later unacknowledged characters", () => {
    const typing = new ScreenTyping();
    const shown = () => typing.echo?.text;
    const at = 1798400000000000;
    typing.typed(1, "x");
    typing.typed(2, "y");
    assert.equal(shown(), undefined);
    typing.take(flow("c", at, 0, { ...caret, number: 1 }), 480, 384);
    assert.equal(shown(), "y");
  });

  test("secure fields, bad reports, pastes and interrupted input never echo", () => {
    for (const report of [{ ok: false }, { ink: [] }, { y: -1 }, { x: 9999 }, { number: 2 }, { cell: -4 }]) {
      const typing = new ScreenTyping();
      typing.typed(1, "x");
      typing.take(flow("c", 1, 0, { ...caret, ...report }), 480, 384);
      assert.equal(typing.echo, null);
    }
    for (const action of ["paste", "click", "restore", "invalid"]) {
      const typing = new ScreenTyping();
      typing.typed(1, action === "paste" ? "pasted text" : "x");
      if (action === "click") typing.clear();
      if (action === "restore") typing.take(flow("r", 2, 0), 480, 384);
      if (action === "invalid") typing.take(flow("c", 2, 0), 480, 384);
      typing.take(flow("c", 3, 0, caret), 480, 384);
      assert.equal(typing.echo, null);
    }
  });

  test("encodes ShowPointer and decodes ScreenEvent variants to nominal DTO", () => {
    const pointerBytes = encodeScreenShowPointer(false, 7);
    const decodedInput = fromBinary(InputSchema, pointerBytes);
    assert.equal(decodedInput.order, 7);
    assert.equal(decodedInput.event.case, "showPointer");
    if (decodedInput.event.case === "showPointer") {
      assert.equal(decodedInput.event.value.shown, false);
    }

    const fmtBytes = toBinary(
      ScreenEventSchema,
      create(ScreenEventSchema, {
        event: { case: "format", value: create(FormatSchema, { width: 2880, height: 1800 }) },
      }),
    );
    const fmtDto = decodeScreenEventToDto(fmtBytes);
    assert.deepEqual(fmtDto, {
      kind: "format",
      width: 2880,
      height: 1800,
      error: "",
      detail: "",
      canControl: false,
      clipboardText: "",
    });

    const stateBytes = toBinary(
      ScreenEventSchema,
      create(ScreenEventSchema, {
        event: {
          case: "state",
          value: create(StateSchema, { error: "screen_recording", detail: "Allow permission", canControl: true }),
        },
      }),
    );
    const stateDto = decodeScreenEventToDto(stateBytes);
    assert.equal(stateDto.kind, "state");
    assert.equal(stateDto.error, "screen_recording");
    assert.equal(stateDto.canControl, true);

    const clipBytes = toBinary(
      ScreenEventSchema,
      create(ScreenEventSchema, {
        event: { case: "clipboard", value: create(ClipboardSchema, { text: "copied text" }) },
      }),
    );
    assert.equal(decodeScreenEventToDto(clipBytes).clipboardText, "copied text");
    assert.equal(NamedKey.RETURN, 1);

    const outClipApp = fromBinary(InputSchema, encodeScreenClipboard("hello harmony", false, 11));
    assert.equal(outClipApp.order, 11);
    assert.equal(outClipApp.event.case, "clipboard");
    if (outClipApp.event.case === "clipboard") {
      assert.equal(outClipApp.event.value.text, "hello harmony");
      assert.equal(outClipApp.event.value.paste, Paste.APP);
    }

    const outClipTerm = fromBinary(InputSchema, encodeScreenClipboard("ls -la", true));
    assert.equal(outClipTerm.order, 0);
    assert.equal(outClipTerm.event.case, "clipboard");
    if (outClipTerm.event.case === "clipboard") {
      assert.equal(outClipTerm.event.value.text, "ls -la");
      assert.equal(outClipTerm.event.value.paste, Paste.TERMINAL);
    }
  });
});

describe("HermeshEngine Incremental applyWatch & Signer Cancel/DeleteRootKey", () => {
  test("accurately applies incremental WatchResponse deltas and signing batch cancel/deleteRootKey", async () => {
    let signEmit: ((frame: ArrayBuffer) => void) | null = null;
    const mockTransport: FfiTransport = {
      unary: () => Promise.resolve(new ArrayBuffer(0)),
      openStream: (method, _reqBytes, onFrame) => {
        if (method === "WatchSigningRequests") {
          signEmit = onFrame;
        }
        return 1;
      },
      closeStream: () => {},
    };

    const engine = HermeshEngine.createLive(mockTransport);
    try {
      // 1. Initial reset WatchResponse
      const snap1 = engine.applyWatchEvent(
        create(WatchResponseSchema, {
          reset: true,
          status: create(GetStatusResponseSchema, {
            initialized: true,
            ownerId: "o_1",
            hosted: true,
            consoleUrl: "https://hermesh.io",
            connectAddress: "relay.hermesh.io/o_1",
          }),
          workVersion: 3n,
          machines: [
            create(MachineSchema, { machineId: "m1", machineName: "Studio", online: true }),
            create(MachineSchema, { machineId: "m2", machineName: "Laptop", online: false, unreachable: "offline" }),
          ],
          projects: [
            create(ProjectSchema, { machineId: "m1", projectId: "p1", path: "~/p1" }),
            create(ProjectSchema, { machineId: "m1", projectId: "p2", path: "~/p2" }),
          ],
          clients: [
            create(ClientSchema, { clientId: "c1", grantId: "g1", label: "Claude" }),
            create(ClientSchema, { clientId: "c2", grantId: "g2", label: "Cursor" }),
          ],
          devices: [
            create(DeviceSchema, { keyId: "k1", label: "Mate 70", thisDevice: true }),
            create(DeviceSchema, { keyId: "k2", label: "MatePad", thisDevice: false }),
          ],
          pairings: [
            create(PairingDetailsSchema, { code: "AAAA-1111-BBBB", label: "Agent A" }),
            create(PairingDetailsSchema, { code: "CCCC-2222-DDDD", label: "Agent B" }),
          ],
          sessions: [
            create(SessionSchema, {
              sessionId: "s1",
              machineId: "m1",
              projectId: "p1",
              title: "First Task",
              status: SessionStatus.IDLE,
              progress: create(SessionProgressSchema, { turnCount: 1 }),
            }),
            create(SessionSchema, {
              sessionId: "s2",
              machineId: "m1",
              projectId: "p2",
              title: "Second Task",
              status: SessionStatus.RUNNING,
            }),
          ],
          next: create(SessionCursorSchema, { sessionId: "s_older" }),
          sharing: create(SharingSchema, {
            available: true,
            accountName: "Yi",
            accountEmail: "yi@example.com",
          }),
          publishedSessions: create(PublishedSessionsSchema, { available: true }),
        }),
      );

      assert.equal(snap1.loaded, true);
      assert.equal(snap1.workVersion, 3);
      assert.equal(snap1.hasMoreSessions, true);
      assert.equal(snap1.sharingAvailable, true);
      assert.equal(snap1.accountName, "Yi");
      assert.equal(snap1.publishedAvailable, true);
      assert.equal(snap1.status.consoleUrl, "https://hermesh.io");

      // 2. Incremental WatchResponse removing single project, pairing, device, grant, machine, and session
      // while leaving existing non-removed items intact!
      const snap2 = engine.applyWatchEvent(
        create(WatchResponseSchema, {
          reset: false,
          workVersion: 4n,
          removedMachineIds: ["m2"],
          removedGrantIds: ["g2"],
          removedDeviceKeyIds: ["k2"],
          removedProjects: [create(ProjectRefSchema, { machineId: "m1", projectId: "p2" })],
          removedPairingCodes: ["CCCC-2222-DDDD"],
          deletedSessionIds: ["s2"],
        }),
      );

      assert.equal(snap2.workVersion, 4);
      assert.deepEqual(
        snap2.machines.map((m) => m.machineId),
        ["m1"],
      );
      assert.deepEqual(
        snap2.projects.map((p) => p.projectId),
        ["p1"],
      );
      assert.deepEqual(
        snap2.clients.map((c) => c.grantId),
        ["g1"],
      );
      assert.deepEqual(
        snap2.devices.map((d) => d.keyId),
        ["k1"],
      );
      assert.deepEqual(
        snap2.pairings.map((p) => p.code),
        ["AAAA-1111-BBBB"],
      );
      assert.deepEqual(
        snap2.sessions.map((s) => s.sessionId),
        ["s1"],
      );

      // 3. Verify signing batch cancel + deleteRootKey handling
      const receivedBatches: SigningBatchDto[] = [];
      const cancelledBatches: string[] = [];
      engine.startWatching(
        () => {},
        (b) => receivedBatches.push(b),
        (bid) => cancelledBatches.push(bid),
      );
      assert.ok(signEmit !== null);

      const pushSignReq = (r: SigningRequest) => {
        const bytes = toBinary(SigningRequestSchema, r);
        signEmit!(bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer);
      };

      // Queue a batch and cancel it before the 150ms settle window expires
      const eraseBody = toBinary(EraseOrderSchema, create(EraseOrderSchema, { ownerId: "o_1", eraseId: "e_1" }));
      pushSignReq(
        create(SigningRequestSchema, {
          requestId: "req_cancel_1",
          batchId: "batch_cancelled",
          type: SIGNING_TYPES.ERASE_ORDER,
          body: eraseBody,
          message: signingInput(SIGNING_TYPES.ERASE_ORDER, eraseBody),
        }),
      );
      pushSignReq(
        create(SigningRequestSchema, {
          batchId: "batch_cancelled",
          cancel: true,
        }),
      );

      // Queue a deleteRootKey request
      pushSignReq(
        create(SigningRequestSchema, {
          requestId: "req_del_key",
          batchId: "batch_del",
          deleteRootKey: true,
          rootKeyId: "rk_old_profile",
        }),
      );

      await new Promise((r) => setTimeout(r, 220));
      assert.deepEqual(cancelledBatches, ["batch_cancelled"]);
      assert.equal(receivedBatches.length, 1);
      assert.equal(receivedBatches[0]?.deleteOnly, true);
      assert.equal(receivedBatches[0]?.cards.length, 0);
      assert.equal(receivedBatches[0]?.firstSetup, false);

      const payloads = engine.getSigningPayloads(["req_del_key"]);
      assert.equal(payloads.length, 1);
      assert.equal(payloads[0]?.deleteRootKey, true);
      assert.equal(payloads[0]?.rootKeyId, "rk_old_profile");
    } finally {
      engine.stop();
    }
  });
});

describe("The menu's reminders and the environments' cards (docs/environments.md)", () => {
  const nowMs = 1_800_000_000_000;
  const at = (sec: number) => create(TimestampSchema, { seconds: BigInt(sec) });
  /** Online, with these problems (a disk's has 1.6 GB left) and what else its status says. */
  const machine = (id: string, problems: MachineProblemKind[], status: MessageInitShape<typeof MachineStatusSchema> = {}) =>
    create(MachineSchema, {
      machineId: id,
      machineName: id,
      online: true,
      status: { problems: problems.map((kind) => ({ kind, used: 1_717_986_918n })), ...status },
    });
  const world = (more: Partial<World>): World => ({ ...emptyWorld, loaded: true, status: create(GetStatusResponseSchema, { relayConnected: true }), ...more });
  const quiet = { guideState: "done", notificationsAllowed: true, hideSecondDevice: true, isDemo: false, putOff: [], nowMs };

  test("reminders come in order of urgency, and no session is among them", () => {
    loadAllSyncedStringTables();
    useLanguage(["en"]);
    const all = computeReminders(
      world({
        machines: [
          machine("m1", [MachineProblemKind.DISK, MachineProblemKind.FILES]),
          { ...machine("gone", [MachineProblemKind.DISK]), online: false },
        ],
        pairings: [create(PairingDetailsSchema, { code: "482913", verificationCode: "7H4K-9M2P-3X8Q", kind: PairingKind.CLIENT, label: "Claude" })],
        sessions: [create(SessionSchema, { sessionId: "s1", machineId: "m1", title: "Add a welcome page", status: SessionStatus.WAITING_INPUT })],
        sharing: create(SharingSchema, {
          requests: [
            create(ShareRequestSchema, { offerId: "o1", here: true, sessionId: "s1", machineId: "m1", requester: create(SharePersonSchema, { name: "Lin Chen" }) }),
            create(ShareRequestSchema, { offerId: "elsewhere", here: false }),
          ],
          invitesForMe: [create(InviteForMeSchema, { offerId: "o2", link: "hermesh://share?x", sharer: create(SharePersonSchema, { name: "Ada" }) })],
        }),
        published: create(PublishedSessionsSchema, { sessions: [{ sessionId: "s1", machineId: "m1", mode: PublishMode.PEOPLE, viewers: [{ viewerId: "v1", name: "Kim", state: PublishedViewerState.ASKED }] }] }),
        clients: [
          create(ClientSchema, { clientId: "c1", grantId: "g1", label: "Cursor", expiresAt: at(nowMs / 1000 + 5 * 86_400 + 60) }),
          create(ClientSchema, { clientId: "c2", grantId: "g2", label: "Later", expiresAt: at(nowMs / 1000 + 8 * 86_400) }),
          create(ClientSchema, { clientId: "c3", grantId: "g3", label: "Gone", expiresAt: at(nowMs / 1000 + 60), revoked: true }),
        ],
        devices: [create(DeviceSchema, { keyId: "k1", thisDevice: true })],
      }),
      { guideState: "later", notificationsAllowed: false, hideSecondDevice: false, isDemo: false, putOff: [], nowMs },
    );
    // Nothing of a machine that is offline.
    assert.deepEqual(
      all.map((r) => r.id),
      ["pairing:482913", "problem:m1:2", "problem:m1:3", "share:o1", "page:v1", "invite:o2", `grant:g1:${nowMs / 1000 + 5 * 86_400 + 60}`, "guide", "her", "notifications", "device"],
    );
    const [pairing, disk, , share, page, invite, grant] = all;
    assert.deepEqual([pairing.detail, pairing.code, pairing.later], ["Verification code 7H4K-9M2P-3X8Q", "7H4K-9M2P-3X8Q", "Skipped for now. Never approve unless the verification codes match."]);
    assert.deepEqual([disk.title, disk.detail, disk.tone, disk.machineId], ["m1’s disk is nearly full", "Only 1.6 GB left", "orange", "m1"]);
    assert.deepEqual([share.detail, share.sessionId, page.detail, page.sessionId, invite.shareLink], ["Add a welcome page", "s1", "Add a welcome page", "s1", "hermesh://share?x"]);
    assert.deepEqual([grant.title, grant.detail, grant.grantId], ["Access for “Cursor”", "Expires in 5 days", "g1"]);
    for (const r of all) assert.ok(r.title && r.action && r.later && r.symbol, r.id);
  });

  test("a closed reminder stays away, and a grant renewed is told of again", () => {
    const left = (putOff: PutOffReminderDto[], end = nowMs / 1000) =>
      computeReminders(
        world({ machines: [machine("m1", [MachineProblemKind.DISK])], clients: [create(ClientSchema, { clientId: "c1", grantId: "g1", label: "Cursor", expiresAt: at(end) })] }),
        { ...quiet, putOff },
      ).map((r) => r.id);
    const closed = (...ids: string[]) => ids.map((id) => ({ id, atSec: nowMs / 1000 }));
    assert.equal(left([]).length, 3);
    assert.deepEqual(left(closed("problem:m1:2", "her")), [`grant:g1:${nowMs / 1000}`]);
    const renewed = nowMs / 1000 + 6 * 86_400;
    assert.ok(left(closed(`grant:g1:${nowMs / 1000}`), renewed).includes(`grant:g1:${renewed}`));
  });

  test("a solved problem is told of again when it returns", () => {
    const closed = ["problem:m1:2", "problem:m2:2", "problem:m3:2", "problem:m4:2", "her"].map((id) => ({ id, atSec: nowMs / 1000 }));
    const now = world({
      machines: [
        machine("m1", [MachineProblemKind.FILES]),
        machine("m2", [MachineProblemKind.DISK]),
        { ...machine("m3", []), status: undefined },
        { ...machine("m4", []), online: false },
      ],
    });
    const later = nowMs + 86_400_000;
    assert.deepEqual(withoutSolvedReminders(closed, now, later - 60_000), closed, "not within a day: it may come and go by the minute");
    assert.deepEqual(withoutSolvedReminders(closed, now, later).map((x) => x.id), ["problem:m2:2", "problem:m3:2", "problem:m4:2", "her"], "only the one known to be over");
  });

  test("an environment's card says how it stands, what it runs, and how it is reached", () => {
    loadAllSyncedStringTables();
    useLanguage(["en"]);
    const tunnel = (path: string, rttMs = 0) => create(TunnelHealthSchema, { phase: "ready", path, rttMs });
    const agents = [
      { name: "claude", available: true, loggedIn: true },
      { name: "codex", available: true, loggedIn: false },
      { name: "goose", available: false },
      { name: "qwen", available: true, loggedIn: true, disabled: true },
    ];
    const cards = computeEnvironmentCards(
      world({
        machines: [
          { ...machine("Tower", []), online: false, status: undefined, lastSeen: at(nowMs / 1000 - 720) },
          { ...machine("MacBook Pro", [MachineProblemKind.DISK], { agents, diskFreeBytes: 1_717_986_918n, runningSessions: 1, her: { enabled: true } }), tunnel: tunnel("quic_lan", 3) },
          { ...machine("Studio", [], { diskFreeBytes: 442_381_631_488n }), tunnel: tunnel("relay") },
          { ...machine("Far", []), unreachable: "timeout" },
        ],
        sessions: ["a", "b"].map((id) => create(SessionSchema, { sessionId: id, machineId: "MacBook Pro", status: SessionStatus.RUNNING })),
        devices: [create(DeviceSchema, { keyId: "k1", machineId: "Studio" })],
      }),
      nowMs,
    );
    assert.deepEqual(cards.map((c) => c.name), ["MacBook Pro", "Studio", "Far", "Tower"], "those online first");
    const [mac, studio, far, tower] = cards;
    assert.deepEqual([mac.problem, mac.state, mac.reach, mac.diskFree, mac.diskLow, mac.her, mac.atWork], ["Disk nearly full", "2 running", "Direct LAN · 3 ms", "1.6 GB free", true, true, false]);
    assert.deepEqual(mac.agents, [{ id: "claude", loggedIn: true }, { id: "codex", loggedIn: false }]);
    assert.deepEqual([studio.state, studio.reach, studio.diskFree, studio.trusted], ["Online", "Relay", "412 GB free", true]);
    assert.deepEqual([far.state, tower.state, tower.reach, tower.diskFree], ["Not responding", "Last online 12 min ago", "", ""]);
  });
});

describe("DemoService & HermeshEngine Full P2-P8 Facade Coverage", () => {
  test("Saved machines, Her and links render before Watch without enabling live work", () => {
    const engine = HermeshEngine.createDemo();
    try {
      const initial = engine.snapshot();
      assert.ok(!initial.loaded && !initial.cached);
      const live = engine.applyWatchEvent(create(WatchResponseSchema, {
        reset: true,
        machines: [{ machineId: "m1", machineName: "Studio", online: true, her: { enabled: true },
          status: { agents: [{ name: "claude", available: true }] } }],
        clients: [{ clientId: "c1", label: "Client" }],
        sessions: [{ sessionId: "s1", machineId: "m1", createdBy: "c1", status: SessionStatus.RUNNING }],
      }));
      const saved = { ...live, cached: true, loaded: false };
      const cards = cachedEnvironmentCards(saved);
      assert.equal(cards[0].name, "Studio");
      assert.equal(cards[0].her, true);
      assert.equal(cards[0].agents[0].id, "claude");
      const map = cachedLinkMap(saved, 340, "e:m1");
      assert.equal(map.environments[0].rawId, "m1");
      assert.deepEqual(map.filteredSessionIds, ["s1"]);
      const cold = HermeshEngine.createDemo();
      try {
        cold.restoreCachedHer(saved);
        assert.equal(cold.her.getState().hasHerMachine, true);
        assert.equal(cold.her.getState().statusPhase, "offline");
        assert.equal(cold.snapshot().loaded, false);
        cold.applyWatchEvent(create(WatchResponseSchema, { reset: true }));
        assert.equal(cold.her.getState().hasHerMachine, false);
      } finally { cold.stop(); }
      assert.equal(saved.loaded, false);
      assert.equal(live.loaded, true);
      assert.ok(!live.cached);
    } finally { engine.stop(); }
    const read = (rel: string) => fs.readFileSync(path.join(etsRootDir, rel), "utf8");
    assert.match(read("model/AppModel.ets"), /parsed.loaded = false;\s*parsed.cached = true/);
    for (const file of ["EnvironmentsPane", "HerAndOfficeView"]) {
      assert.ok(read("views/" + file + ".ets").includes("!this.world.loaded && !this.world.cached"));
    }
    assert.ok(read("views/SidebarView.ets").includes("this.gitRefreshRequested || !this.world.loaded"));
  });

  test("covers Reminders, LinkMap, Usage, Sessions, RichDetail, Migration, Environments & HerController", async () => {
    loadAllSyncedStringTables();
    useLanguage(["en"]);
    const engine = HermeshEngine.createDemo();
    try {
      const world = await new Promise<ReturnType<typeof engine.snapshot>>((resolve) => {
        engine.startWatching(
          (w) => {
            if (w.loaded && w.machines.length > 0 && w.sessions.length > 0) resolve(w);
          },
          () => {},
        );
      });

      assert.equal(world.status.initialized, true);
      assert.equal(world.machines.length, 2);
      assert.ok(world.sessions.length >= 2);

      // 1. Reminders, Environment Cards, Guide, LinkMap, Limits & UsageView
      const listed = engine.getReminders({ guideState: "later", notificationsAllowed: false, hideSecondDevice: false, isDemo: true, putOff: [] });
      assert.deepEqual(listed.map((r) => r.id), ["demo", "pairing:482913", "share:offer-sam", "page:viewer-kai", "invite:offer-mo"]);
      assert.deepEqual(engine.getEnvironmentCards().map((c) => c.name), ["Linux Studio", "Mac mini"]);

      const linkMap = engine.getLinkMap(390, "");
      assert.equal(linkMap.widthVp, 390);
      assert.ok(linkMap.environments.length >= 2);

      const limits = engine.getAgentLimits();
      assert.ok(limits.length >= 1);
      await engine.refreshAgentLimits();

      const usage = await engine.queryUsageView("week", "agent", "", "", "", "");
      assert.equal(usage.range, "week");
      assert.equal(usage.group, "agent");
      assert.ok(usage.heatmapCells.length > 0);
      assert.ok(usage.sessionsMeasure.buckets.length === 7);

      // 2. Sessions Sections, Search, ArchiveCheck, ComposerCatalog, File & Grouped Diff
      const sections = engine.getSessionSections(
        { grouping: "status", sort: "default", nest: true, showArchived: false },
        [],
        [],
      );
      assert.ok(sections.length >= 1);

      const hits = await engine.searchAllSessions("welcome", "all", "", "", "");
      assert.ok(hits.length >= 1);

      const archiveCheck = await engine.checkSessionArchive("demo-linux", "demo-finished-session");
      assert.equal(archiveCheck.timedOut, false);
      assert.ok(archiveCheck.sessionIds.includes("demo-finished-session"));

      const catalog = await engine.getComposerCatalog("demo-mac", "hello-world", false);
      assert.equal(catalog.machineId, "demo-mac");
      assert.ok(catalog.providers.length >= 2);

      const richDetail = await engine.loadRichSessionDetail("demo-linux", "demo-finished-session");
      assert.ok(richDetail.steps.length >= 2);
      assert.ok(richDetail.steps.some((s) => s.kind === "agent"));

      // Verify live subscribeRichSessionDetail event reduction
      const liveUpdates: number[] = [];
      const sub = engine.subscribeRichSessionDetail("demo-mac", "demo-question-session", (d) => {
        liveUpdates.push(d.steps.length);
      });
      await new Promise((r) => setTimeout(r, 80));
      sub.close();
      assert.ok(liveUpdates.length >= 1);

      const groupedDiff = await engine.loadGroupedSessionDiff("demo-linux", "demo-finished-session");
      assert.equal(groupedDiff.files.length, 1);
      assert.equal(groupedDiff.files[0]?.path, "src/welcome.ts");
      assert.equal(groupedDiff.byDir.length, 1);

      const dirView = await engine.listSessionDirectory("demo-linux", "demo-finished-session", "");
      assert.ok(dirView.entries.length >= 2);

      const fileDetail = await engine.readSessionFileDetail(
        "demo-linux",
        "demo-finished-session",
        "",
        "src/welcome.ts",
      );
      assert.equal(fileDetail.kind, "text");
      assert.ok(fileDetail.text.includes("renderGreeting"));

      const fileBytes = await engine.readWholeSessionFileBytes(
        "demo-linux",
        "demo-finished-session",
        "",
        "README.md",
      );
      assert.ok(new TextDecoder().decode(fileBytes).includes("Hello World"));

      const importables = await engine.listImportableCliSessions("demo-mac", "claude");
      assert.ok(importables.total >= 0);

      // 3. Answer pending question & verify turn completion
      const detailBefore = await engine.loadSessionDetail("demo-mac", "demo-question-session");
      assert.equal(detailBefore.pendingRequests.length, 1);
      const qReq = detailBefore.pendingRequests[0]!;
      await engine.answerMultiStepQuestions("demo-mac", "demo-question-session", qReq.requestId, [
        {
          itemId: qReq.questions[0]?.id ?? "greeting",
          selectedOptions: ["Hello, world!"],
          customText: "",
        },
      ]);
      await new Promise((r) => setTimeout(r, 950));
      const detailAfter = await engine.loadSessionDetail("demo-mac", "demo-question-session");
      assert.equal(detailAfter.session.status, "idle");

      // 4. Cross-Environment Session Migration stream
      const migProgress: MigrationProgressDto[] = [];
      await new Promise<void>((resolve, reject) => {
        engine.startSessionMigrationStream(
          {
            sourceSessionId: "demo-finished-session",
            targetMachineId: "demo-mac",
          },
          (p) => {
            migProgress.push(p);
          },
          (err) => {
            if (err) reject(new Error(err));
            else resolve();
          },
        );
      });
      assert.ok(migProgress.some((p) => p.phase === "completed" && p.newSessionId.length > 0));

      // 5. Collaboration, Web Publish, Environments, Storage, Folders, Grants, Profiles & Erase
      const sharing = engine.getSharingOverview();
      assert.equal(typeof sharing.available, "boolean");
      const shareLink = await engine.createCollaboratorInviteLink("demo-mac", "demo-question-session", "collaborator");
      assert.ok(shareLink.length > 0);
      const pubInfo = await engine.publishOrUpdateWebPage("demo-finished-session", true);
      assert.ok(pubInfo === null || pubInfo.url.length > 0);

      const machineDetail = engine.getMachineDetail("demo-mac");
      assert.ok(machineDetail !== null);
      assert.ok((machineDetail?.providers.length ?? 0) >= 2);
      const storage = await engine.loadMachineStorage("demo-mac", true);
      assert.ok(storage.diskTotalBytes >= 0);
      const folders = await engine.browseMachineFolders("demo-mac", "~", false);
      assert.ok(folders.folders.length >= 0);
      const repos = await engine.listRecentMachineRepos("demo-mac");
      assert.ok(repos.length >= 0);

      if (world.clients[0]) {
        const grantDetail = engine.getGrantDetail(world.clients[0].grantId);
        assert.ok(grantDetail !== null);
        assert.equal(grantDetail?.scope.isComplete, true);
      }

      const profiles = await engine.listProfiles();
      assert.ok(profiles.length >= 1);
      const eraseStatus = await engine.loadEraseStatus();
      assert.ok(Array.isArray(eraseStatus.items));
      const diag = await engine.getDiagnosticsText();
      assert.ok(diag.length > 0);

      // 6. HerController live state & sub-pages against DemoService
      await new Promise((r) => setTimeout(r, 120));
      const herState = engine.her.getState();
      assert.equal(herState.hasHerMachine, true);
      assert.equal(herState.botName, "Her");
      const reply = { ref: "r1", own: false, text: "quoted", partial: false, note: "", mark: false };
      assert.equal(await engine.her.sendMessage("  ", { quotes: [reply] }), false);
      const prompt = "Summarize today's progress";
      // Exercise the actual ArkTS data source with the List listener mounted for the entire turn.
      const her = fs.readFileSync(path.join(etsRootDir, "views/HerAndOfficeView.ets"), "utf8");
      const code = her.slice(her.indexOf("class HerConversationSource"), her.indexOf("// --- Main Exported"));
      const source = runInNewContext(stripTypeScriptTypes(code + "\nnew HerConversationSource()"));
      const rows: typeof herState.rows = [];
      const draw = (i: number) => { rows[i] = source.getData(i).item; };
      const listener = {
        onDataReloaded() {
          rows.length = source.totalCount();
          for (let i = 0; i < rows.length; i++) draw(i);
        },
        onDataChange: draw,
      };
      source.registerDataChangeListener(listener);
      const unsubscribe = engine.her.subscribe((state) => source.sync(state.rows));
      const sending = engine.her.sendMessage(prompt);
      assert.equal(rows.at(-1)?.kind, "sending");
      assert.equal(rows.at(-1)?.text, prompt);
      assert.equal(await sending, true);
      await new Promise((resolve) => setTimeout(resolve, 20));
      unsubscribe();
      assert.deepEqual(rows.slice(-2).map((row) => row.kind), ["user", "bot"]);
      assert.equal(rows.filter((row) => row.text === prompt).length, 1);
      assert.ok(rows.at(-1)?.text.includes(prompt));
      assert.ok(source.getData(rows.length - 2).version > 0, "same-ID sending row was replaced");
      source.unregisterDataChangeListener(listener);
      source.sync([]);
      assert.equal(rows.at(-1)?.kind, "bot");

      const routines = engine.her.getRoutines();
      assert.ok(Array.isArray(routines.active));
      const progressPosts = engine.her.getProgressPosts();
      assert.ok(Array.isArray(progressPosts));

      const deliverables = await engine.her.loadDeliverables("", "all");
      assert.ok(Array.isArray(deliverables.groups));

      const modelsSettings = await engine.her.loadModelsAndProviders();
      assert.ok(Array.isArray(modelsSettings.menuGroups));

      // Her sub-agents follow the main conversation until they get a model of their own; hers stays
      assert.equal(modelsSettings.subAgentModel, "");
      assert.equal(modelsSettings.subAgentNeedsUpdate, false);
      await engine.her.setSubAgentModel("anthropic/claude-opus-4-5", "max");
      const ownModel = await engine.her.loadModelsAndProviders();
      assert.equal(ownModel.subAgentModel, "anthropic/claude-opus-4-5");
      assert.equal(ownModel.subAgentThinking, "max");
      assert.ok(ownModel.subAgentThinkingLevels.includes("max"));
      assert.equal(ownModel.subAgentTrouble, "");
      assert.equal(ownModel.currentModel, modelsSettings.currentModel);
      await engine.her.setSubAgentModel("deepseek/deepseek-chat");
      assert.equal((await engine.her.loadModelsAndProviders()).subAgentTrouble, "noImages");
      await engine.her.setSubAgentModel("");
      assert.equal((await engine.her.loadModelsAndProviders()).subAgentModel, "");

      const connectors = await engine.her.loadConnectors();
      assert.equal(connectors.catalog.length, 25);

      const skills = await engine.her.loadSkills();
      assert.ok(Array.isArray(skills.systemSkills));

      const memory = await engine.her.loadMemory();
      assert.equal(typeof memory.text, "string");

      const channels = await engine.her.loadChannels();
      assert.ok(Array.isArray(channels.accounts));

      const webSearch = await engine.her.loadWebSearchSettings();
      assert.ok(Array.isArray(webSearch.sources));

      const browserSettings = await engine.her.loadBrowserSettings();
      assert.equal(typeof browserSettings.controlling, "boolean");

      // Web search source toggle writes web_search.disabled cleanly
      await engine.her.setSearchSourceEnabled("exa", false);
      const wsAfterDisable = await engine.her.loadWebSearchSettings();
      assert.equal(wsAfterDisable.sources.find((s) => s.id === "exa")?.enabled, false);
      await engine.her.setSearchSourceEnabled("exa", true);
      const wsAfterEnable = await engine.her.loadWebSearchSettings();
      assert.equal(wsAfterEnable.sources.find((s) => s.id === "exa")?.enabled, true);

      // Office review sorted groups, delText/insText without prefixes, and activity author
      const officeReview = await engine.her.loadOfficeReviewHistory(
        "her-main",
        "deliverables/quarterly-review.docx",
        "office-epoch-1",
      );
      assert.ok(officeReview.groups.length >= 1);
      assert.deepEqual(
        officeReview.groups.map((g) => g.id),
        [...officeReview.groups.map((g) => g.id)].sort(),
      );
      const firstGroupChanges = officeReview.groups[0]!.changes;
      assert.ok(firstGroupChanges.some((c) => c.delText.length > 0 && !c.delText.startsWith("− ")));
      assert.ok(firstGroupChanges.some((c) => c.insText.length > 0 && !c.insText.startsWith("+ ")));
      assert.ok(officeReview.activity.every((a) => a.author.length > 0 && a.headerText.startsWith(`v${a.revision} · `)));

      // Workbook watch returns latest revision
      const wbTile = await engine.her.openWorkbookTile(
        "her-main",
        "deliverables/metrics.xlsx",
        "Summary",
        1,
        1,
        "",
      );
      const watchedRev = await engine.her.watchWorkbook("her-main", wbTile.revision - 1);
      assert.equal(watchedRev, wbTile.revision);

      // Her mode composer catalog selects Her-enabled machine (demo-mac) & exposes Her models + reasoning
      const herCatalog = await engine.getComposerCatalog("demo-linux", "hello-world", true);
      assert.equal(herCatalog.machineId, "demo-mac");
      assert.equal(herCatalog.selectedProviderId, "her");
      assert.ok(herCatalog.providers.some((p) => p.instanceId === "her" && p.models.length >= 2));
      assert.ok(herCatalog.reasoningEfforts.length >= 2);

      // runDemoTask creates active session immediately on demo-mac and settles cleanly
      const liveTaskId = engine.runDemoTask();
      assert.ok(liveTaskId.length > 0);
      await new Promise((r) => setTimeout(r, 30));
      assert.ok(engine.snapshot().sessions.some((s) => s.sessionId === liveTaskId));

      const herStorage = await engine.her.loadStorageUsage();
      assert.ok(herStorage.totalBytes >= 0);
    } finally {
      engine.stop();
    }
  });

  test("covers parity fixes: pre-load reminders, limits, status mapping, search archive, fork, plan review & 5-lang Demo", async () => {
    loadAllSyncedStringTables();
    useLanguage(["en"]);

    // 1. Pre-watch empty world never flashes "Her isn't on"
    assert.deepEqual(
      computeReminders(emptyWorld, { guideState: "done", notificationsAllowed: true, hideSecondDevice: true, isDemo: false, putOff: [] }),
      [],
    );

    // 2. Sender label cleaning & Her client detection
    assert.equal(cleanClientDisplayLabel("Claude (claude.ai)"), "Claude");
    assert.equal(cleanClientDisplayLabel("ChatGPT (chatgpt.com)"), "ChatGPT");
    assert.equal(cleanClientDisplayLabel("Claude (unverified.example)"), "Claude (unverified.example)");
    const herClient = create(ClientSchema, { clientId: "c-her", label: "Her Worker", herMachineId: "m1" });
    const oauthClient = create(ClientSchema, { clientId: "c-claude", label: "Claude (claude.ai)" });
    assert.equal(resolveSenderLabel("c-her", [herClient, oauthClient]), "Her");
    assert.equal(resolveSenderLabel("c-claude", [herClient, oauthClient]), "Claude");

    // 3. AgentLimits relative agoText + Gemini suppression when windows are empty
    const nowSec = new Date(2026, 4, 10, 23, 30).getTime() / 1000;
    const limitMachines = [
      create(MachineSchema, {
        machineId: "m1",
        machineName: "Mac mini",
        online: true,
        status: create(MachineStatusSchema, {
          agents: [
            create(AgentStatusSchema, {
              name: "claude",
              available: true,
              loggedIn: true,
              limits: create(AgentLimitsSchema, {
                plan: "max",
                observedAt: create(TimestampSchema, { seconds: BigInt(nowSec - 120), nanos: 0 }),
              }),
            }),
            create(AgentStatusSchema, {
              name: "gemini",
              available: true,
              loggedIn: true,
              limits: create(AgentLimitsSchema, {
                observedAt: create(TimestampSchema, { seconds: BigInt(nowSec - 60), nanos: 0 }),
              }),
            }),
          ],
        }),
      }),
    ];
    limitMachines[0].status!.agents.push(create(AgentStatusSchema, {
      name: "antigravity", available: true,
      limits: { observedAt: { seconds: BigInt(nowSec - 7200) },
        windows: [{ minutes: 10080, resetsAt: { seconds: BigInt(nowSec + 7200) } }] },
    }));
    const quota = computeAgentLimits(limitMachines, nowSec).find((c) => c.agent === "antigravity")!;
    assert.doesNotMatch(quota.reportedByLine, /last known limits/);
    assert.match(quota.reportedByLine, /Mac mini/);
    assert.match(quota.bars[0].resetLabel, /^Resets /);
    assert.doesNotMatch(quota.bars[0].resetLabel, / · /);
    const later = computeAgentLimits(limitMachines, nowSec + 3600).find((c) => c.agent === "antigravity")!;
    assert.equal(quota.bars[0].resetLabel, "Resets Mon 01:30");
    assert.equal(later.bars[0].resetLabel, "Resets at 01:30");
    assert.equal(computeAgentLimits(limitMachines, nowSec + 7200).find((c) => c.agent === "antigravity")?.bars.length, 0);
    const limitCards = computeAgentLimits(limitMachines, nowSec);
    const claudeLim = limitCards.find((c) => c.agent === "claude")!;
    assert.ok(claudeLim.reportedByLine.includes("Mac mini"));
    assert.ok(claudeLim.observedText.includes("min"));
    const geminiLim = limitCards.find((c) => c.agent === "gemini")!;
    assert.equal(geminiLim.reportedByLine, "");
    assert.equal(geminiLim.observedText, "");

    // 4. HermeshEngine status/DTO mappings, fork beforeRunOrdinal, revise_plan, and createRootOnly signing batch
    const captured: {
      forkReq: ForkSessionRequest | null;
      respondReq: RespondRuntimeRequestRequest | null;
    } = { forkReq: null, respondReq: null };
    let signEmit: ((frame: ArrayBuffer) => void) | null = null;
    const mockTransport: FfiTransport = {
      unary: (method, reqBytes) => {
        if (method.endsWith("ForkSession")) {
          captured.forkReq = fromBinary(ForkSessionRequestSchema, reqBytes);
          const bytes = toBinary(
            ForkSessionResponseSchema,
            create(ForkSessionResponseSchema, {
              session: create(SessionSchema, { sessionId: "s-forked", machineId: "m1", projectId: "app" }),
            }),
          );
          return Promise.resolve(bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer);
        }
        if (method.endsWith("RespondRuntimeRequest")) {
          captured.respondReq = fromBinary(RespondRuntimeRequestRequestSchema, reqBytes);
          const bytes = toBinary(RespondRuntimeRequestResponseSchema, create(RespondRuntimeRequestResponseSchema));
          return Promise.resolve(bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer);
        }
        return Promise.resolve(new ArrayBuffer(0));
      },
      openStream: (method, _reqBytes, onFrame) => {
        if (method === "WatchSigningRequests") signEmit = onFrame;
        return 1;
      },
      closeStream: () => {},
    };

    const eng = HermeshEngine.createLive(mockTransport);
    try {
      const nowTs = create(TimestampSchema, { seconds: BigInt(Math.floor(Date.now() / 1000) - 180), nanos: 0 });
      const snap = eng.applyWatchEvent(
        create(WatchResponseSchema, {
          reset: true,
          status: create(GetStatusResponseSchema, {
            initialized: true,
            ownerId: "o_1",
            accountAvatarUrl: "https://example.com/avatar.png",
            erased: create(ErasedSchema, { eraseId: "e_1", by: "Mate 70", pending: ["m2"] }),
          }),
          machines: [
            create(MachineSchema, { machineId: "m1", machineName: "Studio", online: true }),
            create(MachineSchema, { machineId: "m2", machineName: "EmptyBox", online: true }),
          ],
          pairings: [
            create(PairingDetailsSchema, {
              code: "1111-2222-3333",
              kind: PairingKind.MACHINE,
              label: "BuildBox",
              hostname: "buildbox.local",
              custodian: "corp-it",
            }),
          ],
          sessions: [
            create(SessionSchema, {
              sessionId: "s-failed-idle",
              machineId: "m1",
              projectId: "api",
              title: "Deploy API",
              status: SessionStatus.IDLE,
              updatedAt: nowTs,
              progress: create(SessionProgressSchema, {
                lastFailure: create(FailureSchema, { kind: FailureKind.AGENT_CRASHED, message: "crashed" }),
              }),
            }),
            create(SessionSchema, {
              sessionId: "s-paused-queue",
              machineId: "m1",
              projectId: "api",
              title: "Queued Refactor",
              status: SessionStatus.QUEUED,
              queueHeld: true,
              updatedAt: nowTs,
            }),
            create(SessionSchema, {
              sessionId: "s-bg-idle",
              machineId: "m1",
              projectId: "api",
              title: "Dev Server Task",
              status: SessionStatus.IDLE,
              activeBackgroundCount: 1,
              updatedAt: nowTs,
              progress: create(SessionProgressSchema, { currentTool: "Bash: npm run dev" }),
            }),
            create(SessionSchema, {
              sessionId: "s-archived",
              machineId: "m1",
              projectId: "api",
              title: "Old Archived Migration",
              status: SessionStatus.ARCHIVED,
              updatedAt: nowTs,
            }),
          ],
        }),
      );

      assert.equal(snap.status.accountAvatarUrl, "https://example.com/avatar.png");
      assert.equal(snap.status.erasedBy, "Mate 70");
      assert.deepEqual(snap.status.erasedPending, ["m2"]);
      assert.equal(snap.pairings[0]?.hostname, "buildbox.local");
      assert.equal(snap.pairings[0]?.custodian, "corp-it");

      const failedCard = snap.sessions.find((s) => s.sessionId === "s-failed-idle")!;
      assert.equal(failedCard.status, "failed");
      assert.equal(failedCard.needsAttention, true);

      const pausedCard = snap.sessions.find((s) => s.sessionId === "s-paused-queue")!;
      assert.equal(pausedCard.status, "paused");
      assert.equal(pausedCard.needsAttention, true);

      const bgCard = snap.sessions.find((s) => s.sessionId === "s-bg-idle")!;
      assert.equal(bgCard.status, "running");

      // Session sections: alwaysActive, includeEmptyMachines for machine grouping, and subtitle format
      const machineSections = eng.getSessionSections(
        { grouping: "machine", sort: "created_asc", nest: true, showArchived: false },
        [],
        [],
      );
      assert.equal(machineSections.length, 2);
      assert.ok(machineSections.some((sec) => sec.id === "machine:m2" && sec.key === "m2" && sec.totalCount === 0));
      const bgRow = machineSections.flatMap((sec) => sec.rows).find((r) => r.sessionId === "s-bg-idle")!;
      assert.equal(bgRow.subtitle, "Bash: npm run dev · api · Studio");
      const failedRow = machineSections.flatMap((sec) => sec.rows).find((r) => r.sessionId === "s-failed-idle")!;
      assert.equal(failedRow.subtitle, "api · Studio");

      // Search excludes archived when statusFilter === "all" unless includeArchived === true
      const hitsNoArch = await eng.searchAllSessions("Archived", "all", "", "", "");
      assert.equal(hitsNoArch.length, 0);
      assert.equal(eng.countArchivedSearchMatches("Archived", "", "", ""), 1);
      const hitsWithArch = await eng.searchAllSessions("Archived", "all", "", "", "", true);
      assert.equal(hitsWithArch.length, 1);

      // forkFromTurn uses beforeRunOrdinal for turn > 0 and omits both for turn <= 0
      await eng.forkFromTurn("m1", "s-bg-idle", 3, "Fork Before 3");
      assert.equal(captured.forkReq?.beforeRunOrdinal, 3);
      assert.equal(captured.forkReq?.upToRunOrdinal, 0);

      await eng.forkFromTurn("m1", "s-bg-idle", 0, "Full Fork");
      assert.equal(captured.forkReq?.beforeRunOrdinal, 0);
      assert.equal(captured.forkReq?.upToRunOrdinal, 0);

      // decideRuntimeApproval supports "revise_plan"
      await eng.decideRuntimeApproval("m1", "s-bg-idle", "req-plan-1", "revise_plan", "Add rollback step");
      assert.equal(captured.respondReq?.approvePlan, false);
      assert.equal(captured.respondReq?.decline, false);
      assert.equal(captured.respondReq?.decision, 0);
      assert.equal(captured.respondReq?.feedback, "Add rollback step");

      // Settled PLAN_REVIEW & isMine in projectRichSessionDetail
      const richProj = create(SessionProjectionSchema, {
        session: create(SessionSchema, {
          sessionId: "s-plan",
          machineId: "m1",
          projectId: "api",
          status: SessionStatus.IDLE,
          pendingRequestId: "",
        }),
        items: [
          create(TurnItemSchema, {
            itemId: "it-1",
            sessionId: "s-plan",
            runId: "r1",
            seq: 1n,
            kind: TurnItemKind.USER_MESSAGE,
            status: "completed",
            actor: create(ActorSchema, { kind: ActorKind.OWNER, id: "owner" }),
            text: "Plan the migration",
          }),
          create(TurnItemSchema, {
            itemId: "it-2",
            sessionId: "s-plan",
            runId: "r1",
            seq: 2n,
            kind: TurnItemKind.RUNTIME_REQUEST,
            status: "completed",
            requestId: "pr-1",
          }),
        ],
        requests: [
          create(RuntimeRequestSchema, {
            requestId: "pr-1",
            sessionId: "s-plan",
            runId: "r1",
            kind: RuntimeRequestKind.PLAN_REVIEW,
            status: RuntimeRequestStatus.RESOLVED,
            resolvedDecision: 1,
            resolvedFeedback: "",
            resolvedBy: create(ActorSchema, { kind: ActorKind.OWNER, id: "owner" }),
            planReview: create(PlanReviewPayloadSchema, { planId: "p1", title: "Two-phase rollout" }),
          }),
        ],
      });
      const projected = projectRichSessionDetail(richProj, eng.getWorld(), undefined, {
        "src/a.ts": { exists: true }, "missing.ts": { exists: false },
      });
      assert.deepEqual(projected.resolvedFiles, ["src/a.ts"]);
      assert.equal(projected.pendingRequests.length, 0);
      const userStep = projected.steps.find((st) => st.kind === "user")!;
      assert.equal(userStep.isMine, true);
      const settledPlanStep = projected.steps.find((st) => st.kind === "settledPlanReview")!;
      assert.equal(settledPlanStep.settledPlanApproved, true);
      assert.equal(settledPlanStep.text, "Two-phase rollout");

      // SigningBatchDto.createRootOnly
      const batches: SigningBatchDto[] = [];
      eng.startWatching(() => {}, (b) => batches.push(b));
      const rootOnlyBytes = toBinary(
        SigningRequestSchema,
        create(SigningRequestSchema, {
          requestId: "req_create_root",
          batchId: "batch_create_root",
          createRootKey: true,
        }),
      );
      signEmit!(
        rootOnlyBytes.buffer.slice(rootOnlyBytes.byteOffset, rootOnlyBytes.byteOffset + rootOnlyBytes.byteLength) as ArrayBuffer,
      );
      await new Promise((r) => setTimeout(r, 200));
      assert.equal(batches.length, 1);
      assert.equal(batches[0]?.createRootOnly, true);
    } finally {
      eng.stop();
    }

    // 5. 5-language Demo Mode localization (zh-Hans, ja, ko, de, en)
    const demoEng = HermeshEngine.createDemo();
    try {
      await new Promise<void>((resolve) => {
        demoEng.startWatching(
          (snap) => {
            if (snap.loaded) resolve();
          },
          () => {},
        );
      });
      await new Promise((r) => setTimeout(r, 40));

      const seenMemories = new Set<string>();
      const seenSkillDescs = new Set<string>();
      for (const tag of ["zh-CN", "ja-JP", "ko-KR", "de-DE", "en-US"]) {
        selectLanguage([tag]);
        const expectedWorkspace = L("Demo Workspace");
        const st = await demoEng.client.getStatus();
        assert.equal(st.account, expectedWorkspace);
        const mem = await demoEng.her.loadMemory();
        assert.ok(mem.text.length > 10);
        seenMemories.add(mem.text);
        const skills = await demoEng.her.loadSkills();
        assert.ok(skills.userSkills.length >= 2 && skills.userSkills[0]!.description.length > 5);
        seenSkillDescs.add(skills.userSkills[0]!.description);
        const routine = await demoEng.her.loadRoutineDetail("rt-1");
        assert.ok(routine.name.length > 0 && routine.prompt.length > 0);
        const herView = await demoEng.loadHerView("demo-mac");
        assert.ok(herView.messages.length >= 2);
      }
      assert.equal(seenMemories.size, 5, "Expected distinct localized memory across 5 languages");
      assert.equal(seenSkillDescs.size, 5, "Expected distinct localized skill descriptions across 5 languages");
    } finally {
      demoEng.stop();
      useLanguage(["en"]);
    }
  });
});

describe("Harmony release safeguards", () => {
  test("default and release packaging reject missing credentials before building", () => {
    for (const env of [{}, { REQUIRE_SIGNED: "1" }]) {
      const result = spawnSync("bash", [path.join(appDir, "scripts/package-harmony.sh"), appDir, "1.0.0"], {
        env: { PATH: process.env.PATH, ...env },
        encoding: "utf8",
      });
      assert.equal(result.status, 1);
      assert.match(result.stderr, /signing credentials are not configured/);
    }
  });

  test("release ignores automation Wants while preserving normal links and notifications", () => {
    const source = fs.readFileSync(path.join(etsRootDir, "entryability/EntryAbility.ets"), "utf8");
    const script = stripTypeScriptTypes(source.replace(/^import .*;$/gm, "").replace("export default ", ""));
    const want = {
      uri: "hermesh://example",
      parameters: {
        e2e_setup_relay: "relay", e2e_setup_claim: "claim", e2e_join_relay: "join", e2e_join_owner: "owner",
        e2e_approve_machine: "machine", e2e_allow_no_pin: "1", hermesh_session: "session",
      },
    };
    for (const DEBUG of [false, true]) {
      const params = runInNewContext(script + "\nnew EntryAbility().extractWantParams(want)", {
        DEBUG, UIAbility: class {}, want,
      });
      assert.equal(params.deepLinkUri, want.uri);
      assert.equal(params.notifySessionId, "session");
      assert.equal(params.e2eAllowNoPin, DEBUG);
      assert.deepEqual(
        [params.e2eSetupRelay, params.e2eSetupClaim, params.e2eJoinRelay, params.e2eJoinOwner, params.e2eApproveMachine],
        DEBUG ? ["relay", "claim", "join", "owner", "machine"] : ["", "", "", "", ""],
      );
    }
  });

  // Mock HUKS surface (Node has no keystore) while exercising the real signing gate.
  function releaseSigner(enrolled: boolean, deleted: string[] = []) {
    const source = fs.readFileSync(path.join(etsRootDir, "security/HuksSigner.ets"), "utf8");
    const script = stripTypeScriptTypes(source.replace(/^import .*;$/gm, "").replace(/^export /gm, ""));
    const exportedSpki = new Uint8Array([4, 0x42, 0x43]);
    return runInNewContext(script + "\n({ signBatchWithHuks, confirmLocalDeviceOwner })", {
      DEBUG: false,
      bytesToHex: (bytes: Uint8Array) => Buffer.from(bytes).toString("hex"),
      keyId: () => "mock-key-id",
      L: String,
      huks: new Proxy({
        deleteKeyItem: async (alias: string) => { deleted.push(alias); },
        generateKeyItem: async () => {},
        exportKeyItem: async () => ({ outData: exportedSpki }),
        isKeyItemExist: async () => false,
      }, {
        get(target: Record<string, unknown>, prop: string) {
          if (prop in target) return target[prop];
          return new Proxy({}, { get: () => 1 });
        },
      }),
      cryptoFramework: {
        createRandom: () => ({ generateRandomSync: (n: number) => ({ data: crypto.randomBytes(n) }) }),
      },
      userAuth: {
        UserAuthType: { PIN: 1 },
        AuthTrustLevel: { ATL2: 2 },
        getAvailableStatus() {
          if (!enrolled) throw new Error("PIN unavailable");
        },
        getUserAuthInstance() {
          throw new Error("authentication cancelled");
        },
      },
    }) as {
      signBatchWithHuks(items: object[], title: string, bypass: boolean): Promise<Array<{ publicKey: Uint8Array }>>;
      confirmLocalDeviceOwner(title: string, bypass: boolean): Promise<boolean>;
    };
  }

  test("missing PIN blocks creation, signing and mixed batches even with a bypass request", async () => {
    const deleted: string[] = [];
    const signer = releaseSigner(false, deleted);
    for (const items of [[{ createRootKey: true }], [{}], [{ deleteRootKey: true }, { createRootKey: true }]]) {
      await assert.rejects(signer.signBatchWithHuks(items, "test", true), /DEVICE_LOCK_REQUIRED/);
    }
    await assert.rejects(signer.confirmLocalDeviceOwner("test", true), /DEVICE_LOCK_REQUIRED/);
    assert.deepEqual(deleted, []);
  });

  test("a deletion-only batch can clean up keys after PIN removal", async () => {
    const deleted: string[] = [];
    await releaseSigner(false, deleted).signBatchWithHuks([{ deleteRootKey: true, rootKeyId: "old" }], "", false);
    assert.ok(deleted.includes("hermesh.root.old"));
  });

  test("creating a root key needs no extra UserIAM prompt even with a PIN enrolled", async () => {
    // iOS RootKey.create needs no prompt; every later use gets a HUKS auth token. The mock's
    // getUserAuthInstance throws "authentication cancelled", so resolving proves it was not called.
    const results = await releaseSigner(true).signBatchWithHuks([{ createRootKey: true }], "test", false);
    assert.equal(results.length, 1);
    assert.deepEqual([...results[0]!.publicKey], [4, 0x42, 0x43]);
    const source = fs.readFileSync(path.join(etsRootDir, "security/HuksSigner.ets"), "utf8");
    const createBlock = source.slice(source.indexOf("if (item.createRootKey)"), source.indexOf("const resolved = await resolveExistingRootEcdsaKey"));
    assert.doesNotMatch(createBlock, /confirmLocalDeviceOwner|promptUserIamToken/);
    assert.ok(source.includes("if (!enrolled && !useE2eKey && items.some((item: SigningPayloadItem) => item.deleteRootKey !== true))"));
  });
});

describe("Drawer session tree", () => {
  function drawer(count: number, expanded: string[] = [], selected?: string) {
    const parent = create(SessionSchema, {
      sessionId: "parent", agent: "her", title: "PR 341", status: SessionStatus.RUNNING,
    });
    const children = Array.from({ length: count }, (_, i) => create(SessionSchema, {
      sessionId: `child-${i}`, agent: "codex", status: SessionStatus.IDLE,
      lineage: { relationship: "her", parentSessionId: parent.sessionId },
      updatedAt: { seconds: BigInt(100 - i) },
    }));
    return projectSessionSections(
      { ...emptyWorld, sessions: [parent, ...children] },
      { grouping: "status", sort: "default", nest: true, showArchived: false },
      new Set(), new Set(expanded), new Set(), selected,
    ).find((section) => section.id === "status:active" && section.key === "active")!.rows;
  }

  test("six tasks put Show more (1) after the five visible children, including a selected older task", () => {
    const rows = drawer(6, [], "child-5");
    assert.deepEqual(rows.map((row) => row.sessionId), ["parent", "child-0", "child-1", "child-2", "child-3", "child-5"]);
    assert.deepEqual(rows.filter((row) => row.moreChildrenAfter).map((row) =>
      [row.sessionId, row.parentSessionId, row.moreChildrenAfter]), [["child-5", "parent", 1]]);
    const all = drawer(6, [rows.at(-1)!.parentSessionId]);
    assert.equal(all.length, 7);
    assert.ok(all.every((row) => !row.moreChildrenAfter));
  });

  test("empty, collapsed and fully visible trees have no trailing child control", () => {
    for (const rows of [drawer(0), drawer(6, ["collapsed:parent"])]) {
      assert.deepEqual(rows.map((row) => row.sessionId), ["parent"]);
      assert.equal(rows[0].moreChildrenAfter, undefined);
    }
    assert.ok(drawer(5).every((row) => !row.moreChildrenAfter));
  });

  test("drawer child rows and Show more do not size a tree line against the scroll viewport", () => {
    const source = fs.readFileSync(path.join(etsRootDir, "views/SidebarView.ets"), "utf8");
    for (const builder of ["renderSessionTreeRow", "renderShowMoreRow"]) {
      const body = source.split("  " + builder + "(")[1]?.split("  @Builder")[0];
      assert.ok(body, builder);
      assert.doesNotMatch(body, /\.height\(['"]100%['"]\)/, builder);
    }
  });
});

describe("Sidebar and side chat parity", () => {
  async function demo() {
    const engine = HermeshEngine.createDemo();
    await new Promise<void>((resolve) => engine.startWatching((w) => {
      if (w.loaded && w.sessions.length) resolve();
    }, () => {}));
    return engine;
  }

  test("usage restores only matching filters while refreshing and bounds the cache", async () => {
    const engine = await demo();
    try {
      const first = await engine.queryUsageView("week", "agent", "", "", "", "");
      let cached = 0;
      const again = engine.queryUsageView("week", "agent", "", "", "", "", (view) => {
        assert.equal(view, first);
        cached++;
      });
      assert.equal(cached, 1);
      assert.notEqual(await again, first);
      for (let i = 0; i < 16; i++) {
        await engine.queryUsageView("week", "agent", "", "", "", String(i), (view) => assert.equal(view, null));
      }
      await engine.queryUsageView("week", "agent", "", "", "", "", (view) => assert.equal(view, null));
    } finally {
      engine.stop();
    }
  });

  test("side commands preserve normal messages and accept multiline questions", () => {
    assert.equal(sideCommand(" /btw  first\nsecond "), "first\nsecond");
    assert.equal(sideCommand("/side"), "");
    assert.equal(sideCommand("/sideways"), null);
    assert.equal(sideCommand("mention /btw"), null);
  });

  test("side subscription streams answers, marks seen, and leaves main read tracking alone", { timeout: 5000 }, async () => {
    const engine = await demo();
    try {
      const parent = "demo-question-session";
      const mid = "demo-mac";
      const id = await engine.openSideChat(parent);
      await engine.sendRichMessage(mid, id, "one");
      assert.equal(engine.sideChatInfo(parent)?.unread, true);
      let mainReadChanges = 0;
      engine.readTracker.beginViewing = () => { mainReadChanges++; };
      engine.readTracker.stopViewing = () => { mainReadChanges++; };
      let gotFirst!: () => void;
      let gotSecond!: () => void;
      const first = new Promise<void>((resolve) => { gotFirst = resolve; });
      const second = new Promise<void>((resolve) => { gotSecond = resolve; });
      const stream = engine.subscribeRichSessionDetail(mid, id, (detail) => {
        const count = detail.steps.filter((step) => step.kind === "agent").length;
        if (count === 1) gotFirst();
        if (count === 2) gotSecond();
      }, () => assert.fail("stream ended unexpectedly"));
      await first;
      assert.equal(engine.sideChatInfo(parent)?.unread, false);
      await engine.reportForegroundActivity(false);
      await engine.sendRichMessage(mid, id, "two");
      await second;
      assert.equal(engine.sideChatInfo(parent)?.unread, true);
      await engine.reportForegroundActivity(true);
      stream.close();
      assert.equal(mainReadChanges, 0);
      assert.equal(engine.sideChatInfo(parent)?.unread, false);
      await engine.sendRichMessage(mid, id, "three");
      assert.equal(engine.sideChatInfo(parent)?.unread, true);
    } finally {
      engine.stop();
    }
  });

  test("taking a side answer to the main draft preserves provenance through dispatch and reload", async () => {
    const engine = await demo();
    try {
      const parent = "demo-question-session";
      const mid = "demo-mac";
      const id = await engine.openSideChat(parent);
      await engine.sendRichMessage(mid, id, "review the change");
      const side = await engine.loadRichSessionDetail(mid, id);
      const answer = side.steps.find((step) => step.kind === "agent")!;
      const quote = sideAnswerQuote(answer.itemId, answer.text, false);
      assert.ok(quote.side && !quote.partial && !quote.own);
      const excerpt = sideAnswerQuote(answer.itemId, "😀".repeat(2010), false);
      assert.ok(excerpt.partial);
      assert.equal(excerpt.text, "😀".repeat(2000));
      await engine.sendRichMessage(mid, parent, "please apply", [], [quote]);
      const main = await engine.loadRichSessionDetail(mid, parent);
      const sent = main.steps.find((step) => step.text === "please apply");
      assert.deepEqual(sent?.quotes, [quote]);
    } finally {
      engine.stop();
    }
  });

  test("side updates retain earlier pages loaded during the subscription", { timeout: 5000 }, async () => {
    const engine = await demo();
    try {
      const mid = "demo-mac";
      const id = await engine.openSideChat("demo-question-session");
      await engine.sendRichMessage(mid, id, "earlier");
      await engine.sendRichMessage(mid, id, "current");
      const original = engine.client.getSession.bind(engine.client);
      engine.client.getSession = async (request) => {
        const result = await original(request);
        const page = result.projection!;
        page.items = request.beforeItemSeq ? page.items.slice(0, 2) : page.items.slice(2);
        page.hasEarlierItems = !request.beforeItemSeq;
        return result;
      };
      let initial!: (seq: string) => void;
      let updated!: (texts: string[]) => void;
      const ready = new Promise<string>((resolve) => { initial = resolve; });
      const fresh = new Promise<string[]>((resolve) => { updated = resolve; });
      const stream = engine.subscribeRichSessionDetail(mid, id, (detail) => {
        const texts = detail.steps.map((step) => step.text);
        if (texts.includes("current")) initial(detail.earliestItemSeq);
        if (texts.includes("new")) updated(texts);
      }, () => assert.fail("stream closed"));
      const page = await engine.loadRichSessionDetail(mid, id, await ready);
      assert.ok(page.steps.some((step) => step.text === "earlier"));
      await engine.sendRichMessage(mid, id, "new");
      assert.ok((await fresh).includes("earlier"));
      stream.close();
    } finally {
      engine.stop();
    }
  });

  test("side questions stay out of the parent and session list, can be forked and cleared", async () => {
    const engine = await demo();
    try {
      const parent = "demo-question-session";
      const mid = "demo-mac";
      const before = await engine.loadRichSessionDetail(mid, parent);
      assert.equal(engine.sideChatInfo("demo-shared-session"), null);
      await assert.rejects(engine.openSideChat("demo-shared-session"));
      const id = await engine.openSideChat(parent);
      assert.notEqual(id, parent);
      assert.equal(await engine.openSideChat(parent), id);
      await engine.sendRichMessage(mid, id, "aside");
      const side = await engine.loadRichSessionDetail(mid, id);
      assert.ok(side.steps.some((step) => step.text === "aside"));
      assert.ok(side.steps.some((step) => step.kind === "agent"));
      assert.equal(engine.sideChatInfo(parent)?.unread, true);
      assert.ok(!engine.snapshot().sessions.some((s) => s.sessionId === id));
      const fork = await engine.forkFromTurn(mid, id, 0, "");
      assert.ok(fork && fork !== id && fork !== parent);
      await engine.deleteSession(mid, id);
      assert.equal(engine.sideChatInfo(parent)?.id, "");
      const after = await engine.loadRichSessionDetail(mid, parent);
      assert.deepEqual(after.steps.map((s) => s.text), before.steps.map((s) => s.text));
    } finally {
      engine.stop();
    }
  });
});

describe("Multi-Her conversation routing & isolation", () => {
  test("propagates providerSessionRef and isolates HerController conversations with convEpoch & awaitingRef", async () => {
    const toBuf = (u8: Uint8Array): ArrayBuffer =>
      u8.buffer.slice(u8.byteOffset, u8.byteOffset + u8.byteLength) as ArrayBuffer;
    const openedCalls: Array<{ conversation?: string; reply: (sessionId: string, text: string) => void }> = [];
    let nextSid = 1;
    const transport: FfiTransport = {
      async unary() {
        return new ArrayBuffer(0);
      },
      openStream(method, reqBytes, onFrame) {
        const sid = nextSid++;
        if (method === "HerOpen") {
          const req = fromBinary(HerOpenRequestSchema, reqBytes);
          const firstSetup = req.open?.setup[0];
          const firstMethod = firstSetup?.method;
          if (firstMethod === "bots/subscribe") {
            const payload = new TextEncoder().encode(
              JSON.stringify({ bots: [{ id: "her-bot", name: "Her", default: true }] }),
            );
            const models = new TextEncoder().encode(JSON.stringify({ models: [{ id: "m1", available: true }] }));
            queueMicrotask(() => {
              onFrame(
                toBuf(
                  toBinary(
                    OpenEventSchema,
                    create(OpenEventSchema, {
                      kind: {
                        case: "opened",
                        value: {
                          connectionId: "env-conn",
                          responses: [{ result: payload }, { result: models }],
                        },
                      },
                    }),
                  ),
                ),
              );
            });
          } else if (firstMethod === "bots/open") {
            const params = JSON.parse(new TextDecoder().decode(firstSetup!.params)) as {
              conversation?: string;
            };
            openedCalls.push({
              conversation: params.conversation,
              reply: (sessionId, text) => {
                const snap = {
                  session_id: sessionId,
                  resume_epoch: `ep-${sessionId}`,
                  snapshot: {
                    session: {
                      session_id: sessionId,
                      cwd: "~",
                      session_file: "",
                      model: "m1",
                      thinking: "default",
                      permission_mode: "auto",
                      context_window: 200000,
                      archived: false,
                    },
                    last_seq: 1,
                    transcript: {
                      items: [
                        {
                          type: "message",
                          message_id: `m-${sessionId}`,
                          message: {
                            role: "user",
                            ts: 1700000000000,
                            content: [{ type: "text", text }],
                          },
                        },
                      ],
                    },
                    queued: [],
                    agents: [],
                  },
                };
                onFrame(
                  toBuf(
                    toBinary(
                      OpenEventSchema,
                      create(OpenEventSchema, {
                        kind: {
                          case: "opened",
                          value: {
                            connectionId: `conv-${sessionId}`,
                            responses: [{ result: new TextEncoder().encode(JSON.stringify(snap)) }],
                          },
                        },
                      }),
                    ),
                  ),
                );
              },
            });
          }
        }
        return sid;
      },
      closeStream() {},
    };

    const machine = create(MachineSchema, {
      machineId: "m1",
      machineName: "Mac",
      online: true,
      her: { enabled: true, running: true, modelReady: true },
    });
    const her1 = create(SessionSchema, {
      sessionId: "her-s1",
      machineId: "m1",
      agent: "her",
      title: "First Her",
      providerSessionRef: "conv-alpha",
      status: SessionStatus.IDLE,
    });
    const her2 = create(SessionSchema, {
      sessionId: "her-s2",
      machineId: "m1",
      agent: "her",
      title: "Second Her",
      providerSessionRef: "conv-beta",
      status: SessionStatus.IDLE,
    });
    const herPending = create(SessionSchema, {
      sessionId: "her-s3",
      machineId: "m1",
      agent: "her",
      title: "Pending Her",
      providerSessionRef: "",
      offlineQueued: true,
      status: SessionStatus.RUNNING,
    });

    const engine = HermeshEngine.createLive(transport);
    try {
      const snap = engine.applyWatchEvent(
        create(WatchResponseSchema, {
          reset: true,
          machines: [machine],
          sessions: [her1, her2, herPending],
        }),
      );
      assert.equal(snap.sessions.find((s) => s.sessionId === "her-s1")?.providerSessionRef, "conv-alpha");
      assert.equal(snap.sessions.find((s) => s.sessionId === "her-s2")?.providerSessionRef, "conv-beta");
      assert.equal(snap.sessions.find((s) => s.sessionId === "her-s3")?.offlineQueued, true);

      const rows = projectSessionSections(
        engine.getWorld(),
        { grouping: "status", sort: "default", nest: true, showArchived: false },
        new Set(),
        new Set(),
        new Set(),
      ).flatMap((s) => s.rows);
      assert.equal(rows.find((r) => r.sessionId === "her-s1")?.providerSessionRef, "conv-alpha");
      assert.equal(rows.find((r) => r.sessionId === "her-s2")?.providerSessionRef, "conv-beta");

      // Wait for bots/subscribe microtask to open env stream
      await new Promise((r) => setTimeout(r, 10));
      openedCalls.length = 0;

      // Open conv-alpha, then switch to conv-beta BEFORE conv-alpha's bots/open replies
      engine.her.openConversation("m1", "conv-alpha", false, "her-s1");
      assert.equal(openedCalls.length, 1);
      assert.equal(openedCalls[0]!.conversation, "conv-alpha");

      engine.her.openConversation("m1", "conv-beta", false, "her-s2");
      assert.equal(openedCalls.length, 2);
      assert.equal(openedCalls[1]!.conversation, "conv-beta");

      // Delayed stale reply for conv-alpha must be ignored by convEpoch
      openedCalls[0]!.reply("sess-alpha", "stale alpha message");
      assert.equal(engine.her.getState().rows.length, 0);

      // Reply for conv-beta populates state
      openedCalls[1]!.reply("sess-beta", "beta message");
      await new Promise((r) => setTimeout(r, 10));
      assert.equal(engine.her.getState().conversationId, "conv-beta");
      assert.ok(engine.her.getState().rows.some((r) => r.text.includes("beta message")));

      // Opening a newly-created Her session with empty providerSessionRef must NOT fall back to main ("")
      openedCalls.length = 0;
      engine.her.openConversation("m1", "", true, "her-s3");
      assert.equal(openedCalls.length, 0);
      assert.equal(engine.her.getState().awaitingConversation, true);
      assert.equal(engine.her.getState().rows.length, 0);

      // Once Watch delivers providerSessionRef for her-s3, HerController opens it automatically
      const herResolved = create(SessionSchema, { ...herPending, providerSessionRef: "conv-gamma" });
      engine.applyWatchEvent(create(WatchResponseSchema, { sessions: [herResolved] }));
      assert.equal(openedCalls.length, 1);
      assert.equal(openedCalls[0]!.conversation, "conv-gamma");
      assert.equal(engine.her.getState().awaitingConversation, false);

      // selectMachine resets back to main conversation ("")
      openedCalls.length = 0;
      engine.her.selectMachine("m1");
      assert.equal(engine.her.getState().conversationId, "");
      assert.equal(openedCalls.length, 1);
      assert.equal(openedCalls[0]!.conversation, undefined);
    } finally {
      engine.stop();
    }
  });

  test("UI entrypoints route Her sessions by sessionId instead of hijacking to openRoot('Her')", () => {
    const overview = fs.readFileSync(path.join(etsRootDir, "views/SidebarView.ets"), "utf8");
    const openTreeBody = overview.split("  private openTreeRow(")[1]?.split("  private ")[0] ?? "";
    assert.ok(openTreeBody);
    assert.doesNotMatch(openTreeBody, /openRoot\(['"]Her['"]\)/);

    const hub = fs.readFileSync(path.join(etsRootDir, "views/NewSessionView.ets"), "utf8");
    assert.match(openTreeBody, /openSessionById\(row.sessionId, row.machineId/);
    const openHitBody = hub.split("  private openHit(")[1]?.split("  private ")[0] ?? "";
    assert.ok(openHitBody);
    assert.doesNotMatch(openHitBody, /openRoot\(['"]Her['"]\)/);

    const model = fs.readFileSync(path.join(etsRootDir, "model/AppModel.ets"), "utf8");
    assert.doesNotMatch(model, /isPrimaryHerConversation/);
    assert.match(model, /setConversation\('', false, ''\)/);

    const indexSrc = fs.readFileSync(path.join(etsRootDir, "pages/Index.ets"), "utf8");
    assert.match(indexSrc, /isHerSessionId\(/);
    assert.match(indexSrc, /sessionId:\s*sid/);
  });
});

describe("Session list loading performance safeguards", () => {
  test("Watch skips diskFreeBytes-only machine ticks and auto-reconnects on stream end", async () => {
    const toBuf = (u8: Uint8Array): ArrayBuffer =>
      u8.buffer.slice(u8.byteOffset, u8.byteOffset + u8.byteLength) as ArrayBuffer;
    let watchOpens = 0;
    let nextSid = 1;
    let pushFrame!: (ev: ReturnType<typeof create<typeof WatchResponseSchema>>) => void;
    let endStream!: (err: string) => void;
    const transport: FfiTransport = {
      async unary() {
        return new ArrayBuffer(0);
      },
      openStream(method, _req, onFrame, onEnd) {
        const sid = nextSid++;
        if (method === "Watch") {
          watchOpens += 1;
          pushFrame = (ev) => onFrame(toBuf(toBinary(WatchResponseSchema, ev)));
          endStream = onEnd;
        }
        return sid;
      },
      closeStream() {},
    };

    const engine = HermeshEngine.createLive(transport);
    try {
      let worldEmissions = 0;
      engine.startWatching(
        () => {
          worldEmissions += 1;
        },
        () => {},
      );
      assert.equal(watchOpens, 1);

      const baseMachine = create(MachineSchema, {
        machineId: "m1",
        machineName: "Mac",
        online: true,
        status: create(MachineStatusSchema, { name: "Mac", diskFreeBytes: 1000n }),
      });
      pushFrame(create(WatchResponseSchema, { reset: true, machines: [baseMachine] }));
      assert.equal(worldEmissions, 1);

      // 10 consecutive diskFreeBytes-only ticks should NOT emit redundant snapshots
      for (let i = 1; i <= 10; i++) {
        pushFrame(
          create(WatchResponseSchema, {
            machines: [
              create(MachineSchema, {
                machineId: "m1",
                machineName: "Mac",
                online: true,
                status: create(MachineStatusSchema, { name: "Mac", diskFreeBytes: BigInt(1000 + i) }),
              }),
            ],
          }),
        );
      }
      assert.equal(worldEmissions, 1);

      // Meaningful machine change (offline) must emit immediately
      pushFrame(
        create(WatchResponseSchema, {
          machines: [create(MachineSchema, { machineId: "m1", machineName: "Mac", online: false })],
        }),
      );
      assert.equal(worldEmissions, 2);

      // Closing watch stream triggers automatic reconnect
      endStream("fell behind");
      await new Promise((r) => setTimeout(r, 600));
      assert.equal(watchOpens, 2);
    } finally {
      engine.stop();
    }
  });

  test("installArkJsPolyfills delegates TextEncoder/TextDecoder to native host constructors", () => {
    const g = globalThis as Record<string, unknown>;
    const origEnc = g.TextEncoder;
    const origDec = g.TextDecoder;
    let encCalls = 0;
    let decCalls = 0;

    class MockArkEncoder {
      encodeInto(str: string): Uint8Array {
        encCalls += 1;
        return new Uint8Array(Buffer.from(str, "utf8"));
      }
    }
    class MockArkDecoder {
      decodeToString(bytes: Uint8Array): string {
        decCalls += 1;
        return Buffer.from(bytes).toString("utf8");
      }
    }

    try {
      installArkJsPolyfills({ TextEncoder: MockArkEncoder, TextDecoder: MockArkDecoder });
      const encoded = new TextEncoder().encode("你好 Hermesh");
      const decoded = new TextDecoder("utf-8").decode(encoded);
      assert.equal(decoded, "你好 Hermesh");
      assert.equal(encCalls, 1);
      assert.equal(decCalls, 1);
    } finally {
      g.TextEncoder = origEnc;
      g.TextDecoder = origDec;
    }
  });

  test("AppModel, PushManager and session lists guard against Watch storms, sync fsync and eager rendering", () => {
    const model = fs.readFileSync(path.join(etsRootDir, "model/AppModel.ets"), "utf8");
    assert.match(model, /coreStartAsync/);
    assert.match(model, /seedInitial/);
    assert.match(model, /networkSignatureFromCapabilities/);
    assert.match(model, /scheduleSaveCachedWorld/);
    assert.doesNotMatch(model, /this\.saveCachedWorld\(/);

    const push = fs.readFileSync(path.join(etsRootDir, "push/PushManager.ets"), "utf8");
    assert.match(push, /pushSetupInFlight/);
    assert.match(push, /lastRegisteredToken/);

    const overview = fs.readFileSync(path.join(etsRootDir, "views/SidebarView.ets"), "utf8");
    assert.match(overview, /LazyForEach\(\s*this\.drawerDataSource/);
    const environments = fs.readFileSync(path.join(etsRootDir, "views/EnvironmentsPane.ets"), "utf8");
    const timer = environments.split("private ensureCometTimer()")[1]?.split("\n  }")[0] ?? "";
    assert.match(timer, /this.drawLinkMapCanvas/);
    assert.doesNotMatch(timer, /getLinkMap|refreshMap/);
  });
});

describe("Logo & brand asset parity", () => {
  test("app_icon.png is high-res composited on #0F0F14 and brand_wordmark.svg has normalized origin", () => {
    for (const rel of [
      "AppScope/resources/base/media/app_icon.png",
      "entry/src/main/resources/base/media/app_icon.png",
    ]) {
      const png = fs.readFileSync(path.join(appDir, rel));
      assert.equal(png.subarray(0, 8).toString("hex"), "89504e470d0a1a0a", rel);
      const width = png.readUInt32BE(16);
      const height = png.readUInt32BE(20);
      assert.ok(width >= 512 && height >= 512, `${rel} too small: ${width}x${height}`);
    }

    const colorJson = JSON.parse(
      fs.readFileSync(path.join(appDir, "entry/src/main/resources/base/element/color.json"), "utf8"),
    ) as { color: Array<{ name: string; value: string }> };
    const startBg = colorJson.color.find((c) => c.name === "start_window_background")?.value;
    assert.equal(startBg?.toUpperCase(), "#0F0F14");

    const wordmark = fs.readFileSync(
      path.join(appDir, "entry/src/main/resources/rawfile/icons/brand_wordmark.svg"),
      "utf8",
    );
    assert.match(wordmark, /viewBox="0 0 392\.953 70\.183"/);
    assert.match(wordmark, /width="392\.953"/);
    assert.match(wordmark, /height="70\.183"/);

    const theme = fs.readFileSync(path.join(etsRootDir, "design/Theme.ets"), "utf8");
    assert.match(theme, /this\.isDark \? BlendMode\.PLUS : BlendMode\.MULTIPLY/);
    const agentLogoBody = theme.split("export struct AgentLogoView")[1]?.split("export struct ")[0] ?? "";
    assert.ok(agentLogoBody);
    assert.match(agentLogoBody, /\.backgroundColor\('#FFFFFF'\)/);

    for (const rel of [
      "AppScope/resources/base/media/layered_image.json",
      "entry/src/main/resources/base/media/layered_image.json",
    ]) {
      const layered = JSON.parse(fs.readFileSync(path.join(appDir, rel), "utf8")) as {
        "layered-image": { background: string; foreground: string };
      };
      assert.equal(layered["layered-image"].background, "$media:icon_background");
      assert.equal(layered["layered-image"].foreground, "$media:icon_foreground");
    }
  });
});

describe("Session detail speed, native SymbolGlyph & parity regressions", () => {
  test("buildMarkdownBlocks caches parsed AST blocks by input text", () => {
    let parseCalls = 0;
    const fakeParser = (utf8: Uint8Array): ArrayBuffer => {
      parseCalls += 1;
      // Document(0, 1 child) -> Paragraph(6, 1 child) -> Text(9, literal=utf8, 0 children)
      const buf = new ArrayBuffer(4 * 6 + 4 * 6 + 4 * 6 + utf8.byteLength);
      const dv = new DataView(buf);
      const u8 = new Uint8Array(buf);
      let p = 0;
      const w32 = (v: number) => { dv.setInt32(p, v, true); p += 4; };
      // Document
      w32(0); w32(0); w32(0); w32(-1); w32(-1); w32(1);
      // Paragraph
      w32(6); w32(0); w32(0); w32(-1); w32(-1); w32(1);
      // Text
      w32(9); w32(0); w32(0); w32(utf8.byteLength); u8.set(utf8, p); p += utf8.byteLength; w32(-1); w32(0);
      return buf;
    };
    const sample = "Unique cached markdown paragraph " + Date.now();
    const first = buildMarkdownBlocks(sample, fakeParser);
    const second = buildMarkdownBlocks(sample, fakeParser);
    assert.equal(parseCalls, 1);
    assert.equal(first, second);
    assert.equal(first.length, 1);
  });

  test("subscribeRichSessionDetail uses compact=true, itemLimit=80, cachedOnly fast path and skips remote GetSession when up-to-date", async () => {
    const getSessionCalls: Array<{ compact: boolean; itemLimit: number; cachedOnly: boolean }> = [];
    const sessProto = create(SessionSchema, {
      sessionId: "sess-fast",
      machineId: "m1",
      projectId: "proj-a",
      agent: "codex",
      title: "Fast session",
      status: SessionStatus.IDLE,
      progress: create(SessionProgressSchema, { lastEventSeq: 12n }),
    });
    const proj = create(SessionProjectionSchema, {
      session: sessProto,
      items: [
        create(TurnItemSchema, {
          seq: 12n,
          kind: TurnItemKind.USER_MESSAGE,
          text: "hello",
        }),
      ],
    });

    const mockTransport = {
      async unary(): Promise<ArrayBuffer> {
        return new ArrayBuffer(0);
      },
      openStream(): number {
        return 1;
      },
      closeStream(): void {},
    };

    const engine = HermeshEngine.createLive(mockTransport);
    const client = (engine as unknown as {
      client: {
        getSession: (
          req: { machineId: string; sessionId: string; compact?: boolean; itemLimit?: number; cachedOnly?: boolean }
        ) => Promise<{ projection: typeof proj }>;
      };
      worldState: typeof emptyWorld;
    });
    client.worldState = {
      ...emptyWorld,
      loaded: true,
      status: create(GetStatusResponseSchema, { initialized: true, relayConnected: true }),
      sessions: [sessProto],
    };
    client.client.getSession = async (req) => {
      getSessionCalls.push({
        compact: req.compact === true,
        itemLimit: req.itemLimit ?? 0,
        cachedOnly: req.cachedOnly === true,
      });
      return { projection: proj };
    };

    const emitted: number[] = [];
    let latest: unknown;
    const h1 = engine.subscribeRichSessionDetail("m1", "sess-fast", (d) => {
      latest = d;
      emitted.push(d.steps.length);
    });
    await new Promise((r) => setTimeout(r, 30));
    h1.close();

    assert.ok(getSessionCalls.length >= 1);
    assert.equal(getSessionCalls[0].cachedOnly, true);
    assert.equal(getSessionCalls[0].compact, true);
    assert.equal(getSessionCalls[0].itemLimit, 80);
    // Because worldState.lastEventSeq (12) <= cached proj progress.lastEventSeq (12) and session is IDLE, remote GetSession is skipped!
    assert.equal(getSessionCalls.length, 1);

    // Re-opening immediately emits synchronously from cachedProjections before any async call.
    let syncEmitted = false;
    const h2 = engine.subscribeRichSessionDetail("m1", "sess-fast", (detail) => {
      assert.equal(detail, latest);
      syncEmitted = true;
    });
    assert.equal(syncEmitted, true);
    assert.equal(await engine.cachedHerPrompt("m1", "sess-fast"), "hello");
    assert.equal(getSessionCalls.at(-1)?.cachedOnly, true);
    h2.close();
    engine.stop();
  });

  test("HerController caches live conversations across switches and blocks sendMessage while awaitingConversationRef", async (t) => {
    let mainSession = "sess-main";
    const frames = new Map<string, (frame: ArrayBuffer) => void>();
    const openCalls: string[] = [];
    const sendCalls: string[] = [];
    const readCalls: string[] = [];
    let nextSid = 1;
    const transport = {
      async unary(method: string, bytes: Uint8Array): Promise<ArrayBuffer> {
        if (method.endsWith("HerCall")) {
          const command = fromBinary(HerCallRequestSchema, bytes).call?.request;
          if (command?.method === "bots/read") readCalls.push(new TextDecoder().decode(command.params));
        }
        if (method === "HerSend") {
          return toBinary(HerSendResponseSchema, create(HerSendResponseSchema, { delivered: true })).slice().buffer;
        }
        if (method.endsWith("/HerConsole")) {
          sendCalls.push(method);
        }
        return new ArrayBuffer(0);
      },
      openStream(
        method: string,
        reqBytes: Uint8Array,
        onFrame: (frame: ArrayBuffer) => void,
      ): number {
        const sid = nextSid++;
        if (method === "HerOpen") {
          const req = fromBinary(HerOpenRequestSchema, reqBytes);
          const firstCmd = req.open?.setup[0];
          if (firstCmd?.method === "bots/subscribe") {
            frames.set("env", onFrame);
            const bots = new TextEncoder().encode(
              JSON.stringify({ bots: [{ id: "bot-1", name: "Her", default: true }] }),
            );
            const models = new TextEncoder().encode(JSON.stringify({ models: [{ id: "m1", available: true }] }));
            queueMicrotask(() => {
              const ev = create(OpenEventSchema, {
                kind: {
                  case: "opened",
                  value: {
                    connectionId: "env-conn",
                    responses: [{ result: bots }, { result: models }],
                  },
                },
              });
              const b = toBinary(OpenEventSchema, ev);
              onFrame(b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength));
            });
          } else if (firstCmd?.method === "bots/open") {
            const params = JSON.parse(new TextDecoder().decode(firstCmd.params)) as { conversation?: string };
            const conv = params.conversation || "main";
            frames.set(conv, onFrame);
            openCalls.push(conv);
            const snap = {
              session_id: conv === "main" ? mainSession : `sess-${conv}`,
              resume_epoch: `ep-${conv}`,
              snapshot: {
                session: {
                  session_id: conv === "main" ? mainSession : `sess-${conv}`,
                  cwd: "~",
                  session_file: "",
                  model: "m1",
                  thinking: "default",
                  permission_mode: "auto",
                  context_window: 200000,
                  archived: false,
                },
                last_seq: 1,
                transcript: {
                  items: [
                    {
                      type: "message",
                      message_id: `m-${conv}`,
                      message: {
                        role: "user",
                        ts: 1700000000000,
                        content: [{ type: "text", text: `hi from ${conv}` }],
                      },
                    },
                  ],
                },
                queued: [],
                agents: [],
              },
            };
            queueMicrotask(() => {
              const ev = create(OpenEventSchema, {
                kind: {
                  case: "opened",
                  value: {
                    connectionId: `conn-${conv}`,
                    responses: [{ result: new TextEncoder().encode(JSON.stringify(snap)) }],
                  },
                },
              });
              const b = toBinary(OpenEventSchema, ev);
              onFrame(b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength));
            });
          }
        }
        return sid;
      },
      closeStream(): void {},
    };

    const engine = HermeshEngine.createLive(transport);
    const ctrl = engine.her;
    const m = create(MachineSchema, {
      machineId: "m1",
      machineName: "Mac",
      online: true,
      her: { enabled: true, running: true, modelReady: true },
    });
    engine.applyWatchEvent(create(WatchResponseSchema, { reset: true, machines: [m] }));
    await new Promise((r) => setTimeout(r, 20));
    assert.deepEqual(openCalls, ["main"]);

    // P1-26: a live subscription alone must not consume unread messages.
    const notifyUnread = async () => {
      const params = new TextEncoder().encode(JSON.stringify({ bots: [{ id: "bot-1", default: true, unread: 2 }] }));
      frames.get("env")!(toBinary(OpenEventSchema, create(OpenEventSchema, {
        kind: { case: "notification", value: { method: "bots/changed", params } },
      })).slice().buffer);
      await new Promise((resolve) => setTimeout(resolve, 10));
    };
    await notifyUnread();
    assert.equal(readCalls.length, 0);
    ctrl.setConversationVisible(true);
    await notifyUnread();
    assert.deepEqual(readCalls.map((s) => JSON.parse(s).bot_id), ["bot-1", "bot-1"]);
    ctrl.setBackgrounded(true);
    await notifyUnread();
    assert.equal(readCalls.length, 2);
    ctrl.setBackgrounded(false);
    assert.equal(readCalls.length, 3);

    // Open secondary Her conversation -> opens once
    ctrl.openConversation("m1", "conv-A", false, "sess-A");
    await new Promise((r) => setTimeout(r, 20));
    assert.deepEqual(openCalls, ["main", "conv-A"]);

    await notifyUnread();
    assert.equal(readCalls.length, 3);
    // A background conversation still receives messages and delegated work.
    for (const event of [
      { seq: 2, ts: 2000, type: "message_completed", message_id: "next",
        message: { role: "user", content: [{ type: "text", text: "next message" }], ts: 2000 } },
      { seq: 3, ts: 3000, type: "agent_started", agent_id: "a", name: "worker",
        description: "review", session_file: "/a.jsonl", call_id: "call" },
    ]) {
      const params = new TextEncoder().encode(JSON.stringify({ session_id: "sess-main", event }));
      const bytes = toBinary(OpenEventSchema, create(OpenEventSchema, {
        kind: { case: "notification", value: { method: "session/event", params } },
      }));
      frames.get("main")!(bytes.slice().buffer);
    }
    await new Promise((r) => setTimeout(r, 20));
    assert.equal(ctrl.getProgressPosts().length, 0);

    // Switch back to main -> restores from convCache without another HerOpen!
    ctrl.setConversation("", false, "");
    await new Promise((r) => setTimeout(r, 20));
    assert.deepEqual(openCalls, ["main", "conv-A"]);
    assert.ok(ctrl.getState().rows.some((r) => r.text.includes("hi from main")));

    assert.ok(ctrl.getState().rows.some((row) => row.text === "next message"));
    assert.equal(ctrl.getProgressPosts()[0]?.agentId, "a");
    assert.deepEqual(ctrl.getState().busyAgentNames, ["review"]);

    // Switch to conv-A again -> also served from convCache!
    ctrl.openConversation("m1", "conv-A", false, "sess-A");
    await new Promise((r) => setTimeout(r, 20));
    assert.deepEqual(openCalls, ["main", "conv-A"]);
    assert.ok(ctrl.getState().rows.some((r) => r.text.includes("hi from conv-A")));

    // Her can clear its main session without replacing the bot. Do not keep the cached old stream.
    mainSession = "sess-replaced";
    const notify = (stream: string, method: string, payload: unknown) => {
      const params = new TextEncoder().encode(JSON.stringify(payload));
      frames.get(stream)!(toBinary(OpenEventSchema, create(OpenEventSchema, {
        kind: { case: "notification", value: { method, params } },
      })).slice().buffer);
    };
    notify("env", "bots/changed", { bots: [{ id: "bot-1", default: true, session_id: mainSession }] });
    await new Promise((resolve) => setTimeout(resolve, 0));
    assert.deepEqual(openCalls, ["main", "conv-A"]);
    ctrl.setConversation("");
    await new Promise((resolve) => setTimeout(resolve, 0));
    assert.deepEqual(openCalls, ["main", "conv-A", "main"]);
    const received: string[] = [];
    const unsubscribe = ctrl.subscribe((state) => { received.push(state.rows.at(-1)?.text ?? ""); });
    notify("main", "session/event", { session_id: mainSession, event: {
      seq: 2, ts: 1700000004000, type: "message_completed", message_id: "fresh",
      message: { role: "user", content: [{ type: "text", text: "fresh" }], ts: 1700000004000 },
    } });
    await new Promise((resolve) => setTimeout(resolve, 0));
    assert.equal(received.at(-1), "fresh");
    mainSession = "sess-active";
    notify("env", "bots/changed", { bots: [{ id: "bot-1", default: true, session_id: mainSession }] });
    await new Promise((resolve) => setTimeout(resolve, 0));
    assert.deepEqual(openCalls, ["main", "conv-A", "main", "main"]);
    unsubscribe();

    // While awaitingConversationRef is true, sendMessage must reject without leaking into main Her!
    ctrl.openConversation("m1", "", true, "sess-pending");
    const sent = await ctrl.sendMessage("should not leak");
    assert.equal(sent, false);
    assert.equal(sendCalls.length, 0);

    ctrl.openConversation("m1", "conv-A", false, "sess-A");
    // A command without an echo must not expire a later send, especially while disconnected.
    t.mock.timers.enable({ apis: ["setTimeout"] });
    assert.equal(await ctrl.sendMessage("/context"), true);
    t.mock.timers.tick(1000);
    assert.equal(await ctrl.sendMessage("still waiting"), true);
    t.mock.timers.tick(4000);
    assert.deepEqual(ctrl.getState().rows.filter((row) => row.kind === "sending").map((row) => row.text), ["still waiting"]);
    ctrl.pause();
    t.mock.timers.tick(1000);
    assert.equal(ctrl.getState().rows.at(-1)?.text, "still waiting");
    t.mock.timers.reset();

    engine.stop();
  });

  test("Her opens at the end, exposes both iOS actions and keeps progress routing", () => {
    const her = fs.readFileSync(path.join(etsRootDir, "views/HerAndOfficeView.ets"), "utf8");
    for (const id of ["her-progress", "her-more", "session-more", "to-end"]) assert.ok(her.includes(`'${id}'`));
    assert.match(her, /this\.chatScroller\.scrollEdge\(Edge\.Bottom\)/);
    assert.match(her, /restoreChatAnchor\(this.firstChatKey, this.currentChatYOffset\(\)\)/);
    assert.match(her, /createRouteEntry\('Progress'\)/);
    assert.ok(her.includes("GripHoldManager.instance.subscribe("));
    assert.ok(!her.includes("import { motion } from '@kit.MultimodalAwarenessKit'"));
    assert.ok(her.includes("this.heldLeft ? Alignment.BottomStart : Alignment.BottomEnd"));
    assert.match(her, /HerEcgIconView\(\{/);
    const progress = fs.readFileSync(path.join(etsRootDir, "views/HerSubPagesView.ets"), "utf8");
    assert.match(progress, /eng\.her\.getProgressPosts\(\)/);
    assert.match(progress, /createRouteEntry\('ProgressAgent', post\.agentId\)/);
    assert.match(progress, /\.id\('progress-earlier'\)/);
  });

  test("Harmony native icons preserve button IDs and use native symbols and business vectors", () => {
    const theme = fs.readFileSync(path.join(etsRootDir, "design/Theme.ets"), "utf8");
    const renderer = theme.split("export struct HermeshSymbol")[1] ?? "";
    assert.match(theme, /case 'faceid':\s+return \$r\('sys\.symbol\.person_filled_viewfinder'\)/);
    assert.match(renderer, /'git.branch', 'arrow.triangle.branch'[^]*?Path\(\).commands/);
    assert.match(renderer, /=== 'terminal'[^]*?Path\(\).commands/);
    assert.doesNotMatch(renderer, /Canvas/);
    for (const name of [
      "brain", "macwindow", "browser", "code",
      "person.crop.circle.fill", "clock.arrow.circlepath", "arrow.up.arrow.down", "globe",
      "tray.and.arrow.up", "sparkles", "server.rack", "cursor.motion", "plusminus",
      "chart.bar", "wifi.exclamationmark", "list.bullet.clipboard", "arrow.clockwise",
    ]) {
      assert.ok(theme.includes(`case '${name}':`), name);
    }
    assert.match(theme, /SymbolGlyph\(\$r\('sys\.symbol\.checkmark_shield_fill'\)\)/);
    assert.match(theme, /SymbolGlyph\(\$r\('sys\.symbol\.folder_fill'\)\)/);
    assert.match(theme, /SymbolRenderingStrategy\.MULTIPLE_COLOR/);
    const side = fs.readFileSync(path.join(etsRootDir, "views/SideChatPanel.ets"), "utf8");
    const detail = fs.readFileSync(path.join(etsRootDir, "views/SessionDetailView.ets"), "utf8");
    for (const [id, symbol] of Object.entries({
      "side-more": "more", "side-close": "xmark", "side-send": "arrow_up", "session-bottom": "arrow_down",
    })) {
      const view = id === "session-bottom" ? detail : side;
      const button = view.split(`.id('${id}')`);
      assert.equal(button.length, 2);
      assert.ok(button[0]?.split("Button(").at(-1)?.includes(`SymbolGlyph($r('sys.symbol.${symbol}'))`), id);
    }
    assert.doesNotMatch(side, /Text\('×/);
  });

  test("Theme.ets uses native HarmonyOS SymbolGlyph for refresh & standard icons and P0/P1/P2 source guards hold", () => {
    const theme = fs.readFileSync(path.join(etsRootDir, "design/Theme.ets"), "utf8");
    assert.match(theme, /SymbolGlyph\(/);
    assert.match(theme, /\$r\('sys\.symbol\.arrow_clockwise'\)/);
    assert.doesNotMatch(theme, /this\.name === 'arrow\.clockwise'/);

    const huks = fs.readFileSync(path.join(etsRootDir, "security/HuksSigner.ets"), "utf8");
    assert.match(huks, /huks\.abortSession/);

    const account = fs.readFileSync(path.join(etsRootDir, "views/AccountSettingsAndSheetsView.ets"), "utf8");
    assert.match(account, /Delete Account…/);
    assert.match(account, /hostedAccountDeletionUrl/);

    const push = fs.readFileSync(path.join(etsRootDir, "push/PushManager.ets"), "utf8");
    assert.match(push, /isNotificationEnabled/);

    const ext = fs.readFileSync(path.join(etsRootDir, "push/RemoteNotificationExtAbility.ets"), "utf8");
    assert.doesNotMatch(ext, /New encrypted update/);
    assert.match(ext, /formatted\.silent/);

    const model = fs.readFileSync(path.join(etsRootDir, "model/AppModel.ets"), "utf8");
    assert.match(model, /forgetCachedWorld/);
    assert.match(model, /Updating from %@…/);

    const bootstrap = fs.readFileSync(path.join(etsRootDir, "model/Bootstrap.ets"), "utf8");
    assert.match(bootstrap, /ensureMathFontLoaded/);
    assert.ok(bootstrap.includes("const activeLang = useLanguage([sysLang])"));

    // Verify all 47 accessibilityDescription misuses on icon buttons were replaced with accessibilityText
    for (const file of [
      "views/EnvironmentsGrantsAccountView.ets",
      "views/SidebarView.ets",
      "views/SessionMigrationAndShareSheets.ets",
      "views/NewSessionView.ets",
    ]) {
      const src = fs.readFileSync(path.join(etsRootDir, file), "utf8");
      assert.doesNotMatch(src, /\.accessibilityDescription\(/, file);
    }
  });
});

describe("iOS Parity Alignment Batches 1–3 & Her Return Positioning", () => {
  test("relayNotices hashes UTF-8 thread IDs matching Go relay and formatNoticeContent separates session_started from retract", () => {
    const thread = "her:机器-1";
    const expectedHash = crypto.createHash("sha256").update(Buffer.from(thread, "utf8")).digest();
    const expectedId = (expectedHash.readUInt32BE(0) & 0x7fffffff) || 1;

    const alert = relayNotices(JSON.stringify({ data: JSON.stringify({ hermesh: { t: thread, s: 4 } }) }));
    assert.deepEqual(alert, [{ id: expectedId, thread, seq: 4, retract: false }]);

    const retract = relayNotices(JSON.stringify({ hermesh: { r: { [thread]: 7, bad: 0 } } }));
    assert.deepEqual(retract, [{ id: expectedId, thread, seq: 7, retract: true }]);

    const started = formatNoticeContent(
      create(NoticeSchema, {
        kind: "session_started",
        sessionId: "s1",
        title: "Fix bug",
      }),
    );
    assert.equal(started.silent, false);

    const retracted = formatNoticeContent(
      create(NoticeSchema, {
        kind: "retract",
        sessionId: "s1",
      }),
    );
    assert.equal(retracted.silent, true);
  });

  test("shared and non-shared session file access maps permission_denied and not_found cleanly", async () => {
    const world = {
      ...emptyWorld,
      sharing: create(SharingSchema, {
        sharedWithMe: [create(SharedSessionSchema, { sessionId: "s-shared", machineId: "m-other" })],
      }),
    };
    const transport: FfiTransport = {
      async unary(method: string, body: Uint8Array): Promise<ArrayBuffer> {
        if (method.endsWith("GetStatus")) {
          const b = toBinary(GetStatusResponseSchema, create(GetStatusResponseSchema, {}));
          return b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength) as ArrayBuffer;
        }
        if (method.endsWith("ReadFile")) {
          const text = new TextDecoder().decode(body);
          if (text.includes("missing.txt")) throw new Error("not_found: file gone");
          throw new Error("permission_denied: outside root");
        }
        if (method.endsWith("ListFiles")) {
          throw new Error("permission_denied: forbidden");
        }
        return new ArrayBuffer(0);
      },
      openStream(): number {
        return 1;
      },
      closeStream(): void {},
    };
    const eng = HermeshEngine.createLive(transport);
    (eng as unknown as { worldState: typeof world }).worldState = world;

    await assert.rejects(
      () => eng.readSessionFileDetail("m-other", "s-shared", "", "secret.md"),
      /isn’t part of the shared session/,
    );
    await assert.rejects(
      () => eng.listSessionDirectory("m-other", "s-shared", ""),
      /isn’t part of the shared session/,
    );
    await assert.rejects(
      () => eng.readSessionFileDetail("m-own", "s-own", "", "../etc/passwd"),
      /outside the session’s folder/,
    );
    await assert.rejects(
      () => eng.readSessionFileDetail("m-own", "s-own", "", "missing.txt"),
      /File not found/,
    );
    eng.stop();
  });

  test("HerController readingPlace and leavePlace sync progress and retain offline positions for retry", async () => {
    let failSet = true;
    const calls: string[] = [];
    const transport: FfiTransport = {
      async unary(method: string): Promise<ArrayBuffer> {
        calls.push(method);
        if (method.endsWith("HerCall")) {
          const herCount = calls.filter((c) => c.endsWith("HerCall")).length;
          if (herCount === 1) {
            const b = toBinary(
              HerProtoCallResponseSchema,
              create(HerProtoCallResponseSchema, {
                response: create(HerProtoResponseSchema, {
                  result: new TextEncoder().encode(
                    JSON.stringify({ places: [{ path: "doc.md", sha256: "abc", at: 4200 }] }),
                  ),
                }),
              }),
            );
            return b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength) as ArrayBuffer;
          }
          if (failSet) throw new Error("offline");
          const b = toBinary(
            HerProtoCallResponseSchema,
            create(HerProtoCallResponseSchema, {
              response: create(HerProtoResponseSchema, { result: new TextEncoder().encode("{}") }),
            }),
          );
          return b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength) as ArrayBuffer;
        }
        return new ArrayBuffer(0);
      },
      openStream(): number {
        return 1;
      },
      closeStream(): void {},
    };
    const eng = HermeshEngine.createLive(transport);
    const ctrl = eng.her;
    (ctrl as unknown as { selectedMachineId: string }).selectedMachineId = "m1";

    // 1. Reads remote place from reading/list
    const initial = await ctrl.readingPlace("bot1", "doc.md", "abc");
    assert.equal(initial, 4200);

    // 2. Offline leavePlace caches locally without throwing
    await ctrl.leavePlace("bot1", "doc.md", "abc", 6800);
    failSet = false;

    // 3. Reopening returns cached offline place and retries sync
    const resumed = await ctrl.readingPlace("bot1", "doc.md", "abc");
    assert.equal(resumed, 6800);
    await new Promise((r) => setTimeout(r, 10));
    assert.ok(calls.filter((c) => c.endsWith("HerCall")).length >= 3);
    eng.stop();
  });

  test("projectSessionSections maps Local machine, cloud indicator, multi-PR pullRequests and manual sectionOrder", () => {
    const nowSec = BigInt(Math.floor(Date.now() / 1000));
    const world = {
      ...emptyWorld,
      machines: [
        create(MachineSchema, { machineId: "m-local", machineName: "My Mac", local: true, online: true }),
        create(MachineSchema, { machineId: "m-cloud", machineName: "Cloud Box", local: false, online: true }),
      ],
      sessions: [
        create(SessionSchema, {
          sessionId: "s-a",
          machineId: "m-local",
          projectId: "hermesh",
          title: "First",
          agent: "claude",
          status: SessionStatus.IDLE,
          updatedAt: create(TimestampSchema, { seconds: nowSec - 10n }),
          createdAt: create(TimestampSchema, { seconds: nowSec - 100n }),
        }),
        create(SessionSchema, {
          sessionId: "s-b",
          machineId: "m-cloud",
          projectId: "hermesh",
          title: "Second",
          agent: "codex",
          status: SessionStatus.IDLE,
          updatedAt: create(TimestampSchema, { seconds: nowSec - 20n }),
          createdAt: create(TimestampSchema, { seconds: nowSec - 200n }),
          gitStatus: create(GitStatusSchema, {
            state: GitState.PUSHED,
            branch: "feat/multi-pr",
            pullRequests: [
              create(SessionPullRequestSchema, {
                number: 101,
                state: PullRequestState.OPEN,
                url: "https://github.com/org/repo/pull/101",
              }),
              create(SessionPullRequestSchema, {
                number: 102,
                state: PullRequestState.MERGED,
                url: "https://github.com/org/repo/pull/102",
              }),
            ],
          }),
        }),
      ],
    };

    const sections = projectSessionSections(
      world,
      {
        grouping: "project",
        sort: "default",
        newestFirst: true,
        showArchived: false,
        nest: true,
        sectionOrder: { "project:hermesh": ["s-b", "s-a"] },
      },
      new Set<string>(),
      new Set<string>(),
      new Set<string>(),
    );
    assert.equal(sections.length, 1);
    const rows = sections[0]!.rows;
    assert.deepEqual(rows.map((r) => r.sessionId), ["s-b", "s-a"]);

    const cloudRow = rows[0]!;
    assert.equal(cloudRow.cloud, true);
    assert.equal(cloudRow.machineName, "Cloud Box");
    assert.equal(cloudRow.pullRequests.length, 2);
    assert.equal(cloudRow.pullRequests[0]?.number, 101);
    assert.equal(cloudRow.pullRequests[1]?.state, "merged");

    const localRow = rows[1]!;
    assert.equal(localRow.cloud, false);
    assert.equal(localRow.machineName, sessionsL("Local"));
  });

  test("Her return positioning lands directly at bottom during layout, preserves scrolled-up anchor & smart grip, and Batch 1–3 UI guards hold", () => {
    const her = fs.readFileSync(path.join(etsRootDir, "views/HerAndOfficeView.ets"), "utf8");
    // List starts on its footer and restores a stable row key plus viewport offset.
    assert.match(her, /initialIndex: this.followEnd \? this.herState.rows.length \+ 1 : 0/);
    assert.match(her, /scrollToIndex\(this.herState.rows.length \+ 1, false, ScrollAlign.END\)/);
    assert.match(her, /herScrollAnchors\.get\(this\.activeDraftKey\)/);
    assert.match(her, /herScrollAnchors\.set\(this\.activeDraftKey/);
    const appearBody = her.split("aboutToAppear(): void {")[1]?.split("aboutToDisappear(): void {")[0] ?? "";
    assert.doesNotMatch(appearBody, /scheduleScrollToEnd\(\)/);
    // Huawei smart grip jump-to-bottom button preserved via single-point GripHoldManager
    assert.ok(her.includes("GripHoldManager.instance.subscribe("));
    assert.ok(!her.includes("import { motion } from '@kit.MultimodalAwarenessKit'"));
    assert.ok(her.includes("this.heldLeft ? Alignment.BottomStart : Alignment.BottomEnd"));
    assert.ok(her.includes(".id('to-end')"));
    // Her file putAway pill + auto-hide preview toolbar + 6-line folding
    assert.ok(her.includes(".id('her-put-away')"));
    assert.ok(her.includes(".id('her-put-away-close')"));
    assert.ok(her.includes("previewToolbarHidden"));
    assert.ok(her.includes("HER_READ_END_TEN_THOUSANDTHS"));
    assert.ok(her.includes("CollapsibleBubbleText({"));
    assert.ok(her.includes("this.expandedMessages.includes(entry.item.key)"));
    assert.ok(her.includes("this.fullMessage = text;"));

    // Batch 1: onlyInUse first-time confirmation dialog & notification retraction
    const account = fs.readFileSync(path.join(etsRootDir, "views/AccountSettingsAndSheetsView.ets"), "utf8");
    assert.ok(account.includes(".id('notify-only-in-use')"));
    assert.ok(account.includes("asksOnlyInUse"));
    assert.ok(account.includes("Turn On “Only Notify the Device in Use”?"));

    const ext = fs.readFileSync(path.join(etsRootDir, "push/RemoteNotificationExtAbility.ets"), "utf8");
    assert.ok(ext.includes("syncRelayNotices("));
    assert.ok(ext.includes("retractNoticeNotification("));

    // Batch 3: single-layer branch popover (no sheet grabber inside renderSessionGitPopoverModal),
    // wide side panel control bar, static TodoRunningDot (no pulse), and background/history scroll anchor
    const detail = fs.readFileSync(path.join(etsRootDir, "views/SessionDetailView.ets"), "utf8");
    const popoverBlock = detail.split("renderSessionGitPopoverModal() {")[1]?.split("renderModelPickerModal() {")[0] ?? "";
    assert.ok(popoverBlock.includes(".id('session-git-popover')"));
    assert.doesNotMatch(popoverBlock, /renderSheetGrabber\(\)/);
    assert.ok(detail.includes(".id('side-panel-strip')"));
    assert.ok(detail.includes(".id('side-panel-max')"));
    assert.ok(detail.includes(".id('side-panel-hide')"));
    assert.doesNotMatch(detail, /this\.liveNowSec % 2 === 0 \? 0\.88 : 0\.42/);
    assert.ok(detail.includes("backgroundScrollStepId"));
    assert.ok(detail.includes("restoreStepScrollAnchor"));

    // Batch 2: Provider detail official version lookup
    const envView = fs.readFileSync(path.join(etsRootDir, "views/EnvironmentsGrantsAccountView.ets"), "utf8");
    assert.ok(envView.includes("lookUpOfficialReleases"));
  });
});

function listEtsFiles(dir: string): string[] {
  const out: string[] = [];
  for (const ent of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, ent.name);
    if (ent.isDirectory()) {
      if (ent.name === "gen") continue;
      out.push(...listEtsFiles(full));
    } else if (ent.name.endsWith(".ets")) {
      out.push(full);
    }
  }
  return out;
}

describe("Harmony Crash-Hardening Regression Suite", () => {
  test("1) Smart grip defers @kit.MultimodalAwarenessKit load, gates on API >= 20 + canIUse, shares one subscription across all session views, and isolates errors", async () => {
    // Every view with a Scroll-to-bottom button must bind GripHoldManager with symmetric margins and safe lifecycle cleanup
    const scrollBottomFiles = listEtsFiles(etsRootDir).filter((file) =>
      fs.readFileSync(file, "utf8").includes("L('Scroll to bottom')"),
    );
    const scrollBottomRels = scrollBottomFiles.map((f) => path.relative(etsRootDir, f)).sort();
    assert.deepEqual(scrollBottomRels, ["views/HerAndOfficeView.ets", "views/SessionDetailView.ets"]);
    for (const file of scrollBottomFiles) {
      const src = fs.readFileSync(file, "utf8");
      const rel = path.relative(etsRootDir, file);
      assert.doesNotMatch(src, /@kit\.MultimodalAwarenessKit/, `${rel} must not statically import MultimodalAwarenessKit`);
      assert.ok(src.includes("GripHoldManager.instance.isHeldLeft()"), `${rel} must seed heldLeft from GripHoldManager`);
      assert.ok(src.includes("GripHoldManager.instance.subscribe("), `${rel} must subscribe to GripHoldManager`);
      assert.ok(src.includes("if (!this.alive) return;"), `${rel} must guard grip callback with alive check`);
      assert.ok(src.includes("this.gripUnsub()"), `${rel} must unsubscribe grip listener on disappear`);
      assert.ok(
        src.includes("this.heldLeft ? Alignment.BottomStart : Alignment.BottomEnd"),
        `${rel} must align scroll-to-bottom stack by heldLeft`,
      );
      assert.ok(
        src.includes(".margin({ left: 16, right: 16, bottom: 12 })"),
        `${rel} must apply symmetric left/right margins to scroll-to-bottom button`,
      );
    }
    assert.ok(
      fs.readFileSync(path.join(etsRootDir, "views/HerAndOfficeView.ets"), "utf8").includes(".id('to-end')"),
    );
    assert.ok(
      fs.readFileSync(path.join(etsRootDir, "views/SessionDetailView.ets"), "utf8").includes(".id('session-bottom')"),
    );

    const bridgeSrc = fs.readFileSync(path.join(etsRootDir, "model/GripMotionBridge.ets"), "utf8");
    const managerSrc = fs.readFileSync(path.join(etsRootDir, "model/GripHoldManager.ets"), "utf8");
    assert.match(managerSrc, /deviceInfo\.sdkApiVersion\s*<\s*20/);
    assert.match(managerSrc, /canIUse\('SystemCapability\.MultimodalAwareness\.Motion'\)/);
    assert.match(managerSrc, /import\('\.\/GripMotionBridge'\)/);

    const bridgeJs = stripTypeScriptTypes(
      bridgeSrc
        .replace(/^import .*;$/gm, "")
        .replace(/^export interface [\s\S]*?\n\}\n/m, "")
        .replace(/^export /gm, ""),
    );
    const managerJs = stripTypeScriptTypes(
      managerSrc
        .replace(/^import .*;$/gm, "")
        .replace("import('./GripMotionBridge')", "__loadBridge()")
        .replace(/^export /gm, ""),
    );

    const makeHarness = (sdkApiVersion: number, syscap: boolean, motionMock: Record<string, unknown>) => {
      let loadCalls = 0;
      const bridgeFactory = runInNewContext(bridgeJs + "\ncreateGripMotionBridge", {
        motion: motionMock,
        canIUse: () => syscap,
      }) as () => unknown;
      const ManagerCtor = runInNewContext(managerJs + "\nGripHoldManager", {
        deviceInfo: { sdkApiVersion },
        canIUse: () => syscap,
        __loadBridge: () => {
          loadCalls += 1;
          return Promise.resolve({ createGripMotionBridge: bridgeFactory });
        },
      }) as { new (): { isHeldLeft(): boolean; subscribe(fn: (left: boolean) => void): () => void } };
      return { mgr: new ManagerCtor(), getLoadCalls: () => loadCalls };
    };

    // (a) API < 20 must never dynamically import the Motion kit
    {
      const { mgr, getLoadCalls } = makeHarness(19, true, {});
      const unsub = mgr.subscribe(() => {});
      await new Promise((r) => setTimeout(r, 10));
      assert.equal(getLoadCalls(), 0);
      assert.equal(mgr.isHeldLeft(), false);
      unsub();
    }

    // (b) API >= 20 without syscap must never load the Motion kit
    {
      const { mgr, getLoadCalls } = makeHarness(20, false, {});
      const unsub = mgr.subscribe(() => {});
      await new Promise((r) => setTimeout(r, 10));
      assert.equal(getLoadCalls(), 0);
      unsub();
    }

    // (c) API >= 20 with syscap shares one motion.on/off across multiple HerPane instances
    {
      let onCalls = 0;
      let offCalls = 0;
      let activeCb: ((hand: number) => void) | null = null;
      const motionMock = {
        HoldingHandStatus: {
          NOT_HELD: 0,
          LEFT_HAND_HELD: 1,
          RIGHT_HAND_HELD: 2,
          BOTH_HANDS_HELD: 3,
          UNKNOWN_STATUS: 16,
        },
        on(type: string, cb: (hand: number) => void) {
          assert.equal(type, "holdingHandChanged");
          onCalls += 1;
          activeCb = cb;
        },
        off(type: string, cb?: (hand: number) => void) {
          assert.equal(type, "holdingHandChanged");
          assert.equal(cb, activeCb);
          offCalls += 1;
          activeCb = null;
        },
      };
      const { mgr, getLoadCalls } = makeHarness(20, true, motionMock);
      const seenA: boolean[] = [];
      const seenB: boolean[] = [];
      const unsubA = mgr.subscribe((v) => seenA.push(v));
      const unsubB = mgr.subscribe((v) => seenB.push(v));
      await new Promise((r) => setTimeout(r, 10));
      assert.equal(getLoadCalls(), 1);
      assert.equal(onCalls, 1);
      assert.ok(activeCb !== null);

      // Left -> true; both/unknown/not-held -> keep last (true); right -> false
      const emit = activeCb as ((hand: number) => void) | null;
      assert.ok(emit !== null);
      emit(1);
      emit(3);
      emit(16);
      emit(0);
      emit(2);
      assert.deepEqual(seenA, [true, false]);
      assert.deepEqual(seenB, [true, false]);
      assert.equal(mgr.isHeldLeft(), false);

      // Leave grip in left-hand state, unmount both views, then mount a new session view
      emit(1);
      assert.equal(mgr.isHeldLeft(), true);
      unsubA();
      assert.equal(offCalls, 0);
      unsubB();
      assert.equal(offCalls, 1);

      // Next mounted session view immediately inherits heldLeft === true and re-attaches without re-importing bridge
      const seenC: boolean[] = [];
      assert.equal(mgr.isHeldLeft(), true);
      const unsubC = mgr.subscribe((v) => seenC.push(v));
      assert.equal(getLoadCalls(), 1);
      assert.equal(onCalls, 2);
      assert.ok(activeCb !== null);
      (activeCb as (hand: number) => void)(2);
      assert.deepEqual(seenC, [false]);
      assert.equal(mgr.isHeldLeft(), false);
      unsubC();
      assert.equal(offCalls, 2);
    }

    // (d) Missing HoldingHandStatus enum fails safely without throwing
    {
      const { mgr } = makeHarness(20, true, { on: () => {}, off: () => {} });
      const unsub = mgr.subscribe(() => {});
      await new Promise((r) => setTimeout(r, 10));
      assert.equal(mgr.isHeldLeft(), false);
      unsub();
    }
  });

  test("2) No ETS file directly chains .currentOffset().yOffset, and Her/SideChat/Detail scroller calls are try/catch guarded", () => {
    for (const file of listEtsFiles(etsRootDir)) {
      const src = fs.readFileSync(file, "utf8");
      const rel = path.relative(etsRootDir, file);
      assert.doesNotMatch(src, /\.currentOffset\(\)\s*\.\s*yOffset/, `${rel} must null-check currentOffset() before reading yOffset`);
    }
    const her = fs.readFileSync(path.join(etsRootDir, "views/HerAndOfficeView.ets"), "utf8");
    assert.match(her, /try\s*\{\s*return this\.chatScroller\.getItemRect\(this.firstChatIndex\).y;\s*\} catch/);
    assert.match(her, /try\s*\{\s*this\.chatScroller\.scrollToIndex\(index \+ 1, false, ScrollAlign.START, .*LengthMetrics.vp\(-y\).*\s*\} catch/);
    assert.match(her, /try\s*\{\s*\n\s*this\.chatScroller\.scrollEdge\(Edge\.Bottom\);\s*\n\s*\}\s*catch/);
    const side = fs.readFileSync(path.join(etsRootDir, "views/SideChatPanel.ets"), "utf8");
    assert.match(side, /try\s*\{\s*\n\s*this\.scroller\.scrollEdge\(Edge\.Bottom\);\s*\n\s*\}\s*catch/);
  });

  test("3) Immersive system bars wrap setWindowSystemBarProperties in sync try/catch and EntryAbility cleans up onWindowStageDestroy", async () => {
    const modelSrc = fs.readFileSync(path.join(etsRootDir, "model/AppModel.ets"), "utf8");
    const sysBarsBody = modelSrc.split("private updateSystemBars(): void {")[1]?.split("setPrivacyScreen(")[0] ?? "";
    assert.match(sysBarsBody, /try\s*\{[\s\S]*setWindowSystemBarProperties\([\s\S]*\}\s*catch/);
    assert.match(modelSrc, /detachWindow\(/);

    const entrySrc = fs.readFileSync(path.join(etsRootDir, "entryability/EntryAbility.ets"), "utf8");
    assert.match(entrySrc, /override onWindowStageDestroy\(\): void/);
    const entryJs = stripTypeScriptTypes(entrySrc.replace(/^import .*;$/gm, "").replace("export default ", ""));

    const events: string[] = [];
    let attachedWin: unknown = null;
    const listeners = new Map<string, Set<unknown>>();
    const mockWin = {
      setWindowLayoutFullScreen: () => Promise.resolve(),
      setWindowBackgroundColor: () => {},
      getUIContext: () => ({ px2vp: (v: number) => v / 3, setKeyboardAvoidMode: () => {} }),
      getWindowProperties: () => ({ windowRect: { width: 1080 } }),
      getWindowAvoidArea: (t: number) =>
        t === 3 ? { topRect: { height: 0 }, bottomRect: { height: 0 } } : { topRect: { height: 108 }, bottomRect: { height: 60 } },
      on(ev: string, cb: unknown) {
        events.push(`on:${ev}`);
        const s = listeners.get(ev) ?? new Set<unknown>();
        s.add(cb);
        listeners.set(ev, s);
      },
      off(ev: string, cb: unknown) {
        events.push(`off:${ev}`);
        listeners.get(ev)?.delete(cb);
      },
    };
    const mockStore = {
      bootError: "",
      attachWindow(w: unknown) {
        events.push("attachWindow");
        attachedWin = w;
      },
      detachWindow(w: unknown) {
        events.push("detachWindow");
        if (attachedWin === w) attachedWin = null;
      },
      setLayoutMetrics() {},
      setKeyboardHeightVp() {},
      notify() {},
    };
    let loadCb: ((err?: { code?: number; message?: string }) => void) | null = null;
    const mockStage = {
      loadContent(_page: string, cb: (err?: { code?: number; message?: string }) => void) {
        events.push("loadContent");
        loadCb = cb;
      },
      getMainWindow() {
        events.push("getMainWindow");
        return Promise.resolve(mockWin);
      },
    };

    const ability = runInNewContext(entryJs + "\nnew EntryAbility()", {
      DEBUG: false,
      UIAbility: class {},
      AppStore: { instance: mockStore },
      display: { getDefaultDisplaySync: () => ({ densityPixels: 3 }) },
      KeyboardAvoidMode: { OFFSET: 0, RESIZE: 1 },
      window: { AvoidAreaType: { TYPE_SYSTEM: 0, TYPE_KEYBOARD: 3, TYPE_NAVIGATION_INDICATOR: 5 } },
    }) as {
      onWindowStageCreate(stage: unknown): void;
      onWindowStageDestroy(): void;
    };

    ability.onWindowStageCreate(mockStage);
    // Window attachment must wait until loadContent callback succeeds
    assert.deepEqual(events, ["loadContent"]);
    const finishLoad = loadCb as ((err?: { code?: number; message?: string }) => void) | null;
    assert.ok(finishLoad !== null);
    finishLoad();
    await new Promise((r) => setTimeout(r, 10));
    assert.equal(attachedWin, mockWin);
    assert.equal(listeners.get("avoidAreaChange")?.size, 1);
    assert.equal(listeners.get("windowSizeChange")?.size, 1);
    assert.equal(listeners.get("keyboardHeightChange")?.size, 1);

    ability.onWindowStageDestroy();
    assert.equal(attachedWin, null);
    assert.equal(listeners.get("avoidAreaChange")?.size, 0);
    assert.equal(listeners.get("windowSizeChange")?.size, 0);
    assert.equal(listeners.get("keyboardHeightChange")?.size, 0);
    assert.ok(events.includes("off:avoidAreaChange"));
    assert.ok(events.includes("off:windowSizeChange"));
    assert.ok(events.includes("off:keyboardHeightChange"));
    assert.ok(events.includes("detachWindow"));
  });

  test("4) All sys.symbol.* references exist in HarmonyOS 26.0.0 (API 26) sysResource.js (ID <= 125836725)", () => {
    // Verified against HarmonyOS 26.0.0 (API 26) sysResource.js (4,027 symbols, max symbol ID 125836725).
    // Any new sys.symbol.* added to ETS must be registered here and verified against local sysResource.js.
    const API26_MAX_SYMBOL_ID = 125836725;
    const VERIFIED_API26_SYMBOLS = new Set<string>([
      "AI_deep_thinking", "code", "website", "person_filled_viewfinder", "circle",
      "archivebox", "arrow_clockwise", "arrow_counterclockwise", "arrow_counterclockwise_clock",
      "arrow_down", "arrow_down_circle",
      "arrow_down_right_and_arrow_up_left", "arrow_left", "arrow_left_arrow_right",
      "arrow_right", "arrow_right_up_and_square", "arrow_up",
      "arrow_up_left_and_arrow_down_right", "arrow_up_right", "arrowshape_turn_up_left",
      "barcode_viewfinder", "bell", "bell_slash", "bolt", "bolt_circle_fill", "bolt_fill",
      "book", "bookmark", "checkmark", "checkmark_circle", "checkmark_circle_fill",
      "checkmark_shield", "checkmark_shield_fill", "checkmark_square",
      "chevron_down", "chevron_left", "chevron_right", "chevron_up",
      "clock", "cloud", "cloud_fill", "code_square", "compass", "contrast", "delete_left",
      "desktop", "difference", "display", "doc", "doc_plaintext", "doc_text",
      "dot_radiowaves_left_and_right", "ellipsis_message", "envelope",
      "exclamationmark_circle", "exclamationmark_circle_fill",
      "exclamationmark_triangle", "exclamationmark_triangle_fill",
      "externaldrive", "externaldrive_3", "eye", "eye_slash", "folder", "folder_fill", "funnel",
      "gauge_with_dots_needle_33percent", "gearshape",
      "hand_point_up_tap", "hand_raised_fingers_spread", "hash",
      "highlighter_line", "histogram", "icloud_slash", "inbox",
      "info_circle", "info_circle_fill", "key", "key_fill", "keyboard",
      "line_3_horizontal", "link", "list_checkmask", "lock", "lock_fill",
      "magnifyingglass", "minus", "more", "mouse", "open_sidebar", "paperclip",
      "pause_circle_fill", "pc", "pc_and_phone_fill", "pdf_doc", "pencil_line",
      "person", "person_2", "person_2_fill", "person_badge_plus",
      "person_crop_circle_fill", "person_fill", "phone", "picture",
      "pin", "pin_fill", "pin_slash", "play_circle", "play_fill", "plus",
      "powercord", "puzzle", "qrcode", "questionmark_circle",
      "rectangle_on_rectangle", "return_down_left", "security_shield", "share", "sort",
      "square", "square_and_pencil", "square_fill", "square_stack_3d",
      "stop_circle", "text_clipboard", "touchid", "touchpad", "trash", "undo", "upload",
      "wand_and_stars", "waveform", "waveform_path_ecg_square", "wifi",
      "wifi_badge_exclamationmark", "wifi_slash", "worldclock",
      "xmark", "xmark_circle_fill",
    ]);

    const used = new Map<string, string[]>();
    for (const file of listEtsFiles(etsRootDir)) {
      const src = fs.readFileSync(file, "utf8");
      const rel = path.relative(etsRootDir, file);
      for (const m of src.matchAll(/sys\.symbol\.([A-Za-z0-9_]+)/g)) {
        const name = m[1]!;
        const list = used.get(name) ?? [];
        list.push(rel);
        used.set(name, list);
      }
    }

    const unverified: string[] = [];
    for (const [name, files] of used.entries()) {
      if (!VERIFIED_API26_SYMBOLS.has(name)) {
        unverified.push(`${name} (${files.join(", ")})`);
      }
    }
    assert.deepEqual(unverified, [], `Unverified or unknown sys.symbol.* found: ${unverified.join("; ")}`);

    // Verify Theme.ets mappings remain intact
    const theme = fs.readFileSync(path.join(etsRootDir, "design/Theme.ets"), "utf8");
    assert.ok(theme.includes("return $r('sys.symbol.arrow_right_up_and_square')"));
    assert.ok(theme.includes("return $r('sys.symbol.list_checkmask')"));
    assert.ok(theme.includes("return $r('sys.symbol.code')"));

    // If a local HarmonyOS SDK sysResource.js is configured via env, also verify numeric IDs <= API 26 ceiling
    const sdkHome = process.env["DEVECO_SDK_HOME"] || process.env["HOS_SDK_HOME"] || "";
    const sysResPath = sdkHome
      ? path.join(sdkHome, "default/openharmony/ets/build-tools/ets-loader/sysResource.js")
      : "";
    if (sysResPath && fs.existsSync(sysResPath)) {
      const sysResText = fs.readFileSync(sysResPath, "utf8");
      const mod = { exports: {} as { sys?: { symbol?: Record<string, number> } } };
      runInNewContext(sysResText, { module: mod, exports: mod.exports });
      const table = mod.exports.sys?.symbol ?? {};
      for (const name of used.keys()) {
        const id = table[name];
        assert.ok(typeof id === "number", `sys.symbol.${name} missing from local sysResource.js`);
        assert.ok(
          id <= API26_MAX_SYMBOL_ID,
          `sys.symbol.${name} (id=${id}) exceeds API 26 max ID ${API26_MAX_SYMBOL_ID}`,
        );
      }
    }
  });

  test("5) Every getKeyboardAvoidMode / setKeyboardAvoidMode call is guarded by try/catch", () => {
    for (const file of listEtsFiles(etsRootDir)) {
      const src = fs.readFileSync(file, "utf8");
      const rel = path.relative(etsRootDir, file);
      const lines = src.split("\n");
      for (let i = 0; i < lines.length; i++) {
        if (/getKeyboardAvoidMode\(|setKeyboardAvoidMode\(/.test(lines[i]!)) {
          const windowBefore = lines.slice(Math.max(0, i - 6), i + 1).join("\n");
          const windowAfter = lines.slice(i, Math.min(lines.length, i + 6)).join("\n");
          assert.match(windowBefore, /\btry\s*\{/, `${rel}:${i + 1} missing try before KeyboardAvoidMode call`);
          assert.match(windowAfter, /\}\s*catch\b/, `${rel}:${i + 1} missing catch after KeyboardAvoidMode call`);
        }
      }
    }
  });

  test("6) core_napi.cpp erases StreamHandle from g_streams under g_streamsMu in StreamEndJsCb and guards CoreStreamClose", () => {
    const cpp = fs.readFileSync(path.join(appDir, "entry/src/main/cpp/core_napi.cpp"), "utf8");
    const endCb = cpp.split("static void StreamEndJsCb(")[1]?.split("static void *StreamReaderThread(")[0] ?? "";
    assert.match(endCb, /std::lock_guard<std::mutex>\s+lk\(g_streamsMu\)/);
    assert.match(endCb, /g_streams\.erase\(/);
    assert.ok(endCb.indexOf("g_streams.erase(") < endCb.indexOf("delete h;"));

    const closeFn = cpp.split("static napi_value CoreStreamClose(")[1]?.split("} // namespace")[0] ?? "";
    assert.match(closeFn, /if\s*\(argc\s*>=\s*1\)/);
    assert.match(closeFn, /if\s*\(it->second\s*!=\s*nullptr\)/);
  });

  test("7) formatLimitResetText falls back to a short weekday when Intl.DateTimeFormat throws", () => {
    loadAllSyncedStringTables();
    useLanguage(["en"]);
    const nowSec = Math.floor(new Date(2026, 4, 10, 23, 0, 0).getTime() / 1000);
    const resetDate = new Date((nowSec + 2 * 3600) * 1000);
    const expectedDate = "Mon";
    const expectedTime = `${String(resetDate.getHours()).padStart(2, "0")}:${String(resetDate.getMinutes()).padStart(2, "0")}`;
    const machines = [
      create(MachineSchema, {
        machineId: "m-intl",
        machineName: "Mac",
        online: true,
        status: create(MachineStatusSchema, {
          agents: [
            create(AgentStatusSchema, {
              name: "codex",
              available: true,
              loggedIn: true,
              limits: {
                observedAt: { seconds: BigInt(nowSec - 30) },
                windows: [{ minutes: 300, resetsAt: { seconds: BigInt(nowSec + 2 * 3600) } }],
              },
            }),
          ],
        }),
      }),
    ];

    const origDtf = Intl.DateTimeFormat;
    try {
      (Intl as unknown as { DateTimeFormat: unknown }).DateTimeFormat = function () {
        throw new RangeError("simulated missing ICU data");
      };
      const cards = computeAgentLimits(machines, nowSec);
      const codex = cards.find((c) => c.agent === "codex");
      assert.ok(codex && codex.bars.length === 1);
      assert.ok(
        codex.bars[0]!.resetLabel.includes(expectedDate),
        `expected weekday fallback ${expectedDate}, got: ${codex.bars[0]!.resetLabel}`,
      );
      assert.ok(codex.bars[0]!.resetLabel.includes(expectedTime));
      assert.match(codex.bars[0]!.resetLabel, /2 hr left/);
    } finally {
      (Intl as unknown as { DateTimeFormat: unknown }).DateTimeFormat = origDtf;
    }
  });
});

describe("HarmonyOS network state machine, Her retry wake, and background grace alignment", () => {
  test("networkSignatureFromCapabilities & isCellularOnlySignature match iOS cell && !wifi && !wired", () => {
    // Wi-Fi only -> not cellular-only
    const wifiSig = networkSignatureFromCapabilities([HARMONY_BEARER_WIFI], [HARMONY_NET_CAP_INTERNET, HARMONY_NET_CAP_VALIDATED]);
    assert.equal(wifiSig, "wifi");
    assert.equal(isCellularOnlySignature(wifiSig), false);

    // 5G cellular only -> cellular-only
    const cellSig = networkSignatureFromCapabilities([HARMONY_BEARER_CELLULAR], [HARMONY_NET_CAP_INTERNET, HARMONY_NET_CAP_VALIDATED]);
    assert.equal(cellSig, "cell");
    assert.equal(isCellularOnlySignature(cellSig), true);

    // Wi-Fi + Cellular dual bearer (e.g. WLAN+ / Link Turbo) -> NOT cellular-only
    const dualSig = networkSignatureFromCapabilities(
      [HARMONY_BEARER_CELLULAR, HARMONY_BEARER_WIFI],
      [HARMONY_NET_CAP_INTERNET, HARMONY_NET_CAP_VALIDATED],
    );
    assert.equal(dualSig, "wifi+cell");
    assert.equal(isCellularOnlySignature(dualSig), false);

    // Ethernet + Cellular -> NOT cellular-only
    const wiredDual = networkSignatureFromCapabilities([HARMONY_BEARER_CELLULAR, HARMONY_BEARER_ETHERNET]);
    assert.equal(wiredDual, "cell+wired");
    assert.equal(isCellularOnlySignature(wiredDual), false);

    // Cellular + VPN -> cellular-only; Wi-Fi + VPN -> not cellular-only
    const cellVpn = networkSignatureFromCapabilities([HARMONY_BEARER_CELLULAR, HARMONY_BEARER_VPN]);
    assert.equal(cellVpn, "cell+other");
    assert.equal(isCellularOnlySignature(cellVpn), true);
    const wifiVpn = networkSignatureFromCapabilities([HARMONY_BEARER_WIFI, HARMONY_BEARER_VPN]);
    assert.equal(wifiVpn, "wifi+other");
    assert.equal(isCellularOnlySignature(wifiVpn), false);

    // Bluetooth-only / empty bearers
    assert.equal(networkSignatureFromCapabilities([HARMONY_BEARER_BLUETOOTH]), "other");
    assert.equal(networkSignatureFromCapabilities([]), null);

    // Non-internet IMS/MMS bearer (cap=0) and unvalidated captive portal are ignored
    assert.equal(networkSignatureFromCapabilities([HARMONY_BEARER_CELLULAR], [0]), null);
    assert.equal(
      networkSignatureFromCapabilities([HARMONY_BEARER_WIFI], [HARMONY_NET_CAP_INTERNET, HARMONY_NET_CAP_PORTAL]),
      null,
    );
    // LAN-only Wi-Fi with INTERNET capability (no portal) and validated portal both remain usable
    assert.equal(networkSignatureFromCapabilities([HARMONY_BEARER_WIFI], [HARMONY_NET_CAP_INTERNET]), "wifi");
    assert.equal(
      networkSignatureFromCapabilities([HARMONY_BEARER_WIFI], [HARMONY_NET_CAP_VALIDATED, HARMONY_NET_CAP_PORTAL]),
      "wifi",
    );
  });

  test("NetworkMonitorTracker handles cold start seeding, signature diffing, netLost, and background/foreground reconcile", () => {
    // 1. Cold start on Wi-Fi seeds cellularOnly=false without redundant reconnect
    const t = new NetworkMonitorTracker();
    const seed = t.seedInitial("wifi");
    assert.deepEqual(seed, {
      networkKind: "wifi",
      cellularOnly: false,
      action: "none",
      wakeHerRetries: false,
    });
    assert.equal(t.networkSeen, "wifi");
    assert.equal(t.networkPending, false);

    // Duplicate netAvailable/netCapabilitiesChange with same signature is a no-op (no netGen thrash)
    assert.deepEqual(t.onSignature("wifi", true, true, false), {
      networkKind: "wifi",
      cellularOnly: false,
      action: "none",
      wakeHerRetries: false,
    });

    // Link properties change (e.g. SLAAC IPv6 arrived or new Wi-Fi netId) calls pathChanged only
    assert.deepEqual(t.onSignature("wifi", true, true, true), {
      networkKind: "wifi",
      cellularOnly: false,
      action: "pathChanged",
      wakeHerRetries: false,
    });

    // Foreground switch Wi-Fi -> 5G triggers cellularOnly=true + networkChanged + wakeHerRetries
    assert.deepEqual(t.onSignature("cell", true, true, false), {
      networkKind: "cell",
      cellularOnly: true,
      action: "networkChanged",
      wakeHerRetries: true,
    });

    // netLost marks offline & networkPending=true without calling pathChanged on a dead network
    assert.deepEqual(t.onSignature(null, true, true, false), {
      networkKind: "offline",
      cellularOnly: false,
      action: "none",
      wakeHerRetries: false,
    });
    assert.equal(t.networkPending, true);

    // Same network returns after netLost -> networkPending forces networkChanged + wakeHerRetries
    assert.deepEqual(t.onSignature("cell", true, true, false), {
      networkKind: "cell",
      cellularOnly: true,
      action: "networkChanged",
      wakeHerRetries: true,
    });
    assert.equal(t.networkPending, false);

    // 2. Background network switch defers reconnect until foreground
    assert.deepEqual(t.onSignature("wifi", false, true, false), {
      networkKind: "wifi",
      cellularOnly: false,
      action: "none",
      wakeHerRetries: false,
    });
    assert.equal(t.networkPending, true);
    assert.deepEqual(t.onForegroundReconcile("wifi", true), {
      networkKind: "wifi",
      cellularOnly: false,
      action: "networkChanged",
      wakeHerRetries: true,
    });
    assert.equal(t.networkPending, false);

    // 3. RSS-frozen background switch (no callback fired while frozen): foreground reconcile detects wifi -> cell
    assert.deepEqual(t.onForegroundReconcile("cell", true), {
      networkKind: "cell",
      cellularOnly: true,
      action: "networkChanged",
      wakeHerRetries: true,
    });

    // 4. Short grace-window return with unchanged network is a 0ms no-op
    assert.deepEqual(t.onForegroundReconcile("cell", true), {
      networkKind: "cell",
      cellularOnly: true,
      action: "none",
      wakeHerRetries: false,
    });

    // 5. Offline cold start sets networkPending=true so first connectivity wakes Go backoff immediately
    const tOff = new NetworkMonitorTracker();
    const seedOff = tOff.seedInitial(null);
    assert.equal(seedOff.networkKind, "offline");
    assert.equal(tOff.networkPending, true);
    assert.deepEqual(tOff.onSignature("wifi", true, true, false), {
      networkKind: "wifi",
      cellularOnly: false,
      action: "networkChanged",
      wakeHerRetries: true,
    });
  });

  test("HerController.wakeRetries immediately cancels backoff timer and re-opens environment stream", async () => {
    let openCalls = 0;
    const endCallbacks: Array<(err: string) => void> = [];
    const transport: FfiTransport = {
      unary: async () => new ArrayBuffer(0),
      openStream: (method, _req, _onFrame, onEnd) => {
        if (method === "HerOpen") {
          openCalls += 1;
          endCallbacks.push(onEnd);
          return openCalls;
        }
        return 100;
      },
      closeStream: () => {},
    };
    const eng = HermeshEngine.createLive(transport);
    try {
      eng.applyWatchEvent(
        create(WatchResponseSchema, {
          reset: true,
          machines: [
            create(MachineSchema, {
              machineId: "m-wake",
              machineName: "Mac",
              online: true,
              status: create(MachineStatusSchema, {
                her: { enabled: true, running: true, modelReady: true },
              }),
            }),
          ],
        }),
      );
      assert.equal(openCalls, 1, "initial HerOpen should fire once");

      // Simulate stream failure -> async iterator ends -> onClose arms 1s backoff timer
      endCallbacks[0]!("unavailable: network switched");
      await new Promise((resolve) => setTimeout(resolve, 10));
      assert.equal(openCalls, 1, "should be waiting on backoff timer before wakeRetries");

      // Calling wakeRetries() wakes backoff immediately without waiting 1s+
      eng.her.wakeRetries();
      assert.equal(openCalls, 2, "wakeRetries() must immediately reopen HerOpen");

      // While paused, wakeRetries() must remain a safe no-op
      eng.her.pause();
      eng.her.wakeRetries();
      assert.equal(openCalls, 2, "wakeRetries() must not open streams while paused");
    } finally {
      eng.stop();
    }
  });

  test("AppModel.ets aligns network monitor, 15s background grace, foreground pre-resume networkChanged, and Her retry wake", () => {
    const appDir = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
    const appModel = fs.readFileSync(path.join(appDir, "entry/src/main/ets/model/AppModel.ets"), "utf8");

    // 1. Default network queried synchronously at startup and in callbacks
    const monitorFn = appModel.split("private startNetworkMonitor(): void {")[1] ?? "";
    assert.match(monitorFn, /this\.queryDefaultNetworkSignature\(\)/);
    assert.match(monitorFn, /this\.networkTracker\.seedInitial\(/);
    assert.match(monitorFn, /this\.isCurrentDefaultNet\(/);
    assert.match(monitorFn, /nc\.on\('netUnavailable'/);
    // netLost must not call corePathChanged directly
    const netLostBlock = monitorFn.split("nc.on('netLost'")[1]?.split("nc.on('netUnavailable'")[0] ?? "";
    assert.doesNotMatch(netLostBlock, /corePathChanged/);

    // 2. 15s background grace via requestSuspendDelay with immediate fallback to performFullPause
    assert.match(appModel, /BACKGROUND_GRACE_MS:\s*number\s*=\s*15000/);
    const onBgFn = appModel.split("onBackground(): void {")[1]?.split("private queryDefaultNetworkSignature")[0] ?? "";
    assert.match(onBgFn, /backgroundTaskManager\.requestSuspendDelay\(/);
    assert.match(onBgFn, /this\.performFullPause\(\)/);
    assert.match(onBgFn, /flushCachedWorldAsync\(\)/);

    // 3. Foreground reconciles default network, supports 0ms grace return, and calls coreNetworkChanged before coreResume
    const onFgFn = appModel.split("onForeground(): void {")[1]?.split("onBackground(): void {")[0] ?? "";
    assert.match(onFgFn, /this\.queryDefaultNetworkSignature\(\)/);
    assert.match(onFgFn, /this\.networkTracker\.onForegroundReconcile\(/);
    assert.match(onFgFn, /hadPendingGrace\s*&&\s*!this\.isBackgroundPaused/);
    const fullPausePart = onFgFn.split("Returning from full pause")[1] ?? "";
    const netChangedIdx = fullPausePart.indexOf("napi.coreNetworkChanged()");
    const resumeIdx = fullPausePart.indexOf("napi.coreResume()");
    assert.ok(netChangedIdx > 0 && resumeIdx > netChangedIdx, "coreNetworkChanged() must be posted before coreResume()");

    // 4. Watch relayConnected false -> true wakes Her retries
    assert.match(appModel, /!wasRelayConnected\s*&&\s*snapshot\.status\.relayConnected/);
    assert.match(appModel, /eng\.her\.wakeRetries\(\)/);
  });
});

describe("High-Priority Group A: Push, Presence, Badge, App Linking & PasteButton", () => {
  test("Item 1: extractSealedNoticeFromPushPayload prioritizes nested Relay hermesh.n and PushManager uses DEBUG for devEnvironment", async () => {
    // 1. Direct Relay payload (pkg/relay/push.go + pkg/relay/huawei_push.go)
    const realRelayPayload = JSON.stringify({
      aps: {
        alert: { "title-loc-key": "notice.title", "loc-key": "notice.body" },
        "mutable-content": 1,
        "thread-id": "abcd1234abcd1234",
      },
      hermesh: {
        n: "REAL_NESTED_SEALED_B64",
        k: "turn_done",
        t: "abcd1234abcd1234",
        s: 42,
      },
    });
    assert.equal(extractSealedNoticeFromPushPayload(realRelayPayload), "REAL_NESTED_SEALED_B64");

    // 2. Push Kit RemoteNotificationInfo.data wrapped form: {"data": "<extraData JSON>"}
    const wrappedStringData = JSON.stringify({ data: realRelayPayload });
    assert.equal(extractSealedNoticeFromPushPayload(wrappedStringData), "REAL_NESTED_SEALED_B64");

    // 3. Nested object form: {"data": {"hermesh": {"n": "..."}}}
    const wrappedObjData = JSON.stringify({ data: { hermesh: { n: "OBJ_NESTED_B64" } } });
    assert.equal(extractSealedNoticeFromPushPayload(wrappedObjData), "OBJ_NESTED_B64");

    // 4. Nested hermesh.n takes precedence over legacy flat keys when both exist
    const both = JSON.stringify({
      hermesh: { n: "NESTED_WINS" },
      "hermesh.n": "FLAT_DOT",
      hermesh_n: "FLAT_UNDERSCORE",
    });
    assert.equal(extractSealedNoticeFromPushPayload(both), "NESTED_WINS");

    // 5. Legacy flat keys still work as fallbacks
    assert.equal(extractSealedNoticeFromPushPayload(JSON.stringify({ "hermesh.n": "FLAT_DOT" })), "FLAT_DOT");
    assert.equal(extractSealedNoticeFromPushPayload(JSON.stringify({ hermesh_n: "FLAT_UNDERSCORE" })), "FLAT_UNDERSCORE");
    assert.equal(extractSealedNoticeFromPushPayload(""), "");
    assert.equal(extractSealedNoticeFromPushPayload("not-json"), "");

    // 6. PushManager.ets uses BuildProfile DEBUG instead of hardcoded false
    const pushMgr = fs.readFileSync(path.join(etsRootDir, "push/PushManager.ets"), "utf8");
    assert.match(pushMgr, /import\s*\{\s*DEBUG\s*\}\s*from\s*'\.\.\/\.\.\/\.\.\/\.\.\/build\/default\/generated\/profile\/default\/BuildProfile'/);
    assert.match(pushMgr, /engine\.registerHuaweiPush\(token,\s*keys\.pub32,\s*DEBUG,\s*kinds,\s*onlyInUse\)/);
    assert.doesNotMatch(pushMgr, /engine\.registerHuaweiPush\(token,\s*keys\.pub32,\s*false,/);
  });

  test("Item 2: push deep links, quick reply, character avatars, multi-Her labels, and foreground suppression align with iOS", async () => {
    // 1. Multi-Her formatting + avatar names + Want params keep hermesh_her distinct from hermesh_machine
    const herSingle = formatNoticeContent(
      create(NoticeSchema, {
        kind: "her",
        machineId: "m-1",
        machine: "Mac Studio",
        botId: "bot-her",
        botName: "Her",
        herKind: "approval",
        text: "Run rm -rf?",
      }),
      1,
    );
    assert.equal(herSingle.subtitle, "");
    assert.equal(herSingle.avatarName, "her-paw");
    const herMulti = formatNoticeContent(
      create(NoticeSchema, {
        kind: "her",
        machineId: "m-1",
        machine: "Mac Studio",
        botId: "bot-her",
        botName: "Her",
        herKind: "reply",
        text: "Done!",
      }),
      2,
    );
    assert.ok(herMulti.title.includes("Mac Studio"), "multi-Her reply must include machine name");
    assert.equal(herMulti.avatarName, "her-happy");
    const herParams = buildNotificationWantParams(herMulti);
    assert.equal(herParams.hermesh_her, "m-1");
    assert.equal(herParams.hermesh_bot, "bot-her");
    assert.equal(herParams.hermesh_machine, undefined, "Her notice must not set hermesh_machine");

    const machineUpdated = formatNoticeContent(
      create(NoticeSchema, {
        kind: "machine_updated",
        machineId: "m-2",
        machine: "Linux Box",
        text: "0.9.5",
      }),
      2,
    );
    const machineParams = buildNotificationWantParams(machineUpdated);
    assert.equal(machineParams.hermesh_machine, "m-2");
    assert.equal(machineParams.hermesh_her, undefined, "machine_updated must not route to Her");

    // 2. shareOffer and publish Want params
    const shareReq = formatNoticeContent(
      create(NoticeSchema, {
        kind: "share_request",
        offerId: "offer-99",
        person: "Alice",
      }),
    );
    assert.equal(buildNotificationWantParams(shareReq).hermesh_share_offer, "offer-99");

    const pubReq = formatNoticeContent(
      create(NoticeSchema, {
        kind: "publish_request",
        sessionId: "sess-pub-1",
        person: "Bob",
      }),
    );
    assert.equal(buildNotificationWantParams(pubReq).hermesh_publish, "sess-pub-1");

    // 3. Question quickAnswerable + avatarName + HPKE decrypt roundtrip from real Relay JSON
    const qNotice = create(NoticeSchema, {
      kind: "question",
      sessionId: "sess-q1",
      title: "Deploy",
      agent: "claude",
      question: {
        questionId: "q-1",
        items: [
          {
            id: "item-1",
            text: "Continue deploy?",
            options: [{ label: "Yes" }, { label: "No" }],
          },
        ],
      },
    });
    const qFormatted = formatNoticeContent(qNotice);
    assert.equal(qFormatted.quickAnswerable, true);
    assert.equal(qFormatted.avatarName, "agent-claude");
    assert.equal(noticeAvatarName(create(NoticeSchema, { kind: "pairing" })), "shield");

    // Verify NoticeAvatars PNGs were synced to rawfile/notice_avatars/
    for (const stem of ["her-happy", "her-paw", "her-curious", "shield", "agent-claude"]) {
      assert.ok(
        fs.existsSync(path.join(appDir, `entry/src/main/resources/rawfile/notice_avatars/${stem}.png`)),
        `notice_avatars/${stem}.png must be synced`,
      );
    }

    // End-to-end HPKE seal -> Relay payload -> extractSealedNoticeFromPushPayload -> decryptAndFormatSealedNotice
    const recipient = crypto.generateKeyPairSync("x25519");
    const eph = crypto.generateKeyPairSync("x25519");
    const rawPub = (k: crypto.KeyObject) => new Uint8Array(k.export({ type: "spki", format: "der" }).subarray(-32));
    const rawPriv = (k: crypto.KeyObject) => new Uint8Array(k.export({ type: "pkcs8", format: "der" }).subarray(-32));
    const dh = new Uint8Array(crypto.diffieHellman({ privateKey: eph.privateKey, publicKey: recipient.publicKey }));
    const { deriveNoticeHpkeKeyNonce } = await import("./index.ts");
    const { key, nonce } = deriveNoticeHpkeKeyNonce(dh, rawPub(eph.publicKey), rawPub(recipient.publicKey));
    const { toBinary } = await import("@bufbuild/protobuf");
    const plain = toBinary(NoticeSchema, qNotice);
    const cipher = crypto.createCipheriv("aes-128-gcm", key, nonce);
    const ct = Buffer.concat([cipher.update(plain), cipher.final(), cipher.getAuthTag()]);
    const sealed = Buffer.concat([Buffer.from(rawPub(eph.publicKey)), ct]).toString("base64");
    const relayWire = JSON.stringify({
      data: JSON.stringify({
        aps: { "mutable-content": 1 },
        hermesh: { n: sealed, k: "question", t: "thread-q1", s: 9 },
      }),
    });
    const extracted = extractSealedNoticeFromPushPayload(relayWire);
    assert.equal(extracted, sealed);
    const nodeCrypto: NoticeCryptoProvider = {
      x25519PublicFromPrivate: () => rawPub(recipient.publicKey),
      x25519Dh: (_priv, peerPub) => {
        const spki = Buffer.concat([
          Buffer.from("302a300506032b656e032100", "hex"),
          Buffer.from(peerPub),
        ]);
        const pubObj = crypto.createPublicKey({ key: spki, format: "der", type: "spki" });
        return new Uint8Array(crypto.diffieHellman({ privateKey: recipient.privateKey, publicKey: pubObj }));
      },
      aes128GcmOpen: (k16, iv12, ctTag) => {
        const d = crypto.createDecipheriv("aes-128-gcm", k16, iv12);
        d.setAuthTag(ctTag.subarray(ctTag.length - 16));
        return new Uint8Array(Buffer.concat([d.update(ctTag.subarray(0, ctTag.length - 16)), d.final()]));
      },
    };
    const opened = await decryptAndFormatSealedNotice(extracted, rawPriv(recipient.privateKey), nodeCrypto, 2);
    assert.equal(opened.kind, "question");
    assert.equal(opened.info.session, "sess-q1");
    assert.equal(opened.info.question, "q-1");
    assert.deepEqual(opened.options, ["Yes", "No"]);

    // 4. ArkTS wiring checks: RemoteNotificationExtAbility, EntryAbility, AppModel, module.json5
    const extSrc = fs.readFileSync(path.join(etsRootDir, "push/RemoteNotificationExtAbility.ets"), "utf8");
    assert.ok(extSrc.includes("readHerEnvironmentsCount(el2Dir)"));
    assert.ok(extSrc.includes("loadNoticeAvatarPixelMap("));
    assert.ok(extSrc.includes("buildNotificationWantParams(formatted)"));
    assert.ok(extSrc.includes("setBadgeNumber:"));
    assert.ok(extSrc.includes("wantAgent:"));

    const abilitySrc = fs.readFileSync(path.join(etsRootDir, "entryability/EntryAbility.ets"), "utf8");
    assert.ok(abilitySrc.includes("pushService.receiveMessage('IM'"));
    assert.ok(abilitySrc.includes("pushService.receiveMessage('DEFAULT'"));
    assert.ok(abilitySrc.includes("strParam('hermesh_her')"));
    assert.ok(abilitySrc.includes("strParam('hermesh_share_offer')"));
    assert.ok(abilitySrc.includes("strParam('hermesh_publish')"));
    assert.ok(abilitySrc.includes("hermesh_reply_text"));

    const appModelSrc = fs.readFileSync(path.join(etsRootDir, "model/AppModel.ets"), "utf8");
    assert.ok(appModelSrc.includes("this.pendingNotificationParams = params;"));
    assert.ok(appModelSrc.includes("this.pendingNotificationParams !== null"));
    assert.ok(appModelSrc.includes("handleForegroundPushPayload("));
    assert.ok(appModelSrc.includes("isShowingSession("));
    assert.ok(appModelSrc.includes("isShowingHer("));
    assert.ok(appModelSrc.includes("openShareNotice("));
    assert.ok(appModelSrc.includes("createSheetEntry('Publish'"));
    assert.ok(appModelSrc.includes("createRouteEntry('Machine', resolved.notifyMachineId"));

    const modJson = JSON.parse(fs.readFileSync(path.join(appDir, "entry/src/main/module.json5"), "utf8"));
    const skills = modJson.module.abilities[0].skills as Array<{ actions?: string[] }>;
    assert.ok(skills.some((s) => s.actions?.includes("action.ohos.push.listener")));
  });

  test("Item 3: onlyInUse gates ReportActivity on activity.on, runs 10s heartbeat, checks 4 prefs, exposes snapshot.activity, gates UI & rolls back Cancel, emits onlyInUse card, and resets on sign-out", async () => {
    // 1. WorldSnapshotDto exposes activity; reportForegroundActivity strictly enforces activity.on == true
    const reportCalls: Array<string> = [];
    const { ActivitySchema, DeviceSchema } = await import("@hermesh/proto/local");
    const transport: FfiTransport = {
      async unary(method) {
        reportCalls.push(method);
        return new ArrayBuffer(0);
      },
      openStream() {
        return 1;
      },
      closeStream() {},
    };
    const eng = HermeshEngine.createLive(transport);
    try {
      assert.equal(eng.snapshot().activity, null);
      await eng.reportForegroundActivity(true, true);
      assert.equal(reportCalls.length, 0, "must NOT call ReportActivity when activity is absent");

      eng.applyWatchEvent(
        create(WatchResponseSchema, {
          reset: true,
          activity: create(ActivitySchema, { on: false, inUseElsewhere: false, alerts: false }),
        }),
      );
      assert.deepEqual(eng.snapshot().activity, { on: false, inUseElsewhere: false, alerts: false });
      await eng.reportForegroundActivity(true, true);
      assert.equal(reportCalls.length, 0, "must NOT call ReportActivity when activity.on == false");

      eng.applyWatchEvent(
        create(WatchResponseSchema, {
          activity: create(ActivitySchema, { on: true, inUseElsewhere: true, alerts: true }),
        }),
      );
      assert.deepEqual(eng.snapshot().activity, { on: true, inUseElsewhere: true, alerts: true });
      await eng.reportForegroundActivity(true, true);
      assert.equal(reportCalls.length, 1, "must call ReportActivity once activity.on == true");
    } finally {
      eng.stop();
    }

    // 2. alerts combines OS alert permission with all 4 in-app notification toggles
    assert.equal(computeActivityAlerts(true, true, true, true, true), true);
    assert.equal(computeActivityAlerts(false, true, true, true, true), false);
    assert.equal(computeActivityAlerts(true, false, true, true, true), false);
    assert.equal(computeActivityAlerts(true, true, false, true, true), false);
    assert.equal(computeActivityAlerts(true, true, true, false, true), false);
    assert.equal(computeActivityAlerts(true, true, true, true, false), false);

    // 3. computeReminders emits onlyInUse card iff relay supports activity, Mac device exists, OS notifications on, not told & not already on
    const baseWorld = {
      ...emptyWorld,
      loaded: true,
      activity: create(ActivitySchema, { on: false }),
      devices: [
        create(DeviceSchema, { keyId: "phone-1", thisDevice: true, platform: "harmonyos" }),
        create(DeviceSchema, { keyId: "mac-1", thisDevice: false, platform: "macos" }),
      ],
    };
    const cardsShown = computeReminders(baseWorld, {
      guideState: "done",
      notificationsAllowed: true,
      hideSecondDevice: true,
      isDemo: false, putOff: [],
      onlyInUseTold: false,
      onlyInUseEnabled: false,
      deviceLabel: "Phone",
    });
    const onlyCard = cardsShown.find((c) => c.kind === "onlyInUse");
    assert.ok(onlyCard, "onlyInUse reminder must be emitted when Mac exists and relay supports activity");
    assert.equal(onlyCard.action, L("Take a Look"));
    assert.equal(onlyCard.later, L("You can find it later in Settings"));

    // Suppressed if already told, already enabled, notifications off, demo, no Mac, or relay lacks activity
    assert.equal(
      computeReminders(baseWorld, {
        guideState: "done",
        notificationsAllowed: true,
        hideSecondDevice: true,
        isDemo: false, putOff: [],
        onlyInUseTold: true,
        onlyInUseEnabled: false,
      }).some((c) => c.kind === "onlyInUse"),
      false,
    );
    assert.equal(
      computeReminders(baseWorld, {
        guideState: "done",
        notificationsAllowed: true,
        hideSecondDevice: true,
        isDemo: false, putOff: [],
        onlyInUseTold: false,
        onlyInUseEnabled: true,
      }).some((c) => c.kind === "onlyInUse"),
      false,
    );
    assert.equal(
      computeReminders(
        { ...baseWorld, activity: undefined },
        { guideState: "done", notificationsAllowed: true, hideSecondDevice: true, isDemo: false, putOff: [] },
      ).some((c) => c.kind === "onlyInUse"),
      false,
    );
    assert.equal(
      computeReminders(
        { ...baseWorld, devices: [create(DeviceSchema, { keyId: "phone-1", thisDevice: true, platform: "harmonyos" })] },
        { guideState: "done", notificationsAllowed: true, hideSecondDevice: true, isDemo: false, putOff: [] },
      ).some((c) => c.kind === "onlyInUse"),
      false,
    );

    // 4. AppModel 10s heartbeat, privacy gate, 4-switch alerts, and sign-out reset
    const appModelSrc = fs.readFileSync(path.join(etsRootDir, "model/AppModel.ets"), "utf8");
    assert.match(appModelSrc, /ACTIVITY_HEARTBEAT_MS:\s*number\s*=\s*10000/);
    assert.ok(appModelSrc.includes("computeActivityAlerts(alertsEnabled(), p.questions, p.results, p.herReplies, p.herRequests)"));
    assert.ok(appModelSrc.includes("this.reconcileActivityHeartbeat()"));
    assert.ok(appModelSrc.includes("this.stopActivityHeartbeat()"));
    assert.ok(appModelSrc.includes("prefs.onlyInUse = false;"));
    assert.ok(appModelSrc.includes("this.setBoolPref('notificationPrefs.onlyInUseTold', false);"));

    // 5. AccountSettingsAndSheetsView capability gate & Cancel visual rollback
    const accountSrc = fs.readFileSync(path.join(etsRootDir, "views/AccountSettingsAndSheetsView.ets"), "utf8");
    assert.ok(accountSrc.includes("if (this.activitySupported || this.prefs.onlyInUse)"));
    assert.ok(accountSrc.includes("this.onlyInUseToggleOn = this.prefs.onlyInUse;"));

    // 6. RemindersView passes onlyInUse options and handles card actions
    const overviewSrc = fs.readFileSync(path.join(etsRootDir, "views/RemindersView.ets"), "utf8");
    assert.ok(overviewSrc.includes("onlyInUseTold:"));
    assert.ok(overviewSrc.includes("onlyInUseEnabled:"));
    assert.ok(overviewSrc.includes("r.kind === 'onlyInUse'"));
  });

  test("Item 4: unified SHA-256 notification IDs, structured delivery retraction (Her botId & pairing tag fixes), desktop badge sync, and push cache invalidation", () => {
    // 1. notifyIdForThread matches Go pkg/relay/huawei_push.go SHA-256 big-endian uint32 & 0x7fffffff || 1
    for (const thread of ["her:m1:bot1", "pairing", "sess-abc-123", "机器-utf8"]) {
      const digest = crypto.createHash("sha256").update(Buffer.from(thread, "utf8")).digest();
      const expected = (digest.readUInt32BE(0) & 0x7fffffff) || 1;
      assert.equal(notifyIdForThread(thread), expected);
    }
    assert.equal(notifyIdForThread(""), 1);

    // 2. Structured delivery record fixes Her ('her:m1:bot1' vs 'her:m1') and Pairing ('pairing' vs 'pairing:code') mismatches
    const herFormatted = formatNoticeContent(
      create(NoticeSchema, {
        kind: "her",
        machineId: "m1",
        botId: "bot-42",
        botName: "Her",
        text: "Ready",
      }),
    );
    assert.equal(herFormatted.threadId, "her:m1:bot-42");
    const herRecord = noticeDeliveryRecordFromFormatted(notifyIdForThread("t-her"), "t-her", 5, herFormatted);
    assert.equal(herRecord.kind, "her");
    assert.equal(herRecord.machineId, "m1");
    assert.equal(herRecord.botId, "bot-42");

    // Still unread -> NOT settled
    assert.equal(
      isNoticeDeliverySettled(
        herRecord,
        [],
        [{ machineId: "m1", online: true, herEnabled: true, herUnread: 2 }],
        [],
      ),
      false,
    );
    // Read on m1 (herUnread == 0, online) -> SETTLED even though threadId had :bot-42
    assert.equal(
      isNoticeDeliverySettled(
        herRecord,
        [],
        [{ machineId: "m1", online: true, herEnabled: true, herUnread: 0 }],
        [],
      ),
      true,
    );
    // Legacy fallback without record.kind still parses her:<machineId>:<botId>
    assert.equal(
      isNoticeDeliverySettled(
        { id: 1, thread: "", seq: 0, kind: "", sessionId: "", machineId: "", botId: "", pairingCode: "", tag: "her:m1:bot-42" },
        [],
        [{ machineId: "m1", online: true, herEnabled: true, herUnread: 0 }],
        [],
      ),
      true,
    );

    // Pairing notice has threadId === "pairing" (not "pairing:CODE"), yet structured pairingCode settles accurately
    const pairingFormatted = formatNoticeContent(
      create(NoticeSchema, {
        kind: "pairing",
        pairingCode: "PAIR-777",
        pairingLabel: "MacBook Pro",
      }),
    );
    assert.equal(pairingFormatted.threadId, "pairing");
    const pairingRecord = noticeDeliveryRecordFromFormatted(notifyIdForThread("t-pair"), "t-pair", 1, pairingFormatted);
    assert.equal(pairingRecord.pairingCode, "PAIR-777");
    assert.equal(isNoticeDeliverySettled(pairingRecord, [], [], [{ code: "PAIR-777" }]), false);
    assert.equal(isNoticeDeliverySettled(pairingRecord, [], [], [{ code: "OTHER-999" }]), true);
    // Legacy fallback tag === "pairing" settles when no active pairings remain
    assert.equal(
      isNoticeDeliverySettled(
        { id: 2, thread: "", seq: 0, kind: "", sessionId: "", machineId: "", botId: "", pairingCode: "", tag: "pairing" },
        [],
        [],
        [],
      ),
      true,
    );

    // 3. Shared badge items calculation & incremental notice updates match iOS NoticeKey
    const worldBadge = badgeItemsFromWorld(
      [
        { sessionId: "s-wait", machineId: "m1", status: "waiting", turnCount: 1, unread: true, needsAttention: true, pendingProposals: 0, isHer: false },
        { sessionId: "s-idle", machineId: "m1", status: "idle", turnCount: 1, unread: false, needsAttention: false, pendingProposals: 0, isHer: false },
      ],
      [{ code: "PAIR-777" }],
      [
        { machineId: "m1", online: true, herEnabled: true, herUnread: 3 },
        { machineId: "m2", online: true, herEnabled: true, herUnread: 0 },
      ],
    );
    assert.deepEqual(worldBadge, ["her:m1", "pairing:PAIR-777", "session:s-wait"]);

    const afterTurnDone = applyNoticeToBadgeItems(worldBadge, "turn_done", "s-wait", "m1", "");
    assert.deepEqual(afterTurnDone, ["her:m1", "pairing:PAIR-777"]);
    const afterNewQuestion = applyNoticeToBadgeItems(afterTurnDone, "question", "s-new", "m1", "");
    assert.deepEqual(afterNewQuestion, ["her:m1", "pairing:PAIR-777", "session:s-new"]);
    assert.equal(badgeItemForDelivery(herRecord), "her:m1");
    assert.equal(badgeItemForDelivery(pairingRecord), "pairing:PAIR-777");

    // 4. PushManager & AppModel use SHA-256 (no FNV-1a), setBadgeNumber, and invalidate cache on machine/account changes
    const pushMgrSrc = fs.readFileSync(path.join(etsRootDir, "push/PushManager.ets"), "utf8");
    assert.doesNotMatch(pushMgrSrc, /2166136261|hashTagToNotificationId/);
    assert.ok(pushMgrSrc.includes("notificationManager.setBadgeNumber("));
    assert.ok(pushMgrSrc.includes("notifyIdForThread("));
    assert.ok(pushMgrSrc.includes("isNoticeDeliverySettled("));
    assert.ok(pushMgrSrc.includes("export function invalidatePushRegistration()"));

    const appModelSrc = fs.readFileSync(path.join(etsRootDir, "model/AppModel.ets"), "utf8");
    assert.ok(appModelSrc.includes("invalidatePushRegistration()"));
    assert.ok(appModelSrc.includes("this.syncBadge("));
    assert.ok(appModelSrc.includes("clearDesktopBadge("));
  });

  test("Item 5: module.json5 App Linking matches https://hermesh.io/s#... without trailing slash", () => {
    const modJson = JSON.parse(fs.readFileSync(path.join(appDir, "entry/src/main/module.json5"), "utf8"));
    const skills = modJson.module.abilities[0].skills as Array<{
      domainVerify?: boolean;
      uris?: Array<{ scheme?: string; host?: string; pathStartWith?: string }>;
    }>;
    const appLinkSkill = skills.find((s) => s.domainVerify === true);
    assert.ok(appLinkSkill && Array.isArray(appLinkSkill.uris), "EntryAbility must declare domainVerify App Linking skill");
    const shareUri = appLinkSkill.uris!.find((u) => u.scheme === "https" && u.host === "hermesh.io" && u.pathStartWith === "s");
    assert.ok(shareUri, 'App Linking must declare pathStartWith: "s" (not "s/")');
    assert.equal(
      appLinkSkill.uris!.some((u) => u.pathStartWith === "s/"),
      false,
      'App Linking must not contain trailing-slash "s/"',
    );
    // Verify deep link parser accepts https://hermesh.io/s#<params>
    const parsed = parseHermeshDeepLink("https://hermesh.io/s#t=tok123&o=offer456");
    assert.equal(parsed.kind, "shareInvite");
  });

  test("Item 6: all clipboard reads are gated behind HarmonyOS native PasteButton security controls", () => {
    const screenSrc = fs.readFileSync(path.join(etsRootDir, "views/ScreenAndSigningOverlays.ets"), "utf8");
    const accountSrc = fs.readFileSync(path.join(etsRootDir, "views/AccountSettingsAndSheetsView.ets"), "utf8");

    // 1. Remote desktop keybar uses PasteButton with PasteButtonOnClickResult.SUCCESS
    assert.ok(screenSrc.includes("PasteButton({"));
    assert.ok(screenSrc.includes("PasteButtonOnClickResult.SUCCESS"));
    assert.ok(screenSrc.includes("this.pasteFromDeviceClipboard()"));
    assert.doesNotMatch(screenSrc, /renderKeyButton\('paste'\)/);

    // 2. Wake webhook URL & Key inputs both use PasteButton (2 instances) instead of plain Button(L('Paste'))
    const accountPasteButtons = accountSrc.match(/PasteButton\(\{/g) ?? [];
    assert.equal(accountPasteButtons.length, 2, "WakeSheet must render two PasteButton controls (URL and Key)");
    assert.ok(accountSrc.includes("PasteButtonOnClickResult.SUCCESS"));
    assert.doesNotMatch(accountSrc, /Button\(L\('Paste'\)\)/);
  });
});

describe("Harmony signing and hosted agent identity", () => {
  test("only one strict provider operation on the selected machine skips the sheet", async (t) => {
    t.mock.timers.enable({ apis: ["setTimeout"] });
    let emit!: (frame: ArrayBuffer) => void;
    let finish!: (response: ArrayBuffer) => void;
    const engine = HermeshEngine.createLive({
      unary: () => new Promise<ArrayBuffer>((resolve) => { finish = resolve; }),
      openStream(method, _bytes, frame) {
        if (method === "WatchSigningRequests") emit = frame;
        return 1;
      },
      closeStream() {},
    });
    const batches: SigningBatchDto[] = [];
    engine.startWatching(() => {}, (batch) => batches.push(batch));
    const operation = create(MaintainProviderSchema, {
      provider: "claude", action: "update", requestId: "id", expectedVersion: "1", targetVersion: "2",
    });
    let id = 0;
    function push(machine = "m", op = operation, corrupt = false, batchId = "") {
      const body = toBinary(AdminCommandSchema, create(AdminCommandSchema, {
        targetMachineId: machine, command: { case: "maintainProvider", value: op },
      }));
      const request = makeSignReq(SIGNING_TYPES.ADMIN_COMMAND, body, String(++id));
      request.batchId = batchId;
      if (corrupt) request.message[0] ^= 1;
      emit(toBinary(SigningRequestSchema, request).slice().buffer);
    }
    try {
      const pending = engine.client.maintainProvider({ machineId: "m", operation });
      push("other");
      for (const key of ["provider", "requestId", "expectedVersion", "targetVersion", "action"]) {
        push("m", { ...operation, [key]: key === "action" ? "install" : "different" });
      }
      push("m", operation, true);
      push("m", operation, false, "multi");
      push("m", operation, false, "multi");
      push();
      push();
      t.mock.timers.tick(150);
      assert.ok(batches[6].refusalError);
      assert.equal(batches[7].cards.length, 2);
      assert.deepEqual(batches.map((b) => !!b.expected), [false, false, false, false, false, false, false, false, true, false]);
      finish(new ArrayBuffer(0));
      await pending;
      const admin = engine.renameMachine("m", "new");
      push();
      t.mock.timers.tick(150);
      assert.equal(batches.at(-1)?.expected, true);
      finish(new ArrayBuffer(0));
      await admin;
      const unused = engine.renameMachine("m", "same");
      finish(new ArrayBuffer(0));
      await unused;
      push();
      t.mock.timers.tick(150);
      assert.equal(batches.at(-1)?.expected, false);
    } finally {
      engine.stop();
    }
  });

  test("signing reconnects after 1s, survives open failure, and stops on logout or teardown", async (t) => {
    t.mock.timers.enable({ apis: ["setTimeout"] });
    let opens = 0;
    let end!: (error: string) => void;
    const engine = HermeshEngine.createLive({
      unary: async () => new ArrayBuffer(0),
      openStream(method, _bytes, _frame, onEnd) {
        if (method === "WatchSigningRequests") {
          if (++opens === 2) throw new Error("offline");
          end = onEnd;
        }
        return opens;
      },
      closeStream() {},
    });
    engine.startWatching(() => {}, () => {});
    end("offline");
    t.mock.timers.tick(999);
    assert.equal(opens, 1);
    t.mock.timers.tick(1);
    assert.equal(opens, 2);
    t.mock.timers.tick(1000);
    assert.equal(opens, 3);
    end("");
    await engine.signOutAccount();
    t.mock.timers.tick(2000);
    assert.equal(opens, 3);
    await engine.setupNewAccount("relay");
    assert.equal(opens, 4);
    end("");
    engine.stop();
    t.mock.timers.tick(2000);
    assert.equal(opens, 4);
  });

  test("ArkTS queue drains after rejection or remote cancellation and protects the digits", async () => {
    // Node has no ArkUI window or HUKS. Run the actual model callbacks with those boundaries stubbed.
    const src = fs.readFileSync(path.join(etsRootDir, "model/AppModel.ets"), "utf8");
    assert.doesNotMatch(src, /expectedSigningUntilMs|expectInAppSigning/);
    assert.match(src, /await this\.setPrivacyScreen\(true\)[^]*?await eng\.submitSignatures[^]*?this\.joinMatchOverlay = matchInfo/);
    assert.match(src, /await win\.setWindowPrivacyMode\(enabled\)/);
    const methods = src.slice(src.indexOf("      (batch: SigningBatchDto) => {"), src.indexOf("  async confirmOwnerBiometric"));
    const script = stripTypeScriptTypes(`
      class Queue {
        signingBatch = null; signingQueue = []; joinMatchOverlay = null; signingBusy = false;
        notify() {} showProblem() {} setPrivacyScreen(value) { this.privacy = value; return this.allowed; }
        engine = {
          rejectSigningBatch: async () => {}, getSigningPayloads: () => [],
          computeBatchJoinMatch: () => ({ digits: "12" }),
          submitSignatures: async () => { this.submitted = true; }
        };
        bind(eng) { eng.startWatching(
        ${methods}
      }
      const q = new Queue();
      q.bind({ startWatching(push, cancel) { q.push = push; q.cancel = cancel; } });
      q;
    `);
    const q = runInNewContext(script, { DEBUG: false, signBatchWithHuks: async () => [], L: String, Error });
    for (const batchId of ["a", "b", "c", "d"]) q.push({ batchId, refusalError: "" });
    q.cancel("c");
    await q.cancelCurrentSigningBatch();
    assert.equal(q.signingBatch.batchId, "b");
    q.cancel("b");
    assert.equal(q.signingBatch.batchId, "d");
    assert.equal(q.privacy, true);
    q.allowed = false;
    await q.approveCurrentSigningBatch();
    assert.equal(q.joinMatchOverlay, null);
    assert.ok(!q.submitted);
    q.allowed = true;
    await q.approveCurrentSigningBatch();
    assert.equal(q.joinMatchOverlay.digits, "12");
    assert.ok(q.submitted);
    q.push({ batchId: "e", refusalError: "" });
    assert.equal(q.signingBatch, null);
    q.dismissJoinMatchOverlay();
    assert.equal(q.signingBatch.batchId, "e");
    q.push({ batchId: "f", refusalError: "" });
    q.submitted = false;
    const signing = q.approveCurrentSigningBatch();
    q.cancel("e");
    await signing;
    assert.equal(q.submitted, false);
    assert.equal(q.signingBatch.batchId, "f");
    q.cancel("f");
    assert.equal(q.privacy, false);
  });

  test("hosted logo requires the exact app and an official domain or subdomain", () => {
    const src = fs.readFileSync(path.join(etsRootDir, "design/Theme.ets"), "utf8");
    const functions = src.slice(src.indexOf("const hostedAgentDomains"), src.indexOf("function hsvToHex"));
    const icon = runInNewContext(stripTypeScriptTypes(functions.replace(/^export /gm, "") + "\nrawfileIconForAgent"));
    for (const [name, domain, key] of [
      ["Claude", "claude.ai", "claude"], ["Muse", "meta.ai", "muse"], ["ChatGPT", "chatgpt.com", "codex"],
      ["Cursor", "cursor.com", "cursor"], ["Grok Bot", "cursor.com", "grokbot"],
      ["Grok Bot", "anysphere.cursor-mcp", "grokbot"],
    ]) {
      for (const prefix of ["", "auth."]) assert.equal(icon(`${name} (${prefix}${domain})`), `icons/logo_${key}.png`);
      for (const host of ["evil.com", "x" + domain, domain + ".evil.com", "x/." + domain]) {
        assert.equal(icon(`${name} (${host})`), "");
      }
    }
    for (const id of ["Claude (chatgpt.com)", "Gemini (google.com)", "Claude Code (claude.ai)", "Claude(evil.com)"]) {
      assert.equal(icon(id), "");
    }
    assert.equal(icon("Claude Code"), "icons/logo_claude.png");
  });
});

describe("Harmony navigation, project groups and environment maintenance", () => {
  const view = (name: string) => fs.readFileSync(path.join(etsRootDir, "views", name + ".ets"), "utf8");
  const hub = view("NewSessionView");
  const drawer = view("SidebarView");
  const env = view("EnvironmentsGrantsAccountView");
  const sheets = view("AccountSettingsAndSheetsView");
  const her = view("HerSubPagesView");
  // Node cannot mount ArkUI. Run the actual state transitions with UI effects stubbed,
  // and check that the ArkUI entry points bind those transitions.
  const engineFor = (unary: FfiTransport["unary"]) => {
    const engine = HermeshEngine.createLive({ unary, openStream: () => 1, closeStream() {} });
    engine.her.pause();
    return engine;
  };

  test("10. drops use the compound order ID once and migrate only to another raw machine ID", () => {
    const src = fs.readFileSync(path.join(etsRootDir, "model/AppModel.ets"), "utf8");
    const drop = src.slice(src.indexOf("  dropSession("), src.indexOf("  getNotificationPrefs("));
    const model = runInNewContext(stripTypeScriptTypes(`
      new class {
        world = { status: { ownerId: 'owner' }, sessions: [{sessionId: 'a', machineId: 'm'}], machines: [] };
        sessionOrders() { return {}; }
        setPref(key, value) { this.order = value; }
        notify() {}
        getEngine() { return null; }
        openSheet(sheet) { this.destination = sheet; }
        ${drop}
      }
    `), { createSheetEntry: (_kind: string, _id: string, destination: string) => destination });
    const rows = [{ sessionId: "a" }, { sessionId: "b" }];
    model.dropSession("a", { grouping: "machine", id: "machine:m", key: "m", rows }, "b");
    assert.equal(model.destination, undefined);
    assert.deepEqual(JSON.parse(model.order), { "machine:m": ["b", "a"] });
    model.dropSession("a", { grouping: "machine", id: "machine:m2", key: "m2", rows }, "b");
    assert.equal(model.destination, "m2");
    assert.match(drawer, /sec\.key === m\.machineId/);
    assert.match(drawer, /toggleSectionCollapsed\(sec\.id\)/);
    assert.match(drawer, /findMachineById\(sec\.key\)/);
  });

  test("11. editing a description preserves offByDefault and only Git repositories are eligible", async () => {
    let saved = new Uint8Array();
    const engine = engineFor(async (method, bytes) => {
      if (method === "SetProjectGroup") saved = bytes.slice();
      return new ArrayBuffer(0);
    });
    try {
      const snapshot = engine.applyWatchEvent(create(WatchResponseSchema, {
        reset: true,
        projects: [
          { machineId: "m", projectId: "shop", members: [{ projectId: "api" }, { projectId: "db", offByDefault: true }] },
          { machineId: "m", projectId: "docs", repo: false },
          { machineId: "m", projectId: "ui", repo: true },
        ],
      }));
      const group = snapshot.projects.find((p) => p.isGroup)!;
      assert.deepEqual(group.offByDefaultIds, ["db"]);
      const init = env.slice(env.indexOf("  private syncGroupFields"), env.indexOf("  private setWorkspaceMode"));
      const addable = env.slice(env.indexOf("  private addableReposForGroup"), env.indexOf("  private saveGroupConfig"));
      const editor = runInNewContext(stripTypeScriptTypes(`
        new class { machineId = 'm'; world = snapshot; findProject() { return group; } ${init} ${addable} }
      `), { snapshot, group });
      editor.syncGroupFields();
      assert.equal(editor.addableReposForGroup(group).map((p: { projectId: string }) => p.projectId).join(), "ui");
      await engine.saveProjectGroupConfig("m", "shop", "", "new", group.memberIds, editor.defaultMemberIds);
      assert.deepEqual(fromBinary(SetProjectGroupRequestSchema, saved).group?.members.map((m) => m.offByDefault), [false, true]);
      assert.equal(memberProjectId("~/code/shop", "~/code/shop/api", ["shop-api"], true), "shop-api-2");
      assert.match(sheets, /p\.isRepo && !p\.isGroup/);
      assert.match(sheets, /enabled\(this\.sheet\.secondExtra\.trim\(\).length === 0\)/);
      for (const page of [sheets, env]) assert.match(page, /abilities.includes\('project_group_subset'\)/);
    } finally {
      engine.stop();
    }
  });

  test("12. machine menus, session actions, deletion consequences and archive choices are shared", () => {
    assert.match(drawer, /MachineMenuItems\(this.sectionMachine\(sec\)!, true/);
    for (const page of [hub, drawer]) {
      assert.match(page, /SessionActions\(\{/);
      assert.match(page, /sessionDeleteMessage\(/);
    }
    const shared = view("SessionActions");
    const methods = shared.slice(shared.indexOf("  private rowPrimaryActionSpecs"), shared.indexOf("  @Builder", shared.indexOf("  private rowPrimaryActionSpecs")));
    const actions = runInNewContext(stripTypeScriptTypes(`new class { ${methods} }`), { L: String });
    const row = { indentLevel: 0, isActive: true, branch: "", isArchivable: true, sharedPeople: 2, published: true };
    const ids = actions.rowPrimaryActionSpecs(row).map((a: { id: string }) => a.id);
    for (const action of ["migrate", "interrupt", "archive", "pin", "rename"]) assert.ok(ids.includes(action));
    const body = shared.slice(shared.indexOf("export function sessionDeleteMessage"), shared.indexOf("@Component\nexport struct SessionActions"));
    const warn = runInNewContext(stripTypeScriptTypes(body.replace("export ", "") + "\nsessionDeleteMessage"), {
      L: String, currentLanguage: () => "en",
    });
    assert.match(warn({ ...row, isHer: true }), /interrupted.*tasks it sent.*lose access.*link stops working/);
    for (const page of [hub, drawer, view("SessionDetailView")]) assert.match(page, /ArchiveConfirmModal\(\{/);
    assert.match(shared, /this\.hasRowGitPreview\(this\.actionMenuRow\)/);
    assert.match(shared, /this\.alsoDeleteFiles \? L\('Archive and Delete'\)[^]*this\.alsoDeleteFiles \? this\.palette\.danger/);
    assert.match(shared, /this\.showAllLocalFiles \? files : files.slice\(0, 3\)/);
    assert.match(shared, /Math.max\(this\.childCount, this\.check\.childCount\)/);
  });

  test("13. daemon packages, cross-device cancellation, stable releases, offline history and Her prompts", async () => {
    const calls = new Map<string, Uint8Array>();
    const engine = engineFor(async (method, bytes) => {
      calls.set(method, bytes);
      if (method.endsWith("StartSession")) {
        return toBinary(StartSessionResponseSchema, create(StartSessionResponseSchema, {
          session: { sessionId: "chat", machineId: "m", agent: "her" },
        })).slice().buffer;
      }
      return new ArrayBuffer(0);
    });
    try {
      for (const platform of ["windows/amd64", "darwin/amd64"]) {
        engine.applyWatchEvent(create(WatchResponseSchema, {
          reset: true, machines: [{ machineId: "m", online: true, status: {
            platform, her: { enabled: true, running: true, modelReady: true },
            providerMaintenance: [{ provider: "custom", package: "@test/cli", targetVersion: "2.0.0" }],
            providerOperations: ["old", "remote"].map((requestId, n) => ({
              request: { provider: "custom", requestId, action: "install" }, phase: n ? "waiting" : "failed",
              updatedUnixMs: BigInt(n), detail: "install failed",
            })),
          } }],
        }));
        const detail = engine.getMachineDetail("m")!;
        const p = detail.providers[0];
        assert.equal(p.packageName, "@test/cli");
        assert.equal(p.activeRequestId, "remote");
        assert.deepEqual(detail.providerOperations.map((op) => op.requestId), ["remote", "old"]);
        await engine.maintainAgentProvider("m", "custom", "cancel", p.activeRequestId);
        assert.equal(fromBinary(MaintainProviderRequestSchema, calls.get("MaintainProvider")!).operation?.requestId, "remote");
      }
      await assert.rejects(engine.maintainAgentProvider("m", "custom", "cancel"));
      for (const fix of [false, true]) {
        const session = await engine.startHerProviderInstall("m", "custom", fix, "https://example.org/docs", "");
        assert.equal(session.sessionId, "chat");
        const bytes = [...calls].find(([key]) => key.endsWith("StartSession"))![1];
        const request = fromBinary(StartSessionRequestSchema, bytes);
        assert.equal(request.modelSelection?.instanceId, "her");
        assert.equal(request.machineId, "m");
        assert.match(request.initialPrompt, fix ? /install failed/ : /example.org/);
      }
      engine.applyWatchEvent(create(WatchResponseSchema, { machines: [{ machineId: "m", online: false }] }));
      assert.equal(engine.getMachineDetail("m")?.providerOperations.length, 2);
      await assert.rejects(engine.startHerProviderInstall("m", "custom", false, "", ""));
      assert.equal(hasProviderUpdate("1.2.3", "2.0.0-beta.1"), false);
      assert.equal(hasProviderUpdate("1.2.3", "1.2.4"), true);
      assert.match(env, /action === 'cancel' \? p.activeRequestId/);
      assert.match(env, /return .*providerOperations \?\? \[\]/);
    } finally {
      engine.stop();
    }
  });

  test("14. unknown methods allow probing, explicit gaps and unimplemented show upgrade until supported", async () => {
    const src = view("NeedsUpdateView");
    const fn = src.slice(src.indexOf("export function needsUpdate"), src.indexOf("@Component"));
    const needs = runInNewContext(stripTypeScriptTypes(fn.replace("export ", "") + "\nneedsUpdate"));
    assert.equal(needs([], "ListFolders"), false);
    assert.equal(needs(["ListRepos"], "ListFolders"), true);
    assert.equal(needs(["ListFolders"], "ListFolders"), false);
    assert.equal(needs([], "", "unimplemented: not supported"), true);
    assert.equal(needs([], "", "permission_denied: unavailable"), false);
    const engine = engineFor(async () => { throw new Error("unimplemented: skills"); });
    try {
      const update = (methods: string[]) => engine.applyWatchEvent(create(WatchResponseSchema, {
        machines: [{ machineId: "m", online: true, her: { enabled: true, running: true, methods } }],
      }));
      update([]);
      await assert.rejects(engine.her.loadSkills());
      assert.ok(engine.her.getState().missingMethods?.includes("skills/list"));
      update(["skills/list"]);
      assert.deepEqual(engine.her.getState().missingMethods, []);
    } finally {
      engine.stop();
    }
    for (const page of [env, sheets, her]) assert.match(page, /NeedsUpdateView\(\{/);
    for (const m of ["TestNetworkProxy", "ListWorkspaces", "TestAgent", "ApplyAdminCommand"]) assert.ok(env.includes(m));
    assert.match(sheets, /ListFolders[^]*Type a Path/);
    for (const m of ["bots/memory", "skills/list", "channels/list", "deliveries/list"]) assert.ok(her.includes(m));
  });
});

describe("Harmony session synchronization and rendering", () => {
  // Node has no ArkUI layout, WebView, or NAPI. Exercise the state code with fake
  // transports and cmark wire nodes, then check the bindings to native controls.
  const source = (file: string) => fs.readFileSync(path.join(etsRootDir, file + ".ets"), "utf8");
  const detail = source("views/SessionDetailView");
  const markdown = source("render/MarkdownView");
  test("15a. successful outbox snapshot expires only missing offline commands", async () => {
    const engine = HermeshEngine.createLive({
      unary: async method => {
        if (method.endsWith("ListOutbox")) return toBinary(ListOutboxResponseSchema,
          create(ListOutboxResponseSchema, { entries: [{ commandId: "pending" }] })).buffer;
        if (method.endsWith("GetSession")) return toBinary(GetSessionResponseSchema,
          create(GetSessionResponseSchema, { projection: {
            session: { sessionId: "s", machineId: "m" },
            runs: ["offline_gone", "offline_pending", "ordinary"].map(runId => ({
              runId, status: RunStatus.QUEUED, author: { id: "owner" },
              attachments: [{ name: "log.png", sizeBytes: 42n }],
            })),
          } })).buffer;
        return new ArrayBuffer(0);
      },
      openStream: () => 1, closeStream() {},
    });
    engine.her.pause();
    const updates: RichSessionDetailDto[] = [];
    const handle = engine.subscribeRichSessionDetail("m", "s", d => updates.push(d));
    try {
      await new Promise(resolve => setImmediate(resolve));
      const latest = updates.at(-1)!;
      assert.equal(updates[0].queuedRuns.length, 3);
      assert.deepEqual(latest.queuedRuns.map(q => q.runId), ["offline_pending", "ordinary"]);
      assert.equal(latest.queuedRuns[0].authorId, "owner");
      assert.equal(latest.queuedRuns[0].attachments[0].sizeBytes, 42);
    } finally { handle.close(); engine.stop(); }
  });

  test("15b. reading history preserves the window, live controls and scroll offset until follow", () => {
    const history = { steps: [{ id: "old" }], earliestItemSeq: "17", hasEarlierItems: true } as RichSessionDetailDto;
    const live = { steps: [{ id: "new" }], queuePaused: true } as RichSessionDetailDto;
    const visible = preserveHistory(history, live);
    assert.equal(visible.steps, history.steps);
    assert.equal(visible.queuePaused, true);
    assert.equal(visible.earliestItemSeq, "17");
    const resume = detail.slice(detail.indexOf("  private resumeTail"), detail.indexOf("  private scrollToTranscriptEnd"));
    const page = runInNewContext(stripTypeScriptTypes(`new class { ${resume} scheduleFollowEnd() {} }`));
    page.deferredTailProjection = live;
    page.resumeTail();
    assert.equal(page.detail, live);
    assert.equal(page.deferredTailProjection, null);
    assert.match(detail, /getItemRect\(.+\)\.y/);
    assert.match(detail, /extraOffset: LengthMetrics.vp\(-offset\)/);
    assert.match(detail, /restoreStepScrollAnchor\(anchor, this.backgroundOffset\)/);
  });

  test("15c. collaborators can only edit and withdraw their own runs", () => {
    const start = detail.indexOf("  private ownsQueuedRun");
    const method = detail.slice(start, detail.indexOf("  @Builder", start));
    const page = runInNewContext(stripTypeScriptTypes(`new class { ${method} isObserverOnly() { return this.observer; } }`),
      { AppStore: { instance: { world: { status: { ownerId: "me" } } } } });
    page.detail = { shareInfo: { isSharedWithMe: true } };
    for (const authorId of ["", "owner", "me"]) assert.equal(page.ownsQueuedRun({ authorId }), authorId === "me");
    page.observer = true;
    assert.equal(page.ownsQueuedRun({ authorId: "me" }), false);
    assert.match(detail, /renderRunAttachments\(qr.runId, qr.attachments\)/);
    assert.match(detail, /if \(this.ownsQueuedRun\(qr\)\) \{[^}]*L\('Withdraw'\)/);
  });

  test("16a. workspace images use the session file channel and swipe gallery", async () => {
    const methods = markdown.slice(markdown.indexOf("  private imageSource"), markdown.indexOf("  @Builder\n  gallery"));
    const paths: string[] = [];
    const viewer = runInNewContext(stripTypeScriptTypes(`new class {
      loading = new Set(); sessionId = "s"; imageSources = {}; ${methods}
    }`), { AppStore: { instance: { getEngine: () => ({
      readSessionFileDetail: async (_m: string, _s: string, _r: string, file: string) => {
        paths.push(file);
        return { kind: "image", mimeType: "image/png", imageBase64: "AQ==" };
      },
    }) } } });
    for (const file of ["a.png", "a.png", "file:///x", "https://example.org/i", "b.png"]) await viewer.loadWorkspaceImage(file);
    assert.deepEqual(paths, ["a.png", "b.png"]);
    assert.equal(viewer.imageSource("a.png"), "data:image/png;base64,AQ==");
    assert.match(source("render/ImageLightbox"), /Swiper\(\)[\s\S]*ForEach\(this.items/);
    assert.match(markdown, /bindContentCover\(\$\$this.galleryOpen/);
  });

  test("16b. collapsed terminals keep independent output, stop ignores late chunks, destructive commands wait", () => {
    const src = source("render/InlineTerminalDrawer");
    type ShellCb = (ev: {
      chunk: string;
      done: boolean;
      exitCode: number;
      timedOut: boolean;
      truncated: boolean;
      durationMs: number;
      errorMessage: string;
    }) => void;
    const callbacks: ShellCb[] = [];
    const cls = src.slice(src.indexOf("class BlockRun"), src.indexOf("@Component\nexport struct InlineTerminalDrawer"));
    const Run = runInNewContext(stripTypeScriptTypes(cls + "\nBlockRun"), {
      triggerLightHaptic() {}, AppStore: { instance: { getEngine: () => ({
        runWorkspaceShell(_m: string, _s: string, _cmd: string, cb: ShellCb) {
          callbacks.push(cb); return { close() {} };
        },
      }) } },
    });
    const a = new Run(), b = new Run();
    a.run("a", false);
    a.expanded = false;
    b.run("b", true);
    assert.equal(callbacks.length, 1);
    b.executeConfirmedShell();
    callbacks[1]({ chunk: "B", done: true, exitCode: 0, timedOut: false, truncated: false, durationMs: 42, errorMessage: "" });
    callbacks[0]({ chunk: "A", done: false, exitCode: 0, timedOut: false, truncated: false, durationMs: 0, errorMessage: "" });
    assert.equal(a.shellRunning, true);
    a.stopRunningShell();
    callbacks[0]({ chunk: "late", done: true, exitCode: 0, timedOut: false, truncated: false, durationMs: 0, errorMessage: "" });
    assert.equal(a.shellRawOutput, "A");
    assert.equal(b.shellRawOutput, "B");
    assert.equal(b.shellDurationMs, 42);
    callbacks[1]({ chunk: "", done: true, exitCode: -1, timedOut: true, truncated: true, durationMs: 99, errorMessage: "rpc failed" });
    assert.equal(b.shellTimedOut, true);
    assert.equal(b.shellTruncated, true);
    assert.equal(b.shellErrorMessage, "rpc failed");
    assert.match(markdown, /InlineTerminalDrawer\(\{/);
    assert.doesNotMatch(detail, /renderShellModal/);
  });

  test("16c. reject Mermaid directives and resource references, serialize draws with isolated slots", async () => {
    const src = source("render/RenderEngines");
    const safe = src.slice(src.indexOf("export function safeDiagram"), src.indexOf("interface DiagramDimensions")).replace("export ", "");
    const methods = src.slice(src.indexOf("  private diagramQueue"), src.indexOf("  private async drawDiagram"));
    const renderer = runInNewContext(stripTypeScriptTypes(`${safe}
      new class { ${methods}
        log = [];
        getCachedDiagram(source) { return source; }
        async drawDiagram(source, dark, slot) { this.log.push(slot); await Promise.resolve(); this.log.push(source); }
      }`));
    for (const value of ["%%{init: {}}", "---", "CLICK x", "data:x", "url(x)", "img: a", "@import", "x".repeat(20001)]) {
      renderer.renderMermaidPdfToPixelMap(value, false, (result: unknown) => assert.equal(result, null));
    }
    for (const value of ["graph LR", "graph TD"]) renderer.renderMermaidPdfToPixelMap(value, false, () => {});
    await renderer.diagramQueue;
    assert.deepEqual([...renderer.log], ["__diagram1", "graph LR", "__diagram2", "graph TD"]);
    assert.match(src, /window.diagramJobs = .*then/);
    assert.match(src, /delete window\.\$\{slot\}/);
    assert.match(markdown, /this.failed = pm === null/);
    assert.match(markdown, /Button\(L\('Retry'\)\)/);
    assert.match(markdown, /bindContentCover\(\$\$this.zoomModalOpen/);
  });

  test("16d. cmark footnotes, disclosure, CJK emphasis, bare links and cross-run marks", () => {
    const node = (kind: number, literal = "", children: Buffer[] = []): Buffer => {
      const bytes = Buffer.from(literal);
      const header = Buffer.alloc(16);
      header.writeInt32LE(kind);
      header.writeInt32LE(bytes.length, 12);
      const tail = Buffer.alloc(8);
      tail.writeInt32LE(-1);
      tail.writeInt32LE(children.length, 4);
      return Buffer.concat([header, bytes, tail, ...children]);
    };
    const tree = node(0, "", [
      node(5, "<details open><summary>Title</summary>"),
      node(6, "", [node(9, "看\ue002\u200a"), node(15, "", [node(9, "“中文”")]),
        node(9, "\u200a\ue002和https://example.org。www.test.org!"), node(24, "1")]),
      node(5, "</details>"), node(25, "", [node(6, "", [node(9, "Note")])]),
    ]);
    let input = "";
    const blocks = buildMarkdownBlocks("看**“中文”**和 `看**“代码”**和` [x](的**“路径”**和)", bytes => {
      input = new TextDecoder().decode(bytes);
      return Uint8Array.from(tree).buffer;
    });
    assert.equal(input, "看\ue002\u200a**“中文”**\u200a\ue002和 `看**“代码”**和` [x](的**“路径”**和)");
    assert.equal(blocks[0].summary[0].text, "Title");
    assert.ok(blocks[0].open);
    const runs = blocks[0].blocks[0].runs;
    assert.equal(runs[1].style.strong, true);
    assert.equal(runs.find(r => r.style.link)?.style.link, "https://example.org");
    assert.equal(runs.find(r => r.text === "www.test.org")?.style.link, "http://www.test.org");
    assert.equal(runs.at(-1)?.text, "[1]");
    assert.equal(blocks.at(-1)?.text, "[1] Note");
    const marked = decoratedRuns(runs, ["看“中"], "中文");
    assert.equal(marked.filter(r => r.style.mark).map(r => r.text).join(""), "看“中");
    assert.equal(marked.filter(r => r.style.flash).map(r => r.text).join(""), "中文");
    assert.match(detail, /menu: this.userSelectionMenu\(entry.item\)/);
    assert.match(fs.readFileSync(path.join(etsRootDir, "../cpp/markdown_napi.cpp"), "utf8"), /CMARK_OPT_FOOTNOTES/);
  });
});


describe("High-Priority Group E: Her models, media/preview, channels, connectors, workbook & search", () => {
  function toArrayBuffer(bytes: Uint8Array): ArrayBuffer {
    return bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer;
  }

  function herCallResult(result: unknown): ArrayBuffer {
    const enc = new TextEncoder();
    return toArrayBuffer(
      toBinary(
        HerProtoCallResponseSchema,
        create(HerProtoCallResponseSchema, {
          response: create(HerProtoResponseSchema, { result: enc.encode(JSON.stringify(result)) }),
        }),
      ),
    );
  }

  function fakeHerTransport(
    onHerCall: (method: string, params: Record<string, unknown>) => unknown | Promise<unknown>,
    onOther?: (method: string, reqBytes: Uint8Array) => ArrayBuffer | null,
  ): FfiTransport {
    return {
      async unary(method: string, reqBytes: Uint8Array): Promise<ArrayBuffer> {
        if (method.endsWith("HerCall")) {
          const outer = fromBinary(HerCallRequestSchema, reqBytes);
          const req = outer.call?.request;
          const name = req?.method ?? "";
          const params = req && req.params.length > 0
            ? (JSON.parse(new TextDecoder().decode(req.params)) as Record<string, unknown>)
            : {};
          const result = await onHerCall(name, params);
          return herCallResult(result);
        }
        const other = onOther?.(method, reqBytes);
        if (other !== null && other !== undefined) return other;
        return new ArrayBuffer(0);
      },
      openStream(): number {
        return 1;
      },
      closeStream(): void {},
    };
  }

  async function waitUntil(check: () => boolean, timeoutMs: number = 800): Promise<void> {
    const start = Date.now();
    while (!check()) {
      if (Date.now() - start > timeoutMs) throw new Error("timed out waiting for condition");
      await new Promise((r) => setTimeout(r, 10));
    }
  }

  test("Main Conversation thinking updates immediately and reads saved defaults without a live session", async () => {
    let thinking = "low";
    const ctrl = HermeshEngine.createLive(fakeHerTransport((method, params) => {
      if (method === "models/list") return { defaults: { model: "p/a", thinking }, providers: [], models: [] };
      if (method === "config/write") {
        const edits = params.edits as Array<{ key_path: string; value: string }>;
        thinking = edits.find(edit => edit.key_path === "defaults.thinking")!.value;
      }
      return {};
    })).her;
    (ctrl as unknown as { selectedMachineId: string }).selectedMachineId = "m1";
    const settings = await ctrl.loadModelsAndProviders();
    assert.equal(settings.currentThinking, "low");
    const src = fs.readFileSync(path.join(etsRootDir, "views/HerSubPagesView.ets"), "utf8");
    const method = src.match(/private applyThinking\(lv: string\): void \{[^]*?\n  \}/)?.[0] ?? "";
    const apply = stripTypeScriptTypes("class Page { " + method + " }\nPage.prototype.applyThinking.call(page, 'high')");
    const page = { settings };
    const instance = { getEngine: () => ({ her: ctrl }), showToast: () => {} };
    runInNewContext(apply, { page, AppStore: { instance } });
    assert.equal(settings.currentThinking, "high");
    await waitUntil(() => thinking === "high");
    assert.equal((await ctrl.loadModelsAndProviders()).currentThinking, "high");
    assert.match(src, /HerThinkingChipsView\(\{\s*levels: this.currentThinkingChoices\(this.settings\),\s*current: this.settings.currentThinking/);
  });

  test("17. provider page gets hidden models and can turn them back on; OpenCode has status polling and cancel", async () => {
    assert.deepEqual(
      visibleModelGroups([
        {
          providerId: "p",
          providerName: "P",
          models: [
            { id: "p/a", name: "A", providerId: "p", providerName: "P", available: true, shown: true, thinkingLevels: [], defaultThinking: "default" },
            { id: "p/b", name: "B", providerId: "p", providerName: "P", available: true, shown: false, thinkingLevels: [], defaultThinking: "default" },
            { id: "p/c", name: "C", providerId: "p", providerName: "P", available: false, shown: true, thinkingLevels: [], defaultThinking: "default" },
          ],
        },
      ]).map((g) => g.models.map((m) => m.id)),
      [["p/a"]],
    );

    const modelShown: Record<string, boolean> = { "p/a": true, "p/b": false };
    let openCodeState: Record<string, unknown> = {
      state: "pending",
      login_id: "oc-login-1",
      user_code: "ABCD-1234",
      authorize_url: "https://opencode.ai/device",
    };
    const calls: Array<{ method: string; params: Record<string, unknown> }> = [];
    const transport = fakeHerTransport((method, params) => {
      calls.push({ method, params });
      if (method === "models/list") {
        return {
          defaults: { model: "p/a" },
          providers: [{ id: "p", name: "P", auth: "api_key", credential: "stored" }],
          models: [
            { id: "p/a", name: "A", provider: "p", available: true, shown: modelShown["p/a"] },
            { id: "p/b", name: "B", provider: "p", available: true, shown: modelShown["p/b"] },
          ],
        };
      }
      if (method === "models/show") {
        modelShown[String(params.model)] = params.shown === true;
        return {};
      }
      if (method === "chatgpt/status") return { state: "idle" };
      if (method === "opencode/status") {
        return openCodeState.state === "pending"
          ? openCodeState
          : openCodeState.state === "ready"
            ? { state: "connected", connection: { state: "ready" } }
            : { state: "idle" };
      }
      if (method === "opencode/login") {
        openCodeState = { ...openCodeState, state: "pending" };
        return openCodeState;
      }
      if (method === "opencode/cancel") {
        openCodeState = { state: "idle" };
        return { state: "idle" };
      }
      return {};
    });
    const engine = HermeshEngine.createLive(transport);
    const ctrl = engine.her;
    (ctrl as unknown as { selectedMachineId: string }).selectedMachineId = "m1";

    const settings = await ctrl.loadModelsAndProviders();
    const allIds = settings.menuGroups.flatMap((g) => g.models.map((m) => m.id));
    assert.deepEqual(allIds.sort(), ["p/a", "p/b"], "DTO keeps hidden models for the provider page");
    assert.deepEqual(visibleModelGroups(settings.menuGroups).flatMap((g) => g.models.map((m) => m.id)), ["p/a"]);
    assert.equal(settings.menuGroups[0]?.models.find((m) => m.id === "p/b")?.shown, false);

    await ctrl.setModelShown("p/b", true);
    const afterShow = await ctrl.loadModelsAndProviders();
    assert.deepEqual(visibleModelGroups(afterShow.menuGroups).flatMap((g) => g.models.map((m) => m.id)).sort(), ["p/a", "p/b"]);

    const opened: string[] = [];
    const fetcher = {
      async request(): Promise<{ status: number; body: string }> {
        return { status: 200, body: "{}" };
      },
      openExternalUrl(url: string): void {
        opened.push(url);
      },
    };
    const started = await ctrl.startProviderOAuth("opencode", fetcher);
    assert.equal(started.state, "pending");
    assert.equal(started.userCode, "ABCD-1234");
    assert.equal(started.loginId, "oc-login-1");
    assert.deepEqual(opened, ["https://opencode.ai/device"]);

    const status = await ctrl.loadOpenCodeStatus();
    assert.equal(status.pending, true);
    assert.equal(status.userCode, "ABCD-1234");
    assert.equal(status.loginId, "oc-login-1");
    const cancelled = await ctrl.cancelOpenCodeLogin("oc-login-1");
    assert.equal(cancelled.pending, false);
    assert.ok(calls.some((c) => c.method === "opencode/cancel" && c.params.login_id === "oc-login-1"));

    // ArkUI views own the 2s timer and must stop it on destroy / sign-out.
    const sub = fs.readFileSync(path.join(etsRootDir, "views/HerSubPagesView.ets"), "utf8");
    assert.match(sub, /setInterval\(\(\) => \{\s*void this\.pollOpenCodeOnce\(\);\s*\}, 2000\)/);
    assert.match(sub, /aboutToDisappear\(\): void \{\s*this\.stopOpenCodePolling\(\);/);
    assert.match(sub, /this\.settings\.openCode\.userCode/);
    assert.match(sub, /this\.cancelOpenCode\(\)/);
    assert.match(sub, /this\.stopOpenCodePolling\(\);\s*const eng = AppStore\.instance\.getEngine\(\);/);
    const her = fs.readFileSync(path.join(etsRootDir, "views/HerAndOfficeView.ets"), "utf8");
    assert.match(her, /this\.mode = 'opencode'/);
    assert.match(her, /herL\('Confirm code %@ in the browser…', this\.openCodeStatus\.userCode\)/);
    assert.match(her, /this\.cancelOpenCodeSignIn\(\)/);
    assert.match(her, /aboutToDisappear\(\): void \{\s*this\.stopOpenCodePolling\(\);/);
    assert.match(her, /this\.startOpenCodePolling\(\)/);
  });

  test("18a. conversation attachments load images through files/read and keep the card on failure", async () => {
    const reads: string[] = [];
    const transport = fakeHerTransport((method, params) => {
      if (method === "files/read") {
        const p = String(params.path ?? "");
        reads.push(p);
        if (p === "sent/chart.png") {
          return { path: p, kind: "image", size: 8, image: { mime_type: "image/png", data: "iVBORw0KGgo=" }, writable: false };
        }
        if (p === "sent/broken.png" || p === "files/broken.png") {
          return { path: p, kind: "text", size: 0, text: "", writable: false };
        }
        if (p === "files/fallback.png") {
          return { path: p, kind: "image", size: 4, image: { mime_type: "image/png", data: "iVBORw0KGgo=" }, writable: false };
        }
      }
      return {};
    });
    const engine = HermeshEngine.createLive(transport);
    const ctrl = engine.her as unknown as {
      selectedMachineId: string;
      convConnectionId: string;
      projectConversationRows: (items: unknown[], view: unknown, botId: string, machineName: string) => Array<Record<string, unknown>>;
    };
    ctrl.selectedMachineId = "m1";
    ctrl.convConnectionId = "conn-1";
    const view = { info: { session_id: "sess-1" } };
    const items = [
      {
        kind: "attachment",
        key: "att-ok",
        ts: 1000,
        text: "chart",
        files: [{ path: "files/chart.png", name: "chart.png", size: 8, image: true, snapshot: "sent/chart.png", sha256: "a".repeat(64) }],
      },
      {
        kind: "attachment",
        key: "att-bad",
        ts: 2000,
        files: [{ path: "files/broken.png", name: "broken.png", size: 8, image: true, snapshot: "sent/broken.png" }],
      },
      {
        kind: "attachment",
        key: "att-fallback",
        ts: 3000,
        files: [{ path: "files/fallback.png", name: "fallback.png", size: 4, image: true, snapshot: "sent/missing.png" }],
      },
    ];
    const first = ctrl.projectConversationRows(items, view, "b1", "Mac");
    assert.equal((first[0]?.["images"] as unknown[]).length, 0);
    assert.equal((first[0]?.["files"] as unknown[]).length, 1, "card remains until files/read succeeds");
    await waitUntil(() => reads.includes("sent/chart.png") && reads.includes("files/fallback.png") && reads.includes("files/broken.png"));
    await new Promise((r) => setTimeout(r, 20));
    const rows = ctrl.projectConversationRows(items, view, "b1", "Mac");
    const okRow = rows.find((r) => r["key"] === "att-ok")!;
    assert.equal((okRow["images"] as unknown[]).length, 1, "successful files/read fills row.images");
    assert.equal((okRow["files"] as unknown[]).length, 0, "inline image replaces its file card");
    assert.ok(reads.includes("sent/missing.png"), "snapshot miss is read first");
    assert.ok(reads.includes("files/fallback.png"), "live path is retried after snapshot miss");
    const badRow = rows.find((r) => r["key"] === "att-bad")!;
    assert.equal((badRow["images"] as unknown[]).length, 0);
    assert.equal((badRow["files"] as unknown[]).length, 1, "failed files/read keeps the original card");
    const fbRow = rows.find((r) => r["key"] === "att-fallback")!;
    assert.equal((fbRow["images"] as unknown[]).length, 1, "snapshot miss retries the live path");

    // ArkUI renders row.images in the attachment bubble and keys rows by image/file counts.
    const her = fs.readFileSync(path.join(etsRootDir, "views/HerAndOfficeView.ets"), "utf8");
    assert.match(her, /renderAttachmentRow\(entry: HerListEntry\)[\s\S]*?entry.item.images[\s\S]*?entry.item.files/);
    assert.match(her, /this.renderAttachmentRow\(entry\)/);
  });

  test("18b. preview routing uses the extension whitelist; binaries go to Preview Kit instead of UTF-8", () => {
    assert.equal(herFilePreviewKind("report.pdf"), "system");
    assert.equal(herFilePreviewKind("archive.zip"), "system");
    assert.equal(herFilePreviewKind("blob.bin"), "system");
    assert.equal(herFilePreviewKind("quarterly.docx"), "office");
    assert.equal(herFilePreviewKind("roadmap.pptx"), "office");
    assert.equal(herFilePreviewKind("metrics.xlsx"), "workbook");
    assert.equal(herFilePreviewKind("release-notes.md"), "markdown");
    assert.equal(herFilePreviewKind("worker.ts"), "code");
    assert.equal(herFilePreviewKind("Dockerfile"), "code");
    assert.equal(herFilePreviewKind("chart.png"), "image");
    assert.equal(herFilePreviewKind("photo.dat", true), "image");
    // HTML/CSV/TSV go to the system Preview Kit (Quick Look), never rendered as code text.
    assert.equal(herFilePreviewKind("report.html"), "system");
    assert.equal(herFilePreviewKind("sheet.csv"), "system");
    assert.equal(herFilePreviewKind("table.tsv"), "system");

    const her = fs.readFileSync(path.join(etsRootDir, "views/HerAndOfficeView.ets"), "utf8");
    assert.match(her, /herFilePreviewKind\(file\.name, file\.isImage\)/);
    assert.match(her, /previewKind === 'system' \|\| previewKind === 'office' \|\| previewKind === 'workbook'/);
    assert.match(her, /openLocalFileWithSystemPreview\(localPath, file\.name/);
    assert.doesNotMatch(her, /officePreview\(bytes, enc\.encodeInto\('{"kind":"inspect"}'\)\)/);
    assert.match(her, /herL\('Open current workbook'\)[\s\S]*?this\.openLiveWorkbookSheet\(file\);/);
    const sub = fs.readFileSync(path.join(etsRootDir, "views/HerSubPagesView.ets"), "utf8");
    assert.match(sub, /previewKind === 'system' \|\| previewKind === 'office' \|\| previewKind === 'workbook'/);
    assert.match(sub, /openLocalFileWithSystemPreview\(localPath, item\.name/);
    assert.doesNotMatch(sub, /officePreview\(bytes, enc\.encodeInto\('{"kind":"inspect"}'\)\)/);
    const appModel = fs.readFileSync(path.join(etsRootDir, "model/AppModel.ets"), "utf8");
    assert.match(appModel, /import \{ filePreview \} from '@kit\.PreviewKit';/);
    assert.match(appModel, /filePreview\.openPreview\(this\.abilityCtx/);
    assert.match(appModel, /action: 'ohos\.want\.action\.viewData'/);
  });

  test("18c. sha256 disk cache reuses files offline and keeps downloads in the cache directory", async () => {
    const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "her-cache-test-"));
    const dlDir = path.join(tmp, "tmp");
    const cacheDir = path.join(tmp, "cache");
    fs.mkdirSync(dlDir, { recursive: true });
    fs.mkdirSync(cacheDir, { recursive: true });
    const sha = "b".repeat(64);
    const cachedPath = herCacheFilePath(cacheDir, "m1", sha, "report.pdf");
    assert.equal(cachedPath, path.join(cacheDir, "Her Files", "m1", sha, "report.pdf"));
    assert.equal(herCacheFilePath(cacheDir, "m1", "not-a-hash", "report.pdf"), "");
    assert.equal(herCacheFilePath(cacheDir, "m/1", sha, "report.pdf"), "");

    let downloads = 0;
    const transport = fakeHerTransport(
      () => ({}),
      (method, reqBytes) => {
        if (!method.endsWith("HerDownload")) return null;
        downloads += 1;
        const req = fromBinary(HerDownloadRequestSchema, reqBytes);
        const name = req.path.split("/").pop() ?? "file";
        const localPath = path.join(req.localDir, name);
        fs.writeFileSync(localPath, "pdf-bytes");
        return toArrayBuffer(toBinary(HerDownloadResponseSchema, create(HerDownloadResponseSchema, { localPath })));
      },
    );
    const engine = HermeshEngine.createLive(transport);
    const host = {
      fileExists: (p: string) => fs.existsSync(p),
      makeDirectory: (p: string) => { fs.mkdirSync(p, { recursive: true }); },
      copyFile: (src: string, dst: string) => {
        try { fs.copyFileSync(src, dst); return true; } catch { return false; }
      },
    };
    const first = await engine.downloadHerDeliverableToDir("m1", "b1", "deliverables/report.pdf", "", dlDir, sha, cacheDir, host);
    assert.equal(first, cachedPath);
    assert.equal(fs.readFileSync(first, "utf8"), "pdf-bytes");
    assert.equal(downloads, 1);

    // Offline: the same sha/name is served from disk without calling the transport.
    const offlineTransport = fakeHerTransport(() => ({}), (method) => {
      if (method.endsWith("HerDownload")) throw new Error("offline");
      return null;
    });
    const offlineEngine = HermeshEngine.createLive(offlineTransport);
    const second = await offlineEngine.downloadHerDeliverableToDir("m1", "b1", "deliverables/report.pdf", "", dlDir, sha, cacheDir, host);
    assert.equal(second, cachedPath);
    assert.equal(fs.readFileSync(second, "utf8"), "pdf-bytes");
    fs.rmSync(tmp, { recursive: true, force: true });
  });

  test("18d. deliverable download keys the cache by baseName(path) and falls back to path when the snapshot is gone", async () => {
    const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "her-snap-test-"));
    const dlDir = path.join(tmp, "tmp");
    const cacheDir = path.join(tmp, "cache");
    fs.mkdirSync(dlDir, { recursive: true });
    fs.mkdirSync(cacheDir, { recursive: true });
    const sha = "c".repeat(64);

    const requested: string[] = [];
    const transport = fakeHerTransport(
      () => ({}),
      (method, reqBytes) => {
        if (!method.endsWith("HerDownload")) return null;
        const req = fromBinary(HerDownloadRequestSchema, reqBytes);
        requested.push(req.path);
        if (req.path.startsWith("snapshots/")) throw new Error("snapshot gone");
        const name = req.path.split("/").pop() ?? "file";
        const localPath = path.join(req.localDir, name);
        fs.writeFileSync(localPath, "final-bytes");
        return toArrayBuffer(toBinary(HerDownloadResponseSchema, create(HerDownloadResponseSchema, { localPath })));
      },
    );
    const engine = HermeshEngine.createLive(transport);
    const host = {
      fileExists: (p: string) => fs.existsSync(p),
      makeDirectory: (p: string) => { fs.mkdirSync(p, { recursive: true }); },
      copyFile: (src: string, dst: string) => {
        try { fs.copyFileSync(src, dst); return true; } catch { return false; }
      },
    };
    // snapshotPath fails → falls back to path; the disk cache is still named by baseName(path).
    const localPath = await engine.downloadHerDeliverableToDir(
      "m1", "b1", "deliverables/report.pdf", "snapshots/old-report.pdf", dlDir, sha, cacheDir, host,
    );
    assert.deepEqual(requested, ["snapshots/old-report.pdf", "deliverables/report.pdf"]);
    assert.equal(localPath, path.join(cacheDir, "Her Files", "m1", sha, "report.pdf"));
    assert.equal(fs.readFileSync(localPath, "utf8"), "final-bytes");
    fs.rmSync(tmp, { recursive: true, force: true });
  });

  test("19a. channel messages and delegated session cards carry asker, quick answers, tool, timer and diff", async () => {
    const parsed = parseHerChannelMessage(
      "[产品群 · 来自 张三 · 消息号 m42]\n帮我看下\n<background>\n前情\n提要\n</background>\n",
    );
    assert.deepEqual(parsed, { place: "产品群", from: "张三", number: "m42", text: "帮我看下", background: "前情\n提要" });
    assert.equal(parseHerChannelMessage("普通消息"), null);

    const answered: Array<Record<string, unknown>> = [];
    const transport = fakeHerTransport(
      () => ({}),
      (method, reqBytes) => {
        if (method.endsWith("RespondRuntimeRequest")) {
          const req = fromBinary(RespondRuntimeRequestRequestSchema, reqBytes);
          answered.push({
            requestId: req.requestId,
            sessionId: req.sessionId,
            answers: Object.entries(req.answers).map(([id, a]) => [id, [...a.selectedOptions]]),
          });
          return toArrayBuffer(toBinary(RespondRuntimeRequestResponseSchema, create(RespondRuntimeRequestResponseSchema)));
        }
        return null;
      },
    );
    const engine = HermeshEngine.createLive(transport);
    const ctrl = engine.her as unknown as {
      selectedMachineId: string;
      worldSessions: unknown[];
      projectConversationRows: (items: unknown[], view: unknown, botId: string, machineName: string) => Array<Record<string, unknown>>;
      answerDelegatedQuestion: (sessionId: string, requestId: string, itemId: string, option: string) => Promise<boolean>;
    };
    ctrl.selectedMachineId = "m1";
    const startedSec = BigInt(Math.floor(Date.now() / 1000) - 125);
    const waiting = create(SessionSchema, {
      sessionId: "s-wait",
      machineId: "m1",
      agent: "codex",
      status: SessionStatus.WAITING_INPUT,
      pendingRequestId: "q-1",
      updatedAt: create(TimestampSchema, { seconds: startedSec }),
      progress: create(SessionProgressSchema, {
        currentTool: "Bash: npm test",
        turnStartedAt: create(TimestampSchema, { seconds: startedSec }),
        diffStat: create(DiffStatSchema, { filesChanged: 2, insertions: 14, deletions: 3 }),
        pendingQuestion: create(QuestionSchema, {
          questionId: "q-1",
          items: [
            create(QuestionItemSchema, {
              id: "item-1",
              text: "Pick one",
              options: [
                create(QuestionOptionSchema, { label: "Alpha" }),
                create(QuestionOptionSchema, { label: "Beta" }),
              ],
            }),
          ],
        }),
      }),
    });
    ctrl.worldSessions = [waiting];
    const rows = ctrl.projectConversationRows(
      [
        {
          kind: "user",
          key: "u-channel",
          ts: 1000,
          text: "[产品群 · 来自 张三 · 消息号 m42]\n帮我看下\n<background>\n前情\n</background>",
          images: [],
          files: [],
          queued: false,
        },
        {
          kind: "session",
          key: "s-card",
          ts: 2000,
          started: { session_id: "s-wait", title: "Choose a greeting", agent: "codex", machine: "Mac" },
        },
      ],
      { info: { session_id: "sess-1" } },
      "b1",
      "Mac",
    );
    const channelRow = rows.find((r) => r["key"] === "u-channel")!;
    assert.deepEqual(channelRow["channel"], {
      place: "产品群",
      from: "张三",
      number: "m42",
      text: "帮我看下",
      background: "前情",
    });
    const card = rows.find((r) => r["key"] === "s-card")!["delegatedSession"] as Record<string, unknown>;
    assert.equal(card["machineId"], "m1");
    assert.equal(card["currentTool"], "Bash: npm test");
    assert.equal(card["turnStartedAtSec"], Number(startedSec));
    assert.equal(card["filesChanged"], 2);
    assert.equal(card["insertions"], 14);
    assert.equal(card["deletions"], 3);
    assert.equal(card["questionText"], "Pick one");
    assert.equal(card["questionId"], "q-1");
    assert.equal(card["questionItemId"], "item-1");
    assert.deepEqual(card["quickOptions"], ["Alpha", "Beta"]);

    assert.equal(await ctrl.answerDelegatedQuestion("s-wait", "q-1", "item-1", "Alpha"), true);
    assert.deepEqual(answered, [{ requestId: "q-1", sessionId: "s-wait", answers: [["item-1", ["Alpha"]]] }]);

    const her = fs.readFileSync(path.join(etsRootDir, "views/HerAndOfficeView.ets"), "utf8");
    assert.match(her, /entry\.item\.channel\.from/);
    assert.match(her, /entry\.item\.channel\.place/);
    assert.match(her, /Earlier Messages in the Group/);
    assert.match(her, /ds\.currentTool/);
    assert.match(her, /herTimerClock\(this\.nowEpochSec - ds\.turnStartedAtSec\)/);
    assert.match(her, /ds\.filesChanged/);
    assert.match(her, /ds\.quickOptions/);
    assert.match(her, /answerDelegatedQuestion\(ds\.sessionId/);
    assert.match(her, /Open to Answer/);
    assert.match(her, /setInterval\(\(\) => \{[\s\S]*?this\.nowEpochSec = Math\.floor\(Date\.now\(\) \/ 1000\)[\s\S]*?\}, 1000\)/);
    assert.match(her, /clearInterval\(this\.delegatedClockTimer\)/);
  });

  test("19b. OAuth connectors sign in before writing config and clean up when cancelled", async () => {
    const calls: string[] = [];
    const configWrites: Array<Array<Record<string, unknown>>> = [];
    let pollBody: Record<string, unknown> = { pending: false, code: "code-1", state: "state-1" };
    let loginParams: Record<string, unknown> = {};
    const makeTransport = () =>
      fakeHerTransport(
        (method, params) => {
          calls.push(method);
          if (method === "mcp/probe") {
            return { suggested: { auth: "oauth" }, auth: { required: true }, tools: [] };
          }
          if (method === "mcp/login") {
            loginParams = params;
            return { authorize_url: "https://provider.example/authorize", login_id: "login-1" };
          }
          if (method === "mcp/login_complete") return {};
          if (method === "mcp/logout" || method === "mcp/login_cancel") return {};
          if (method === "config/write") {
            configWrites.push((params.edits as Array<Record<string, unknown>>) ?? []);
            return { status: "ok" };
          }
          if (method === "mcp/check") {
            return { server: { name: "example", url: "https://mcp.example.com/mcp", enabled: true, status: { look: "ok" } }, tools: [] };
          }
          return {};
        },
        (method) => {
          if (method.endsWith("GetHerConsole")) {
            const bytes = toBinary(
              GetHerConsoleResponseSchema,
              create(GetHerConsoleResponseSchema, { url: "http://127.0.0.1:7777" }),
            );
            return toArrayBuffer(bytes);
          }
          return null;
        },
      );
    const fetcher = {
      async request(url: string, method: string): Promise<{ status: number; body: string }> {
        if (url.endsWith("/signin") && method === "POST") {
          await Promise.resolve();
          return { status: 200, body: JSON.stringify({ id: "catch-1", redirect_uri: "http://127.0.0.1:7777/callback" }) };
        }
        if (url.endsWith("/signin/catch-1") && method === "GET") {
          await Promise.resolve();
          return { status: 200, body: JSON.stringify(pollBody) };
        }
        return { status: 404, body: "{}" };
      },
      opened: [] as string[],
      openExternalUrl(url: string): void {
        this.opened.push(url);
      },
    };

    const engine = HermeshEngine.createLive(makeTransport());
    const ctrl = engine.her;
    (ctrl as unknown as { selectedMachineId: string }).selectedMachineId = "m1";
    const saved = await ctrl.probeAndSaveConnector({
      name: "example",
      url: "https://mcp.example.com/mcp",
      mode: "oauth",
      existingNames: [],
      consoleFetcher: fetcher,
    });
    assert.equal(saved.saved, true);
    assert.equal(configWrites.length, 1);
    assert.equal(configWrites[0]?.[0]?.["key_path"], "mcp_servers.example");
    assert.deepEqual(configWrites[0]?.[0]?.["value"], { url: "https://mcp.example.com/mcp", auth: "oauth" });
    assert.equal(loginParams["name"], "example");
    assert.deepEqual(loginParams["server"], { url: "https://mcp.example.com/mcp", auth: "oauth", name: "example" });
    assert.ok(calls.indexOf("mcp/login_complete") < calls.indexOf("config/write"), "config is written only after sign-in completes");
    assert.ok(fetcher.opened.includes("https://provider.example/authorize"));

    // Cancelled/failed browser sign-in rolls back the temporary server and writes nothing.
    calls.length = 0;
    configWrites.length = 0;
    loginParams = {};
    pollBody = { pending: false, error: "access_denied" };
    const engine2 = HermeshEngine.createLive(makeTransport());
    const ctrl2 = engine2.her;
    (ctrl2 as unknown as { selectedMachineId: string }).selectedMachineId = "m1";
    const failed = await ctrl2.probeAndSaveConnector({
      name: "example",
      url: "https://mcp.example.com/mcp",
      mode: "oauth",
      existingNames: [],
      consoleFetcher: fetcher,
    });
    assert.equal(failed.saved, false);
    assert.equal(configWrites.length, 0, "a cancelled sign-in leaves no connector config behind");
    assert.ok(calls.includes("mcp/logout"), "a temporary server sign-in is logged out on failure");
  });

  test("19c. offline workbook draft is sealed and persisted before xlsx/merge", async () => {
    const order: string[] = [];
    let sealedDraft = "";
    const transport = fakeHerTransport((method, params) => {
      order.push(method);
      if (method === "xlsx/open") {
        return { can_edit: true, offline_base: "base-1", epoch: "epoch-1", info: { revision: 5 } };
      }
      if (method === "xlsx/merge") {
        assert.equal(sealedDraft.length > 0, true, "sealed draft is on disk before merge starts");
        return { conflicts: [], revision: 6 };
      }
      void params;
      return {};
    });
    const engine = HermeshEngine.createLive(transport);
    const ctrl = engine.her;
    (ctrl as unknown as { selectedMachineId: string }).selectedMachineId = "m1";
    const draft = JSON.stringify({
      state: { info: { revision: 5 } },
      source: "base64",
      branch: { offline_base: "base-1", base_revision: 5, batch_id: "batch-1", edits: [{ op: "input", sheet: "Summary", cell: "A1", input: "hi" }] },
    });
    await ctrl.syncOfflineWorkbook("sess-1", "deliverables/metrics.xlsx", draft, (sealedJson: string) => {
      order.push("persist-sealed");
      const parsed = JSON.parse(sealedJson) as { sealed?: boolean; branch: { edits: unknown[] } };
      assert.equal(parsed.sealed, true);
      assert.equal(parsed.branch.edits.length, 1);
      sealedDraft = sealedJson;
    });
    assert.deepEqual(order, ["xlsx/open", "persist-sealed", "xlsx/merge"]);

    const view = fs.readFileSync(path.join(etsRootDir, "views/HerOfficeAndWorkbookView.ets"), "utf8");
    assert.match(view, /persistDraftJsonAtomic\(this\.draftFilePath\(\), sealedJson\)/);
    assert.match(view, /this\.setOfflineDraftJson\(sealedJson\)/);
  });

  test("19d. web search sources can be reordered and persisted through web_search.order", async () => {
    assert.deepEqual(moveWebSearchSourceOrder(["exa", "deepseek", "tavily", "brave"], 0, 2), ["deepseek", "exa", "tavily", "brave"]);
    assert.deepEqual(moveWebSearchSourceOrder(["exa", "deepseek", "tavily", "brave"], 2, 1), ["exa", "tavily", "deepseek", "brave"]);
    assert.deepEqual(moveWebSearchSourceOrder(["a", "b"], 9, 0), ["a", "b"]);

    let order = ["exa", "deepseek", "tavily", "brave"];
    const writes: Array<Record<string, unknown>> = [];
    const transport = fakeHerTransport((method, params) => {
      if (method === "web_search/status") {
        return {
          enabled: true,
          current: order[0],
          sources: order.map((id) => ({ id, name: id, configured: true, enabled: true, needs: "nothing" })),
        };
      }
      if (method === "config/write") {
        const edits = (params.edits as Array<Record<string, unknown>>) ?? [];
        writes.push(...edits);
        for (const e of edits) {
          if (e["key_path"] === "web_search.order" && Array.isArray(e["value"])) {
            order = e["value"] as string[];
          }
        }
        return { status: "ok" };
      }
      return {};
    });
    const engine = HermeshEngine.createLive(transport);
    const ctrl = engine.her;
    (ctrl as unknown as { selectedMachineId: string }).selectedMachineId = "m1";
    const before = await ctrl.loadWebSearchSettings();
    assert.deepEqual(before.sources.map((s) => s.id), ["exa", "deepseek", "tavily", "brave"]);
    const nextOrder = moveWebSearchSourceOrder(before.sources.map((s) => s.id), 2, 1);
    await ctrl.setWebSearchOrder(nextOrder);
    const after = await ctrl.loadWebSearchSettings();
    assert.deepEqual(after.sources.map((s) => s.id), ["exa", "tavily", "deepseek", "brave"]);
    assert.ok(writes.some((w) => w["key_path"] === "web_search.order" && Array.isArray(w["value"])));

    const sub = fs.readFileSync(path.join(etsRootDir, "views/HerSubPagesView.ets"), "utf8");
    assert.match(sub, /this\.reorderingSources \? L\('Done'\) : herL\('Reorder'\)/);
    assert.match(sub, /moveWebSearchSourceOrder\(ids, idx, to\)/);
    assert.match(sub, /eng\.her\.setWebSearchOrder\(nextOrder\)/);
  });
});


describe("High-Priority Group F: Computer Control viewport, keyboard avoid & key bar", () => {
  test("20a. encodeScreenView matches Screen.V1.View and reports the visible picture fraction", () => {
    const bytes = encodeScreenView(0.1, 0.2, 0.3, 0.4, 7);
    const input = fromBinary(InputSchema, bytes);
    assert.equal(input.order, 7);
    assert.equal(input.event.case, "view");
    if (input.event.case === "view") {
      assert.deepEqual(
        [input.event.value.x, input.event.value.y, input.event.value.width, input.event.value.height],
        [0.1, 0.2, 0.3, 0.4],
      );
    }
    assert.deepEqual(
      screenViewportFraction(
        { x: 0, y: 0, width: 100, height: 100 },
        { x: 0, y: 0, width: 100, height: 100 },
      ),
      { x: 0, y: 0, width: 1, height: 1 },
    );
    assert.deepEqual(
      screenViewportFraction(
        { x: -50, y: -60, width: 200, height: 200 },
        { x: 0, y: 0, width: 100, height: 100 },
      ),
      { x: 0.25, y: 0.3, width: 0.5, height: 0.5 },
    );
    assert.equal(
      screenViewportFraction(
        { x: 200, y: 0, width: 100, height: 100 },
        { x: 0, y: 0, width: 100, height: 100 },
      ),
      null,
    );
    assert.equal(
      screenViewportFraction(
        { x: 0, y: 0, width: 0, height: 100 },
        { x: 0, y: 0, width: 100, height: 100 },
      ),
      null,
    );

    // ArkUI overlay owns the 100ms debounce timer and only reports after a flow preview
    // frame enables tellsView; these widget/lifecycle paths are asserted at source level.
    const screenSrc = fs.readFileSync(path.join(etsRootDir, "views/ScreenAndSigningOverlays.ets"), "utf8");
    assert.ok(screenSrc.includes("encodeScreenView(part.x, part.y, part.width, part.height"));
    assert.ok(screenSrc.includes("screenViewportFraction(picture, bounds)"));
    assert.match(screenSrc, /this\.tellsView = true;[\s\S]*?this\.tellView\(\);/);
    assert.match(screenSrc, /this\.viewTellTimer = setTimeout\(\(\) => \{[\s\S]*?\}, 100\);/);
    assert.ok(screenSrc.includes("this.lookedView = part;"));
    assert.match(screenSrc, /this\.resetViewTell\(\);/);
    assert.match(screenSrc, /this\.redrawMarks\(\);\s*this\.tellView\(\);/);
  });

  test("20b. key bar sends any committed non-empty delta (including Chinese words) and clears input", () => {
    assert.equal(screenKeyBarInsertDelta("", "a"), "a");
    assert.equal(screenKeyBarInsertDelta("", "你好"), "你好");
    assert.equal(screenKeyBarInsertDelta("你", "你好"), "好");
    assert.equal(screenKeyBarInsertDelta("ab", "abc"), "c");
    assert.equal(screenKeyBarInsertDelta("ab", "a"), "");
    assert.equal(screenKeyBarInsertDelta("ab", "xy"), "");

    // ArkUI TextInput/focus/keyboard avoidance cannot be rendered in Node tests; assert the
    // expected state-machine hooks and lifecycle guards in the ArkTS source.
    const screenSrc = fs.readFileSync(path.join(etsRootDir, "views/ScreenAndSigningOverlays.ets"), "utf8");
    assert.ok(screenSrc.includes("KeyboardAvoidMode.RESIZE"));
    assert.ok(screenSrc.includes("this.previousAvoidMode = this.getUIContext().getKeyboardAvoidMode()"));
    assert.ok(screenSrc.includes("this.getUIContext().setKeyboardAvoidMode(this.previousAvoidMode)"));
    assert.ok(screenSrc.includes(".id('screen-key-input')"));
    assert.ok(screenSrc.includes("focusControl.requestFocus('screen-key-input')"));
    assert.match(screenSrc, /this\.showKeyboardBar = next;[\s\S]*?this\.requestKeyBarFocus\(\);/);
    assert.ok(screenSrc.includes("const inserted = screenKeyBarInsertDelta(prev, nextVal)"));
    assert.ok(screenSrc.includes("this.sendCommittedKeyBarText(inserted)"));
    assert.ok(screenSrc.includes("this.clearKeyBarText()"));
    assert.ok(screenSrc.includes("previewText.value.length > 0"));
    assert.ok(screenSrc.includes("this.textToSend = '';"));
    assert.ok(!screenSrc.includes("nextVal.length === prev.length + 1"));
  });
});

describe("High-Priority Group G: mid-priority gaps 1-8 regression contracts", () => {
  const read = (rel: string): string => fs.readFileSync(path.join(etsRootDir, rel), "utf8");

  test("1. system share panel uses ShareKit instead of Android intent hacks", () => {
    const app = read("model/AppModel.ets");
    assert.ok(app.includes("import { systemShare } from '@kit.ShareKit'"));
    assert.ok(app.includes("new systemShare.ShareController(data)"));
    assert.ok(app.includes("presentSystemShare"));
    assert.ok(app.includes("async shareText(text: string"));
    assert.ok(app.includes("async shareUrl(url: string"));
    assert.ok(app.includes("async shareFile(localPath: string"));
    assert.ok(app.includes("async shareBytes(name: string"));
    assert.ok(app.includes("SharePreviewMode.DETAIL"));
    const onboarding = read("views/OnboardingView.ets");
    assert.match(onboarding, /AppStore\.instance\.shareText\(/);
    assert.doesNotMatch(onboarding, /ohos\.want\.action\.sendData/);
    const sessionDetail = read("views/SessionDetailView.ets");
    assert.ok(sessionDetail.includes("AppStore.instance.shareBytes(name, bytes)"));
    assert.ok(sessionDetail.includes("AppStore.instance.shareBytes(name, this.rawBytes)"));
    const sharing = read("views/SessionMigrationAndShareSheets.ets");
    assert.ok(sharing.includes("shareCurrentInviteLink"));
    assert.ok(sharing.includes("sharePublishedUrl"));
    const account = read("views/AccountSettingsAndSheetsView.ets");
    assert.match(account, /AppStore\.instance\.shareText\(/);
  });

  test("2. image previews save to system Photos via PhotoAccessHelper", () => {
    const app = read("model/AppModel.ets");
    assert.ok(app.includes("async saveImageToPhotos(bytes: Uint8Array"));
    assert.ok(app.includes("photoAccessHelper.getPhotoAccessHelper("));
    assert.ok(app.includes("createAsset(photoAccessHelper.PhotoType.IMAGE"));
    assert.ok(app.includes("fileIo.openSync(uri, fileIo.OpenMode.WRITE_ONLY)"));
    const office = read("views/HerAndOfficeView.ets");
    assert.ok(office.includes("savePreviewImageToPhotos"));
    assert.ok(office.includes("SaveButton({"));
    assert.ok(office.includes("SaveIconStyle.FULL_FILLED"));
    assert.ok(office.includes("SaveDescription.SAVE_IMAGE"));
    const detail = read("views/SessionDetailView.ets");
    assert.ok(detail.includes("saveFileImageToPhotos"));
    assert.ok(detail.includes("saveAttachmentImageToPhotos"));
    assert.ok(detail.includes("SaveButton({"));
    assert.ok(detail.includes("SaveIconStyle.FULL_FILLED"));
  });

  test("3. lifecycle pause/resume, ownerGone, shutdown and memory trimming are wired", () => {
    const cpp = read("../cpp/core_napi.cpp");
    assert.ok(cpp.includes("napi_threadsafe_function tsfn = nullptr"));
    assert.ok(cpp.includes("napi_create_threadsafe_function"));
    assert.ok(cpp.includes("if (g_core.resume) g_core.resume();"));
    assert.ok(cpp.includes("CoreResumeJsCb"));
    assert.ok(read("../cpp/types/libhermesh_napi/index.d.ts").includes("export function coreResume(): Promise<void>"));
    const app = read("model/AppModel.ets");
    assert.ok(app.includes("this.engine.pauseWatch()"));
    assert.ok(app.includes("this.engine.resumeWatch()"));
    assert.ok(app.includes("async ownerGone(keepOwnerPrefs: boolean = false): Promise<void>"));
    assert.ok(app.includes("shutdown(): void"));
    assert.ok(app.includes("onMemoryLevel(level: number): void"));
    assert.ok(app.includes("trimRenderMemory()"));
    const entry = read("entryability/EntryAbility.ets");
    assert.ok(entry.includes("AppStore.instance.shutdown()"));
    assert.ok(entry.includes("override onMemoryLevel(level: AbilityConstant.MemoryLevel)"));
    assert.ok(entry.includes("AppStore.instance.onMemoryLevel(level)"));
    assert.ok(read("render/RenderEngines.ets").includes("export function trimRenderMemory()"));
    const sdk = read("../../../../sdk/index.ts");
    assert.ok(sdk.includes("pauseWatch(): void"));
    assert.ok(sdk.includes("resumeWatch(): void"));
    assert.ok(app.includes("void Promise.resolve(resumePromise)"));
  });

  test("4. first setup expectation, root-only approval, lock precheck and privacy refcount are wired", () => {
    const onboarding = read("views/OnboardingView.ets");
    assert.ok(onboarding.includes("eng.expectFirstSetup()"));
    assert.ok(onboarding.includes("checkScreenLockReady"));
    assert.ok(onboarding.includes("isDeviceScreenLockEnrolled"));
    assert.ok(onboarding.includes("retainPrivacyScreen('onboarding-join')"));
    assert.ok(onboarding.includes("releasePrivacyScreen('onboarding-join')"));
    const sdk = read("../../../../sdk/index.ts");
    assert.ok(sdk.includes("expectFirstSetup(): void"));
    assert.ok(sdk.includes("createRootOnly"));
    assert.ok(sdk.includes("!createRootOnly && matchesSigningExpectation"));
    const app = read("model/AppModel.ets");
    assert.ok(app.includes("private privacyReasons: Set<string>"));
    assert.ok(app.includes("retainPrivacyScreen(reason: string)"));
    assert.ok(app.includes("releasePrivacyScreen(reason: string)"));
    assert.ok(app.includes("batch.createRootOnly === true"));
    assert.ok(read("views/ScreenAndSigningOverlays.ets").includes("retainPrivacyScreen('pairing')"));
    assert.ok(read("views/ScreenAndSigningOverlays.ets").includes("retainPrivacyScreen('joinMatch')"));
  });

  test("5. hosted account deletion allowlist matches iOS HostedAccountDeletion tests; device name and unknown QR are wired", () => {
    const origins = "https://hermesh.io https://alternate.example:8443";
    assert.equal(
      hostedAccountDeletionBrowserUrl("https://HERMESH.io:443/overview?code=fixture#old", origins),
      "https://hermesh.io/account/delete",
    );
    assert.equal(
      hostedAccountDeletionBrowserUrl("https://alternate.example:8443/settings", origins),
      "https://alternate.example:8443/account/delete",
    );
    assert.equal(hostedAccountDeletionBrowserUrl("https://hermesh.io", ""), "");
    for (const consoleUrl of [
      "",
      "/overview",
      "http://hermesh.io",
      "https://hermesh.io.evil.example",
      "https://hermesh.io:444",
      "https://fixture@hermesh.io",
      "https://alternate.example",
    ]) {
      assert.equal(hostedAccountDeletionBrowserUrl(consoleUrl, origins), "", consoleUrl);
    }
    const account = read("views/AccountSettingsAndSheetsView.ets");
    assert.ok(account.includes("hostedAccountDeletionBrowserUrl(status.consoleUrl, ACCOUNT_DELETION_ORIGINS)"));
    assert.ok(account.includes("harmonyDeviceDisplayName()"));
    assert.ok(read("../../../../entry/build-profile.json5").includes("ACCOUNT_DELETION_ORIGINS"));
    const app = read("model/AppModel.ets");
    assert.ok(app.includes("export function harmonyDeviceDisplayName(): string"));
    assert.ok(app.includes("deviceInfo.marketName"));
    assert.ok(app.includes("parsed.kind === 'unknown'"));
    assert.ok(app.includes("L('That isn’t a Hermesh code.')"));
    assert.ok(read("views/OnboardingView.ets").includes("const DEVICE_LABEL: string = harmonyDeviceDisplayName();"));
  });

  test("6. provider defaults split, qwenpaw title and signing grant Before→After Diff match iOS", async () => {
    useLanguage(["en"]);
    assert.equal(codingAgentTitle("qwenpaw"), "QwenPaw");
    assert.equal(codingAgentTitle("qoder-cn"), "Qoder CN");

    const models = [
      { id: "gpt-5", name: "GPT-5", efforts: ["low", "high"] },
      { id: "mini", name: "", efforts: ["low"] },
    ];
    const shape = {
      title: "Codex",
      loggedIn: true,
      modelsState: "known",
      defaultModel: "gpt-5",
      ownModel: "mini",
      defaultEffort: "high",
      ownEffort: "low",
      defaultSpeed: "",
      ownSpeed: "",
      models,
    };
    assert.equal(providerModelTitle("gpt-5", models), "GPT-5");
    assert.equal(providerModelTitle("mini", models), "mini");
    assert.equal(providerModelTitle("unknown-model", models), "unknown-model");
    assert.deepEqual(providerEffortChoices(shape), ["low", "high"]);
    assert.deepEqual(providerEffortChoices({ ...shape, defaultModel: "unknown-model" }), ["low", "high"]);
    assert.equal(providerHasEffortPicker(shape), true);
    assert.equal(providerHasEffortPicker({ ...shape, models: [{ id: "x", name: "X", efforts: [] }] }), false);
    assert.equal(providerEffortAfterModelChange(shape, "mini"), "");
    assert.equal(providerEffortAfterModelChange(shape, "gpt-5"), "high");
    assert.equal(providerEffortAfterModelChange(shape, "unknown-model"), "high");
    assert.equal(providerModelsStateView(shape), "picker");
    assert.equal(providerModelsStateView({ ...shape, models: [], loggedIn: true, modelsState: "known" }), "empty");
    assert.equal(providerModelsStateView({ ...shape, models: [], loggedIn: true, modelsState: "error" }), "error");
    assert.equal(providerModelsStateView({ ...shape, models: [], loggedIn: true, modelsState: "unsupported" }), "unsupported");
    assert.equal(providerModelsStateView({ ...shape, models: [], loggedIn: false, modelsState: "known" }), "none");

    const transport: FfiTransport = {
      async unary(method: string): Promise<ArrayBuffer> {
        if (method.endsWith("GetStatus")) {
          return toBinary(GetStatusResponseSchema, create(GetStatusResponseSchema, {})).slice().buffer;
        }
        return new ArrayBuffer(0);
      },
      openStream(): number { return 1; },
      closeStream(): void {},
    };
    const eng = HermeshEngine.createLive(transport);
    try {
      eng.applyWatchEvent(create(WatchResponseSchema, {
        reset: true,
        status: create(GetStatusResponseSchema, { initialized: true, relayConnected: true }),
        machines: [{
          machineId: "m",
          online: true,
          status: create(MachineStatusSchema, {
            agents: [
              create(AgentStatusSchema, {
                name: "codex",
                available: true,
                loggedIn: true,
                models: [
                  create(AgentModelSchema, { id: "gpt-5", name: "GPT-5", efforts: ["low", "high"] }),
                  create(AgentModelSchema, { id: "mini", name: "", efforts: ["low"] }),
                ],
                defaults: create(AgentDefaultsSchema, { agent: "codex", model: "gpt-5", effort: "high", speed: AgentSpeed.FAST }),
                own: create(AgentDefaultsSchema, { agent: "codex", model: "mini", effort: "low", speed: AgentSpeed.STANDARD }),
                modelsState: "known",
              }),
              create(AgentStatusSchema, {
                name: "qwenpaw",
                available: true,
                loggedIn: true,
                own: create(AgentDefaultsSchema, { agent: "qwenpaw", model: "qwen-max", effort: "", speed: AgentSpeed.UNSPECIFIED }),
                modelsState: "unsupported",
              }),
            ],
          }),
        }],
      }));
      const providers = eng.getMachineDetail("m")?.providers ?? [];
      const codex = providers.find((p) => p.name === "codex")!;
      assert.equal(codex.title, "Codex");
      assert.equal(codex.defaultModel, "gpt-5");
      assert.equal(codex.ownModel, "mini");
      assert.equal(codex.defaultEffort, "high");
      assert.equal(codex.ownEffort, "low");
      assert.equal(codex.defaultSpeed, "fast");
      assert.equal(codex.ownSpeed, "standard");
      assert.equal(codex.modelsState, "known");
      assert.deepEqual(codex.models, [
        { id: "gpt-5", name: "GPT-5", efforts: ["low", "high"] },
        { id: "mini", name: "", efforts: ["low"] },
      ]);
      const qwenpaw = providers.find((p) => p.name === "qwenpaw")!;
      assert.equal(qwenpaw.title, "QwenPaw");
      assert.equal(qwenpaw.defaultModel, "", "empty defaults must not merge ownModel");
      assert.equal(qwenpaw.ownModel, "qwen-max");
      assert.equal(qwenpaw.modelsState, "unsupported");

      const envView = read("views/EnvironmentsGrantsAccountView.ets");
      assert.ok(envView.includes("providerModelTitle"));
      assert.ok(envView.includes("providerEffortAfterModelChange"));
      assert.ok(envView.includes("providerModelsStateView"));
      assert.ok(envView.includes("mod.name.length > 0 ? mod.name : mod.id"));
      assert.ok(envView.includes("L('No available models for this account')"));
      assert.ok(envView.includes("Couldn’t read the models %@ offers; the next check tries again. Its sessions use its own settings."));
      assert.ok(envView.includes("%@ offers no choice of model; its sessions use its own settings."));
      assert.ok(envView.includes("L('Same as %@ (%@)'"));

      // Grant change preview: Before → After projects, machines, coding agents and expiry.
      const oldExpiry = create(TimestampSchema, { seconds: 1_900_000_000n });
      const newExpiry = create(TimestampSchema, { seconds: 1_902_592_000n });
      const grant = (projectIds: string[], agents: string[], expiresAt: typeof newExpiry) =>
        makeSignReq(SIGNING_TYPES.GRANT, toBinary(GrantSchema, create(GrantSchema, {
          ownerId: "o_1",
          grantId: "g_1",
          version: 2n,
          clientId: "c_1",
          clientLabel: "Claude",
          clientPublicKey: new Uint8Array(32).fill(0x42),
          machineIds: ["*"],
          projectIds,
          agents,
          expiresAt,
        })), "req-grant");
      const client = create(ClientSchema, {
        clientId: "c_1",
        grantId: "g_1",
        label: "Claude",
        spec: create(GrantSpecSchema, {
          projectIds: ["old-project"],
          machineIds: ["*"],
          agents: ["codex"],
        }),
        expiresAt: oldExpiry,
      });
      const changed = previewSigningBatch([grant(["new-project"], ["claude"], newExpiry)], { clients: { g_1: client } })[0]!;
      assert.ok(changed.lines.some((line) => line.includes("Projects: old-project → new-project")));
      assert.ok(changed.lines.some((line) => line.includes("Coding agents: Codex → Claude Code")));
      assert.ok(changed.lines.some((line) => line.startsWith("Expires: ") && line.includes("(before the change: ")));
      assert.ok(changed.lines.some((line) => line.includes("What applies before the change comes from Hermesh’s current list")));

      const sameClient = create(ClientSchema, {
        ...client,
        spec: create(GrantSpecSchema, { projectIds: ["new-project"], machineIds: ["*"], agents: ["claude"] }),
      });
      const expiryOnly = previewSigningBatch([grant(["new-project"], ["claude"], newExpiry)], { clients: { g_1: sameClient } })[0]!;
      assert.equal(expiryOnly.lines[0], "Projects, machines and coding agents stay the same; only the expiry changes.");
      const noRecord = previewSigningBatch([grant(["new-project"], ["claude"], newExpiry)], {})[0]!;
      assert.equal(noRecord.lines[0], "New settings:");
      assert.ok(noRecord.lines[noRecord.lines.length - 1]!.includes("Hermesh has no record of its settings before the change"));
    } finally {
      eng.stop();
    }
  });

  test("7. AddMachine Can’t Scan menu uses forThisDevice and Network route has About Network help", () => {
    const sheets = read("views/AccountSettingsAndSheetsView.ets");
    const addMachine = sheets.slice(sheets.indexOf("struct AddMachineSheetPane"), sheets.indexOf("struct EnterPairingCodeSheetPane"));
    assert.ok(addMachine.includes("L('Can’t Scan?')"));
    assert.ok(addMachine.includes("renderCantScanMenu"));
    assert.ok(addMachine.includes("L('Enter a Pairing Code')"));
    assert.ok(addMachine.includes("L('Install from a Terminal on This iPhone')"));
    assert.ok(addMachine.includes("this.forThisDevice = true"));
    assert.ok(addMachine.includes("if (this.usesQrScanFlow())"));
    assert.ok(addMachine.includes("L('Scan the Code')"));
    assert.ok(addMachine.includes("if (!this.usesQrScanFlow())"));
    const network = read("views/EnvironmentsGrantsAccountView.ets");
    assert.ok(network.includes("trailingSymbol: 'questionmark.circle'"));
    assert.ok(network.includes("title: L('Network')"));
    assert.ok(network.includes("L('About Network')"));
    assert.ok(network.includes("renderNetworkHelpModal"));
    assert.ok(network.includes("**Priority** Provider exceptions always win"));
    assert.ok(network.includes("**SOCKS5** Automatically bridged locally to HTTP"));
    assert.ok(network.includes("**Safe link** Never affects Hermesh’s own encrypted relay connection"));
    assert.ok(network.includes("L('Exceptions')"));
    assert.ok(network.includes("L('Default')"));
  });

  test("8a. environment capsule five-state connection and stabilized order mirror iOS", () => {
    const online = resolveEnvironmentConnectionState(
      { local: false, online: true, paused: false, syncing: false, unreachable: false, tunnelPhase: "ready", tunnelRttMs: 40, runningSessions: 2 },
      { networkOffline: false, watched: true, relayConnected: true, relayReconnecting: false },
    );
    assert.deepEqual(online, { state: "online", reconnecting: false, running: 2 });
    assert.equal(
      resolveEnvironmentConnectionState(
        { local: false, online: true, paused: false, syncing: false, unreachable: false, tunnelPhase: "ready", tunnelRttMs: 250, runningSessions: 0 },
        { networkOffline: false, watched: true, relayConnected: true, relayReconnecting: false },
      ).state,
      "slow",
    );
    assert.equal(
      resolveEnvironmentConnectionState(
        { local: false, online: true, paused: false, syncing: false, unreachable: false, tunnelPhase: "dialing", tunnelRttMs: 0, runningSessions: 0 },
        { networkOffline: false, watched: true, relayConnected: true, relayReconnecting: false },
      ).state,
      "connecting",
    );
    assert.equal(
      resolveEnvironmentConnectionState(
        { local: false, online: true, paused: true, syncing: false, unreachable: false, tunnelPhase: "ready", tunnelRttMs: 40, runningSessions: 0 },
        { networkOffline: false, watched: true, relayConnected: true, relayReconnecting: false },
      ).state,
      "paused",
    );
    assert.equal(
      resolveEnvironmentConnectionState(
        { local: false, online: true, paused: false, syncing: false, unreachable: true, tunnelPhase: "ready", tunnelRttMs: 40, runningSessions: 0 },
        { networkOffline: false, watched: true, relayConnected: true, relayReconnecting: false },
      ).state,
      "unreachable",
    );
    assert.equal(
      resolveEnvironmentConnectionState(
        { local: false, online: true, paused: false, syncing: false, unreachable: false, tunnelPhase: "ready", tunnelRttMs: 40, runningSessions: 0 },
        { networkOffline: true, watched: true, relayConnected: true, relayReconnecting: false },
      ).state,
      "offline",
    );
    const reconnecting = resolveEnvironmentConnectionState(
      { local: false, online: true, paused: false, syncing: false, unreachable: false, tunnelPhase: "ready", tunnelRttMs: 40, runningSessions: 0 },
      { networkOffline: false, watched: true, relayConnected: false, relayReconnecting: true },
    );
    assert.equal(reconnecting.state, "connecting");
    assert.equal(reconnecting.reconnecting, true);
    assert.equal(
      resolveEnvironmentConnectionState(
        { local: true, online: false, paused: true, syncing: false, unreachable: false, tunnelPhase: "local", tunnelRttMs: 0, runningSessions: 0 },
        { networkOffline: true, watched: false, relayConnected: false, relayReconnecting: false },
      ).state,
      "online",
    );
    assert.equal(environmentSortTierRank("online"), 0);
    assert.equal(environmentSortTierRank("slow"), 1);
    assert.equal(environmentSortTierRank("connecting"), 2);
    assert.equal(environmentSortTierRank("paused"), 3);
    assert.equal(environmentSortTierRank("unreachable"), 4);
    assert.equal(environmentSortTierRank("offline"), 5);

    const stab = new EnvironmentOrderStabilizer({ promoteDwellMs: 1000, demoteDwellMs: 2500, coalesceMinAgeMs: 400 });
    const item = (id: string, name: string, tier: number, rttMs: number | null = null) => ({ id, name, tier, rttMs });
    let result = stab.update([
      item("off", "Alpha Offline", 5),
      item("unr", "Bravo Unreachable", 4),
      item("pause", "Charlie Paused", 3),
      item("conn", "Delta Connecting", 2),
      item("slow", "Echo Slow", 1, 320),
      item("on-b", "Zulu Online", 0, 35),
      item("on-a", "Foxtrot Online", 0, 90),
    ], 0);
    assert.deepEqual(result.orderedIds, ["on-a", "on-b", "slow", "conn", "pause", "unr", "off"]);
    // Demotion waits for demoteDwell and does not flicker immediately.
    result = stab.update([
      item("on", "Zulu", 0, 35),
      item("off", "Alpha", 5),
    ], 0);
    assert.deepEqual(result.orderedIds, ["on", "off"]);
    result = stab.update([
      item("on", "Zulu", 5),
      item("off", "Alpha", 5),
    ], 100);
    assert.deepEqual(result.orderedIds, ["on", "off"]);
    assert.equal(result.nextDeadlineMs, 2600);
    result = stab.update([
      item("on", "Zulu", 5),
      item("off", "Alpha", 5),
    ], 2599);
    assert.deepEqual(result.orderedIds, ["on", "off"]);
    result = stab.update([
      item("on", "Zulu", 5),
      item("off", "Alpha", 5),
    ], 2600);
    assert.deepEqual(result.orderedIds, ["off", "on"]);
    assert.equal(result.didReorder, true);

    // RTT hysteresis: enter at 250, stay slow until <= 180.
    const rttStab = new EnvironmentOrderStabilizer({ promoteDwellMs: 1000, demoteDwellMs: 2500 });
    assert.equal(EnvironmentOrderStabilizer.rttZone(250), 2);
    assert.equal(EnvironmentOrderStabilizer.rttZone(200), 1);
    assert.equal(EnvironmentOrderStabilizer.rttZone(180), 0);
    assert.equal(EnvironmentOrderStabilizer.rttZone(null), 0);
    rttStab.update([item("a", "Alpha", 0, 230)], 0);
    let rttResult = rttStab.update([item("a", "Alpha", 1, 260)], 100);
    assert.equal(rttResult.orderedIds.length, 1);
    assert.equal(rttResult.nextDeadlineMs, 2600);
    rttResult = rttStab.update([item("a", "Alpha", 1, 260)], 2600);
    assert.equal(rttResult.nextDeadlineMs, null);
    rttResult = rttStab.update([item("a", "Alpha", 0, 200)], 2700);
    // Still latched slow (200 > exit 180) so no demotion was pending from that observation.
    assert.equal(rttResult.nextDeadlineMs, null);
    rttResult = rttStab.update([item("a", "Alpha", 0, 170)], 2800);
    assert.equal(rttResult.nextDeadlineMs, 3800);

    // Global outage freezes committed tiers; interaction lock defers commits.
    const freeze = new EnvironmentOrderStabilizer();
    freeze.update([item("z", "Zulu", 0, 40), item("a", "Alpha", 5)], 0);
    const frozen = freeze.update([item("z", "Zulu", 5), item("a", "Alpha", 0, 40)], 100, true, false);
    assert.deepEqual(frozen.orderedIds, ["z", "a"]);
    assert.equal(frozen.nextDeadlineMs, null);
    const lockedStab = new EnvironmentOrderStabilizer();
    lockedStab.update([item("z", "Zulu", 0, 40), item("a", "Alpha", 5)], 0);
    lockedStab.update([item("z", "Zulu", 5), item("a", "Alpha", 0, 40)], 100, false, true);
    const stillLocked = lockedStab.update([item("z", "Zulu", 5), item("a", "Alpha", 0, 40)], 5000, false, true);
    assert.deepEqual(stillLocked.orderedIds, ["z", "a"]);
    assert.equal(stillLocked.nextDeadlineMs, null);

    const pane = read("views/EnvironmentsPane.ets");
    assert.match(pane, /getEnvironmentCards\(\)/);
    assert.match(pane, /Text\(this.card.state\)/);
    const theme = read("design/Theme.ets");
    assert.ok(theme.includes("@Prop connectionState: string = ''"));
    assert.ok(theme.includes("state === 'unreachable'"));
    assert.ok(theme.includes("this.visualState() === 'connecting'"));
    assert.ok(theme.includes("state === 'slow' || state === 'paused'"));
  });

  test("8b. sidebar reminders collapse to the first ID, environment links follow selection and custom order resets", () => {
    const reminders = read("views/RemindersView.ets");
    assert.match(reminders, /this.opened \? this.reminders : this.reminders.slice\(0, 1\)/);
    assert.match(reminders, /this.known.set\(r.id, r\)/);

    const nowSec = BigInt(Math.floor(Date.now() / 1000));
    const world = {
      ...emptyWorld,
      loaded: true,
      machines: [create(MachineSchema, { machineId: "m1", machineName: "Box", online: true, status: create(MachineStatusSchema, {}) })],
      clients: [create(ClientSchema, { clientId: "c1", grantId: "g1", label: "Claude" })],
      sessions: [create(SessionSchema, {
        sessionId: "s1",
        machineId: "m1",
        projectId: "p",
        createdBy: "c1",
        agent: "claude",
        status: SessionStatus.RUNNING,
        updatedAt: create(TimestampSchema, { seconds: nowSec }),
      })],
    };
    const focus = { nodes: ["s:c1", "e:m1"], line: "s:c1|e:m1" };

    const normal = computeLinkMap(world, 340, "", focus, false);
    const focusedDip = computeLinkMap(world, 340, "", focus, true);
    const otherDip = computeLinkMap(world, 340, "", null, true);
    assert.equal(normal.nodes.find((n) => n.id === "s:c1")!.displayOpacity, 1);
    assert.equal(normal.nodes.find((n) => n.id === "e:m1")!.displayOpacity, 1);
    assert.equal(focusedDip.nodes.find((n) => n.id === "s:c1")!.displayOpacity, 1);
    assert.equal(focusedDip.nodes.find((n) => n.id === "e:m1")!.displayOpacity, 1);
    assert.equal(focusedDip.edges[0]!.cometVisible, true);
    assert.equal(otherDip.nodes.find((n) => n.id === "s:c1")!.displayOpacity, 0.2);
    assert.equal(otherDip.nodes.find((n) => n.id === "s:c1")!.baseLinkOpacity, 0.2);
    assert.equal(otherDip.nodes.find((n) => n.id === "s:c1")!.activeSegmentOpacity, 0.2);
    assert.equal(otherDip.edges[0]!.cometVisible, false);

    const overview = read("views/SidebarView.ets");
    assert.match(overview, /RemindersView\(\{ palette: this.palette \}\)/);
    const pane = read("views/EnvironmentsPane.ets");
    assert.ok(pane.includes("eng.getLinkMap(this.linkMapWidthVp, this.pickedNodeId)"));
    assert.ok(pane.includes(".opacity(node.displayOpacity)"));
    assert.ok(pane.includes("n.baseLinkOpacity"));
    assert.ok(pane.includes("n.activeSegmentOpacity"));
    assert.ok(pane.includes("edge.cometVisible"));
    assert.ok(overview.includes("L('Reset Custom Order')"));
    assert.ok(overview.includes("AppStore.instance.resetCustomSessionOrder()"));
    const app = read("model/AppModel.ets");
    assert.ok(app.includes("hasCustomSessionOrder(): boolean"));
    assert.ok(app.includes("resetCustomSessionOrder(): void"));
    assert.ok(app.includes("this.prefsMap['session.order.' + this.world.status.ownerId] = '{}'"));
    const hub = read("views/NewSessionView.ets");
    assert.ok(overview.includes("AppStore.instance.hasCustomSessionOrder()"));
    assert.ok(overview.includes("eng.refreshGitStatus().catch"));
    const search = hub.slice(hub.indexOf("export struct SessionSearchSheetView"));
    assert.ok(search.includes("eng.refreshGitStatus().catch"));
  });

  test("8c. HermeshEngine.refreshGitStatus requests settled sessions, merges updates and respects cooldown", async () => {
    const nowSec = BigInt(Math.floor(Date.now() / 1000));
    const baseSession = create(SessionSchema, {
      sessionId: "s-git",
      machineId: "m1",
      projectId: "p",
      agent: "codex",
      status: SessionStatus.IDLE,
      updatedAt: create(TimestampSchema, { seconds: nowSec }),
      gitStatus: create(GitStatusSchema, { state: GitState.UNSPECIFIED, branch: "old-branch" }),
    });
    const updatedSession = create(SessionSchema, {
      sessionId: "s-git",
      machineId: "m1",
      projectId: "p",
      agent: "codex",
      status: SessionStatus.IDLE,
      updatedAt: create(TimestampSchema, { seconds: nowSec }),
      gitStatus: create(GitStatusSchema, { state: GitState.PUSHED, branch: "feat/git-refresh" }),
    });
    const requests: Array<ReturnType<typeof fromBinary<typeof RefreshGitStatusRequestSchema>>> = [];
    const transport: FfiTransport = {
      async unary(method: string, body: Uint8Array): Promise<ArrayBuffer> {
        if (method.endsWith("RefreshGitStatus")) {
          const req = fromBinary(RefreshGitStatusRequestSchema, body);
          requests.push(req);
          const bytes = toBinary(RefreshGitStatusResponseSchema, create(RefreshGitStatusResponseSchema, {
            sessions: [updatedSession],
          }));
          return bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer;
        }
        return new ArrayBuffer(0);
      },
      openStream(): number { return 1; },
      closeStream(): void {},
    };
    const eng = HermeshEngine.createLive(transport);
    try {
      const world = {
        ...emptyWorld,
        loaded: true,
        status: create(GetStatusResponseSchema, { initialized: true, relayConnected: true }),
        machines: [create(MachineSchema, { machineId: "m1", machineName: "Box", online: true, status: create(MachineStatusSchema, {}) })],
        sessions: [baseSession],
      };
      (eng as unknown as { worldState: typeof world }).worldState = world;
      await eng.refreshGitStatus(true);
      assert.equal(requests.length, 1);
      assert.deepEqual(requests[0]!.sessionIds, ["s-git"]);
      assert.equal(requests[0]!.force, true);
      assert.equal(requests[0]!.syncRemote, true);
      assert.equal(eng.getWorld().sessions.find((s) => s.sessionId === "s-git")?.gitStatus?.branch, "feat/git-refresh");
      // The merged session is still non-terminal, but its fresh cooldown prevents an immediate sweep RPC.
      await eng.refreshGitStatus();
      assert.equal(requests.length, 1);

      // P1-22: selected beats visible, visible beats off-screen even in reverse input order.
      const sessions = ["off", "visible", "selected"].map((sessionId) => create(SessionSchema, {
        sessionId, machineId: "m1", projectId: "p", status: SessionStatus.IDLE, agent: "codex",
        updatedAt: create(TimestampSchema, { seconds: nowSec }),
        gitStatus: create(GitStatusSchema, { state: GitState.DIRTY }),
      }));
      (eng as unknown as { worldState: typeof world }).worldState = { ...world, sessions };
      eng.beginViewingSession("selected");
      eng.setVisibleSessions(["visible"]);
      await eng.refreshGitStatus(true);
      assert.deepEqual(requests.at(-1)?.sessionIds, ["selected", "visible", "off"]);
      eng.stopViewingSession();
      eng.setVisibleSessions([]);
      await eng.refreshGitStatus(true);
      assert.deepEqual(requests.at(-1)?.sessionIds.slice(0, 3), ["s-git", "off", "visible"]);
    } finally {
      eng.stop();
    }
  });
});

describe("High-Priority Group H: mid-priority gaps 9-16 regression contracts", () => {
  const read = (rel: string): string => fs.readFileSync(path.join(etsRootDir, rel), "utf8");
  const ab = (bytes: Uint8Array): ArrayBuffer =>
    bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer;

  test("9. archived search status filter, usage folded parts and Demo simulated pairing", async () => {
    loadAllSyncedStringTables();
    useLanguage(["en"]);

    // Archived search count honors the status facet.
    const archiveTransport: FfiTransport = {
      async unary(method: string): Promise<ArrayBuffer> {
        if (method.endsWith("GetStatus")) {
          return ab(toBinary(GetStatusResponseSchema, create(GetStatusResponseSchema, {})));
        }
        return new ArrayBuffer(0);
      },
      openStream(): number { return 1; },
      closeStream(): void {},
    };
    const archiveEngine = HermeshEngine.createLive(archiveTransport);
    try {
      archiveEngine.applyWatchEvent(create(WatchResponseSchema, {
        reset: true,
        status: create(GetStatusResponseSchema, { initialized: true, relayConnected: true }),
        machines: [create(MachineSchema, { machineId: "m1", machineName: "Box", online: true, status: create(MachineStatusSchema, {}) })],
        sessions: [
          create(SessionSchema, {
            sessionId: "arch-failed", machineId: "m1", projectId: "p", title: "Archived Match",
            status: SessionStatus.ARCHIVED,
            progress: create(SessionProgressSchema, {
              lastFailure: create(FailureSchema, { kind: FailureKind.AGENT_CRASHED, message: "boom" }),
            }),
          }),
          create(SessionSchema, {
            sessionId: "arch-idle", machineId: "m1", projectId: "p", title: "Archived Match",
            status: SessionStatus.ARCHIVED,
          }),
        ],
      }));
      assert.equal(archiveEngine.countArchivedSearchMatches("Archived Match", "", "", ""), 2);
      assert.equal(archiveEngine.countArchivedSearchMatches("Archived Match", "", "", "", "failed"), 0);
      assert.equal(archiveEngine.countArchivedSearchMatches("Archived Match", "", "", "", "waiting"), 0);
      assert.equal(archiveEngine.countArchivedSearchMatches("Archived Match", "", "", "", "archived"), 2);
    } finally {
      archiveEngine.stop();
    }

    // Usage exposes every folded part and the folded count alongside the visible slices.
    const agents = ["claude", "codex", "antigravity", "cursor", "opencode", "gemini", "aider"];
    const page = create(QueryWorkResponseSchema, {
      rangeTurns: agents.map((agent, idx) => create(TurnCountSchema, {
        bucket: 0,
        group: create(WorkGroupSchema, { client: "", agent, machineId: "m1", projectId: "p" }),
        turns: 1,
        inputTokens: BigInt(100 + idx),
        outputTokens: 10n,
      })),
    });
    const usage = projectUsageView(page, null, null, "week", "agent", { agent: "", machineId: "", projectId: "", client: "" }, {}, {});
    for (const measure of [usage.sessionsMeasure, usage.tokensMeasure]) {
      assert.equal(measure.allParts.length, 7);
      assert.equal(measure.foldedCount, 4);
      assert.ok(measure.parts.some((p) => p.isOther));
      assert.equal(measure.parts.length, 4);
    }

    // Demo simulated pairing broadcasts a pairing request and returns its code.
    const demo = HermeshEngine.createDemo();
    try {
      await new Promise<void>((resolve) => {
        demo.startWatching((w) => { if (w.loaded) resolve(); }, () => {});
      });
      const code = await demo.simulateDemoPairing("device");
      assert.ok(code.length > 0);
      await new Promise((r) => setTimeout(r, 20));
      assert.ok(demo.snapshot().pairings.some((p) => p.code === code && p.kind === "device"));
    } finally {
      demo.stop();
    }

    const hub = read("views/NewSessionView.ets");
    assert.match(hub, /bindContextMenu\(\s*SessionRowContextMenu\(hit,/);
    assert.ok(hub.includes("facetStatusCount"));
    assert.match(hub, /countArchivedSearchMatches\(\s*this\.query,[\s\S]*?this\.statusFilter/);
    const overview = read("views/SidebarView.ets");
    assert.ok(overview.includes("foldedPartsFor"));
    assert.ok(overview.includes("PanGesture"));
    assert.ok(overview.includes("bucketIndexForChartX"));
    const account = read("views/AccountSettingsAndSheetsView.ets");
    assert.ok(account.includes("simulateDemoPairing"));
    assert.ok(account.includes("demoPreparing"));
    assert.ok(fs.readFileSync(path.join(here, "linksAndStats.ts"), "utf8").includes("allParts: UsagePartDto[]"));
  });

  test("10. rich send intent, force interrupt, repository add and project-group addable IDs", async () => {
    const captured: {
      dispatch: Array<ReturnType<typeof fromBinary<typeof DispatchMessageRequestSchema>>>;
      interrupts: Array<ReturnType<typeof fromBinary<typeof InterruptSessionRequestSchema>>>;
      updates: Array<ReturnType<typeof fromBinary<typeof UpdateSessionRequestSchema>>>;
    } = { dispatch: [], interrupts: [], updates: [] };
    const transport: FfiTransport = {
      async unary(method: string, body: Uint8Array): Promise<ArrayBuffer> {
        if (method.endsWith("DispatchMessage")) {
          captured.dispatch.push(fromBinary(DispatchMessageRequestSchema, body));
          return ab(toBinary(DispatchMessageResponseSchema, create(DispatchMessageResponseSchema, {})));
        }
        if (method.endsWith("InterruptSession")) {
          captured.interrupts.push(fromBinary(InterruptSessionRequestSchema, body));
          return ab(toBinary(InterruptSessionResponseSchema, create(InterruptSessionResponseSchema, {})));
        }
        if (method.endsWith("UpdateSession")) {
          captured.updates.push(fromBinary(UpdateSessionRequestSchema, body));
          return ab(toBinary(UpdateSessionResponseSchema, create(UpdateSessionResponseSchema, {})));
        }
        return new ArrayBuffer(0);
      },
      openStream(): number { return 1; },
      closeStream(): void {},
    };
    const eng = HermeshEngine.createLive(transport);
    try {
      await eng.sendRichMessage("m1", "s1", "hello", [], [], "code", "auto", undefined, "steer");
      await eng.sendRichMessage("m1", "s1", "later", [], [], "code", "auto", undefined, "fresh_context");
      assert.equal(captured.dispatch[0]?.intent, DispatchIntent.STEER);
      assert.equal(captured.dispatch[1]?.intent, DispatchIntent.FRESH_CONTEXT);

      await eng.interruptSession("m1", "s1");
      await eng.interruptSession("m1", "s1", true);
      assert.equal(captured.interrupts[0]?.force, false);
      assert.equal(captured.interrupts[1]?.force, true);

      await eng.addSessionRepository("m1", "s1", "p2");
      assert.deepEqual(captured.updates[0]?.addMemberProjectIds, ["p2"]);

      eng.applyWatchEvent(create(WatchResponseSchema, {
        reset: true,
        status: create(GetStatusResponseSchema, { initialized: true, relayConnected: true }),
        machines: [create(MachineSchema, { machineId: "m1", machineName: "Box", online: true, status: create(MachineStatusSchema, {}) })],
        projects: [
          create(ProjectSchema, {
            machineId: "m1", projectId: "group", path: "/group", members: [
              create(ProjectGroupMemberSchema, { projectId: "p1" }),
              create(ProjectGroupMemberSchema, { projectId: "p2" }),
              create(ProjectGroupMemberSchema, { projectId: "p3" }),
            ],
          }),
        ],
        sessions: [create(SessionSchema, {
          sessionId: "s-group", machineId: "m1", projectId: "group", title: "Group Task",
          workspaceStrategy: create(WorkspaceStrategySchema, {
            mode: Workspace.WORKTREE,
            members: [create(MemberWorktreeSchema, { projectId: "p1", mount: "p1" })],
          }),
        })],
      }));
      assert.deepEqual(eng.getSessionAddableProjectIds("m1", "group", "s-group"), ["p2", "p3"]);
    } finally {
      eng.stop();
    }

    const detail = read("views/SessionDetailView.ets");
    assert.ok(detail.includes("renderSendAltMenu"));
    assert.ok(detail.includes("sendComposerMessage('queue')"));
    assert.ok(detail.includes("sendComposerMessage('steer')"));
    assert.ok(detail.includes("eng.interruptSession(this.effectiveMachineId(), this.sessionId, force)"));
    assert.ok(detail.includes("addSessionRepository"));
    assert.ok(detail.includes("getSessionAddableProjectIds"));
    assert.ok(read("../../../../sdk/index.ts").includes("addMemberProjectIds: [projectId]"));
  });

  test("11. side subscription errors, SideChat not_found and wide multi-tab panel contracts", async () => {
    // sideClosed receives the stream error text.
    let endStream: ((err: string) => void) | null = null;
    const transport: FfiTransport = {
      async unary(method: string): Promise<ArrayBuffer> {
        if (method.endsWith("GetSession")) {
          return ab(toBinary(GetSessionResponseSchema, create(GetSessionResponseSchema, {})));
        }
        return new ArrayBuffer(0);
      },
      openStream(method: string, _body, _onFrame, onEnd): number {
        if (method.endsWith("SubscribeSession")) endStream = onEnd;
        return 1;
      },
      closeStream(): void {},
    };
    const eng = HermeshEngine.createLive(transport);
    try {
      const closed = new Promise<string | undefined>((resolve) => {
        const h = eng.subscribeRichSessionDetail("m1", "s-side", () => {}, (err?: string) => resolve(err));
        void h;
      });
      await new Promise((r) => setTimeout(r, 30));
      const end = endStream as ((err: string) => void) | null;
      assert.ok(end !== null);
      end("not_found");
      assert.equal(await closed, "not_found");
    } finally {
      eng.stop();
    }

    const side = read("views/SideChatPanel.ets");
    assert.ok(side.includes("sideUnavailable"));
    assert.ok(side.includes("not_found"));
    assert.ok(side.includes("openAttachment"));
    assert.ok(side.includes("unsubscribeStore"));
    assert.ok(side.includes("backgroundPaused"));
    assert.ok(side.includes("warningSoft"));
    const detail = read("views/SessionDetailView.ets");
    for (const token of [
      "sidePanelTabs", "sidePanelOpen", "renderWideSidePanelBody", "renderSideFilesPanel",
      "sidePanelTabTitle", "openWideSidePanel", "selectSidePanelTab", "closeSidePanelTab",
      "SessionChangesSheetView", "sidebar.right",
    ]) assert.ok(detail.includes(token), token);
  });

  test("12. proposal quotes/attachments/model/mode/intent and publish capturedAt map through", () => {
    const nowSec = create(TimestampSchema, { seconds: 1750000000n });
    const proj = create(SessionProjectionSchema, {
      session: create(SessionSchema, {
        sessionId: "s-prop", machineId: "m1", projectId: "p", title: "Proposal Task",
        status: SessionStatus.IDLE,
      }),
      items: [],
      proposals: [create(MessageProposalSchema, {
        proposalId: "prop-1",
        sessionId: "s-prop",
        revision: 2,
        author: create(ActorSchema, { kind: ActorKind.OWNER, id: "owner", label: "Yi" }),
        text: "Proposed message",
        status: ProposalStatus.PENDING,
        attachments: [create(AttachmentRefSchema, { blobSha256: "abc", name: "shot.png", mimeType: "image/png", sizeBytes: 12n })],
        quotes: [create(MessageQuoteSchema, { itemId: "it-1", text: "quoted", own: false, partial: true, note: "note", mark: true })],
        intent: DispatchIntent.QUEUE,
        interactionMode: InteractionMode.PLAN,
        modelSelection: create(ModelSelectionSchema, { instanceId: "codex", model: "gpt-5" }),
        createdAt: nowSec,
        updatedAt: nowSec,
      })],
    });
    const world = {
      ...emptyWorld,
      loaded: true,
      status: create(GetStatusResponseSchema, { initialized: true, relayConnected: true }),
      machines: [create(MachineSchema, { machineId: "m1", machineName: "Box", online: true, status: create(MachineStatusSchema, {}) })],
      published: create(PublishedSessionsSchema, {
        available: true,
        sessions: [create(PublishedSessionSchema, {
          sessionId: "s-prop", publishId: "pub-1", url: "https://share.example/x",
          mode: PublishMode.PEOPLE, capturedAt: create(TimestampSchema, { seconds: 1750000123n }), turnCount: 1,
        })],
      }),
    };
    const dto = projectRichSessionDetail(proj, world);
    const prop = dto.proposals[0]!;
    assert.equal(prop.attachments.length, 1);
    assert.equal(prop.attachments[0]?.name, "shot.png");
    assert.equal(prop.quotes.length, 1);
    assert.equal(prop.quotes[0]?.text, "quoted");
    assert.equal(prop.quotes[0]?.mark, true);
    assert.equal(prop.intent, "queue");
    assert.equal(prop.interactionMode, "plan");
    assert.equal(prop.modelInstanceId, "codex");
    assert.equal(prop.model, "gpt-5");
    assert.equal(prop.updatedAtSec, 1750000000);
    assert.equal(dto.publishInfo.capturedAtSec, 1750000123);

    const detail = read("views/SessionDetailView.ets");
    assert.ok(detail.includes("proposalBadges"));
    assert.ok(detail.includes("prop.attachments"));
    assert.ok(detail.includes("prop.quotes"));
    assert.ok(detail.includes("this.detail.publishInfo.canPublish"));
    const sheets = read("views/SessionMigrationAndShareSheets.ets");
    assert.ok(sheets.includes("pub.capturedAtSec"));
  });

  test("13. Git link/asset helpers, on-demand inspect RPC and Git capsule contracts", async () => {
    assert.equal(gitHttpsUrl("http://example.com/x"), "");
    assert.equal(gitRepoBaseUrl("https://github.com/acme/app/", ""), "https://github.com/acme/app");
    assert.equal(gitRepoBaseUrl("", "https://github.com/acme/app/pull/7"), "https://github.com/acme/app");
    assert.equal(gitEncodeRefPath("feat/a b"), "feat/a%20b");
    assert.equal(gitOpenBranchUrl("https://github.com/acme/app", "", "feat/x", "pushed", 0, ""), "https://github.com/acme/app/tree/feat/x");
    assert.equal(gitOpenBranchUrl("https://github.com/acme/app", "", "feat/x", "dirty", 0, ""), "");
    assert.equal(gitCompareUrl("https://github.com/acme/app", "", "feat/x", "pushed", 0), "https://github.com/acme/app/compare/feat/x?expand=1");
    assert.equal(gitCompareUrl("https://github.com/acme/app", "", "main", "pushed", 0), "");
    assert.equal(gitCompareUrl("https://github.com/acme/app", "", "feat/x", "pushed", 3), "");
    assert.equal(resolveRelativeSessionAssetPath("docs/page.html", "../style.css"), "style.css");
    assert.equal(resolveRelativeSessionAssetPath("docs/page.html", "https://example.com/a.css"), "");
    assert.equal(relativeAssetRequestPath("../style.css"), "/style.css");
    assert.deepEqual(
      referencedRelativeAssetPaths('<link href="a.css"><script src="/b.js"></script><img src="https://x/y.png">'),
      ["a.css", "/b.js"],
    );
    assert.equal(assetMimeType("font.WOFF2"), "font/woff2");

    const requests: Array<ReturnType<typeof fromBinary<typeof RefreshGitStatusRequestSchema>>> = [];
    const updated = create(SessionSchema, {
      sessionId: "s-git", machineId: "m1", projectId: "p", agent: "codex", status: SessionStatus.IDLE,
      gitStatus: create(GitStatusSchema, { state: GitState.PUSHED, branch: "feat/inspected", repoUrl: "https://github.com/acme/app" }),
    });
    const transport: FfiTransport = {
      async unary(method: string, body: Uint8Array): Promise<ArrayBuffer> {
        if (method.endsWith("RefreshGitStatus")) {
          requests.push(fromBinary(RefreshGitStatusRequestSchema, body));
          return ab(toBinary(RefreshGitStatusResponseSchema, create(RefreshGitStatusResponseSchema, { sessions: [updated] })));
        }
        return new ArrayBuffer(0);
      },
      openStream(): number { return 1; },
      closeStream(): void {},
    };
    const eng = HermeshEngine.createLive(transport);
    try {
      const base = create(SessionSchema, {
        sessionId: "s-git", machineId: "m1", projectId: "p", agent: "codex", status: SessionStatus.IDLE,
        gitStatus: create(GitStatusSchema, { state: GitState.UNSPECIFIED, branch: "old" }),
      });
      (eng as unknown as { worldState: typeof emptyWorld }).worldState = {
        ...emptyWorld,
        loaded: true,
        status: create(GetStatusResponseSchema, { initialized: true, relayConnected: true }),
        machines: [create(MachineSchema, { machineId: "m1", machineName: "Box", online: true, status: create(MachineStatusSchema, {}) })],
        sessions: [base],
      };
      await eng.inspectSessionsGit(["s-git"], true);
      assert.equal(requests.length, 1);
      assert.deepEqual(requests[0]?.sessionIds, ["s-git"]);
      assert.equal(requests[0]?.force, true);
      assert.equal(eng.getWorld().sessions.find((s) => s.sessionId === "s-git")?.gitStatus?.branch, "feat/inspected");
    } finally {
      eng.stop();
    }

    const detail = read("views/SessionDetailView.ets");
    assert.ok(detail.includes("inspectSessionsGit([this.sessionId])"));
    assert.ok(detail.includes("renderGitCapsuleContextMenu"));
    assert.ok(detail.includes("gitQuickActions"));
    assert.ok(detail.includes("preferredGitQuickActionId"));
    assert.ok(detail.includes("rememberGitQuickAction"));
    assert.ok(detail.includes("gitCompareUrl("));
    assert.ok(detail.includes("gitOpenBranchUrl("));
    assert.ok(detail.includes("Create Pull Request on GitHub"));
    assert.ok(detail.includes("gitState === 'unpushed'"));
    assert.ok(detail.includes("loadWebPreviewAssets"));
    assert.ok(detail.includes("buildSandboxedWebIntercept"));
    assert.ok(detail.includes("this.webPreviewAssets"));
  });

  test("14. session boundary helpers and projected archived/steered/quiet fields", () => {
    assert.equal(connectionNoticeFor({
      noNetwork: false, relayUp: true, relayDownFor: 0, machineLocal: false,
      machineOnline: true, machineUnreachable: false, linkUp: true, linkDownFor: 20,
    }), "");
    assert.equal(connectionNoticeFor({
      noNetwork: true, relayUp: true, relayDownFor: 0, machineLocal: false,
      machineOnline: true, machineUnreachable: false, linkUp: false, linkDownFor: 20,
    }), "no_network");
    assert.equal(connectionNoticeFor({
      noNetwork: false, relayUp: true, relayDownFor: 0, machineLocal: false,
      machineOnline: false, machineUnreachable: false, linkUp: false, linkDownFor: 20,
    }), "offline");
    assert.equal(connectionNoticeFor({
      noNetwork: false, relayUp: true, relayDownFor: 0, machineLocal: false,
      machineOnline: true, machineUnreachable: false, linkUp: false, linkDownFor: 20,
    }), "not_responding");
    assert.equal(connectionNoticeFor({
      noNetwork: false, relayUp: true, relayDownFor: 0, machineLocal: false,
      machineOnline: true, machineUnreachable: true, linkUp: false, linkDownFor: 2,
    }), "not_responding");
    assert.equal(isRetryingConnectionNotice("connecting"), true);
    assert.equal(isRetryingConnectionNotice("offline"), false);
    assert.equal(shouldShowStepWait(100, 120, 200), 80);
    assert.equal(shouldShowStepWait(100, 110, 200), 0);
    assert.equal(shouldShowStepWait(100, 180, 200), 0);
    assert.equal(formatStepClock(65), "1:05");
    assert.equal(formatStepClock(3661), "1:01:01");

    const proj = create(SessionProjectionSchema, {
      session: create(SessionSchema, {
        sessionId: "s-bound", machineId: "m1", projectId: "p", title: "Bound Task",
        status: SessionStatus.ARCHIVED,
        workspaceStrategy: create(WorkspaceStrategySchema, {
          mode: Workspace.WORKTREE,
          archivedUncommittedFiles: 2,
          worktreeKept: true,
          archiveCleanupPending: false,
        }),
        progress: create(SessionProgressSchema, {
          quietSince: create(TimestampSchema, { seconds: 1750000050n }),
          turnStartedAt: create(TimestampSchema, { seconds: 1750000000n }),
        }),
      }),
      items: [create(TurnItemSchema, {
        itemId: "it-steer", sessionId: "s-bound", runId: "r1", seq: 1n,
        kind: TurnItemKind.USER_MESSAGE, status: "steered", text: "joined live",
        actor: create(ActorSchema, { kind: ActorKind.OWNER, id: "owner" }),
      })],
    });
    const world = {
      ...emptyWorld,
      loaded: true,
      status: create(GetStatusResponseSchema, { initialized: true, relayConnected: true }),
      machines: [create(MachineSchema, { machineId: "m1", machineName: "Box", online: true, status: create(MachineStatusSchema, {}) })],
    };
    const dto = projectRichSessionDetail(proj, world);
    assert.equal(dto.session?.workspaceMode, "worktree");
    assert.equal(dto.session?.archivedUncommittedFiles, 2);
    assert.equal(dto.session?.worktreeKept, true);
    assert.equal(dto.session?.archiveCleanupPending, false);
    assert.equal(dto.quietSinceSec, 1750000050);
    assert.equal(dto.steps.find((st) => st.kind === "user")?.steered, true);

    const detail = read("views/SessionDetailView.ets");
    for (const token of [
      "archivedBannerText", "files were not committed; unarchive to restore them.",
      "Local files kept.", "All code is on the branch.", "renderSharedGoneView",
      "shareGoneName", "markSharedGone", "Joined this turn", "Delivered when %@ is back",
      "discardOfflineQueuedSession", "connectionNoticeKind", "shouldShowStepWait",
      "Generating content (step %@)…", "Analyzing results (step %@)…", "Waiting for model response (step %@)…",
    ]) assert.ok(detail.includes(token), token);
  });

  test("15. Her retry/edit/reading/reveal/swipe and source contracts", async () => {
    assert.equal(herReadingKey("a.md", "abc"), "sha256:abc");
    assert.equal(herReadingKey("a.md", ""), "path:a.md");
    assert.equal(herReadPercent(4200), 42);
    assert.equal(herReadPercent(0), 0);
    assert.equal(herReadPercent(10000), 0);

    let callCount = 0;
    const readingTransport: FfiTransport = {
      async unary(method: string): Promise<ArrayBuffer> {
        if (method.endsWith("HerCall")) {
          callCount++;
          return ab(toBinary(HerProtoCallResponseSchema, create(HerProtoCallResponseSchema, {
            response: create(HerProtoResponseSchema, {
              result: new TextEncoder().encode(JSON.stringify({
                places: [
                  { path: "a.md", sha256: "abc", at: 4200 },
                  { path: "b.md", at: 700 },
                ],
              })),
            }),
          })));
        }
        return new ArrayBuffer(0);
      },
      openStream(): number { return 1; },
      closeStream(): void {},
    };
    const readingEngine = HermeshEngine.createLive(readingTransport);
    try {
      const ctrl = readingEngine.her;
      (ctrl as unknown as { selectedMachineId: string }).selectedMachineId = "m1";
      const places = await ctrl.loadReadingPlaces("bot-1");
      assert.ok(callCount >= 1);
      assert.equal(places["sha256:abc"], 4200);
      assert.equal(places["path:b.md"], 700);
    } finally {
      readingEngine.stop();
    }

    const editEngine = HermeshEngine.createLive(readingTransport);
    try {
      const ctrl = editEngine.her;
      const sending = ctrl as unknown as {
        sendingList: Array<{
          id: string; text: string; files: string[]; localPaths: string[];
          images: Array<{ mimeType: string; base64Data: string }>;
          pictures: Array<{ name: string; data: Uint8Array }>;
          replies: Array<{ ref: string; own: boolean; text: string; partial: boolean; note: string; mark: boolean }>;
          ts: number; delivered: boolean; error: string;
        }>;
      };
      const draft = {
        id: "hw_1", text: "fix it", files: ["a.txt"], localPaths: ["/tmp/a.txt"],
        images: [], pictures: [{ name: "p.png", data: new Uint8Array([1, 2]) }],
        replies: [{ ref: "r1", own: false, text: "quote", partial: true, note: "", mark: false }],
        ts: 1, delivered: false, error: "boom",
      };
      sending.sendingList = [draft];
      let retriedText = "";
      let retriedPaths: string[] = [];
      (ctrl as unknown as {
        sendMessage: (text: string, options?: { localPaths?: string[] }) => Promise<boolean>;
      }).sendMessage = async (text: string, options?: { localPaths?: string[] }) => {
        retriedText = text;
        retriedPaths = options?.localPaths ?? [];
        return true;
      };
      assert.equal(await ctrl.retrySending("hw_1"), true);
      assert.equal(retriedText, "fix it");
      assert.deepEqual(retriedPaths, ["/tmp/a.txt"]);
      assert.equal(sending.sendingList.length, 0);

      sending.sendingList = [{ ...draft, id: "hw_2" }];
      const edit = ctrl.editSending("hw_2");
      assert.equal(edit?.text, "fix it");
      assert.deepEqual(edit?.options.localPaths, ["/tmp/a.txt"]);
      assert.equal(edit?.options.pictures?.[0]?.name, "p.png");
      assert.equal(edit?.options.quotes?.[0]?.text, "quote");
      assert.equal(sending.sendingList.length, 0);
    } finally {
      editEngine.stop();
    }

    const her = read("views/HerAndOfficeView.ets");
    for (const token of [
      "retryFailedHerRow", "editFailedHerRow", "Try Again", "L('Edit')",
      "loadReadingPlaces", "herReadPercent", "Read %lld%%", "herRevealRunId",
      "herRevealMessageKey", "consumePendingReveal", "revealTargetKey",
      "PanDirection.Left", "GestureGroup", "copyOption(CopyOptions.LocalDevice)",
    ]) assert.ok(her.includes(token), token);
    const subpages = read("views/HerSubPagesView.ets");
    assert.ok(subpages.includes("revealHerRun(this.detail?.runId ?? '')"));
    assert.ok(subpages.includes("revealHerMessage(ver.callId)"));
    assert.ok(subpages.includes("Show in Conversation"));
    assert.ok(subpages.includes("renderDeliverableContextMenu"));
    assert.ok(read("model/AppModel.ets").includes("herRevealRunId"));
    assert.ok(read("model/AppModel.ets").includes("revealHerRun(runId: string)"));
  });

  test("16. Her consent Provider/Model, dynamic onboarding, thinking fallback and menu contracts", () => {
    assert.deepEqual(parseHerModelReference("openai/gpt-5"), { providerId: "openai", modelSlug: "gpt-5" });
    assert.deepEqual(parseHerModelReference("gpt-5"), { providerId: "", modelSlug: "gpt-5" });
    const groups = [{
      providerId: "openai",
      providerName: "OpenAI",
      models: [
        { id: "openai/gpt-5", name: "GPT-5", providerId: "openai", providerName: "OpenAI", available: true, shown: true, thinkingLevels: ["off", "low", "high"], defaultThinking: "off" },
        { id: "openai/gpt-5-mini", name: "GPT-5 mini", providerId: "openai", providerName: "OpenAI", available: true, shown: true, thinkingLevels: ["high"], defaultThinking: "high" },
      ],
    }];
    assert.deepEqual(herThinkingForModel("openai/gpt-5", "medium", groups), { thinking: "off", changed: true });
    assert.deepEqual(herThinkingForModel("openai/gpt-5", "high", groups), { thinking: "high", changed: false });
    assert.deepEqual(herThinkingForModel("openai/gpt-5", "default", groups), { thinking: "off", changed: true });
    assert.deepEqual(herThinkingForModel("openai/gpt-5-mini", "off", groups), { thinking: "default", changed: true });

    const her = read("views/HerAndOfficeView.ets");
    for (const token of [
      "consentDisclosureText", "consentProviderLabel", "consentModelLabel",
      "Provider: %@", "startSendWithConsent", "dispatchPendingPayload",
      "retryId: rowKey", "currentPlanSpecs", "currentKeySpecs",
      "specFromProviderRow", "loadModelsAndProviders", "cancelProviderOAuth('chatgpt')",
      "oauthGeneration", "Continue On", "openContinueOnBoundSession",
      "boundIsChannelPlace", "Clear Conversation", "Clear the conversation in “%@”?",
    ]) assert.ok(her.includes(token), token);
    const subpages = read("views/HerSubPagesView.ets");
    for (const token of [
      "pendingThinking", "Turn on thinking?", "Turn On Anyway",
      "For better results and faster responses, turning on thinking isn’t recommended.",
      "applyThinking", "herThinkingForModel", "%@ has no “%@” level; thinking is now “%@”",
      "oauthBusyKind", "cancelChatGptSignIn", "cancelProviderOAuth",
    ]) assert.ok(subpages.includes(token), token);
    const controller = read("../../../../sdk/herController.ts");
    assert.ok(controller.includes("cancelProviderOAuth(kind: string)"));
    assert.ok(controller.includes("this.canceledOAuthKinds.has(kind)"));
  });
});

describe("High-Priority Group I: mid-priority gaps 17-22 regression contracts", () => {
  const read = (rel: string): string => fs.readFileSync(path.join(etsRootDir, rel), "utf8");
  const ab = (bytes: Uint8Array): ArrayBuffer =>
    bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer;

  test("17. channel state lines, details/loading and connector wizard/list contracts", async () => {
    useLanguage(["en"]);
    const channels: FfiTransport = {
      async unary(method: string): Promise<ArrayBuffer> {
        if (method.endsWith("HerCall")) {
          return ab(toBinary(HerProtoCallResponseSchema, create(HerProtoCallResponseSchema, {
            response: create(HerProtoResponseSchema, {
              result: new TextEncoder().encode(JSON.stringify({
                accounts: [
                  { id: "a1", kind: "feishu", name: "Feishu Bot", status: { state: "connecting" }, problem: "", places: 0, claimed: false },
                  { id: "a2", kind: "weixin", name: "WeChat Bot", status: { state: "connected" }, problem: "unauthorized", places: 2, claimed: true, username: "wx" },
                  { id: "a3", kind: "telegram", name: "TG", status: { state: "failed", reason: "bad token" }, problem: "failed", places: 0, claimed: false },
                ],
                kinds: ["feishu", "weixin", "telegram"],
              })),
            }),
          })));
        }
        return new ArrayBuffer(0);
      },
      openStream(): number { return 1; },
      closeStream(): void {},
    };
    const eng = HermeshEngine.createLive(channels);
    try {
      const ctrl = eng.her;
      (ctrl as unknown as { selectedMachineId: string }).selectedMachineId = "m1";
      const list = await ctrl.loadChannels();
      assert.equal(list.accounts[0]?.look, "connecting");
      assert.equal(list.accounts[0]?.warns, false);
      assert.equal(list.accounts[1]?.look, "unauthorized");
      assert.equal(list.accounts[1]?.warns, true);
      assert.equal(list.accounts[2]?.look, "failed");
      assert.equal(list.accounts[2]?.reason, "bad token");
      assert.equal(herChannelStateText("connecting", ""), "Connecting…");
      assert.equal(herChannelStateText("claim", ""), "Waiting to Be Claimed");
      assert.equal(herChannelStateText("unauthorized", ""), "Credentials No Longer Valid");
      assert.equal(herChannelStateText("failed", "bad token"), "bad token");
      assert.equal(herChannelStateText("failed", ""), "Can’t Connect");
      assert.equal(herChannelAccountLine(list.accounts[1]!, false), "Credentials No Longer Valid");
      assert.equal(herChannelAccountLine(list.accounts[0]!, false), "Connecting…");
      assert.equal(herChannelAccountLine({ ...list.accounts[2]!, claimed: false }, false), "bad token");
      const placeLine = herChannelPlaceLine({
        id: "p1", name: "Group", isGroup: true, isMain: false, conversationId: "", paused: true, gone: true, updatedText: "", people: [],
      });
      assert.ok(placeLine.includes("No Longer in the Group"));
      assert.ok(placeLine.includes("Paused"));
      const mainLine = herChannelPlaceLine({
        id: "p2", name: "Me", isGroup: false, isMain: true, conversationId: "", paused: false, gone: false, updatedText: "", people: [],
      });
      assert.equal(mainLine, "Direct Chat · Main Conversation");
    } finally {
      eng.stop();
    }

    const sub = read("views/HerSubPagesView.ets");
    for (const token of [
      "renderMadeAccountBody", "Not Ready Yet", "an administrator approves the app",
      "Scan Again", "The WeChat sign-in has expired", "herChannelAccountLine",
      "herChannelPlaceLine", "@State loaded: boolean = false", "This place no longer exists.",
      "Her is no longer in this group. The conversation is kept until you clear it.",
      "pollTimer = setInterval", "The app was created. Once the problem is solved",
      "renderConnectorPoints", "This connector isn’t one Her offers. Only add services you trust",
      "Connect with a Token Instead", "connectWay() === 'account'",
      "isConnectorsOffline", "fixConnector", "signInConnector", "L('Sign In')", "L('Retry')",
      "This is how things were last; changes can be made once it is back.",
    ]) assert.ok(sub.includes(token), token);
    assert.ok(read("../../../../sdk/herController.ts").includes("signInConnector("));
  });

  test("18. live browser frame/timeout/retry/done, browser Linux/install progress and console window.open", async () => {
    useLanguage(["en"]);
    const frame = { sessionId: "s1", tab: "1", jpegBase64: "abc", width: 1, height: 1, url: "https://x", title: "" };
    assert.equal(liveBrowserFrameMatches(null, "s1", "1"), false);
    assert.equal(liveBrowserFrameMatches({ ...frame }, "s1", "1"), true);
    assert.equal(liveBrowserFrameMatches({ ...frame }, "s2", "1"), false);
    assert.equal(liveBrowserFrameMatches({ ...frame }, "s1", "2"), false);
    assert.equal(liveBrowserFrameMatches({ ...frame, jpegBase64: "" }, "s1", "1"), false);
    assert.equal(isHeadlessLinuxBrowser("linux", false, "", "off"), true);
    assert.equal(isHeadlessLinuxBrowser("linux", true, "", "off"), false);
    assert.equal(isHeadlessLinuxBrowser("linux", false, "/usr/bin/chrome", "off"), false);
    assert.equal(isHeadlessLinuxBrowser("linux", false, "", "ready"), false);
    assert.equal(isHeadlessLinuxBrowser("macos", false, "", "off"), false);
    assert.equal(browserInstallProgressText(2 * 1048576, 10 * 1048576), "Installing… 2 / 10 MB");
    assert.equal(browserInstallProgressText(1572864, 0), "Installing… 1 MB");

    let failStop = false;
    const stopTransport: FfiTransport = {
      async unary(method: string): Promise<ArrayBuffer> {
        if (method.endsWith("HerCall")) {
          if (failStop) throw new Error("connection lost");
          return ab(toBinary(HerProtoCallResponseSchema, create(HerProtoCallResponseSchema, {
            response: create(HerProtoResponseSchema, { result: new TextEncoder().encode("{}") }),
          })));
        }
        return new ArrayBuffer(0);
      },
      openStream(): number { return 1; },
      closeStream(): void {},
    };
    const stopEngine = HermeshEngine.createLive(stopTransport);
    try {
      const ctrl = stopEngine.her;
      (ctrl as unknown as { selectedMachineId: string; envConnectionId: string }).selectedMachineId = "m1";
      (ctrl as unknown as { selectedMachineId: string; envConnectionId: string }).envConnectionId = "env-1";
      assert.equal(await ctrl.stopLiveBrowser("s1", "1"), true);
      failStop = true;
      assert.equal(await ctrl.stopLiveBrowser("s1", "1"), false);
    } finally {
      stopEngine.stop();
    }

    const sub = read("views/HerSubPagesView.ets");
    for (const token of [
      "finishLiveBrowser", "await eng.her.stopLiveBrowser", "15000", "Connection lost",
      "L('Retry')", "liveBrowserFrameMatches", "isHeadlessLinuxBrowser",
      "browserInstallProgressText", "installPollTimer", "Installing…",
      "multiWindowAccess(true)", "onWindowNew", "setWebController",
    ]) assert.ok(sub.includes(token), token);
    assert.ok(sub.includes("this.frameTimer = setTimeout"));
  });

  test("19. remote screen first frame, SPS rebuild, per-session throttle and link haptics", () => {
    assert.deepEqual(screenLinkTransition("connected", "failed", true, false), { haptic: "error", lost: true });
    assert.deepEqual(screenLinkTransition("connected", "reconnecting", true, false), { haptic: "warning", lost: true });
    assert.deepEqual(screenLinkTransition("reconnecting", "reconnecting", true, true), { haptic: "", lost: true });
    assert.deepEqual(screenLinkTransition("reconnecting", "connected", true, true), { haptic: "success", lost: false });
    assert.deepEqual(screenLinkTransition("connecting", "connected", false, false), { haptic: "", lost: false });
    assert.equal(screenResumeAllowed(""), true);
    assert.equal(screenResumeAllowed("the connection to the machine was lost"), false);

    const js = read("views/ScreenAndSigningOverlays.ets");
    assert.ok(js.includes("screenLinkTransition"));
    assert.ok(js.includes("screenResumeAllowed"));
    assert.ok(js.includes("phase === 'first_frame'"));
    assert.ok(js.includes("triggerHaptic('error')"));
    assert.ok(js.includes("triggerHaptic('warning')"));
    assert.ok(js.includes("triggerHaptic('success')"));
    const cpp = read("../cpp/screen_napi.cpp");
    assert.ok(cpp.includes("first_frame"));
    assert.ok(cpp.includes("onFirstFrame"));
    assert.ok(cpp.includes("self->onFirstFrame()"));
    assert.ok(cpp.includes("if (onFirstFrame) onFirstFrame();"));
    assert.ok(cpp.includes("std::chrono::steady_clock::time_point lastKfReq{}"));
    assert.ok(cpp.includes("s->lastKfReq"));
    assert.ok(!cpp.includes("static auto lastKfReq"));
    assert.ok(cpp.includes("sps != lastSps"));
  });

  test("Native composer buttons retain disabled, long press and selected states", () => {
    const detail = read("views/SessionDetailView.ets");
    const buttons = detail.split("Button({ type: ButtonType.Normal, stateEffect: true })").slice(1);
    const send = buttons.find((part) => part.includes(".id('session-send')"));
    assert.match(send ?? "", /\.enabled\(this.canSendComposer\(\)\)[^]*?\.onClick\(/);
    assert.ok(buttons.some((part) => part.includes(".bindContextMenu(this.renderSendAltMenu(), ResponseType.LongPress)")));
    assert.ok(buttons.some((part) => part.includes(".accessibilitySelected(this.planMode)")));
    assert.match(read("views/NeedsUpdateView.ets"), /accessibilityGroup\(true\)\s+\.id\('needs-update'\)/);
  });

  test("Native selection and empty-state actions preserve their entry points", () => {
    const overview = read("views/SidebarView.ets");
    assert.match(overview, /Button\([\s\S]*?L\('New'\)[\s\S]*?openRoot\('NewSession'\)/);
    const migration = read("views/SessionMigrationAndShareSheets.ets");
    assert.match(migration, /accessibilitySelected\(this\.selectedModelSlug === m\.slug\)\s*\.onClick\(\(\) => \{\s*this\.selectModelFromList\(m\)/);
    const hub = read("views/NewSessionView.ets");
    assert.match(hub, /struct NewSessionAuroraView[^]*?radialGradient[^]*?duration: 12000, iterations: -1/);
    assert.doesNotMatch(hub, /driftTimer/);
  });

  test("20. environment badge states/devices and background-paused animations", () => {
    const theme = read("design/Theme.ets");
    assert.ok(theme.includes("import { AppStore } from '../model/AppModel'"));
    assert.ok(theme.includes("AppStore.instance.isBackgrounded"));
    assert.doesNotMatch(theme, /setInterval\(|dotTimerId/);
    assert.match(theme, /this.backgroundPaused \? '' : this.motion/);
    assert.match(theme, /this.visualState\(\) === 'connecting'[^]*?LoadingProgress\(\)/);
    for (const token of [
      "linux_ubuntu", "linux_debian", "linux_arch", "linux_nixos",
      "mac_studio", "mac_mini", "mac_pro", "kind === 'desktop'",
      "state === 'online'", "state === 'slow' || state === 'paused'",
      "state === 'unreachable'", "this.motion === 'pulse'", "this.motion === 'seq'",
      "this.motion === 'wait'", "iterations: -1, delay: this.beam * 400", "playMode: PlayMode.Alternate",
    ]) assert.ok(theme.includes(token), token);
    assert.doesNotMatch(theme, /CanvasRenderingContext2D|\bCanvas\(/);
    for (const symbol of ["desktop", "externaldrive_3", "pc"]) {
      assert.ok(theme.split("export struct EnvironmentBadgeView")[1]?.split("export struct ")[0]?.includes(`sys.symbol.${symbol}'`));
    }
  });

  test("21. localization keys and hardcoded Plan/Code copy", () => {
    const harmony = JSON.parse(fs.readFileSync(harmonyJsonPath, "utf8")) as Record<string, Record<string, string>>;
    for (const key of ["Delete Session", "Join Session", "Waiting to start"]) {
      for (const lang of ["en", "zh-Hans", "ja", "ko", "de"]) {
        assert.ok(typeof harmony[key]?.[lang] === "string" && harmony[key][lang].length > 0, `${key}/${lang}`);
      }
    }
    const detail = read("views/SessionDetailView.ets");
    assert.ok(detail.includes("Text(L('Plan'))"));
    assert.ok(detail.includes("Text(L('Code'))"));
    assert.ok(!detail.includes("Text('Plan')"));
    assert.ok(!detail.includes("Text('Code')"));
    const onboarding = read("views/OnboardingView.ets");
    const account = read("views/AccountSettingsAndSheetsView.ets");
    const iphoneKeys = new Set<string>();
    for (const src of [onboarding, account]) {
      const re = /\b(L|herL)\(\s*(["'])((?:\\.|(?!\2).)*)\2/g;
      let m: RegExpExecArray | null;
      while ((m = re.exec(src)) !== null) {
        const raw = m[3] ?? "";
        if (raw.includes("iPhone")) iphoneKeys.add(unescapeJsStringLiteral(raw));
      }
    }
    assert.ok(iphoneKeys.size >= 10);
    for (const key of iphoneKeys) {
      assert.ok(harmony[key], `missing harmony override: ${key}`);
      for (const lang of ["en", "zh-Hans", "ja", "ko", "de"]) {
        assert.ok(harmony[key]![lang] && !LEAKED_APPLE_TERMS_RE.test(harmony[key]![lang]!), `${key}/${lang}`);
      }
    }
  });

  test("22. Her lacksGrant mapping, SetHer grant entry and Demo read-only settings", () => {
    const transport: FfiTransport = {
      async unary(method: string): Promise<ArrayBuffer> {
        if (method.endsWith("GetStatus")) return ab(toBinary(GetStatusResponseSchema, create(GetStatusResponseSchema, {})));
        return new ArrayBuffer(0);
      },
      openStream(): number { return 1; },
      closeStream(): void {},
    };
    const eng = HermeshEngine.createLive(transport);
    try {
      eng.applyWatchEvent(create(WatchResponseSchema, {
        reset: true,
        status: create(GetStatusResponseSchema, { initialized: true, relayConnected: true }),
        machines: [
          create(MachineSchema, {
            machineId: "m-grant", machineName: "Studio", online: true,
            status: create(MachineStatusSchema, {
              her: create(HerStatusSchema, {
                enabled: true, running: true, mesh: false,
                clientPublicKey: new Uint8Array([1, 2, 3]),
              }),
            }),
          }),
          create(MachineSchema, {
            machineId: "m-mesh", machineName: "Mesh", online: true,
            status: create(MachineStatusSchema, {
              her: create(HerStatusSchema, {
                enabled: true, running: true, mesh: true,
                clientPublicKey: new Uint8Array([1, 2, 3]),
              }),
            }),
          }),
          create(MachineSchema, {
            machineId: "m-off", machineName: "Off", online: true,
            status: create(MachineStatusSchema, {
              her: create(HerStatusSchema, { enabled: false, running: false, mesh: false }),
            }),
          }),
        ],
      }));
      const world = eng.snapshot();
      assert.equal(world.machines.find((m) => m.machineId === "m-grant")?.herLacksGrant, true);
      assert.equal(world.machines.find((m) => m.machineId === "m-mesh")?.herLacksGrant, false);
      assert.equal(world.machines.find((m) => m.machineId === "m-off")?.herLacksGrant, false);
    } finally {
      eng.stop();
    }

    const sub = read("views/HerSubPagesView.ets");
    for (const token of [
      "activeMachineLacksGrant", "allowHerMesh", "enableHerOnMachine",
      "Let Her use your computers", "Her can use all your computers: start coding agents",
      "renderDemoReadOnlySettings", "Demo Mode",
      "Her uses preset sample tasks in this demo. No model, account, computer or service is connected.",
      "In your own workspace, Her can use memory, files, scheduled tasks and connected tools on your Mac or Linux computer. Exit the demo to configure them.",
    ]) assert.ok(sub.includes(token), token);
    assert.ok(read("../../../../sdk/index.ts").includes("herLacksGrant:"));
    assert.ok(read("../../../../sdk/localApi.ts").includes("SIGNING_TYPES.ADMIN_COMMAND, SIGNING_TYPES.GRANT"));
  });
});

// Execute the same methods ArkUI calls, with only platform services stubbed out.
function methods(src: string, names: string[], globals: Record<string, unknown> = {}) {
  const body = names.map((name) => {
    const start = src.indexOf("  private " + name + "(");
    assert.ok(start >= 0, name);
    return src.slice(start, src.indexOf("\n  }", start) + 4);
  }).join("\n");
  return runInNewContext(stripTypeScriptTypes("new class {\n" + body + "\n}"), globals);
}

describe("Harmony low priority groups 1–3 (iOS parity)", () => {
  const read = (rel: string) => fs.readFileSync(path.join(etsRootDir, rel), "utf8");
  const her = read("views/HerAndOfficeView.ets");
  const pages = read("views/HerSubPagesView.ets");
  const session = read("views/SessionDetailView.ets");
  const markdown = read("render/MarkdownView.ets");
  const render = read("render/RenderEngines.ets");

  test("haptics use the seven semantic events and skip routine taps", () => {
    const haptic = read("design/Haptic.ets");
    for (const event of ["sent", "reply", "asks", "success", "warning", "error", "armed"]) {
      assert.ok(haptic.includes("'" + event + "'"));
    }
    for (const src of [her, pages, session, markdown, read("design/Theme.ets")]) {
      assert.ok(!src.includes("triggerLightHaptic"));
    }
    assert.match(her, /onActionStart.*triggerHaptic\('armed'\)/);
    assert.match(her, /answerSecureCard[^;]+;\s*triggerHaptic\('success'\)/);
    assert.ok(session.includes("triggerHaptic('sent')"));
    assert.match(session, /after.isFailed\) triggerHaptic\('error'\);\s*else if \(!d.sessionFailure\) triggerHaptic\('success'\)/);
  });

  test("pairing, approved shares, first publication and accepted answers signal completion", () => {
    assert.match(read("views/ScreenAndSigningOverlays.ets"), /await eng.approvePairingWithScope[^;]+;\s*triggerHaptic\('success'\)/);
    assert.match(read("views/OnboardingView.ets"), /openSheet\(createSheetEntry\('Pairing', this.presentedCode\)/);
    const sharing = read("views/SessionMigrationAndShareSheets.ets");
    assert.match(sharing, /await eng.decideShareRequest[^;]+;\s*if \(approve\) triggerHaptic\('success'\)/);
    assert.match(sharing, /!wasPublished && res.url.length > 0[^]*?copyTextToClipboard\(res.url\);\s*triggerHaptic\('success'\)/);
    assert.match(session, /await eng.answerMultiStepQuestions[^;]+;\s*triggerHaptic\('success'\)/);
  });

  test("Her first reply, questions and approvals fire once per transition", () => {
    const events: string[] = [];
    const pane = methods(her, ["playConversationFeedback"], {
      triggerHaptic: (kind: string) => events.push(kind), AppStore: { instance: { isBackgrounded: false } },
    });
    const user = { kind: "user", key: "u" };
    const bot = { kind: "bot", key: "b" };
    const question = { kind: "question", questionOpen: true, key: "q" };
    pane.playConversationFeedback({ rows: [user] });
    pane.playConversationFeedback({ rows: [user, bot] });
    pane.playConversationFeedback({ rows: [user, { ...bot, text: "more" }] });
    pane.playConversationFeedback({ rows: [user, bot, { ...bot, key: "b2" }] });
    pane.playConversationFeedback({ rows: [user, bot, question] });
    for (let i = 0; i < 2; i++) {
      pane.playConversationFeedback({ rows: [user, bot, question], pendingApproval: { callId: "a" } });
    }
    pane.playConversationFeedback({ rows: [user, { kind: "failure", key: "f" }] });
    pane.playConversationFeedback({ conversationId: "other", rows: [user, bot] });
    assert.deepEqual(events, ["reply", "asks", "asks", "error"]);
  });

  test("question ID, valid QR and first global problem or signer error gate feedback", () => {
    assert.match(session, /request\?\.kind === 'question' && request.requestId !== this.activeRequestId\) \{\s*triggerHaptic\('asks'\)/);
    assert.ok(read("model/AppModel.ets").includes("parseHermeshDeepLink(res.originalValue).kind !== 'unknown') triggerHaptic('success')"));
    assert.match(read("pages/Index.ets"), /!this.signingError && !this.problemAlert && \(s.signingError \|\| s.problemAlert\)\) triggerHaptic\('error'\)/);
  });

  test("back to question or plan takes priority over queue, preserving grip and scroll action", () => {
    const page = methods(session, ["bottomLabel"], { L: (key: string, n: number) => key.replace("%lld", String(n)) });
    page.detail = { pendingRequests: [], queuedRuns: [] };
    assert.equal(page.bottomLabel(), "");
    page.detail.queuedRuns = [{}, {}];
    assert.equal(page.bottomLabel(), "2 queued");
    page.detail.pendingRequests = [{ kind: "plan_review" }];
    assert.equal(page.bottomLabel(), "Back to plan");
    page.detail.pendingRequests = [{ kind: "question" }];
    assert.equal(page.bottomLabel(), "Back to question");
    assert.ok(session.includes("GripHoldManager.instance.subscribe"));
    assert.match(session, /this.heldLeft \? Alignment.BottomStart : Alignment.BottomEnd[\s\S]*?Text\(this.bottomLabel\(\)\)[\s\S]*?session-bottom[\s\S]*?this.scrollToTranscriptEnd\(true\)/);
  });

  test("Shiki limits use UTF-8 bytes and long lines, with untruncated plain fallback", () => {
    const guard = render.slice(render.indexOf("function exceedsHighlightLimit"), render.indexOf("export interface HighlightToken"));
    const exceeds = runInNewContext(stripTypeScriptTypes(guard + "\nexceedsHighlightLimit"), {
      util: { TextEncoder: class { encodeInto(code: string) { return new TextEncoder().encode(code); } } },
    });
    const exact = ("中".repeat(341) + "\n").repeat(200);
    assert.equal(exceeds(exact), false);
    assert.equal(exceeds(exact + "a"), true);
    assert.equal(exceeds("a".repeat(10000)), false);
    assert.equal(exceeds("a".repeat(10001)), true);
    assert.match(markdown, /if \(exceedsHighlightLimit\(c\)\)[^]*?text: c,[^]*?return;[^]*?getCachedHighlight/);
  });

  test("one selectable text spans code lines and applies both Shiki style bits", () => {
    const start = markdown.indexOf("// Horizontally scrollable left-aligned");
    const block = markdown.slice(start, markdown.indexOf(".scrollable(ScrollDirection.Horizontal)", start));
    assert.equal(block.match(/\bText\(\)/g)?.length, 1);
    assert.ok(block.includes("Span('\\n')") && block.includes(".copyOption(CopyOptions.LocalDevice)"));
    assert.ok(render.includes("style: Number(tuple[3] ?? 0)"));
    assert.match(block, /& 2\) !== 0 \? FontWeight.Bold/);
    assert.match(block, /& 1\) !== 0 \? FontStyle.Italic/);
  });

  test("quoted long user prompt expands before scrolling and never toggles shut", () => {
    const page = methods(session, ["scrollToQuotedItem", "isStepExpanded", "toggleStepExpanded"], { setTimeout() {} });
    page.noteInteraction = () => {};
    page.transcriptHeaderCount = () => 0;
    page.expandedStepIds = [];
    page.detail = { steps: [{ kind: "user", id: "step", itemId: "item", text: "x".repeat(361) }] };
    page.scrollToQuotedItem("item");
    page.scrollToQuotedItem("item");
    assert.deepEqual([...page.expandedStepIds], ["up-step"]);
    assert.ok(session.includes("expanded: this.isStepExpanded(`up-${entry.item.id}`)"));
    const bubble = read("render/CollapsibleBubbleText.ets");
    assert.match(bubble, /linearGradient[^]*?hitTestBehavior\(HitTestMode.None\)/);
  });

  test("expanded tool scroll keeps its own Scroller, follows only while running and offers back-to-bottom", () => {
    assert.match(session, /struct ExpandedToolsCard\b[^]*?private scroller: Scroller = new Scroller\(\);/);
    assert.match(session, /ExpandedToolsCard\(\{\s*running: entry\.item\.runningToolCount > 0,/);
    assert.doesNotMatch(session, /expandedTools\(entry, new Scroller\(\)\)/);
    assert.match(session, /if \(\s*y < 0 &&[^]*?this\.follow = false;/);
    assert.match(session, /this\.running && !this\.follow && this\.moreBelow\(\)/);
    assert.match(session, /name: 'arrow\.down'[^]*?L\('Back to the Bottom'\)/);
    assert.match(session, /struct ShellCommandText\b/);
    assert.match(session, /tc\.toolKind === 'shell'[^]*?ShellCommandText\(\{[^]*?command: tc\.toolObject/);
    assert.match(session, /if \(this.isObserverOnly\(\)\) \{\s*Button[^]*?name: 'plusminus'[^]*?accessibilityText\(L\('Changes'\)\)[^]*?openSessionChangesSheet\(0\)/);
  });

  test("unresolved inline code loses file color and action without changing explicit links or cached runs", () => {
    const file = { path: "src/a.ts", code: true, line: 9, endLine: null };
    const run = { text: file.path, style: { file, code: true, strong: false, emph: false, strike: false, mark: false, link: null, math: null } };
    const explicit = { ...run, style: { ...run.style, file: { ...file, code: false } } };
    const missing = decoratedRuns([run, explicit], [], "", []);
    assert.equal(missing[0].style.file, null);
    assert.equal(missing[0].style.code, true);
    assert.equal(missing[1].style.file?.path, file.path);
    assert.equal(decoratedRuns([run], [], "", [file.path])[0].style.file?.line, 9);
    assert.ok(markdown.includes("decoratedRuns(runs, this.marks, this.flash, this.resolvedFiles)"));
    assert.ok(session.includes("resolvedFiles: this.detail?.resolvedFiles"));
  });

  test("typing rotates agent names every 2.5 seconds and pauses for a list with both navigation targets", () => {
    assert.doesNotMatch(her, /RunningWaveDotsView/);
    assert.match(her, /Row\(\{ space: 3 \}\)[^]*?Row\(\)\.width\(5\)\.height\(5\)\.borderRadius\(2\.5\)/);
    assert.match(her, /duration: 1900, curve: curves\.cubicBezierCurve\(0\.42, 0, 0\.24, 1\)[^]*?duration: 600/);
    assert.match(her, /busyAgentNames\[this.agentIndex % this.herState.busyAgentIds.length\]/);
    assert.match(her, /!this.listingAgents && this.herState.busyAgentIds.length > 1\) this.agentIndex\+\+;\s*\}, 2500\)/);
    assert.ok(her.includes("clearInterval(this.rotationTimer)") && her.includes(".bindPopup(this.listingAgents"));
    const menu = her.slice(her.indexOf("  agentList()"), her.indexOf("  private previousHer"));
    assert.ok(menu.includes("createRouteEntry('ProgressAgent', id)") && menu.includes("createRouteEntry('Progress')"));
  });

  test("1 of N uses the current approval queue, never a sum across agents", () => {
    const controller = HerController.prototype as unknown as {
      projectPendingApproval(view: unknown): { waiting: number; agentId: string };
    };
    const approval = { call_id: "a", name: "read", args: "{}", summary: "Read" };
    const agent = { id: "worker", status: "running", view: { live: { approvals: [approval, approval] } } };
    const own = controller.projectPendingApproval({ info: {}, live: { approvals: [approval] }, agents: [agent] });
    assert.equal(own.waiting, 1);
    const child = controller.projectPendingApproval({ info: {}, agents: [agent] });
    assert.equal(child.agentId, agent.id);
    assert.equal(child.waiting, 2);
  });

  test("approval count, top senders and plain Reply versus Mark composer rules", () => {
    assert.match(pages, /approval.waiting > 1[^]*?1 of %lld/);
    assert.match(her, /pendingApproval.waiting > 1\) \{\s*Text\(herL\('1 of %lld', this.herState.pendingApproval.waiting\)/);
    assert.ok(her.includes("work.topSenders,"));
    assert.ok(her.includes("AgentLogoView({\n                  agentId: ag.id,"));
    const pane = methods(her, ["canSendComposer"]);
    Object.assign(pane, { herState: {}, composerText: "  ", stagedFiles: [], stagedPhotos: [], stagedQuotes: [{ mark: false }] });
    assert.equal(pane.canSendComposer(), false);
    pane.stagedQuotes.push({ mark: true });
    assert.equal(pane.canSendComposer(), true);
    pane.stagedQuotes = [];
    pane.stagedFiles = [{}];
    assert.equal(pane.canSendComposer(), true);
  });

  test("slow start waits 15 seconds and offline includes seen time and machine diagnostics", () => {
    assert.match(her, /this.slowStart = true; \}, 15000\)[^]*?clearTimeout\(this.startTimer\)[^]*?if \(this.slowStart\)[^]*?taking longer/);
    assert.match(her, /is offline', this.herState.machineName[^]*?Text\(this.herState.statusDetail\)[^]*?createRouteEntry\('NetworkDiagnostics', '', this.herState.machineId\)/);
    assert.ok(read("../../../../sdk/herController.ts").includes('L("Offline · seen %@", formatDateTime(lastSeenSec))'));
  });

  test("storage backup footer, environment unread badge, and source search above eight", () => {
    assert.ok(pages.includes("include it in this computer’s backups"));
    assert.match(pages, /Badge\(\{\s*count: m\.unreadCount,/);
    assert.match(pages, /routineSources.length \+ this.viewData.sessionSources.length \+\s*\(this.viewData.conversationSource === null \? 0 : 1\) > 8/);
    const picker = methods(pages, ["matchingSources"]);
    picker.sourceQuery = "  teST ";
    const sources = [{ name: "abc" }, { name: "Test runner" }];
    assert.deepEqual(picker.matchingSources(sources), sources.slice(1));
    picker.sourceQuery = "";
    assert.deepEqual(picker.matchingSources(sources), sources);
  });

  test("OfficePreview rejects missing arguments before allocating work or accessing argv", () => {
    const office = read("../cpp/office_napi.cpp");
    assert.match(office, /if \(argc < 2\) \{\s*napi_throw_type_error[^;]+;\s*return nullptr;\s*\}\s*auto \*w = new OfficeWork\(\);/);
  });
});

describe("Harmony shell, validation and locale boundaries", () => {
  const read = (rel: string) => fs.readFileSync(path.join(etsRootDir, rel + ".ets"), "utf8");
  const shell = read("pages/Index");
  const drawer = read("views/SidebarView");
  const account = read("views/AccountSettingsAndSheetsView");

  test("changes pill opens a multi-detent native bindSheet with a scrollable list and a large diff", () => {
    const detail = read("views/SessionDetailView");
    assert.match(detail, /Text\(L\('Changes'\)\)[^]*?this\.openSessionChangesSheet\(0\)/);
    assert.match(detail, /createSheetEntry\('SessionChanges'/);
    const fullHeight = shell.slice(shell.indexOf("function isFullHeightSheet")).split("}")[0];
    assert.doesNotMatch(fullHeight, /SessionChanges/);
    const resizable = shell.slice(shell.indexOf("function isResizableDetentSheet")).split("}")[0];
    assert.match(resizable, /SessionChanges/);
    assert.match(shell, /return \[SheetSize\.MEDIUM, SheetSize\.LARGE\]/);
    const changes = read("views/SessionMigrationAndShareSheets").split("export struct SessionChangesSheetView")[1]
      .split("  renderDirGroupSection(")[0];
    assert.doesNotMatch(changes, /PanGesture\(/);
    assert.ok(changes.includes(".height('100%')"));
    const body = changes.split("if (this.isActiveScopeLoading()) {").pop()!;
    assert.ok(body.includes("Text(L('No changes'))"));
    assert.ok((body.match(/\.layoutWeight\(1\)/g)?.length ?? 0) >= 5);
    assert.match(body, /Scroll\(\) \{[^]*?\.flexShrink\(1\)/);
  });

  test("dragging reserves the page and panel, temporary rail preserves the menu width", () => {
    assert.equal(clampMenuWidth(210, 900, false), 240);
    assert.equal(clampMenuWidth(450, 900, false), 400);
    assert.equal(clampMenuWidth(399, 750, false), 350);
    assert.equal(clampMenuWidth(399, 1120, true), 340);
    assert.equal(sidebarFits(721, 240, false), false);
    assert.equal(sidebarFits(722, 322, false), true);
    assert.equal(sidebarFits(1101, 322, true), false);
    assert.equal(sidebarFits(1102, 322, true), true);
    assert.equal(sidebarFits(1101, 322, false), true);
    assert.match(shell, /clampMenuWidth\(this.dragStartWidth \+ event.offsetX/);
    assert.match(shell, /saveMenuWidth\(this.menuWidth\)/);
    assert.match(read("views/SessionDetailView"), /setPanelBeside\(this.sidePanelOpen\)/);
    assert.match(drawer, /if \(AppStore.instance.sidebarFits\(\)\)/);
  });

  test("Starting shows MovingMark only once a world is cached, plain ink before", () => {
    assert.match(
      shell,
      /renderBootLoading\(\) \{\s*Stack\(\{ alignContent: Alignment\.Center \}\) \{\s*\/\/[^\n]*\n\s*if \(this\.world\.loaded\) \{\s*MovingMarkView\(\{ sizeVp: 72/,
    );
  });

  test("drawer end and manual retry share the guarded earlier-task loader", () => {
    assert.match(drawer, /onReachEnd\(\(\) => \{\s*if \(this.world.hasMoreSessions && !this.cachedSections.some.*hiddenCount > 0.*\{\s*this.handleLoadOlderSessions/);
    assert.match(drawer, /eng === null \|\| this.loadingOlder/);
    assert.match(drawer, /Load earlier tasks[\s\S]*?onClick\(\(\) => \{\s*this.handleLoadOlderSessions/);
  });

  test("empty machine sections explain dropping, other sections keep the placeholder", () => {
    assert.match(drawer, /grouping === 'machine'\s*\? L\('No tasks yet · Drop a task here to move it'\)\s*: L\('None right now'\)/);
    assert.ok(drawer.includes("if (item.section?.grouping === 'machine') this.dropRow(item.section, '');"));
    assert.doesNotMatch(drawer, /struct SessionsPane\b/);
  });

  test("normalized environment names cap UTF-8 bytes including astral characters", () => {
    for (const name of ["a".repeat(64), "中".repeat(21) + "a", "😀".repeat(16)]) {
      assert.ok(validEnvironmentName(name));
      assert.ok(!validEnvironmentName(name + "x"));
    }
    assert.ok(!validEnvironmentName(""));
    assert.ok(!validEnvironmentName("a/b"));
    assert.match(read("views/EnvironmentsGrantsAccountView"), /!validEnvironmentName\(n\)/);
  });

  test("bootstrap loads the selected table, privacy follows the original locale", () => {
    const boot = read("model/Bootstrap");
    assert.ok(boot.includes("loadLanguageTables(resMgr, activeLang)"));
    for (const view of [account, read("views/OnboardingView")]) {
      assert.ok(view.includes("openExternalUrl(privacyPolicyUrl())"));
    }
    try {
      const selectLanguage = useLanguage;
      for (const [tag, lang, path] of [["zh-Hant", "en", "zh"], ["zh_TW", "en", "zh"],
        ["zh-CN", "zh-Hans", "zh"], ["de", "de", "en"]] as const) {
        assert.equal(selectLanguage([tag]), lang);
        assert.equal(privacyPolicyUrl(), `https://hermesh.io/${path}/privacy`);
      }
    } finally {
      useLanguage(["en"]);
    }
  });

  test("only successful two-step erase clears preferences and the notice key", () => {
    assert.match(account, /await eng.finishTwoStepErase\(\);[^}]*await AppStore.instance.ownerGone\(false\);\s*AppStore.instance.clearErasedDeviceSettings\(\)/);
    const model = read("model/AppModel");
    const start = model.indexOf("  clearErasedDeviceSettings()");
    const method = model.slice(start, model.indexOf("\n  }", start) + 4);
    const removed: string[] = [];
    const store = runInNewContext(stripTypeScriptTypes("new class {\n" + method + "\n}"), {
      fileIo: { accessSync: () => true, unlinkSync: (name: string) => removed.push(name) },
    });
    Object.assign(store, { el2FilesDir: "/el2", prefsMap: { custom: "x" }, applyAppearanceMode() {}, notify() {} });
    store.clearErasedDeviceSettings();
    assert.deepEqual(Object.keys(store.prefsMap), []);
    assert.deepEqual(removed.sort(), ["/el2/notice-key.bin", "/el2/prefs.json"]);
  });

  test("nearby Linux relay hint obeys connection and dismissal state", () => {
    const src = read("views/ScreenAndSigningOverlays");
    const start = src.indexOf("  private showRelayedNearbyHint()");
    const method = src.slice(start, src.indexOf("\n  }", start) + 4);
    const view = runInNewContext(stripTypeScriptTypes("new class {\n" + method + "\n}"));
    Object.assign(view, { isLinuxTarget: () => true, live: true, endedReason: "", linkPhase: "connected",
      linkPath: "relay", linkNearby: true, relayHintDismissed: false });
    assert.equal(view.showRelayedNearbyHint(), true);
    view.relayHintDismissed = true;
    assert.equal(view.showRelayedNearbyHint(), false);
  });
});

describe("P0 iOS parity batch (P0-1 through P0-15)", () => {
  const readEts = (rel: string) => fs.readFileSync(path.join(etsRootDir, rel + ".ets"), "utf8");
  const readCpp = (rel: string) => fs.readFileSync(path.join(etsRootDir, "../cpp/" + rel), "utf8");

  test("P0-1: unlisted project group members filtered from lists/pickers/grants and min-1-repo editing enabled", async () => {
    const watch = create(WatchResponseSchema, {
      machines: [create(MachineSchema, { machineId: "m1", machineName: "Mac", online: true })],
      projects: [
        create(ProjectSchema, { machineId: "m1", projectId: "listed-app", path: "/w/app", repo: true, unlisted: false }),
        create(ProjectSchema, { machineId: "m1", projectId: "hidden-lib", path: "/w/lib", repo: true, unlisted: true }),
        create(ProjectSchema, {
          machineId: "m1",
          projectId: "mono-group",
          path: "/w",
          repo: false,
          unlisted: false,
          members: [
            create(ProjectGroupMemberSchema, { projectId: "listed-app", offByDefault: false }),
            create(ProjectGroupMemberSchema, { projectId: "hidden-lib", offByDefault: true }),
          ],
        }),
      ],
      clients: [
        create(ClientSchema, {
          clientId: "c1",
          grantId: "g1",
          label: "Bot",
          spec: create(GrantSpecSchema, { machineIds: ["m1"], projectIds: ["*"] }),
        }),
      ],
    });
    const eng = new HermeshEngine({
      async unary() { return new ArrayBuffer(0); },
      openStream(_m, _b, onFrame) {
        const bytes = toBinary(WatchResponseSchema, watch);
        onFrame(bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer);
        return 1;
      },
      closeStream() {},
    });
    eng.startWatching(() => {}, () => {});
    try {
      const snap = eng.snapshot();
      assert.equal(snap.projects.find((p) => p.projectId === "hidden-lib")?.unlisted, true);
      assert.equal(snap.projects.find((p) => p.projectId === "listed-app")?.unlisted, false);
      assert.deepEqual(
        listedProjects(snap.projects).map((p) => p.projectId),
        ["listed-app", "mono-group"],
      );
      const scope = eng.getGrantScopeEditor("g1");
      assert.deepEqual(
        scope.projectKeys,
        ["m1/listed-app", "m1/mono-group"],
        "grant scope excludes unlisted project-group member",
      );
      const cat = await eng.getComposerCatalog("m1", "hidden-lib", false);
      assert.notEqual(cat.projectId, "hidden-lib", "unlisted project is not picked as standalone session target");
      assert.equal(cat.projectId, SCRATCH_PROJECT);
    } finally {
      eng.stop();
    }

    const envView = readEts("views/EnvironmentsGrantsAccountView");
    const acctView = readEts("views/AccountSettingsAndSheetsView");
    const hubView = readEts("views/NewSessionView");
    const overlayView = readEts("views/ScreenAndSigningOverlays");
    const onboardView = readEts("views/OnboardingView");
    assert.ok(!envView.includes("take it out of the group first."), "removed obsolete blocking group-member toast");
    assert.ok(envView.includes("A group keeps at least one repository."));
    assert.ok(envView.includes("The directory itself isn’t deleted."));
    assert.ok(envView.includes("canRemoveMemberFromGroup"));
    assert.ok(acctView.includes("unlistedMatchForChosenPath"));
    assert.ok(hubView.includes("!p.unlisted"));
    assert.ok(overlayView.includes("listedProjectsCount"));
    assert.ok(onboardView.includes("firstListedProject"));
  });

  test("P0-2: real git branches via ListFolders, fromRemote written to proto, dirty/inWorktrees protection", async () => {
    const calls: Array<{ method: string; bytes: Uint8Array }> = [];
    const watch = create(WatchResponseSchema, {
      machines: [create(MachineSchema, { machineId: "m1", machineName: "Mac", online: true })],
      projects: [
        create(ProjectSchema, { machineId: "m1", projectId: "api", path: "/w/api", repo: true, defaultBaseRef: "main" }),
        create(ProjectSchema, { machineId: "m1", projectId: "web", path: "/w/web", repo: true, defaultBaseRef: "main", unlisted: true }),
        create(ProjectSchema, {
          machineId: "m1",
          projectId: "stack",
          path: "/w",
          members: [
            create(ProjectGroupMemberSchema, { projectId: "api", offByDefault: false }),
            create(ProjectGroupMemberSchema, { projectId: "web", offByDefault: false }),
          ],
        }),
      ],
    });
    const eng = new HermeshEngine({
      async unary(method, reqBytes) {
        const u8 = new Uint8Array(reqBytes);
        calls.push({ method, bytes: u8 });
        if (method === "ListMachineFolders") {
          const b = toBinary(
            ListFoldersResponseSchema,
            create(ListFoldersResponseSchema, {
              path: "/w/api",
              fullPath: "/w/api",
              repo: true,
              branch: "feat/live",
              defaultBranch: "main",
              branches: ["main", "feat/live", "release", "hermesh/s_123"],
              worktreeBranches: ["release"],
              dirty: true,
            }),
          );
          return b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength) as ArrayBuffer;
        }
        if (method.endsWith("StartSession")) {
          const b = toBinary(
            StartSessionResponseSchema,
            create(StartSessionResponseSchema, {
              session: create(SessionSchema, { sessionId: "s_new", machineId: "m1", projectId: "api" }),
            }),
          );
          return b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength) as ArrayBuffer;
        }
        return new ArrayBuffer(0);
      },
      openStream(_m, _b, onFrame) {
        const bytes = toBinary(WatchResponseSchema, watch);
        onFrame(bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer);
        return 1;
      },
      closeStream() {},
    });
    eng.startWatching(() => {}, () => {});
    try {
      const br = await eng.loadProjectBranches("m1", "api");
      assert.ok(br !== null);
      assert.equal(br.current, "feat/live");
      assert.equal(br.defaultBranch, "main");
      assert.equal(br.dirty, true);
      assert.deepEqual(br.inWorktrees, ["release"]);

      const formatted = formatSingleProjectBranches(br, "");
      assert.deepEqual(
        formatted.map((x) => x.name),
        ["feat/live", "main", "release"],
        "current first, default second, hermesh/ excluded",
      );
      assert.equal(formatted[0].isCurrent, true);
      assert.equal(formatted[1].isDefault, true);
      assert.equal(formatted[2].inWorktree, true);

      const gbr = await eng.loadGroupBranches("m1", "stack", ["api", "web"]);
      assert.ok(gbr.some((b) => b.name === "feat/live" && b.memberProjectIds.length === 2));

      const wtWs = resolveNewSessionWorkspace({
        worktree: true,
        base: "main",
        pendingCheckoutBranch: "release",
        fromRemote: true,
        branches: br,
        switchLocked: true,
      });
      assert.deepEqual(wtWs, { mode: "worktree", baseRef: "main", branch: "", fromRemote: true });

      const lockedInPlace = resolveNewSessionWorkspace({
        worktree: false,
        base: "main",
        pendingCheckoutBranch: "release",
        fromRemote: true,
        branches: br,
        switchLocked: false,
      });
      assert.equal(lockedInPlace.branch, "", "inWorktrees branch blocked for in-place checkout");

      await eng.startRichSession({
        machineId: "m1",
        projectId: "api",
        providerId: "claude",
        modelSlug: "sonnet",
        useWorktree: true,
        baseRef: "main",
        fromRemote: true,
        prompt: "hi",
      });
      const startCall = calls.find((c) => c.method.endsWith("StartSession"))!;
      const decodedStart = fromBinary(StartSessionRequestSchema, startCall.bytes);
      assert.equal(decodedStart.workspace?.baseRef, "main", "raw branch name without origin/ prefix");
      assert.equal(decodedStart.workspace?.fromRemote, true, "fromRemote written into WorkspaceStrategy proto");
    } finally {
      eng.stop();
    }
  });

  test("P0-3: queue operations preserve attachments, deduplicate on merge/steer, and requeue with intent=queue", async () => {
    const a1 = { blobSha256: "sha1", name: "a.png", mimeType: "image/png", sizeBytes: 100 };
    const a2 = { blobSha256: "sha2", name: "b.pdf", mimeType: "application/pdf", sizeBytes: 200 };
    const combined = combineQueuedRunsPayload([
      { text: " first ", attachments: [a1] },
      { text: "", attachments: [a1, a2] },
      { text: "second", attachments: [] },
    ]);
    assert.equal(combined.text, "first\nsecond");
    assert.deepEqual(combined.attachments.map((a) => a.blobSha256), ["sha1", "sha2"]);

    const sentManage: ReturnType<typeof fromBinary<typeof ManageQueueRequestSchema>>[] = [];
    const sentDispatch: ReturnType<typeof fromBinary<typeof DispatchMessageRequestSchema>>[] = [];
    const eng = new HermeshEngine({
      async unary(method, reqBytes) {
        const u8 = new Uint8Array(reqBytes);
        if (method.endsWith("ManageQueue")) {
          sentManage.push(fromBinary(ManageQueueRequestSchema, u8));
          const b = toBinary(ManageQueueResponseSchema, create(ManageQueueResponseSchema, {}));
          return b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength) as ArrayBuffer;
        }
        if (method.endsWith("DispatchMessage")) {
          sentDispatch.push(fromBinary(DispatchMessageRequestSchema, u8));
          const b = toBinary(DispatchMessageResponseSchema, create(DispatchMessageResponseSchema, {}));
          return b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength) as ArrayBuffer;
        }
        return new ArrayBuffer(0);
      },
      openStream() { return 1; },
      closeStream() {},
    });

    await eng.manageSessionQueue("m1", "s1", "EDIT", "r1", "", combined.text, combined.attachments);
    assert.equal(sentManage.length, 1);
    assert.deepEqual(sentManage[0].attachments.map((a) => a.blobSha256), ["sha1", "sha2"]);

    await eng.sendRichMessage("m1", "s1", "", [a2], [], "code", "auto", undefined, "queue");
    assert.equal(sentDispatch.length, 1);
    assert.equal(sentDispatch[0].intent, DispatchIntent.QUEUE);
    assert.deepEqual(sentDispatch[0].attachments.map((a) => a.blobSha256), ["sha2"]);

    const detail = readEts("views/SessionDetailView");
    assert.ok(detail.includes("combineQueuedRunsPayload(runs)"));
    assert.ok(detail.includes("allQueuedRunsOwnedByOwner(this.detail.queuedRuns)"));
    assert.ok(detail.includes("savedText.trim().length > 0 || savedAtts.length > 0"));
    assert.ok(detail.includes("this.editingQueueText.trim().length > 0 || qr.attachments.length > 0"));
    assert.ok(detail.includes("savedModel, 'queue'"));
  });

  test("P0-4: dynamic multi-tab SessionSidePanel, collapsible tree, embedded Changes, and narrow-to-wide absorption", () => {
    let state = openSidePanelTab([], buildSidePanelTab({ kind: "file", path: "src/app.ts", line: 12, endLine: 18 }));
    state = openSidePanelTab(state.tabs, buildSidePanelTab({ kind: "file", path: "docs/index.html" }));
    state = openSidePanelTab(
      state.tabs,
      buildSidePanelTab({
        kind: "attachment",
        attachment: { blobSha256: "abc", name: "spec.pdf", mimeType: "application/pdf", sizeBytes: 512 },
      }),
    );
    assert.equal(state.tabs.length, 3);
    assert.equal(state.activeTabId, "att:abc");

    // Re-opening existing file deduplicates and updates line metadata.
    state = openSidePanelTab(state.tabs, buildSidePanelTab({ kind: "file", path: "src/app.ts", line: 42, endLine: 45 }));
    assert.equal(state.tabs.length, 3);
    assert.equal(state.activeTabId, "file:src/app.ts");
    assert.equal(state.tabs[0].line, 42);

    const closed = closeSidePanelTab(state.tabs, state.activeTabId, "file:src/app.ts");
    assert.equal(closed.tabs.length, 2);
    assert.equal(closed.panelOpen, true);
    assert.equal(closed.activeTabId, "file:docs/index.html");

    const detail = readEts("views/SessionDetailView");
    const changes = readEts("views/SessionMigrationAndShareSheets");
    const appModel = readEts("model/AppModel");
    assert.ok(detail.includes("sidePanelTabs: Array<SidePanelTabDto>"));
    assert.ok(detail.includes("renderSideFilesPanel(inDrawer: boolean = false)"));
    assert.ok(!detail.includes("Text(L('No projects yet'))"), "side files panel no longer displays 'No projects yet'");
    assert.ok(detail.includes("Text(L('No files yet'))"));
    assert.ok(detail.includes("absorbSidePanelRoute(this.route)"));
    assert.ok(appModel.includes("consumePendingSidePanelRoute"));
    assert.ok(changes.includes("@Prop embedded: boolean = false"));
    assert.ok(changes.includes("if (!this.embedded)"));
    assert.ok(changes.includes("if (this.embedded) return;"));
  });

  test("P0-5: /btw & /side open wide side panel via openSide() and askAside syncs quotes reactively", () => {
    const detail = readEts("views/SessionDetailView");
    const side = readEts("views/SideChatPanel");
    assert.match(detail, /if \(this\.composerText\.trim\(\) === text\) \{[\s\S]*?this\.openSide\(\);/);
    assert.match(detail, /private askAside\([\s\S]*?if \(this\.sideInfo\?\.archived \|\| !this\.openSide\(\)\) return;[\s\S]*?this\.sideQuoteVersion \+= 1;/);
    assert.ok(side.includes("@Prop @Watch('onQuoteSync') quoteVersion: number = 0"));
    assert.ok(side.includes("requestFocus('side-input')"));
  });

  test("P0-6: HerFilesPageView Load More merges previous pages instead of wiping newer files", async () => {
    const { HarmonyClient } = await import("./localApi.ts");
    const makeListRes = (seq: number, name: string, nextCursor?: number) => ({
      files: [
        {
          path: `/${name}`,
          name,
          kind: "document",
          versions: [{ seq, call_id: `c${seq}`, session_id: "s1", sent_at: "2026-12-29T10:00:00Z", size: 12 }],
        },
      ],
      seen: 0,
      ...(nextCursor !== undefined ? { next: nextCursor } : {}),
    });
    const encodeHerResp = (obj: unknown) => {
      const b = toBinary(
        HerProtoCallResponseSchema,
        create(HerProtoCallResponseSchema, {
          response: create(HerProtoResponseSchema, {
            result: new TextEncoder().encode(JSON.stringify(obj)),
          }),
        }),
      );
      return b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength) as ArrayBuffer;
    };

    const client = new HarmonyClient({
      async unary(_method, reqBytes) {
        const req = fromBinary(HerCallRequestSchema, reqBytes);
        const methodName = req.call?.request?.method ?? "";
        const params = req.call?.request?.params?.length
          ? (JSON.parse(new TextDecoder().decode(req.call.request.params)) as Record<string, unknown>)
          : {};
        if (methodName === "deliveries/list") {
          const payload = params.before === 10
            ? makeListRes(5, "older.md")
            : makeListRes(20, "newer.md", 10);
          return encodeHerResp(payload);
        }
        return encodeHerResp({});
      },
      openStream() { return 1; },
      closeStream() {},
    });
    const controller = new HerController(client);
    (controller as unknown as {
      selectedMachineId: string;
      machines: unknown[];
      botsList: unknown[];
    }).selectedMachineId = "m1";
    (controller as unknown as { machines: unknown[] }).machines = [
      create(MachineSchema, { machineId: "m1", machineName: "Mac", online: true }),
    ];
    (controller as unknown as { botsList: unknown[] }).botsList = [{ id: "b1", name: "Her", default: true }];

    const page1 = await controller.loadDeliverables("", "all");
    assert.deepEqual(
      page1.groups.flatMap((g) => g.files.map((f) => f.name)),
      ["newer.md"],
    );
    assert.equal(page1.nextCursor, 10);

    const page2 = await controller.loadDeliverables("", "all", undefined, 10);
    assert.deepEqual(
      page2.groups.flatMap((g) => g.files.map((f) => f.name)),
      ["newer.md", "older.md"],
      "Load More preserves previously loaded newer files",
    );
    assert.ok(readEts("views/HerSubPagesView").includes("const seq = ++this.filesReqSeq;"));
  });

  test("P0-7: Her deliverables and chat attachments open snapshots/versions instead of hijacking into live editors", () => {
    const subPages = readEts("views/HerSubPagesView");
    const herView = readEts("views/HerAndOfficeView");
    const openModalIdx = subPages.indexOf("private async openDeliverableModal(");
    const openModalSlice = subPages.slice(openModalIdx, openModalIdx + 2400);
    assert.ok(!openModalSlice.includes("this.openOfficeOrWorkbookForDeliverable(item, verIdx);"));
    assert.ok(openModalSlice.includes("previewKind === 'system' || previewKind === 'office' || previewKind === 'workbook'"));

    const dlIdx = herView.indexOf("private async downloadAndPreviewFile(");
    const dlSlice = herView.slice(dlIdx, dlIdx + 700);
    assert.ok(!dlSlice.includes("this.openLiveOfficeSheet(file);"));
    assert.ok(!dlSlice.includes("this.openLiveWorkbookSheet(file);"));
    assert.ok(herView.includes("previewKind === 'system' || previewKind === 'office' || previewKind === 'workbook'"));
    assert.ok(herView.includes("herL('View current document')"));
    assert.ok(herView.includes("herL('Open current workbook')"));
  });

  test("P0-8: task_failed and task_interrupted extract returned_input text and reply quotes into composer", () => {
    const replyBlock =
      '<resource uri="her-reply:c1">\nReplying to this earlier message of yours, quoted in part:\n> the hotel\n</resource>';
    const failedEv = {
      type: "task_failed" as const,
      seq: 42,
      ts: 1,
      task_id: "t1",
      error: { kind: "network", message: "offline", retryable: true },
      usage: { per_model: {} },
      returned_input: [
        { ts: 1, content: [{ type: "text" as const, text: "is it far?" }, { type: "text" as const, text: replyBlock }] },
        { ts: 2, content: [{ type: "text" as const, text: "second queued msg" }] },
      ],
    };
    const ret = extractHerReturnedInput(failedEv);
    assert.ok(ret !== null);
    assert.equal(ret.seq, 42);
    assert.deepEqual(ret.texts, ["is it far?", "second queued msg"]);
    assert.equal(ret.quotes.length, 1);
    assert.equal(ret.quotes[0].ref, "c1");
    assert.equal(ret.quotes[0].text, "the hotel");
    assert.equal(ret.quotes[0].partial, true);

    assert.equal(
      extractHerReturnedInput({
        type: "task_completed",
        seq: 43,
        ts: 2,
        task_id: "t1",
        usage: { per_model: {} },
      } as never),
      null,
    );
    assert.ok(readEts("views/HerAndOfficeView").includes("eng.her.consumeReturnedInput()"));
  });

  test("P0-9: HerOfficeSheetView keeps Sync/Export visible on offline draft render failure and gates Review on openedStateJson", () => {
    const officeView = readEts("views/HerOfficeAndWorkbookView");
    assert.match(
      officeView,
      /this\.currentPixelMap !== null \|\| \(this\.hasPendingUpdate && this\.openedStateJson\.length > 0\)/,
    );
    assert.match(
      officeView,
      /if \(this\.openedStateJson\.length > 0 && this\.currentPixelMap !== null\) \{[\s\S]*?Text\(L\('Review'\)\)/,
    );
  });

  test("P0-10: SetHerCommandConnector binds adminCommand expectation, MCP OAuth cancels cleanly, busy locks form, unknown card prompts update", async () => {
    let seenExpected: unknown = null;
    const { HarmonyClient } = await import("./localApi.ts");
    const client = new HarmonyClient({
      async unary(method) {
        if (method === "SetHerCommandConnector") {
          seenExpected = client.expectedSigning;
          const b = toBinary(SetHerCommandConnectorResponseSchema, create(SetHerCommandConnectorResponseSchema, {}));
          return b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength) as ArrayBuffer;
        }
        return new ArrayBuffer(0);
      },
      openStream() { return 1; },
      closeStream() {},
    });
    await client.setHerCommandConnector({ machineId: "m1" }, false);
    assert.equal(seenExpected, undefined);
    await client.setHerCommandConnector({ machineId: "m1" }, true);
    assert.deepEqual(seenExpected, { types: ["hermesh.identity.v1.AdminCommand"] });

    // MCP OAuth cancellation sends mcp/login_cancel and records cancellation for the poll loop.
    const canceledMethods: Array<{ method: string; params: Record<string, unknown> }> = [];
    const cancelClient = new HarmonyClient({
      async unary(_method, reqBytes) {
        const req = fromBinary(HerCallRequestSchema, reqBytes);
        const methodName = req.call?.request?.method ?? "";
        const params = req.call?.request?.params?.length
          ? (JSON.parse(new TextDecoder().decode(req.call.request.params)) as Record<string, unknown>)
          : {};
        canceledMethods.push({ method: methodName, params });
        const b = toBinary(
          HerProtoCallResponseSchema,
          create(HerProtoCallResponseSchema, {
            response: create(HerProtoResponseSchema, { result: new TextEncoder().encode("{}") }),
          }),
        );
        return b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength) as ArrayBuffer;
      },
      openStream() { return 1; },
      closeStream() {},
    });
    const hc = new HerController(cancelClient);
    (hc as unknown as { selectedMachineId: string }).selectedMachineId = "m1";
    hc.cancelProviderOAuth("mcp:github");
    await new Promise((r) => setTimeout(r, 10));
    assert.equal(canceledMethods.some((c) => c.method === "mcp/login_cancel" && c.params.name === "github"), true);

    const herView = readEts("views/HerAndOfficeView");
    assert.ok(herView.includes("@Prop @Watch('onCardChanged') card: HerSecureCardDto"));
    assert.ok(herView.includes("this.card.phase === 'busy'"));
    assert.ok(herView.includes("Update Hermesh to answer this request"));
  });

  test("P0-11: HerBrowser quotes browser.sites keys, writes null for ask, and clears legacyBackend", () => {
    assert.equal(browserSiteKey("https://example.com:8443"), 'browser.sites."https://example.com:8443"');
    assert.equal(browserSiteKey("*"), 'browser.sites."*"');
    assert.deepEqual(browserAllSitesEdits("ask"), [{ keyPath: 'browser.sites."*"', value: null }]);
    assert.deepEqual(browserAllSitesEdits("navigate"), [{ keyPath: 'browser.sites."*"', value: "navigate" }]);
    assert.deepEqual(browserSiteEdits("https://a.com", "act"), [{ keyPath: 'browser.sites."https://a.com"', value: "act" }]);
    assert.deepEqual(browserSiteEdits("https://a.com", null), [{ keyPath: 'browser.sites."https://a.com"', value: null }]);
    assert.deepEqual(browserExtensionEdits(true, true), [
      { keyPath: "browser.extension", value: true },
      { keyPath: "browser.backend", value: null },
    ]);
    assert.deepEqual(browserExtensionEdits(false, false), [{ keyPath: "browser.extension", value: false }]);

    const subPages = readEts("views/HerSubPagesView");
    assert.ok(!subPages.includes("`browser.sites.${"));
    assert.ok(!subPages.includes("'browser.sites.*'"));
    assert.ok(subPages.includes("browserExtensionEdits("));
    assert.ok(subPages.includes("browserAllSitesEdits("));
    assert.ok(subPages.includes("browserSiteEdits("));
  });

  test("P0-12: HerChannels skips places & claim_code during unclaimed polling and fetches claim_code via dedicated method", async () => {
    const { HarmonyClient } = await import("./localApi.ts");
    const called: string[] = [];
    const encodeHerResp = (obj: unknown) => {
      const b = toBinary(
        HerProtoCallResponseSchema,
        create(HerProtoCallResponseSchema, {
          response: create(HerProtoResponseSchema, {
            result: new TextEncoder().encode(JSON.stringify(obj)),
          }),
        }),
      );
      return b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength) as ArrayBuffer;
    };
    const chClient = new HarmonyClient({
      async unary(_method, reqBytes) {
        const req = fromBinary(HerCallRequestSchema, reqBytes);
        const methodName = req.call?.request?.method ?? "";
        called.push(methodName);
        if (methodName === "channels/list") {
          return encodeHerResp({
            accounts: [
              { id: "acc-unclaimed", kind: "feishu", name: "Bot", claimed: false, status: { state: "connected" } },
              { id: "acc-claimed", kind: "feishu", name: "Bot2", claimed: true, status: { state: "connected" } },
            ],
          });
        }
        if (methodName === "channels/claim_code") {
          return encodeHerResp({ code: "123456" });
        }
        return encodeHerResp({ places: [] });
      },
      openStream() { return 1; },
      closeStream() {},
    });
    const hc = new HerController(chClient);
    (hc as unknown as { selectedMachineId: string }).selectedMachineId = "m1";

    const unclaimed = await hc.loadChannelAccount("acc-unclaimed");
    assert.equal(unclaimed.account?.claimed, false);
    assert.deepEqual(called, ["channels/list"], "unclaimed account must not request channels/places or channels/claim_code");

    const code = await hc.fetchChannelClaimCode("acc-unclaimed");
    assert.equal(code, "123456");

    called.length = 0;
    const claimed = await hc.loadChannelAccount("acc-claimed");
    assert.equal(claimed.account?.claimed, true);
    assert.deepEqual(called, ["channels/list", "channels/places"]);

    const subPages = readEts("views/HerSubPagesView");
    assert.ok(subPages.includes("ensureClaimCodeOnce"));
    assert.ok(subPages.includes("fetchChannelClaimCode"));
  });

  test("P0-13: HerLiveBrowserView serializes input, surfaces Connection lost, and flushes pendingInput before Done", () => {
    const subPages = readEts("views/HerSubPagesView");
    assert.ok(subPages.includes("private pendingInput: Promise<void> = Promise.resolve();"));
    assert.ok(subPages.includes("await this.pendingInput;"));
    assert.match(subPages, /await eng\.her\.sendLiveBrowserInput\(evt\);[\s\S]*?this\.errorText = herL\('Connection lost'\)/);
  });

  test("P0-14: screen_napi.cpp separates externalClosed from loop exit, uses non-blocking write queue, and passes C++ test", () => {
    const cpp = readCpp("screen_napi.cpp");
    assert.ok(cpp.includes('#include "screen_transport.h"'));
    assert.ok(cpp.includes("decideScreenExitStatus(s->externalClosed.load(), fallbackSent, failReason)"));
    assert.ok(cpp.includes("ScreenWriterThread"));
    assert.ok(cpp.includes("writeQueue.enqueue("));

    const testSrc = path.join(etsRootDir, "../../../../tests/screen_transport_test.cpp");
    const bin = path.join(os.tmpdir(), `screen_transport_test_${process.pid}`);
    try {
      execFileSync("c++", ["-std=c++17", "-pthread", testSrc, "-o", bin], { stdio: "pipe" });
      execFileSync(bin, [], { stdio: "pipe" });
    } finally {
      fs.rmSync(bin, { force: true });
    }
  });

  test("P0-15: AppModel.onMemoryLevel does not silently clear signingQueue", () => {
    const appModel = readEts("model/AppModel");
    const idx = appModel.indexOf("onMemoryLevel(level: number): void");
    assert.ok(idx > 0);
    const body = appModel.slice(idx, appModel.indexOf("\n  }", idx) + 4);
    assert.ok(!body.includes("this.signingQueue = []"), "onMemoryLevel must not clear signingQueue without rejecting");
    assert.ok(body.includes("trimRenderMemory()"));
  });
});

describe("P1 core experience and performance", () => {
  const source = (file: string) => fs.readFileSync(path.join(etsRootDir, file + ".ets"), "utf8");
  const her = source("views/HerAndOfficeView");
  const detail = source("views/SessionDetailView");
  const hub = source("views/NewSessionView");

  test("P1-43: virtual Her list and transcript keep identity while Markdown observes replaced items", () => {
    assert.match(her, /@State @Watch\('onHerStateChanged'\) herState/);
    assert.match(her, /her\.subscribe[^]*?this\.chatSource\.sync\(state.rows\)/);
    assert.match(her, /LazyForEach\(this.chatSource[^]*?entry.item.key[^]*?entry.version/);
    assert.match(detail, /\.key\(\(step: RichTranscriptStepDto\) => step.id\)/);
    for (const view of [her, detail]) {
      assert.match(view, /MarkdownView\(\{\s*markdown: entry.item.text,/);
      assert.match(view, /GripHoldManager.instance.subscribe/);
      assert.doesNotMatch(view, /\$\{(?:row|step)\.text\.length\}/);
    }
  });

  test("Her follows the new footer after layout unless the reader scrolled away", () => {
    const pane = methods(her, ["scheduleScrollToEnd", "alignChatToEnd"], { ScrollAlign: { END: "end" } });
    const indices: number[] = [];
    let idle = () => {};
    Object.assign(pane, {
      alive: true, followEnd: true, chatViewportHeight: 400, herState: { rows: [] },
      chatScroller: { scrollToIndex: (index: number) => indices.push(index) },
      getUIContext: () => ({ postFrameCallback: (cb: { onIdle: () => void }) => { idle = cb.onIdle; } }),
    });
    pane.scheduleScrollToEnd();
    pane.herState = { rows: [{ kind: "user" }, { kind: "bot" }] };
    assert.deepEqual(indices, []);
    idle();
    assert.deepEqual(indices, [3]);
    pane.scheduleScrollToEnd();
    pane.followEnd = false;
    idle();
    assert.deepEqual(indices, [3]);
  });

  test("P1-43: prepending history restores the same message and intra-row offset including the List header", () => {
    const pane = methods(her, ["restoreChatAnchor"], {
      setTimeout: (fn: () => void) => fn(),
      ScrollAlign: { START: "start" },
      LengthMetrics: { vp: (y: number) => y },
    });
    const calls: unknown[][] = [];
    pane.alive = true;
    pane.followEnd = false;
    pane.herState = { rows: ["a", "b", "anchor"].map((key) => ({ key })) };
    pane.chatScroller = { scrollToIndex: (...args: unknown[]) => calls.push(args) };
    pane.restoreChatAnchor("anchor", -42);
    pane.followEnd = true;
    pane.restoreChatAnchor("anchor", -10);
    assert.deepEqual(JSON.parse(JSON.stringify(calls)), [[3, false, "start", { extraOffset: 42 }]]);
  });

  test("P1-27: timeline gaps use adjacent timestamps and include outbox messages", () => {
    const engine = HermeshEngine.createLive({
      async unary() { return new ArrayBuffer(0); }, openStream() { return 1; }, closeStream() {},
    });
    try {
      const ctrl = engine.her as unknown as {
        projectConversationRows(items: unknown[], view: null, bot: string, name: string): { timeText: string }[];
        sendingList: unknown[];
      };
      const start = Date.now();
      const bot = (minute: number) => ({ kind: "bot", key: String(minute), text: "hi", ts: start + minute * 60000 });
      ctrl.sendingList = [{ id: "out", ts: start + 71 * 60000, text: "ok", files: [], images: [], replies: [] }];
      const rows = ctrl.projectConversationRows([bot(0), bot(20), bot(40), bot(70)], null, "b", "Box");
      assert.deepEqual(rows.map((r) => Boolean(r.timeText)), [true, false, false, true, false]);
      const pane = methods(her, ["rowSide", "rowTopMargin"]);
      pane.herState = { rows };
      assert.equal(pane.rowTopMargin(1), 6);
      assert.equal(pane.rowTopMargin(3), 18);
      assert.equal(pane.rowTopMargin(4), 18);
    } finally {
      engine.stop();
    }
  });

  test("P1-33: keep selection for the same call only, including across dismissal", async () => {
    const body = her.split("private onHerStateChanged(): void {")[1]!.split("this.playConversationFeedback")[0]!;
    const pane = runInNewContext(`new class { change() { ${body} } }`);
    for (const scope of ["always", "fullAccess"]) {
      pane.approvalScope = scope;
      pane.previousHer = pane.herState = { pendingApproval: { callId: "A" } };
      pane.change();
      assert.equal(pane.approvalScope, scope);
      pane.herState = { pendingApproval: { callId: "B" } };
      pane.change();
      assert.equal(pane.approvalScope, "once");
      pane.approvalScope = scope;
      pane.herState = { pendingApproval: null };
      pane.change();
      assert.equal(pane.approvalScope, "once");
    }
    const controller = Object.create(HerController.prototype) as HerController;
    Object.assign(controller, { liveView: { live: { approvals: [{ call_id: "B" }] } } });
    assert.equal(await controller.decideApproval("fullAccess", "A"), false);
  });

  test("P1-33: offline buttons and inline approval use the current call", () => {
    assert.match(source("views/HerSubPagesView"), /this.scopeCallId !== this.approval.callId/);
    assert.match(her, /this.approvalSubmitting \|\| !this.isHerConvOnline\(\)\) return/);
  });

  test("P1-34: run detail totals all models and caches without counting reasoning twice", async () => {
    const engine = HermeshEngine.createLive({
      async unary() { return new ArrayBuffer(0); }, openStream() { return 1; }, closeStream() {},
    });
    try {
      const usage = { input: 2, output: 7, reasoning: 3, cache_read: 5, cache_write: 1, cost: { currency: "USD", total: 0 } };
      const run = { id: "run", scheduled: new Date().toISOString(), usage: { per_model: { a: usage, b: usage } } };
      Object.assign(engine.her, { botsList: [{ id: "bot" }], callEnvOrAlone: async () => ({ run }) });
      const result = await engine.her.loadRoutineRunDetail("routine", "run");
      assert.equal(result.tokensCount, 30);
      assert.ok(result.tokensLabel);
    } finally {
      engine.stop();
    }
  });

  test("P1-32: Office archive invalidates on lockfile, manifest or mobile source change", () => {
    const script = fs.readFileSync(path.join(appDir, "scripts/build-core.sh"), "utf8");
    const check = script.slice(script.indexOf("office_lib="), script.indexOf('  echo "› building her-office-mobile'));
    const root = fs.mkdtempSync(path.join(os.tmpdir(), "office-cache-"));
    try {
      const inputs = ["her/Cargo.toml", "her/Cargo.lock", "her/crates/her-office-mobile/src/lib.rs"];
      fs.mkdirSync(path.dirname(path.join(root, inputs[2]!)), { recursive: true });
      for (const file of [...inputs, "libher_office_mobile.a"]) fs.writeFileSync(path.join(root, file), "");
      const stale = () => execFileSync("bash", ["-ec", check + "echo rebuild; else echo reuse; fi"], {
        env: { ...process.env, REPO_ROOT: root, CORE_OUT: root, FORCE: "" }, encoding: "utf8",
      }).trim();
      for (const file of inputs) {
        assert.equal(stale(), "reuse");
        fs.utimesSync(path.join(root, file), 1, Date.now() / 1000 + 10);
        assert.equal(stale(), "rebuild");
        fs.utimesSync(path.join(root, file), 1, 1);
      }
    } finally {
      fs.rmSync(root, { recursive: true, force: true });
    }
  });

  test("P1-17: documents and media use staged system previews on both routes", () => {
    for (const path of ["a.pdf", "a.DOCX", "a.xlsx", "a.ppt", "a.mp3", "a.mov"]) assert.ok(usesSystemPreview(path, ""));
    assert.ok(usesSystemPreview("blob", "application/pdf"));
    assert.equal(usesSystemPreview("a.md", "text/markdown"), false);
    assert.equal(detail.match(/AppStore.instance.previewBytes\(/g)?.length, 2);
    assert.match(source("model/AppModel"), /this.openLocalFileWithSystemPreview\(path, name, mimeType\)/);
  });

  test("P1-12: shared image gestures, PDF export and cumulative Mermaid pinch", () => {
    const markdown = source("render/MarkdownView");
    for (const page of [markdown, detail, hub]) assert.match(page, /ImageLightbox\(\{/);
    const viewer = source("render/ImageLightbox");
    for (const action of ["TapGesture({ count: 2 })", "PinchGesture()", "PanGesture()", "saveImageToPhotos", "shareBytes", "copyTextToClipboard", "L('Retry')"]) {
      assert.ok(viewer.includes(action));
    }
    const files = ["a.jpg", "doc.pdf", "b.jpg"].map((name) => ({ name, blobSha256: name }));
    for (const page of [detail, hub]) {
      const state = methods(page, ["showImages"], { isRasterImagePathOrMime: (name: string) => name.endsWith(".jpg") });
      state.findPreviewUriForAttachment = (item: { name: string }) => item.name.endsWith(".jpg") ? item.name : "";
      state.showImages(files, files[2]);
      assert.equal(state.galleryOpen, true);
      assert.equal(state.galleryIndex, 1);
      assert.deepEqual(state.galleryItems.map((item: { path: string }) => item.path), ["a.jpg", "b.jpg"]);
    }
    assert.match(detail, /showImages\(attachments, att\)/);
    assert.match(hub, /showImages\(this.attachments, att\)/);
    assert.match(markdown, /this.pinchBase = this.zoomScale[\s\S]*this.pinchBase \* ev.scale/);
    assert.match(markdown, /shareBytes\('diagram.pdf'/);
    assert.match(source("render/RenderEngines"), /page.getAreaPixelMap\(/);
  });

  test("P1-14: escaping parity, inline double dollars, escaped closers, blank paragraphs and length limit", () => {
    assert.equal(liftMath(String.raw`$x%+y\%+z\\%$`).spans[0]?.tex, String.raw`x\%+y\%+z\\\%`);
    assert.equal(liftMath("before $$x$$ after").spans[0]?.display, false);
    assert.equal(liftMath("  $$x$$  \n").spans[0]?.display, true);
    assert.equal(liftMath(String.raw`\[x\\]y\]`).spans[0]?.tex, String.raw`x\\]y`);
    assert.equal(liftMath("\\[x\n \ny\\]").spans.length, 0);
    assert.equal(liftMath("$" + "x".repeat(5000) + "$").spans.length, 1);
    assert.equal(liftMath("$" + "x".repeat(5001) + "$").spans.length, 0);
  });

  test("P1-22: drawer reports visible session rows, excluding headers and clearing on exit", () => {
    const drawer = source("views/SidebarView");
    assert.match(drawer, /onScrollIndex\([\s\S]*?this.reportVisibleSessions\(\)/);
    const reports: string[][] = [];
    const page = methods(drawer, ["reportVisibleSessions"], {
      AppStore: { instance: { getEngine: () => ({ setVisibleSessions: (ids: string[]) => reports.push([...ids]) }) } },
    });
    const items = ["off", "", "visible", "off2"].map((sessionId) => sessionId ? { row: { sessionId } } : {});
    page.drawerDataSource = { totalCount: () => items.length, getData: (index: number) => items[index] };
    page.visibleStart = 1;
    page.visibleEnd = 2;
    page.reportVisibleSessions();
    assert.deepEqual(reports, [["visible"]]);
    assert.match(drawer, /aboutToDisappear\(\): void \{\s*AppStore.instance.getEngine\(\)\?\.setVisibleSessions\(\[\]\)/);
  });
});

describe("Harmony navigation and composer parity", () => {
  const view = (name: string) => fs.readFileSync(path.join(etsRootDir, "views", name + ".ets"), "utf8");
  const overview = view("SidebarView");
  const hub = view("NewSessionView");
  const model = fs.readFileSync(path.join(etsRootDir, "model/AppModel.ets"), "utf8");

  test("Both account menus open Environments and a problem reminder targets its machine once", () => {
    assert.equal(overview.match(/EnvironmentsMenuItem\(\{[^}]*openRoot\('Machines'\)/g)?.length, 2);
    const shell = fs.readFileSync(path.join(etsRootDir, "pages/Index.ets"), "utf8");
    assert.match(shell, /EnvironmentsPane\(\{/);
    assert.doesNotMatch(shell, /OverviewPane|SessionsHubView/);
    const calls: string[] = [];
    const store = methods(model.replace("  showMachine(", "  private showMachine(")
      .replace("  takeShownMachine(", "  private takeShownMachine("), ["showMachine", "takeShownMachine"]);
    store.openRoot = (root: string) => calls.push(root);
    store.putOffReminder = (id: string) => calls.push(id);
    const card = methods(view("RemindersView"), ["open"], { AppStore: { instance: store } });
    card.reminder = { kind: "problem", id: "problem:m1:2", machineId: "m1" };
    card.open();
    assert.deepEqual(calls, ["problem:m1:2", "Machines"]);
    assert.equal(store.takeShownMachine(), "m1");
    assert.equal(store.takeShownMachine(), "");
    assert.match(view("EnvironmentsPane"), /takeShownMachine\(\)[^]*?this.scrollToCard\(id\)/);
  });

  test("The quiet notification reminder remembers dismissal and opens notification settings on tap", () => {
    const calls: string[] = [];
    const store = {
      setBoolPref(key: string, value: boolean) { calls.push(key + "=" + value); },
      notify() {}, showToast() {},
      openAccountSettings() { calls.push("settings"); },
      pushRoute(route: string) { calls.push(route); },
    };
    const card = methods(view("RemindersView"), ["open", "close", "openNotificationSettings"], {
      AppStore: { instance: store }, createRouteEntry: String,
    });
    card.reminder = { kind: "onlyInUse" };
    card.close();
    assert.deepEqual(calls, ["notificationPrefs.onlyInUseTold=true"]);
    calls.length = 0;
    card.open();
    assert.deepEqual(calls, ["notificationPrefs.onlyInUseTold=true", "settings", "Notifications"]);
  });

  test("Loaded sidebar photos reveal the sidebar through transparent pixels", () => {
    const badge = overview.split("struct AccountAvatarBadgeView")[1].split("struct EnvironmentsMenuItem")[0];
    const build = badge.split("build()")[1];
    assert.match(build, /this\.loadedPhotoUrl !== this\.world\.status\.accountAvatarUrl\) \{\s*this\.placeholder\(\)/);
    assert.match(build, /onComplete[\s\S]*loadingStatus === 1[\s\S]*this\.loadedPhotoUrl = this\.world\.status\.accountAvatarUrl/);
    assert.match(build, /onError[\s\S]*this\.loadedPhotoUrl = ''/);
    assert.ok(build.includes(".clip(true)"));
    assert.doesNotMatch(build, /linearGradient|backgroundColor|hostedAccountInitial/);
    assert.ok(build.includes(".outline({ width: 1, color: this.palette.border, radius: this.sizeVp / 2 + 1 })"));
    assert.ok(!build.includes(".shadow("));
  });

  test("Sidebar scroll regions extend behind the floating controls and reserve their height at the end", () => {
    const drawer = overview.split("export struct DrawerSidebarView")[1].split("if (this.actionMenuRow")[0];
    assert.match(drawer, /Stack\(\{ alignContent: Alignment.BottomStart \}\) \{\s*Column\(\) \{/);
    assert.match(drawer, /\.contentEndOffset\(this.bottomOverlayHeight\)[\s\S]*?\.height\('100%'\)\s*sidebarBottomFade\(this.drawerBgHex/);
    const overlay = drawer.split("sidebarBottomFade(")[1];
    assert.match(overlay, /Column\(\) \{\s*RemindersView\(/);
    assert.ok(overlay.includes("this.bottomOverlayHeight = Number(size.height)"));
    assert.ok(overlay.includes("Blank().hitTestBehavior(HitTestMode.None)"));
    assert.equal(overlay.match(/hitTestBehavior\(HitTestMode.None\)/g)?.length, 3);
    assert.doesNotMatch(overlay, /backgroundColor\(this.drawerBgHex|backgroundColor\(this.palette.sidebar/);
    const rail = overview.split("export struct CompactRailView")[1];
    assert.match(rail, /Stack\(\{ alignContent: Alignment.Bottom \}\) \{\s*Scroll\(\) \{/);
    assert.match(rail, /bottom: 44 \+ 6 \+ Math.max\(10, this.bottomInsetVp\)[\s\S]*?\.height\('100%'\)[\s\S]*?sidebarBottomFade\(this.railBgHex/);
    const fade = overview.split("function sidebarBottomFade")[1].split("@Component")[0];
    assert.match(fade, /linearGradient[\s\S]*hexWithAlpha\(color, 0\)[\s\S]*hitTestBehavior\(HitTestMode.None\)/);
  });

  test("Only the 44vp avatar anchors each account popup", () => {
    for (const area of overview.split("sidebarBottomFade(this.").slice(1)) {
      const target = area.split(".bindPopup(this.accountMenuOpen")[0];
      assert.match(target, /Row\(\) \{\s*AccountAvatarBadgeView.*sizeVp: 44.*\s*\}\s*\.width\(44\)\s*\.height\(44\)/);
      assert.ok(target.includes(".backgroundColor(Color.Transparent)"));
      assert.ok(target.includes(".accessibilityRole(AccessibilityRoleType.BUTTON)"));
      assert.ok(target.includes("this.accountMenuOpen = !this.accountMenuOpen"));
      assert.doesNotMatch(target, /hitTestBehavior\(HitTestMode.None\)/);
    }
  });

  test("Usage callouts clamp each measured width to the chart and rise by their own height", () => {
    const chart = methods(overview, ["calloutOffsetX"]);
    Object.assign(chart, {
      chartWidthVp: 300, sessionCalloutWidth: 180, tokenCalloutWidth: 260,
      measureForCard: () => ({ buckets: [0, 1, 2] }), pickedBucketForCard: () => 2,
    });
    assert.equal(chart.calloutOffsetX(false), 120);
    assert.equal(chart.calloutOffsetX(true), 40);
    assert.ok(overview.includes(".constraintSize({ maxWidth: this.chartWidthVp })"));
    assert.ok(overview.includes(".translate({ y: '-100%' })"));
    assert.match(overview, /\.flexShrink\(1\)[\s\S]*maxWidth: this.chartWidthVp/);
  });

  test("Inline prompts align once below the toolbar and stay put during edits and refreshes", () => {
    const src = view("SessionDetailView");
    const timers: Array<() => void> = [];
    const calls: unknown[][] = [];
    const page = methods(src, ["hasInlinePrompt", "transcriptHeaderCount", "hasMoreVisibleOrRemoteEarlier",
      "scheduleFollowEnd", "scrollToTranscriptEnd"], {
      ScrollAlign: { START: "start" }, LengthMetrics: { vp: Number },
      setTimeout(fn: () => void) { timers.push(fn); return 1; },
    });
    Object.assign(page, {
      detail: { steps: [{}, {}], session: { status: "archived" }, pendingRequests: [{ kind: "question" }] },
      visibleStepLimit: 1, visibleSteps: () => [{}], migrationJobsVersion: 0, migrationBannerJob: () => ({}),
      followEnd: true, inlinePromptFocused: false, followTimer: -1, topInsetVp: 24,
      listScroller: { scrollToIndex(...args: unknown[]) { calls.push(args); } },
    });
    page.scheduleFollowEnd(true);
    timers.shift()!();
    assert.equal(JSON.stringify(calls), JSON.stringify([[5, false, "start", { extraOffset: -80 }]]));
    page.scheduleFollowEnd();
    page.detail.pendingRequests[0].kind = "plan_review";
    page.scheduleFollowEnd();
    page.inlinePromptFocused = true;
    page.scheduleFollowEnd(true);
    page.inlinePromptFocused = false;
    page.followEnd = false;
    page.scheduleFollowEnd(true);
    assert.equal(timers.length, 0);
    page.scrollToTranscriptEnd(true);
    assert.equal(page.followEnd, false);
    assert.equal(calls[1][2], "start");
    assert.ok(src.includes(".id('session-inline-prompt')"));
    assert.ok(src.includes('`qstep-${this.activeRequestId}-${st.id}-${this.questionStepIdx}`'));
  });

  test("P1-2 selecting a folded part uses its buckets and accent instead of Other", () => {
    const chart = methods(overview, ["bucketTotalValueFor", "stackedSegmentsForBucket", "maxBucketValueFor", "partHexColor"]);
    chart.soloPartId = "qwenpaw";
    chart.palette = { brandAccent: "#123456" };
    const measure = { kind: "tokens", buckets: [{ tokens: 30 }], parts: [{ id: "", bucketTokens: [30] }],
      allParts: [{ id: "qwenpaw", colorIndex: -1, bucketTokens: [7] }] };
    assert.equal(chart.bucketTotalValueFor(measure, 0), 7);
    assert.equal(chart.stackedSegmentsForBucket(measure, 0)[0].colorHex, "#123456");
    assert.match(overview, /toggleSoloPart\(pt.id\)/);
  });

  test("P1-3 compact drawer yields to Her composition, and can still close", () => {
    const state = methods(model.replace("  yieldsDrawer(", "  private yieldsDrawer("), ["yieldsDrawer"]);
    Object.assign(state, { root: "Machines", drawerOpen: false });
    assert.equal(state.yieldsDrawer(), false);
    Object.assign(state, { root: "NewSession", composingHer: true });
    assert.equal(state.yieldsDrawer(), true);
    state.drawerOpen = true;
    assert.equal(state.yieldsDrawer(), false);
    assert.match(model, /stopInputSession\(/);
    assert.match(fs.readFileSync(path.join(etsRootDir, "pages/Index.ets"), "utf8"), /yieldsDrawer\(\).*\{\s*return GestureJudgeResult.REJECT/);
  });

  test("P1-4 and P1-5 expand by ten, prefetch the final step and persist collapsed groups", () => {
    const sessions = Array.from({ length: 22 }, (_, i) => create(SessionSchema, {
      sessionId: String(i), agent: "codex", projectId: "p", status: SessionStatus.IDLE,
    }));
    const section = (sectionLimits: Record<string, number>) => projectSessionSections({ ...emptyWorld, sessions },
      { grouping: "project", sort: "default", showArchived: false, nest: true, sectionLimits }, new Set(), new Set(), new Set())[0];
    const first = section({});
    assert.equal(first.hiddenCount, 17);
    let requests = 0;
    const load = () => requests++;
    const list = methods(overview, ["expandSectionMore"], { SECTION_INITIAL_LIMIT: 5, SECTION_EXPAND_STEP: 10 });
    Object.assign(list, { sectionLimits: {}, world: { hasMoreSessions: true }, refreshDrawerData() {},
      handleLoadOlderSessions: load });
    list.expandSectionMore(first);
    assert.equal(requests, 0);
    const more = section(list.sectionLimits);
    assert.equal(more.hiddenCount, 7);
    list.expandSectionMore(more);
    assert.equal(requests, 1);
    assert.equal(section(list.sectionLimits).hiddenCount, 0);
    assert.match(overview, /saveSessionFolds\('collapsed'/);
    assert.match(overview, /saveSessionFolds\('parents'/);
    assert.match(overview, /bindMenu\(MachineMenuItems/);
    assert.match(overview, /RunningTitleView\(/);
  });

  test("P1-6 search local projection skips FTS and preserves attention excerpts and archived visibility", async () => {
    let remote = 0;
    const eng = new HermeshEngine({ async unary(method) {
      if (method.endsWith("SearchSessions")) remote++;
      return new ArrayBuffer(0);
    }, openStream() { return 1; }, closeStream() {} });
    try {
      Object.assign(eng, { worldState: { ...emptyWorld, sessions: [
        create(SessionSchema, { sessionId: "s", title: "needle", status: SessionStatus.WAITING_INPUT }),
      ] } });
      assert.equal((await eng.searchAllSessions("needle", "all", "", "", "", false, true)).length, 1);
      assert.equal(remote, 0);
      await eng.searchAllSessions("needle", "all", "", "", "");
      assert.equal(remote, 1);
      const actions: string[] = [];
      const search = methods(hub, ["isSnippetMatched", "openHit"], { AppStore: { instance: {
        setBoolPref(key: string) { actions.push(key); }, closeSheet() {}, openSessionById() { actions.push("open"); },
      } } });
      search.query = "";
      search.rememberQuery = () => {};
      assert.ok(search.isSnippetMatched({ snippet: "Please review", needsAttention: true }));
      search.openHit({ status: "archived" });
      assert.deepEqual(actions, ["sessions.showArchived", "open"]);
      assert.equal(hub.match(/SessionActionHost\(\{/g)?.length, 1);
      assert.match(hub, /hits.slice\(0, 8\)[^]*?inspectSessionsGit\(ids\)/);
    } finally { eng.stop(); }
  });

  test("P1-7 approval keeps the leading zero and routes the guide through editable scope", async () => {
    const eng = new HermeshEngine({ async unary() {
      return Uint8Array.from(toBinary(ApproveMachinePairingResponseSchema,
        create(ApproveMachinePairingResponseSchema, { matchCode: "04" }))).buffer;
    }, openStream() { return 1; }, closeStream() {} });
    try {
      assert.equal((await eng.approvePairingWithScope("CODE", "machine", "Desk")).matchCode, "04");
      assert.doesNotMatch(view("OnboardingView"), /eng.approvePairing\(/);
      assert.match(view("ScreenAndSigningOverlays"), /guideState === 'on' \|\| this.listedProjectsCount/);
      assert.match(view("ScreenAndSigningOverlays"), /Text\(this.joiningDigits\)/);
    } finally { eng.stop(); }
  });

  test("P1-8 active child keeps Her parent running, waiting child prevents completion", () => {
    const child = create(SessionSchema, { sessionId: "kid", agent: "codex", status: SessionStatus.RUNNING,
      lineage: { relationship: "her", parentSessionId: "her" } });
    const team = () => teamState([create(SessionSchema, { sessionId: "her", agent: "her", status: SessionStatus.IDLE }), child], 0);
    assert.ok(team().running.some((s) => s.sessionId === "her"));
    assert.equal(team().finished.length, 0);
    child.status = SessionStatus.WAITING_INPUT;
    assert.equal(team().finished.length, 0);
    child.status = SessionStatus.IDLE;
    assert.equal(team().finished.length, 2);
    assert.match(model, /guideState === 'later' && eng.getNextGuideStep\(\) === null/);
  });

  test("P1-9 default machine prefers ready agents, explicit target wins, Her permissions round trip", async () => {
    const writes: string[] = [];
    const eng = new HermeshEngine({ async unary(method, bytes) {
      if (method.endsWith("GetHerConversation")) {
        return Uint8Array.from(toBinary(GetHerConversationResponseSchema, create(GetHerConversationResponseSchema, {
          snapshot: new TextEncoder().encode('{"session":{"permission_mode":"accept-edits"}}'),
        }))).buffer;
      }
      if (method.endsWith("SetHerAssistantMode")) writes.push(fromBinary(SetHerAssistantModeRequestSchema, bytes).permissionMode);
      return new ArrayBuffer(0);
    }, openStream() { return 1; }, closeStream() {} });
    try {
      Object.assign(eng, { worldState: { ...emptyWorld, machines: [
        create(MachineSchema, { machineId: "empty", local: true }),
        create(MachineSchema, { machineId: "ready", online: true,
          status: { agents: [{ name: "codex", available: true, loggedIn: true }] } }),
      ] } });
      assert.equal(eng.pickNewSessionMachine("", "", ""), "ready");
      assert.equal(eng.pickNewSessionMachine("empty", "", ""), "empty");
      assert.equal(await eng.composerHerMode("ready"), "auto_edits");
      await Promise.all([eng.setComposerHerMode("ready", "full_access"), eng.setComposerHerMode("ready", "supervised")]);
      assert.deepEqual(writes, ["bypass-permissions", "manual"]);
    } finally { eng.stop(); }
  });

  test("P1-9 project and provider cache, Her model, effort and automatic role guards", () => {
    const prefs = new Map<string, string>();
    const store = {
      getPref(key: string, fallback = "") { return prefs.get(key) ?? fallback; },
      setPref(key: string, value: string) { prefs.set(key, value); },
      newSessionTargetMachineId: "",
    };
    const composer = methods(hub, ["projectsFor", "choiceKey", "restoreCatalog", "saveRememberedChoice",
      "autoSelectHerIfNeeded", "selectReasoningEffort", "preferredEffort", "selectProviderModel", "hasReasoningChoice"], {
      AppStore: { instance: store }, SCRATCH_PROJECT, L: (key: string) => key, reasoningLevelTitle: String,
    });
    const machine = { machineId: "m", online: true };
    Object.assign(composer, {
      world: { status: { ownerId: "o" }, machines: [machine], projects: [
        { machineId: "m", projectId: "p" }, { machineId: "m", projectId: "hidden", unlisted: true },
      ] },
      machineId: "m", projectId: "p", modelSlug: "model", roleIsHer: false, mayChooseHer: true,
      hasHer: () => true, isHerReadyOnSelectedMachine: () => true,
      switchRole: (her: boolean) => { composer.roleIsHer = her; },
    });
    composer.restoreCatalog({ machineId: "m", machineOnline: true, providers: [{ instanceId: "codex" }] });
    machine.online = false;
    composer.world.projects = [];
    const offline = { machineId: "m", machineOnline: false, providers: [] };
    composer.restoreCatalog(offline);
    assert.deepEqual(JSON.parse(JSON.stringify(offline.providers)), [{ instanceId: "codex" }]);
    assert.equal(composer.projectsFor("m").length, 1);
    assert.equal(composer.projectsFor("m")[0].projectId, "p");
    composer.selectReasoningEffort("high");
    assert.equal(composer.preferredEffort(), "high");
    assert.equal(prefs.get("composer.o.byProject.p"), "m");
    let warning = "";
    Object.assign(store, { showToast: (text: string) => { warning = text; } });
    Object.assign(composer, { catalog: null, currentSupportedRuntimeModes: () => ["auto"], clampModeToSupported: () => "auto" });
    composer.selectProviderModel({ instanceId: "codex" }, { slug: "small", name: "Small",
      reasoningChoices: [{ id: "low" }], defaultReasoning: "low" });
    assert.equal(composer.reasoningEffort, "low");
    assert.match(warning, /has no/);
    assert.equal(composer.preferredEffort(), "high");
    const cat = { machineId: "m", agentsKnown: true, readyAgents: [], signedOutAgents: ["codex"], noReadyAgents: true };
    store.newSessionTargetMachineId = "m";
    assert.equal(composer.autoSelectHerIfNeeded(cat), false);
    store.newSessionTargetMachineId = "";
    assert.equal(composer.autoSelectHerIfNeeded(cat), true);
    composer.modelSlug = "her-choice";
    composer.saveRememberedChoice();
    assert.equal(prefs.get("composer.o.herModel.m"), "her-choice");
  });

  test("P1-10 and P1-11 gate subsets, preserve Her models and explain collaborator and switch effects", () => {
    assert.match(hub, /isProjectGroup && this.catalog.canGroupSubset &&/);
    assert.match(hub, /memberProjectIds: cat .*cat.canGroupSubset \?/);
    const detail = view("SessionDetailView");
    const label = detail.indexOf("Text(this.currentModelDisplayLabel())");
    assert.ok(label > 0);
    const button = detail.slice(detail.lastIndexOf("if (", label), label);
    assert.doesNotMatch(button, /isHer/);
    assert.match(detail.slice(label, label + 1600), /this.modelSheetOpen = true/);
    assert.match(detail, /runningBackgroundTasks\(\).length > 0\s*\? L\('Workspace file changes are kept/);
    assert.match(detail, /chooses the permission mode.*this.detail.shareInfo.sharedByName/);
  });
});

describe("P1 final infrastructure parity (P1-40/41/42)", () => {
  const readEts = (rel: string) => fs.readFileSync(path.join(etsRootDir, rel + ".ets"), "utf8");
  const readCpp = (rel: string) => fs.readFileSync(path.join(etsRootDir, "../cpp/" + rel), "utf8");

  test("P1-40: HUKS batches reuse one timestamp auth token and keep legacy NORMAL keys working", async () => {
    const source = fs.readFileSync(path.join(etsRootDir, "security/HuksSigner.ets"), "utf8");
    const script = stripTypeScriptTypes(source.replace(/^import .*;$/gm, "").replace(/^export /gm, ""));
    const tags = {
      HUKS_TAG_ALGORITHM: "alg", HUKS_TAG_KEY_SIZE: "keySize", HUKS_TAG_PURPOSE: "purpose",
      HUKS_TAG_DIGEST: "digest", HUKS_TAG_USER_AUTH_TYPE: "userAuthType",
      HUKS_TAG_KEY_AUTH_ACCESS_TYPE: "accessType", HUKS_TAG_CHALLENGE_TYPE: "challengeType",
      HUKS_TAG_AUTH_TIMEOUT: "authTimeout", HUKS_TAG_AUTH_TOKEN: "authToken",
    };
    const HuksTag = new Proxy(tags, { get: (target, prop: string) => target[prop as keyof typeof tags] ?? prop });
    const HuksHappy = {
      HuksTag,
      HuksKeyAlg: { HUKS_ALG_ECC: "ECC" },
      HuksKeySize: { HUKS_ECC_KEY_SIZE_256: 256 },
      HuksKeyPurpose: { HUKS_KEY_PURPOSE_SIGN: 1, HUKS_KEY_PURPOSE_VERIFY: 2 },
      HuksKeyDigest: { HUKS_DIGEST_SHA256: "SHA256" },
      HuksUserAuthType: { HUKS_USER_AUTH_TYPE_PIN: 1, HUKS_USER_AUTH_TYPE_FINGERPRINT: 2, HUKS_USER_AUTH_TYPE_FACE: 4 },
      HuksAuthAccessType: { HUKS_AUTH_ACCESS_INVALID_CLEAR_PASSWORD: "clear" },
      HuksChallengeType: { HUKS_CHALLENGE_TYPE_NORMAL: 0, HUKS_CHALLENGE_TYPE_NONE: 2 },
    };
    const prompts: Array<{ challenge: Array<number>; title: string }> = [];
    const generated: Array<Array<{ tag: unknown; value: unknown }>> = [];
    const finishTokens: Array<Array<number>> = [];
    let mode: "timestamp" | "legacy" = "timestamp";
    let handleSeq = 1;
    const huks = {
      ...HuksHappy,
      async isKeyItemExist(alias: string) { return alias === "hermesh.root.default"; },
      async exportKeyItem() { return { outData: new Uint8Array([4, 0x42, 0x43]) }; },
      async generateKeyItem(_alias: string, opts: { properties: Array<{ tag: unknown; value: unknown }> }) {
        generated.push(opts.properties);
      },
      async initSession() {
        return { handle: handleSeq++, challenge: mode === "legacy" ? new Uint8Array(32).fill(7) : undefined };
      },
      async finishSession(handle: number, opts: { properties: Array<{ tag: unknown; value: unknown }> }) {
        const auth = opts.properties.find((p) => p.tag === tags.HUKS_TAG_AUTH_TOKEN);
        if (auth) finishTokens.push(Array.from(auth.value as Uint8Array));
        return { outData: new Uint8Array([1, 2, handle]) };
      },
      async abortSession() {},
      async deleteKeyItem() {},
    };
    const userAuth = {
      UserAuthType: { PIN: 1, FINGERPRINT: 2, FACE: 4 },
      AuthTrustLevel: { ATL2: 2 },
      UserAuthResultCode: { SUCCESS: 12500000 },
      getAvailableStatus() {},
      getUserAuthInstance(
        authParam: { challenge: Uint8Array },
        widgetParam: { title: string },
      ) {
        const listener: { onResult?: (r: { result: number; token?: Uint8Array }) => void } = {};
        return {
          on(_event: string, cb: typeof listener) { listener.onResult = cb.onResult; },
          off(_event: string) {},
          start() {
            prompts.push({ challenge: Array.from(authParam.challenge), title: widgetParam.title });
            listener.onResult?.({ result: 12500000, token: new Uint8Array([9, 9, prompts.length]) });
          },
        };
      },
    };
    const api = runInNewContext(script + "\n({ signBatchWithHuks })", {
      DEBUG: false,
      bytesToHex: (bytes: Uint8Array) => Buffer.from(bytes).toString("hex"),
      keyId: () => "mock-key-id",
      L: String,
      fileIo: { accessSync: () => false },
      util: {
        TextDecoder: class { decodeToString(_b: Uint8Array) { return "{}"; } },
        TextEncoder: class { encodeInto(s: string) { return new Uint8Array(Buffer.from(s)); } },
      },
      cryptoFramework: {
        createRandom: () => ({ generateRandomSync: (n: number) => ({ data: crypto.randomBytes(n) }) }),
      },
      huks,
      userAuth,
    }) as {
      signBatchWithHuks(items: object[], title: string, bypass?: boolean): Promise<Array<{ signature: Uint8Array }>>;
    };
    const items = [
      { id: "1", message: new Uint8Array([1]), createRootKey: false },
      { id: "2", message: new Uint8Array([2]), createRootKey: false },
      { id: "3", message: new Uint8Array([3]), createRootKey: false },
    ];
    const signed = await api.signBatchWithHuks(items, "Sign batch", false);
    assert.equal(signed.length, 3);
    assert.equal(prompts.length, 1, "new NONE-challenge keys prompt once for the whole batch");
    assert.deepEqual(prompts[0]!.challenge, []);
    assert.equal(finishTokens.length, 3);
    assert.deepEqual(finishTokens[0], finishTokens[1]);
    assert.deepEqual(finishTokens[1], finishTokens[2]);

    mode = "legacy";
    prompts.length = 0;
    finishTokens.length = 0;
    await api.signBatchWithHuks(items.slice(0, 2), "Sign legacy", false);
    assert.equal(prompts.length, 2, "legacy CHALLENGE_TYPE_NORMAL keys prompt per session");
    assert.ok(prompts.every((p) => p.challenge.length === 32 && p.challenge[0] === 7));
    assert.equal(finishTokens.length, 2);

    await api.signBatchWithHuks([{ id: "c", message: new Uint8Array(0), createRootKey: true }], "Create", false);
    assert.equal(generated.length, 1);
    assert.equal(
      generated[0]!.find((p) => p.tag === tags.HUKS_TAG_CHALLENGE_TYPE)?.value,
      HuksHappy.HuksChallengeType.HUKS_CHALLENGE_TYPE_NONE,
    );
    assert.equal(generated[0]!.find((p) => p.tag === tags.HUKS_TAG_AUTH_TIMEOUT)?.value, 5);
  });

  test("UserIAM authentication includes FACE (ATL2 and 2D ATL1 fallback) alongside FINGERPRINT and PIN", async () => {
    const script = stripTypeScriptTypes(
      readEts("security/HuksSigner")
        .replace(/^import[\s\S]*?;\s*$/gm, "")
        .replace(/\bexport\s+(?=(?:async\s+)?function|const|class|interface|type)/g, ""),
    );
    const runProbe = async (faceAtl2Supported: boolean, faceAtl1Supported: boolean) => {
      const captured: Array<{ authType: number[]; authTrustLevel: number; skipLockedBiometricAuth?: boolean }> = [];
      const userAuth = {
        UserAuthType: { PIN: 1, FACE: 2, FINGERPRINT: 4 },
        AuthTrustLevel: { ATL1: 10000, ATL2: 20000 },
        UserAuthResultCode: { SUCCESS: 12500000 },
        getAvailableStatus(type: number, level: number) {
          if (type === 2 && level === 20000 && !faceAtl2Supported) throw new Error("12500006");
          if (type === 2 && level === 10000 && !faceAtl1Supported) throw new Error("12500005");
        },
        getUserAuthInstance(authParam: { authType: number[]; authTrustLevel: number; skipLockedBiometricAuth?: boolean }) {
          const listener: { onResult?: (r: { result: number; token?: Uint8Array }) => void } = {};
          return {
            on(_event: string, cb: typeof listener) { listener.onResult = cb.onResult; },
            off(_event: string) {},
            start() {
              captured.push({
                authType: Array.from(authParam.authType),
                authTrustLevel: authParam.authTrustLevel,
                skipLockedBiometricAuth: authParam.skipLockedBiometricAuth,
              });
              listener.onResult?.({ result: 12500000, token: new Uint8Array([1, 2, 3]) });
            },
          };
        },
      };
      const api = runInNewContext(script + "\n({ confirmLocalDeviceOwner })", {
        DEBUG: false,
        bytesToHex: (bytes: Uint8Array) => Buffer.from(bytes).toString("hex"),
        keyId: () => "mock-key-id",
        L: String,
        fileIo: { accessSync: () => false },
        util: {
          TextDecoder: class { decodeToString(_b: Uint8Array) { return "{}"; } },
          TextEncoder: class { encodeInto(s: string) { return new Uint8Array(Buffer.from(s)); } },
        },
        cryptoFramework: {
          createRandom: () => ({ generateRandomSync: (n: number) => ({ data: crypto.randomBytes(n) }) }),
        },
        huks: {},
        userAuth,
      }) as { confirmLocalDeviceOwner(title: string): Promise<boolean> };
      await api.confirmLocalDeviceOwner("Verify");
      return captured[0]!;
    };

    const atl2Res = await runProbe(true, true);
    assert.deepEqual(atl2Res.authType, [2, 4, 1]);
    assert.equal(atl2Res.authTrustLevel, 20000);
    assert.equal(atl2Res.skipLockedBiometricAuth, true);

    const atl1Fallback = await runProbe(false, true);
    assert.deepEqual(atl1Fallback.authType, [2, 4, 1]);
    assert.equal(atl1Fallback.authTrustLevel, 10000);
    assert.equal(atl1Fallback.skipLockedBiometricAuth, true);

    const noFace = await runProbe(false, false);
    assert.deepEqual(noFace.authType, [4, 1]);
    assert.equal(noFace.authTrustLevel, 20000);
  });

  test("P1-40: silent signing batches never flash modal and firstSetup cancellation clears quietly", async () => {
    const appModel = readEts("model/AppModel");
    const methods = appModel.slice(
      appModel.indexOf("      (batch: SigningBatchDto) => {"),
      appModel.indexOf("  async confirmOwnerBiometric"),
    );
    let signMode: "ok" | "cancel" = "ok";
    const signBatchWithHuks = async () => {
      if (signMode === "cancel") throw new Error("authentication failed (12500003)");
      return [];
    };
    const makeQueue = () => {
      const q = runInNewContext(stripTypeScriptTypes(`
        class Queue {
          signingBatch = null; signingQueue = []; silentSigningBatch = null;
          joinMatchOverlay = null; signingBusy = false; setupCancelled = false;
          signingError = ''; e2eAllowNoPin = false; privacy = false;
          notifications = []; problems = []; rejected = []; submitted = 0;
          notify() { this.notifications.push(this.signingBatch === null ? null : this.signingBatch.batchId); }
          showProblem(msg) { this.problems.push(msg); }
          setPrivacyScreen(value) { this.privacy = value; return true; }
          engine = {
            rejectSigningBatch: async (ids) => { this.rejected.push(ids); },
            getSigningPayloads: () => [{ id: "1", message: new Uint8Array(1), createRootKey: false }],
            computeBatchJoinMatch: () => null,
            submitSignatures: async () => { this.submitted++; }
          };
          bind(eng) { eng.startWatching(
          ${methods}
        }
        const q = new Queue();
        q.bind({ startWatching(push, cancel) { q.push = push; q.cancel = cancel; } });
        q;
      `), { DEBUG: false, signBatchWithHuks, L: String, Error });
      return q as {
        signingBatch: { batchId?: string } | null;
        signingError: string;
        privacy: boolean;
        notifications: Array<string | null>;
        problems: string[];
        rejected: string[][];
        submitted: number;
        push(batch: object): void;
        consumeSetupCancelled(): boolean;
      };
    };
    const q = makeQueue();
    q.push({ batchId: "del", refusalError: "", deleteOnly: true });
    q.push({ batchId: "create", refusalError: "", createRootOnly: true });
    q.push({ batchId: "exp", refusalError: "", expected: true });
    await new Promise((r) => setTimeout(r, 0));
    assert.equal(q.submitted, 3);
    assert.equal(q.signingBatch, null);
    assert.equal(q.notifications.every((id) => id === null), true, "auto batches never notify a visible modal batch");
    assert.equal(q.privacy, false);

    signMode = "cancel";
    q.push({ batchId: "setup", requestIds: ["r1"], refusalError: "", firstSetup: true, expected: true });
    await new Promise((r) => setTimeout(r, 0));
    assert.equal(q.signingBatch, null);
    assert.equal(q.signingError, "");
    assert.equal(JSON.stringify(q.rejected), JSON.stringify([["r1"]]));
    assert.equal(q.problems.length, 0);
    assert.equal(q.consumeSetupCancelled(), true);
    assert.equal(q.consumeSetupCancelled(), false);
    assert.equal(q.privacy, false);
  });

  test("P1-41: remote desktop background guard, recovery entry, keyframe wait and IME typing hooks", () => {
    const overlay = readEts("views/ScreenAndSigningOverlays");
    assert.match(
      overlay,
      /!AppStore\.instance\.isBackgrounded &&\s*!AppStore\.instance\.isBackgroundPaused &&\s*this\.pausedForBackground/,
    );
    assert.match(overlay, /this\.typing\.typed\(number, text\)/);
    assert.match(overlay, /this\.textFrame\(text, true\)/);
    assert.match(overlay, /this\.textFrame\(pending, true\)/);
    assert.doesNotMatch(overlay, /text\.length === 1\)\)/);

    const menu = readEts("views/MachineMenu");
    const launch = menu.slice(
      menu.indexOf("export function launchRemoteDesktopForMachine"),
      menu.indexOf("@Builder"),
    );
    assert.ok(launch.length > 0);
    assert.doesNotMatch(launch, /screen_recording/);
    assert.match(launch, /m\.screenError === 'consent'/);
    assert.match(launch, /openRemoteDesktopWithAuth/);
    assert.match(menu, /m\.screenWay\.length > 0/);

    const cpp = readCpp("screen_napi.cpp");
    const take = cpp.slice(cpp.indexOf("bool takeParts("), cpp.indexOf("void stop()"));
    assert.match(take, /if \(!running\) \{\s*\/\/[^]*?if \(!key\) return true;\s*if \(!start\(true\)\) return false;\s*\}/);
    const stop = cpp.slice(cpp.indexOf("void stop()"), cpp.indexOf("};\n\nstatic std::string urlEncode"));
    assert.doesNotMatch(stop, /onFirstFrame\s*=\s*nullptr/);
  });

  test("P1-42: wake links keep pendingDeepLink before Ready, push retry ORs permission, and RPC timeouts match iOS", async () => {
    const appModel = readEts("model/AppModel");
    const start = appModel.indexOf("  async handleDeepLinkUri(");
    assert.ok(start >= 0);
    const method = appModel.slice(start, appModel.indexOf("\n  }", start) + 4);
    const holder = runInNewContext(stripTypeScriptTypes(`
      new class {
        phase = 'Onboarding';
        pendingDeepLink = '';
        engine = {};
        opened = false;
        ${method}
        openRoot(root) { this.opened = root; }
      }
    `), {
      parseHermeshDeepLink: () => ({ kind: "wake", code: "wk_99", url: "hermesh://wake?code=wk_99" }),
      createSheetEntry: () => ({}),
      showToast: () => {},
      showProblem: () => {},
    }) as {
      phase: string;
      pendingDeepLink: string;
      opened: string | false;
      engine: { openWakeLinkCode?: (code: string) => Promise<void> };
      handleDeepLinkUri(uri: string): Promise<void>;
    };
    await holder.handleDeepLinkUri("hermesh://wake?code=wk_99");
    assert.equal(holder.pendingDeepLink, "hermesh://wake?code=wk_99");
    holder.phase = "Ready";
    let wakeCode = "";
    holder.engine = { openWakeLinkCode: async (code: string) => { wakeCode = code; } };
    await holder.handleDeepLinkUri("hermesh://wake?code=wk_99");
    assert.equal(wakeCode, "wk_99");
    assert.equal(holder.opened, "Grants");

    const push = readEts("push/PushManager");
    assert.ok(push.includes("let retryRequestPermission: boolean = false;"));
    assert.match(push, /retryRequestPermission = retryRequestPermission \|\| requestPermission;/);
    assert.match(
      push,
      /const askPermission = retryRequestPermission;[\s\S]*?setupNotificationSlotsAndPush\([\s\S]*?herEnvironmentCount,\s*askPermission\s*\);/,
    );

    const { HarmonyClient } = await import("./localApi.ts");
    const calls: Array<{ method: string; timeoutMs: number }> = [];
    const client = new HarmonyClient({
      async unary(method, _reqBytes, timeoutMs) {
        calls.push({ method, timeoutMs });
        return new ArrayBuffer(0);
      },
      openStream() { return 1; },
      closeStream() {},
    });
    await client.finishErase();
    await client.maintainProvider({ machineId: "m" });
    await client.setWake({});
    assert.deepEqual(calls, [
      { method: "FinishErase", timeoutMs: 90000 },
      { method: "MaintainProvider", timeoutMs: 180000 },
      { method: "SetWake", timeoutMs: 30000 },
    ]);
  });
});

describe("Harmony P2 polish and boundary parity", () => {
  const read = (rel: string): string => fs.readFileSync(path.join(etsRootDir, rel), "utf8");
  const view = (name: string): string => read("views/" + name + ".ets");

  test("P2-1 usage cards share picked bar and Other state, skeleton placeholders and no Antigravity age stale note", () => {
    const overview = view("SidebarView");
    assert.match(overview, /@State otherOpened: boolean = false;/);
    assert.match(overview, /@State pickedBucketIdx: number = -1;/);
    assert.doesNotMatch(overview, /pickedSessionsBucketIdx|pickedTokensBucketIdx|openedOtherCard/);
    assert.match(overview, /renderMeasureSkeleton\(false\)/);
    assert.match(overview, /renderWeeksSkeleton\(\)/);
    const stats = fs.readFileSync(path.join(here, "linksAndStats.ts"), "utf8");
    assert.doesNotMatch(stats, /No new quota report\. Showing the last known limits\./);
  });

  test("P2-2 wide rail/sidebar swipes and animated transitions, with 600vp foldable rail documented", () => {
    const shell = read("pages/Index.ets");
    assert.match(shell, /tag\('sidebar-rail-swipe'\)/);
    assert.match(shell, /animateTo\(\{ duration: 280, curve: Curve\.FastOutSlowIn \},[^]*?\.setMenuRail\(rail\)/);
    assert.match(shell, /event\.offsetX < -40 \|\| event\.velocityX < -350/);
    assert.match(shell, /event\.offsetX > 40 \|\| event\.velocityX > 350/);
    assert.match(shell, /Compact Rail \(600\.\.721vp\)/);
  });

  test("P2-3 compact rail uses AgentLogoView(running:), includes Her active sessions and sorts popup urgency", () => {
    const overview = view("SidebarView");
    assert.match(overview, /AgentLogoView\(\{[^]*?running: this\.isAgentGroupOrbiting\(g\),[^]*?\}\)/);
    assert.doesNotMatch(overview, /if \(s\.isHer\) continue;/);
    assert.match(overview, /railUrgencyRank\(a\) - this\.railUrgencyRank\(b\)/);
    assert.match(overview, /railSessionStatusSubtitle\(s\)/);
    const theme = read("design/Theme.ets");
    assert.match(theme, /if \(this.running\)[^]*?ProgressType.Ring[^]*?ProgressStatus.LOADING[^]*?shadow: false/);
    assert.doesNotMatch(theme, /createConicGradient/);
  });

  test("P2-4 Environment cards show last online and the machine menu retains diagnostics", () => {
    assert.match(fs.readFileSync(path.join(here, "linksAndStats.ts"), "utf8"), /L\("Last online %@"/);
    assert.match(view("EnvironmentsPane"), /bindContextMenu\(this.renderContextMenu/);
    assert.match(view("EnvironmentsPane"), /MachineMenuItems\(findMachine\(this.card.machineId\)!, true, true\)/);
    const menu = view("MachineMenu");
    assert.match(menu, /if \(diagnostics\) \{[^]*?L\('Connection Diagnostics'\)/);
  });

  test("P2-5 Drawer syncs every list view preference field from the store", () => {
    const overview = view("SidebarView");
    for (const key of ["sort", "newestFirst", "nest", "showArchived", "grouping"]) {
      assert.ok(overview.includes("sessions." + key));
    }
    assert.match(overview, /private syncStoreState\(\): void \{[^]*?sessions\.sort[^]*?sessions\.newestFirst[^]*?sessions\.nest/);
  });

  test("P2-6 search Done is strictly idle and not failed, excluding archived even when included", async () => {
    const ab = (bytes: Uint8Array): ArrayBuffer =>
      bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer;
    const eng = HermeshEngine.createLive({
      async unary(method: string): Promise<ArrayBuffer> {
        if (method.endsWith("GetStatus")) {
          return ab(toBinary(GetStatusResponseSchema, create(GetStatusResponseSchema, {})));
        }
        return new ArrayBuffer(0);
      },
      openStream() { return 1; },
      closeStream() {},
    });
    try {
      eng.applyWatchEvent(create(WatchResponseSchema, {
        reset: true,
        status: create(GetStatusResponseSchema, { initialized: true, relayConnected: true }),
        machines: [create(MachineSchema, { machineId: "m1", machineName: "Box", online: true, status: create(MachineStatusSchema, {}) })],
        sessions: [
          create(SessionSchema, { sessionId: "idle", machineId: "m1", projectId: "p", title: "Done Match", status: SessionStatus.IDLE }),
          create(SessionSchema, { sessionId: "arch-idle", machineId: "m1", projectId: "p", title: "Done Match", status: SessionStatus.ARCHIVED }),
          create(SessionSchema, {
            sessionId: "arch-failed", machineId: "m1", projectId: "p", title: "Done Match", status: SessionStatus.ARCHIVED,
            progress: create(SessionProgressSchema, { lastFailure: create(FailureSchema, { kind: FailureKind.AGENT_CRASHED, message: "boom" }) }),
          }),
        ],
      }));
      const hits = await eng.searchAllSessions("Done Match", "done", "", "", "", true, true);
      assert.deepEqual(hits.map((h) => h.sessionId), ["idle"]);
      const archivedHits = await eng.searchAllSessions("Done Match", "archived", "", "", "", true, true);
      assert.deepEqual(archivedHits.map((h) => h.sessionId).sort(), ["arch-failed", "arch-idle"]);
    } finally {
      eng.stop();
    }
  });

  test("P2-7 RoleSwipe math rubber-bands past 0/1, projects velocity and emits midpoint detent haptics", () => {
    assert.equal(ROLE_SWIPE_SPACING, 88);
    assert.equal(roleSwipeRubberBand(0.4), 0.4);
    assert.equal(roleSwipeRubberBand(0), 0);
    assert.equal(roleSwipeRubberBand(1), 1);
    const over = roleSwipeRubberBand(5);
    assert.ok(over > 1 && over < 1.28);
    const under = roleSwipeRubberBand(-5);
    assert.ok(under < 0 && under > -0.28);
    assert.equal(roleSwipeRawProgress(0.5, -44), 1);
    assert.equal(roleSwipeRawProgress(0.5, 44), 0);
    assert.ok(roleSwipeDragProgress(1, -500) > 1 && roleSwipeDragProgress(1, -500) < 1.28);
    assert.equal(roleSwipeLandsOnHer(0, -44, 0), true);
    assert.equal(roleSwipeLandsOnHer(0, -30, -900), true);
    assert.equal(roleSwipeLandsOnHer(1, 50, 0), false);
    assert.equal(roleSwipeInitialSpringVelocity(0.5, 0.5, 400), 0);
    assert.ok(roleSwipeInitialSpringVelocity(0.2, 1, 0) <= 6);
    assert.ok(roleSwipeInitialSpringVelocity(0.2, 1, 100000) >= -4);
    assert.equal(roleSwipeHapticDetent(0.5, false), false);
    assert.equal(roleSwipeHapticDetent(0.52, false), true);
    assert.equal(roleSwipeHapticDetent(0.52, true), true);
    assert.equal(roleSwipeHapticDetent(0.48, true), false);
    const hub = view("NewSessionView");
    assert.match(hub, /roleSwipeDragProgress\(this\.dragStartProgress, offsetX\)/);
    assert.match(hub, /triggerHaptic\('selection'\)/);
    assert.match(hub, /curves\.springMotion\(0\.42, 0\.82\)/);
    assert.match(read("design/Haptic.ets"), /'selection'/);
  });

  test("P2-8 plain first frame, joined success haptic/rings and HerStory 2/3 cards by height", () => {
    const shell = read("pages/Index.ets");
    assert.match(shell, /if \(this\.world\.loaded\) \{\s*MovingMarkView/);
    const onboarding = view("OnboardingView");
    assert.match(onboarding, /triggerHaptic\('success'\);/);
    assert.match(onboarding, /joinedAnimExpanded/);
    assert.match(onboarding, /herStoryCardCount\(\)/);
    assert.match(onboarding, /this\.storyAreaHeightVp < 330 \? 2 : 3/);
    assert.match(onboarding, /this\.visibleHerStoryCards\(\)/);
  });

  test("P2-9 NeedsUpdateView centers and matches JSON-RPC -32601/method not found; ActivityBar is declarative", () => {
    const src = view("NeedsUpdateView");
    const fn = src.slice(src.indexOf("export function needsUpdate"), src.indexOf("@Component"));
    const needs = runInNewContext(stripTypeScriptTypes(fn.replace("export ", "") + "\nneedsUpdate"));
    assert.equal(needs([], "", "-32601"), true);
    assert.equal(needs([], "", "Error: -32601 Method not found"), true);
    assert.equal(needs([], "", "method not found"), true);
    assert.equal(needs([], "", "permission_denied"), false);
    assert.match(src, /\.height\('100%'\)[^]*?\.justifyContent\(FlexAlign\.Center\)/);
    const overview = view("SidebarView");
    assert.doesNotMatch(overview, /sweepPercent/);
    const pane = view("EnvironmentsPane");
    const activity = read("design/Theme.ets").split("struct ActivitySweep")[1]?.split("struct RunningDot")[0] ?? "";
    assert.match(activity, /duration: 1700, iterations: -1[^]*?if \(this.paused\)[^]*?ActivitySweep\(/);
    assert.doesNotMatch(activity, /setTimeout/);
    assert.match(pane, /if \(!this.isLiveAwake\(\) \|\| !this.map.anyAtWork\) \{\s*this.stopCometTimer\(\);[^]*?this.cometClockSec \+= 0.04;/);
  });

  test("Her keeps 3000 code points inline and bounds the sheet preview without splitting emoji", () => {
    const page = methods(view("HerAndOfficeView"), ["messagePreview"]);
    assert.equal(page.messagePreview("字".repeat(3000)), "");
    const message = "a".repeat(2999) + "😀";
    assert.equal(page.messagePreview(message), "");
    assert.equal(page.messagePreview(message + "尾"), message + "…");
    assert.equal(page.messagePreview("x".repeat(1_000_000)), "x".repeat(3000) + "…");
  });

  test("P2-10 bubble probes rendered lines, keeps its toggle after clamping and rechecks after resize", () => {
    const bubble = methods(read("render/CollapsibleBubbleText.ets"), ["updateOverflow"]);
    let lines = 6;
    bubble.controller = { getLayoutManager: () => ({ getLineCount: () => lines }) };
    const narrow = { width: 200, height: 126 };
    const probe = { width: 200, height: 147 };
    bubble.updateOverflow({}, narrow);
    assert.equal(bubble.overflow, false);
    lines = 7;
    bubble.updateOverflow(narrow, probe);
    assert.equal(bubble.overflow, true);
    lines = 6;
    bubble.updateOverflow(probe, narrow);
    assert.equal(bubble.overflow, true);
    bubble.updateOverflow(narrow, { width: 400, height: 126 });
    assert.equal(bubble.overflow, false);
    bubble.expanded = true;
    lines = 1200;
    bubble.updateOverflow(narrow, { width: 200, height: 25200 });
    assert.equal(bubble.overflow, true);
  });

  test("P2-12 optimistic startup retry/edit, presence +N overflow and undo-style Clear menu", () => {
    const hub = view("NewSessionView");
    assert.match(hub, /renderStartingPage\(\)/);
    assert.match(hub, /retryOptimisticStart\(\)/);
    assert.match(hub, /editOptimisticStart\(\)/);
    assert.match(hub, /L\('Try Again'\)/);
    assert.match(hub, /L\('Edit'\)/);
    assert.match(hub, /L\('Sending…'\)/);
    const session = view("SessionDetailView");
    assert.match(session, /this\.detail\.presence\.length > 2/);
    assert.match(session, /Text\(`\+\$\{this\.detail\.presence\.length - 2\}`\)/);
    assert.match(session, /private composerEditMenu\(\): EditMenuOptions/);
    assert.match(session, /TextMenuItemId\.of\('session_composer_clear'\)/);
    assert.match(session, /editMenuOptions\(this\.composerEditMenu\(\)\)/);
    assert.match(hub, /editMenuOptions\(this\.newComposerEditMenu\(\)\)/);
    assert.match(hub, /TextMenuItemId\.of\('new_composer_clear'\)/);
  });

  test("P2-13 collaboration/publish surface applied, localized RPC errors and zh/ja/ko/de/en mail locale", async () => {
    const saved = currentLanguage();
    const selectLanguage = useLanguage;
    try {
      for (const [tag, expected] of [
        ["zh-CN", "zh"],
        ["zh-Hans", "zh"],
        ["ja-JP", "ja"],
        ["ko", "ko"],
        ["de-DE", "de"],
        ["en-US", "en"],
      ] as const) {
        selectLanguage([tag]);
        assert.equal(mailLocale(), expected);
      }
    } finally {
      selectLanguage([saved]);
    }

    assert.match(inviteErrorText(new Error("not_found: gone")) ?? "", /This link was used by someone else/);
    assert.equal(
      inviteErrorText(new Error("this is your own link: x")),
      "This is your own invite link. Send it to the person you want to share with; they open it on their device.",
    );
    assert.match(inviteErrorText(new Error("this link is from another server")) ?? "", /from another server/);
    assert.match(inviteErrorText(new Error("not a share link")) ?? "", /isn’t a Hermesh invite link/);
    assert.equal(emailErrorText(new Error("resource_exhausted: too many")), "You've sent too many email invites for now. Wait until people accept them or they expire, or try again tomorrow.");
    assert.equal(emailErrorText(new Error("invalid_argument: bad")), "Enter one email address.");
    assert.equal(publishErrorText(new Error("resource_exhausted: full"), true), "The list is full.");
    assert.equal(publishErrorText(new Error("resource_exhausted: full"), false), "This is more than you can share. Stop sharing another session first.");
    assert.equal(publishErrorText(new Error("invalid_argument: bad"), true), "This address can’t be added. Enter someone else’s email address.");
    assert.equal(publishErrorText(new Error("invalid_argument: bad"), false), null);
    assert.match(publishErrorText(new Error("failed_precondition: old"), false) ?? "", /too old/);
    assert.match(publishErrorText(new Error("deadline_exceeded: slow"), false) ?? "", /Check your network/);
    assert.match(publishErrorText(new Error("not_found: gone"), false) ?? "", /no longer there/);

    const ab = (bytes: Uint8Array): ArrayBuffer =>
      bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer;
    let invitedLocale = "";
    let applied = false;
    const engine = HermeshEngine.createLive({
      async unary(method: string, bytes: Uint8Array): Promise<ArrayBuffer> {
        if (method === "InviteShareByEmail") {
          invitedLocale = fromBinary(InviteShareByEmailRequestSchema, new Uint8Array(bytes)).locale;
          return ab(
            toBinary(
              InviteShareByEmailResponseSchema,
              create(InviteShareByEmailResponseSchema, { already: false }),
            ),
          );
        }
        if (method === "ChangeShare") {
          return ab(toBinary(ChangeShareResponseSchema, create(ChangeShareResponseSchema, { applied })));
        }
        if (method === "PreviewShareInvite") throw new Error("not_found: gone");
        if (method === "PublishSession") throw new Error("failed_precondition: old machine");
        return new ArrayBuffer(0);
      },
      openStream() { return 1; },
      closeStream() {},
    });
    try {
      useLanguage(["zh-CN"]);
      assert.equal(await engine.inviteCollaboratorByEmail("m", "s", "a@b.co", "observer"), true);
      assert.equal(invitedLocale, "zh");
      useLanguage(["en"]);
      assert.equal(await engine.changeCollaboratorRole("share-1", "collaborator"), false);
      applied = true;
      assert.equal(await engine.changeCollaboratorRole("share-1", "collaborator"), true);
      const change = fromBinary(
        ChangeShareRequestSchema,
        toBinary(ChangeShareRequestSchema, create(ChangeShareRequestSchema, { shareId: "share-1", role: ShareRole.COLLABORATOR })),
      );
      assert.equal(change.shareId, "share-1");
      await assert.rejects(
        engine.previewShareInviteLink("https://hermesh.io/s#offer=x"),
        /This link was used by someone else/,
      );
      await assert.rejects(
        engine.publishOrUpdateWebPage("s", true),
        /Hermesh on that computer is too old/,
      );
    } finally {
      useLanguage([saved]);
      engine.stop();
    }
    const sheets = view("SessionMigrationAndShareSheets");
    assert.match(sheets, /const applied = await eng\.changeCollaboratorRole\(shareId, nextRole\)/);
    assert.match(sheets, /L\('%@ will be %@ once the environment is online'/);
  });

  test("P2-14 HTML preview reads document title, opens external links in the browser and flags lone attachments", () => {
    assert.equal(pageTabTitle("docs/index.html", ""), "index");
    assert.equal(pageTabTitle("docs/index.html", "  My   Page\ntitle "), "My Page title");
    assert.equal(pageTabTitle("docs/index.html", "hermesh-file://files/x"), "index");
    assert.equal(pageTabTitle("docs/page.htm", "about:blank"), "page");
    assert.equal(refersToOwnFiles('<script src="demo.js"></script>'), true);
    assert.equal(refersToOwnFiles("<link rel=stylesheet href='css/site.css'>"), true);
    assert.equal(refersToOwnFiles('<div style="background:url(img/bg.png)"></div>'), true);
    assert.equal(
      refersToOwnFiles('<html><body><a href="https://example.com/">x</a><img src="data:image/png;base64,AA"></body></html>'),
      false,
    );
    assert.equal(refersToOwnFiles('<a href="#top">top</a><a href="mailto:a@b.c">m</a><script src="//cdn.example.com/x.js"></script>'), false);

    const session = view("SessionDetailView");
    assert.match(session, /onTitleReceive\(\(event: OnTitleReceiveEvent \| undefined\) => \{/);
    assert.match(session, /sandboxedWebTitle\(event\)/);
    assert.match(session, /onLoadIntercept\(\(event: OnLoadInterceptEvent \| undefined\) => \{/);
    assert.match(session, /handleSandboxedWebLoadIntercept\(event\)/);
    assert.match(session, /AppStore\.instance\.openExternalUrl\(reqUrl\)/);
    assert.match(session, /L\('Only this file was sent; the files the page refers to aren’t here'\)/);
    assert.match(session, /this\.hasOrphanResources = refersToOwnFiles\(decoded\)/);
    assert.match(session, /pageTabTitle\(d\.path, this\.pageTitle\)/);
    assert.match(session, /pageTabTitle\(this\.resolvedName\(\), this\.pageTitle\)/);
    assert.match(session, /onPageTitle: \(title: string\) => void = \(\) => \{\}/);
    assert.match(session, /updateSidePanelPageTitle\(tabId: string, title: string\)/);
  });

  test("P2-15 archive toast branches, dropSession 0ms preflight and drawer section drop target", async () => {
    assert.equal(archiveToastText("Task", false, 0, false), "Unarchived “Task”");
    assert.equal(archiveToastText("Task", true, 0, false), "Archived “Task”");
    assert.equal(archiveToastText("Task", true, 0, true), "Archived “Task”; local files kept");
    assert.equal(archiveToastText("Task", true, 1, false), "Archived “Task” and 1 task");
    assert.equal(archiveToastText("Task", true, 3, false), "Archived “Task” and 3 tasks");
    assert.equal(archiveKeptToastText("Task", 0), "Archived “Task”; local files kept");
    assert.equal(archiveKeptToastText("Task", 1), "Archived “Task” and 1 task; local files kept");
    assert.equal(archiveKeptToastText("Task", 2), "Archived “Task” and 2 tasks; local files kept");
    assert.equal(migrationBlockedMessage("project_missing", "Box"), "“Box” doesn’t have this project");
    assert.equal(migrationBlockedMessage("target_offline", "Box"), "“Box” is offline");
    assert.equal(migrationBlockedMessage("her_unsupported", "Box"), "Her conversations can’t be moved yet");
    assert.equal(migrationBlockedMessage("source_archived", "Box"), "Unarchive the session to move it");
    assert.equal(migrationBlockedMessage("target_disk_low", "Box"), "Not enough free space on “Box”");
    assert.equal(migrationShortReason("project_missing"), "No project");
    assert.equal(migrationShortReason("her_unsupported"), "");
    assert.equal(migrationShortReason("source_archived"), "");

    const ab = (bytes: Uint8Array): ArrayBuffer =>
      bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer;
    const eng = HermeshEngine.createLive({
      async unary(method: string): Promise<ArrayBuffer> {
        if (method.endsWith("GetStatus")) {
          return ab(toBinary(GetStatusResponseSchema, create(GetStatusResponseSchema, {})));
        }
        return new ArrayBuffer(0);
      },
      openStream() { return 1; },
      closeStream() {},
    });
    try {
      eng.applyWatchEvent(create(WatchResponseSchema, {
        reset: true,
        status: create(GetStatusResponseSchema, { initialized: true, relayConnected: true }),
        machines: [
          create(MachineSchema, { machineId: "m1", machineName: "A", online: true, local: true, status: create(MachineStatusSchema, {}) }),
          create(MachineSchema, { machineId: "m2", machineName: "B", online: true, status: create(MachineStatusSchema, {}) }),
        ],
        sessions: [
          create(SessionSchema, {
            sessionId: "s1", machineId: "m1", projectId: "p", title: "Task",
            status: SessionStatus.RUNNING, agent: "claude",
          }),
        ],
      }));
      const pre = eng.preflightSessionMigration("s1", "m2");
      assert.equal(pre?.level, "blocked");
      assert.equal(pre?.reason, "project_missing");
      assert.equal(eng.preflightSessionMigration("s1", "m1")?.level, "same");
      assert.equal(eng.preflightSessionMigration("missing", "m2"), null);
    } finally {
      eng.stop();
    }

    const model = read("model/AppModel.ets");
    assert.match(model, /dropSessionOnMachine\(id: string, targetMachineId: string/);
    assert.match(model, /eng\.preflightSessionMigration\(id, targetMachineId\)/);
    assert.match(model, /triggerHaptic\('warning'\);\s*this\.showToast\(migrationBlockedMessage\(pre\.reason, name\)\)/);
    assert.match(model, /this\.openSheet\(createSheetEntry\('MigrateSession', id, targetMachineId\)\)/);
    const drawer = view("SidebarView");
    assert.match(drawer, /onDrop\(\(\) => \{\s*this.dropRow\(sec, ''\)/);
    assert.match(drawer, /dropSession\(this.draggedSession, sec, target\)/);
    for (const src of [
      view("SessionDetailView"),
      view("SidebarView"),
      view("NewSessionView"),
      view("SessionMigrationAndShareSheets"),
    ]) {
      assert.ok(src.includes("archiveToastText("));
      assert.ok(src.includes("archiveKeptToastText("));
    }
    assert.match(view("SessionDetailView"), /applied === 'workspace_kept'/);
  });

  test("Her mounted from cached world binds once when the live engine arrives", () => {
    const her = view("HerAndOfficeView");
    const method = her.slice(her.indexOf("  private bindHerEngine()"), her.indexOf("  private syncBoundConversation()"));
    let subscriptions = 0;
    let releases = 0;
    let ready = false;
    const engine = { her: { subscribe(fn: (state: unknown) => void) {
      subscriptions++;
      fn({ statusPhase: "ready", rows: ["live"] });
      return () => { releases++; };
    } } };
    const pane = runInNewContext(stripTypeScriptTypes(`class Pane { ${method} } new Pane()`), {
      AppStore: { instance: { getEngine: () => ready ? engine : null } },
    });
    pane.boundEngine = null;
    pane.syncBoundConversation = () => {};
    pane.chatSource = { sync: (rows: string[]) => assert.deepEqual(rows, ["live"]), latestQuota: () => null };
    pane.bindHerEngine();
    assert.equal(subscriptions, 0);
    ready = true;
    pane.bindHerEngine();
    pane.bindHerEngine();
    assert.equal(pane.herState.statusPhase, "ready");
    assert.equal(subscriptions, 1);
    ready = false;
    pane.bindHerEngine();
    assert.equal(releases, 1);
  });

  test("P2-16 Her waits only without a cached or live world and gates the way-out buttons", () => {
    const her = view("HerAndOfficeView");
    assert.match(her, /build\(\) \{\s*if \(!this\.world\.loaded && !this\.world\.cached\) \{\s*Column\(\{ space: 12 \}\) \{\s*LoadingProgress\(\)[\s\S]*?Text\(L\('Reading your machines…'\)\)/);
    assert.match(her, /\} else if \(this\.world\.cached \? !this\.world\.machines\.some\([^]*?m\.herEnabled\) :\s*!this\.herState\.hasHerMachine \|\| this\.herState\.statusPhase === 'firstRun'\) \{\s*this\.renderFirstRun\(\)/);
    assert.match(her, /this\.herState\.statusPhase === 'failed' \|\|\s*\(this\.herState\.statusPhase === 'starting' && this\.slowStart\)/);
    const gateStart = her.indexOf("renderStatusGate()");
    const gateEnd = her.indexOf("// --- Conversation Stream ---", gateStart);
    const gate = her.slice(gateStart, gateEnd);
    assert.match(gate, /Button\(L\('Her’s Settings'\)\)/);
    assert.match(gate, /Button\(L\('Turn On Her on Another Machine…'\)\)/);
    assert.ok(gate.indexOf("this.herState.statusPhase === 'failed' ||") < gate.indexOf("Button(L('Her’s Settings'))"));
  });

  test("P2-17 Her channel placeholders, awaitingConversation hides Progress and Continue On is gated", async () => {
    const her = view("HerAndOfficeView");
    const pane = methods(her, ["composerPlaceholder"], {
      herL: (key: string, ...args: unknown[]) =>
        args.length > 0 ? key.replace(/%[@d]+/g, String(args[0])) : key,
    });
    Object.assign(pane, {
      herState: { statusPhase: 'ready', botName: 'Her' },
      world: { sessions: [] },
      boundSessionCard: () => ({
        sessionId: "s", isChannelPlace: true, herPlaceKind: "group", herPlaceName: "Team", providerSessionRef: "ref",
      }),
    });
    assert.equal(pane.composerPlaceholder(), "Message “Team”");
    pane.boundSessionCard = () => ({
      sessionId: "s", isChannelPlace: true, herPlaceKind: "direct", herPlaceName: "Alice", providerSessionRef: "ref",
    });
    assert.equal(pane.composerPlaceholder(), "Message Alice");
    pane.boundSessionCard = () => ({
      sessionId: "s", isChannelPlace: false, herPlaceKind: "", herPlaceName: "", providerSessionRef: "ref",
    });
    pane.world = {
      sessions: [{ providerSessionRef: "ref", isChannelPlace: true, herPlaceKind: "group", herPlaceName: "Team" }],
    };
    assert.equal(pane.composerPlaceholder(), "Message “Team”");
    pane.world = { sessions: [] };
    assert.equal(pane.composerPlaceholder(), "Message Her");
    pane.herState = { statusPhase: 'noModel', botName: 'Her' };
    assert.equal(pane.composerPlaceholder(), "I can reply once a model is connected");

    assert.match(her, /placeholder: this\.composerPlaceholder\(\)/);
    assert.match(her, /if \(!\(this\.sessionId\.length > 0 && this\.herState\.awaitingConversation\)\) \{\s*Badge\(\{/);
    assert.match(her, /private continueOnMenuKind\(\): string \{[\s\S]*?card\.isChannelPlace[\s\S]*?continueOnMenuState\(card\.sessionId\)\.kind/);
    assert.match(her, /this\.boundSessionCard\(\)\?\.status !== 'archived' && this\.continueOnMenuKind\(\) !== 'hidden'/);

    const ab = (bytes: Uint8Array): ArrayBuffer =>
      bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer;
    const eng = HermeshEngine.createLive({
      async unary(method: string): Promise<ArrayBuffer> {
        if (method.endsWith("GetStatus")) {
          return ab(toBinary(GetStatusResponseSchema, create(GetStatusResponseSchema, {})));
        }
        return new ArrayBuffer(0);
      },
      openStream() { return 1; },
      closeStream() {},
    });
    try {
      const snap = eng.applyWatchEvent(create(WatchResponseSchema, {
        reset: true,
        status: create(GetStatusResponseSchema, { initialized: true, relayConnected: true }),
        machines: [
          create(MachineSchema, { machineId: "m1", machineName: "A", online: true, local: true, status: create(MachineStatusSchema, {}) }),
        ],
        sessions: [
          create(SessionSchema, {
            sessionId: "s-place", machineId: "m1", projectId: "p", title: "Team", status: SessionStatus.IDLE,
            agent: "her", providerSessionRef: "ref-1",
            herSource: create(HerSourceSchema, { channel: "feishu", placeKind: "group", placeName: "Team" }),
          }),
          create(SessionSchema, {
            sessionId: "s-code", machineId: "m1", projectId: "p", title: "Code", status: SessionStatus.IDLE, agent: "claude",
          }),
        ],
      }));
      const placeCard = snap.sessions.find((s) => s.sessionId === "s-place");
      assert.equal(placeCard?.isChannelPlace, true);
      assert.equal(placeCard?.herPlaceKind, "group");
      assert.equal(placeCard?.herPlaceName, "Team");
      assert.equal(eng.continueOnMenuState("s-place").kind, "hidden");
      assert.equal(eng.continueOnMenuState("s-code").kind, "hidden");
    } finally {
      eng.stop();
    }
  });

  test("P2-18 capsule retry flip timer, jump chip mark/timer reset and task list groups/timers/unread", () => {
    const her = view("HerAndOfficeView");
    const controller = fs.readFileSync(path.join(here, "herController.ts"), "utf8");
    assert.match(controller, /private retryStatusTimer: ReturnType<typeof setTimeout> \| null = null;/);
    assert.match(controller, /const wait = retry\.at \+ 10_000 - Date\.now\(\);/);
    assert.match(controller, /this\.scheduleRetryStatusFlip\(\);\s*this\.emit\(\);/);
    assert.match(controller, /clearTimeout\(this\.retryStatusTimer\)/);
    assert.match(controller, /turnStartedAtSec: startedSec,\s*createdAtSec: createdSec,\s*updatedAtSec: updSec/);

    assert.match(her, /@State capsuleJumpTask: HerDelegatedTaskRowDto \| null = null;/);
    assert.match(her, /private capsuleJumpBannerTimer: number = -1;/);
    assert.match(her, /private cycleCapsuleTask\(\): void \{[\s\S]*?filter\(\(t: HerDelegatedTaskRowDto\) => t\.status !== 'done'\)/);
    assert.match(her, /if \(this\.capsuleJumpBannerTimer >= 0\) \{\s*clearTimeout\(this\.capsuleJumpBannerTimer\);\s*\}/);
    assert.match(her, /this\.capsuleJumpBannerTimer = setTimeout\(\(\) => \{[\s\S]*?this\.capsuleJumpBanner = '';[\s\S]*?this\.capsuleJumpTask = null;/);
    assert.match(her, /@Builder\s+renderTaskMark\(t: HerDelegatedTaskRowDto, sizeVp: number\)/);
    assert.match(her, /if \(this\.capsuleJumpTask !== null\) \{\s*this\.renderTaskMark\(this\.capsuleJumpTask, 15\)/);
    assert.match(her, /idx > 0 && this\.taskGroup\(this\.herState\.capsuleTasks\[idx - 1\]\) !== this\.taskGroup\(t\)/);
    assert.match(her, /herTimerClock\(\s*Math\.max\(\s*0,\s*this\.nowEpochSec - \(t\.turnStartedAtSec > 0 \? t\.turnStartedAtSec : t\.createdAtSec\)/);
    assert.match(her, /if \(this\.isTaskUnread\(t\.sessionId\)\)/);
    assert.match(her, /agoText\(new Date\(t\.updatedAtSec \* 1000\), new Date\(this\.nowEpochSec \* 1000\)\)/);
    assert.match(her, /let shouldTick = this\.taskListOpen;/);
  });

  test("P2-19 reading pending merge/short at=10000, Team Work ids/senders, image gallery and 240vp back-to-bottom", async () => {
    const controller = fs.readFileSync(path.join(here, "herController.ts"), "utf8");
    assert.match(controller, /private readonly pendingPlaces = new Map</);
    assert.match(controller, /for \(const \[key, p\] of pendingEntries\) \{[\s\S]*?bot_id: p\.bot[\s\S]*?this\.pendingPlaces\.delete\(key\)/);
    assert.match(controller, /for \(const p of this\.pendingPlaces\.values\(\)\) \{[\s\S]*?out\[herReadingKey\(p\.path, p\.sha\)\]/);
    assert.match(controller, /topAgents: item\.work\.agents\.slice\(0, 3\)\.map\(\(a\) => \(\{[\s\S]*?id: a\.id,[\s\S]*?title: codingAgentTitle\(a\.id\),[\s\S]*?sessions: a\.sessions/);
    assert.match(controller, /topSenders: item\.work\.senders\.slice\(0, 3\)\.map\(\(s\) => \(\{[\s\S]*?id: s\.id,[\s\S]*?title: this\.senderName\(s\.id\),[\s\S]*?sessions: s\.sessions/);

    const ctrl = Object.create(HerController.prototype) as unknown as {
      worldClients: unknown[];
      senderName(id: string): string;
    };
    ctrl.worldClients = [
      { clientId: "c1", label: "Laptop", herMachineId: "", spec: { label: "Laptop" } },
      { clientId: "c2", label: "Her", herMachineId: "m1", spec: {} },
    ];
    assert.equal(ctrl.senderName("owner"), L("You"));
    assert.equal(ctrl.senderName("c1"), "Laptop");
    assert.equal(ctrl.senderName("c2"), "Her");
    assert.equal(ctrl.senderName("missing"), L("Disconnected agent"));

    const enc = new TextEncoder();
    const ab = (bytes: Uint8Array): ArrayBuffer =>
      bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer;
    const callResult = (result: unknown): ArrayBuffer =>
      ab(
        toBinary(
          HerProtoCallResponseSchema,
          create(HerProtoCallResponseSchema, {
            response: create(HerProtoResponseSchema, { result: enc.encode(JSON.stringify(result)) }),
          }),
        ),
      );
    let setFail = true;
    let listFail = true;
    const serverPlaces: Array<{ path: string; sha256: string; at: number }> = [
      { path: "a.md", sha256: "s1", at: 5000 },
    ];
    const herCalls: Array<{ method: string; params: Record<string, unknown> }> = [];
    const eng = HermeshEngine.createLive({
      async unary(method: string, reqBytes: Uint8Array): Promise<ArrayBuffer> {
        if (method.endsWith("HerCall")) {
          const outer = fromBinary(HerCallRequestSchema, reqBytes);
          const req = outer.call?.request;
          const name = req?.method ?? "";
          const params = req && req.params.length > 0
            ? (JSON.parse(new TextDecoder().decode(req.params)) as Record<string, unknown>)
            : {};
          herCalls.push({ method: name, params });
          if (name === "reading/set") {
            if (setFail) throw new Error("offline");
            const path = String(params.path ?? "");
            const sha = String(params.sha256 ?? "");
            const at = Number(params.at ?? 0);
            const idx = serverPlaces.findIndex((p) => p.path === path && p.sha256 === sha);
            if (idx >= 0) serverPlaces[idx] = { path, sha256: sha, at };
            else serverPlaces.push({ path, sha256: sha, at });
            return callResult({});
          }
          if (name === "reading/list") {
            if (listFail) throw new Error("offline");
            return callResult({ places: serverPlaces });
          }
          return callResult({});
        }
        if (method.endsWith("GetStatus")) {
          return ab(toBinary(GetStatusResponseSchema, create(GetStatusResponseSchema, {})));
        }
        return new ArrayBuffer(0);
      },
      openStream() { return 1; },
      closeStream() {},
    });
    try {
      eng.applyWatchEvent(create(WatchResponseSchema, {
        reset: true,
        status: create(GetStatusResponseSchema, { initialized: true, relayConnected: true }),
        machines: [{
          machineId: "m1", machineName: "A", online: true, local: true,
          her: { enabled: true, running: true, modelReady: true },
        }],
      }));
      await eng.her.leavePlace("bot1", "secret.pdf", "", 7000);
      const pendingOnly = await eng.her.loadReadingPlaces("bot1");
      assert.equal(pendingOnly[herReadingKey("secret.pdf", "")], 7000);
      listFail = false;
      const merged = await eng.her.loadReadingPlaces("bot1");
      assert.equal(merged[herReadingKey("a.md", "s1")], 5000);
      assert.equal(merged[herReadingKey("secret.pdf", "")], 7000);
      setFail = false;
      const places = await eng.her.loadReadingPlaces("bot1");
      assert.equal(places[herReadingKey("a.md", "s1")], 5000);
      assert.equal(places[herReadingKey("secret.pdf", "")], 7000);
      assert.equal(herCalls.filter((c) => c.method === "reading/set").length, 4);
      const before = herCalls.length;
      await eng.her.loadReadingPlaces("bot1");
      assert.equal(herCalls.filter((c) => c.method === "reading/set").length, 4);
      assert.ok(herCalls.length > before);
    } finally {
      eng.stop();
    }

    const her = view("HerAndOfficeView");
    assert.match(her, /if \(this\.previewViewport > 0 && span <= 0\) return HER_READ_END_TEN_THOUSANDTHS;/);
    assert.match(her, /if \(span <= 0\) \{\s*at = HER_READ_END_TEN_THOUSANDTHS;/);
    assert.match(her, /private openHerImages\(images: Array<HerInlineImageDto>, startIndex: number\): void/);
    assert.match(her, /uri: `data:\$\{img\.mimeType\.length > 0 \? img\.mimeType : 'image\/png'\};base64,\$\{img\.base64Data\}`/);
    assert.match(her, /this\.openHerImages\(entry\.item\.images, idx\)/);
    assert.match(her, /ImageLightbox\(\{\s*items: this\.inlineGalleryItems,\s*start: this\.inlineGalleryStart,/);
    assert.match(her, /if \(this\.farFromEnd\) \{/);
    assert.match(her, /this\.farFromEnd = this\.scrollAwayVp > 240;/);
    assert.match(her, /onReachEnd\(\(\) => \{\s*this\.followEnd = true;\s*this\.resetScrollAway\(\);/);
    // GripHoldManager hooks and alignment remain intact.
    assert.match(her, /GripHoldManager\.instance\.subscribe\(\(left: boolean\) => \{/);
    assert.match(her, /Stack\(\{ alignContent: this\.heldLeft \? Alignment\.BottomStart : Alignment\.BottomEnd \}\)/);
  });

  test("P2-20 abilities channel polling, routine running timer/reload, run navigation and routine_not_found", () => {
    const pages = view("HerSubPagesView");
    const controller = fs.readFileSync(path.join(here, "herController.ts"), "utf8");
    assert.match(pages, /private channelsPollTimer: number = -1;/);
    assert.match(pages, /aboutToDisappear\(\): void \{\s*this\.settingsAlive = false;\s*if \(this\.channelsPollTimer >= 0\) \{\s*clearInterval\(this\.channelsPollTimer\);/);
    assert.match(pages, /private syncChannelsPolling\(\): void \{[\s\S]*?this\.channelsPollTimer = setInterval\(\(\) => \{\s*void this\.pollChannelsSummary\(\);\s*\}, 10000\);/);
    assert.match(pages, /this\.activeTab = id;\s*AppStore\.instance\.setPref\('herTab', id\);\s*this\.syncChannelsPolling\(\);/);

    assert.match(controller, /runningSinceMs: line\.kind === "running" && line\.since \? line\.since\.getTime\(\) : 0/);
    assert.match(controller, /err instanceof HerRpcCallError && err\.kind === "routine_not_found"/);
    assert.match(controller, /gone: true/);
    assert.match(controller, /runningSinceMs,[\s\S]*?gone: false/);

    assert.match(pages, /struct HerRoutineDetailPageView \{[\s\S]*?@Prop @Watch\('onHerStateChanged'\) herState/);
    assert.match(pages, /private onHerStateChanged\(\): void \{\s*if \(!this\.alive\) return;[\s\S]*?void this\.reloadDetail\(\);/);
    assert.match(pages, /this\.clockTimer = setInterval\(\(\) => \{[\s\S]*?this\.nowEpochSec = Math\.floor\(Date\.now\(\) \/ 1000\);[\s\S]*?\}, 1000\);/);
    assert.match(pages, /if \(this\.detail\.running && this\.detail\.runningSinceMs > 0\) \{\s*Row\(\) \{\s*Text\(herL\('Running for'\)\)/);
    assert.match(pages, /this\.detail !== null && this\.detail\.gone[\s\S]*?herL\('This Scheduled Task Is Gone'\)/);

    assert.match(pages, /private isFromRoutine\(\): boolean \{[\s\S]*?stack\[stack\.length - 2\]\.kind === 'Routine'/);
    assert.match(pages, /if \(!this\.detail\.routineDeleted && !this\.isFromRoutine\(\)\) \{\s*HermeshSymbol\(/);
    assert.match(pages, /if \(cur !== null && !cur\.routineDeleted && !this\.isFromRoutine\(\)\) \{\s*AppStore\.instance\.pushRoute\(createRouteEntry\('Routine', cur\.routineId\)\);/);
    assert.match(pages, /this\.detail !== null && this\.detail\.gone[\s\S]*?herL\('This Run Is Gone'\)[\s\S]*?herL\('Its scheduled task may have been deleted\.'\)/);
    const actionsStart = pages.indexOf("// Stop (while running), Run Again & Ask Her to Check");
    const actionsEnd = pages.indexOf("if (this.detail.steps.length > 0)", actionsStart);
    const actions = pages.slice(actionsStart, actionsEnd);
    assert.match(actions, /if \(!this\.detail\.routineDeleted && this\.isRoutineRunning\(this\.detail\)\) \{\s*Button\(L\('Stop'\)\)/);
    assert.match(actions, /if \(this\.detail\.outcome === 'failed'\) \{[\s\S]*?if \(!this\.detail\.routineDeleted && !this\.isRoutineRunning\(this\.detail\)\) \{[\s\S]*?Button\(herL\('Run Again'\)\)[\s\S]*?Button\(herL\('Ask %@ to Check', this\.herState\.botName\)\)/);
  });

  test("P2-21 Skills offline/gone/footers, Memory preview routing, environment info and Channels load/footers", () => {
    const pages = view("HerSubPagesView");
    const her = view("HerAndOfficeView");
    const controller = fs.readFileSync(path.join(here, "herController.ts"), "utf8");

    // Skills: offline switches/upload, gone detail, section and upload footers.
    assert.match(pages, /Toggle\(\{ type: ToggleType\.Switch, isOn: s\.enabled \}\)[\s\S]*?\.enabled\(this\.isMachineOnline\(\)\)/);
    assert.match(pages, /\.enabled\(!this\.uploading && this\.isMachineOnline\(\)\)/);
    assert.match(pages, /Text\(herL\('Folders in skills\.paths\.'\)\)/);
    assert.match(pages, /Text\(herL\('Updated with Her\.'\)\)/);
    assert.match(pages, /A skill is a folder with a SKILL\.md, uploaded as a \.zip or \.skill archive from Files\. Her checks its header, then copies it into ~\/\.her\/skills on %@\./);
    assert.match(pages, /Her skipped them; the other skills are not affected\. Once they are fixed, the list updates by itself\./);
    assert.match(pages, /if \(found === null\) \{\s*this\.skillItem = null;\s*this\.detail = null;\s*this\.gone = true;\s*return;/);
    assert.match(pages, /Text\(herL\('This Skill Is Gone'\)\)[\s\S]*?Text\(herL\('It was removed, here or elsewhere\.'\)\)/);
    assert.match(pages, /Her uses it only when you name it\./);
    assert.match(pages, /This skill comes from a folder in skills\.paths\. It can only be turned off here\./);

    // Memory subpage routes by preview kind and catches clear failures.
    assert.match(pages, /const previewKind = herFilePreviewKind\(p\.name, false\);/);
    assert.match(pages, /if \(previewKind === 'system' \|\| previewKind === 'office' \|\| previewKind === 'workbook'\) \{[\s\S]*?openLocalFileWithSystemPreview\(localPath, p\.name, ''\)/);
    assert.match(pages, /if \(previewKind === 'image'\) \{[\s\S]*?pagePreviewImageBase64 = helper\.encodeToStringSync\(raw\)/);
    assert.match(pages, /this\.pagePreviewCodeMode = previewKind === 'code';/);
    assert.match(pages, /eng\.her\.clearMemory\(\)\.then\(\(\) => \{[\s\S]*?\}\)\.catch\(\(err: Error\) => \{/);

    // Environment chooser/page carries platform, data hint and grant note.
    assert.match(controller, /platform: m\.status\?\.platform \?\? "",/);
    assert.match(controller, /herData: \(m\.status\?\.her\?\.data \?\? m\.her\?\.data\) === true,/);
    assert.match(pages, /EnvironmentBadgeView\(\{\s*platform: m\.platform,\s*machineName: m\.machineName,/);
    assert.match(pages, /if \(m\.herData\) \{\s*Text\(L\('Her’s data from before is still here'\)\)/);
    assert.match(pages, /Text\(L\('Her can use all your computers: start coding agents in any project, read their sessions and answer them\. This doesn’t expire\. Turn Her off to end it\.'\)\)/);
    assert.match(her, /platform: m\.platform\.length > 0 \? m\.platform : this\.machinePlatformForId\(m\.machineId\)/);
    assert.match(her, /if \(m\.herData\) \{\s*Text\(L\('Her’s data from before is still here'\)\)/);

    // Channels: do not show Available before initial load; place footers and catches.
    assert.match(pages, /if \(this\.channelsView !== null\) \{\s*if \(this\.channelsView\.accounts\.length > 0\) \{/);
    assert.match(pages, /if \(this\.channelsView\.accounts\.length > 0\) \{\s*Text\(herL\('Available'\)\)/);
    assert.match(pages, /\} else if \(this\.channelError\.length > 0\) \{\s*Text\(this\.channelError\)/);
    assert.match(pages, /Text\(\s*herL\(\s*'Her ignores everything a blocked person sends in %@\.',/);
    assert.match(pages, /Text\(channelPlaceClearNote\(this\.place\.isGroup, this\.accountKind\)\)/);
    assert.match(pages, /setChannelPlacePaused\(this\.accountId, this\.placeId, !isOn\)\.then\(\(\) => \{\s*this\.loadPlace\(\);\s*\}\)\.catch/);
    assert.match(pages, /setChannelPersonBlocked\(this\.accountId, person\.id, !person\.blocked\)[\s\S]*?\.catch/);
    assert.match(pages, /clearChannelPlace\(this\.accountId, this\.placeId\)\.then\(\(\) => \{[\s\S]*?\.catch/);
  });

  test("P2-22 LiveBrowser URL/retry/anchor zoom, ConnectModal inline validation/icons and SearchKey about/draft", () => {
    const pages = view("HerSubPagesView");
    assert.match(pages, /name: this\.displayUrl\(\)\.startsWith\('https:\/\/'\) \? 'lock\.fill' : 'globe'/);
    assert.match(pages, /private startTab\(\): string \| undefined \{[\s\S]*?if \(this\.activeTab\.length > 0\) return this\.activeTab;[\s\S]*?return this\.initialTab\.length > 0 \? this\.initialTab : undefined;/);
    assert.match(pages, /const started = await eng\.her\.startLiveBrowser\(\s*this\.effectiveSessionId\(\),\s*this\.startTab\(\)/);
    assert.match(pages, /this\.errorText = '';\s*this\.resetZoom\(\);\s*this\.startStream\(\);/);
    assert.match(pages, /centerX: this\.zoomAnchorSet \? this\.zoomAnchorX : this\.canvasWidthVp \/ 2,\s*centerY: this\.zoomAnchorSet \? this\.zoomAnchorY : this\.canvasHeightVp \/ 2,/);
    assert.match(pages, /this\.zoomAnchorX = ev\.pinchCenterX;\s*this\.zoomAnchorY = ev\.pinchCenterY;\s*this\.zoomAnchorSet = true;/);
    assert.match(pages, /const ax = this\.zoomAnchorSet \? this\.zoomAnchorX : cx;\s*const ay = this\.zoomAnchorSet \? this\.zoomAnchorY : cy;/);
    assert.match(pages, /private resetZoom\(\): void \{[\s\S]*?this\.zoomScale = 1\.0;[\s\S]*?this\.zoomAnchorSet = false;/);

    assert.match(pages, /private addressProblem\(\): string \{[\s\S]*?herL\('Enter an address that starts with https:\/\/\.'\)[\s\S]*?herL\('Only http and https addresses work\.'\)/);
    assert.match(pages, /if \(this\.addressProblem\(\)\.length > 0\) \{\s*Text\(this\.addressProblem\(\)\)\s*\.fontSize\(12\)\s*\.fontColor\(this\.palette\.danger\)/);
    assert.match(pages, /herL\('Connectors that run as a command are added on the Mac\.'\)/);
    assert.match(pages, /\.enabled\(\s*!this\.busy &&\s*this\.urlInput\.trim\(\)\.length > 0 &&\s*this\.addressProblem\(\)\.length === 0\s*\)/);
    assert.match(pages, /\} else if \(this\.step === 'intro'\) \{\s*HerConnectorTileView\(\{/);
    assert.match(pages, /\} else if \(this\.step === 'token'\) \{\s*HerConnectorTileView\(\{/);
    assert.match(pages, /\} else \{\s*HermeshSymbol\(\{\s*name: 'xmark\.circle\.fill',/);

    assert.match(pages, /case 'exa':\s*return herL\('Works without a key\. With one it uses your own credit, at higher limits\.'\);/);
    assert.match(pages, /case 'bocha':\s*return herL\('A search service for Chinese content\.'\);/);
    assert.match(pages, /if \(searchKeySheetAbout\(this\.keyTarget\.id\)\.length > 0\) \{\s*Text\(searchKeySheetAbout\(this\.keyTarget\.id\)\)/);
    assert.match(pages, /Text\(herL\('Kept in the credential store on %@\.', this\.herState\.machineName\)\)/);
    const saveStart = pages.indexOf("private async saveAndTestKey()");
    const saveEnd = pages.indexOf("private async confirmRemoveKey()", saveStart);
    const save = pages.slice(saveStart, saveEnd);
    assert.ok(
      save.indexOf("this.keyDraft = '';") >= 0 &&
      save.indexOf("this.keyDraft = '';") < save.indexOf("eng.her.setWebSearchKey"),
    );
  });

  test("P2-23 Settings environment rows bind the shared machine menu with remote desktop", () => {
    const account = view("AccountSettingsAndSheetsView");
    const env = view("EnvironmentsGrantsAccountView");
    const menu = view("MachineMenu");
    const start = account.indexOf("  renderEnvironmentRow(m: MachineDto) {");
    const row = account.slice(start, account.indexOf("// Route 1.2", start));
    assert.match(row, /\.bindContextMenu\(MachineMenuItems\(m, false, false\), ResponseType\.LongPress\)/);
    assert.match(account, /import \{ MachineMenuItems \} from '\.\/MachineMenu';/);
    assert.match(menu, /MenuItem\(\{ content: L\('Remote Desktop'\) \}\)/);
    assert.match(menu, /Menu\(\) \{\s*if \(m\.online && machineSupportsRemoteDesktop\(m\)\)/);
    assert.match(env, /export \{ MachineMenuItems, launchRemoteDesktopForMachine, machineSupportsRemoteDesktop \};/);
  });

  test("P2-24 project capability gates, isRepo and grantsReaching reach footer", () => {
    const sheets = view("AccountSettingsAndSheetsView");
    const env = view("EnvironmentsGrantsAccountView");
    const index = fs.readFileSync(path.join(here, "index.ts"), "utf8");

    const addProject = index.slice(index.indexOf("  async addProject("), index.indexOf("  async saveProjectConfig("));
    assert.match(addProject, /namesInAnyScript\(machine\)/);
    assert.doesNotMatch(addProject, /taken,\s*true\)/);

    assert.doesNotMatch(sheets, /namesInAnyScript \?\? true/);
    assert.match(sheets, /private anyScriptNames\(\): boolean \{\s*return this\.currentMachine\(\)\?\.namesInAnyScript === true;/);
    assert.match(sheets, /if \(this\.currentMachine\(\)\?\.abilities\.includes\('project_groups'\) === true\) \{\s*Row\(\) \{\s*Divider\(\)\s*\.strokeWidth\(0\.5\)/);
    assert.match(sheets, /if \(!\(this\.currentMachine\(\)\?\.abilities\.includes\('project_group_root'\) === true\)\) \{\s*return;\s*\}/);
    assert.match(sheets, /this\.nestedReposCount >= 2 &&\s*this\.currentMachine\(\)\?\.abilities\.includes\('project_group_root'\) === true/);
    assert.match(sheets, /private reachAllLabels\(\): Array<string> \{[\s\S]*?grantsReaching\([\s\S]*?if \(reaching\[i\]\.all\) out\.push\(reaching\[i\]\.label\)/);
    assert.match(sheets, /private reachNamedLabels\(\): Array<string> \{[\s\S]*?grantsReaching\([\s\S]*?if \(!reaching\[i\]\.all\) out\.push\(reaching\[i\]\.label\)/);
    assert.match(sheets, /L\(\s*'%@ may use every project on this machine, so this one too once it’s added\.',\s*formatReachLabels\(this\.reachAllLabels\(\)\)/);
    assert.match(sheets, /L\(\s*'%@ may use a project called “%@”, so this folder too once it’s added\.',\s*formatReachLabels\(this\.reachNamedLabels\(\)\),\s*this\.projectIdInput\.trim\(\)/);
    assert.match(sheets, /'Agents call it “%@”: another project here is called “%@”\.'/);

    assert.doesNotMatch(env, /repoUrl\.length/);
    assert.match(env, /badge: p\.isRepo \|\| p\.useWorktree \? 'git' : ''/);
    assert.match(env, /this\.mustProject\(\)\.isRepo \|\| this\.mustProject\(\)\.useWorktree/);
    assert.match(env, /if \(this\.findMachine\(\)\?\.abilities\.includes\('project_groups'\) === true\) \{\s*Button\(\{ type: ButtonType.Normal, stateEffect: true \}\) \{\s*Row\(\{ space: 8 \}\) \{\s*HermeshSymbol\(\{\s*name: 'square\.stack\.3d\.up'/);
    assert.match(env, /!this\.mustProject\(\)\.useWorktree &&\s*!this\.mustProject\(\)\.isRepo &&\s*this\.findMachine\(\)\?\.abilities\.includes\('project_group_in_place'\) === true/);

    const base = {
      clientId: "",
      grantId: "",
      label: "",
      online: false,
      expiresAtText: "",
      machinesScope: "",
      projectsScope: "",
      agentsScope: "",
      custodian: "",
      revoked: false,
      herMachineId: "",
      fingerprint: "",
      lastSeenSec: 0,
      daysLeft: 0,
      hasSpec: true,
      machineIds: ["*"],
      projectIds: ["*"],
    };
    const reaching = grantsReaching(
      [
        { ...base, clientId: "her", label: "Her" },
        { ...base, clientId: "grok", label: "Grok", machineIds: ["m1"], projectIds: ["relay"] },
        { ...base, clientId: "other", label: "Other", machineIds: ["m2"] },
        { ...base, clientId: "revoked", label: "Revoked", revoked: true },
        { ...base, clientId: "pending", label: "Pending", hasSpec: false },
      ],
      "m1",
      "relay",
    );
    assert.deepEqual(reaching.map((g) => [g.label, g.all]), [["Her", true], ["Grok", false]]);
    assert.deepEqual(grantsReaching([{ ...base, label: "Named", projectIds: ["named"] }], "m1", ""), []);
  });

  test("P2-25 folder browser homeFullPath/Windows paths, screenWay capability, stale provider failure and AvcDecoder stop", () => {
    const sheets = view("AccountSettingsAndSheetsView");
    const env = view("EnvironmentsGrantsAccountView");
    const menu = view("MachineMenu");
    const index = fs.readFileSync(path.join(here, "index.ts"), "utf8");
    const dts = fs.readFileSync(path.join(here, "hermesh_sdk.d.ts"), "utf8");
    const cpp = fs.readFileSync(path.join(appDir, "entry/src/main/cpp/screen_napi.cpp"), "utf8");

    // Shared folder helpers come from core and are re-exported by the Harmony SDK.
    assert.match(index, /export \{\s*folderCrumbs,\s*folderName,\s*isUnchoosableFolderRoot,\s*joinFolderPath,\s*normalizeBrowserPath,\s*type FolderCrumb,\s*\} from "@hermesh\/core\/machines";/);
    assert.match(index, /fullPath: res\.fullPath/);
    assert.match(index, /return cleanParent\.length > 0 \? joinFolderPath\(cleanParent, name\) : name;/);
    assert.match(dts, /export declare function folderCrumbs\(shown: string, fullPath\?: string, homeFullPath\?: string\): FolderCrumb\[\];/);
    assert.deepEqual(
      folderCrumbs("~", "/Users/me").map((c) => [c.label, c.path]),
      [["/", "/"], ["Users", "/Users"], ["~", "~"]],
    );
    assert.deepEqual(
      folderCrumbs("~/Projects", "/vol3/1000/Projects", "/Users/me").map((c) => c.path),
      ["/", "/Users", "~", "~/Projects"],
    );
    assert.deepEqual(
      folderCrumbs("~", "C:\\Users\\me").map((c) => [c.label, c.path]),
      [["C:\\", "C:\\"], ["Users", "C:\\Users"], ["~", "~"]],
    );
    assert.equal(normalizeBrowserPath(" D:\\ "), "D:\\");
    assert.equal(joinFolderPath("D:\\", "code"), "D:\\code");
    assert.equal(isUnchoosableFolderRoot("C:\\"), true);

    assert.match(sheets, /@State homeFullPath: string = '';/);
    assert.match(sheets, /if \(listing\.path === '~' && listing\.fullPath\.length > 0\) \{\s*this\.homeFullPath = listing\.fullPath;\s*\}/);
    assert.match(sheets, /const crumbs = folderCrumbs\(clean, fullPath, homeFullPath\);/);
    assert.match(sheets, /buildFolderBreadcrumbs\(shown, full, this\.homeFullPath\)/);
    assert.match(sheets, /private pathPlaceholder\(\): string \{[\s\S]*?startsWith\('windows'\)[\s\S]*?return 'C:\\\\code\\\\my-app';[\s\S]*?return '\/path\/to\/my-app';/);
    assert.match(sheets, /TextInput\(\{ text: this\.typedPathDraft, placeholder: this\.pathPlaceholder\(\) \}\)/);
    assert.doesNotMatch(sheets, /placeholder: '~\/code\/my-app'/);
    assert.match(sheets, /const next: string = normalizeBrowserPath\(this\.typedPathDraft\);/);
    assert.match(sheets, /if \(parentFolderPath\(this\.browsePath\) !== this\.browsePath\) \{/);
    assert.match(sheets, /const win = \/\^\(\[A-Za-z\]:\)\[\\\\\/\]\*\(\.\*\)\$\/\.exec\(clean\);/);

    // Screen way maps into MachineDto and counts as a remote desktop capability.
    assert.match(index, /screenWay: m\.status\?\.screen\?\.way \?\? "",/);
    assert.match(dts, /screenWay: string;/);
    assert.match(menu, /return !m\.local && \(m\.screenAvailable \|\| m\.screenWay\.length > 0 \|\| m\.screenOff \|\| m\.screenError\.length > 0\);/);
    const eng = HermeshEngine.createLive({
      async unary(): Promise<ArrayBuffer> {
        return new ArrayBuffer(0);
      },
      openStream(): number { return 1; },
      closeStream(): void {},
    });
    try {
      const snapshot = eng.applyWatchEvent(create(WatchResponseSchema, {
        reset: true,
        machines: [create(MachineSchema, {
          machineId: "m1",
          machineName: "Box",
          online: true,
          status: create(MachineStatusSchema, {
            screen: create(ScreenStatusSchema, { way: "wlroots" }),
          }),
        })],
      }));
      assert.equal(snapshot.machines[0].screenWay, "wlroots");
    } finally {
      eng.stop();
    }

    // A failed update no longer leaves its old detail once the tool was updated by hand.
    assert.match(
      env,
      /activeOperationPhase === 'failed' &&\s*this\.mustProvider\(\)\.activeOperationDetail\.length > 0 &&\s*\(hasProviderUpdate\([\s\S]*?\) \|\|\s*this\.mustProvider\(\)\.activeOperationAction !== 'update'\)/,
    );

    // stop() keeps the first-frame callback so an SPS change before the first frame still reports it.
    const stop = cpp.slice(cpp.indexOf("void stop()"), cpp.indexOf("};\n\nstatic std::string urlEncode"));
    assert.ok(stop.length > 0);
    assert.doesNotMatch(stop, /onFirstFrame\s*=\s*nullptr/);
    assert.match(stop, /OH_VideoDecoder_Stop\(dec\);\s*OH_VideoDecoder_Destroy\(dec\);/);
  });
});

test("Harmony TodoSpine renders the projected checklist and ignores incomplete or obsolete snapshots", () => {
  const source = fs.readFileSync(path.join(etsRootDir, "views/SessionDetailView.ets"), "utf8");
  const methods = source.slice(source.indexOf("  private todoSpineWindow()"), source.indexOf("  private archivedBannerText()"));
  const pane = runInNewContext(stripTypeScriptTypes(`class Pane { ${methods} } new Pane()`));
  const project = (statuses: string[]) => projectRichSessionDetail(create(SessionProjectionSchema, {
    session: { sessionId: "s", status: SessionStatus.RUNNING, activeRunId: "r" },
    items: [{ itemId: "todo", runId: "r", kind: TurnItemKind.TODO_LIST,
      todoSteps: statuses.map((status, i) => ({ text: `Step ${i}`, status })) }],
  }), emptyWorld);
  pane.detail = project(["completed", "skipped", "in_progress", "in_progress", "failed", "pending"]);
  const rows = pane.visibleTodoSteps();
  assert.equal(rows.length, 6);
  assert.equal(rows[2].text, "Step 2");
  assert.equal(rows[2].index, 2);
  assert.equal(rows[2].total, 6);
  assert.equal(rows[2].rail, "first");
  assert.equal(rows[3].rail, "last");
  assert.deepEqual(Array.from(rows, (row: { active: boolean }) => row.active), [false, false, true, true, true, false]);
  pane.detail = project(["completed", "pending", "pending"]);
  assert.equal(pane.visibleTodoSteps()[1].active, true);
  for (const detail of [null, undefined, {}, project([]), { todos: null, todoWindow: null },
    { todos: [{}], todoWindow: { visible: [{ content: "old" }] } },
    { todoWindow: { all: {}, active: [] } }, { todoWindow: { total: 1, all: [null], active: [] } },
    { todoWindow: { total: 1, all: [{ index: 0, text: "x", status: "pending" }] } }]) {
    pane.detail = detail;
    assert.equal(pane.visibleTodoSteps().length, 0);
  }
});

test("Her progress handles incomplete tools, missing agents and unloaded history without rendering side effects", () => {
  const controller = Object.create(HerController.prototype);
  const view = { entries: [], agents: [], info: {}, before: "a/i1" };
  const agent = { id: "a", call_id: "call", name: "helper", status: "running", since: 1, view };
  controller.activeSessionView = () => ({ entries: [], agents: [agent], info: {} });
  controller.loadingAgentHistoryIds = new Set();
  let loads = 0;
  controller.loadEarlierHistory = () => { loads++; };
  assert.equal(controller.getProgressAgentDetail("gone"), null);
  assert.equal(controller.getProgressAgentDetail("a")?.hasEarlierSteps, true);
  assert.equal(loads, 0);
  const rows = controller.mapStepsToRows([{ kind: "work", key: "w", items: [
    { kind: "tool", key: "t", tool: { category: "read", title: "Read", state: "done", result: {} } },
  ] }]);
  assert.equal(rows[1].inputText, "");
  assert.equal(rows[1].outputText, "");
  controller.activeSessionView = () => ({
    entries: [], agents: [{ ...agent, view: null }, { ...agent, id: "b", call_id: "other" }],
  });
  assert.equal(controller.getProgressAgentDetail("a"), null);
  assert.equal(controller.getProgressPosts().length, 1);
  assert.equal(controller.getProgressPosts()[0].agentId, "b");
});

describe("Harmony session quota strip", () => {
  const now = 1_800_000_000;
  function machine(name: string, used: number[], observed = now, disabled = false) {
    return create(MachineSchema, {
      machineId: String(observed),
      status: { agents: [{
        name, available: true, disabled,
        limits: {
          observedAt: { seconds: BigInt(observed) },
          windows: used.map((usedPercent, i) => ({
            usedPercent, minutes: 300,
            group: name === "antigravity" ? ["Gemini", "Other"][i] : "",
            resetsAt: { seconds: BigInt(now + 600 * (i + 1)) },
          })),
        },
      }] },
    });
  }

  test("Her selects only the latest delegated card with a matching agent quota", () => {
    const her = fs.readFileSync(path.join(etsRootDir, "views/HerAndOfficeView.ets"), "utf8");
    const code = her.slice(her.indexOf("class HerConversationSource"), her.indexOf("// --- Main Exported"));
    const source = runInNewContext(stripTypeScriptTypes(code + "\nnew HerConversationSource()"));
    const card = (key: string, agent: string) => ({ kind: "session", key, delegatedSession: { agent } });
    const codex = { agent: "codex", left: 80 };
    const claude = { agent: "claude", left: null };
    source.sync([card("old", "codex"), card("middle", "claude"), card("latest", " Codex "),
      card("other", "unmatched"), card("blank", ""), { kind: "bot", key: "reply" }]);
    assert.equal(source.latestQuota([codex, claude]).key, "latest");
    assert.equal(source.latestQuota([claude, codex]).item, codex);
    assert.equal(source.latestQuota([claude]).key, "middle", "unknown quota still has a grey ring");
    assert.equal(source.latestQuota([]), null);
    const refreshed = { ...codex, left: 20 };
    assert.equal(source.latestQuota([refreshed]).item, refreshed);
    source.sync([card("old", "codex")]);
    assert.equal(source.latestQuota([claude]), null);
    assert.equal(source.latestQuota([codex]).key, "old");
    source.sync([]);
    assert.equal(source.latestQuota([codex]), null);
  });

  test("remaining thresholds, sentinel, multiple windows and resets", () => {
    for (const [used, left, low] of [[0, 100, false], [79, 21, false], [80, 20, true], [100, 0, true]] as const) {
      const item = quotaItem(computeAgentLimits([machine("claude", [used])], now)[0]);
      assert.equal(item.left, left);
      assert.equal(item.low, low);
    }
    const empty = computeAgentLimits([machine("codex", [])], now)[0];
    assert.equal(empty.lowestLeftPercent, 101);
    assert.equal(quotaItem(empty).left, null);
    const machines = [machine("codex", [65, 25])];
    assert.equal(quotaItem(computeAgentLimits(machines, now)[0]).left, 35);
    assert.equal(quotaItem(computeAgentLimits(machines, now + 600)[0]).left, 75);
    assert.equal(quotaItem(computeAgentLimits(machines, now + 1200)[0]).left, null);
  });

  test("stable order, latest machine, model groups, disabled and unsupported agents", () => {
    const cards = quotaCards(computeAgentLimits([
      machine("antigravity", [20, 88]), machine("codex", [60]), machine("claude", [1]),
      machine("claude", [98], now - 1), machine("codex", [100], now + 1, true),
      machine("gemini", []), machine("glm", []), machine("deepseek", []),
    ], now));
    assert.deepEqual(cards.map(c => [c.agent, quotaItem(c).left]), [
      ["claude", 99], ["codex", 40], ["antigravity", 12],
    ]);
  });

  test("empty quota snapshots request discovery on foreground and render the first Watch result", async t => {
    t.mock.timers.enable({ apis: ["Date", "setInterval"], now: now * 1000 });
    const controller = new AgentLimitsController();
    const updates: AgentQuotaDto[][] = [];
    const leave = controller.subscribe(items => updates.push(items));
    let calls = 0;
    const machines: ReturnType<typeof machine>[] = [];
    const source = {
      getAgentLimits: () => computeAgentLimits(machines, Date.now() / 1000),
      refreshAgentLimits: async () => { calls++; },
    };
    const world = { machines: [{ online: true, local: false }] };
    controller.sync(source, "a", false, world);
    controller.sync(source, "a", true, { machines: [] });
    assert.equal(calls, 0);
    controller.sync(source, "a", true, world);
    assert.equal(calls, 1);
    await controller.refresh(false);
    t.mock.timers.tick(90_000);
    assert.equal(calls, 1);
    t.mock.timers.tick(30_000);
    assert.equal(calls, 2);
    machines.push(machine("codex", [25], now + 120));
    controller.sync(source, "a", true, { ...world });
    assert.deepEqual(updates.map(items => items.map(item => item.left)), [[], [75]]);
    leave();
  });

  test("a partial reset triggers a check even on fresh data and failure preserves the other window", async t => {
    t.mock.timers.enable({ apis: ["Date", "setInterval"], now: now * 1000 });
    const controller = new AgentLimitsController();
    const report = machine("codex", [95, 35]);
    report.status!.agents[0].limits!.windows[0].resetsAt!.seconds = BigInt(now + 30);
    let calls = 0;
    controller.sync({
      getAgentLimits: () => computeAgentLimits([report], Date.now() / 1000),
      refreshAgentLimits: async () => {
        calls++;
        throw new Error("offline");
      },
    }, "a", true, { machines: [{ online: false, local: true }] });
    const values: (number | null)[] = [];
    const leave = controller.subscribe(items => values.push(items[0].left));
    assert.equal(calls, 0);
    t.mock.timers.tick(30_000);
    assert.equal(calls, 1);
    await controller.refresh(false);
    t.mock.timers.tick(30_000);
    assert.deepEqual(values, [5, 65]);
    leave();
  });

  test("two panes share polling, Watch drives changes, background and owner changes isolate state", async t => {
    t.mock.timers.enable({ apis: ["Date", "setInterval"], now: now * 1000 });
    const controller = new AgentLimitsController();
    const world = { machines: [{ online: true, local: false }] };
    let calls = 0;
    let reads = 0;
    let machines = [machine("claude", [20], now - 121)];
    const source = {
      getAgentLimits: () => {
        reads++;
        return computeAgentLimits(machines, Date.now() / 1000);
      },
      refreshAgentLimits: async () => { calls++; },
    };
    controller.sync(source, "a", true, world);
    const updates: AgentQuotaDto[][] = [];
    const leaveHer = controller.subscribe(items => updates.push(items));
    const leaveSession = controller.subscribe(() => {});
    await controller.refresh(true);
    assert.equal(calls, 1);
    controller.sync(source, "a", true, { ...world });
    t.mock.timers.tick(90_000);
    assert.equal(calls, 1);
    assert.equal(updates.length, 1);
    assert.equal(updates[0][0].left, 80);
    t.mock.timers.tick(30_000);
    assert.equal(calls, 2);
    await controller.refresh(false);
    machines = [machine("claude", [85], now + 120)];
    controller.sync(source, "a", true, { ...world });
    assert.equal(updates.at(-1)?.[0].left, 15);
    controller.sync(source, "a", false, world);
    const paused = reads;
    t.mock.timers.tick(240_000);
    assert.equal(reads, paused);
    machines = [machine("codex", [])];
    controller.sync(source, "b", false, world);
    assert.deepEqual(updates.at(-1), []);
    controller.sync(source, "b", true, world);
    assert.equal(updates.at(-1)?.[0].agent, "codex");
    assert.equal(calls, 3);
    leaveHer();
    leaveSession();
    const stopped = reads;
    t.mock.timers.tick(240_000);
    assert.equal(reads, stopped);
  });
});

describe("Audit high-priority parity fixes (items 1-8)", () => {
  const harmonyRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
  const readHarmony = (rel: string): string => fs.readFileSync(path.join(harmonyRoot, rel), "utf8");

  test("Item 1: expected non-firstSetup biometric cancel falls back to signing modal instead of orphaning RPC", async () => {
    const appModel = readHarmony("entry/src/main/ets/model/AppModel.ets");
    const methods = appModel.slice(
      appModel.indexOf("      (batch: SigningBatchDto) => {"),
      appModel.indexOf("  async confirmOwnerBiometric"),
    );
    const signBatchWithHuks = async () => {
      throw new Error("authentication failed (12500003)");
    };
    const q = runInNewContext(stripTypeScriptTypes(`
      class Queue {
        signingBatch = null; signingQueue = []; silentSigningBatch = null;
        joinMatchOverlay = null; signingBusy = false; setupCancelled = false;
        signingError = ''; e2eAllowNoPin = false; privacy = false;
        problems = []; rejected = []; submitted = 0;
        notify() {}
        showProblem(msg) { this.problems.push(msg); }
        setPrivacyScreen(value) { this.privacy = value; return true; }
        engine = {
          rejectSigningBatch: async (ids) => { this.rejected.push(ids); },
          getSigningPayloads: () => [{ id: "1", message: new Uint8Array(1), createRootKey: false }],
          computeBatchJoinMatch: () => null,
          submitSignatures: async () => { this.submitted++; }
        };
        bind(eng) { eng.startWatching(
        ${methods}
      }
      const q = new Queue();
      q.bind({ startWatching(push, cancel) { q.push = push; q.cancel = cancel; } });
      q;
    `), { DEBUG: false, signBatchWithHuks, L: String, Error }) as {
      signingBatch: { batchId?: string } | null;
      signingError: string;
      privacy: boolean;
      problems: string[];
      rejected: string[][];
      push(batch: object): void;
    };
    q.push({ batchId: "pair-1", requestIds: ["r1"], refusalError: "", firstSetup: false, expected: true });
    await new Promise((r) => setTimeout(r, 0));
    assert.equal(q.signingBatch?.batchId, "pair-1", "must fall back to visible signing sheet");
    assert.equal(q.signingError, "", "user cancel shows sheet cleanly without raw error code");
    assert.equal(q.problems.length, 0);
    assert.equal(q.rejected.length, 0);
    assert.equal(q.privacy, true);
  });

  test("Item 2 & 4 & 5: Her command connector owner-only bypass, proposal edit preserves attachments/quotes, and machineFilter slices after filtering", async () => {
    const herCtrl = readHarmony("sdk/herController.ts");
    assert.match(herCtrl, /setHerCommandConnector\([\s\S]*?parsed\?\.askedBy === "owner"/);

    // Item 4: actOnProposal edit sends attachments & quotes
    let sentEdit: unknown = null;
    const liveEng = HermeshEngine.createLive({
      async unary(method, body) {
        if (method.endsWith("UpdateProposal")) {
          sentEdit = fromBinary(UpdateProposalRequestSchema, body);
          const resp = toBinary(UpdateProposalResponseSchema, create(UpdateProposalResponseSchema, {}));
          return resp.buffer.slice(resp.byteOffset, resp.byteOffset + resp.byteLength) as ArrayBuffer;
        }
        return new ArrayBuffer(0);
      },
      openStream() { return 1; },
      closeStream() {},
    });
    try {
      await liveEng.actOnProposal(
        "m1",
        "s1",
        "p1",
        2,
        "edit",
        "updated",
        [{ blobSha256: "abc", name: "a.png", mimeType: "image/png", sizeBytes: 42 }],
        [{ itemId: "i1", own: false, text: "quoted", partial: true, note: "n", mark: false, side: false }],
      );
      const req = sentEdit as ReturnType<typeof fromBinary<typeof UpdateProposalRequestSchema>>;
      assert.equal(req.change.case, "edit");
      if (req.change.case === "edit") {
        assert.equal(req.change.value.text, "updated");
        assert.equal(req.change.value.attachments.length, 1);
        assert.equal(req.change.value.attachments[0]?.blobSha256, "abc");
        assert.equal(req.change.value.quotes.length, 1);
        assert.equal(req.change.value.quotes[0]?.itemId, "i1");
      }
    } finally {
      liveEng.stop();
    }

    // Item 5: machineFilter filters BEFORE section initial limit (8)
    const nowSec = Math.floor(Date.now() / 1000);
    const sessions = [];
    for (let i = 0; i < 10; i++) {
      sessions.push(
        create(SessionSchema, {
          sessionId: `m1-s${i}`,
          machineId: "m1",
          projectId: "proj",
          agent: "claude",
          title: `M1 ${i}`,
          status: SessionStatus.IDLE,
          updatedAt: create(TimestampSchema, { seconds: BigInt(nowSec - i) }),
          createdAt: create(TimestampSchema, { seconds: BigInt(nowSec - i) }),
        }),
      );
    }
    sessions.push(
      create(SessionSchema, {
        sessionId: "m2-s0",
        machineId: "m2",
        projectId: "proj",
        agent: "claude",
        title: "M2 older than top 8",
        status: SessionStatus.IDLE,
        updatedAt: create(TimestampSchema, { seconds: BigInt(nowSec - 100) }),
        createdAt: create(TimestampSchema, { seconds: BigInt(nowSec - 100) }),
      }),
    );
    const mWorld = {
      ...emptyWorld,
      loaded: true,
      machines: [
        create(MachineSchema, { machineId: "m1", machineName: "M1", online: true }),
        create(MachineSchema, { machineId: "m2", machineName: "M2", online: true }),
      ],
      sessions,
    };
    const m2Sections = projectSessionSections(
      mWorld,
      { grouping: "status", sort: "default", nest: true, showArchived: false, machineFilter: "m2" },
      new Set(),
      new Set(),
      new Set(),
    );
    const m2Rows = m2Sections.flatMap((s) => s.rows);
    assert.equal(m2Rows.length, 1);
    assert.equal(m2Rows[0]?.sessionId, "m2-s0");
  });

  test("Item 3, 6, 7, 8: collaborator gating, folder browser tooOld fallback, provider refresh/replace key, and Her archive check", () => {
    const detail = readHarmony("entry/src/main/ets/views/SessionDetailView.ets");
    assert.match(detail, /private answersReadOnly\(\): boolean/);
    assert.match(detail, /private isCollaboratorOffline\(\): boolean/);
    assert.match(detail, /Your answer waits for %@ to confirm it\./);
    assert.match(detail, /startEditingProposalInComposer\(prop\)/);
    assert.match(detail, /canRun: !this\.isSharedSession\(\) && this\.detail\?\.session\?\.status !== 'archived'/);

    const sheets = readHarmony("entry/src/main/ets/views/AccountSettingsAndSheetsView.ets");
    assert.match(sheets, /const tooOld: boolean = needsUpdate\(this\.currentMachine\(\)\?\.methods, 'ListFolders', this\.browserError\);[\s\S]*?if \(this\.browserOpen && !tooOld\)/);

    const subPages = readHarmony("entry/src/main/ets/views/HerSubPagesView.ets");
    assert.match(subPages, /if \(!this\.providerRow\.isPlan \|\| this\.providerRow\.dynamicModels\)/);
    assert.match(subPages, /this\.replaceError = err instanceof Error \? err\.message : String\(err\)/);

    const herView = readHarmony("entry/src/main/ets/views/HerAndOfficeView.ets");
    assert.match(herView, /eng\.checkSessionArchive\(mid, sid\)/);
    assert.match(herView, /ArchiveConfirmModal\(\{/);
  });

  test("Audit medium-priority batch 1 (items 9-16): wide Her reader, bg scroll anchor, side chat model/effort, rewind/fork, failure recovery, multi-repo git, drag/migration rows", () => {
    const herView = readHarmony("entry/src/main/ets/views/HerAndOfficeView.ets");
    assert.match(herView, /this\.wideLayout && this\.previewSheetOpen/);
    assert.match(herView, /her-reading-side-pane/);

    const detail = readHarmony("entry/src/main/ets/views/SessionDetailView.ets");
    assert.match(detail, /onBackgroundEpochChanged/);
    assert.match(detail, /text === '\/rewind'/);
    assert.match(detail, /getCheckpointDiffStat/);
    assert.match(detail, /Try another Agent/);
    assert.match(detail, /this\.detail\.session\.gitMembers\.length > 0/);
    assert.match(detail, /jumpToMainQuote:/);

    const side = readHarmony("entry/src/main/ets/views/SideChatPanel.ets");
    assert.match(side, /renderSideModelPickerModal/);
    assert.match(side, /this\.sideIsWorking\(\) && this\.sideId\.length > 0/);
    assert.match(side, /this\.jumpToMainQuote\(q\.itemId, q\.text\)/);

    const actions = readHarmony("entry/src/main/ets/views/SessionActions.ets");
    assert.match(actions, /inspectSessionsGit\(\[row\.sessionId\]/);
    assert.match(actions, /this\.searchExcerpt\.trim\(\)\.length > 0/);
    assert.match(actions, /this\.actionMenuRow\.gitMembers\.length > 0/);

    const appModel = readHarmony("entry/src/main/ets/model/AppModel.ets");
    assert.match(appModel, /if \(section\.grouping === 'pinned' && !source\.pinned\)/);

    const drawer = readHarmony("entry/src/main/ets/views/SidebarView.ets");
    assert.match(drawer, /incomingMigrationsFor\(item\.section\.key\)/);
    assert.match(drawer, /Moving to “%@”…/);
    assert.match(drawer, /onDragEnter/);
  });

  test("Audit medium-priority batch 2 (items 17-25): Continue On gating, quote gating & Her owner marks, mcp/config/browser live events, Her provider states, waiting update fix, forSession, disabled agents, deep link errors & system Share", () => {
    const actions = readHarmony("entry/src/main/ets/views/SessionActions.ets");
    assert.match(actions, /continueOnMenuState\(row\.sessionId\)/);
    assert.match(actions, /migrate_expand/);

    const md = readHarmony("entry/src/main/ets/render/MarkdownView.ets");
    assert.match(md, /@Prop allowQuote: boolean = true;/);
    const detail = readHarmony("entry/src/main/ets/views/SessionDetailView.ets");
    assert.match(detail, /private canQuoteInSession\(\): boolean/);
    assert.match(detail, /The message this replies to isn’t here anymore/);

    const herCtrl = readHarmony("sdk/herController.ts");
    assert.match(herCtrl, /handle\.rpc\.on\("mcp\/changed"/);
    assert.match(herCtrl, /handle\.rpc\.on\("config\/changed"/);
    assert.match(herCtrl, /handle\.rpc\.on\("browser\/changed"/);

    const env = readHarmony("entry/src/main/ets/views/EnvironmentsGrantsAccountView.ets");
    assert.match(env, /L\('Confirm in Chat'\)/);
    assert.match(env, /L\('Install Chat'\)/);
    assert.match(env, /s\.status === 'running' \|\| s\.status === 'waiting'/);
    assert.match(env, /shareText\('hermeshd status'\)/);

    const hub = readHarmony("entry/src/main/ets/views/NewSessionView.ets");
    assert.match(hub, /s\.extra = 'forSession';\s*s\.flag = true;/);
    assert.match(hub, /L\('last known'\)/);

    const sheets = readHarmony("entry/src/main/ets/views/AccountSettingsAndSheetsView.ets");
    assert.match(sheets, /ag\.available && !ag\.disabled/);
    assert.match(sheets, /Scanning your machines…/);
    assert.match(sheets, /shareText\(this\.activeInstructionText\(\)\)/);

    const appModel = readHarmony("entry/src/main/ets/model/AppModel.ets");
    assert.match(appModel, /await eng\.lookupPairingCode\(parsed\.code\);\s*\} catch \(err\) \{\s*this\.showProblem/);
    assert.match(appModel, /belongs to another Hermesh account/);
  });

  test("Audit low-priority parity fixes (items 26-30): Her code highlight/cleared guard/custom connector, channel icon & titleGenerating, model offline/signed-out, diag network kind, notice failureAdvice, env/guide/screen polish", () => {
    const herView = readHarmony("entry/src/main/ets/views/HerAndOfficeView.ets");
    assert.match(herView, /fastHighlightFallback\(this\.previewCodeText/);
    assert.match(herView, /r\.extra = 'add_custom'/);

    const subPages = readHarmony("entry/src/main/ets/views/HerSubPagesView.ets");
    assert.match(subPages, /fastHighlightFallback\(this\.versionPreviewCodeText/);
    assert.match(subPages, /!this\.deliverableFromClearedConversation\(this\.selectedFile\)/);
    assert.match(subPages, /autoOpenCustom: this\.route\.extra === 'add_custom'/);

    const drawer = readHarmony("entry/src/main/ets/views/SidebarView.ets");
    assert.match(drawer, /rawfileIconForChannel\(row\.channelKind\)/);
    assert.match(drawer, /row\.status === 'running' \|\| row\.titleGenerating/);

    const detail = readHarmony("entry/src/main/ets/views/SessionDetailView.ets");
    assert.match(detail, /these are the models last read there/);
    assert.match(detail, /L\('Signed out'\)/);

    const sheets = readHarmony("entry/src/main/ets/views/AccountSettingsAndSheetsView.ets");
    assert.match(sheets, /networkKindDisplayLabel/);
    assert.match(sheets, /displayMachinesForDiag/);
    assert.match(sheets, /L\('Use MCP'\)/);
    assert.match(sheets, /L\('Use the CLI'\)/);

    const env = readHarmony("entry/src/main/ets/views/EnvironmentsGrantsAccountView.ets");
    assert.match(env, /!needsUpdate\(this\.findMachine\(\)\?\.methods, 'TestNetworkProxy'\)/);
    assert.match(env, /s\.createdAs/);
    assert.match(env, /\.enabled\(this\.findMachine\(\)\?\.online === true\)/);

    const onboarding = readHarmony("entry/src/main/ets/views/OnboardingView.ets");
    assert.match(onboarding, /return s\.status === 'running' \|\| s\.status === 'waiting';/);

    const screen = readHarmony("entry/src/main/ets/views/ScreenAndSigningOverlays.ets");
    assert.match(screen, /if \(p\.kind === 'machine' \|\| guide\)/);
    assert.match(screen, /encodeScreenClipboard\(text, this\.terminalPaste/);

    const formattedFail = formatNoticeContent(
      create(NoticeSchema, {
        kind: "failure",
        sessionId: "s1",
        title: "Build",
        failure: FailureKind.QUOTA,
        failureMessage: "raw 429 quota exceeded",
      }),
    );
    assert.ok(formattedFail.body.length > 0 && formattedFail.body !== "raw 429 quota exceeded");
  });
});

describe("Harmony workspace layout and navigation", () => {
  const source = (file: string) => fs.readFileSync(path.join(etsRootDir, file), "utf8");

  test("the workspace only reserves the gesture area when neither Demo nor RESIZE owns it", () => {
    const model = source("model/AppModel.ets").replace("get workspaceBottomVp()", "private workspaceBottomVp()");
    const state = methods(model, ["workspaceBottomVp"]);
    state.bottomInsetVp = 34;
    for (const demo of [false, true]) {
      state.isDemo = demo;
      for (const height of [0, 280, 340, 0]) {
        state.keyboardHeightVp = height;
        assert.equal(state.workspaceBottomVp(), demo || height > 0 ? 0 : 34);
      }
    }
  });

  function startupShell() {
    const store = {
      phase: "Starting", drawerOpen: false, wideLayout: false, windowWidthVp: 390,
      isSidebarExpanded: () => false, accountSheetOpen: false,
      routeStack: [] as { kind: string }[], accountRouteStack: [] as { kind: string }[],
    };
    // Execute the entry lifecycle before ArkUI has mounted any navigation host.
    const entry = source("pages/Index.ets").replace("  aboutToAppear()", "  private aboutToAppear()");
    const shell = methods(entry, ["aboutToAppear", "syncFromStore", "topMainRoute", "topAccountRoute"], {
      AppStore: { instance: Object.assign(store, { subscribe: () => () => {} }) },
    });
    shell.presentNativeToast = () => {};
    return { shell, store };
  }

  test("navigation preserves the shared prefix and replaces deep-linked tails", () => {
    const { shell, store } = startupShell();
    const first = { kind: "Machines" };
    store.phase = "Ready";
    store.routeStack = [first, { kind: "Machine" }];
    shell.aboutToAppear();
    assert.equal(shell.topMainRoute().kind, "Machine");
    store.routeStack = [first, { kind: "Grants" }, { kind: "Grant" }];
    store.accountSheetOpen = true;
    store.accountRouteStack = [{ kind: "Devices" }];
    shell.syncFromStore();
    assert.equal(shell.routeStack[0], first);
    assert.equal(shell.topMainRoute().kind, "Grant");
    assert.equal(shell.topAccountRoute().kind, "Devices");
    store.routeStack = [first];
    shell.syncFromStore();
    assert.equal(shell.topMainRoute(), first);
  });

  test("cold start syncs both empty stacks without a mounted Navigation component", () => {
    const { shell, store } = startupShell();
    shell.aboutToAppear();
    assert.equal(shell.phase, "Starting");
    assert.equal(shell.topMainRoute(), null);
    assert.equal(shell.topAccountRoute(), null);
    store.phase = "Ready";
    shell.syncFromStore();
    assert.equal(shell.phase, "Ready");
    assert.equal(shell.routeStack, store.routeStack);
    assert.equal(shell.accountRouteStack, store.accountRouteStack);
  });
});

test("dark surfaces suppress material and HDS lighting while light surfaces retain both", () => {
  const theme = fs.readFileSync(path.join(etsRootDir, "design/Theme.ets"), "utf8");
  const helpers = theme.slice(theme.indexOf("export function hermeshImmersiveMaterial"),
    theme.indexOf("export { triggerHaptic }")).replaceAll("export function", "function");
  class Effects {
    bloom = 0;
    pressed = false;
    pointLight(value: { options: { bloom: number } }) {
      this.bloom = value.options.bloom;
      return this;
    }
    pressShadow() { this.pressed = true; return this; }
    buildEffect() { return this; }
  }
  const { material, effect } = runInNewContext(stripTypeScriptTypes(helpers) +
    "\n({material: hermeshImmersiveMaterial, effect: hermeshPointLightEffect})", {
    uiMaterial: { ImmersiveMaterial: Object, ImmersiveStyle: {} },
    hdsEffect: { HdsEffectBuilder: Effects, PointLightSourceType: {}, PointLightIlluminatedType: {}, PressShadowType: {} },
  });
  for (const active of [true, false]) {
    const dark = material(true, 1, active);
    assert.equal(dark.lightEffect, null);
    assert.equal(dark.applyShadow, false);
    assert.equal(dark.interactive, false);
    assert.equal(effect(true, active).bloom, 0);
    assert.equal(effect(true, active).pressed, false);
    const light = material(false, 1, active);
    assert.equal(light.lightEffect?.color, active ? "#55FFFFFF" : undefined);
    assert.equal(light.applyShadow, true);
    assert.equal(light.interactive, active);
    assert.equal(effect(false, active).bloom, active ? 0.42 : 0.24);
    assert.equal(effect(false, active).pressed, true);
  }
});

describe("Harmony API 26 theme resources", () => {
  const read = (rel: string) => fs.readFileSync(path.join(etsRootDir, rel), "utf8");
  const palette = read("design/Palette.ets");
  const colors = (mode: string) => {
    const rows = JSON.parse(read("../resources/" + mode + "/element/color.json")).color as
      { name: string; value: string }[];
    return new Map(rows.map(({ name, value }) => [name, value]));
  };

  test("both qualifiers define every app color used by ArkUI", () => {
    const light = colors("base");
    const dark = colors("dark");
    assert.deepEqual([...light.keys()].sort(), [...dark.keys()].sort());
    for (const file of listEtsFiles(etsRootDir)) {
      const src = fs.readFileSync(file, "utf8");
      for (const [, key] of src.matchAll(/\$r\('app\.color\.(\w+)'\)/g)) {
        assert.ok(light.has(key!), key);
      }
    }
    const ability = read("entryability/EntryAbility.ets");
    assert.match(ability, /initializePalettes\(this.context.resourceManager\)[^]*AppStore.instance.boot\(/);
    assert.match(read("pages/Index.ets"), /WithTheme\(\{[^]*colorMode: this.darkMode \? ThemeColorMode.DARK : ThemeColorMode.LIGHT/);
  });

  test("forced modes resolve calibrated app palette tokens without system white/black/transparent overrides", () => {
    const api = runInNewContext(stripTypeScriptTypes(palette.replace(/^import .*$/gm, "").replace(/^export /gm, "")) +
      "\n({initializePalettes, paletteForMode, appTheme})", {
      resourceManager: { ColorMode: { DARK: 0, LIGHT: 1 } },
      $r: (id: string) => ({ id }),
    });
    api.initializePalettes({
      getOverrideConfiguration: () => ({ colorMode: 1 }),
      getOverrideResourceManager: ({ colorMode }: { colorMode: number }) => {
        const table = colors(colorMode === 0 ? "dark" : "base");
        return {
          getColorSync(id: string) {
            // Simulate real HarmonyOS sys.color.* tokens that broke light-mode canvas, borders and buttons
            if (id === "sys.color.background_primary") return 0xffffffff;
            if (id === "sys.color.comp_background_list_card") return 0xffffffff;
            if (id === "sys.color.comp_background_float") return 0xff1f1f1f;
            if (id === "sys.color.comp_border_color") return 0x00ffffff;
            if (id === "sys.color.comp_outline_color") return 0x00000000;
            if (id === "sys.color.font_primary") return colorMode === 0 ? 0xffeeeeee : 0xe6000000;
            if (id.startsWith("sys.")) throw new Error("Unexpected system color read: " + id);
            const hex = table.get(id.slice("app.color.".length))!.slice(1);
            return Number.parseInt(hex.length === 6 ? "FF" + hex : hex, 16) | 0;
          },
          getNumber: () => 0.38,
        };
      },
    });
    for (const dark of [false, true, false]) {
      const p = api.paletteForMode(dark);
      assert.equal(p.isDark, dark);
      assert.equal(p.bg, dark ? "#0B0B0D" : "#F2F2F7");
      assert.equal(p.surface, dark ? "#17171A" : "#FFFFFF");
      assert.notEqual(p.bg, p.surface, "page background must stay distinct from card surface");
      assert.equal(p.surfaceElevated, dark ? "#222227" : "#F4F4F7");
      assert.equal(p.border, dark ? "#2C2C32" : "#E2E2E8");
      assert.equal(p.borderSubtle, dark ? "#222227" : "#ECECF0");
      assert.equal(p.separator, dark ? "#2A2A30" : "#E5E5EA");
      assert.equal(p.ink, dark ? "#F5F5F7" : "#111113");
      assert.equal(p.fixedLight, "#FFFFFF");
      assert.equal(p.brandAccent, dark ? "#4A66FF" : "#3D5BFF");
      assert.equal(p.inkSecondary, dark ? "#98989F" : "#636366");
      assert.equal(p.brandAccentSoft, dark ? "#295B79FF" : "#1A3D5BFF");
      assert.equal(p.disabledOpacity, 0.38);
      const theme = api.appTheme(dark).colors;
      assert.equal(theme.brand, p.brandAccent);
      assert.equal(theme.backgroundPrimary, p.bg);
      assert.equal(theme.backgroundSecondary, p.surface);
      assert.equal(theme.compBackgroundPrimary, p.surface);
      assert.equal(theme.compBackgroundSecondary, p.fill2);
      assert.equal(theme.compBackgroundTertiary, p.fill);
      assert.equal(theme.compBackgroundEmphasize, p.brandAccent);
      assert.equal(theme.compBackgroundNeutral, p.surfaceElevated);
      assert.equal(theme.fontOnPrimary, p.fixedLight);
      assert.equal(theme.compDivider, p.separator);
    }
  });

  test("visual regression guard: no mismatched sys.color overrides, every Button declares buttonStyle and backgroundColor, and card borders remain intact", () => {
    // 1. Palette.ets must not override Hermesh's calibrated canvas/card/border/button colors with sys.color.*
    for (const forbidden of [
      "sys.color.background_primary",
      "sys.color.comp_background_list_card",
      "sys.color.comp_background_float",
      "sys.color.comp_border_color",
      "sys.color.comp_outline_color",
      "sys.color.comp_background_tertiary",
      "sys.color.comp_background_secondary",
    ]) {
      assert.equal(palette.includes(forbidden), false, `Palette.ets must not override app palette with ${forbidden}`);
    }

    const overview = read("views/SidebarView.ets");
    assert.equal(
      overview.includes("$r('sys.color.comp_background_tertiary')"),
      false,
      "SidebarView should use this.palette.fill instead of sys.color.comp_background_tertiary",
    );

    // 2. Every native Button in entry/ets must declare explicit .buttonStyle(ButtonStyleMode.*) and .backgroundColor(...)
    const missingStyle: string[] = [];
    const missingBg: string[] = [];
    let totalButtons = 0;
    for (const file of listEtsFiles(etsRootDir)) {
      const src = fs.readFileSync(file, "utf8");
      const rel = path.relative(etsRootDir, file);
      const lines = src.split("\n");
      for (let i = 0; i < lines.length; i++) {
        const line = lines[i]!;
        if (line.trimStart().startsWith("//")) continue;
        const m = line.match(/(?<![A-Za-z0-9_])Button\s*\(/);
        if (!m) continue;
        totalButtons++;
        // Verify this Button's file has matching buttonStyle & backgroundColor on its own chain
        // Walk lines until paren/brace balance closes the Button body, then scan its chained modifiers
        let paren = 0;
        let brace = 0;
        let seenParen = false;
        let seenBrace = false;
        let endLine = i;
        let endCol = 0;
        outer: for (let j = i; j < lines.length; j++) {
          const s = lines[j]!;
          const startC = j === i ? m.index! : 0;
          let quote: string | null = null;
          let esc = false;
          for (let c = startC; c < s.length; c++) {
            const ch = s[c]!;
            if (quote !== null) {
              if (esc) { esc = false; }
              else if (ch === "\\") { esc = true; }
              else if (ch === quote) { quote = null; }
              continue;
            }
            if (ch === "'" || ch === '"' || ch === "`") {
              quote = ch;
              continue;
            }
            if (ch === "/" && s[c + 1] === "/" && (c === 0 || s[c - 1] !== "\\")) break;
            if (ch === "(") { paren++; seenParen = true; }
            else if (ch === ")") {
              paren--;
              if (seenParen && paren === 0 && !seenBrace) {
                const rest = s.slice(c + 1).trim();
                if (rest.startsWith("{")) continue;
                if (rest === "" && j + 1 < lines.length && lines[j + 1]!.trimStart().startsWith("{")) continue;
                endLine = j;
                endCol = c + 1;
                break outer;
              }
            } else if (ch === "{" && paren === 0) { brace++; seenBrace = true; }
            else if (ch === "}" && paren === 0) {
              brace--;
              if (seenBrace && brace === 0) {
                endLine = j;
                endCol = c + 1;
                break outer;
              }
            }
          }
        }
        let chain = lines[endLine]!.slice(endCol);
        for (let k = endLine + 1; k < lines.length; k++) {
          const st = lines[k]!.trim();
          if (st.startsWith(".")) {
            chain += "\n" + lines[k]!;
            let bp = (st.match(/\(/g)?.length ?? 0) - (st.match(/\)/g)?.length ?? 0);
            let bc = (st.match(/\{/g)?.length ?? 0) - (st.match(/\}/g)?.length ?? 0);
            while ((bp > 0 || bc > 0) && k + 1 < lines.length) {
              k++;
              chain += "\n" + lines[k]!;
              bp += (lines[k]!.match(/\(/g)?.length ?? 0) - (lines[k]!.match(/\)/g)?.length ?? 0);
              bc += (lines[k]!.match(/\{/g)?.length ?? 0) - (lines[k]!.match(/\}/g)?.length ?? 0);
            }
          } else if (st === "" || st.startsWith("//")) {
            continue;
          } else {
            break;
          }
        }
        if (!chain.includes(".buttonStyle(ButtonStyleMode.")) {
          missingStyle.push(`${rel}:${i + 1}`);
        }
        if (!chain.includes(".backgroundColor(")) {
          missingBg.push(`${rel}:${i + 1}`);
        }
      }
    }
    assert.ok(totalButtons >= 800, `expected >= 800 native Buttons, got ${totalButtons}`);
    assert.deepEqual(missingStyle, [], "every Button must explicitly declare .buttonStyle(ButtonStyleMode.*)");
    assert.deepEqual(missingBg, [], "every Button must explicitly declare .backgroundColor(...)");

    // 3. Key views retain card borders and surfaces
    const hub = read("views/NewSessionView.ets");
    const her = read("views/HerAndOfficeView.ets");
    const detail = read("views/SessionDetailView.ets");
    const navigation = overview + read("views/EnvironmentsPane.ets") + read("views/RemindersView.ets");
    assert.ok((navigation.match(/\.border\(\{/g) ?? []).length >= 23, "Sidebar, environments and reminders keep card and button borders");
    assert.ok((hub.match(/\.border\(\{/g) ?? []).length >= 45, "NewSessionView keeps card & pill borders");
    assert.ok((her.match(/\.border\(\{/g) ?? []).length >= 50, "HerAndOfficeView keeps card & composer borders");
    assert.ok((detail.match(/\.border\(\{/g) ?? []).length >= 95, "SessionDetailView keeps card & composer borders");
  });
});

describe("Harmony API 26 native settings, environments and Her sub-pages (N11-N13)", () => {
  const read = (rel: string) => fs.readFileSync(path.join(etsRootDir, rel), "utf8");

  test("N11-N13 replace hand-drawn scrim modals with native dialogs and bindSheet while preserving busy guards", () => {
    const n11 = read("views/AccountSettingsAndSheetsView.ets");
    const n12 = read("views/EnvironmentsGrantsAccountView.ets");
    const n13 = read("views/HerSubPagesView.ets");

    for (const [name, src] of [["N11", n11], ["N12", n12], ["N13", n13]]) {
      assert.doesNotMatch(src, /\$r\('app\.color\.scrim'\)/, `${name} should not have hand-drawn scrim overlays`);
      assert.match(src, /\.bindSheet\(/, `${name} should host local sheets with native bindSheet`);
    }

    // N11 confirm dialogs & creatingFolder busy guard
    assert.match(n11, /if \(this\.asksOnlyInUse\)\s*\{\s*NativeConfirmDialogHost\(/);
    assert.match(n11, /renderProtectedFolderModal\(\)\s*\{\s*NativeConfirmDialogHost\(/);
    assert.match(n11, /if \(this\.confirmStopOpen\)\s*\{\s*NativeConfirmDialogHost\(/);
    assert.match(n11, /if \(this\.newFolderModalOpen && this\.creatingFolder\) return;/);

    // N12 native sheets across MachineDetail, Providers, Network, ProjectDetail, Storage, GrantDetail
    assert.ok((n12.match(/\.bindSheet\(/g) ?? []).length >= 6, "N12 should bind all 6 route modal groups natively");

    // N13 native sheets across Progress, ProgressAgent, Files, Model, Provider, Memory, Skills, SkillDetail, Connectors, Search, Environment
    assert.ok((n13.match(/\.bindSheet\(/g) ?? []).length >= 11, "N13 should bind all 11 sub-page modal groups natively");
    assert.match(n13, /if \(this\.replaceBusy\) return;/);
  });

  test("N11-N13 use native buttons, segment controls, badges, declarative StepBeat, and suppress dark shadows", () => {
    const n11 = read("views/AccountSettingsAndSheetsView.ets");
    const n12 = read("views/EnvironmentsGrantsAccountView.ets");
    const n13 = read("views/HerSubPagesView.ets");

    // NetworkRouteView & HerBrowserPageView migrated to native HermeshSegmentControl (CapsuleSegmentButtonV2)
    const networkBody = n12.split("struct NetworkRouteView")[1]?.split("struct ProjectsRouteView")[0] ?? "";
    assert.match(networkBody, /HermeshSegmentControl\(\{/);
    assert.doesNotMatch(networkBody, /renderModeTab\(/);

    const browserBody = n13.split("struct HerBrowserPageView")[1]?.split("struct HerEnvironmentPageView")[0] ?? "";
    assert.match(browserBody, /HermeshSegmentControl\(\{/);
    assert.doesNotMatch(browserBody, /renderAllSitesChoice\(/);

    // HerStepBeatView uses declarative animateTo without JS setInterval polling
    const stepBeatBody = n13.split("struct HerStepBeatView")[1]?.split("struct HerInlineApprovalPanelView")[0] ?? "";
    assert.match(stepBeatBody, /this\.getUIContext\(\)\.animateTo\(/);
    assert.doesNotMatch(stepBeatBody, /setInterval/);

    // HerProviderAction uses native Button and semantic palette colors instead of raw hex
    const providerActionBody = n12.split("struct HerProviderAction")[1]?.split("struct ProvidersRouteView")[0] ?? "";
    assert.match(providerActionBody, /Button\(\{\s*type:\s*ButtonType\.Capsule/);
    assert.doesNotMatch(providerActionBody, /#E57C23|#0A7AFF|#E5484D|#8E8E93|#FFFFFF/);

    // HerSettingsPageView uses native Badge for attention dots and suppresses shadows in dark mode
    const herSettingsBody = n13.split("struct HerSettingsPageView")[1]?.split("struct HerProviderTileView")[0] ?? "";
    assert.ok((herSettingsBody.match(/\bBadge\(\{/g) ?? []).length >= 2);
    assert.match(herSettingsBody, /this\.activeTab === id && !this\.palette\.isDark/);
    assert.match(herSettingsBody, /this\.palette\.isDark\s*\?\s*\{\s*radius:\s*0/);

    // N11 appearance cards and machine/branch chips use native Button
    assert.match(n11, /renderAppearanceCard[\s\S]*?Button\(\{\s*type:\s*ButtonType\.Normal,\s*stateEffect:\s*true\s*\}\)/);
    assert.match(n11, /renderMachineChip[\s\S]*?Button\(\{\s*type:\s*ButtonType\.Capsule,\s*stateEffect:\s*true\s*\}\)/);
  });
});

describe("Harmony API 26 native global SheetHost, SessionActions and SessionMigrationAndShareSheets (N10 & N20)", () => {
  const read = (rel: string) => fs.readFileSync(path.join(etsRootDir, rel), "utf8");
  const has36x4Grabber = (src: string): boolean => /\.width\(36\)\s*\n\s*\.height\(4\)/.test(src);

  test("N10 Index hosts AccountSettings and all 25 SheetHost kinds via native bindSheet and covers via bindContentCover", () => {
    const index = read("pages/Index.ets");

    assert.doesNotMatch(index, /#66000000|\$r\('app\.color\.scrim'\)/, "Index SheetHost should have no hand-drawn modal scrims");
    assert.ok((index.match(/\.bindSheet\(/g) ?? []).length >= 2, "Index should bind AccountSettings and SheetHost natively");
    assert.ok((index.match(/\.bindContentCover\(/g) ?? []).length >= 3, "Index should elevate screen/signing/joinMatch covers above sheets");

    // AccountSettings onWillDismiss preserves eraseInProgress guard and accountRouteStack back-pop
    assert.match(index, /if \(AppStore\.instance\.eraseInProgress\)\s*\{\s*return;\s*\}/);
    assert.match(index, /action\.reason === DismissReason\.PRESS_BACK && this\.accountRouteStack\.length > 0[\s\S]*?AppStore\.instance\.popRoute\(\)/);

    // SheetHost onWillDismiss preserves sheetBackHandler and closeSheet
    assert.match(index, /action\.reason === DismissReason\.PRESS_BACK &&[\s\S]*?AppStore\.instance\.sheetBackHandler\(\)/);
    assert.match(index, /AppStore\.instance\.closeSheet\(\);\s*action\.dismiss\(\);/);

    // SigningModalOverlay cover preserves signingBusy guard
    assert.match(index, /if \(this\.signingBusy\)\s*\{\s*return;\s*\}\s*AppStore\.instance\.cancelCurrentSigningBatch\(\)/);

    // All primary sheet kinds remain wired in renderSheetHostEntry
    for (const kind of [
      "UsageLimits", "Search", "ImportSessions", "Pairing", "SessionInfo", "SessionChanges",
      "MigrateSession", "Share", "ShareWho", "AcceptShare", "Publish", "HerOffice", "HerWorkbook",
    ]) {
      assert.ok(index.includes(`'${kind}'`), `SheetHost must keep ${kind}`);
    }
    assert.match(index, /ManagementSheetDispatcherView\(\{/);
  });

  test("N11 and N10-hosted sheet views remove hand-drawn 36x4 drag bars now supplied natively by bindSheet", () => {
    for (const rel of [
      "views/AccountSettingsAndSheetsView.ets",
      "views/SessionActions.ets",
      "views/SessionMigrationAndShareSheets.ets",
    ]) {
      assert.equal(has36x4Grabber(read(rel)), false, `${rel} should have zero hand-drawn 36x4 drag bars`);
    }

    const usageLimits = read("views/SidebarView.ets").split("export struct UsageLimitsSheetView")[1] ?? "";
    assert.equal(has36x4Grabber(usageLimits), false, "UsageLimitsSheetView should rely on native bindSheet drag bar");

    const pairingSheet = read("views/ScreenAndSigningOverlays.ets")
      .split("export struct PairingApprovalSheetView")[1]
      ?.split("export struct SigningModalOverlay")[0] ?? "";
    assert.equal(has36x4Grabber(pairingSheet), false, "PairingApprovalSheetView should rely on native bindSheet drag bar");

    const importSheet = read("views/NewSessionView.ets").split("export struct ImportSessionsSheetView")[1] ?? "";
    assert.equal(has36x4Grabber(importSheet), false, "ImportSessionsSheetView should rely on native bindSheet drag bar");
  });

  test("N20 SessionActions and ArchiveConfirmModal migrate scrim sheets to native bindSheet and buttons", () => {
    const actions = read("views/SessionActions.ets");

    assert.doesNotMatch(actions, /app\.color\.scrim/, "SessionActions should have no hand-drawn scrims");
    assert.doesNotMatch(actions, /renderSheetGrabber/, "SessionActions should not draw manual grabbers");
    assert.ok((actions.match(/\.bindSheet\(/g) ?? []).length >= 2, "SessionActions and ArchiveConfirmModal should use native bindSheet");
    assert.ok((actions.match(/NativeConfirmDialogHost\(/g) ?? []).length >= 2, "ArchiveConfirmModal keeps native confirm dialogs for child and uncommitted branches");
    assert.match(actions, /export function SessionRowContextMenu\([\s\S]*?Menu\(\)/);
    assert.match(actions, /onWillDismiss:\s*\(action:\s*DismissSheetAction\)\s*=>\s*\{\s*this\.sheetOpen = false;\s*this\.onClose\(\);\s*action\.dismiss\(\);/);
    assert.match(actions, /onWillDismiss:\s*\(action:\s*DismissSheetAction\)\s*=>\s*\{\s*this\.localFilesSheetOpen = false;\s*this\.onClose\(\);\s*action\.dismiss\(\);/);
    assert.match(actions, /hermeshImmersiveMaterial\(this\.palette\.isDark/);
  });

  test("N20 SessionMigrationAndShareSheets uses native confirm dialogs, ArchiveConfirmModal, native pill buttons, and suppresses dark shadows", () => {
    const migration = read("views/SessionMigrationAndShareSheets.ets");

    assert.match(migration, /if \(this\.archiveConfirmOpen && this\.archiveCheck !== null\)\s*\{\s*ArchiveConfirmModal\(/);
    assert.match(migration, /if \(this\.deleteConfirmOpen\)\s*\{\s*NativeConfirmDialogHost\(/);
    assert.match(migration, /if \(this\.confirmLeaveOpen\)\s*\{\s*NativeConfirmDialogHost\(/);
    assert.match(migration, /if \(this\.confirmPublicOpen\)\s*\{\s*NativeConfirmDialogHost\(/);
    assert.match(migration, /if \(this\.confirmUnpublishOpen\)\s*\{\s*NativeConfirmDialogHost\(/);
    assert.doesNotMatch(migration, /renderRewindModeChip|renderPrimaryRoleSegment|renderSubRoleSegment/);
    assert.doesNotMatch(migration, /#00000000/);
    assert.ok((migration.match(/!this\.palette\.isDark &&/g) ?? []).length >= 3, "pill buttons suppress shadows in dark mode");
  });
});

describe("Harmony API 26 native Environments, Sidebar and NewSession views (N16 & N17)", () => {
  const read = (rel: string) => fs.readFileSync(path.join(etsRootDir, rel), "utf8");
  const has36x4Grabber = (src: string) =>
    /Row\(\)[\s\S]{0,80}\.width\(36\)[\s\S]{0,80}\.height\(4\)/.test(src);

  test("N17 SidebarView migrates drawer rename, popups, Environments plus menu, badges and Usage filter tabs to native controls", () => {
    const overview = read("views/SidebarView.ets");

    assert.doesNotMatch(overview, /app\.color\.scrim/, "SidebarView should have no hand-drawn scrim overlays");
    assert.equal(has36x4Grabber(overview), false, "SidebarView should have zero hand-drawn 36x4 drag bars");
    assert.doesNotMatch(overview, /renderDrawerRenameModal|plusMenuOpen|renderPlusMenuItem/);

    // DrawerSidebarView rename sheet + View Options & Account bindPopup
    assert.match(overview, /\.bindSheet\(this\.renameModalRow !== null,\s*this\.renderDrawerRenameSheet\(\)/);
    assert.match(overview, /\.bindPopup\(this\.viewMenuOpen,/);
    assert.match(overview, /\.bindPopup\(this\.accountMenuOpen,/);
    assert.ok((overview.match(/\.bindPopup\(/g) ?? []).length >= 4, "Drawer and CompactRail should host popovers via native bindPopup");

    // EnvironmentsPane trailing '+' menu uses native Menu + MenuItem + SymbolGlyphModifier
    const pane = read("views/EnvironmentsPane.ets");
    assert.match(pane, /\.bindMenu\(this\.renderPlusDropdownMenu\(\)\)/);
    const plusMenu = pane.split("renderPlusDropdownMenu() {")[1]?.split("renderLinkMapCard(")[0] ?? "";
    assert.match(plusMenu, /Menu\(\)\s*\{/);
    for (const sym of ["sys.symbol.link", "sys.symbol.desktop", "sys.symbol.barcode_viewfinder", "sys.symbol.hash"]) {
      assert.ok(plusMenu.includes(sym), `Environments '+' MenuItem should use official ${sym}`);
    }

    // Preserves remote desktop entrypoint ID and native Badges + HermeshSegmentControl
    assert.ok(pane.includes(".id('through-remote-desktop')"));
    assert.ok(((overview + pane).match(/\bBadge\(\{/g) ?? []).length >= 5, "Drawer, CompactRail and Environments top bar should use native Badge");
    assert.ok((overview.match(/HermeshSegmentControl\(\{/g) ?? []).length >= 3, "UsageLimitsSheetView should use native HermeshSegmentControl for tabs, grouping and filter sub-tabs");

    // All shadows in SidebarView suppress dark mode lighting/shadow
    assert.doesNotMatch(overview + pane, /\.shadow\(\s*\{ radius: [1-9]/);
  });

  test("N16 NewSessionView migrates all local scrim sheets to bindSheet, removes all grabbers, and uses native buttons", () => {
    const hub = read("views/NewSessionView.ets");

    assert.doesNotMatch(hub, /app\.color\.scrim/, "NewSessionView should have no hand-drawn scrim overlays");
    assert.doesNotMatch(hub, /renderSheetGrabber|renderRenameModal|renderViewOptionsModal|renderHerAiConsentModal|renderFacetPickerModal/);
    assert.equal(has36x4Grabber(hub), false, "NewSessionView should have zero hand-drawn 36x4 drag bars");
    assert.doesNotMatch(hub, /#00000000/);

    // All 5 local sheets use native bindSheet with API 26 immersive material
    assert.match(hub, /\.bindSheet\(this\.renameRow !== null,\s*this\.renderRenameSheet\(\)/);
    assert.match(read("views/SidebarView.ets"), /bindPopup\(this.viewMenuOpen/);
    assert.match(hub, /\.bindSheet\(this\.activePicker\.length > 0,\s*this\.renderPicker\(\)/);
    assert.match(hub, /\.bindSheet\(this\.showHerConsentModal,\s*this\.renderHerAiConsentSheet\(\)/);
    assert.match(hub, /\.bindSheet\(this\.activeFacetModal\.length > 0,\s*this\.renderFacetPickerSheet\(\)/);
    assert.ok((hub.match(/\.bindSheet\(/g) ?? []).length >= 4);
    assert.ok((hub.match(/hermeshImmersiveMaterial\(this\.palette\.isDark/g) ?? []).length >= 5);

    // Preserves native Search, Checkbox, Progress, HermeshSegmentControl, context menus, and suppresses dark shadow on +N badge
    assert.ok((hub.match(/\bSearch\(\{/g) ?? []).length >= 4);
    assert.ok((hub.match(/\bCheckbox\(\)/g) ?? []).length >= 2);
    assert.ok((hub.match(/\bProgress\(\{/g) ?? []).length >= 1);
    assert.ok((hub.match(/HermeshSegmentControl\(\{/g) ?? []).length >= 1);
    assert.match(read("views/EnvironmentsPane.ets"), /bindContextMenu\(this.renderContextMenu\(\), ResponseType\.LongPress\)/);
    assert.match(hub, /this\.palette\.isDark\s*\?\s*\{\s*radius:\s*0,\s*color:\s*Color\.Transparent/);
  });
});

describe("Harmony API 26 native Her, SessionDetail, SideChat and AgentQuota views (N14, N15 & N21)", () => {
  const read = (rel: string) => fs.readFileSync(path.join(etsRootDir, rel), "utf8");
  const has36x4Grabber = (src: string) =>
    /Row\(\)[\s\S]{0,80}\.width\(36\)[\s\S]{0,80}\.height\(4\)/.test(src);
  const countUnguardedShadows = (src: string) => {
    let bad = 0;
    for (const m of src.matchAll(/\.shadow\(/g)) {
      const idx = m.index ?? 0;
      if (!src.slice(idx, idx + 120).includes("this.palette.isDark")) bad++;
    }
    return bad;
  };

  test("N14 HerAndOfficeView migrates all scrim sheets, popups, menus and consent alert to native API 26 while preserving chat regressions", () => {
    const her = read("views/HerAndOfficeView.ets");

    assert.doesNotMatch(her, /app\.color\.scrim/, "HerAndOfficeView should have no hand-drawn scrim overlays");
    assert.doesNotMatch(
      her,
      /renderAttachPopoverOverlay|renderMoreMenuOverlay|renderTaskListOverlay|renderEnvPickerOverlay|renderConnectorsQuickSheet\(|renderAddEnvironmentModal|renderDeliverablePreviewModal/,
    );
    assert.equal(has36x4Grabber(her), false, "HerAndOfficeView should have zero hand-drawn 36x4 grabbers");
    assert.equal(countUnguardedShadows(her), 0, "All shadows in HerAndOfficeView must suppress dark mode shadow/glow");

    // Native Menus with official SymbolGlyphModifier icons
    assert.match(her, /\.bindMenu\(this\.renderMoreMenu\(\)\)/);
    assert.match(her, /\.bindMenu\(this\.renderAttachMenu\(\)\)/);
    for (const sym of [
      "sys.symbol.picture",
      "sys.symbol.folder",
      "sys.symbol.powercord",
      "sys.symbol.plus",
      "sys.symbol.arrow_left_arrow_right",
      "sys.symbol.pencil_line",
      "sys.symbol.pin",
      "sys.symbol.archivebox",
      "sys.symbol.trash",
      "sys.symbol.gearshape",
    ]) {
      assert.ok(her.includes(sym), `HerAndOfficeView native MenuItem should use official ${sym}`);
    }

    // Native Popups, Sheets and Confirm Dialogs
    assert.match(her, /\.bindPopup\(this\.taskListOpen,/);
    assert.match(her, /\.bindPopup\(this\.envPickerOpen,/);
    assert.match(her, /\.bindSheet\(this\.connectorsSheetOpen \|\| this\.addEnvSheetOpen,\s*this\.renderHerAuxBottomSheet\(\)/);
    assert.match(her, /\.bindSheet\(this\.previewSheetOpen && !this\.wideLayout,\s*this\.renderDeliverablePreviewSheet\(\)/);
    assert.match(her, /\.bindSheet\(this\.renameModalOpen \|\| this\.markSheetQuote !== null,\s*this\.renderInputSheet\(\)/);
    assert.match(her, /\.bindSheet\(this\.fullMessage\.length > 0,\s*this\.renderFullMessage\(\)/);
    assert.ok((her.match(/NativeConfirmDialogHost\(\{/g) ?? []).length >= 2, "Her delete and AI consent should use NativeConfirmDialogHost");
    assert.ok((her.match(/\bBadge\(\{/g) ?? []).length >= 3, "Her menu, progress and env picker should use native Badge");

    // Preserved key regressions: spacing 28/32vp, top clearance, grip + quota strip, swipe quote, wide reading pane, brand cat
    assert.match(her, /padding\(\{\s*bottom:\s*this\.keyboardHeightVp > 0 \? 32 : 28\s*\}\)/);
    assert.match(her, /this\.topInsetVp \+ 128/);
    assert.match(her, /AgentQuotaColumn\(/);
    assert.match(her, /this\.wideLayout && this\.previewSheetOpen/);
    assert.match(her, /HerAvatarView\(/);
    assert.match(her, /HerSmallCatView\(/);
  });

  test("N15 SessionDetailView migrates overlays, narrow side chat, file drawer, git popover, menus and dialogs to native API 26 while preserving regressions", () => {
    const detail = read("views/SessionDetailView.ets");

    assert.doesNotMatch(detail, /app\.color\.scrim/, "SessionDetailView should have no hand-drawn scrim overlays");
    assert.doesNotMatch(
      detail,
      /rgba\(0,\s*0,\s*0,\s*0\.(?:02|18)\)|#55000000|#38000000|renderMoreActionMenuOverlay|renderDeleteConfirmModal|renderRemoveShareConfirmModal/,
    );
    assert.equal(has36x4Grabber(detail), false, "SessionDetailView should have zero hand-drawn 36x4 grabbers");
    assert.equal(countUnguardedShadows(detail), 0, "All shadows in SessionDetailView must suppress dark mode shadow/glow");

    // Native bindSheet for narrow side chat, side files drawer, and session sheets
    assert.match(detail, /\.bindSheet\(this\.showingSide && !this\.sideWide && this\.sideInfo !== null,\s*this\.renderNarrowSideChatSheet\(\)/);
    assert.match(detail, /\.bindSheet\(this\.sidePanelDrawerOpen,\s*this\.renderSideFilesDrawerSheet\(\)/);
    assert.match(detail, /\.bindSheet\(this\.modelSheetOpen \|\| this\.renameModalOpen \|\|/);

    // Native session action menu and separate Git popover.
    assert.match(detail, /\.bindMenu\(this.moreMenuOpen, this.moreActions\(\)/);
    assert.match(detail, /\.bindPopup\(this\.gitPopoverOpen && this\.detail !== null && this\.detail\.session !== null,/);
    assert.ok(detail.includes(".id('session-git-popover')"));

    // Native bindMenu for wide side panel '+' and SessionFileRouteView '⋯'
    assert.match(detail, /\.bindMenu\(this\.renderSidePanelNewMenu\(\)\)/);
    assert.match(detail, /\.bindMenu\(this\.renderFileMoreMenu\(\)\)/);
    for (const sym of [
      "sys.symbol.difference",
      "sys.symbol.folder",
      "sys.symbol.arrowshape_turn_up_left",
      "sys.symbol.rectangle_on_rectangle",
      "sys.symbol.share",
    ]) {
      assert.ok(detail.includes(sym), `SessionDetailView native MenuItem should use official ${sym}`);
    }

    // Native Confirm dialogs, Badges, Search, Checkbox/Radio, HermeshSegmentControl, SaveButton
    assert.ok((detail.match(/NativeConfirmDialogHost\(\{/g) ?? []).length >= 2, "Delete and Remove Share should use NativeConfirmDialogHost");
    assert.ok((detail.match(/\bBadge\(\{/g) ?? []).length >= 3, "Sessions drawer button, More unread dot and Composer full_access dot should use native Badge");
    assert.ok((detail.match(/\bSearch\(\{/g) ?? []).length >= 2);
    assert.ok((detail.match(/HermeshSegmentControl\(\{/g) ?? []).length >= 2);

    // Preserved key regressions: spacing 28/32vp, grip + quota strip, back-to-bottom button, swipe quote
    assert.match(detail, /this\.keyboardHeightVp > 0 \? 32 : 28/);
    assert.match(detail, /AgentQuotaStrip\(/);
    assert.ok(detail.includes(".id('session-bottom')"));
    assert.match(detail, /PanGesture\(/);
  });

  test("N21 SideChatPanel and AgentQuotaStrip use native dialogs, immersive sheet material, symbol menu items and native buttons", () => {
    const side = read("views/SideChatPanel.ets");
    const quota = read("views/AgentQuotaStrip.ets");

    // SideChatPanel: native confirm dialog, immersive sheet material, symbol menu items, native buttons, preserved 28/32vp spacing
    assert.match(side, /NativeConfirmDialogHost\(\{/);
    assert.match(side, /hermeshImmersiveMaterial\(this\.palette\.isDark,\s*uiMaterial\.ImmersiveStyle\.THICK,\s*false\)/);
    assert.ok(side.includes("sys.symbol.arrow_right_up_and_square"));
    assert.ok(side.includes("sys.symbol.trash"));
    assert.match(side, /padding\(\{\s*top:\s*14,\s*bottom:\s*this\.keyboardOpen \? 32 : 28\s*\}\)/);
    assert.match(side, /\.id\('side-model'\)/);
    assert.match(side, /\.id\('side-bring-' \+ step\.id\)/);

    // AgentQuotaStrip: preserves ProgressType.Ring, AgentLogoView, grip alignment, and uses native Buttons
    assert.match(quota, /type:\s*ProgressType\.Ring/);
    assert.match(quota, /AgentLogoView\(\{/);
    assert.match(quota, /this\.heldLeft \? HorizontalAlign\.Start : HorizontalAlign\.End/);
    assert.ok((quota.match(/Button\(\{\s*type:\s*ButtonType\.Normal,\s*stateEffect:\s*true\s*\}\)/g) ?? []).length >= 2);
    assert.ok(quota.includes(".id('agent-quota-more')"));
  });
});

describe("Harmony API 26 native brand graphics, animations and data visualization (N02-N07, N18 & N19)", () => {
  const read = (rel: string) => fs.readFileSync(path.join(etsRootDir, rel), "utf8");
  const has36x4Grabber = (src: string) =>
    /Row\(\)[\s\S]{0,80}\.width\(36\)[\s\S]{0,80}\.height\(4\)/.test(src);

  test("Her drawer and compact rail entries match the Network Diagnostics cat", () => {
    const diagnostics = read("views/AccountSettingsAndSheetsView.ets").split("renderDiagRow(p:")[1]?.split("} else")[0] ?? "";
    const overview = read("views/SidebarView.ets");
    const icon = /HerSmallCatView\(\{\s*sizeVp: 20,\s*filled: true,?\s*\}\)/;
    assert.match(diagnostics, icon);
    for (const view of ["DrawerSidebarView", "CompactRailView"]) {
      assert.match(overview.split(`export struct ${view}`)[1]?.split("export struct")[0] ?? "", icon);
    }
  });

  test("Her conversation header uses the original animated 72vp pet", () => {
    const header = read("views/HerAndOfficeView.ets").split("renderTopHeader() {")[1]?.split("@Builder")[0] ?? "";
    const pet = read("views/HerHeaderPetView.ets");
    assert.match(header, /HerHeaderPetView\(\{\s*sizeVp: 72,\s*busy: this\.herState\..*\s*asleep: this\.herState\.statusPhase === 'offline',\s*greet: true/);
    assert.match(pet, /Canvas\(this\.ctx\)/);
    assert.match(pet, /this\.drawEar\(false,/);
    assert.match(pet, /this\.drawEar\(true,/);
    const her = read("views/HerAndOfficeView.ets");
    assert.equal(her.match(/HerHeaderPetView\(/g)?.length, 1);
    assert.match(her, /renderFirstRun\(\) \{[^]*?HerAvatarView\(\{\s*sizeVp: 112/);
    const other = read("views/HerSubPagesView.ets");
    assert.match(other, /HerAvatarView\(/);
    assert.doesNotMatch(other.replace(/struct HerSettingsPageView \{[^]*?\n\}/, ""), /HerHeaderPetView\(/);
  });

  test("New Session Her presence uses the aligned pet and keeps role greeting", () => {
    const hub = read("views/NewSessionView.ets");
    const avatar = hub.split("  renderHerPresenceAvatar() {")[1]?.split("@Builder")[0] ?? "";
    assert.match(avatar, /HerHeaderPetView\(\{\s*sizeVp: 72,\s*greet: this\.roleIsHer,\s*\}\)\s*\}\s*\.width\(82\)\s*\.height\(82\)/);
    assert.match(hub, /renderNewSessionPresence\(\) \{[^]*?this\.renderHerPresenceAvatar\(\)/);
    assert.doesNotMatch(hub, /HerAvatarView\(/);
  });

  test("New session mirrors both pet ears around the same center", () => {
    const pet = read("views/HerHeaderPetView.ets");
    assert.match(read("views/NewSessionView.ets"), /renderHerPresenceAvatar\(\) \{\s*Stack\(\{ alignContent: Alignment.Center \}\) \{\s*HerHeaderPetView/);
    assert.match(pet, /if \(rightSide\) \{\s*this.ctx.translate\(120, 0\);\s*this.ctx.scale\(-1, 1\)/);
    assert.match(pet, /this.drawEar\(false, earL\);\s*this.drawEar\(true, earR\)/);
  });

  test("Provider logos use the original white full-bleed assets", () => {
    const theme = read("design/Theme.ets");
    for (const id of ["claude", "codex", "antigravity", "deepseek"]) {
      assert.ok(theme.includes("return 'icons/logo_" + id + ".png'"));
      assert.ok(fs.existsSync(path.join(etsRootDir, "../resources/rawfile/icons/logo_" + id + ".png")));
    }
    assert.match(theme, /Image\(\$rawfile\(this.iconPath\(\)\)\)[^]*?ImageFit.Cover[^]*?backgroundColor\('#FFFFFF'\)/);
  });

  test("Session menus use their original branch glyphs", () => {
    const detail = read("views/SessionDetailView.ets");
    assert.match(detail, /renderBubbleMenuRow\('arrow.triangle.branch', L\('Fork from Here'\)/);
    assert.ok(detail.includes("HermeshSymbol({ name: 'git.branch', sizeVp: 17"));
    // Forking stays an action in the menu: its glyph never depends on a session's delivered code.
    const label = detail.split("renderSessionMenuLabel(iconName: string")[1]?.split("@Builder")[0] ?? "";
    assert.match(label, /if \(iconName === 'session\.fork'\) \{\s*HermeshSymbol\(\{ name: 'git\.branch', sizeVp: 17/);
    assert.doesNotMatch(label, /gitMark/);
    assert.match(detail, /renderMoreMenuRow\('session\.fork', L\('Fork Session'\), '', false, \(\) => \{/);
    assert.ok(read("design/Theme.ets").includes("M4.5 5.2V10.8M11.5 6.9Q11.5 9.4 4.5 9.6"));
  });

  // The Git delivery status of a session row is iOS Session.gitMark (packages/HermeshKit .../HermeshSessions/Sessions.swift):
  // pushed, a draft PR or merged, and nothing for any other session. Every view maps shape and color from that mark.
  const GIT_MARK_PALETTE = { gitAdd: "GREEN", gitMergedBadge: "PURPLE", inkSecondary: "GRAY" };
  const gitMarkRow = (more: Record<string, string | number> = {}) => ({
    gitMark: "", gitMarkKind: "", gitState: "", gitPrNumber: 0, gitPrState: "", branch: "", gitMembers: [], pullRequests: [],
    filesChanged: 0, insertions: 0, deletions: 0, ...more,
  });
  const gitMarkMapping = () => {
    const actions = read("views/SessionActions.ets");
    return runInNewContext(stripTypeScriptTypes(
      actions.slice(actions.indexOf("export function gitPushedTone"), actions.indexOf("function resolveContinueOnMenuForRow"))
        .replace(/^export /gm, "") + "\n({ state: gitMarkGlyphState, tone: gitMarkTone })",
    ));
  };

  test("Session rows carry the delivered-code mark iOS Session.gitMark computes", () => {
    loadAllSyncedStringTables();
    const at = create(TimestampSchema, { seconds: BigInt(Math.floor(Date.now() / 1000)) });
    const pr = (number: number, state: PullRequestState, headRef = "") =>
      create(SessionPullRequestSchema, { number, state, url: `https://github.com/org/repo/pull/${number}`, headRef });
    const session = (sessionId: string, more: MessageInitShape<typeof SessionSchema> = {}) =>
      create(SessionSchema, { sessionId, machineId: "m1", projectId: "p", agent: "codex", status: SessionStatus.IDLE, updatedAt: at, ...more });
    const git = (state: GitState, more: MessageInitShape<typeof GitStatusSchema> = {}) => create(GitStatusSchema, { state, ...more });
    const sessions = [
      session("plain"),
      session("dirty", { gitStatus: git(GitState.DIRTY) }),
      session("unpushed", { gitStatus: git(GitState.UNPUSHED) }),
      session("clean", { gitStatus: git(GitState.CLEAN) }),
      session("pushed", { gitStatus: git(GitState.PUSHED, { branch: "feat/pushed" }) }),
      session("merged", { gitStatus: git(GitState.MERGED, { branch: "feat/merged" }) }),
      session("pr-open", { gitStatus: git(GitState.PUSHED, { pullRequests: [pr(1, PullRequestState.OPEN)] }) }),
      session("pr-draft", { gitStatus: git(GitState.PUSHED, { pullRequests: [pr(2, PullRequestState.DRAFT)] }) }),
      session("pr-merged", { gitStatus: git(GitState.MERGED, { pullRequests: [pr(3, PullRequestState.MERGED)] }) }),
      session("pr-closed", { gitStatus: git(GitState.PUSHED, { pullRequests: [pr(4, PullRequestState.CLOSED)] }) }),
      // A draft PR stays a draft while pushed and reads as merged once merged; a branch on no tracked PR is pushed.
      session("draft-beside-merged-pushed", { gitStatus: git(GitState.PUSHED, { pullRequests: [pr(5, PullRequestState.DRAFT), pr(6, PullRequestState.MERGED)] }) }),
      session("draft-beside-merged", { gitStatus: git(GitState.MERGED, { pullRequests: [pr(5, PullRequestState.DRAFT), pr(6, PullRequestState.MERGED)] }) }),
      session("untracked-branch", { gitStatus: git(GitState.PUSHED, { branch: "feat/other", pullRequests: [pr(7, PullRequestState.OPEN, "feat/main")] }) }),
      session("running-pushed", { status: SessionStatus.RUNNING, gitStatus: git(GitState.PUSHED) }),
      // A session forked from another reads exactly like any other session.
      session("fork-pushed", {
        gitStatus: git(GitState.PUSHED, { branch: "feat/fork" }),
        lineage: create(SessionLineageSchema, { parentSessionId: "pushed", relationship: "codex" }),
      }),
    ];
    const world = { ...emptyWorld, machines: [create(MachineSchema, { machineId: "m1", machineName: "Box", online: true })], sessions };
    const opts = { grouping: "status", sort: "default", nest: true, showArchived: true };
    const expanded = new Set(projectSessionSections(world, opts, new Set<string>(), new Set<string>(), new Set<string>()).map((s) => s.id));
    const rows = new Map(projectSessionSections(world, opts, expanded, new Set<string>(), new Set<string>())
      .flatMap((section) => section.rows).map((row) => [row.sessionId, row] as const));
    assert.deepEqual(Object.fromEntries([...rows].map(([id, row]) => [id, row.gitMark])), {
      plain: "", dirty: "", unpushed: "", clean: "",
      pushed: "pushed", merged: "merged",
      "pr-open": "pushed", "pr-draft": "draft", "pr-merged": "merged", "pr-closed": "",
      "draft-beside-merged-pushed": "draft", "draft-beside-merged": "merged", "untracked-branch": "pushed",
      "running-pushed": "", "fork-pushed": "pushed",
    });
    // The PR metadata stays on the row for the menus; only the mark decides an icon.
    assert.deepEqual([rows.get("pushed")!.gitMarkKind, rows.get("pr-open")!.gitMarkKind, rows.get("plain")!.gitMarkKind], ["branch", "pr", ""]);
  });

  test("Drawer rows and search hits show only the delivered-code mark, drawn as iOS draws it", () => {
    const mapping = gitMarkMapping();
    assert.deepEqual(["pushed", "draft", "merged"].map((mark) => [mapping.state(mark), mapping.tone(mark, GIT_MARK_PALETTE)]), [
      ["pr_open", "GREEN"], ["pr_open", "GRAY"], ["merged", "PURPLE"],
    ]);

    const drawer = read("views/SidebarView.ets");
    const drawerRow = runInNewContext(stripTypeScriptTypes(`new class { ${
      drawer.slice(drawer.indexOf("  private rowGitGlyphState"), drawer.indexOf("  private sharedItemSubtitle"))} }`),
      { gitMarkGlyphState: mapping.state, gitMarkTone: mapping.tone });
    drawerRow.palette = GIT_MARK_PALETTE;
    const drawn = (gitMark: string) => [drawerRow.rowGitGlyphState({ gitMark }), drawerRow.rowGitGlyphColor({ gitMark })];
    assert.deepEqual(drawn("pushed"), ["pr_open", "GREEN"]);
    assert.deepEqual(drawn("draft"), ["pr_open", "GRAY"]);
    assert.deepEqual(drawn("merged"), ["merged", "PURPLE"]);
    // Nothing delivered means no Git mark, and no mark is ever the fork-shaped branch glyph.
    const mark = drawer.split("renderRowStatusMark(row: SessionTreeRowDto) {")[1]?.split("@Builder")[0] ?? "";
    assert.match(mark, /\} else if \(row\.gitMark\.length > 0\) \{/);
    assert.match(mark, /SharedGitDeliveryGlyphView\(\{\s*state: this.rowGitGlyphState\(row\),\s*sizeVp: 15,\s*color: this.rowGitGlyphColor\(row\)/);
    assert.doesNotMatch(mark, /gitMarkKind|gitPrState|parentSessionId/);
    assert.match(drawer, /`\$\{row\.collapsedMark\}\|\$\{row\.gitMark\}\|/);
    assert.doesNotMatch(drawer, /gitMarkKind/);

    const hub = read("views/NewSessionView.ets");
    assert.match(hub, /if \(hit\.gitMark\.length > 0\) \{\s*SharedGitDeliveryGlyphView\(\{\s*state: gitMarkGlyphState\(hit\.gitMark\),\s*sizeVp: 14\.5,\s*color: gitMarkTone\(hit\.gitMark, this\.palette\)/);
    assert.doesNotMatch(hub, /gitMarkKind|gitPrState/);

    // iOS GitPalette.merged, in both modes.
    const merged = (mode: string) =>
      /"name": "git_merged", "value": "([^"]+)"/.exec(fs.readFileSync(path.join(appDir, `entry/src/main/resources/${mode}/element/color.json`), "utf8"))?.[1];
    assert.equal(merged("base"), "#6E59A5");
    assert.equal(merged("dark"), "#907EC0");
  });

  test("Long-press preview and session detail draw a delivered session like iOS and keep their other states", () => {
    const mapping = gitMarkMapping();
    const actions = read("views/SessionActions.ets");
    const preview = runInNewContext(stripTypeScriptTypes(`new class { ${
      actions.slice(actions.indexOf("  private hasRowGitPreview"), actions.indexOf("  private memberStateLabel"))} }`),
      {
        gitMarkGlyphState: mapping.state, gitMarkTone: mapping.tone, L: String,
        gitPushedTone: (p: typeof GIT_MARK_PALETTE) => p.gitAdd, gitMergedTone: (p: typeof GIT_MARK_PALETTE) => p.gitMergedBadge,
      });
    preview.palette = {
      ...GIT_MARK_PALETTE, gitDirty: "DIRTY", gitMergedBadgeSoft: "MERGED_SOFT", gitAddSoft: "ADD_SOFT", gitDirtySoft: "DIRTY_SOFT",
      gitMergedBadgeBorder: "MERGED_BORDER", gitAddBorder: "ADD_BORDER", gitDirtyBorder: "DIRTY_BORDER",
      surfaceElevated: "NEUTRAL", borderSubtle: "NEUTRAL_BORDER",
    };
    const line = (more: Record<string, string | number>) => {
      const row = gitMarkRow(more);
      return [preview.rowGitGlyphState(row), preview.rowGitTone(row), preview.rowGitBoxBg(row), preview.rowGitBoxBorder(row)];
    };
    assert.deepEqual(line({ gitMark: "pushed", gitState: "pushed" }), ["pr_open", "GREEN", "ADD_SOFT", "ADD_BORDER"]);
    assert.deepEqual(line({ gitMark: "merged", gitState: "merged" }), ["merged", "PURPLE", "MERGED_SOFT", "MERGED_BORDER"]);
    assert.deepEqual(line({ gitMark: "draft", gitPrNumber: 2, gitPrState: "draft", gitState: "pushed" }), ["pr_open", "GRAY", "NEUTRAL", "NEUTRAL_BORDER"]);
    // The state line keeps what iOS shows for the rest: unpushed work, a closed PR in secondary ink, nothing to deliver.
    assert.deepEqual(line({ gitState: "unpushed" }), ["dirty", "DIRTY", "DIRTY_SOFT", "DIRTY_BORDER"]);
    assert.deepEqual(line({ gitMark: "draft", gitPrNumber: 2, gitPrState: "draft", gitState: "pushed" }), ["pr_open", "GRAY", "NEUTRAL", "NEUTRAL_BORDER"]);
    assert.deepEqual(line({ gitPrNumber: 4, gitPrState: "closed", gitState: "pushed" }), ["pr_open", "GRAY", "NEUTRAL", "NEUTRAL_BORDER"]);
    assert.deepEqual(line({ gitPrNumber: 4, gitPrState: "closed", gitState: "unpushed" }), ["dirty", "DIRTY", "DIRTY_SOFT", "DIRTY_BORDER"]);
    assert.deepEqual(line({}), ["branch", "GRAY", "NEUTRAL", "NEUTRAL_BORDER"]);
    assert.equal(preview.rowGitHeadline(gitMarkRow({ gitMark: "merged" })), "Merged");
    assert.equal(preview.hasRowGitPreview(gitMarkRow({ gitMark: "pushed" })), true);
    assert.equal(preview.hasRowGitPreview(gitMarkRow({})), false);
    assert.doesNotMatch(actions, /gitMarkKind/);

    const detail = read("views/SessionDetailView.ets");
    const detailView = runInNewContext(stripTypeScriptTypes(`new class { ${
      detail.slice(detail.indexOf("  private gitGlyphState"), detail.indexOf("  private gitPrStateLabel"))}
      sessionHasChanges(): boolean { return false; } }`), { gitMarkGlyphState: mapping.state });
    // gitMerged is the git_merged resource and gitMergedBadge the badge one; both are iOS's merged purple.
    detailView.palette = { ...GIT_MARK_PALETTE, gitMerged: "PURPLE", gitDirty: "DIRTY", brandAccent: "ACCENT" };
    // The capsule: a PR shows its own glyph; a branch name keeps the branch glyph iOS draws beside it.
    const capsule = (more: Record<string, string | number>) => {
      const sess = gitMarkRow(more);
      return [detailView.gitGlyphState(sess), detailView.gitToneHex(sess)];
    };
    assert.deepEqual(capsule({ gitMark: "pushed", gitState: "pushed", branch: "feat/a" }), ["branch", "GREEN"]);
    assert.deepEqual(capsule({ gitMark: "merged", gitState: "merged", branch: "feat/a" }), ["branch", "PURPLE"]);
    assert.deepEqual(capsule({ gitMark: "pushed", gitPrNumber: 1, gitPrState: "open" }), ["pr_open", "GREEN"]);
    assert.deepEqual(capsule({ gitMark: "draft", gitPrNumber: 2, gitPrState: "draft" }), ["pr_open", "GRAY"]);
    assert.deepEqual(capsule({ gitMark: "merged", gitPrNumber: 3, gitPrState: "merged" }), ["merged", "PURPLE"]);
    // iOS has no red PR state: a closed PR is the pushed glyph in secondary ink.
    assert.deepEqual(capsule({ gitPrNumber: 4, gitPrState: "closed" }), ["pr_open", "GRAY"]);
    assert.equal(detailView.gitPrStateColor("closed"), "GRAY");
    // The popover header is iOS SessionGitDeliveryBox's state line, so it shows the mark itself.
    const header = (more: Record<string, string | number>) => detailView.gitDeliveryGlyphState(gitMarkRow(more));
    assert.equal(header({ gitMark: "pushed", gitState: "pushed" }), "pr_open");
    assert.equal(header({ gitMark: "merged", gitState: "merged" }), "merged");
    assert.equal(header({ gitMark: "draft", gitState: "pushed" }), "pr_open");
    assert.equal(header({ gitPrNumber: 4, gitPrState: "closed" }), "pr_open");
    assert.match(detail, /state: this\.gitDeliveryGlyphState\(this\.detail\.session\),\s*sizeVp: 15,\s*color: this\.gitToneHex\(this\.detail\.session\),\s*isDark: this\.palette\.isDark,\s*\}\)\s*Text\(this\.gitDeliveryHeadline\(this\.detail\.session\)\)/);
    assert.doesNotMatch(detail, /gitMarkKind/);
  });

  test("Clipped bubbles retain expansion and long press", () => {
    const her = read("views/HerAndOfficeView.ets");
    const detail = read("views/SessionDetailView.ets");
    assert.match(her.split("this.renderOwnerText(entry,")[1].split("@Builder")[0], /\.clip\(true\)[^]*?LongPressGesture\(\)/);
    assert.match(her.split("CollapsibleBubbleText({")[1].split("@Builder")[0], /onToggle:[^]*?this.expandedMessages =/);
    assert.match(detail.split("CollapsibleBubbleText({")[1].split("@Builder")[0], /onToggle:[^]*?toggleStepExpanded[^]*?\.clip\(true\)[^]*?renderUserBubbleContextMenu\(entry\), ResponseType.LongPress/);
  });

  test("Changes opens at medium height before expansion", () => {
    const host = read("pages/Index.ets");
    assert.match(host, /private sheetHostHeight\(\): SheetSize \{\s*if \(this.activeSheet\?\.kind === 'SessionChanges'\) return SheetSize.MEDIUM/);
    assert.match(host, /height: this.sheetHostHeight\(\),[^]*?detents: this.sheetHostDetents\(\)/);
  });

  test("Environment sessions through a node show running status and open the session", () => {
    const pane = read("views/EnvironmentsPane.ets");
    assert.match(pane, /sessionsThroughPickedNode\(\)[^]*?this.renderSessionRow\(s\)/);
    assert.match(pane, /RunningWaveDotsView[^]*?AppStore.instance.openSession\(s\)/);
  });

  for (const [file, id] of [["HerAndOfficeView", "to-end"], ["SessionDetailView", "session-bottom"]]) {
    test(id + " uses theme ink on surface", () => {
      const src = read("views/" + file + ".ets");
      const at = src.indexOf(".id('" + id + "')");
      const button = src.slice(src.lastIndexOf("Button({", at), src.indexOf(".onClick(", at));
      assert.match(button, /sys.symbol.arrow_down[^]*?fontColor\(\[this.palette.ink\]\)/);
      assert.match(button, /buttonStyle\(ButtonStyleMode.NORMAL\)\s*.backgroundColor\(this.palette.surface\)/);
      assert.doesNotMatch(button, /fixed_light_content|visualEffect/);
    });
  }

  test("Her send keeps contrast without double dimming", () => {
    const send = read("views/HerAndOfficeView.ets").split("name: 'arrow.up',")[1].split(".onClick(")[0];
    assert.match(send, /color: this.canSendComposer\(\) \? this.palette.fixedLight : this.palette.inkSecondary/);
    assert.match(send, /backgroundColor\(this.canSendComposer\(\) \? this.palette.brandAccent : this.palette.surfaceElevated\)/);
    assert.doesNotMatch(send, /\.opacity|visualEffect/);
  });

  test("Agent Providers uses the original 18vp terminal", () => {
    assert.match(read("views/EnvironmentsGrantsAccountView.ets"), /HermeshSymbol\(\{ name: 'terminal', sizeVp: 18, color: this.palette.ink \}\)\s*Text\(L\('Agent Providers'\)/);
    assert.ok(read("design/Theme.ets").includes("M7.2 9.2L10.2 12L7.2 14.8"));
  });

  test("Fork actions keep the three-node menu path and no retired icon references", () => {
    assert.ok(read("design/Theme.ets").includes("M7 7.8V16.2M17 10.2Q17 14 7 14.2"));
    for (const file of listEtsFiles(etsRootDir)) {
      assert.doesNotMatch(fs.readFileSync(file, "utf8"), /app.media.(session_fork|agent_providers_terminal)/);
    }
  });

  test("Ordinary session controls and the status inset share a light blur without a solid bar", () => {
    const bar = read("views/SessionDetailView.ets").split("  renderTopBar() {")[1].split("\n  }")[0];
    assert.match(bar, /session-back[^]*?session-more[^]*?ButtonType.Capsule[^]*?backgroundColor\(this.palette.surface\)/);
    const material = bar.slice(bar.lastIndexOf(".width('100%')"));
    assert.match(material, /top: this\.topInsetVp \+ 6, bottom: 8 \}\)\s*\.backgroundBlurStyle\(BlurStyle\.COMPONENT_THIN,/);
    assert.ok(material.includes("colorMode: this.palette.isDark ? ThemeColorMode.DARK : ThemeColorMode.LIGHT"));
    assert.ok(material.includes("adaptiveColor: AdaptiveColor.DEFAULT"));
    assert.ok(material.includes("scale: 0.4,"));
    assert.doesNotMatch(material, /backgroundColor|shadow|bloom/);
  });

  test("Her and ordinary messages clip the collapsed fade at their rounded bubble edges", () => {
    const her = read("views/HerAndOfficeView.ets");
    const detail = read("views/SessionDetailView.ets");
    assert.match(her, /renderOwnerText\(entry: HerListEntry[^]*?CollapsibleBubbleText\(\{/);
    const owner = her.split("this.renderOwnerText(entry,")[1]?.split(".opacity(")[0] ?? "";
    const user = detail.split("CollapsibleBubbleText({")[1]?.split(".bindContextMenu(")[0] ?? "";
    for (const bubble of [owner, user]) {
      assert.match(bubble, /\.backgroundColor\([^\n]*this\.palette\.bubble[^\n]*\)\s*\.borderRadius\(18\)\s*\.clip\(true\)/);
    }
  });

  const subPages = read("views/HerSubPagesView.ets");
  const subHeader = subPages.split("struct HerSubPageHeader {")[1]?.split("\n}")[0] ?? "";
  const buttons = subHeader.split("Button({ type: ButtonType.").slice(1);

  test("Her Settings uses the original 88vp pet without changing other subpage avatars", () => {
    const settings = subPages.split("struct HerSettingsPageView {")[1]?.split("\n}")[0] ?? "";
    assert.match(settings, /HerHeaderPetView\(\{\s*sizeVp: 88,\s*busy: this.herState.busyText.length > 0,\s*asleep: this.herState.statusPhase === 'offline',\s*greet: false/);
    assert.equal(subPages.match(/HerHeaderPetView\(/g)?.length, 1);
    assert.equal(subPages.match(/HerAvatarView\(/g)?.length, 5);
  });

  test("Machine detail header, actions and sheets use styled circles and capsules", () => {
    const env = read("views/EnvironmentsGrantsAccountView.ets");
    for (const name of ["EnvRouteHeaderBar", "MachineDetailRouteView"]) {
      const body = env.split("struct " + name + " {")[1]?.split("\n}")[0] ?? "";
      const actions = body.split(/\bButton\(/).slice(1);
      assert.equal(actions.length, name === "EnvRouteHeaderBar" ? 5 : 12);
      for (const action of actions) {
        const button = action.split(".onClick(")[0] ?? "";
        const icon = /^\{[^}]+\}\) \{\s*HermeshSymbol\(/.test(button);
        assert.ok(button.split("\n")[0]?.includes(icon ? "ButtonType.Circle" : "ButtonType.Capsule"));
        assert.match(button, /\.buttonStyle\(ButtonStyleMode\.[A-Z]+\)\s*\.backgroundColor\(/);
        assert.doesNotMatch(button, /\.borderRadius\(0\)/);
      }
    }
  });

  test("Her session rows match the filled 20vp drawer avatar with and without metadata", () => {
    const src = read("views/SidebarView.ets");
    for (const condition of ["row.isHer && !this.showMetadata", "row.isHer"]) {
      assert.ok(src.includes("if (" + condition + ") {") &&
        src.split("if (" + condition + ") {")[1]?.trimStart().startsWith("HerSmallCatView({ sizeVp: 20, filled: true })"));
    }
    for (const file of ["AccountSettingsAndSheetsView", "EnvironmentsGrantsAccountView"]) {
      const icons = read("views/" + file + ".ets").match(/HerSmallCatView\(\{[^}]+\}\)/g) ?? [];
      assert.ok(icons.length > 0);
      for (const icon of icons) assert.match(icon, /sizeVp: 20,\s*filled: true/);
    }
  });

  test("Her Settings header has circular icon buttons and capsule text buttons", () => {
    assert.match(subPages, /struct HerSettingsPageView[^]*?HerSubPageHeader\(\{[^}]*trailingIcon: this\.canRemoteDesktop/);
    assert.deepEqual(buttons.map(button => button.split(",")[0]), ["Circle", "Circle", "Capsule", "Capsule"]);
    assert.doesNotMatch(subHeader, /ButtonType\.Normal/);
  });

  test("Progress uses the circular system back arrow with the original back action", () => {
    assert.match(subPages, /struct HerProgressPageView[^]*?HerSubPageHeader\(\{\s*title: herL\('Progress'\)/);
    const back = buttons[0] ?? "";
    assert.match(back, /^Circle,.*\{\s*SymbolGlyph\(\$r\('sys\.symbol\.arrow_left'\)\)/);
    assert.match(back, /\.width\(40\)\s*\.height\(40\)/);
    assert.match(back, /\.accessibilityText\(L\('Back'\)\)\s*\.onClick\(\(\) => \{\s*this\.onBack\(\)/);
  });

  test("Ubuntu badge matches the three separated arcs and three nodes of iOS ubuntuArt", () => {
    const theme = read("design/Theme.ets");
    assert.match(theme, /combined\.includes\('ubuntu'\)\) return 'linux_ubuntu'/);
    assert.match(theme, /kind === 'linux_ubuntu'\) \{\s*Stack\(\{ alignContent: Alignment.Center \}\)[^]*?Image\(\$r\('app\.media\.ubuntu_mark'\)\)\s*\.width\(this\.sizeVp \* 0\.6\)\.height\(this\.sizeVp \* 0\.6\)\s*\.fillColor\(this\.distroInk\(kind\)\)/);
    assert.match(theme, /start \? '#FF6633' : '#DE4714'/);
    const svg = read("../resources/base/media/ubuntu_mark.svg");
    assert.match(svg, /viewBox="0 0 840 840"/);
    assert.equal(svg.match(/<path d="M[\d.]+ [\d.]+ A210 210 0 0 1 [\d.]+ [\d.]+"[^>]*stroke-width="68"/g)?.length, 3);
    assert.equal(svg.match(/<circle /g)?.length, 3);
    for (const center of ["125.000 420.000", "567.500 164.523", "567.500 675.477"]) {
      const [x, y] = center.split(" ");
      assert.ok(svg.includes('cx="' + x + '" cy="' + y + '" r="64"'));
    }
  });

  test("Usage and Limits close clears the store, dismisses the native sheet and releases its nonblocking host", () => {
    const usage = read("views/SidebarView.ets").split("export struct UsageLimitsSheetView")[1] ?? "";
    assert.match(usage, /\.accessibilityText\(L\('Close'\)\)\s*\.onClick\(\(\) => \{\s*AppStore\.instance\.closeSheet\(\)/);
    assert.match(read("model/AppModel.ets"), /closeSheet\(\): void \{\s*this.sheetBackHandler = null;\s*this.activeSheet = null;\s*this.notify\(\)/);
    const index = read("pages/Index.ets");
    assert.match(index, /this.sheetHostOpen = s.activeSheet !== null && s.phase === 'Ready'/);
    assert.match(index, /if \(s.activeSheet !== null \|\| this.activeSheet\?\.kind !== 'UsageLimits'\) \{\s*this.activeSheet = s.activeSheet/);
    assert.match(index, /Column\(\)\s*\.width\(0\)\s*\.height\(0\)\s*\.hitTestBehavior\(HitTestMode.None\)\s*\.bindSheet\(\s*\$\$this.sheetHostOpen,\s*this.renderSheetHostModal\(\)/);
    assert.match(index, /height: this.sheetHostHeight\(\),\s*onDisappear: \(\) => \{\s*if \(AppStore.instance.activeSheet === null\) this.activeSheet = null;/);
  });

  test("Her header buttons retain explicit native styles and palette backgrounds", () => {
    assert.equal(buttons.length, 4);
    for (const button of buttons) {
      assert.match(button, /\.buttonStyle\(ButtonStyleMode.NORMAL\)\s*\.backgroundColor\((this.trailingActive \? this.palette.brandAccent : )?this.palette.surface\)/);
    }
    assert.match(read("views/HerAndOfficeView.ets"), /HerHeaderPetView\(\{[^}]*\}\)\s*\}\s*\.padding\(0\)\s*\.width\(72\)\s*\.height\(72\)\s*\.buttonStyle\(ButtonStyleMode.TEXTUAL\)\s*\.backgroundColor\(Color.Transparent\)/);
  });

  test("Her headers, pet and Ubuntu badge have no glow in dark mode", () => {
    const badge = read("design/Theme.ets").split("export struct EnvironmentBadgeView")[1]?.split("\n}")[0] ?? "";
    assert.ok(badge.includes("ubuntu_mark"));
    for (const src of [subHeader, badge, read("views/HerHeaderPetView.ets")]) {
      assert.doesNotMatch(src, /\.(shadow|shadowBlur|bloom|visualEffect|backdropBlur)\b/);
    }
    assert.match(subPages, /this.activeTab === id && !this.palette.isDark\s*\? \{ radius: 8,[^}]*\}\s*: \{ radius: 0, color: Color.Transparent/);
  });

  test("N02-N07 Theme brand graphics and HerAvatarView eliminate Canvas 2D and setInterval in favor of native ArkUI components", () => {
    const theme = read("design/Theme.ets");
    const her = read("views/HerAndOfficeView.ets");
    const avatarBody = her.split("export struct HerAvatarView")[1]?.split("struct HerSecureCardView")[0] ?? "";

    assert.doesNotMatch(theme, /\bCanvas\(|CanvasRenderingContext2D|setInterval\(/);
    assert.match(theme, /this\.elevatedShadow && !this\.isDark/);
    assert.doesNotMatch(theme, /#00000000/);

    assert.ok(avatarBody.length > 0, "HerAvatarView must exist");
    assert.doesNotMatch(her, /\bCanvas\(|CanvasRenderingContext2D/, "HerAndOfficeView should have zero Canvas 2D drawing");
    assert.doesNotMatch(avatarBody, /setInterval\(/, "HerAvatarView should not use setInterval frame loops");
    assert.match(avatarBody, /Image\(\$r\('app\.media\.her_cat_body'\)\)/);
    assert.match(avatarBody, /Image\(\$r\('app\.media\.her_cat_wave_paw'\)\)/);
    assert.match(avatarBody, /Shape\(\)\s*\{/);
    assert.match(avatarBody, /\.radialGradient\(/);
    assert.match(avatarBody, /animateTo\(/);
    assert.match(avatarBody, /keyframeAnimateTo\(/);
    assert.match(avatarBody, /createAnimator\(/);

    const mediaDir = path.join(etsRootDir, "../resources/base/media");
    assert.ok(fs.existsSync(path.join(mediaDir, "her_cat.svg")), "her_cat.svg must exist");
    assert.ok(fs.existsSync(path.join(mediaDir, "her_cat_body.svg")), "her_cat_body.svg must exist");
    assert.ok(fs.existsSync(path.join(mediaDir, "her_cat_wave_paw.svg")), "her_cat_wave_paw.svg must exist");
  });

  test("Environments links preserve the original Canvas cubic controls, stroke order and dark mode", () => {
    const src = read("views/EnvironmentsPane.ets");
    const layer = src.split("private drawLinkMapCanvas(): void {")[1]?.split("\n  }")[0] ?? "";
    assert.match(layer, /map.anyAtWork && !this.palette.isDark/);
    assert.match(layer, /0\.13 \* n.baseLinkOpacity[^]*?setLineDash\(\[2, 5\]\)[^]*?ctx.lineWidth = 1;[^]*?if \(n.activeStrokeWidth > 0\)[^]*?ctx.lineCap = 'round'[^]*?ctx.lineWidth = n.activeStrokeWidth/);
    assert.equal(layer.match(/ctx.moveTo\(c.fromX, c.fromY\);\s*ctx.bezierCurveTo\(c.c1X, c.c1Y, c.c2X, c.c2Y, c.toX, c.toY\);/g)?.length, 2);
  });

  test("Background task sheet grows with visible tasks and scrolls at a page-relative cap", () => {
    const detail = read("views/SessionDetailView.ets");
    const method = detail.match(/private backgroundListMinHeight\(\): number \{[^]*?\n  \}/)?.[0] ?? "";
    const height = (running: number, finished: number, folded: boolean) =>
      runInNewContext(stripTypeScriptTypes("class List { " + method + " }\nList.prototype.backgroundListMinHeight.call(state)"), {
        state: {
          runningBackgroundTasks: () => Array(running),
          finishedBackgroundTasks: () => Array(finished),
          bgFoldRunning: false,
          bgFoldCompleted: folded,
        },
      }) as number;
    assert.ok(height(1, 0, false) >= 80);
    assert.ok(height(1, 2, false) > height(1, 2, true));
    assert.ok(height(10, 0, false) > 520);
    assert.match(detail, /this.bgListMaxHeight = Math.min\(520, Number\(next.height\) \* 0.6\)/);
    assert.match(detail, /this.renderSessionSheet\(\), \{\s*height: SheetSize.FIT_CONTENT,\s*preferType: SheetType.BOTTOM,\s*dragBar: true/);
    const list = detail.split("  renderBackgroundTasksSheet() {")[1]?.split("@Builder")[0] ?? "";
    assert.match(list, /Scroll\(\)[^]*?this.renderBackgroundTaskCard\(bt\)[^]*?minHeight: Math.min\(this.bgListMaxHeight, this.backgroundListMinHeight\(\)\),\s*maxHeight: this.bgListMaxHeight/);
    assert.doesNotMatch(list, /maxHeight: '70%'/);
  });

  test("Ordinary session entry binds the native menu without an unresolved $$this receiver", () => {
    // Node cannot mount ArkUI. CLT 26 emitted $$this literally at Button creation, before the menu opened.
    const detail = read("views/SessionDetailView.ets");
    assert.doesNotMatch(detail, /\.bindMenu\(\s*\$\$/);
    assert.match(detail, /\.bindMenu\(this\.moreMenuOpen, this\.moreActions\(\), \{\s*onDisappear: \(\) => \{ this\.moreMenuOpen = false;/);
  });

  test("Her Settings Clear Conversation and sibling buttons use native capsules", () => {
    const settings = subPages.split("struct HerSettingsPageView {")[1]?.split("\n}")[0] ?? "";
    assert.match(settings, /Button\(\{ type: ButtonType\.Capsule, stateEffect: true \}\) \{\s*Row\(\) \{\s*Text\(herL\('Clear Conversation'\)\)[^]*?\.backgroundColor\(this.palette.surface\)\s*\.borderRadius\(20\)[^]*?this.clearConfirmOpen = true/);
    assert.equal(settings.match(/ButtonType\.Capsule/g)?.length, settings.match(/\bButton\(/g)?.length);
  });

  test("Environments host logo uses the machine ID and distribution artwork instead of the card title", () => {
    const src = read("views/EnvironmentsPane.ets");
    assert.match(src, /machineVisualKindForNode\(node: LinkMapNodeDto\)[^]*?m.machineId === node.rawId\)\?\.visualKind/);
    assert.match(src, /lm-node-.*machineVisualKindForNode\(node\)/);
    assert.match(src, /renderLinkMapNodeOverlay\(node: LinkMapNodeDto\)[^]*?EnvironmentBadgeView\(\{\s*visualKind: this.machineVisualKindForNode\(node\)/);
    const kind = machineVisualKind({ machineName: "worker", status: { platform: "linux", deviceModel: "Ubuntu 24.04" } });
    assert.equal(kind, "linux_ubuntu");
    assert.ok(read("design/Theme.ets").includes("if (this.visualKind === '" + kind + "') return $r('app.media.overview_linux_ubuntu')"));
  });

  test("Session more menu and repository submenu use native MenuItem actions", () => {
    const detail = read("views/SessionDetailView.ets");
    assert.match(detail, /\.id\('session-more'\)[^]*?\.bindMenu\(this.moreMenuOpen, this.moreActions\(\)/);
    assert.doesNotMatch(detail, /renderMoreActionMenuPopup|\.bindPopup\(this.moreMenuOpen/);
    const menu = detail.split("  moreActions() {")[1]?.split("// --- Scrollable Transcript")[0] ?? "";
    assert.match(menu, /Menu\(\) \{[^]*?addableProjectIds\(\).length > 1\) \{\s*MenuItem\(\{[^]*?builder: \(\) => \{ this.renderRepositoryMenu\(\)/);
    assert.match(detail, /renderRepositoryMenu\(\) \{\s*Menu\(\) \{\s*this.renderRepositoryItems\(\)/);
    assert.match(detail, /renderRepositoryItems\(\) \{\s*ForEach\([^]*?this.addRepositoryToSession\(repoId\)/);
    assert.match(detail, /renderMoreMenuRow\(iconName:[^]*?MenuItem\(\(\) => \{\s*this.renderSessionMenuLabel[^]*?'session-side-chat'[^]*?\.enabled\(enabled\)\s*\.onClick\(\(\) => \{ action\(\);/);
    assert.match(menu, /symbolStartIcon: new SymbolGlyphModifier[^]*?builder: \(\) => \{ this.renderRepositoryMenu/);
    assert.match(menu, /this.detail.session.status === 'archived' \|\| this.detail.session.isArchivable/);
    assert.match(read("views/HerAndOfficeView.ets"), /\.bindMenu\(this.renderMoreMenu\(\)\)[^]*?renderMoreMenu\(\) \{\s*Menu\(\)/);
  });

  test("Session native menus share compact width, row heights, insets and icon spacing", () => {
    const detail = read("views/SessionDetailView.ets");
    const menu = detail.split("  renderMoreMenuRow(iconName:")[1]?.split("// --- Scrollable Transcript")[0] ?? "";
    for (const [key, value] of Object.entries({ WIDTH: 236, ROW: 38, SUBTITLE_ROW: 50, GAP: 7, INSET: 8 })) {
      assert.ok(detail.includes("const SESSION_MENU_" + key + ": number = " + value + ";"));
    }
    assert.equal(menu.match(/\.width\(SESSION_MENU_WIDTH\)\s*\.padding\(4\)/g)?.length, 2);
    assert.match(menu, /minHeight: subtitle.length > 0 \? SESSION_MENU_SUBTITLE_ROW : SESSION_MENU_ROW/);
    assert.equal(menu.match(/\.height\(SESSION_MENU_ROW\)/g)?.length, 2);
    assert.equal(menu.match(/left: SESSION_MENU_INSET, right: SESSION_MENU_INSET/g)?.length, 3);
    assert.match(menu, /Row\(\{ space: SESSION_MENU_GAP \}\)[^]*?Text\(label\)\s*\.fontSize\(14\)/);
  });

  test("Session more menu renders Fork Session and Background Tasks at the standard 17vp size", () => {
    const detail = read("views/SessionDetailView.ets");
    const row = detail.split("  renderSessionMenuLabel(iconName:")[1]?.split("@Builder")[0] ?? "";
    assert.match(detail, /renderMoreMenuRow\('session.fork', L\('Fork Session'\)[^]*?this.forkWholeSessionFromMenu\(\)/);
    assert.match(detail, /renderMoreMenuRow\(\s*'session.tasks',\s*L\('Background Tasks'\)/);
    assert.ok(row.includes("HermeshSymbol({ name: 'git.branch', sizeVp: 17"));
    assert.match(row, /SymbolGlyph\(iconName === 'session.tasks' \? \$r\('sys.symbol.code_square'\) :\s*resolveSystemSymbol\(iconName\)[^]*?\.fontSize\(17\)/);
    assert.ok(row.includes("iconName === 'session.fork'"));
  });

  test("Environments end-to-end encrypted card retains the 4563a114 container, hub and machine nodes", () => {
    const src = read("views/EnvironmentsPane.ets");
    const card = src.split("  renderLinkMapCard() {")[1]?.split("  renderLinkMapNodeOverlay(")[0] ?? "";
    const nodes = src.split("  renderLinkMapNodeOverlay(node: LinkMapNodeDto) {")[1]?.split("\n  }")[0] ?? "";
    assert.match(card, /Canvas\(this.linkCanvasCtx\)[^]*?HermeshMarkView\(\{\s*sizeVp: 28,[^]*?\.borderRadius\(25\)\s*\.backgroundColor\(this.palette.menu\)\s*\.border\(\{ width: 0.8, color: hexWithAlpha\(this.palette.ink, 0.1\)/);
    assert.match(card, /Text\(L\('End-to-end encrypted'\)\)\s*\.fontSize\(10\)[^]*?\.padding\(12\)\s*\.backgroundColor\(this.palette.surface\)\s*\.borderRadius\(26\)/);
    assert.match(nodes, /EnvironmentBadgeView\(\{\s*visualKind: this.machineVisualKindForNode\(node\),[^]*?sizeVp: 18,\s*tiled: false,\s*showDot: true/);
    assert.match(nodes, /this.palette.surfaceElevated\s*: this.palette.surfaceCode\s*\)\s*\.borderRadius\(14\)\s*\.border\(\{\s*width: node.selected \? 1.5 : 0.8/);
    assert.doesNotMatch(src, /LinkMapGraphicLayer|LinkMapCometsLayer/);
  });

  test("Machine visual kinds resolve device models and retain matching artwork resources", () => {
    const theme = read("design/Theme.ets");
    assert.match(read("../../../../sdk/index.ts"), /visualKind: machineVisualKind\(m\)/);
    assert.match(theme, /if \(this.visualKind.length > 0\) \{\s*Image\(this.overviewArt\(\)\)/);
    for (const model of ["Ubuntu", "Debian", "Arch Linux", "NixOS"]) {
      const kind = machineVisualKind({ deviceKind: "linux", machineName: "worker", status: { deviceModel: model } });
      assert.equal(kind, "linux_" + model.toLowerCase().split(" ")[0]);
    }
    for (const kind of ["linux_ubuntu", "linux_debian", "linux_arch", "linux_nixos", "linux", "windows", "macbook", "mac_mini", "mac_studio", "imac", "mac_pro"]) {
      const resource = "return $r('app.media.overview_" + kind + "')";
      assert.ok(theme.includes(kind === "linux" ? resource : "if (this.visualKind === '" + kind + "') " + resource));
      const svg = read("../resources/base/media/overview_" + kind + ".svg");
      if (kind === "linux_ubuntu") {
        assert.equal(svg.match(/A210 210/g)?.length, 3);
        assert.equal(svg.match(/r="64"/g)?.length, 3);
      }
      if (kind === "windows") assert.equal(svg.match(/<rect /g)?.length, 4);
    }
  });

  test("N18 Environments keeps the native 18-week Heatmap alongside the Canvas link map", () => {
    const overview = read("views/SidebarView.ets");
    assert.doesNotMatch(overview, /fillRoundedRect|drawHeatmapCanvas/);
    assert.match(read("views/EnvironmentsPane.ets"), /Canvas\(this.linkCanvasCtx\)[^]*?\.onReady\(\(\) => \{\s*this.linkCanvasReady = true;\s*this.drawLinkMapCanvas\(\)/);
    assert.match(overview, /heatmapCellMatrix\(view\)/);
    assert.match(overview, /HEATMAP_LEVEL_ALPHAS\[lvl\]/);
  });

  test("N19 OnboardingView uses native radialGradient aurora and ProgressType.Linear, and all hand-drawn 36x4 drag bars are removed across ETS", () => {
    const onboarding = read("views/OnboardingView.ets");

    assert.doesNotMatch(onboarding, /\bCanvas\(|CanvasRenderingContext2D/);
    assert.match(onboarding, /struct InkAuroraBackgroundView[\s\S]*?\.radialGradient\(/);
    assert.match(onboarding, /struct LockScreenAuroraWallpaperView[\s\S]*?\.radialGradient\(/);
    assert.ok((onboarding.match(/type:\s*ProgressType\.Linear/g) ?? []).length >= 2);
    assert.match(onboarding, /new LinearGradient\(/);

    for (const file of listEtsFiles(etsRootDir)) {
      assert.equal(has36x4Grabber(fs.readFileSync(file, "utf8")), false, path.relative(etsRootDir, file));
    }
  });

  test("Only the Her pet, Environments link map and remote desktop pointer use Canvas", () => {
    const canvases: string[] = [];
    for (const file of listEtsFiles(etsRootDir)) {
      for (const match of fs.readFileSync(file, "utf8").replace(/^\s*\/\/.*$/gm, "").matchAll(/\bCanvas\s*\(([^)]*)\)/g)) {
        canvases.push(path.basename(file) + ":" + match[1]);
      }
    }
    assert.deepEqual(canvases.sort(), ["EnvironmentsPane.ets:this.linkCanvasCtx", "HerHeaderPetView.ets:this.ctx", "ScreenAndSigningOverlays.ets:this.marksCtx"]);
  });
});
