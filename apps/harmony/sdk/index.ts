// Clean nominal SDK facade exported to HarmonyOS ArkTS (.ets) and Node unit tests.
// Installs ArkJS Web-standard polyfills first, then exposes nominal ViewModels & controllers
// backed by @bufbuild/protobuf, @hermesh/core, @hermesh/her-client, SigningPreview, Notice,
// Markdown (swift-cmark), Terminal, and DemoService.

import "./polyfills.ts";
import { installArkJsPolyfills, type ArkJsHostConstructors } from "./polyfills.ts";
import { create, equals } from "@bufbuild/protobuf";
import type { PermissionMode } from "@hermesh/her-protocol";
import {
  AgentDefaultsSchema,
  AgentSpeed,
  MaintainProviderSchema,
  NetworkProxyConfigSchema,
  PairingKind,
  ProjectGroupMemberSchema,
  ProxyMode,
  RuntimeMode,
  SetProjectGroupSchema,
  ShareRole,
  TaskVisibility,
  Workspace,
} from "@hermesh/proto/identity";
import {
  ClientSchema,
  DeviceSchema,
  GrantSpecSchema,
  MigrationDecisionKind,
  MigrationPhase,
  MigrationRunningPolicy,
  type Client,
  type Device,
  type GetStatusResponse,
  MachineSchema,
  type Machine,
  type MigrateSessionProgress,
  type PairingDetails,
  type Project,
  type SigningRequest,
  type Wake,
  type WatchResponse,
} from "@hermesh/proto/local";
import {
  AgentProblem,
  AgentStatusSchema,
  StorageCleanupPhase,
  WorkspaceBlock,
  type NetworkProxyStatus,
  type StorageCleanupStatus,
} from "@hermesh/proto/machine";
import { PublishMode, type PublishedSession, type PublishedSessionViewer } from "@hermesh/proto/publish";
import { NamedKey } from "@hermesh/proto/screen";
import {
  ApprovalDecision,
  AttachmentRefSchema,
  DispatchIntent,
  FailureKind,
  FileContentKind,
  FileNow,
  FileRefKind,
  ImportItemSchema,
  ImportState,
  InteractionMode,
  MessageEditSchema,
  MessageQuoteSchema,
  ModelSelectionSchema,
  OptionValueSchema,
  QuestionAnswerSchema,
  QueueOperation,
  RewindMode,
  RuntimeRequestKind,
  SessionEventSchema,
  SessionProjectionSchema,
  SessionSchema,
  SessionStatus,
  TurnItemKind,
  WorkspaceStrategySchema,
  type ImportJob,
  type ImportableSession,
  type ProviderInstance,
  type QuestionItem,
  type RuntimeRequest,
  type Session,
  type SessionEvent,
  type SessionProjection,
} from "@hermesh/proto/session";
import { pickAgentMachine, projectWorktree } from "@hermesh/core/composer";
import { evaluateMigrationTarget } from "@hermesh/core/migration";
import { finishedTurns } from "@hermesh/core/unread";
import { sideChatUnread } from "@hermesh/core/sideChat";
export {
  ScreenTyping,
  screenKeyBarInsertDelta,
  screenViewportFraction,
  type ScreenEcho,
  type ScreenRectDto,
} from "./screenTyping.ts";
export { sideCommand } from "@hermesh/core/sideChat";
import { canAskHerToInstall, herProviderInstallPrompt } from "@hermesh/core/herProviderInstall";
import { hasProviderUpdate, joinFolderPath, machineVisualKind } from "@hermesh/core/machines";
export { hasProviderUpdate };
export {
  folderCrumbs,
  folderName,
  isUnchoosableFolderRoot,
  joinFolderPath,
  normalizeBrowserPath,
  type FolderCrumb,
} from "@hermesh/core/machines";
import {
  groupBranches,
  isProjectGroup,
  listedProjects,
  memberProjectId as coreMemberProjectId,
  namesInAnyScript,
} from "@hermesh/core/groups";
export { listedProjects };
import { addedTo, asksOf, canPublish, newerTurns } from "@hermesh/core/published";
import {
  HER_AGENT,
  displayTitle,
  herChildren,
  herParentOf,
  isChannelPlace,
  isHerConversation,
  mergeSessions,
  updatedDate,
} from "@hermesh/core/sessions";
import { projectIdFromFolder as coreProjectIdFromFolder } from "@hermesh/core/signin";
import { agoText, listTime } from "@hermesh/core/text";

export { agoText };
import {
  createGitRefreshScheduler,
  type GitRefreshScheduler,
} from "@hermesh/core/gitRefresh";
import { applySessionEvent, mergeSessionProjectionPage, pendingRequestOf, queuedRunsOf } from "@hermesh/core/threads";
import {
  activeTodoSteps,
  liveReasoningText,
  sessionFocusText,
  sessionTranscript,
  sessionWork,
  type TodoStepView,
} from "@hermesh/core/transcript";
import { createDemoController, type DemoController } from "./demoService.ts";
import {
  fileOfCode,
  fileOfLink,
  fileView,
  pageTabTitle,
  groupChangesByRepo,
  parseUnifiedDiff,
  type DiffFile,
} from "./fileRefs.ts";
export { pageTabTitle };
import {
  HER_CURATED_CONNECTOR_CATALOG,
  HerController,
  browserInstallProgressText,
  herChannelAccountLine,
  herChannelPlaceLine,
  herChannelStateText,
  isHeadlessLinuxBrowser,
  liveBrowserFrameMatches,
  herReadPercent,
  herReadingKey,
  herThinkingForModel,
  parseHerModelReference,
  visibleModelGroups,
  type HerApprovalCardDto,
  type HerApprovalDiffLineDto,
  type HerAttachmentFileDto,
  type HerEditMessageDto,
  type HerPictureInputDto,
  type HerSendMessageOptionsDto,
  type HerModelRefDto,
  type HerThinkingFallbackDto,
  type HerBrowserSettingsDto,
  type HerBrowserSiteExceptionDto,
  type HerCatalogConnectorDto,
  type HerChannelAccountDetailDto,
  type HerChannelAccountDto,
  type HerChannelConnectedDto,
  type HerChannelPersonDto,
  type HerChannelPlaceDto,
  type HerChannelRegistrationDto,
  type HerChannelsViewDto,
  type HerConnectorDetailDto,
  type HerConnectorItemDto,
  type HerConnectorProbeSaveResultDto,
  type HerConnectorToolDto,
  type HerConnectorsViewDto,
  type HerConsoleHttpResponseDto,
  type HerConsoleLoopbackFetcher,
  type HerConversationRowDto,
  type HerDelegatedSessionCardDto,
  type HerDelegatedTaskRowDto,
  type HerDeliverableDayGroupDto,
  type HerDeliverableItemDto,
  type HerDeliverablesViewDto,
  type HerDeliverySourceOptionDto,
  type HerDeliveryVersionDto,
  type HerInlineImageDto,
  type HerLiveBrowserFrameDto,
  type HerLiveBrowserInputDto,
  type HerMachineOptionDto,
  type HerMainStateDto,
  type HerMemoryDto,
  type HerMemoryPageDto,
  type HerModelGroupDto,
  type HerModelItemDto,
  type HerModelsSettingsDto,
  type HerOAuthResultDto,
  type HerProgressAgentDetailDto,
  type HerProgressPostDto,
  type HerProviderRowDto,
  browserAllSitesEdits,
  browserExtensionEdits,
  browserSiteEdits,
  browserSiteKey,
  extractHerReturnedInput,
  type HerReplyQuoteDto,
  type HerReturnedInputDto,
  type HerRoutineDetailDto,
  type HerRoutineEventDto,
  type HerRoutineGroupDto,
  type HerRoutineItemDto,
  type HerRoutineRunDetailDto,
  type HerRoutineRunRowDto,
  type HerRoutineSourceDto,
  type HerSecureCardDto,
  type HerSecureCardFieldDto,
  type HerSkillDetailDto,
  type HerSkillFileEntryDto,
  type HerSkillInstallResultDto,
  type HerSkillItemDto,
  type HerSkillSegmentDto,
  type HerSkillsViewDto,
  type HerStepRowDto,
  type HerStoragePartDto,
  type HerStorageUsageDto,
  type HerSubscriptionStatusDto,
  type HerTeamWorkCardDto,
  type HerWorkGroupDto,
  type HerWebSearchDto,
  type HerWebSearchSourceDto,
  type HerWebSearchTestDto,
  type OfficeDocumentPageDto,
  type OfficePreviewFn,
  type OfficeReviewActivityDto,
  type OfficeReviewChangeLineDto,
  type OfficeReviewDto,
  type OfficeReviewGroupDto,
  type WorkbookCellDto,
  type WorkbookTileDto,
} from "./herController.ts";
import { hostedAccountDeletionBrowserUrl } from "./hostedDeletion.ts";
export {
  screenLinkTransition,
  screenResumeAllowed,
  type ScreenLinkTransitionDto,
} from "./screenState.ts";
export {
  connectionNoticeFor,
  formatStepClock,
  isRetryingConnectionNotice,
  shouldShowStepWait,
  STEP_WAIT_MIN_SEC,
  STEP_WAIT_TURN_GAP_SEC,
  type SessionConnectionFactsDto,
} from "./sessionStatus.ts";
export {
  assetMimeType,
  gitCompareUrl,
  gitEncodeRefPath,
  gitHttpsUrl,
  gitOpenBranchUrl,
  gitRepoBaseUrl,
  referencedRelativeAssetPaths,
  refersToOwnFiles,
  relativeAssetRequestPath,
  resolveRelativeSessionAssetPath,
} from "./gitLinks.ts";
import type { ProviderModelOptionDto } from "./providerDefaults.ts";
import {
  EnvironmentOrderStabilizer,
  environmentSortTierRank,
  resolveEnvironmentConnectionState,
  type EnvironmentConnectionContext,
  type EnvironmentConnectionDto,
  type EnvironmentMachineStateInput,
  type EnvironmentOrderItemDto,
  type EnvironmentOrderOptionsDto,
  type EnvironmentOrderResultDto,
} from "./environmentOrder.ts";
export {
  EnvironmentOrderStabilizer,
  environmentSortTierRank,
  resolveEnvironmentConnectionState,
  type EnvironmentConnectionContext,
  type EnvironmentConnectionDto,
  type EnvironmentMachineStateInput,
  type EnvironmentOrderItemDto,
  type EnvironmentOrderOptionsDto,
  type EnvironmentOrderResultDto,
};
export { hostedAccountDeletionBrowserUrl };
export {
  providerEffortAfterModelChange,
  providerEffortChoices,
  providerEffortsForModel,
  providerHasEffortPicker,
  providerModelsStateView,
  providerModelTitle,
  type ProviderDefaultsShape,
  type ProviderModelsStateView,
  type ProviderModelOptionDto,
} from "./providerDefaults.ts";
import {
  herCacheFilePath,
  herFilePreviewKind,
  moveWebSearchSourceOrder,
  parseHerChannelMessage,
  type HerChannelMessageDto,
  type HerFileCacheHost,
} from "./herParity.ts";
export {
  herCacheFilePath,
  herFilePreviewKind,
  moveWebSearchSourceOrder,
  parseHerChannelMessage,
  visibleModelGroups,
  type HerChannelMessageDto,
  type HerFileCacheHost,
};
import {
  HARMONY_BEARER_BLUETOOTH,
  HARMONY_BEARER_CELLULAR,
  HARMONY_BEARER_ETHERNET,
  HARMONY_BEARER_VPN,
  HARMONY_BEARER_WIFI,
  HARMONY_NET_CAP_INTERNET,
  HARMONY_NET_CAP_PORTAL,
  HARMONY_NET_CAP_VALIDATED,
  NetworkMonitorTracker,
  isCellularOnlySignature,
  networkSignatureFromCapabilities,
  type NetworkTransitionAction,
  type NetworkTransitionResult,
} from "./networkState.ts";
import {
  buildHostedLoginUrl,
  buildJoinInviteUrl,
  buildUsageQueries,
  cleanClientDisplayLabel,
  computeAgentLimits,
  computeEnvironmentCards,
  computeLinkMap,
  computeNextGuideStep,
  computeReminders,
  createPkcePair,
  isPlainHttpAddress,
  machineProblem,
  normalizeNetworkProxyUrl,
  parseHermeshDeepLink,
  parseProxyBypassEntries,
  parseRelayConnectAddress,
  projectUsageView,
  resolveConnectUrlFromWellKnown,
  resolveSenderLabel,
  splitWakeWebhookPaste,
  withoutSolvedReminders,
  type AgentLimitBarDto,
  type AgentLimitCardDto,
  type EnvironmentAgentDto,
  type EnvironmentCardDto,
  type GuideStepDto,
  type LinkMapBezierDto,
  type LinkMapDto,
  type LinkMapEdgeDto,
  type LinkMapNodeDto,
  type LinkFocusDto,
  type MachineProblemDto,
  type NormalizedProxyUrlDto,
  type ParsedDeepLinkDto,
  type PkcePairDto,
  type PutOffReminderDto,
  type RelayConnectAddressDto,
  type ReminderDto,
  type ReminderOptionsDto,
  type UsageBucketDto,
  type UsageChoiceItemDto,
  type UsageFactDto,
  type UsageFilterChoicesDto,
  type UsageHeatmapCellDto,
  type UsageMachineChoiceDto,
  type UsageMeasureDto,
  type UsagePartDto,
  type UsageViewDto,
  type WakeWebhookPartsDto,
} from "./linksAndStats.ts";
import {
  HarmonyClient,
  decodeScreenEvent,
  encodeScreenButton,
  encodeScreenClipboard,
  encodeScreenKey,
  encodeScreenMove,
  encodeScreenShowPointer,
  encodeScreenText,
  encodeScreenView,
  encodeScreenWheel,
  newCommandId,
  type FfiTransport,
  type StreamHandle,
} from "./localApi.ts";
import {
  buildMarkdownBlocks,
  decoratedPrompt,
  decoratedRuns,
  liftMath,
  sanitizeStreamingMarkdown,
  unwrapCarousels,
  type MdBlock,
  type MdInlineRun,
} from "./markdown.ts";
import {
  applyNoticeToBadgeItems,
  badgeItemForDelivery,
  badgeItemsFromWorld,
  buildNotificationWantParams,
  deriveNoticeHpkeKeyNonce,
  formatNoticeContent,
  isNoticeDeliverySettled,
  noticeAvatarName,
  noticeBrief,
  noticeDeliveryRecordFromFormatted,
  noticeExcerpt,
  notifyIdForThread,
  openSealedNotice,
  quickAnswerable,
  type FormattedNoticeContent,
  type NoticeCryptoProvider,
  type NoticeDeliveryRecord,
} from "./notice.ts";
import {
  SCRATCH_PROJECT,
  SECTION_EXPAND_STEP,
  SECTION_INITIAL_LIMIT,
  SessionReadTracker,
  applyWatch,
  buildGrantSpecFromScope,
  composerPrimaryAction,
  countArchivedSearchMatches,
  crossProviderSwitchFrom,
  cycleReasoningSelection,
  defaultGrantScope,
  emptyWorld,
  evaluateContinueOnMenu,
  filterAndSearchSessions,
  isGrantScopeComplete,
  paginateSessionProjection,
  phaseText,
  pickComposerMachine,
  projectComposerCatalog,
  projectGrantScope,
  projectGroupedChanges,
  projectOnMachine,
  projectRichSessionDetail,
  projectSessionSections,
  removedSharedSessionIds,
  selectModel,
  stateKnown,
  statusTitle,
  toggleInteractionMode,
  withKnownState,
  buildSidePanelTab,
  closeSidePanelTab,
  combineQueuedRunsPayload,
  archiveKeptToastText,
  archiveToastText,
  formatSingleProjectBranches,
  migrationBlockedMessage,
  migrationShortReason,
  openSidePanelTab,
  resolveNewSessionWorkspace,
  withReasoning,
  type AttachmentRefDto,
  type BackgroundTaskDto,
  type BranchListItemDto,
  type ChangedFileEntry,
  type ChangedRepoGroup,
  type CombinedQueuePayloadDto,
  type ComposerBranchDto,
  type ComposerCatalogDto,
  type ComposerModelDto,
  type ComposerProjectGroupSummaryDto,
  type ComposerProjectMemberDto,
  type ComposerProviderDto,
  type ComposerReasoningChoiceDto,
  type ContinueOnMenuStateDto,
  type DeliverableItemDto,
  type FailedWorkspaceSwitchDto,
  type GrantScopeEditorDto,
  type GroupBranchDto,
  type GroupedDirDiffDto,
  type MarkSeenTriggerDto,
  type MessageProposalDto,
  type MessageQuoteDto,
  type MigrationPreflightDto,
  type MigrationTargetOptionDto,
  type ParsedFileDiff,
  type PlanReviewDetailDto,
  type PublishedViewerDto,
  type QueuedRunDto,
  type ResolvedFileMetaDto,
  type ResolvedWorkspaceDto,
  type RichCheckpointDto,
  type RichPendingRequestDto,
  type RichQuestionOptionDto,
  type RichQuestionStepDto,
  type RichSessionDetailDto,
  type RichSessionFailureBannerDto,
  type RichTranscriptStepDto,
  type SecretInputDetailDto,
  type SessionBranchesDto,
  type SessionEmailInviteDto,
  type SessionListOptionsDto,
  type SessionPublishInfoDto,
  type SidePanelTabDto,
  type SidePanelTabKind,
  type SessionReadState,
  type SessionReadTrackerOptions,
  type SessionSearchFilterDto,
  type SessionSectionDto,
  type SessionShareEntryDto,
  type SessionShareInfoDto,
  type SessionShareJoinRequestDto,
  type SessionTreeRowDto,
  type SessionViewerPresenceDto,
  type SettledQuestionChoiceDto,
  type SettledQuestionRowDto,
  type TodoSpineWindow,
  type ToolApprovalDetailDto,
  type ToolCallDetailDto,
  type TransientRetryDto,
  type WorkspaceDetailItemDto,
  type World,
} from "./sessionsController.ts";
import {
  base64Decode,
  base64Encode,
  bytesToHex,
  concatBytes,
  hexToBytes,
  sha256,
} from "./sha256.ts";
import {
  SIGNING_TYPES,
  matchesSigningExpectation,
  SigningRefusalBatchError,
  SigningRefusalError,
  codingAgentTitle,
  fingerprint,
  isFirstSetupBatch,
  isReissueBatch,
  joinMatch,
  joinMatchCodeForRequest,
  keyId,
  previewSigningBatch,
  previewSingleRequest,
  signingAuthReason,
  signingInput,
  verificationCode,
  type JoinMatchInfo,
  type SigningCallerInfo,
  type SigningCard,
  type SigningCardRow,
  type SigningHints,
} from "./signingPreview.ts";
import {
  L,
  STRING_BUNDLES,
  SUPPORTED_LANGUAGES,
  chooseLanguage,
  currentBcp47Locale,
  currentLanguage,
  formatDateOnly,
  formatDateTime,
  formatSwiftString,
  herL,
  kitL,
  mailLocale,
  registerStringTable as rawRegisterStringTable,
  sessionsL,
  setStringTableLoader as rawSetStringTableLoader,
  translate,
  useLanguage as applyLanguage,
  type StringTable,
} from "./strings.ts";
import { emailErrorText, inviteErrorText, mappedError, publishError } from "./shareErrors.ts";
import {
  cleanShellCommand,
  effectiveCodeLang,
  hasHiddenBidiChars,
  inspectRunnableShell,
  isDestructiveShell,
  maskSecrets,
  parseTerminalLines,
  stripTerminalEscapes,
  type RunnableShellPlan,
  type TerminalLine,
} from "./terminal.ts";

// --- Supplemental 5-Language SDK String Defaults ---
// Ensures 100% 5-language resolution across all SDK controllers even before rawfile tables load,
// while letting any entry in rawfile/strings/<bundle>/<lang>.json (harmony.json) take precedence.

const SDK_SUPPLEMENTAL_STRINGS: Record<string, Record<string, string>> = {
  en: {
    "Update Hermesh on this machine first": "Update Hermesh on this machine first",
    "Choose a computer for Her to run on": "Choose a computer for Her to run on",
    "Connect an AI model to talk with Her": "Connect an AI model to talk with Her",
    "Opens this Chrome tab on %@ so you can sign in directly.": "Opens this Chrome tab on %@ so you can sign in directly.",
    "Similar commands won’t ask again in this conversation.": "Similar commands won’t ask again in this conversation.",
    "Not connected to conversation": "Not connected to conversation",
    "Not connected to environment": "Not connected to environment",
    "Enter a valid proxy server URL": "Enter a valid proxy server URL",
    "Proxy URL contains invalid characters": "Proxy URL contains invalid characters",
    "Unsupported proxy protocol": "Unsupported proxy protocol",
    "Proxy URL must not contain a path or query": "Proxy URL must not contain a path or query",
    "Proxy URL must include a valid port (1–65535)": "Proxy URL must include a valid port (1–65535)",
    "Viewer": "Viewer",
  },
  "zh-Hans": {
    "Update Hermesh on this machine first": "请先更新这台电脑上的 Hermesh",
    "Choose a computer for Her to run on": "选择一台电脑来运行 Her",
    "Connect an AI model to talk with Her": "连接 AI 模型即可与 Her 对话",
    "Opens this Chrome tab on %@ so you can sign in directly.": "将在 %@ 上打开此 Chrome 标签页，方便你直接登录。",
    "Similar commands won’t ask again in this conversation.": "在本次对话中，类似命令不再重复询问。",
    "Not connected to conversation": "未连接到对话",
    "Not connected to environment": "未连接到环境",
    "Enter a valid proxy server URL": "请输入有效的代理服务器地址",
    "Proxy URL contains invalid characters": "代理地址包含无效字符",
    "Unsupported proxy protocol": "不支持的代理协议",
    "Proxy URL must not contain a path or query": "代理地址不能包含路径或查询参数",
    "Proxy URL must include a valid port (1–65535)": "代理地址必须包含有效端口（1–65535）",
    "Viewer": "访客",
  },
  ja: {
    "Update Hermesh on this machine first": "先にこのコンピュータの Hermesh を更新してください",
    "Choose a computer for Her to run on": "Her を実行するコンピュータを選択してください",
    "Connect an AI model to talk with Her": "AI モデルを接続すると Her と話せます",
    "Opens this Chrome tab on %@ so you can sign in directly.": "直接サインインできるよう、%@ でこの Chrome タブを開きます。",
    "Similar commands won’t ask again in this conversation.": "この会話では同様のコマンドについて再度確認しません。",
    "Not connected to conversation": "会話に接続されていません",
    "Not connected to environment": "環境に接続されていません",
    "Enter a valid proxy server URL": "有効なプロキシサーバーの URL を入力してください",
    "Proxy URL contains invalid characters": "プロキシ URL に無効な文字が含まれています",
    "Unsupported proxy protocol": "サポートされていないプロキシプロトコルです",
    "Proxy URL must not contain a path or query": "プロキシ URL にパスやクエリを含めることはできません",
    "Proxy URL must include a valid port (1–65535)": "プロキシ URL には有効なポート番号（1〜65535）が必要です",
    "Viewer": "閲覧者",
  },
  ko: {
    "Update Hermesh on this machine first": "먼저 이 컴퓨터의 Hermesh를 업데이트하세요",
    "Choose a computer for Her to run on": "Her를 실행할 컴퓨터를 선택하세요",
    "Connect an AI model to talk with Her": "AI 모델을 연결하면 Her와 대화할 수 있습니다",
    "Opens this Chrome tab on %@ so you can sign in directly.": "직접 로그인할 수 있도록 %@에서 이 Chrome 탭을 엽니다.",
    "Similar commands won’t ask again in this conversation.": "이 대화에서는 비슷한 명령을 다시 묻지 않습니다.",
    "Not connected to conversation": "대화에 연결되지 않음",
    "Not connected to environment": "환경에 연결되지 않음",
    "Enter a valid proxy server URL": "유효한 프록시 서버 URL을 입력하세요",
    "Proxy URL contains invalid characters": "프록시 URL에 잘못된 문자가 포함되어 있습니다",
    "Unsupported proxy protocol": "지원되지 않는 프록시 프로토콜입니다",
    "Proxy URL must not contain a path or query": "프록시 URL에는 경로나 쿼리를 포함할 수 없습니다",
    "Proxy URL must include a valid port (1–65535)": "프록시 URL에는 유효한 포트(1–65535)가 포함되어야 합니다",
    "Viewer": "열람자",
  },
  de: {
    "Update Hermesh on this machine first": "Aktualisiere zuerst Hermesh auf diesem Computer",
    "Choose a computer for Her to run on": "Wähle einen Computer aus, auf dem Her laufen soll",
    "Connect an AI model to talk with Her": "Verbinde ein KI-Modell, um mit Her zu sprechen",
    "Opens this Chrome tab on %@ so you can sign in directly.": "Öffnet diesen Chrome-Tab auf %@, damit du dich direkt anmelden kannst.",
    "Similar commands won’t ask again in this conversation.": "Ähnliche Befehle fragen in dieser Unterhaltung nicht erneut nach.",
    "Not connected to conversation": "Nicht mit der Unterhaltung verbunden",
    "Not connected to environment": "Nicht mit der Umgebung verbunden",
    "Enter a valid proxy server URL": "Gib eine gültige Proxyserver-URL ein",
    "Proxy URL contains invalid characters": "Die Proxy-URL enthält ungültige Zeichen",
    "Unsupported proxy protocol": "Nicht unterstütztes Proxy-Protokoll",
    "Proxy URL must not contain a path or query": "Die Proxy-URL darf keinen Pfad und keine Abfrage enthalten",
    "Proxy URL must include a valid port (1–65535)": "Die Proxy-URL muss einen gültigen Port (1–65535) enthalten",
    "Viewer": "Betrachter",
  },
};

function mergeSupplementalStrings(bundle: string, lang: string, table: StringTable): StringTable {
  if (bundle !== STRING_BUNDLES.APP && bundle !== STRING_BUNDLES.HER) {
    return table;
  }
  const defaults = SDK_SUPPLEMENTAL_STRINGS[lang];
  if (!defaults) {
    return table;
  }
  return { ...defaults, ...table };
}

for (const lang of SUPPORTED_LANGUAGES) {
  const defaults = SDK_SUPPLEMENTAL_STRINGS[lang];
  if (defaults) {
    rawRegisterStringTable(STRING_BUNDLES.APP, lang, { ...defaults });
  }
}

export function registerStringTable(bundle: string, lang: string, table: StringTable): void {
  rawRegisterStringTable(bundle, lang, mergeSupplementalStrings(bundle, lang, table));
}

export function setStringTableLoader(loader: (bundle: string, lang: string) => StringTable | null): void {
  rawSetStringTableLoader((bundle, lang) => {
    const loaded = loader(bundle, lang);
    return mergeSupplementalStrings(bundle, lang, loaded ?? {});
  });
}

export const selectLanguage = applyLanguage;

// --- Nominal DTOs for ArkTS UI ---

export interface StatusDto {
  initialized: boolean;
  ownerId: string;
  relayUrl: string;
  relayConnected: boolean;
  hosted: boolean;
  selfHosted: boolean;
  account: string;
  accountAvatarUrl: string;
  version: string;
  deviceKeyId: string;
  mcpAllowed: boolean;
  signedOut: boolean;
  removed: boolean;
  erased: string;
  erasedBy: string;
  erasedPending: string[];
  consoleUrl: string;
  connectAddress: string;
  mcpUrl: string;
  mcpInherited: boolean;
  relayPhase: string;
  relayRttMs: number;
  relayLastError: string;
  relayRetryCount: number;
}

export interface AgentLimitWindowDto {
  minutes: number;
  usedPercent: number;
  resetsAtSec: number;
}

export interface AgentProviderDto {
  name: string;
  title: string;
  available: boolean;
  disabled: boolean;
  loggedIn: boolean;
  version: string;
  models: string[];
  efforts: string[];
  plan: string;
  windows: AgentLimitWindowDto[];
}

export interface MachineDto {
  methods: string[];
  herMethods: string[];
  canAskHer: boolean;
  namesInAnyScript: boolean;
  machineId: string;
  name: string;
  visualKind: string;
  platform: string;
  online: boolean;
  syncing: boolean;
  paused: boolean;
  version: string;
  diskFreeGb: string;
  herEnabled: boolean;
  herRunning: boolean;
  herLacksGrant: boolean;
  herUnread: number;
  screenAvailable: boolean;
  screenCanControl: boolean;
  agents: AgentProviderDto[];
  local: boolean;
  unreachableError: string;
  lastSeenSec: number;
  runningSessions: number;
  tunnelPhase: string;
  tunnelPath: string;
  tunnelRttMs: number;
  tunnelLastError: string;
  updateSupported: boolean;
  availableUpdateVersion: string;
  abilities: string[];
  screenOff: boolean;
  screenError: string;
  screenViewer: string;
  screenWay: string;
  proxyMode: string;
  proxyUrl: string;
  detectedSystemProxy: string;
}

export interface ProjectDto {
  isRepo: boolean;
  offByDefaultIds: string[];
  machineId: string;
  projectId: string;
  path: string;
  repoUrl: string;
  defaultBranch: string;
  description: string;
  agents: string[];
  isGroup: boolean;
  memberIds: string[];
  useWorktree: boolean;
  unlisted: boolean;
}

export interface ClientGrantDto {
  clientId: string;
  grantId: string;
  label: string;
  online: boolean;
  expiresAtText: string;
  machinesScope: string;
  projectsScope: string;
  agentsScope: string;
  custodian: string;
  revoked: boolean;
  herMachineId: string;
  fingerprint: string;
  lastSeenSec: number;
  daysLeft: number;
  /** Whether the grant has an explicit scope spec (a grant still being signed has none). */
  hasSpec: boolean;
  machineIds: string[];
  projectIds: string[];
}

export interface GrantReachDto {
  clientId: string;
  label: string;
  all: boolean;
}

export interface DeviceDto {
  keyId: string;
  label: string;
  platform: string;
  thisDevice: boolean;
  machineId: string;
  machineOnline: boolean;
}

export interface PairingDto {
  code: string;
  verificationCode: string;
  kind: "device" | "machine" | "client";
  label: string;
  hostname: string;
  custodian: string;
  platform: string;
  confirmed: boolean;
}

export interface QuestionOptionDto {
  label: string;
}

export interface QuestionItemDto {
  id: string;
  header: string;
  text: string;
  multiSelect: boolean;
  allowOther: boolean;
  secret: boolean;
  optional: boolean;
  options: QuestionOptionDto[];
}

export interface PendingRequestDto {
  requestId: string;
  kind: "question" | "tool" | "plan" | "other";
  title: string;
  summary: string;
  command: string;
  questions: QuestionItemDto[];
}

export interface SessionCardDto {
  sessionId: string;
  machineId: string;
  machineName: string;
  projectId: string;
  title: string;
  agent: string;
  agentTitle: string;
  model: string;
  status: "running" | "waiting" | "paused" | "idle" | "failed" | "archived";
  branch: string;
  updatedAtSec: number;
  updatedText: string;
  turnCount: number;
  filesChanged: number;
  insertions: number;
  deletions: number;
  needsAttention: boolean;
  pendingSummary: string;
  pinned: boolean;
  isHer: boolean;
  isChannelPlace: boolean;
  herPlaceKind: string;
  herPlaceName: string;
  providerSessionRef: string;
  offlineQueued: boolean;
  createdBy: string;
  createdAs: string;
  currentTool: string;
  turnStartedAtSec: number;
  unread: boolean;
  pendingProposals: number;
}

export interface ActivityDto {
  on: boolean;
  inUseElsewhere: boolean;
  alerts: boolean;
}

export interface WorldSnapshotDto {
  cached?: boolean;
  status: StatusDto;
  machines: MachineDto[];
  projects: ProjectDto[];
  clients: ClientGrantDto[];
  devices: DeviceDto[];
  pairings: PairingDto[];
  sessions: SessionCardDto[];
  loaded: boolean;
  workVersion: number;
  hasMoreSessions: boolean;
  sharingAvailable: boolean;
  accountName: string;
  accountEmail: string;
  publishedAvailable: boolean;
  unreadSessionIds: string[];
  activity: ActivityDto | null;
}

export interface TranscriptRowDto {
  id: string;
  kind: "user" | "agent" | "tool" | "turn" | "turnEnd" | "error" | "notice";
  actorLabel: string;
  text: string;
  toolName: string;
  toolSummary: string;
  toolOutput: string;
  toolRunning: boolean;
  durationText: string;
  filesChanged: number;
  insertions: number;
  deletions: number;
}

export interface CheckpointDto {
  checkpointId: string;
  turn: number;
  summary: string;
  createdText: string;
  filesCount: number;
}

export interface SessionDetailDto {
  session: SessionCardDto;
  workState: string;
  focusText: string;
  reasoningText: string;
  todos: TodoStepView[];
  rows: TranscriptRowDto[];
  pendingRequests: PendingRequestDto[];
  checkpoints: CheckpointDto[];
}

export interface FileEntryDto {
  name: string;
  path: string;
  isDir: boolean;
  sizeBytes: number;
}

export interface FileContentDto {
  path: string;
  isBinary: boolean;
  sizeBytes: number;
  text: string;
}

export interface HerMessageDto {
  id: string;
  role: "user" | "assistant";
  text: string;
  timeText: string;
}

export interface HerDeliverableDto {
  id: string;
  name: string;
  path: string;
  sizeBytes: number;
  timeText: string;
}

export interface HerViewDto {
  machineId: string;
  botId: string;
  botName: string;
  busy: boolean;
  messages: HerMessageDto[];
  deliverables: HerDeliverableDto[];
}

export interface SigningBatchDto {
  batchId?: string;
  requestIds: string[];
  reason: string;
  callerProgram: string;
  callerPath: string;
  firstSetup: boolean;
  reissue: boolean;
  deleteOnly?: boolean;
  createRootOnly?: boolean;
  expected?: boolean;
  cards: SigningCard[];
  refusalError: string;
}

export interface SigningPayloadItem {
  id: string;
  message: Uint8Array;
  createRootKey: boolean;
  deleteRootKey?: boolean;
  rootKeyId?: string;
}

export interface SignedEntryInput {
  id: string;
  signature: Uint8Array;
  publicKey: Uint8Array;
}

export interface JoinMatchResult {
  label: string;
  digits: string;
  machine: boolean;
}

export interface DeliverableBytes {
  name: string;
  bytes: Uint8Array;
}

export interface JoinTicket {
  code: string;
  verificationCode: string;
}

// Single workspace-shell output event: incremental chunk or the terminal
// completion/error frame carrying exit code, timeout, truncation and RPC error.
export interface WorkspaceShellOutput {
  chunk: string;
  done: boolean;
  exitCode: number;
  timedOut: boolean;
  truncated: boolean;
  durationMs: number;
  errorMessage: string;
}

// --- P2–P8 High-Level Nominal DTOs ---

export interface ProfileDto {
  id: string;
  ownerId: string;
  relayUrl: string;
  account: string;
  current: boolean;
  signedOut: boolean;
  machineOnly: boolean;
}

export interface JoinPollResultDto {
  code: string;
  verificationCode: string;
  pairingLink: string;
  expiresAtSec: number;
}

export interface WaitJoinResultDto {
  done: boolean;
  expired: boolean;
  matchRequired: boolean;
  approvedBy: string;
  claimed: boolean;
  claimedBy: string;
}

export interface EraseItemDto {
  kind: string;
  name: string;
  thisDevice: boolean;
  done: boolean;
  online: boolean;
}

export interface EraseStatusDto {
  account: string;
  items: EraseItemDto[];
  allOnlineAcked: boolean;
  allRemoteAcked: boolean;
}

export interface SessionSearchHitDto extends SessionTreeRowDto {
  snippet: string;
}

export interface ArchiveCheckResultDto {
  sessionIds: string[];
  childCount: number;
  uncommittedFiles: number;
  uncommittedTaskCount: number;
  localFiles: string[];
  hasWarning: boolean;
  timedOut: boolean;
}

export interface StartRichSessionParamsDto {
  machineId: string;
  projectId: string;
  providerId: string;
  modelSlug: string;
  reasoningOptionId?: string;
  reasoningEffort?: string;
  runtimeMode?: string;
  interactionMode?: string;
  useWorktree?: boolean;
  baseRef?: string;
  branch?: string;
  fromRemote?: boolean;
  memberProjectIds?: string[];
  title?: string;
  prompt: string;
  attachments?: AttachmentRefDto[];
  parentSessionId?: string;
  parentRelationship?: string;
}

export function usesSystemPreview(name: string, mime: string): boolean {
  const view = fileView(name);
  return view === "pdf" || view === "office" || view === "media" ||
    /^(?:audio\/|video\/|application\/(?:pdf|msword|vnd\.(?:ms-|openxmlformats-)))/i.test(mime);
}

export interface SessionFileDetailDto {
  path: string;
  sizeBytes: number;
  kind: string;
  viewKind: string;
  hash: string;
  text: string;
  encoding: string;
  imageBase64: string;
  mimeType: string;
  turn: number;
  nowState: string;
  folder: string;
}

export interface SessionFolderEntryDto {
  name: string;
  path: string;
  isDir: boolean;
  isLink: boolean;
  isCopy: boolean;
  sizeBytes: number;
}

export interface SessionFolderViewDto {
  dir: string;
  folder: string;
  folderGone: boolean;
  truncated: boolean;
  turn: number;
  entries: SessionFolderEntryDto[];
}

export interface GroupedChangesViewDto {
  rawDiff: string;
  filesChanged: number;
  insertions: number;
  deletions: number;
  truncated: boolean;
  baseCommit: string;
  headCommit: string;
  files: ParsedFileDiff[];
  byDir: GroupedDirDiffDto[];
}

export interface QuestionStepAnswerInputDto {
  itemId: string;
  selectedOptions: string[];
  customText: string;
}

export interface ImportableSessionItemDto {
  nativeId: string;
  title: string;
  preview: string;
  updatedAtSec: number;
  updatedText: string;
  importedSessionId: string;
  folder: string;
}

export interface ImportableFolderDto {
  path: string;
  name: string;
  projectId: string;
  temporary: boolean;
  missing: boolean;
  count: number;
  imported: number;
  updatedAtSec: number;
  sessions: ImportableSessionItemDto[];
}

export interface ImportableSessionsViewDto {
  sessions: ImportableSessionItemDto[];
  folders: ImportableFolderDto[];
  total: number;
  capped: boolean;
  autoImport: boolean;
}

export interface ImportStatusItemDto {
  nativeId: string;
  title: string;
  state: string;
  sessionId: string;
  message: string;
  code: string;
  projectId: string;
}

export interface ImportJobDto {
  jobId: string;
  instanceId: string;
  total: number;
  done: number;
  failed: number;
  running: boolean;
  stopped: boolean;
  startedAtSec: number;
  items: ImportStatusItemDto[];
}

export interface StartMigrationParamsDto {
  migrationId?: string;
  sourceSessionId: string;
  targetMachineId: string;
  targetProjectId?: string;
  targetProviderId?: string;
  targetModelSlug?: string;
  runningPolicy?: string;
  queuedPrompt?: string;
  excludePaths?: string[];
  allowLargeTransfer?: boolean;
}

export interface MigrationOversizeFileDto {
  path: string;
  sizeBytes: number;
}

export interface MigrationDecisionDto {
  kind: string;
  effectiveLimitBytes: number;
  baseChangesBytes: number;
  totalTransferBytes: number;
  diskFreeBytes: number;
  diskRequiredBytes: number;
  diskMachineName: string;
  oversizeFiles: MigrationOversizeFileDto[];
}

export interface MigrationProgressDto {
  migrationId: string;
  phase: string;
  bytesTransferred: number;
  bytesTotal: number;
  progressPercent: number;
  newSessionId: string;
  error: string;
  warning: string;
  skippedIgnoredFiles: string[];
  skippedLargeFiles: string[];
  decision: MigrationDecisionDto | null;
}

export interface SharedWithMeItemDto {
  shareId: string;
  sessionId: string;
  projectId: string;
  machineId: string;
  machineName: string;
  online: boolean;
  machineOnline: boolean;
  sharerName: string;
  sharerAvatarUrl: string;
  role: string;
  title: string;
}

export interface PendingAcceptedShareDto {
  offerId: string;
  sharerName: string;
  createdAtSec: number;
  expiresAtSec: number;
}

export interface InviteForMeItemDto {
  offerId: string;
  sharerName: string;
  sharerAvatarUrl: string;
  link: string;
  expiresAtSec: number;
}

export interface SharingOverviewRequestItemDto extends SessionShareJoinRequestDto {
  sessionId: string;
  machineId: string;
  sessionTitle: string;
}

export interface SharingOverviewDto {
  available: boolean;
  byEmail: boolean;
  accountName: string;
  accountEmail: string;
  outdatedMachineIds: string[];
  sharesCount: number;
  requests: SharingOverviewRequestItemDto[];
  sharedWithMe: SharedWithMeItemDto[];
  pendingAccepted: PendingAcceptedShareDto[];
  invitesForMe: InviteForMeItemDto[];
}

export interface ShareInvitePreviewDto {
  link: string;
  sharerOwnerId: string;
  sharerName: string;
  sharerAvatarUrl: string;
  expiresAtSec: number;
}

export interface NetworkProxyViewDto {
  mode: string;
  url: string;
  username: string;
  hasPassword: boolean;
  bypassList: string[];
  detectedSystemUrl: string;
}

export interface ProviderMaintenanceDto {
  provider: string;
  packageName: string;
  targetVersion: string;
  managedVersion: string;
  native: boolean;
  account: string;
  autoUpdate: boolean;
}

export interface ProviderOperationDto {
  requestId: string;
  provider: string;
  action: string;
  expectedVersion: string;
  targetVersion: string;
  phase: string;
  detail: string;
  updatedUnixMs: number;
}

export interface MachineProviderDetailDto {
  packageName: string;
  activeRequestId: string;
  name: string;
  title: string;
  available: boolean;
  disabled: boolean;
  checking: boolean;
  loggedIn: boolean;
  version: string;
  binary: string;
  detail: string;
  problemKind: string;
  defaultModel: string;
  ownModel: string;
  defaultEffort: string;
  ownEffort: string;
  defaultSpeed: string;
  ownSpeed: string;
  models: ProviderModelOptionDto[];
  modelsState: string;
  managedVersion: string;
  targetVersion: string;
  nativeInstaller: boolean;
  account: string;
  activeOperationAction: string;
  activeOperationPhase: string;
  activeOperationDetail: string;
  proxyOverride: NetworkProxyViewDto | null;
}

export interface MachineDetailDto {
  providerMaintenance: ProviderMaintenanceDto[];
  providerOperations: ProviderOperationDto[];
  machine: MachineDto;
  deviceKeyId: string;
  deviceKind: string;
  deviceModel: string;
  syncing: boolean;
  maxSessions: number;
  maxRuntimeMode: string;
  methods: string[];
  abilities: string[];
  herVersion: string;
  herModelReady: boolean;
  herHasData: boolean;
  herMeshReady: boolean;
  herUnsupported: string;
  herError: string;
  updateSupported: boolean;
  availableUpdateVersion: string;
  updatePhase: string;
  updateError: string;
  defaultProxy: NetworkProxyViewDto;
  problems: MachineProblemDto[];
  providers: MachineProviderDetailDto[];
  projects: ProjectDto[];
}

export interface AgentSmokeTestDto {
  ok: boolean;
  reply: string;
  millis: number;
}

export interface ProxyTestResultDto {
  ok: boolean;
  millis: number;
  detail: string;
}

export interface MachineRepoDto {
  path: string;
  name: string;
  branch: string;
  lastCommitSec: number;
  lastCommitText: string;
}

export interface MachineFolderItemDto {
  name: string;
  path: string;
  isRepo: boolean;
  branch: string;
  isProtected: boolean;
}

export interface MachineFolderListDto {
  path: string;
  fullPath: string;
  filesCount: number;
  isRepo: boolean;
  branch: string;
  defaultBranch: string;
  branches: string[];
  worktreeBranches: string[];
  dirty: boolean;
  folders: MachineFolderItemDto[];
}

export interface MachineWorkspaceItemDto {
  sessionId: string;
  projectId: string;
  title: string;
  path: string;
  branch: string;
  sizeBytes: number;
  sizeError: string;
  status: string;
  lastActiveSec: number;
  blockReason: string;
  blockPath: string;
  releasable: boolean;
}

export interface StorageCleanupDto {
  jobId: string;
  phase: string;
  totalWorktrees: number;
  completedWorktrees: number;
  releasedWorktrees: number;
  keptWorktrees: number;
  currentTitle: string;
  targetBytes: number;
  freedBytes: number;
  error: string;
}

export interface MachineStorageViewDto {
  workspaces: MachineWorkspaceItemDto[];
  scannedAtSec: number;
  autoRelease: boolean;
  diskFreeBytes: number;
  diskTotalBytes: number;
  dataDir: string;
  dataTotalBytes: number;
  dataReclaimableBytes: number;
  databaseBytes: number;
  blobsBytes: number;
  backupsAndLogsBytes: number;
  separateDisk: boolean;
  cleanup: StorageCleanupDto | null;
}

export interface GrantDetailDto {
  grant: ClientGrantDto;
  grantVersion: number;
  icon: string;
  maxRuntimeMode: string;
  maxConcurrentSessions: number;
  taskVisibility: string;
  machineIds: string[];
  projectIds: string[];
  agents: string[];
  scope: GrantScopeEditorDto;
}

export interface WakeRingDto {
  atSec: number;
  atText: string;
  isCheck: boolean;
  asName: string;
  status: number;
}

export interface WakeItemDto {
  clientId: string;
  name: string;
  url: string;
  state: string;
  reason: string;
  lastRingAtSec: number;
  lastStatus: number;
  waiting: number;
  recent: WakeRingDto[];
}

export interface WakeSaveResultDto {
  ok: boolean;
  status: number;
  reason: string;
  signingSecret: string;
  wake: WakeItemDto | null;
}

export interface ScreenEventDto {
  kind: string;
  width: number;
  height: number;
  error: string;
  detail: string;
  canControl: boolean;
  clipboardText: string;
}

// --- Mapping Helpers ---

function extractCaller(reqs: readonly SigningRequest[]): SigningCallerInfo {
  for (const r of reqs) {
    if (r.caller) {
      const exe = r.caller.executable;
      const base = exe.length > 0 ? (exe.split("/").pop() ?? exe) : null;
      return {
        program: base,
        path: exe,
      };
    }
  }
  return { program: null, path: "" };
}

function extractBatchJoinMatch(reqs: readonly SigningRequest[], hints: SigningHints): JoinMatchInfo | null {
  for (const r of reqs) {
    const m = joinMatchCodeForRequest(r, hints);
    if (m) return m;
  }
  return null;
}

function mapProxyModeString(mode: ProxyMode | undefined, allowEmpty: boolean = false): string {
  switch (mode) {
    case ProxyMode.CUSTOM:
      return "custom";
    case ProxyMode.DIRECT:
      return "direct";
    case ProxyMode.SYSTEM:
      return "system";
    case ProxyMode.UNSPECIFIED:
    case undefined:
      return allowEmpty ? "" : "system";
  }
}

function parseProxyModeString(mode: string): ProxyMode {
  switch (mode.trim().toLowerCase()) {
    case "system":
      return ProxyMode.SYSTEM;
    case "custom":
      return ProxyMode.CUSTOM;
    case "direct":
      return ProxyMode.DIRECT;
    default:
      return ProxyMode.UNSPECIFIED;
  }
}

function parseRuntimeModeString(mode: string | undefined): RuntimeMode {
  switch ((mode ?? "").trim().toLowerCase()) {
    case "supervised":
      return RuntimeMode.SUPERVISED;
    case "auto_edits":
      return RuntimeMode.AUTO_EDITS;
    case "auto":
      return RuntimeMode.AUTO;
    case "full_access":
      return RuntimeMode.FULL_ACCESS;
    default:
      return RuntimeMode.UNSPECIFIED;
  }
}

function formatRuntimeModeString(mode: RuntimeMode): string {
  switch (mode) {
    case RuntimeMode.SUPERVISED:
      return "supervised";
    case RuntimeMode.AUTO_EDITS:
      return "auto_edits";
    case RuntimeMode.AUTO:
      return "auto";
    case RuntimeMode.FULL_ACCESS:
      return "full_access";
    case RuntimeMode.UNSPECIFIED:
      return "";
  }
}

function parseInteractionModeString(mode: string | undefined): InteractionMode {
  switch ((mode ?? "").trim().toLowerCase()) {
    case "plan":
      return InteractionMode.PLAN;
    case "code":
      return InteractionMode.CODE;
    default:
      return InteractionMode.UNSPECIFIED;
  }
}

function parseShareRoleString(role: string): ShareRole {
  switch (role.trim().toLowerCase()) {
    case "collaborator_direct":
    case "direct":
      return ShareRole.COLLABORATOR_DIRECT;
    case "collaborator":
      return ShareRole.COLLABORATOR;
    case "observer":
    default:
      return ShareRole.OBSERVER;
  }
}

function formatShareRoleString(role: ShareRole): "observer" | "collaborator" | "collaborator_direct" | "unspecified" {
  switch (role) {
    case ShareRole.OBSERVER:
      return "observer";
    case ShareRole.COLLABORATOR:
      return "collaborator";
    case ShareRole.COLLABORATOR_DIRECT:
      return "collaborator_direct";
    case ShareRole.UNSPECIFIED:
      return "unspecified";
  }
}

function mapNetworkProxyView(proxy: NetworkProxyStatus | undefined, allowEmptyMode: boolean): NetworkProxyViewDto {
  return {
    mode: mapProxyModeString(proxy?.mode, allowEmptyMode),
    url: proxy?.url ?? "",
    username: proxy?.username ?? "",
    hasPassword: proxy?.hasPassword === true,
    bypassList: [...(proxy?.bypassList ?? [])],
    detectedSystemUrl: proxy?.detectedSystemUrl ?? "",
  };
}

function mapStatus(s: GetStatusResponse | undefined): StatusDto {
  const erasedId = s?.erased ? (s.erased.eraseId || s.erased.by || "erased") : "";
  return {
    initialized: s?.initialized === true,
    ownerId: s?.ownerId ?? "",
    relayUrl: s?.relayUrl ?? "",
    relayConnected: s?.relayConnected === true,
    hosted: s?.hosted === true,
    selfHosted: s?.selfHosted === true,
    account: s?.account ?? "",
    accountAvatarUrl: s?.accountAvatarUrl ?? "",
    version: s?.version ?? "",
    deviceKeyId: s?.deviceKeyId ?? "",
    mcpAllowed: s?.mcpAllowed === true,
    signedOut: s?.signedOut === true,
    removed: s?.removed === true,
    erased: erasedId,
    erasedBy: s?.erased?.by ?? "",
    erasedPending: [...(s?.erased?.pending ?? [])],
    consoleUrl: s?.consoleUrl ?? "",
    connectAddress: s?.connectAddress ?? "",
    mcpUrl: s?.mcpUrl ?? "",
    mcpInherited: s?.mcpInherited === true,
    relayPhase: s?.relayHealth?.phase || (s?.relayConnected ? "connected" : ""),
    relayRttMs: s?.relayHealth?.rttMs ?? 0,
    relayLastError: s?.relayHealth?.lastError ?? "",
    relayRetryCount: s?.relayHealth?.retryCount ?? 0,
  };
}

function mapMachine(m: Machine): MachineDto {
  const freeBytes = Number(m.status?.diskFreeBytes ?? 0n);
  const diskFreeGb = freeBytes > 0 ? `${(freeBytes / (1024 * 1024 * 1024)).toFixed(1)} GB` : "";
  const agents: AgentProviderDto[] = (m.status?.agents ?? []).map((a) => ({
    name: a.name,
    title: codingAgentTitle(a.name),
    available: a.available,
    disabled: a.disabled === true,
    loggedIn: a.loggedIn,
    version: a.version,
    models: a.models.map((mod) => mod.id),
    efforts: a.models[0]?.efforts ?? [],
    plan: a.limits?.plan ?? "",
    windows: (a.limits?.windows ?? []).map((w) => ({
      minutes: w.minutes,
      usedPercent: w.usedPercent,
      resetsAtSec: Number(w.resetsAt?.seconds ?? 0n),
    })),
  }));
  return {
    machineId: m.machineId,
    name: m.machineName || m.status?.name || m.machineId.slice(0, 12),
    visualKind: machineVisualKind(m),
    platform: m.status?.platform ?? "",
    online: m.online,
    syncing: m.syncing === true,
    paused: m.status?.paused === true,
    version: m.version || m.status?.version || "",
    diskFreeGb,
    herEnabled: m.her?.enabled === true || m.status?.her?.enabled === true,
    herLacksGrant:
      (m.her?.enabled === true || m.status?.her?.enabled === true) &&
      (m.status?.her?.mesh ?? m.her?.mesh ?? false) !== true &&
      ((m.status?.her?.clientPublicKey?.length ?? m.her?.clientPublicKey?.length ?? 0) > 0),
    methods: [...(m.status?.methods ?? [])],
    herMethods: [...((m.status?.her ?? m.her)?.methods ?? [])],
    canAskHer: canAskHerToInstall(m),
    namesInAnyScript: namesInAnyScript(m),
    herRunning: m.her?.running === true || m.status?.her?.running === true,
    herUnread: m.her?.unread ?? 0,
    screenAvailable: m.status?.screen?.available === true,
    screenCanControl: m.status?.screen?.canControl === true,
    agents,
    local: m.local === true,
    unreachableError: m.unreachable ?? "",
    lastSeenSec: Number(m.lastSeen?.seconds ?? 0n),
    runningSessions: m.status?.runningSessions ?? 0,
    tunnelPhase: m.tunnel?.phase || (m.local ? "local" : m.online ? "ready" : "offline"),
    tunnelPath: m.tunnel?.path || (m.local ? "local" : ""),
    tunnelRttMs: m.tunnel?.rttMs ?? 0,
    tunnelLastError: m.tunnel?.lastError ?? "",
    updateSupported: m.status?.update?.supported === true,
    availableUpdateVersion: m.status?.update?.availableVersion ?? "",
    abilities: [...(m.status?.abilities ?? [])],
    screenOff: m.status?.screen?.off === true,
    screenError: m.status?.screen?.error ?? "",
    screenViewer: m.status?.screen?.viewer ?? "",
    screenWay: m.status?.screen?.way ?? "",
    proxyMode: mapProxyModeString(m.status?.networkProxy?.mode, false),
    proxyUrl: m.status?.networkProxy?.url ?? "",
    detectedSystemProxy: m.status?.networkProxy?.detectedSystemUrl ?? "",
  };
}

function mapProject(p: Project): ProjectDto {
  return {
    machineId: p.machineId,
    projectId: p.projectId,
    path: p.path,
    repoUrl: p.repoIdentity?.canonicalRemote ?? "",
    defaultBranch: p.defaultBaseRef || "main",
    description: p.description,
    agents: [...p.agents],
    isRepo: p.repo,
    offByDefaultIds: p.members.filter((m) => m.offByDefault).map((m) => m.projectId),
    isGroup: isProjectGroup(p),
    memberIds: p.members.map((m) => m.projectId),
    useWorktree: projectWorktree(p),
    unlisted: p.unlisted === true,
  };
}

function mapClient(c: Client, nowMs: number = Date.now()): ClientGrantDto {
  const exp = c.expiresAt?.seconds ?? 0n;
  const daysLeft = exp > 0n ? Math.max(0, Math.trunc((Number(exp) * 1000 - nowMs) / 86_400_000)) : 0;
  return {
    clientId: c.clientId,
    grantId: c.grantId,
    label: c.label || c.spec?.label || c.clientId.slice(0, 12),
    online: c.online,
    expiresAtText: exp > 0n ? formatDateOnly(exp) : "",
    machinesScope: (c.spec?.machineIds ?? []).join(", ") || "*",
    projectsScope: (c.spec?.projectIds ?? []).join(", ") || "*",
    agentsScope: (c.spec?.agents ?? []).join(", ") || "*",
    custodian: c.custodian,
    revoked: c.revoked === true,
    herMachineId: c.herMachineId ?? "",
    fingerprint: c.fingerprint ?? "",
    lastSeenSec: Number(c.lastSeen?.seconds ?? 0n),
    daysLeft,
    hasSpec: c.spec !== undefined,
    machineIds: [...(c.spec?.machineIds ?? [])],
    projectIds: [...(c.spec?.projectIds ?? [])],
  };
}

/**
 * The grants a new project on a machine would reach at once, without anyone
 * signing anything: those whose machines include it and whose projects are
 * all ("*") or name it. all: by "*".
 */
export function grantsReaching(
  clients: Array<ClientGrantDto>,
  machineId: string,
  projectId: string
): Array<GrantReachDto> {
  return clients
    .filter((c) => !c.revoked && c.hasSpec)
    .filter((c) => c.machineIds.includes("*") || c.machineIds.includes(machineId))
    .filter((c) => c.projectIds.includes("*") || (projectId !== "" && c.projectIds.includes(projectId)))
    .map((c) => ({ clientId: c.clientId, label: c.label, all: c.projectIds.includes("*") }));
}

function mapDevice(d: Device): DeviceDto {
  return {
    keyId: d.keyId,
    label: d.label,
    platform: d.platform,
    thisDevice: d.thisDevice,
    machineId: d.machineId,
    machineOnline: d.machineOnline,
  };
}

function mapPairing(p: PairingDetails): PairingDto {
  let kind: "device" | "machine" | "client" = "client";
  if (p.kind === PairingKind.DEVICE) kind = "device";
  else if (p.kind === PairingKind.MACHINE) kind = "machine";
  return {
    code: p.code,
    verificationCode: p.verificationCode || p.code,
    kind,
    label: p.label || p.hostname || p.code,
    hostname: p.hostname ?? "",
    custodian: p.custodian ?? "",
    platform: p.platform,
    confirmed: p.confirmed,
  };
}

function mapSessionStatus(s: Session): "running" | "waiting" | "paused" | "idle" | "failed" | "archived" {
  if (s.status === SessionStatus.ARCHIVED || s.archivedAt !== undefined) return "archived";
  if (s.status === SessionStatus.QUEUED && s.queueHeld) return "paused";
  switch (s.status) {
    case SessionStatus.RUNNING:
    case SessionStatus.PREPARING:
    case SessionStatus.QUEUED:
      return "running";
    case SessionStatus.WAITING_INPUT:
      return "waiting";
    case SessionStatus.CRASHED:
      return "failed";
    case SessionStatus.IDLE: {
      if (s.progress?.lastFailure && s.progress.lastFailure.kind !== FailureKind.INTERRUPTED) {
        return "failed";
      }
      const progBg = (s.progress as { activeBackgroundCount?: number } | undefined)?.activeBackgroundCount ?? 0;
      if ((s.activeBackgroundCount ?? 0) > 0 || progBg > 0) {
        return "running";
      }
      return "idle";
    }
    case SessionStatus.UNSPECIFIED:
      return "idle";
  }
}

function mapSession(
  s: Session,
  machineNames: Record<string, string>,
  unreadIds?: ReadonlySet<string>,
): SessionCardDto {
  const status = mapSessionStatus(s);
  const updSec = Number(s.updatedAt?.seconds ?? s.createdAt?.seconds ?? 0n);
  const updDate =
    s.updatedAt && s.updatedAt.seconds > 0n
      ? updatedDate(s)
      : updSec > 0
        ? new Date(updSec * 1000)
        : null;
  const pendingQ = s.progress?.pendingQuestion?.items[0]?.text ?? "";
  const needsAttention =
    status !== "archived" &&
    (status === "waiting" || status === "paused" || status === "failed" || s.pendingRequestId.length > 0);
  const her = isHerConversation(s);
  return {
    sessionId: s.sessionId,
    machineId: s.machineId,
    machineName: machineNames[s.machineId] ?? s.machineId.slice(0, 12),
    projectId: s.projectId,
    title: s.title || s.herSource?.placeName || s.projectId || s.sessionId.slice(0, 12),
    agent: s.agent,
    agentTitle: her ? "Her" : codingAgentTitle(s.agent),
    model: s.modelSelection?.model || s.model || "",
    status,
    branch: s.gitStatus?.branch || s.branch || "",
    updatedAtSec: updSec,
    updatedText: updDate ? listTime(updDate, new Date()) : "",
    turnCount: s.progress?.turnCount ?? 0,
    filesChanged: s.progress?.diffStat?.filesChanged ?? 0,
    insertions: s.progress?.diffStat?.insertions ?? 0,
    deletions: s.progress?.diffStat?.deletions ?? 0,
    needsAttention,
    pendingSummary: pendingQ,
    pinned: s.pinned,
    isHer: her,
    isChannelPlace: isChannelPlace(s),
    herPlaceKind: s.herSource?.placeKind ?? "",
    herPlaceName: s.herSource?.placeName ?? "",
    providerSessionRef: s.providerSessionRef ?? "",
    offlineQueued: s.offlineQueued === true,
    createdBy: s.createdBy ?? "",
    createdAs: s.createdAs ?? "",
    currentTool: s.progress?.currentTool ?? "",
    turnStartedAtSec: Number(s.progress?.turnStartedAt?.seconds ?? 0n),
    unread: unreadIds ? unreadIds.has(s.sessionId) : false,
    pendingProposals: s.pendingProposals ?? 0,
  };
}

function mapQuestionItems(items: readonly QuestionItem[]): QuestionItemDto[] {
  return items.map((it) => ({
    id: it.id,
    header: it.header,
    text: it.text,
    multiSelect: it.multiSelect,
    allowOther: it.allowOther,
    secret: it.secret,
    optional: it.optional,
    options: it.options.map((o) => ({ label: o.label })),
  }));
}

function mapPendingRequest(r: RuntimeRequest): PendingRequestDto {
  let kind: "question" | "tool" | "plan" | "other" = "other";
  let title = L("Needs your review");
  let summary = "";
  let command = "";
  let questions: QuestionItemDto[] = [];

  if (r.kind === RuntimeRequestKind.USER_INPUT) {
    kind = "question";
    title = L("Waiting for your answer");
    questions = mapQuestionItems(r.userInput?.questions ?? []);
    summary = questions.map((q) => q.text).join("\n");
  } else if (r.kind === RuntimeRequestKind.TOOL_APPROVAL) {
    kind = "tool";
    command = r.approval?.command ?? "";
    title = command.length > 0 ? L("Wants to run a command") : L("Needs tool permission");
    summary = command || r.approval?.targetPath || r.approval?.toolName || "";
  } else if (r.kind === RuntimeRequestKind.PLAN_REVIEW) {
    kind = "plan";
    title = r.planReview?.title || L("Plan ready for review");
    summary = r.planReview?.markdown ?? "";
  }
  return {
    requestId: r.requestId,
    kind,
    title,
    summary,
    command,
    questions,
  };
}

function emptySessionCard(): SessionCardDto {
  return {
    sessionId: "",
    machineId: "",
    machineName: "",
    projectId: "",
    title: "",
    agent: "",
    agentTitle: "",
    model: "",
    status: "idle",
    branch: "",
    updatedAtSec: 0,
    updatedText: "",
    turnCount: 0,
    filesChanged: 0,
    insertions: 0,
    deletions: 0,
    needsAttention: false,
    pendingSummary: "",
    pinned: false,
    isHer: false,
    isChannelPlace: false,
    herPlaceKind: "",
    herPlaceName: "",
    providerSessionRef: "",
    offlineQueued: false,
    createdBy: "",
    createdAs: "",
    currentTool: "",
    turnStartedAtSec: 0,
    unread: false,
    pendingProposals: 0,
  };
}

// Render the saved projection without installing stale state in the Watch engine.
function cachedMachines(snapshot: WorldSnapshotDto): Machine[] {
  return snapshot.machines.map((m) => create(MachineSchema, {
    machineId: m.machineId, machineName: m.name, online: m.online, local: m.local,
    her: { enabled: m.herEnabled, running: m.herRunning, unread: m.herUnread },
    status: {
      platform: m.platform, paused: m.paused, runningSessions: m.runningSessions,
      agents: m.agents.map(({ name, available, disabled, loggedIn }) => ({ name, available, disabled, loggedIn })),
    },
  }));
}

function cachedProjection(snapshot: WorldSnapshotDto): World {
  return {
    ...emptyWorld,
    machines: cachedMachines(snapshot),
    clients: snapshot.clients.map(({ clientId, label, revoked }) => create(ClientSchema, { clientId, label, revoked })),
    devices: snapshot.devices.map(({ machineId }) => create(DeviceSchema, { machineId })),
    sessions: snapshot.sessions.map((s) => create(SessionSchema, {
      sessionId: s.sessionId, machineId: s.machineId, createdBy: s.createdBy, agent: s.agent,
      status: s.status === "running" ? SessionStatus.RUNNING : s.status === "waiting" ? SessionStatus.WAITING_INPUT :
        s.status === "failed" ? SessionStatus.CRASHED : SessionStatus.IDLE,
    })),
  };
}

export function cachedEnvironmentCards(snapshot: WorldSnapshotDto): EnvironmentCardDto[] {
  return computeEnvironmentCards(cachedProjection(snapshot), Date.now());
}

export function cachedLinkMap(snapshot: WorldSnapshotDto, width: number, picked: string): LinkMapDto {
  return computeLinkMap(cachedProjection(snapshot), width, picked);
}

export function createEmptyWorldSnapshot(): WorldSnapshotDto {
  return {
    status: mapStatus(undefined),
    machines: [],
    projects: [],
    clients: [],
    devices: [],
    pairings: [],
    sessions: [],
    loaded: false,
    workVersion: 0,
    hasMoreSessions: false,
    sharingAvailable: false,
    accountName: "",
    accountEmail: "",
    publishedAvailable: false,
    unreadSessionIds: [],
    activity: null,
  };
}

function mapProjection(
  proj: SessionProjection,
  machineNames: Record<string, string>,
  unreadIds?: ReadonlySet<string>,
): SessionDetailDto {
  const sess = proj.session ? mapSession(proj.session, machineNames, unreadIds) : emptySessionCard();
  const items = sessionTranscript(proj);
  const rows: TranscriptRowDto[] = [];
  for (let i = 0; i < items.length; i++) {
    const it = items[i]!;
    switch (it.kind) {
      case "user":
        rows.push({
          id: `u-${it.seq}-${i}`,
          kind: "user",
          actorLabel: it.person || it.actorLabel || (it.asker === "owner" ? L("You") : it.asker),
          text: it.text,
          toolName: "",
          toolSummary: "",
          toolOutput: "",
          toolRunning: false,
          durationText: "",
          filesChanged: 0,
          insertions: 0,
          deletions: 0,
        });
        break;
      case "agent":
        rows.push({
          id: `a-${it.seq}-${i}`,
          kind: "agent",
          actorLabel: sess.agentTitle,
          text: it.text,
          toolName: "",
          toolSummary: "",
          toolOutput: "",
          toolRunning: false,
          durationText: "",
          filesChanged: 0,
          insertions: 0,
          deletions: 0,
        });
        break;
      case "tool":
        rows.push({
          id: `t-${it.seq}-${i}`,
          kind: "tool",
          actorLabel: "",
          text: "",
          toolName: it.call.name,
          toolSummary: it.call.summary || it.call.name,
          toolOutput: it.result?.summary ?? "",
          toolRunning: it.running,
          durationText: "",
          filesChanged: 0,
          insertions: 0,
          deletions: 0,
        });
        break;
      case "turnEnd":
        rows.push({
          id: `e-${it.seq}-${i}`,
          kind: "turnEnd",
          actorLabel: "",
          text: "",
          toolName: "",
          toolSummary: "",
          toolOutput: "",
          toolRunning: false,
          durationText: "",
          filesChanged: it.end.diffStat?.filesChanged ?? 0,
          insertions: it.end.diffStat?.insertions ?? 0,
          deletions: it.end.diffStat?.deletions ?? 0,
        });
        break;
      case "error":
        rows.push({
          id: `err-${it.seq}-${i}`,
          kind: "error",
          actorLabel: "",
          text: it.error.message,
          toolName: "",
          toolSummary: "",
          toolOutput: "",
          toolRunning: false,
          durationText: "",
          filesChanged: 0,
          insertions: 0,
          deletions: 0,
        });
        break;
      case "message":
      case "migration":
      case "modelSwitch":
      case "notice":
      case "question":
      case "turn":
      case "workspace":
        break;
    }
  }

  const activePending =
    proj.session?.status === SessionStatus.ARCHIVED ? undefined : pendingRequestOf(proj);
  const pendingRequests = activePending ? [mapPendingRequest(activePending)] : [];

  const checkpoints: CheckpointDto[] = proj.checkpoints.map((cp) => ({
    checkpointId: cp.checkpointId,
    turn: cp.runOrdinal,
    summary: `Turn ${cp.runOrdinal}`,
    createdText: cp.createdAt ? formatDateTime(cp.createdAt.seconds) : "",
    filesCount: cp.files.length,
  }));

  return {
    session: sess,
    workState: sessionWork(proj),
    focusText: sessionFocusText(proj) ?? "",
    reasoningText: liveReasoningText(proj) ?? "",
    todos: activeTodoSteps(proj),
    rows,
    pendingRequests,
    checkpoints,
  };
}

function mapImportableSession(s: ImportableSession): ImportableSessionItemDto {
  const sec = Number(s.updatedAt?.seconds ?? 0n);
  return {
    nativeId: s.nativeId,
    title: s.title || s.preview || s.nativeId,
    preview: s.preview,
    updatedAtSec: sec,
    updatedText: sec > 0 ? formatDateTime(sec) : "",
    importedSessionId: s.sessionId,
    folder: s.folder,
  };
}

function mapImportState(st: ImportState): string {
  switch (st) {
    case ImportState.WAITING:
      return "waiting";
    case ImportState.RUNNING:
      return "running";
    case ImportState.DONE:
      return "done";
    case ImportState.FAILED:
      return "failed";
    case ImportState.STOPPED:
      return "stopped";
    case ImportState.UNSPECIFIED:
      return "waiting";
  }
}

function mapImportJob(job: ImportJob | undefined): ImportJobDto {
  return {
    jobId: job?.jobId ?? "",
    instanceId: job?.instanceId ?? "",
    total: job?.total ?? 0,
    done: job?.done ?? 0,
    failed: job?.failed ?? 0,
    running: job?.running === true,
    stopped: job?.stopped === true,
    startedAtSec: Number(job?.startedAt?.seconds ?? 0n),
    items: (job?.items ?? []).map((it) => ({
      nativeId: it.nativeId,
      title: it.title,
      state: mapImportState(it.state),
      sessionId: it.sessionId,
      message: it.message,
      code: it.code,
      projectId: it.projectId,
    })),
  };
}

function mapMigrationPhase(phase: MigrationPhase): string {
  switch (phase) {
    case MigrationPhase.WAITING_TURN:
      return "waiting_turn";
    case MigrationPhase.PREPARING:
      return "preparing";
    case MigrationPhase.TRANSFERRING:
      return "transferring";
    case MigrationPhase.RESTORING:
      return "restoring";
    case MigrationPhase.FINALIZING:
      return "finalizing";
    case MigrationPhase.COMPLETED:
      return "completed";
    case MigrationPhase.CANCELLED:
      return "cancelled";
    case MigrationPhase.FAILED:
      return "failed";
    case MigrationPhase.NEEDS_DECISION:
      return "needs_decision";
    case MigrationPhase.UNSPECIFIED:
      return "unspecified";
  }
}

function mapMigrationDecisionKind(kind: MigrationDecisionKind): string {
  switch (kind) {
    case MigrationDecisionKind.OVERSIZE_FILES:
      return "oversize_files";
    case MigrationDecisionKind.LARGE_TRANSFER:
      return "large_transfer";
    case MigrationDecisionKind.DISK_FULL:
      return "disk_full";
    case MigrationDecisionKind.UNSPECIFIED:
      return "";
  }
}

function mapMigrationProgress(p: MigrateSessionProgress): MigrationProgressDto {
  const transferred = Number(p.bytesTransferred);
  const total = Number(p.bytesTotal);
  const pct = total > 0 ? Math.min(100, Math.round((transferred / total) * 100)) : 0;
  return {
    migrationId: p.migrationId,
    phase: mapMigrationPhase(p.phase),
    bytesTransferred: transferred,
    bytesTotal: total,
    progressPercent: pct,
    newSessionId: p.newSessionId,
    error: p.error,
    warning: p.warning,
    skippedIgnoredFiles: [...p.skippedIgnoredFiles],
    skippedLargeFiles: [...p.skippedLargeFiles],
    decision: p.decision
      ? {
          kind: mapMigrationDecisionKind(p.decision.kind),
          effectiveLimitBytes: Number(p.decision.effectiveLimitBytes),
          baseChangesBytes: Number(p.decision.baseChangesBytes),
          totalTransferBytes: Number(p.decision.totalTransferBytes),
          diskFreeBytes: Number(p.decision.diskFreeBytes),
          diskRequiredBytes: Number(p.decision.diskRequiredBytes),
          diskMachineName: p.decision.diskMachineName,
          oversizeFiles: p.decision.oversizeFiles.map((f) => ({
            path: f.path,
            sizeBytes: Number(f.sizeBytes),
          })),
        }
      : null,
  };
}

function mapPublishedViewerDto(v: PublishedSessionViewer): PublishedViewerDto {
  let state: PublishedViewerDto["state"] = "unspecified";
  if (v.state === 1) state = "added";
  else if (v.state === 2) state = "asked";
  else if (v.state === 3) state = "declined";
  return {
    viewerId: v.viewerId,
    state,
    email: v.email,
    name: v.name,
    avatarUrl: v.avatarUrl,
    accountHint: v.accountHint,
    provider: v.provider,
    createdAtSec: Number(v.createdAt?.seconds ?? 0n),
    lastViewedAtSec: Number(v.lastViewedAt?.seconds ?? 0n),
  };
}

function mapPublishedSessionDto(page: PublishedSession | undefined, world: World): SessionPublishInfoDto | null {
  if (!page) return null;
  const sess = world.sessions.find((s) => s.sessionId === page.sessionId);
  return {
    canPublish: sess ? canPublish(world.published, sess, world.status?.selfHosted === true) : true,
    published: true,
    url: page.url,
    publishId: page.publishId,
    mode:
      page.mode === PublishMode.PUBLIC
        ? "public"
        : page.mode === PublishMode.PEOPLE
          ? "people"
          : "",
    capturedAtSec: Number(page.capturedAt?.seconds ?? 0n),
    newerTurns: sess ? (newerTurns(page, sess) ?? null) : null,
    asks: asksOf(page).map(mapPublishedViewerDto),
    viewers: addedTo(page).map(mapPublishedViewerDto),
  };
}

function mapAgentProblemKind(problem: AgentProblem): string {
  switch (problem) {
    case AgentProblem.NOT_FOUND:
      return "not_found";
    case AgentProblem.APP_WITHOUT_CLI:
      return "app_without_cli";
    case AgentProblem.NO_PROCESSES:
      return "no_processes";
    case AgentProblem.TIMED_OUT:
      return "timed_out";
    case AgentProblem.MISSING_RUNTIME:
      return "missing_runtime";
    case AgentProblem.FAILED:
      return "failed";
    case AgentProblem.UNSPECIFIED:
      return "";
  }
}

function mapAgentSpeed(speed: AgentSpeed | undefined): string {
  switch (speed) {
    case AgentSpeed.FAST:
      return "fast";
    case AgentSpeed.STANDARD:
      return "standard";
    case AgentSpeed.UNSPECIFIED:
    case undefined:
      return "";
  }
}

function mapWorkspaceBlock(block: WorkspaceBlock): string {
  switch (block) {
    case WorkspaceBlock.BUSY:
      return "busy";
    case WorkspaceBlock.CHANGES:
      return "changes";
    case WorkspaceBlock.LOCAL_FILES:
      return "local_files";
    case WorkspaceBlock.UNVERIFIED:
      return "unverified";
    case WorkspaceBlock.UNSPECIFIED:
      return "";
  }
}

function mapStorageCleanupPhase(phase: StorageCleanupPhase): string {
  switch (phase) {
    case StorageCleanupPhase.RELEASING_WORKTREES:
      return "releasing_worktrees";
    case StorageCleanupPhase.COMPACTING_DATA:
      return "compacting_data";
    case StorageCleanupPhase.PURGING_DISK:
      return "purging_disk";
    case StorageCleanupPhase.COMPLETED:
      return "completed";
    case StorageCleanupPhase.CANCELED:
      return "canceled";
    case StorageCleanupPhase.FAILED:
      return "failed";
    case StorageCleanupPhase.UNSPECIFIED:
      return "";
  }
}

function mapStorageCleanup(c: StorageCleanupStatus | undefined): StorageCleanupDto | null {
  if (!c || (c.phase === StorageCleanupPhase.UNSPECIFIED && !c.jobId)) return null;
  return {
    jobId: c.jobId,
    phase: mapStorageCleanupPhase(c.phase),
    totalWorktrees: c.totalWorktrees,
    completedWorktrees: c.completedWorktrees,
    releasedWorktrees: c.releasedWorktrees,
    keptWorktrees: c.keptWorktrees,
    currentTitle: c.currentTitle,
    targetBytes: Number(c.targetBytes),
    freedBytes: Number(c.freedBytes),
    error: c.error,
  };
}

function mapWake(w: Wake): WakeItemDto {
  return {
    clientId: w.clientId,
    name: w.name,
    url: w.url,
    state: w.state,
    reason: w.reason,
    lastRingAtSec: Number(w.lastRingAt?.seconds ?? 0n),
    lastStatus: w.lastStatus,
    waiting: w.waiting,
    recent: w.recent.map((r) => {
      const sec = Number(r.at?.seconds ?? 0n);
      return {
        atSec: sec,
        atText: sec > 0 ? formatDateTime(sec) : "",
        isCheck: r.check,
        asName: r.as,
        status: r.status,
      };
    }),
  };
}

const MD_LINK_RE = /\[[^\]]*\]\(([^)\s]+)\)/g;
const MD_INLINE_CODE_RE = /`([^`\n]{1,260})`/g;

const SESSION_PAGE_ITEM_LIMIT = 80;
const STREAM_BATCH_PACE_MS = 80;

export function preserveHistory(current: RichSessionDetailDto, live: RichSessionDetailDto): RichSessionDetailDto {
  return { ...live, steps: current.steps, earliestItemSeq: current.earliestItemSeq, hasEarlierItems: current.hasEarlierItems };
}

function collectCandidateMarkdownPaths(proj: SessionProjection, onlySettled: boolean): string[] {
  const out = new Set<string>();
  const start = Math.max(0, proj.items.length - 24);
  for (let i = start; i < proj.items.length; i++) {
    const it = proj.items[i]!;
    if (it.kind !== TurnItemKind.ASSISTANT_MESSAGE || !it.text) continue;
    if (onlySettled && it.streaming) continue;
    MD_LINK_RE.lastIndex = 0;
    let m: RegExpExecArray | null;
    while ((m = MD_LINK_RE.exec(it.text)) !== null) {
      const ref = fileOfLink(m[1] ?? "");
      if (ref && ref.path) {
        out.add(ref.path);
        if (out.size >= 64) return [...out];
      }
    }
    MD_INLINE_CODE_RE.lastIndex = 0;
    while ((m = MD_INLINE_CODE_RE.exec(it.text)) !== null) {
      const ref = fileOfCode(m[1] ?? "");
      if (ref && ref.path) {
        out.add(ref.path);
        if (out.size >= 64) return [...out];
      }
    }
  }
  return [...out];
}

// --- High-level Runtime Controller for ArkTS AppModel ---

// MessageQuote is limited to 2000 Unicode characters by the machine.
export function sideAnswerQuote(itemId: string, text: string, partial: boolean): MessageQuoteDto {
  const excerpt = Array.from(text).slice(0, 2000).join("");
  return { itemId, text: excerpt, side: true, own: false, partial: partial || excerpt !== text, note: "", mark: false };
}

export interface SideModelDto {
  instanceId: string;
  model: string;
  label: string;
  reasoningEffort?: string;
  efforts?: string[];
  providerName?: string;
  agent?: string;
}

export interface CheckpointDiffStatDto {
  filesChanged: number;
  insertions: number;
  deletions: number;
}

export interface SideChatInfoDto {
  ready: boolean;
  archived: boolean;
  id: string;
  unread: boolean;
  turns: number;
  models: SideModelDto[];
}

const herPermissions: Record<string, PermissionMode> = {
  supervised: "manual", auto_edits: "accept-edits", auto: "auto", full_access: "bypass-permissions",
};

export class HermeshEngine {
  readonly client: HarmonyClient;
  readonly isDemo: boolean;
  readonly her: HerController;
  readonly readTracker: SessionReadTracker;

  private demoCtrl: DemoController | null;
  private foreground = true;
  private stopped = false;
  private markVisibleSideSeen?: () => void;
  private worldStream: StreamHandle | null = null;
  private worldReconnectTimer: ReturnType<typeof setTimeout> | null = null;
  private signStream: StreamHandle | null = null;
  private resumeSigning?: () => void;
  private worldState: World = emptyWorld;
  private onWorldListener: ((world: WorldSnapshotDto) => void) | null = null;
  private onSigningBatchListener: ((batch: SigningBatchDto) => void) | null = null;
  private onCancelBatchListener: ((batchId: string) => void) | null = null;
  private watchPaused = false;
  private pendingSignReqs = new Map<string, SigningRequest>();
  private usagePages = new Map<string, UsageViewDto>();
  private lastDetail?: {
    projection: SessionProjection;
    world: World;
    providers?: ProviderInstance[];
    files?: Record<string, ResolvedFileMetaDto>;
    minute: number;
    language: string;
    detail: RichSessionDetailDto;
  };
  private cachedProjections = new Map<string, SessionProjection>();
  private knownMachineStatus = new Map<string, NonNullable<Machine["status"]>>();
  private cachedProvidersByMachine = new Map<string, ProviderInstance[]>();
  private resolvedFilesBySession = new Map<string, Record<string, ResolvedFileMetaDto>>();
  private gitScheduler: GitRefreshScheduler | null = null;
  private visibleSessionIds: Set<string> = new Set<string>();

  constructor(
    transport: FfiTransport,
    isDemo: boolean = false,
    demoCtrl: DemoController | null = null,
    readTrackerOpts?: Omit<SessionReadTrackerOptions, "onMarkSeen">,
  ) {
    this.client = new HarmonyClient(transport);
    this.isDemo = isDemo;
    this.demoCtrl = demoCtrl;
    this.her = new HerController(this.client);
    this.readTracker = new SessionReadTracker({
      ...readTrackerOpts,
      onMarkSeen: (t: MarkSeenTriggerDto) => {
        void this.client
          .markSessionsSeen({
            sessions: [{ sessionId: t.sessionId, turns: t.turns }],
          })
          .catch((err: unknown) => {
            // Non-fatal background seen watermark; reconciled on next Watch frame.
            void err;
          });
      },
    });
  }

  static createLive(transport: FfiTransport): HermeshEngine {
    return new HermeshEngine(transport, false, null);
  }

  static createDemo(): HermeshEngine {
    const ctrl = createDemoController();
    return new HermeshEngine(ctrl.transport, true, ctrl);
  }

  stop(): void {
    this.stopped = true;
    this.markVisibleSideSeen = undefined;
    this.knownMachineStatus.clear();
    this.usagePages.clear();
    this.lastDetail = undefined;
    if (this.worldReconnectTimer !== null) {
      clearTimeout(this.worldReconnectTimer);
      this.worldReconnectTimer = null;
    }
    this.worldStream?.close();
    this.worldStream = null;
    this.stopSigningWatch();
    this.resumeSigning = undefined;
    this.onWorldListener = null;
    this.onSigningBatchListener = null;
    this.onCancelBatchListener = null;
    this.watchPaused = false;
    this.her.stop();
    this.readTracker.dispose();
    this.gitScheduler?.dispose();
    this.gitScheduler = null;
    this.demoCtrl?.stop();
    this.demoCtrl = null;
  }

  getWorld(): World {
    return this.worldState;
  }

  private machineNames(): Record<string, string> {
    const out: Record<string, string> = {};
    for (const m of this.worldState.machines) {
      out[m.machineId] = m.machineName || m.status?.name || m.machineId.slice(0, 12);
    }
    for (const sh of this.worldState.sharing?.sharedWithMe ?? []) {
      if (sh.machineId && sh.machineName && !(sh.machineId in out)) {
        out[sh.machineId] = sh.machineName;
      }
    }
    return out;
  }

  private clientNames(): Record<string, string> {
    const out: Record<string, string> = {};
    for (const c of this.worldState.clients) {
      if (c.herMachineId && c.herMachineId.length > 0) {
        out[c.clientId] = "Her";
      } else {
        const raw = c.label || c.spec?.label || "";
        out[c.clientId] = raw ? cleanClientDisplayLabel(raw) : c.clientId.slice(0, 12);
      }
    }
    return out;
  }

  runDemoTask(): string {
    return this.demoCtrl?.runDemoTask() ?? "";
  }

  /** Demo mode: simulate the other end asking to connect, as iOS DemoPairingSheet. */
  async simulateDemoPairing(kind: string): Promise<string> {
    if (!this.isDemo || this.demoCtrl === null) return "";
    const code = this.demoCtrl.pairing(kind);
    try {
      const res = await this.client.listPairingRequests();
      this.worldState = { ...this.worldState, pairings: res.pairings };
      this.onWorldListener?.(this.snapshot());
    } catch {
      // Watch still delivers the broadcast pairing.
    }
    return code;
  }

  private signingHints(): SigningHints {
    const clients: Record<string, Client> = {};
    for (const c of this.worldState.clients) {
      if (c.grantId) clients[c.grantId] = c;
      if (c.clientId && !(c.clientId in clients)) clients[c.clientId] = c;
    }
    const devices: Record<string, string> = {};
    for (const d of this.worldState.devices) {
      devices[d.keyId] = d.label;
    }
    return {
      machineNames: this.machineNames(),
      clients,
      devices: this.worldState.devices.length > 0 ? devices : null,
    };
  }

  snapshot(): WorldSnapshotDto {
    const names = this.machineNames();
    const unreadSet = this.readTracker.unreadIds(this.worldState.sessions);
    const knownSessions = withKnownState(this.worldState.sessions, this.worldState.machines);
    const sessions = knownSessions
      .map((s) => mapSession(s, names, unreadSet))
      .sort((a, b) => {
        if (a.needsAttention !== b.needsAttention) return a.needsAttention ? -1 : 1;
        if (a.pinned !== b.pinned) return a.pinned ? -1 : 1;
        return b.updatedAtSec - a.updatedAtSec;
      });
    const nowMs = Date.now();
    return {
      status: mapStatus(this.worldState.status),
      machines: this.worldState.machines.map(mapMachine),
      projects: this.worldState.projects.map(mapProject),
      clients: this.worldState.clients.map((c) => mapClient(c, nowMs)),
      devices: this.worldState.devices.map(mapDevice),
      pairings: this.worldState.pairings.map(mapPairing),
      sessions,
      loaded: this.worldState.loaded,
      workVersion: this.worldState.workVersion,
      hasMoreSessions: this.worldState.next !== undefined,
      sharingAvailable: this.worldState.sharing?.available === true,
      accountName: this.worldState.sharing?.accountName ?? "",
      accountEmail: this.worldState.sharing?.accountEmail ?? "",
      publishedAvailable: this.worldState.published?.available === true,
      unreadSessionIds: [...unreadSet],
      activity: this.worldState.activity
        ? {
            on: this.worldState.activity.on === true,
            inUseElsewhere: this.worldState.activity.inUseElsewhere === true,
            alerts: this.worldState.activity.alerts === true,
          }
        : null,
    };
  }

  private isDiskFreeOnlyMachineDelta(ev: WatchResponse): boolean {
    if (
      ev.reset ||
      ev.status !== undefined ||
      ev.sessions.length > 0 ||
      ev.deletedSessionIds.length > 0 ||
      ev.projects.length > 0 ||
      ev.removedProjects.length > 0 ||
      ev.clients.length > 0 ||
      ev.removedGrantIds.length > 0 ||
      ev.devices.length > 0 ||
      ev.removedDeviceKeyIds.length > 0 ||
      ev.pairings.length > 0 ||
      ev.removedPairingCodes.length > 0 ||
      ev.removedMachineIds.length > 0 ||
      ev.sharing !== undefined ||
      ev.publishedSessions !== undefined ||
      ev.activity !== undefined ||
      (ev.workVersion !== undefined && ev.workVersion !== 0n && Number(ev.workVersion) !== this.worldState.workVersion)
    ) {
      return false;
    }
    if (ev.machines.length === 0) {
      return true;
    }
    const prevById = new Map(this.worldState.machines.map((m) => [m.machineId, m]));
    for (const next of ev.machines) {
      const prev = prevById.get(next.machineId);
      if (!prev) return false;
      // Provider operations, versions and method lists can change without an agent count change.
      const status = next.status && { ...next.status, diskFreeBytes: prev.status?.diskFreeBytes ?? 0n };
      if (!equals(MachineSchema, prev, { ...next, status })) return false;
    }
    return true;
  }

  applyWatchEvent(ev: WatchResponse): WorldSnapshotDto {
    const prevMachines = this.worldState.machines;
    const owner = this.worldState.status?.ownerId;
    const prevSessions = this.worldState.sessions;
    this.worldState = applyWatch(this.worldState, ev);
    if (owner !== this.worldState.status?.ownerId) this.knownMachineStatus.clear();
    if (ev.reset || ev.removedMachineIds.length) {
      const present = new Set(this.worldState.machines.map((m) => m.machineId));
      for (const id of this.knownMachineStatus.keys()) if (!present.has(id)) this.knownMachineStatus.delete(id);
    }
    for (const m of ev.machines) if (m.status) this.knownMachineStatus.set(m.machineId, m.status);
    if (
      ev.reset ||
      ev.machines.length > 0 ||
      ev.removedMachineIds.length > 0 ||
      ev.sessions.length > 0 ||
      ev.deletedSessionIds.length > 0 ||
      this.worldState.machines !== prevMachines ||
      this.worldState.sessions !== prevSessions
    ) {
      this.her.updateWorld(this.worldState.machines, this.worldState.sessions, this.worldState.clients);
    }
    if (this.worldState.loaded) {
      this.readTracker.reconcile(this.worldState.sessions, {
        deletedIds: ev.deletedSessionIds,
      });
    }
    return this.snapshot();
  }

  startWatching(
    onWorld: (world: WorldSnapshotDto) => void,
    onSigningBatch: (batch: SigningBatchDto) => void,
    onCancelBatch?: (batchId: string) => void,
  ): void {
    this.stopped = false;
    this.watchPaused = false;
    this.onWorldListener = onWorld;
    this.onSigningBatchListener = onSigningBatch;
    this.onCancelBatchListener = onCancelBatch ?? null;
    this.resumeWatch();
  }

  /** Stops the world/signing streams during a full background pause; resumeWatch() opens them again. */
  pauseWatch(): void {
    if (this.stopped) return;
    this.watchPaused = true;
    if (this.worldReconnectTimer !== null) {
      clearTimeout(this.worldReconnectTimer);
      this.worldReconnectTimer = null;
    }
    this.worldStream?.close();
    this.worldStream = null;
    this.stopSigningWatch();
    this.resumeSigning = undefined;
  }

  /** Opens the world/signing streams after the core is answering again. */
  resumeWatch(): void {
    if (this.stopped || !this.onWorldListener) return;
    this.watchPaused = false;
    if (this.worldReconnectTimer !== null) {
      clearTimeout(this.worldReconnectTimer);
      this.worldReconnectTimer = null;
    }
    const onWorld = this.onWorldListener;
    const openWorldWatch = () => {
      if (this.stopped || this.watchPaused) return;
      this.worldStream?.close();
      this.worldStream = this.client.watch(
        (ev) => {
          if (this.isDiskFreeOnlyMachineDelta(ev)) {
            this.worldState = applyWatch(this.worldState, ev);
            return;
          }
          onWorld(this.applyWatchEvent(ev));
        },
        () => {
          this.worldStream = null;
          if (this.stopped || this.watchPaused || this.isDemo || this.worldReconnectTimer !== null) return;
          this.worldReconnectTimer = setTimeout(() => {
            this.worldReconnectTimer = null;
            openWorldWatch();
          }, 500);
        },
      );
    };
    openWorldWatch();

    this.stopSigningWatch();
    this.resumeSigning = () => {
      if (!this.signStream && this.onSigningBatchListener) {
        this.signStream = this.watchSigning(this.onSigningBatchListener, this.onCancelBatchListener ?? undefined);
      }
    };
    this.resumeSigning();
  }

  private stopSigningWatch(): void {
    this.signStream?.close();
    this.signStream = null;
    this.client.expectedSigning = undefined;
    this.pendingSignReqs.clear();
  }

  private watchSigning(
    onSigningBatch: (batch: SigningBatchDto) => void,
    onCancelBatch?: (batchId: string) => void,
  ): StreamHandle {
    const signSettleTimers = new Map<string, ReturnType<typeof setTimeout>>();
    const queuedByBatch = new Map<string, SigningRequest[]>();

    const flushBatch = (bid: string) => {
      signSettleTimers.delete(bid);
      const batch = queuedByBatch.get(bid);
      queuedByBatch.delete(bid);
      if (!batch || batch.length === 0) return;

      for (const r of batch) {
        this.pendingSignReqs.set(r.requestId, r);
      }

      const deleteOnly = batch.every((r) => r.deleteRootKey === true);
      const createRootOnly =
        batch.length > 0 && batch.every((r) => r.createRootKey === true && !r.deleteRootKey);
      if (deleteOnly) {
        onSigningBatch({
          batchId: bid,
          requestIds: batch.map((r) => r.requestId),
          reason: "",
          callerProgram: "",
          callerPath: "",
          firstSetup: false,
          reissue: false,
          deleteOnly: true,
          createRootOnly: false,
          cards: [],
          refusalError: "",
        });
        return;
      }

      const hints = this.signingHints();
      const caller = extractCaller(batch);
      // Pure create_root_key / delete_root_key items carry empty type/body and do not render preview cards.
      const signable = batch.filter((r) => !r.createRootKey && !r.deleteRootKey);
      const firstSetup = signable.length > 0 ? isFirstSetupBatch(signable) : batch.some((r) => r.createRootKey);
      const reissue = signable.length > 0 ? isReissueBatch(signable, hints) : false;
      try {
        const cards = signable.length > 0 ? previewSigningBatch(signable, hints) : [];
        const expectation = this.client.expectedSigning;
        const expected = !!expectation && !createRootOnly && matchesSigningExpectation(expectation, batch, cards, firstSetup);
        if (expected) this.client.expectedSigning = undefined;
        onSigningBatch({
          expected,
          batchId: bid,
          requestIds: batch.map((r) => r.requestId),
          reason: signingAuthReason(cards, caller, reissue, firstSetup),
          callerProgram: caller.program ?? "",
          callerPath: caller.path,
          firstSetup,
          reissue,
          deleteOnly: false,
          createRootOnly,
          cards,
          refusalError: "",
        });
      } catch (err) {
        const msg =
          err instanceof SigningRefusalBatchError || err instanceof SigningRefusalError
            ? err.message
            : String(err);
        onSigningBatch({
          batchId: bid,
          requestIds: batch.map((r) => r.requestId),
          reason: "",
          callerProgram: caller.program ?? "",
          callerPath: caller.path,
          firstSetup: false,
          reissue: false,
          deleteOnly: false,
          createRootOnly,
          cards: [],
          refusalError: msg,
        });
      }
    };

    const receive = (req: SigningRequest) => {
      if (req.cancel) {
        const cancelId = req.batchId || req.requestId;
        if (req.batchId) {
          const existingTimer = signSettleTimers.get(req.batchId);
          if (existingTimer) {
            clearTimeout(existingTimer);
            signSettleTimers.delete(req.batchId);
          }
          queuedByBatch.delete(req.batchId);
          for (const [rid, pending] of this.pendingSignReqs) {
            if (pending.batchId === req.batchId) {
              this.pendingSignReqs.delete(rid);
            }
          }
        }
        if (req.requestId) {
          this.pendingSignReqs.delete(req.requestId);
          for (const [bid, list] of queuedByBatch) {
            const filtered = list.filter((x) => x.requestId !== req.requestId);
            if (filtered.length === 0) {
              queuedByBatch.delete(bid);
              const t = signSettleTimers.get(bid);
              if (t) {
                clearTimeout(t);
                signSettleTimers.delete(bid);
              }
            } else if (filtered.length !== list.length) {
              queuedByBatch.set(bid, filtered);
            }
          }
        }
        if (cancelId) {
          onCancelBatch?.(cancelId);
        }
        return;
      }

      if (req.show) {
        return;
      }
      if (!req.requestId || this.pendingSignReqs.has(req.requestId)) {
        return;
      }

      const bid = req.batchId || req.requestId;
      const list = queuedByBatch.get(bid) ?? [];
      if (list.some((x) => x.requestId === req.requestId)) {
        return;
      }
      list.push(req);
      queuedByBatch.set(bid, list);

      const prevTimer = signSettleTimers.get(bid);
      if (prevTimer) {
        clearTimeout(prevTimer);
      }
      if (req.createRootKey || req.deleteRootKey) {
        flushBatch(bid);
        return;
      }
      signSettleTimers.set(
        bid,
        setTimeout(() => {
          flushBatch(bid);
        }, 150),
      );
    };

    let stream: StreamHandle | undefined;
    let retry: ReturnType<typeof setTimeout> | undefined;
    let closed = false;
    const reconnect = () => {
      if (closed || this.isDemo || retry !== undefined) return;
      retry = setTimeout(open, 1000);
    };
    const open = () => {
      retry = undefined;
      if (closed) return;
      try {
        stream = this.client.watchSigningRequests(receive, reconnect);
      } catch {
        reconnect();
      }
    };
    open();
    return {
      close: () => {
        closed = true;
        clearTimeout(retry);
        stream?.close();
        for (const timer of signSettleTimers.values()) clearTimeout(timer);
      },
    };
  }

  getSigningPayloads(requestIds: readonly string[]): SigningPayloadItem[] {
    const out: SigningPayloadItem[] = [];
    for (const id of requestIds) {
      const r = this.pendingSignReqs.get(id);
      if (r) {
        out.push({
          id: r.requestId,
          message: r.message,
          createRootKey: r.createRootKey === true,
          deleteRootKey: r.deleteRootKey === true,
          rootKeyId: r.rootKeyId ?? "",
        });
      }
    }
    return out;
  }

  computeBatchJoinMatch(requestIds: readonly string[]): JoinMatchResult | null {
    const reqs: SigningRequest[] = [];
    for (const id of requestIds) {
      const r = this.pendingSignReqs.get(id);
      if (r) reqs.push(r);
    }
    if (reqs.length === 0) return null;
    const m = extractBatchJoinMatch(reqs, this.signingHints());
    if (!m) return null;
    return { label: m.label ?? "", digits: m.digits, machine: m.machine };
  }

  async submitSignatures(entries: readonly SignedEntryInput[]): Promise<void> {
    for (const e of entries) {
      this.pendingSignReqs.delete(e.id);
      await this.client.completeSigningRequest({
        requestId: e.id,
        signature: e.signature,
        publicKey: e.publicKey,
      });
    }
  }

  async rejectSigningBatch(requestIds: readonly string[]): Promise<void> {
    for (const id of requestIds) {
      this.pendingSignReqs.delete(id);
      await this.client.completeSigningRequest({
        requestId: id,
        rejected: true,
      });
    }
  }

  // --- Reminders, Environment Cards, Guide, LinkMap & UsageLimits ---

  getReminders(opts: ReminderOptionsDto): ReminderDto[] {
    return computeReminders(this.worldState, opts);
  }

  withoutSolvedReminders(putOff: PutOffReminderDto[]): PutOffReminderDto[] {
    return withoutSolvedReminders(putOff, this.worldState, Date.now());
  }

  restoreCachedHer(snapshot: WorldSnapshotDto): void {
    // Allow the existing offline conversation store to hydrate without opening live streams.
    this.her.updateWorld(cachedMachines(snapshot).map((m) => ({ ...m, online: false, local: false })));
  }

  getEnvironmentCards(): EnvironmentCardDto[] {
    return computeEnvironmentCards(this.worldState, Date.now());
  }

  getNextGuideStep(): GuideStepDto | null {
    return computeNextGuideStep(this.worldState);
  }

  getLinkMap(
    widthVp: number,
    pickedNodeId: string,
    focus: LinkFocusDto | null = null,
    dipped: boolean = false,
  ): LinkMapDto {
    return computeLinkMap(this.worldState, widthVp, pickedNodeId, focus, dipped);
  }

  /** Records the sessions currently visible so Git refreshes prioritize them. */
  setVisibleSessions(ids: string[]): void {
    this.visibleSessionIds = new Set<string>(ids);
  }

  private ensureGitScheduler(): GitRefreshScheduler {
    if (this.gitScheduler !== null) return this.gitScheduler;
    const scheduler = createGitRefreshScheduler({
      getSnapshot: () => {
        const unreachable = new Set<string>();
        for (const machine of this.worldState.machines) {
          if (
            !machine.local &&
            (!machine.online ||
              machine.unreachable.length > 0 ||
              (machine.tunnel !== undefined && machine.tunnel.phase === "unreachable"))
          ) {
            unreachable.add(machine.machineId);
          }
        }
        return {
          ready: !this.stopped && this.foreground && this.worldState.loaded,
          sessions: this.worldState.sessions,
          selectedId: this.readTracker.viewingSessionId,
          visibleIds: this.visibleSessionIds,
          unreachable,
        };
      },
      runRpc: async (params) => {
        const res = await this.client.refreshGitStatus(
          "",
          params.sessionIds,
          params.syncRemote,
          params.force,
        );
        if (res.sessions.length > 0) {
          this.worldState = {
            ...this.worldState,
            sessions: mergeSessions(this.worldState.sessions, res.sessions),
          };
          this.onWorldListener?.(this.snapshot());
        }
        return res.sessions.map((sess) => sess.sessionId);
      },
    });
    this.gitScheduler = scheduler;
    return scheduler;
  }

  /** Budgeted priority sweep of settled Git/PR sessions (awaited by pull-to-refresh). */
  async refreshGitStatus(force: boolean = false): Promise<void> {
    await this.ensureGitScheduler().sweep({ force, resetCooldown: force });
  }

  /** High-priority on-demand refresh for actively inspected session(s). */
  async inspectSessionsGit(ids: string | string[], force: boolean = false): Promise<void> {
    const list = typeof ids === "string" ? [ids] : ids;
    if (list.length === 0) return;
    await this.ensureGitScheduler().inspect(list, { force });
  }

  getAgentLimits(): AgentLimitCardDto[] {
    return computeAgentLimits(this.worldState.machines);
  }

  async refreshAgentLimits(): Promise<void> {
    const targets = this.worldState.machines.filter((m) => m.online || m.local);
    await Promise.allSettled(
      targets.map((m) => this.client.checkAgents({ machineId: m.machineId, limits: true })),
    );
  }

  async queryUsageView(
    range: string,
    group: string,
    filterAgent: string,
    filterMachineId: string,
    filterProjectId: string,
    filterClient: string,
    onCached?: (view: UsageViewDto | null) => void,
  ): Promise<UsageViewDto> {
    const normRange: "today" | "week" | "month" =
      range === "week" || range === "month" ? range : "today";
    const normGroup: "total" | "agent" | "place" =
      group === "agent" || group === "place" ? group : "total";
    const filter = {
      agent: filterAgent,
      machineId: filterMachineId,
      projectId: filterMachineId ? filterProjectId : "",
      client: filterClient,
    };
    const now = new Date();
    const key = JSON.stringify([now.toDateString(), currentLanguage(), normRange, normGroup, filter]);
    // A miss clears any chart left over from a different filter or day.
    onCached?.(this.usagePages.get(key) ?? null);
    const queries = buildUsageQueries(normRange, normGroup, filter, now);
    const [pageRes, menusRes, weeksRes] = await Promise.all([
      this.client.queryWork(queries.pageReq),
      this.client.queryWork(queries.menusReq),
      this.client.queryWork(queries.weeksReq),
    ]);
    const view = projectUsageView(
      pageRes,
      menusRes,
      weeksRes,
      normRange,
      normGroup,
      filter,
      this.machineNames(),
      this.clientNames(),
      now,
    );
    this.usagePages.delete(key);
    this.usagePages.set(key, view);
    if (this.usagePages.size > 16) this.usagePages.delete(this.usagePages.keys().next().value!);
    return view;
  }

  // --- Onboarding, OAuth PKCE, Profiles, QR, Diagnostics & Two-Step Erase ---

  async listProfiles(): Promise<ProfileDto[]> {
    const res = await this.client.listProfiles();
    return res.profiles.map((p) => ({
      id: p.id,
      ownerId: p.ownerId,
      relayUrl: p.relayUrl,
      account: p.account,
      current: p.current,
      signedOut: p.signedOut,
      machineOnly: p.machineOnly,
    }));
  }

  async switchProfile(id: string): Promise<StatusDto> {
    await this.client.switchProfile(id);
    const st = await this.client.getStatus();
    this.worldState = { ...this.worldState, status: st };
    return mapStatus(st);
  }

  async addProfile(): Promise<string> {
    const res = await this.client.addProfile();
    return res.id;
  }

  /** Marks the next signing batch as the first setup, matching iOS Signer.expect(.firstSetup). */
  expectFirstSetup(): void {
    this.client.expectedSigning = { firstSetup: true };
  }

  async signInAccount(claimCode?: string, claimVerifier?: string): Promise<StatusDto> {
    await this.client.signIn({
      claimCode: claimCode ?? "",
      claimVerifier: claimVerifier ?? "",
    });
    const st = await this.client.getStatus();
    this.worldState = { ...this.worldState, status: st };
    return mapStatus(st);
  }

  async signOutAccount(): Promise<void> {
    await this.client.signOut();
    this.stopSigningWatch();
  }

  async setupNewAccount(relayUrl: string, claimCode: string = ""): Promise<StatusDto> {
    this.expectFirstSetup();
    this.resumeSigning?.();
    await this.client.setup({ relayUrl, claimCode, rootPlatform: "harmonyos" });
    const st = await this.client.getStatus();
    this.worldState = { ...this.worldState, status: st };
    return mapStatus(st);
  }

  async setupWithPkce(
    relayUrl: string,
    claimCode: string,
    claimVerifier: string,
    deviceLabel: string,
  ): Promise<StatusDto> {
    this.expectFirstSetup();
    this.resumeSigning?.();
    await this.client.setup({
      relayUrl,
      claimCode,
      claimVerifier,
      rootLabel: deviceLabel,
      rootPlatform: "harmonyos",
    });
    const st = await this.client.getStatus();
    this.worldState = { ...this.worldState, status: st };
    return mapStatus(st);
  }

  async startJoinExisting(
    relayUrl: string,
    ownerId: string,
    deviceLabel: string,
  ): Promise<JoinTicket> {
    this.expectFirstSetup();
    this.resumeSigning?.();
    const res = await this.client.requestJoin({
      relayUrl,
      ownerId,
      rootLabel: deviceLabel,
      rootPlatform: "harmonyos",
    });
    return { code: res.code, verificationCode: res.verificationCode };
  }

  async startJoinWithInvite(
    relayUrl: string,
    ownerId: string,
    deviceLabel: string,
    inviteKeyBase64Url?: string,
  ): Promise<JoinPollResultDto> {
    const inviteKey =
      inviteKeyBase64Url && inviteKeyBase64Url.trim().length > 0
        ? base64Decode(inviteKeyBase64Url.trim())
        : undefined;
    this.expectFirstSetup();
    this.resumeSigning?.();
    const res = await this.client.requestJoin({
      relayUrl,
      ownerId,
      rootLabel: deviceLabel,
      rootPlatform: "harmonyos",
      ...(inviteKey && inviteKey.length > 0 ? { inviteKey } : {}),
    });
    return {
      code: res.code,
      verificationCode: res.verificationCode,
      pairingLink: res.pairingLink,
      expiresAtSec: Number(res.expiresAt?.seconds ?? 0n),
    };
  }

  async pollWaitJoin(code: string): Promise<WaitJoinResultDto> {
    const res = await this.client.waitJoin({ code });
    return {
      done: res.done,
      expired: res.expired,
      matchRequired: res.matchRequired,
      approvedBy: res.approvedBy,
      claimed: res.claimed,
      claimedBy: res.claimedBy,
    };
  }

  async confirmJoinCode(code: string, accept: boolean, matchDigits?: string): Promise<void> {
    await this.client.confirmJoin({
      code,
      accept,
      matchCode: matchDigits ?? "",
    });
  }

  async waitAndConfirmJoin(code: string, matchDigits: string): Promise<void> {
    if (matchDigits.length === 0) {
      await this.client.waitJoin({ code });
      return;
    }
    await this.client.confirmJoin({ code, accept: true, matchCode: matchDigits });
  }

  async lookupPairingCode(code: string): Promise<PairingDto> {
    const res = await this.client.lookupPairing(code.trim().toUpperCase());
    if (!res.details) {
      throw new Error("Pairing request not found");
    }
    return mapPairing(res.details);
  }

  async approvePairing(code: string, kind: "device" | "machine" | "client", label: string = ""): Promise<void> {
    if (kind === "device") {
      await this.client.approveDevicePairing(code);
    } else if (kind === "machine") {
      await this.client.approveMachinePairing(code, label);
    } else {
      await this.client.approveClientPairing({
        code,
        spec: create(GrantSpecSchema, {
          label,
          machineIds: ["*"],
          projectIds: ["*"],
          agents: ["*"],
          ttlDays: 30,
        }),
      });
    }
  }

  async approvePairingWithScope(
    code: string,
    kind: string,
    label: string,
    scope?: GrantScopeEditorDto,
    pairing?: PairingDto,
  ): Promise<{ matchCode: string; machineId: string }> {
    const type = kind === "device" ? SIGNING_TYPES.ROOT_CERT :
      kind === "machine" ? SIGNING_TYPES.MACHINE_CERT : SIGNING_TYPES.GRANT;
    const expected = pairing && pairing.code === code && pairing.kind === kind
      ? pairing.confirmed ? { types: [type] } : { code: pairing.verificationCode }
      : undefined;
    if (kind === "device") {
      return { matchCode: (await this.client.approveDevicePairing(code, expected)).matchCode, machineId: "" };
    }
    if (kind === "machine") {
      return this.client.approveMachinePairing(code, label, expected);
    }
    const effectiveScope = scope ?? { ...defaultGrantScope(), allProjects: true, isComplete: true };
    const spec = buildGrantSpecFromScope(label, effectiveScope);
    await this.client.approveClientPairing({ code, spec }, expected);
    return { matchCode: "", machineId: "" };
  }

  async createJoinInviteUrl(deviceName: string): Promise<string> {
    const res = await this.client.createJoinInvite({});
    const parsed = parseHermeshDeepLink(res.link);
    if (parsed.kind === "joinInvite") {
      return buildJoinInviteUrl(
        parsed.relay,
        parsed.owner,
        parsed.key,
        deviceName,
        this.worldState.status?.consoleUrl,
      );
    }
    return res.link;
  }

  async loadEraseStatus(eraseId?: string): Promise<EraseStatusDto> {
    const res = await this.client.eraseStatus(eraseId ?? "");
    const items: EraseItemDto[] = res.items.map((it) => ({
      kind: it.kind,
      name: it.name,
      thisDevice: it.thisDevice,
      done: it.done,
      online: it.online,
    }));
    const remotes = items.filter((it) => !it.thisDevice);
    const onlineRemotes = remotes.filter((it) => it.online);
    return {
      account: res.account,
      items,
      allOnlineAcked: onlineRemotes.every((it) => it.done),
      allRemoteAcked: remotes.every((it) => it.done),
    };
  }

  async startTwoStepErase(): Promise<string> {
    const res = await this.client.eraseEverything();
    return res.eraseId;
  }

  async finishTwoStepErase(): Promise<void> {
    await this.client.finishErase();
    this.stopSigningWatch();
  }

  async getDiagnosticsText(): Promise<string> {
    const res = await this.client.getDiagnostics();
    return res.text;
  }

  async registerHuaweiPush(token: string, noticePublicKey32: Uint8Array, devEnvironment: boolean = false, kinds: string[] = [], onlyInUse = false): Promise<void> {
    await this.client.registerPush({
      kinds, onlyInUse,
      token,
      environment: devEnvironment ? "harmonyos-dev" : "harmonyos",
      noticePublicKey: noticePublicKey32,
    });
  }

  setForegroundState(awake: boolean): void {
    this.foreground = awake;
    this.readTracker.setForeground(awake);
    if (awake) this.markVisibleSideSeen?.();
  }

  async reportForegroundActivity(awake: boolean, alerts: boolean = true): Promise<void> {
    this.setForegroundState(awake);
    // Privacy contract (docs/notifications-presence.md): never report activity unless
    // the relay confirmed activity.on == true after owner opt-in.
    if (this.worldState.activity?.on !== true) {
      return;
    }
    await this.client.reportActivity({ awake, idleSeconds: 0, alerts });
  }

  beginViewingSession(sessionId: string): void {
    const found = this.worldState.sessions.find((s) => s.sessionId === sessionId);
    this.readTracker.beginViewing(found);
  }

  recordSessionInteraction(): void {
    this.readTracker.recordInteraction();
  }

  stopViewingSession(): void {
    this.readTracker.stopViewing();
  }

  // --- Sessions Hub, Search, Archive Check, Import, New Session & Rich SessionDetail ---

  getSessionSections(
    opts: SessionListOptionsDto,
    expandedSections: string[],
    expandedParents: string[],
    selectedSessionId?: string,
  ): SessionSectionDto[] {
    const unread = this.readTracker.unreadIds(this.worldState.sessions);
    return projectSessionSections(
      this.worldState,
      opts,
      new Set(expandedSections),
      new Set(expandedParents),
      unread,
      selectedSessionId,
    );
  }

  async loadOlderSessions(): Promise<boolean> {
    if (!this.worldState.next) return false;
    const res = await this.client.listSessions({
      before: this.worldState.next,
      limit: 50,
    });
    this.worldState = {
      ...this.worldState,
      sessions: mergeSessions(this.worldState.sessions, res.sessions),
      next: res.next,
    };
    if (this.worldState.loaded) {
      this.readTracker.reconcile(this.worldState.sessions);
    }
    this.onWorldListener?.(this.snapshot());
    return res.sessions.length > 0;
  }

  async refreshFirstPageSessions(): Promise<void> {
    const res = await this.client.listSessions({ limit: 50 });
    this.worldState = {
      ...this.worldState,
      sessions: mergeSessions(this.worldState.sessions, res.sessions),
    };
    if (this.worldState.loaded) {
      this.readTracker.reconcile(this.worldState.sessions);
    }
    this.onWorldListener?.(this.snapshot());
  }

  async searchAllSessions(
    query: string,
    statusFilter: string,
    projectId: string,
    agent: string,
    machineId: string,
    includeArchived?: boolean,
    localOnly = false,
  ): Promise<SessionSearchHitDto[]> {
    const trimmed = query.trim();
    const wantArchived = statusFilter === "archived" || includeArchived === true;
    let remoteHits: Array<{ sessionId: string; snippet: string }> | undefined;
    let searchWorld = this.worldState;

    if (!localOnly && trimmed.length > 0) {
      try {
        const res = await this.client.searchSessions({
          machineId,
          projectId,
          query: trimmed,
          includeArchived: wantArchived,
          limit: 50,
        });
        remoteHits = [];
        const remoteSessions: Session[] = [];
        for (const h of res.hits) {
          const sid = h.session?.sessionId ?? "";
          if (!sid) continue;
          remoteHits.push({
            sessionId: sid,
            snippet: h.matches[0]?.snippet ?? "",
          });
          if (h.session) {
            remoteSessions.push(h.session);
          }
        }
        if (remoteSessions.length > 0) {
          searchWorld = {
            ...this.worldState,
            sessions: mergeSessions(this.worldState.sessions, remoteSessions),
          };
        }
      } catch {
        // Offline or unreachable machines gracefully fall back to local replica search
      }
    }

    const unread = this.readTracker.unreadIds(searchWorld.sessions);
    return filterAndSearchSessions(
      searchWorld,
      query,
      { status: statusFilter, projectId, agent, machineId, includeArchived: wantArchived },
      remoteHits,
      unread,
    );
  }

  countArchivedSearchMatches(
    query: string,
    projectId: string,
    agent: string,
    machineId: string,
    statusFilter?: string,
  ): number {
    return countArchivedSearchMatches(this.worldState, query, {
      status: statusFilter,
      projectId,
      agent,
      machineId,
      includeArchived: true,
    });
  }

  async checkSessionArchive(machineId: string, sessionId: string): Promise<ArchiveCheckResultDto> {
    const kids = herChildren(this.worldState.sessions).get(sessionId) ?? [];
    const byMachine = new Map<string, string[]>();
    const addTarget = (mId: string, sId: string) => {
      if (!mId || !sId) return;
      const list = byMachine.get(mId) ?? [];
      if (!list.includes(sId)) list.push(sId);
      byMachine.set(mId, list);
    };
    const rootSess = this.worldState.sessions.find((s) => s.sessionId === sessionId);
    addTarget(rootSess?.machineId || machineId, sessionId);
    for (const kid of kids) {
      addTarget(kid.machineId || machineId, kid.sessionId);
    }

    const allSessionIds = [sessionId, ...kids.map((k) => k.sessionId)];
    let timeoutHandle: ReturnType<typeof setTimeout> | null = null;
    const timeoutPromise = new Promise<"timeout">((resolve) => {
      timeoutHandle = setTimeout(() => {
        resolve("timeout");
      }, 1500);
    });

    try {
      const checkPromise = Promise.all(
        [...byMachine.entries()].map(([mId, sessionIds]) =>
          this.client.checkArchive({ machineId: mId, sessionIds }),
        ),
      );
      const raced = await Promise.race([checkPromise, timeoutPromise]);
      if (raced === "timeout") {
        return {
          sessionIds: allSessionIds,
          childCount: kids.length,
          uncommittedFiles: 0,
          uncommittedTaskCount: 0,
          localFiles: [],
          hasWarning: false,
          timedOut: true,
        };
      }

      let uncommittedFiles = 0;
      let uncommittedTaskCount = 0;
      const localFilesSet = new Set<string>();
      for (const resp of raced) {
        for (const c of resp.checks) {
          uncommittedFiles += c.uncommittedFiles;
          if (c.uncommittedFiles > 0) {
            uncommittedTaskCount += 1;
          }
          for (const lf of c.localFiles) {
            if (lf) localFilesSet.add(lf);
          }
        }
      }
      const localFiles = [...localFilesSet];
      return {
        sessionIds: allSessionIds,
        childCount: kids.length,
        uncommittedFiles,
        uncommittedTaskCount,
        localFiles,
        hasWarning: uncommittedFiles > 0 || localFiles.length > 0,
        timedOut: false,
      };
    } catch {
      return {
        sessionIds: allSessionIds,
        childCount: kids.length,
        uncommittedFiles: 0,
        uncommittedTaskCount: 0,
        localFiles: [],
        hasWarning: false,
        timedOut: true,
      };
    } finally {
      if (timeoutHandle !== null) {
        clearTimeout(timeoutHandle);
      }
    }
  }

  async archiveSessionTree(
    machineId: string,
    sessionId: string,
    archived: boolean,
    graceSeconds?: number,
    deleteFiles?: string[],
  ): Promise<string> {
    const targets: Array<{ machineId: string; sessionId: string }> = [];
    const rootSess = this.worldState.sessions.find((s) => s.sessionId === sessionId);
    targets.push({ machineId: rootSess?.machineId || machineId, sessionId });

    if (archived) {
      const kids = herChildren(this.worldState.sessions).get(sessionId) ?? [];
      for (const kid of kids) {
        targets.push({ machineId: kid.machineId || machineId, sessionId: kid.sessionId });
      }
    } else {
      for (const s of this.worldState.sessions) {
        if (herParentOf(s) === sessionId && s.status === SessionStatus.ARCHIVED) {
          targets.push({ machineId: s.machineId || machineId, sessionId: s.sessionId });
        }
      }
    }

    const grace = archived ? (graceSeconds ?? 6) : 0;
    const filesToDelete = archived ? (deleteFiles ?? []) : [];
    const results = await Promise.all(
      targets.map((t) =>
        this.client.updateSession({
          machineId: t.machineId,
          sessionId: t.sessionId,
          hasArchived: true,
          archived,
          archiveGraceSeconds: grace,
          archiveDeleteFiles: filesToDelete,
        }),
      ),
    );
    return results[0]?.transitionApplied || sessionId;
  }

  preflightSessionMigration(sessionId: string, targetMachineId: string): MigrationPreflightDto | null {
    const sess = this.worldState.sessions.find((s) => s.sessionId === sessionId);
    if (!sess) return null;
    const sourceMachine = this.worldState.machines.find((m) => m.machineId === sess.machineId);
    const targetMachine = this.worldState.machines.find((m) => m.machineId === targetMachineId);
    const pre = evaluateMigrationTarget(sess, targetMachine, sourceMachine, this.worldState.projects);
    if (pre.level === "same") return { level: "same", reason: "", targetProjectId: "" };
    if (pre.level === "blocked") {
      return { level: "blocked", reason: pre.reason, targetProjectId: pre.projectId ?? "" };
    }
    if (pre.level === "resolve") {
      return { level: "resolve", reason: "", targetProjectId: pre.targetProjectId };
    }
    return { level: "ready", reason: "", targetProjectId: pre.targetProjectId };
  }

  continueOnMenuState(sessionId: string): ContinueOnMenuStateDto {
    const sess = this.worldState.sessions.find((s) => s.sessionId === sessionId);
    if (!sess) return { kind: "hidden", reason: "", targetMachineIds: [] };
    const state = evaluateContinueOnMenu(sess, this.worldState.machines, this.worldState.projects);
    if (state.kind === "hidden") return { kind: "hidden", reason: "", targetMachineIds: [] };
    if (state.kind === "disabled") return { kind: "disabled", reason: state.reason, targetMachineIds: [] };
    return {
      kind: "submenu",
      reason: "",
      targetMachineIds: state.targets.map((t) => t.machine.machineId),
    };
  }

  pickNewSessionMachine(askedMachineId: string, askedAgentId: string, lastMachineId: string): string {
    return pickAgentMachine(this.worldState.machines, { askedMachineId, askedAgentId, lastMachineId })?.machineId ?? "";
  }

  private herModeWrite = Promise.resolve();

  async composerHerMode(machineId: string): Promise<string> {
    await this.herModeWrite;
    const option = this.cachedProvidersByMachine.get(machineId)?.find((provider) => provider.instanceId === "her")
      ?.workspaceOptions.find((opt) => opt.id === "permission_mode")?.currentValue?.kind;
    let permission = this.her.composerPermission(machineId) || (option?.case === "stringValue" ? option.value : "");
    if (!permission && !this.isDemo) {
      const res = await this.client.getHerConversation(machineId);
      if (res.snapshot.length) {
        const kept = JSON.parse(new TextDecoder().decode(res.snapshot)) as { session?: { permission_mode?: string } };
        permission = kept.session?.permission_mode ?? "";
      }
    }
    return Object.keys(herPermissions).find((key) => herPermissions[key] === permission) ?? "";
  }

  setComposerHerMode(machineId: string, mode: string): Promise<void> {
    const permissionMode = herPermissions[mode];
    if (!permissionMode || this.isDemo) return Promise.resolve();
    const write = this.herModeWrite.then(async () => {
      await this.her.setComposerPermission(machineId, permissionMode);
      const option = this.cachedProvidersByMachine.get(machineId)?.find((provider) => provider.instanceId === "her")
        ?.workspaceOptions.find((opt) => opt.id === "permission_mode")?.currentValue;
      if (option) option.kind = { case: "stringValue", value: permissionMode };
    });
    this.herModeWrite = write.catch(() => {
      // The caller reports this failure. Keep subsequent mode changes ordered and runnable.
    });
    return write;
  }

  async getComposerCatalog(
    machineId: string,
    projectId: string,
    roleIsHer: boolean,
    refresh?: boolean,
  ): Promise<ComposerCatalogDto> {
    const picked = pickComposerMachine(this.worldState.machines, machineId, roleIsHer);
    const resolvedMid = picked?.machineId ?? machineId;
    let providersResp: { providers: readonly ProviderInstance[]; maxRuntimeMode: RuntimeMode } | undefined;

    const cachedProviders = !refresh && resolvedMid ? this.cachedProvidersByMachine.get(resolvedMid) : undefined;
    if (cachedProviders && cachedProviders.length > 0) {
      providersResp = { providers: cachedProviders, maxRuntimeMode: RuntimeMode.UNSPECIFIED };
    } else if (resolvedMid && (picked?.online || picked?.local || !picked)) {
      try {
        const res = await this.client.listProviders({
          machineId: resolvedMid,
          projectId: roleIsHer ? "" : projectId,
          refresh: refresh === true,
        });
        this.cachedProvidersByMachine.set(resolvedMid, res.providers);
        providersResp = { providers: res.providers, maxRuntimeMode: res.maxRuntimeMode };
      } catch {
        // Offline or unreachable machine falls back to cached machine.status.agents
      }
    }

    return projectComposerCatalog(this.worldState, resolvedMid, projectId, providersResp, roleIsHer);
  }

  async uploadPromptAttachment(
    machineId: string,
    name: string,
    mimeType: string,
    data: Uint8Array,
  ): Promise<AttachmentRefDto> {
    const res = await this.client.uploadBlob({ machineId, name, mimeType, data });
    const att = res.attachment;
    return {
      blobSha256: att?.blobSha256 ?? "",
      name: att?.name || name,
      mimeType: att?.mimeType || mimeType,
      sizeBytes: Number(att?.sizeBytes ?? BigInt(data.byteLength)),
    };
  }

  async loadProjectBranches(machineId: string, projectId: string): Promise<SessionBranchesDto | null> {
    const p = this.worldState.projects.find(
      (x) => x.machineId === machineId && x.projectId === projectId && x.repo && x.path.length > 0,
    );
    if (!p) return null;
    try {
      const res = await this.browseMachineFolders(machineId, p.path, false);
      if (!res.isRepo) return null;
      return {
        current: res.branch,
        defaultBranch: res.defaultBranch,
        all: [...res.branches],
        inWorktrees: [...res.worktreeBranches],
        dirty: res.dirty,
      };
    } catch {
      return null;
    }
  }

  async loadGroupBranches(
    machineId: string,
    projectId: string,
    memberIds: string[],
  ): Promise<GroupBranchDto[]> {
    const group = this.worldState.projects.find(
      (x) => x.machineId === machineId && x.projectId === projectId,
    );
    const ids =
      memberIds.length > 0
        ? memberIds
        : (group?.members ?? []).filter((m) => !m.offByDefault).map((m) => m.projectId);
    const got: Array<{ projectId: string; branches: string[] }> = [];
    for (const id of ids) {
      const mp = this.worldState.projects.find(
        (x) => x.machineId === machineId && x.projectId === id,
      );
      if (!mp || !mp.path) {
        got.push({ projectId: id, branches: [] });
        continue;
      }
      try {
        const res = await this.browseMachineFolders(machineId, mp.path, false);
        if (!res.isRepo) {
          got.push({ projectId: id, branches: [] });
          continue;
        }
        got.push({
          projectId: id,
          branches: [res.branch, res.defaultBranch, ...res.branches].filter((b) => b.length > 0),
        });
      } catch {
        got.push({ projectId: id, branches: [] });
      }
    }
    return groupBranches(got).map((b) => ({
      name: b.name,
      memberProjectIds: b.has,
    }));
  }

  async startRichSession(params: StartRichSessionParamsDto): Promise<SessionCardDto> {
    const options: Record<string, ReturnType<typeof create<typeof OptionValueSchema>>> = {};
    if (params.reasoningEffort && params.reasoningEffort.trim().length > 0) {
      const optKey = params.reasoningOptionId || "reasoning_effort";
      options[optKey] = create(OptionValueSchema, {
        kind: { case: "stringValue", value: params.reasoningEffort.trim() },
      });
    }
    const modelSelection = create(ModelSelectionSchema, {
      instanceId: params.providerId,
      model: params.modelSlug,
      options,
    });
    const hasWorkspaceCfg =
      params.useWorktree !== undefined ||
      Boolean(params.baseRef) ||
      Boolean(params.branch) ||
      params.fromRemote === true;
    const isInPlace = params.useWorktree === false;
    const workspace = hasWorkspaceCfg
      ? create(WorkspaceStrategySchema, {
          mode: isInPlace ? Workspace.IN_PLACE : Workspace.WORKTREE,
          baseRef: isInPlace ? "" : (params.baseRef ?? ""),
          branch: isInPlace ? (params.branch ?? "") : "",
          fromRemote: isInPlace ? false : params.fromRemote === true,
        })
      : undefined;
    const attachments = (params.attachments ?? []).map((a) =>
      create(AttachmentRefSchema, {
        blobSha256: a.blobSha256,
        name: a.name,
        mimeType: a.mimeType,
        sizeBytes: BigInt(Math.max(0, Math.trunc(a.sizeBytes))),
      }),
    );

    const res = await this.client.startSession({
      machineId: params.machineId,
      projectId: params.projectId,
      title: params.title ?? "",
      initialPrompt: params.prompt,
      modelSelection,
      runtimeMode: parseRuntimeModeString(params.runtimeMode ?? "auto"),
      interactionMode: parseInteractionModeString(params.interactionMode),
      ...(workspace ? { workspace } : {}),
      attachments,
      parentSessionId: params.parentSessionId ?? "",
      parentRelationship: params.parentRelationship ?? "",
      memberProjectIds: params.memberProjectIds ?? [],
    });

    const s = res.session;
    if (!s) {
      throw new Error("StartSession returned empty session");
    }
    this.worldState = {
      ...this.worldState,
      sessions: mergeSessions(this.worldState.sessions, [s]),
    };
    return mapSession(s, this.machineNames(), this.readTracker.unreadIds(this.worldState.sessions));
  }

  private async resolveNewMarkdownFiles(
    machineId: string,
    sessionId: string,
    proj: SessionProjection,
    onlySettled: boolean,
  ): Promise<boolean> {
    const candidates = collectCandidateMarkdownPaths(proj, onlySettled);
    if (candidates.length === 0) return false;
    const existing = this.resolvedFilesBySession.get(sessionId) ?? {};
    const unresolved = candidates.filter((p) => !(p in existing));
    if (unresolved.length === 0) return false;

    try {
      const res = await this.client.resolveFiles({
        machineId,
        sessionId,
        paths: unresolved,
      });
      const updated: Record<string, ResolvedFileMetaDto> = { ...existing };
      for (const p of unresolved) {
        updated[p] = { exists: false };
      }
      for (const f of res.files) {
        const meta: ResolvedFileMetaDto = {
          exists: f.kind === FileRefKind.FILE || f.kind === FileRefKind.FOLDER,
          isDir: f.kind === FileRefKind.FOLDER,
          ...(f.title ? { title: f.title } : {}),
        };
        if (f.asked) updated[f.asked] = meta;
        if (f.path) updated[f.path] = meta;
      }
      this.resolvedFilesBySession.set(sessionId, updated);
      return true;
    } catch {
      return false;
    }
  }

  async cachedHerPrompt(machineId: string, sessionId: string): Promise<string> {
    const { projection } = await this.client.getSession({ machineId, sessionId, cachedOnly: true });
    const first = projection?.items.find((item) => item.kind === TurnItemKind.USER_MESSAGE);
    return first?.text.trim() || projection?.runs[0]?.prompt.trim() || "";
  }

  async loadRichSessionDetail(
    machineId: string,
    sessionId: string,
    beforeItemSeq?: string,
    reading?: RichSessionDetailDto,
  ): Promise<RichSessionDetailDto> {
    const beforeSeq =
      beforeItemSeq && /^\d+$/.test(beforeItemSeq.trim()) ? BigInt(beforeItemSeq.trim()) : 0n;
    const res = await this.client.getSession({
      machineId,
      sessionId,
      beforeItemSeq: beforeSeq,
      compact: true,
      itemLimit: SESSION_PAGE_ITEM_LIMIT,
    });
    const incoming = res.projection ?? create(SessionProjectionSchema, {});
    // A replacement tail may have no overlap with the window being paged.
    // Prepend to that window without writing disconnected history into the live cache.
    const firstLive = this.cachedProjections.get(sessionId)?.items[0]?.seq;
    if (reading && beforeSeq > 0n && firstLive !== undefined && beforeSeq < firstLive) {
      const older = projectRichSessionDetail(incoming, this.worldState, this.cachedProvidersByMachine.get(machineId),
        this.resolvedFilesBySession.get(sessionId));
      const shown = new Set(reading.steps.map(step => step.id));
      return {
        ...reading,
        earliestItemSeq: older.earliestItemSeq,
        hasEarlierItems: older.hasEarlierItems,
        steps: [...older.steps.filter(step => !shown.has(step.id)), ...reading.steps],
      };
    }
    const merged =
      beforeSeq > 0n
        ? mergeSessionProjectionPage(this.cachedProjections.get(sessionId), incoming, beforeSeq).projection
        : incoming;
    this.cachedProjections.set(sessionId, merged);

    await this.resolveNewMarkdownFiles(machineId, sessionId, merged, false);
    return projectRichSessionDetail(
      this.cachedProjections.get(sessionId) ?? merged,
      this.worldState,
      this.cachedProvidersByMachine.get(machineId),
      this.resolvedFilesBySession.get(sessionId),
    );
  }

  sideChatInfo(parentId: string): SideChatInfoDto | null {
    const parent = this.worldState.sessions.find((s) => s.sessionId === parentId)
      ?? this.cachedProjections.get(parentId)?.session;
    if (!parent || parent.offlineQueued || isHerConversation(parent) ||
        this.worldState.sharing?.sharedWithMe.some((s) => s.sessionId === parentId)) return null;
    const archived = parent.status === SessionStatus.ARCHIVED;
    const turns = parent.sideChat?.turnCount ?? 0;
    const ready = this.worldState.machines.find((m) => m.machineId === parent.machineId)
      ?.status?.abilities.includes("side_chat") === true;
    const providers = this.cachedProvidersByMachine.get(parent.machineId) ?? [];
    const agent = providers.find((p) => p.instanceId === (parent.modelSelection?.instanceId || parent.agent));
    if (archived ? !turns : ready && agent && !agent.capabilities?.sideChat) return null;
    const project = this.worldState.projects.find(
      (p) => p.machineId === parent.machineId && p.projectId === parent.projectId,
    );
    const allowedAgents = project?.agents ?? [];
    const models = providers
      .filter((p) => p.enabled && p.capabilities?.sideChat && (allowedAgents.length === 0 || allowedAgents.includes(p.instanceId)))
      .flatMap((p) =>
        p.models.map((m) => {
          const rDesc = m.optionDescriptors.find((d) => d.role === "reasoning" && d.choices.length > 0);
          const efforts = (rDesc?.choices ?? []).map((c) => c.id);
          const defaultEffort =
            rDesc?.currentValue?.kind.case === "stringValue"
              ? rDesc.currentValue.kind.value
              : (rDesc?.choices.find((c) => c.isDefault)?.id ?? efforts[0] ?? "");
          return {
            instanceId: p.instanceId,
            model: m.slug,
            label: m.name || m.slug,
            reasoningEffort: defaultEffort || undefined,
            efforts,
            providerName: p.displayName || codingAgentTitle(p.instanceId),
            agent: p.driver || p.instanceId,
          };
        }),
      );
    return { ready, archived, turns, id: parent.sideChat?.sessionId ?? "", unread: sideChatUnread(parent.sideChat), models };
  }

  async openSideChat(parentId: string): Promise<string> {
    const info = this.sideChatInfo(parentId);
    if (!info?.ready || info.archived) throw new Error(L("Side chat is unavailable for this session."));
    const id = info.id || (await this.client.openSideChat(parentId)).session?.sessionId;
    if (!id || id === parentId) throw new Error(L("Side chat is unavailable for this session."));
    return id;
  }

  subscribeRichSessionDetail(
    machineId: string,
    sessionId: string,
    onUpdate: (detail: RichSessionDetailDto) => void,
    sideClosed?: (error?: string) => void,
  ): StreamHandle {
    let closed = false;
    const memCached = this.cachedProjections.get(sessionId);
    let currentProj: SessionProjection = memCached ?? create(SessionProjectionSchema, {});
    let innerHandle: StreamHandle | null = null;
    let resolvingFiles = false;
    let batchTimer: ReturnType<typeof setTimeout> | null = null;
    let pendingEvents: SessionEvent[] = [];

    let retry: ReturnType<typeof setTimeout> | undefined;
    let reconciling = false;
    let waitingFor = "";
    const offlineIds = () => queuedRunsOf(currentProj).map(r => r.runId).filter(id => id.startsWith("offline_"));
    let delay = 1000;
    const reconcileOfflineQueue = async () => {
      if (closed || reconciling) return;
      const snapshot = offlineIds();
      if (retry && waitingFor === snapshot.join("\n")) return;
      clearTimeout(retry);
      retry = undefined;
      if (!snapshot.length) return;
      reconciling = true;
      try {
        const outbox = await this.client.listOutbox({ machineId });
        if (closed) return;
        const pending = new Set(outbox.entries.map(e => "offline_" + e.commandId));
        const expired = new Set(snapshot.filter(id => !pending.has(id)));
        const latest = this.cachedProjections.get(sessionId) ?? currentProj;
        const queued = new Set(queuedRunsOf(latest).map(r => r.runId));
        const runs = latest.runs.filter(r => !queued.has(r.runId) || !expired.has(r.runId));
        if (runs.length !== latest.runs.length) {
          currentProj = { ...latest, runs };
          this.cachedProjections.set(sessionId, currentProj);
          emitCurrent();
          delay = 1000;
        }
      } catch {
        // A failed lookup says nothing about delivery.
      } finally {
        reconciling = false;
      }
      waitingFor = offlineIds().join("\n");
      if (!closed && waitingFor) {
        retry = setTimeout(() => {
          retry = undefined;
          void reconcileOfflineQueue();
        }, delay);
        delay = Math.min(15000, delay * 2);
      } else delay = 1000;
    };

    // A side panel follows a second stream without taking the main session's read tracker.
    let seen = 0;
    const trackRead = () => {
      const session = currentProj.session;
      if (!sideClosed) return this.readTracker.beginViewing(session);
      if (!session || !this.foreground) return;
      const turns = finishedTurns(session);
      if (turns <= Math.max(seen, session.seenTurns)) return;
      seen = turns;
      void this.client.markSessionsSeen({ sessions: [{ sessionId, turns }] }).catch(() => { seen = 0; });
    };
    if (sideClosed) this.markVisibleSideSeen = trackRead;

    const emitCurrent = () => {
      if (closed) return;
      void reconcileOfflineQueue();
      // Reuse only a settled snapshot while its inputs and relative time labels are unchanged.
      const providers = this.cachedProvidersByMachine.get(machineId);
      const files = this.resolvedFilesBySession.get(sessionId);
      const minute = Math.floor(Date.now() / 60000);
      const language = currentLanguage();
      const previous = this.lastDetail;
      if (previous?.projection === currentProj && previous.world === this.worldState &&
          previous.providers === providers && previous.files === files &&
          previous.minute === minute && previous.language === language) {
        onUpdate(previous.detail);
        return;
      }
      const detail = projectRichSessionDetail(currentProj, this.worldState, providers, files);
      this.lastDetail = currentProj.session?.status === SessionStatus.IDLE && !detail.pendingRequests.length
        ? { projection: currentProj, world: this.worldState, providers, files, minute, language, detail }
        : undefined;
      onUpdate(detail);
    };

    const scheduleResolveFiles = (onlySettled: boolean) => {
      if (resolvingFiles || closed) return;
      resolvingFiles = true;
      void this.resolveNewMarkdownFiles(machineId, sessionId, currentProj, onlySettled)
        .then((changed) => {
          resolvingFiles = false;
          if (changed && !closed) {
            emitCurrent();
          }
        })
        .catch((err: unknown) => {
          resolvingFiles = false;
          void err;
        });
    };

    // Instant paint from in-memory projection cache when available (0ms open).
    if (memCached && (memCached.session || memCached.items.length > 0)) {
      trackRead();
      emitCurrent();
    }

    if (!this.cachedProvidersByMachine.has(machineId)) {
      void this.client
        .listProviders({ machineId, projectId: currentProj.session?.projectId ?? "" })
        .then((res) => {
          this.cachedProvidersByMachine.set(machineId, res.providers);
          if (!closed && currentProj.session) {
            emitCurrent();
          }
        })
        .catch((err: unknown) => {
          // Optional provider labels when machine is offline
          void err;
        });
    }

    const flushBatch = () => {
      batchTimer = null;
      if (closed || pendingEvents.length === 0) {
        pendingEvents = [];
        return;
      }
      const batch = pendingEvents;
      pendingEvents = [];
      let sawSession = false;
      let sawSettledAssistant = false;
      let base = this.cachedProjections.get(sessionId) ?? currentProj;
      for (const ev of batch) {
        base = applySessionEvent(base, ev);
        if (ev.session) sawSession = true;
        if (ev.item && !ev.item.streaming && ev.item.kind === TurnItemKind.ASSISTANT_MESSAGE) {
          sawSettledAssistant = true;
        }
      }
      currentProj = base;
      this.cachedProjections.set(sessionId, currentProj);
      if (sawSession) trackRead();
      emitCurrent();
      if (sawSettledAssistant) scheduleResolveFiles(true);
    };

    void (async () => {
      try {
        // Stage 1: local SQLite cache (<10ms) before any remote round-trip.
        if (!currentProj.session || currentProj.items.length === 0) {
          try {
            const cachedRes = await this.client.getSession({
              machineId,
              sessionId,
              cachedOnly: true,
              compact: true,
              itemLimit: SESSION_PAGE_ITEM_LIMIT,
            });
            if (closed) return;
            if (cachedRes.projection && (cachedRes.projection.session || cachedRes.projection.items.length > 0)) {
              currentProj = cachedRes.projection;
              this.cachedProjections.set(sessionId, currentProj);
              trackRead();
              emitCurrent();
            }
          } catch {
            // Cache miss falls through to remote GetSession
          }
        }

        // Stage 2: skip remote GetSession when local cache already matches Watch's lastEventSeq and is settled.
        const curSeq = currentProj.session?.progress?.lastEventSeq ?? 0n;
        const listed = this.worldState.sessions.find((s) => s.sessionId === sessionId);
        const targetSeq = listed?.progress?.lastEventSeq ?? 0n;
        const staleStream = currentProj.items.some((it) => it.streaming);
        const worldCurrent = this.isDemo || (this.worldState.loaded && this.worldState.status?.relayConnected === true);
        const needsSnapshot =
          !currentProj.session ||
          currentProj.items.length === 0 ||
          !worldCurrent ||
          targetSeq > curSeq ||
          staleStream;

        if (needsSnapshot) {
          const res = await this.client.getSession({
            machineId,
            sessionId,
            compact: true,
            itemLimit: SESSION_PAGE_ITEM_LIMIT,
          });
          if (closed) return;
          if (res.projection) {
            currentProj = mergeSessionProjectionPage(
              this.cachedProjections.get(sessionId) ?? currentProj,
              res.projection,
              0n,
            ).projection;
            this.cachedProjections.set(sessionId, currentProj);
            trackRead();
            emitCurrent();
            scheduleResolveFiles(false);
          }
        } else {
          scheduleResolveFiles(false);
        }

        if (closed) return;
        const afterSeq = currentProj.items.length === 0 ? 0n : (currentProj.session?.progress?.lastEventSeq ?? 0n);
        innerHandle = this.client.subscribeSession(
          { machineId, sessionId, afterSeq },
          (ev: SessionEvent) => {
            if (closed) return;
            pendingEvents.push(ev);
            if (batchTimer === null) {
              // Emit first burst promptly and pace subsequent bursts at 80ms (matching Android STREAM_PACE_MS).
              if (pendingEvents.length === 1) {
                flushBatch();
                batchTimer = setTimeout(flushBatch, STREAM_BATCH_PACE_MS);
              } else {
                batchTimer = setTimeout(flushBatch, STREAM_BATCH_PACE_MS);
              }
            }
          },
          (err: string) => {
            if (!closed) sideClosed?.(err);
          },
        );
      } catch (err: unknown) {
        const msg = err instanceof Error ? err.message : String(err);
        if (!closed) sideClosed?.(msg);
      }
    })();

    return {
      close: () => {
        if (closed) return;
        closed = true;
        if (batchTimer !== null) {
          clearTimeout(batchTimer);
          batchTimer = null;
        }
        pendingEvents = [];
        clearTimeout(retry);
        if (!sideClosed) this.readTracker.stopViewing();
        if (this.markVisibleSideSeen === trackRead) this.markVisibleSideSeen = undefined;
        innerHandle?.close();
        innerHandle = null;
      },
    };
  }

  async sendRichMessage(
    machineId: string,
    sessionId: string,
    text: string,
    attachments?: AttachmentRefDto[],
    quotes?: MessageQuoteDto[],
    interactionMode?: string,
    runtimeMode?: string,
    sideModel?: SideModelDto,
    intent?: string,
  ): Promise<void> {
    let dispatchIntent = DispatchIntent.UNSPECIFIED;
    const normIntent = (intent ?? "").trim().toLowerCase();
    if (normIntent === "queue") dispatchIntent = DispatchIntent.QUEUE;
    else if (normIntent === "steer") dispatchIntent = DispatchIntent.STEER;
    else if (normIntent === "fresh_context") dispatchIntent = DispatchIntent.FRESH_CONTEXT;
    else if (normIntent === "start") dispatchIntent = DispatchIntent.START;
    else if (normIntent === "auto") dispatchIntent = DispatchIntent.AUTO;
    const protoAtts = (attachments ?? []).map((a) =>
      create(AttachmentRefSchema, {
        blobSha256: a.blobSha256,
        name: a.name,
        mimeType: a.mimeType,
        sizeBytes: BigInt(Math.max(0, Math.trunc(a.sizeBytes))),
      }),
    );
    const protoQuotes = (quotes ?? []).map((q) =>
      create(MessageQuoteSchema, {
        itemId: q.itemId,
        own: q.own,
        text: q.text,
        partial: q.partial,
        note: q.note,
        mark: q.mark,
        side: q.side === true,
      }),
    );
    const sideModelOptions: Record<string, ReturnType<typeof create<typeof OptionValueSchema>>> = {};
    if (sideModel?.reasoningEffort && sideModel.reasoningEffort.length > 0) {
      sideModelOptions.reasoning_effort = create(OptionValueSchema, {
        kind: { case: "stringValue", value: sideModel.reasoningEffort },
      });
    }
    await this.client.dispatchMessage({
      machineId,
      sessionId,
      text,
      attachments: protoAtts,
      ...(sideModel
        ? {
            modelSelection: {
              instanceId: sideModel.instanceId,
              model: sideModel.model,
              ...(Object.keys(sideModelOptions).length > 0 ? { options: sideModelOptions } : {}),
            },
          }
        : {}),
      quotes: protoQuotes,
      interactionMode: parseInteractionModeString(interactionMode),
      runtimeMode: parseRuntimeModeString(runtimeMode),
      ...(dispatchIntent !== DispatchIntent.UNSPECIFIED ? { intent: dispatchIntent } : {}),
    });
  }

  async downloadBlobBytes(machineId: string, sessionId: string, blobSha256: string): Promise<Uint8Array> {
    const isShared = isSharedSession(this.worldState, sessionId);
    const res = await wrapSessionFileAccess(isShared, () =>
      this.client.downloadBlob({ machineId, sessionId, blobSha256 }),
    );
    return res.data;
  }

  async readWholeSessionFileBytes(
    machineId: string,
    sessionId: string,
    runId: string,
    path: string,
  ): Promise<Uint8Array> {
    const isShared = isSharedSession(this.worldState, sessionId);
    const chunkSize = 1024 * 1024;
    const maxBytes = 64 * 1024 * 1024;
    const chunks: Uint8Array[] = [];
    let offset = 0;
    while (offset < maxBytes) {
      const res = await wrapSessionFileAccess(isShared, () =>
        this.client.readFileBytes({
          machineId,
          sessionId,
          runId,
          path,
          offset: BigInt(offset),
          length: chunkSize,
        }),
      );
      if (res.data.byteLength === 0) break;
      chunks.push(res.data);
      offset += res.data.byteLength;
      const total = Number(res.size);
      if ((total > 0 && offset >= total) || res.data.byteLength < chunkSize) {
        break;
      }
    }
    return concatBytes(...chunks);
  }

  async readSessionFileDetail(
    machineId: string,
    sessionId: string,
    runId: string,
    path: string,
  ): Promise<SessionFileDetailDto> {
    const res = await wrapSessionFileAccess(isSharedSession(this.worldState, sessionId), () =>
      this.client.readFile({ machineId, sessionId, runId, path }),
    );
    let kind = "text";
    if (res.kind === FileContentKind.IMAGE) kind = "image";
    else if (res.kind === FileContentKind.BINARY) kind = "binary";
    else if (res.kind === FileContentKind.TOO_LARGE) kind = "too_large";

    let nowState = "";
    if (res.now === FileNow.SAME) nowState = "same";
    else if (res.now === FileNow.CHANGED) nowState = "changed";
    else if (res.now === FileNow.GONE) nowState = "gone";
    else if (res.now === FileNow.UNKNOWN) nowState = "unknown";

    return {
      path: res.path || path,
      sizeBytes: Number(res.size),
      kind,
      viewKind: fileView(res.path || path),
      hash: res.hash,
      text: res.text,
      encoding: res.encoding,
      imageBase64: res.image.byteLength > 0 ? base64Encode(res.image) : "",
      mimeType: res.mimeType,
      turn: res.turn,
      nowState,
      folder: res.folder,
    };
  }

  async listSessionDirectory(
    machineId: string,
    sessionId: string,
    dir: string,
    runId?: string,
  ): Promise<SessionFolderViewDto> {
    const res = await wrapSessionFileAccess(isSharedSession(this.worldState, sessionId), () =>
      this.client.listFiles({ machineId, sessionId, dir, runId: runId ?? "" }),
    );
    const baseDir = (res.dir || dir).replace(/\/+$/, "");
    const prefix = baseDir.length > 0 ? `${baseDir}/` : "";
    return {
      dir: res.dir,
      folder: res.folder,
      folderGone: res.folderGone,
      truncated: res.truncated,
      turn: res.turn,
      entries: res.entries.map((e) => ({
        name: e.name,
        path: e.name.includes("/") ? e.name : `${prefix}${e.name}`,
        isDir: e.dir,
        isLink: e.link,
        isCopy: e.copy,
        sizeBytes: Number(e.size),
      })),
    };
  }

  async loadGroupedSessionDiff(
    machineId: string,
    sessionId: string,
    runId?: string,
    query?: string,
  ): Promise<GroupedChangesViewDto> {
    let checkpointId = "";
    let turn = 0;
    if (runId && runId.trim().length > 0) {
      const clean = runId.trim();
      const cached = this.cachedProjections.get(sessionId);
      const cp = cached?.checkpoints.find((c) => c.runId === clean || c.checkpointId === clean);
      if (cp) {
        checkpointId = cp.checkpointId;
      } else if (/^\d+$/.test(clean)) {
        turn = Number.parseInt(clean, 10);
      } else {
        checkpointId = clean;
      }
    }
    const res = await this.client.getDiff({
      machineId,
      sessionId,
      ...(checkpointId ? { checkpointId } : {}),
      ...(turn > 0 ? { turn } : {}),
    });
    const grouped = projectGroupedChanges(res.diff, query ?? "");
    let ins = 0;
    let del = 0;
    for (const f of grouped.files) {
      ins += f.insertions;
      del += f.deletions;
    }
    return {
      rawDiff: res.diff,
      filesChanged: res.stat?.filesChanged || grouped.files.length,
      insertions: res.stat?.insertions || ins,
      deletions: res.stat?.deletions || del,
      truncated: res.truncated,
      baseCommit: res.baseCommit,
      headCommit: res.headCommit,
      files: grouped.files,
      byDir: grouped.byDir,
    };
  }

  async manageSessionQueue(
    machineId: string,
    sessionId: string,
    operation: string,
    runId?: string,
    beforeRunId?: string,
    text?: string,
    attachments?: AttachmentRefDto[],
  ): Promise<void> {
    let op = QueueOperation.UNSPECIFIED;
    switch (operation.trim().toLowerCase()) {
      case "edit":
        op = QueueOperation.EDIT;
        break;
      case "reorder":
        op = QueueOperation.REORDER;
        break;
      case "cancel":
        op = QueueOperation.CANCEL;
        break;
      case "steer":
      case "promote":
      case "promote_to_steer":
        op = QueueOperation.PROMOTE_TO_STEER;
        break;
      case "resume":
      case "resume_queue":
        op = QueueOperation.RESUME_QUEUE;
        break;
      default:
        op = QueueOperation.UNSPECIFIED;
        break;
    }
    const protoAtts = (attachments ?? []).map((a) =>
      create(AttachmentRefSchema, {
        blobSha256: a.blobSha256,
        name: a.name,
        mimeType: a.mimeType,
        sizeBytes: BigInt(Math.max(0, Math.trunc(a.sizeBytes))),
      }),
    );
    await this.client.manageQueue({
      machineId,
      sessionId,
      operation: op,
      runId: runId ?? "",
      beforeRunId: beforeRunId ?? "",
      text: text ?? "",
      attachments: protoAtts,
    });
  }

  async stopSessionBackgroundTask(machineId: string, sessionId: string, taskId?: string): Promise<void> {
    await this.client.stopBackgroundTask({
      machineId,
      sessionId,
      taskId: taskId ?? "",
    });
  }

  async answerMultiStepQuestions(
    machineId: string,
    sessionId: string,
    requestId: string,
    answers: QuestionStepAnswerInputDto[],
    secretValue?: string,
    decline?: boolean,
  ): Promise<void> {
    const protoAnswers: Record<string, ReturnType<typeof create<typeof QuestionAnswerSchema>>> = {};
    for (const ans of answers) {
      if (!ans.itemId) continue;
      protoAnswers[ans.itemId] = create(QuestionAnswerSchema, {
        selectedOptions: [...ans.selectedOptions],
        customText: ans.customText,
      });
    }
    const isDeclined = decline === true;
    await this.client.respondRuntimeRequest({
      machineId,
      sessionId,
      requestId,
      decision: isDeclined ? ApprovalDecision.DECLINE : ApprovalDecision.ACCEPT_ONCE,
      answers: protoAnswers,
      secretValue: secretValue ?? "",
      decline: isDeclined,
    });
  }

  async decideRuntimeApproval(
    machineId: string,
    sessionId: string,
    requestId: string,
    decision: string,
    feedback?: string,
  ): Promise<void> {
    const norm = decision.trim().toLowerCase();
    if (norm === "revise_plan" || norm === "plan_revise") {
      await this.client.respondRuntimeRequest({
        machineId,
        sessionId,
        requestId,
        approvePlan: false,
        decline: false,
        decision: ApprovalDecision.UNSPECIFIED,
        feedback: feedback ?? "",
      });
      return;
    }
    let protoDecision = ApprovalDecision.DECLINE;
    let approvePlan = false;
    if (norm === "accept_for_session" || norm === "session" || norm === "always") {
      protoDecision = ApprovalDecision.ACCEPT_FOR_SESSION;
    } else if (norm === "accept_once" || norm === "once" || norm === "approve") {
      protoDecision = ApprovalDecision.ACCEPT_ONCE;
    } else if (norm === "approve_plan" || norm === "plan_accept") {
      protoDecision = ApprovalDecision.ACCEPT_ONCE;
      approvePlan = true;
    } else if (norm === "cancel_turn" || norm === "cancel") {
      protoDecision = ApprovalDecision.CANCEL_TURN;
    }
    await this.client.respondRuntimeRequest({
      machineId,
      sessionId,
      requestId,
      decision: protoDecision,
      approvePlan,
      decline: protoDecision === ApprovalDecision.DECLINE,
      feedback: feedback ?? "",
    });
  }

  async updateSessionConfig(
    machineId: string,
    sessionId: string,
    title?: string,
    providerId?: string,
    modelSlug?: string,
    reasoningEffort?: string,
    runtimeMode?: string,
    addMemberProjectIds?: string[],
  ): Promise<void> {
    let modelSelection: ReturnType<typeof create<typeof ModelSelectionSchema>> | undefined;
    if ((providerId && providerId.length > 0) || (modelSlug && modelSlug.length > 0)) {
      const options: Record<string, ReturnType<typeof create<typeof OptionValueSchema>>> = {};
      if (reasoningEffort && reasoningEffort.length > 0) {
        options.reasoning_effort = create(OptionValueSchema, {
          kind: { case: "stringValue", value: reasoningEffort },
        });
      }
      modelSelection = create(ModelSelectionSchema, {
        instanceId: providerId ?? "",
        model: modelSlug ?? "",
        options,
      });
    }
    const rm = parseRuntimeModeString(runtimeMode);
    await this.client.updateSession({
      machineId,
      sessionId,
      ...(title !== undefined ? { title } : {}),
      ...(modelSelection ? { modelSelection } : {}),
      ...(rm !== RuntimeMode.UNSPECIFIED ? { runtimeMode: rm } : {}),
      ...(addMemberProjectIds && addMemberProjectIds.length > 0 ? { addMemberProjectIds } : {}),
    });
  }

  async rewindToCheckpoint(
    machineId: string,
    sessionId: string,
    checkpointId: string,
    mode: string,
  ): Promise<void> {
    const norm = mode.trim().toLowerCase();
    let rewindMode = RewindMode.CONVERSATION_AND_CODE;
    let restoreFiles = true;
    if (norm === "conversation_only" || norm === "conversation") {
      rewindMode = RewindMode.CONVERSATION_ONLY;
      restoreFiles = false;
    } else if (norm === "code_only" || norm === "code") {
      rewindMode = RewindMode.CODE_ONLY;
      restoreFiles = true;
    }
    await this.client.rollbackCheckpoint({
      machineId,
      sessionId,
      checkpointId,
      restoreFiles,
      mode: rewindMode,
      interruptActive: true,
    });
  }

  async listImportableCliSessions(
    machineId: string,
    instanceId: string,
    query?: string,
    folder?: string,
  ): Promise<ImportableSessionsViewDto> {
    const res = await this.client.listImportableSessions({
      machineId,
      instanceId,
      query: query ?? "",
      folder: folder ?? "",
      limit: 50,
    });
    return {
      sessions: res.sessions.map(mapImportableSession),
      folders: res.folders.map((f) => ({
        path: f.path,
        name: f.name,
        projectId: f.projectId,
        temporary: f.temporary,
        missing: f.missing,
        count: f.count,
        imported: f.imported,
        updatedAtSec: Number(f.updatedAt?.seconds ?? 0n),
        sessions: f.sessions.map(mapImportableSession),
      })),
      total: res.total,
      capped: res.capped,
      autoImport: res.autoImport,
    };
  }

  async importCliSessions(
    machineId: string,
    instanceId: string,
    nativeIds: string[],
    folder?: string,
  ): Promise<ImportJobDto> {
    const cleanFolder = folder ?? "";
    const matchedProj = cleanFolder
      ? this.worldState.projects.find((p) => p.machineId === machineId && p.path === cleanFolder)
      : undefined;
    const item = create(ImportItemSchema, {
      folder: cleanFolder,
      projectId: matchedProj?.projectId ?? "",
      wholeFolder: nativeIds.length === 0 && cleanFolder.length > 0,
      nativeIds,
    });
    const res = await this.client.importSessions({
      machineId,
      instanceId,
      items: [item],
    });
    return mapImportJob(res.job);
  }

  async pollImportJob(machineId: string, jobId: string): Promise<ImportJobDto> {
    const job = await this.client.getImportJob({ machineId, jobId });
    return mapImportJob(job);
  }

  async stopCliImportJob(machineId: string, jobId: string): Promise<void> {
    await this.client.stopImportJob({ machineId, jobId });
  }

  async setCliAutoImport(machineId: string, instanceId: string, enabled: boolean): Promise<void> {
    await this.client.setAutoImport({ machineId, instanceId, enabled });
  }

  // --- Legacy v1 Session Methods (100% Backward Compatible) ---

  async loadSessionDetail(machineId: string, sessionId: string): Promise<SessionDetailDto> {
    const res = await this.client.getSession({ machineId, sessionId });
    const proj = res.projection ?? create(SessionProjectionSchema, {});
    this.cachedProjections.set(sessionId, proj);
    return mapProjection(proj, this.machineNames(), this.readTracker.unreadIds(this.worldState.sessions));
  }

  subscribeSessionDetail(
    machineId: string,
    sessionId: string,
    onUpdate: (detail: SessionDetailDto) => void,
  ): StreamHandle {
    let currentProj: SessionProjection = create(SessionProjectionSchema, {});
    let refreshTimer: ReturnType<typeof setTimeout> | null = null;

    const triggerRefresh = () => {
      if (refreshTimer) return;
      refreshTimer = setTimeout(() => {
        refreshTimer = null;
        void this.client
          .getSession({ machineId, sessionId })
          .then((res) => {
            if (res.projection) {
              currentProj = res.projection;
              this.cachedProjections.set(sessionId, currentProj);
              onUpdate(
                mapProjection(
                  currentProj,
                  this.machineNames(),
                  this.readTracker.unreadIds(this.worldState.sessions),
                ),
              );
            }
          })
          .catch((err: unknown) => {
            // Transient stream refresh errors are surfaced via session status
            void err;
          });
      }, 80);
    };

    triggerRefresh();
    const handle = this.client.subscribeSession(
      { machineId, sessionId, afterSeq: 0n },
      (_ev: SessionEvent) => {
        triggerRefresh();
      },
      () => {
        if (refreshTimer) {
          clearTimeout(refreshTimer);
          refreshTimer = null;
        }
      },
    );
    return {
      close: () => {
        if (refreshTimer) {
          clearTimeout(refreshTimer);
          refreshTimer = null;
        }
        handle.close();
      },
    };
  }

  async createNewSession(
    machineId: string,
    projectId: string,
    agent: string,
    model: string,
    title: string,
    initialPrompt: string,
  ): Promise<SessionCardDto> {
    const res = await this.client.startSession({
      machineId,
      projectId,
      title,
      initialPrompt,
      runtimeMode: RuntimeMode.AUTO,
      modelSelection: create(ModelSelectionSchema, { instanceId: agent, model }),
    });
    const s = res.session;
    if (s) {
      this.worldState = {
        ...this.worldState,
        sessions: mergeSessions(this.worldState.sessions, [s]),
      };
      return mapSession(s, this.machineNames(), this.readTracker.unreadIds(this.worldState.sessions));
    }
    throw new Error("StartSession returned empty session");
  }

  async sendMessage(machineId: string, sessionId: string, text: string): Promise<void> {
    await this.client.dispatchMessage({ machineId, sessionId, text });
  }

  async interruptSession(machineId: string, sessionId: string, force: boolean = false): Promise<void> {
    await this.client.interruptSession({ machineId, sessionId, force });
  }

  async addSessionRepository(machineId: string, sessionId: string, projectId: string): Promise<void> {
    await this.client.updateSession({
      machineId,
      sessionId,
      addMemberProjectIds: [projectId],
    });
  }

  getSessionAddableProjectIds(machineId: string, projectId: string, sessionId: string): string[] {
    const session = this.worldState.sessions.find((s) => s.sessionId === sessionId);
    if (!session) return [];
    const have = new Set<string>((session.workspaceStrategy?.members ?? []).map((m) => m.projectId));
    const group = this.worldState.projects.find(
      (p) => p.machineId === machineId && p.projectId === projectId && isProjectGroup(p),
    );
    if (!group) return [];
    return group.members.map((m) => m.projectId).filter((id) => id.length > 0 && !have.has(id));
  }

  async answerQuestion(
    machineId: string,
    sessionId: string,
    requestId: string,
    itemId: string,
    selectedOptions: readonly string[],
    customText: string = "",
  ): Promise<void> {
    const answers: Record<string, ReturnType<typeof create<typeof QuestionAnswerSchema>>> = {};
    if (itemId.length > 0) {
      answers[itemId] = create(QuestionAnswerSchema, {
        selectedOptions: [...selectedOptions],
        customText,
      });
    }
    await this.client.respondRuntimeRequest({
      machineId,
      sessionId,
      requestId,
      decision: ApprovalDecision.ACCEPT_ONCE,
      answers,
    });
  }

  async decideApproval(
    machineId: string,
    sessionId: string,
    requestId: string,
    approve: boolean,
    feedback: string = "",
  ): Promise<void> {
    await this.client.respondRuntimeRequest({
      machineId,
      sessionId,
      requestId,
      decision: approve ? ApprovalDecision.ACCEPT_ONCE : ApprovalDecision.DECLINE,
      feedback,
    });
  }

  async setSessionPinned(machineId: string, sessionId: string, pinned: boolean): Promise<void> {
    await this.client.updateSession({ machineId, sessionId, pinned, hasPinned: true });
  }

  async setSessionArchived(machineId: string, sessionId: string, archived: boolean): Promise<void> {
    await this.client.updateSession({ machineId, sessionId, archived, hasArchived: true });
  }

  async deleteSession(machineId: string, sessionId: string): Promise<void> {
    await this.client.deleteSession(machineId, sessionId);
    this.cachedProjections.delete(sessionId);
    this.resolvedFilesBySession.delete(sessionId);
  }

  async loadSessionDiff(machineId: string, sessionId: string): Promise<DiffFile[]> {
    const res = await this.client.getDiff({ machineId, sessionId });
    return parseUnifiedDiff(res.diff);
  }

  async getCheckpointDiffStat(
    machineId: string,
    sessionId: string,
    checkpointId: string,
  ): Promise<CheckpointDiffStatDto> {
    const res = await this.client.getDiff({
      machineId,
      sessionId,
      checkpointId,
      statOnly: true,
    });
    return {
      filesChanged: res.stat?.filesChanged ?? 0,
      insertions: res.stat?.insertions ?? 0,
      deletions: res.stat?.deletions ?? 0,
    };
  }

  async listWorkspaceFiles(machineId: string, sessionId: string, dir: string = ""): Promise<FileEntryDto[]> {
    const res = await this.client.listFiles({ machineId, sessionId, dir });
    const prefix = dir.length > 0 ? `${dir.replace(/\/+$/, "")}/` : "";
    return res.entries.map((e) => ({
      name: e.name,
      path: e.name.includes("/") ? e.name : `${prefix}${e.name}`,
      isDir: e.dir,
      sizeBytes: Number(e.size),
    }));
  }

  async readWorkspaceFile(machineId: string, sessionId: string, path: string): Promise<FileContentDto> {
    const res = await this.client.readFile({ machineId, sessionId, path });
    return {
      path: res.path,
      isBinary: res.kind === FileContentKind.BINARY,
      sizeBytes: Number(res.size),
      text: res.text,
    };
  }

  async rollbackToCheckpoint(
    machineId: string,
    sessionId: string,
    checkpointId: string,
    restoreFiles: boolean,
  ): Promise<void> {
    await this.client.rollbackCheckpoint({ machineId, sessionId, checkpointId, restoreFiles });
  }

  async forkFromTurn(machineId: string, sessionId: string, turnOrdinal: number, title: string): Promise<string> {
    const res = await this.client.forkSession({
      machineId,
      sourceSessionId: sessionId,
      ...(turnOrdinal > 0 ? { beforeRunOrdinal: turnOrdinal } : {}),
      title,
    });
    if (res.session) {
      this.worldState = {
        ...this.worldState,
        sessions: mergeSessions(this.worldState.sessions, [res.session]),
      };
    }
    return res.session?.sessionId ?? "";
  }

  async createSessionShareLink(sessionId: string, machineId: string, collaborator: boolean): Promise<string> {
    const res = await this.client.createShareInvite({
      sessionId,
      machineId,
      role: collaborator ? ShareRole.COLLABORATOR : ShareRole.OBSERVER,
    });
    return res.link;
  }

  runWorkspaceShell(
    machineId: string,
    sessionId: string,
    command: string,
    onOutput: (ev: WorkspaceShellOutput) => void,
  ): StreamHandle {
    let exitCode = 0;
    let timedOut = false;
    let truncated = false;
    let durationMs = 0;
    return this.client.runCommand(
      { machineId, sessionId, command },
      (ev) => {
        if (ev.outputDelta.length > 0) {
          onOutput({
            chunk: ev.outputDelta,
            done: false,
            exitCode: 0,
            timedOut: false,
            truncated: ev.truncated,
            durationMs: 0,
            errorMessage: "",
          });
        }
        if (ev.done) {
          exitCode = ev.exitCode;
          timedOut = ev.timedOut;
          truncated = ev.truncated;
          durationMs = Number(ev.durationMs);
        }
      },
      (err) => {
        onOutput({
          chunk: "",
          done: true,
          exitCode,
          timedOut,
          truncated,
          durationMs,
          errorMessage: err,
        });
      },
    );
  }

  // --- Migration, Collaboration & Web Publish ---

  startSessionMigrationStream(
    params: StartMigrationParamsDto,
    onProgress: (prog: MigrationProgressDto) => void,
    onEnd: (err: string) => void,
  ): StreamHandle {
    let runningPolicy = MigrationRunningPolicy.UNSPECIFIED;
    const normPol = (params.runningPolicy ?? "").trim().toLowerCase();
    if (normPol === "wait_turn_end" || normPol === "wait") {
      runningPolicy = MigrationRunningPolicy.WAIT_TURN_END;
    } else if (normPol === "interrupt_now" || normPol === "interrupt") {
      runningPolicy = MigrationRunningPolicy.INTERRUPT_NOW;
    }

    const targetModel =
      params.targetProviderId || params.targetModelSlug
        ? create(ModelSelectionSchema, {
            instanceId: params.targetProviderId ?? "",
            model: params.targetModelSlug ?? "",
          })
        : undefined;

    const migId = params.migrationId || newCommandId();
    return this.client.migrateSession(
      {
        migrationId: migId,
        sourceSessionId: params.sourceSessionId,
        targetMachineId: params.targetMachineId,
        targetProjectId: params.targetProjectId ?? "",
        ...(targetModel ? { targetModel } : {}),
        runningPolicy,
        queuedPrompt: params.queuedPrompt ?? "",
        excludePaths: params.excludePaths ?? [],
        allowLargeTransfer: params.allowLargeTransfer === true,
        mobileInitiator: true,
      },
      (prog) => {
        onProgress(mapMigrationProgress(prog));
      },
      onEnd,
    );
  }

  async cancelMigration(migrationId: string): Promise<void> {
    await this.client.cancelSessionMigration(migrationId);
  }

  async abortPendingMigration(machineId: string, sessionId: string, migrationId?: string): Promise<void> {
    const sess = this.worldState.sessions.find((s) => s.sessionId === sessionId);
    const migId = migrationId || sess?.lineage?.pendingMigrationId || "";
    void machineId;
    await this.client.abortSessionMigration({
      sessionId,
      migrationId: migId,
    });
  }

  async syncIgnoredMigrationFiles(
    machineId: string,
    sessionId: string,
    fromMachineId: string,
    fromSessionId: string,
  ): Promise<number> {
    const cached = this.cachedProjections.get(sessionId);
    const migItem = cached?.items.findLast(
      (it) =>
        it.kind === TurnItemKind.ENVIRONMENT_MIGRATION &&
        (!fromSessionId || it.migration?.fromSessionId === fromSessionId),
    );
    const paths = migItem?.migration?.skippedIgnoredFiles ?? [];
    const res = await this.client.syncMigrationIgnoredFiles({
      machineId,
      sessionId,
      fromMachineId,
      fromSessionId,
      paths: [...paths],
    });
    return res.syncedCount;
  }

  async setOwnerAccountName(name: string): Promise<void> {
    await this.client.setAccountName(name.trim());
  }

  getSharingOverview(): SharingOverviewDto {
    const sh = this.worldState.sharing;
    const names = this.machineNames();
    return {
      available: sh?.available === true,
      byEmail: sh?.byEmail === true,
      accountName: sh?.accountName ?? "",
      accountEmail: sh?.accountEmail ?? "",
      outdatedMachineIds: [...(sh?.outdatedMachineIds ?? [])],
      sharesCount: sh?.shares.length ?? 0,
      requests: (sh?.requests ?? []).map((r) => {
        const sess = this.worldState.sessions.find((s) => s.sessionId === r.sessionId);
        return {
          offerId: r.offerId,
          ownerId: r.requester?.ownerId ?? "",
          name: r.requester?.name || r.requester?.accountHint || sessionsL("Someone"),
          avatarUrl: r.requester?.avatarUrl ?? "",
          accountHint: r.requester?.accountHint ?? "",
          email: r.email,
          role: formatShareRoleString(r.role),
          here: r.here,
          expiresAtSec: Number(r.expiresAt?.seconds ?? 0n),
          sessionId: r.sessionId,
          machineId: r.machineId,
          sessionTitle: sess ? displayTitle(sess) : r.sessionId.slice(0, 12),
        };
      }),
      sharedWithMe: (sh?.sharedWithMe ?? []).map((s) => ({
        shareId: s.shareId,
        sessionId: s.sessionId,
        projectId: s.session?.projectId ?? "",
        machineId: s.machineId,
        machineName: s.machineName || names[s.machineId] || s.machineId.slice(0, 12),
        online: s.online,
        machineOnline: s.online === true,
        sharerName: s.sharer?.name || s.sharer?.accountHint || sessionsL("Someone"),
        sharerAvatarUrl: s.sharer?.avatarUrl ?? "",
        role: formatShareRoleString(s.role),
        title: s.session ? displayTitle(s.session) : s.sessionId.slice(0, 12),
      })),
      pendingAccepted: (sh?.pending ?? []).map((p) => ({
        offerId: p.offerId,
        sharerName: p.sharer?.name || p.sharer?.accountHint || sessionsL("Someone"),
        createdAtSec: Number(p.createdAt?.seconds ?? 0n),
        expiresAtSec: Number(p.expiresAt?.seconds ?? 0n),
      })),
      invitesForMe: (sh?.invitesForMe ?? []).map((inv) => ({
        offerId: inv.offerId,
        sharerName: inv.sharer?.name || inv.sharer?.accountHint || sessionsL("Someone"),
        sharerAvatarUrl: inv.sharer?.avatarUrl ?? "",
        link: inv.link,
        expiresAtSec: Number(inv.expiresAt?.seconds ?? 0n),
      })),
    };
  }

  async createCollaboratorInviteLink(machineId: string, sessionId: string, role: string): Promise<string> {
    const res = await this.client.createShareInvite({
      machineId,
      sessionId,
      role: parseShareRoleString(role),
    });
    return res.link;
  }

  async inviteCollaboratorByEmail(
    machineId: string,
    sessionId: string,
    email: string,
    role: string,
  ): Promise<boolean> {
    try {
      const res = await this.client.inviteShareByEmail({
        machineId,
        sessionId,
        email: email.trim(),
        role: parseShareRoleString(role),
      });
      return !res.already;
    } catch (err) {
      throw mappedError(err, emailErrorText(err));
    }
  }

  async previewShareInviteLink(link: string): Promise<ShareInvitePreviewDto> {
    const clean = link.trim();
    try {
      const res = await this.client.previewShareInvite(clean);
      return {
        link: clean,
        sharerOwnerId: res.sharer?.ownerId ?? "",
        sharerName: res.sharer?.name || res.sharer?.accountHint || "",
        sharerAvatarUrl: res.sharer?.avatarUrl ?? "",
        expiresAtSec: Number(res.expiresAt?.seconds ?? 0n),
      };
    } catch (err) {
      throw mappedError(err, inviteErrorText(err));
    }
  }

  async acceptShareInviteLink(link: string): Promise<string> {
    try {
      const res = await this.client.acceptShareInvite(link.trim());
      return res.sharer?.name || res.sharer?.accountHint || res.sharerName || "";
    } catch (err) {
      throw mappedError(err, inviteErrorText(err));
    }
  }

  async decideShareRequest(offerId: string, approve: boolean): Promise<void> {
    if (approve) {
      await this.client.approveShareRequest(offerId);
    } else {
      await this.client.declineShareRequest(offerId);
    }
  }

  async changeCollaboratorRole(shareId: string, role: string): Promise<boolean> {
    const res = await this.client.changeShare({
      shareId,
      role: parseShareRoleString(role),
    });
    return res.applied;
  }

  async revokeCollaboratorShare(shareId: string): Promise<void> {
    await this.client.revokeShare(shareId);
  }

  async leaveSharedSession(shareId: string): Promise<void> {
    await this.client.dropShare(shareId);
  }

  async actOnProposal(
    machineId: string,
    sessionId: string,
    proposalId: string,
    revision: number,
    action: string,
    editedText?: string,
    editedAttachments?: AttachmentRefDto[],
    editedQuotes?: MessageQuoteDto[],
  ): Promise<void> {
    const buildEdit = (
      text: string,
      attachments?: AttachmentRefDto[],
      quotes?: MessageQuoteDto[],
    ) =>
      create(MessageEditSchema, {
        text,
        attachments: (attachments ?? []).map((a) =>
          create(AttachmentRefSchema, {
            blobSha256: a.blobSha256,
            name: a.name,
            mimeType: a.mimeType,
            sizeBytes: BigInt(Math.max(0, Math.trunc(a.sizeBytes))),
          }),
        ),
        quotes: (quotes ?? []).map((q) =>
          create(MessageQuoteSchema, {
            itemId: q.itemId,
            own: q.own,
            text: q.text,
            partial: q.partial,
            note: q.note,
            mark: q.mark,
            side: q.side === true,
          }),
        ),
      });
    const norm = action.trim().toLowerCase();
    if (norm === "send" || norm === "approve") {
      let effectiveRev = revision;
      if (editedText !== undefined) {
        const edited = await this.client.updateProposal({
          machineId,
          sessionId,
          proposalId,
          revision,
          change: {
            case: "edit",
            value: buildEdit(editedText, editedAttachments, editedQuotes),
          },
        });
        effectiveRev = edited.proposal?.revision ?? revision + 1;
      }
      await this.client.resolveProposal({
        machineId,
        sessionId,
        proposalId,
        revision: effectiveRev,
        send: true,
      });
      return;
    }
    if (norm === "decline" || norm === "reject") {
      await this.client.resolveProposal({
        machineId,
        sessionId,
        proposalId,
        revision,
        send: false,
      });
      return;
    }
    if (norm === "edit") {
      await this.client.updateProposal({
        machineId,
        sessionId,
        proposalId,
        revision,
        change: {
          case: "edit",
          value: buildEdit(editedText ?? "", editedAttachments, editedQuotes),
        },
      });
      return;
    }
    if (norm === "withdraw") {
      await this.client.updateProposal({
        machineId,
        sessionId,
        proposalId,
        revision,
        change: { case: "withdraw", value: true },
      });
      return;
    }
    if (norm === "acknowledge") {
      await this.client.updateProposal({
        machineId,
        sessionId,
        proposalId,
        revision,
        change: { case: "acknowledge", value: true },
      });
    }
  }

  async publishOrUpdateWebPage(
    sessionId: string,
    publicMode: boolean,
  ): Promise<SessionPublishInfoDto | null> {
    try {
      const res = await this.client.publishSession({
        sessionId,
        mode: publicMode ? PublishMode.PUBLIC : PublishMode.PEOPLE,
      });
      return mapPublishedSessionDto(res.session, this.worldState);
    } catch (err) {
      throw publishError(err, false);
    }
  }

  async setWebPageVisibility(publishId: string, publicMode: boolean): Promise<void> {
    try {
      await this.client.setPublishedSessionMode(
        publishId,
        publicMode ? PublishMode.PUBLIC : PublishMode.PEOPLE,
      );
    } catch (err) {
      throw publishError(err, false);
    }
  }

  async addWebPageViewer(publishId: string, email: string): Promise<boolean> {
    try {
      const res = await this.client.addPublishedSessionViewer(publishId, email.trim());
      return !res.notMailed;
    } catch (err) {
      throw publishError(err, true);
    }
  }

  async removeWebPageViewer(publishId: string, viewerId: string): Promise<void> {
    try {
      await this.client.removePublishedSessionViewer(publishId, viewerId);
    } catch (err) {
      throw publishError(err, false);
    }
  }

  async answerWebPageAccessAsk(publishId: string, viewerId: string, allow: boolean): Promise<void> {
    try {
      await this.client.answerPublishedSessionRequest(publishId, viewerId, allow);
    } catch (err) {
      throw publishError(err, true);
    }
  }

  async unpublishWebPage(publishId: string): Promise<void> {
    try {
      await this.client.unpublishSession(publishId);
    } catch (err) {
      throw publishError(err, false);
    }
  }

  // --- Environments, Providers, Proxy, Folders, Project Groups, Storage, Grants & Wakes ---

  getMachineDetail(machineId: string): MachineDetailDto | null {
    const m = this.worldState.machines.find((x) => x.machineId === machineId);
    if (!m) return null;
    const st = m.status;
    const her = st?.her ?? m.her;
    const last = st ?? (!m.online ? this.knownMachineStatus.get(machineId) : undefined);
    const providerMaintenance = (last?.providerMaintenance ?? []).map((pm) => ({
      provider: pm.provider, packageName: pm.package, targetVersion: pm.targetVersion,
      managedVersion: pm.managedVersion, account: pm.account, native: pm.native, autoUpdate: pm.autoUpdate,
    }));
    const providerOperations = (last?.providerOperations ?? []).map((op) => ({
      requestId: op.request?.requestId ?? "", provider: op.request?.provider ?? "",
      action: op.request?.action ?? "", expectedVersion: op.request?.expectedVersion ?? "",
      targetVersion: op.request?.targetVersion ?? "", phase: op.phase, detail: op.detail,
      updatedUnixMs: Number(op.updatedUnixMs),
    })).sort((a, b) => b.updatedUnixMs - a.updatedUnixMs);
    const maintByProv = new Map(providerMaintenance.map((pm) => [pm.provider, pm]));
    const opByProv = new Map(
      (last?.providerOperations ?? [])
        .filter((op) => op.request?.provider)
        .map((op) => [op.request!.provider, op]),
    );

    const agents = [...(last?.agents ?? [])];
    for (const name of maintByProv.keys()) {
      if (!agents.some((a) => a.name === name)) agents.push(create(AgentStatusSchema, { name }));
    }
    const providers: MachineProviderDetailDto[] = agents.map((a) => {
      const maint = maintByProv.get(a.name);
      const activeOp = opByProv.get(a.name);
      return {
        name: a.name,
        title: codingAgentTitle(a.name),
        available: a.available,
        disabled: a.disabled,
        checking: a.checking,
        loggedIn: a.loggedIn,
        version: a.version,
        binary: a.binary,
        detail: a.detail,
        problemKind: mapAgentProblemKind(a.problem),
        defaultModel: a.defaults?.model ?? "",
        ownModel: a.own?.model ?? "",
        defaultEffort: a.defaults?.effort ?? "",
        ownEffort: a.own?.effort ?? "",
        defaultSpeed: mapAgentSpeed(a.defaults?.speed),
        ownSpeed: mapAgentSpeed(a.own?.speed),
        models: a.models.map((mod) => ({ id: mod.id, name: mod.name, efforts: [...mod.efforts] })),
        modelsState: a.modelsState,
        packageName: maint?.packageName ?? "",
        activeRequestId: activeOp?.request?.requestId ?? "",
        managedVersion: maint?.managedVersion ?? "",
        targetVersion: maint?.targetVersion ?? "",
        nativeInstaller: maint?.native === true,
        account: maint?.account ?? "",
        activeOperationAction: activeOp?.request?.action ?? "",
        activeOperationPhase: activeOp?.phase ?? "",
        activeOperationDetail: activeOp?.detail ?? "",
        proxyOverride: a.networkProxy ? mapNetworkProxyView(a.networkProxy, true) : null,
      };
    });

    return {
      machine: mapMachine(m),
      deviceKeyId: m.deviceKeyId,
      deviceKind: st?.deviceKind || m.deviceKind || "",
      deviceModel: st?.deviceModel || m.deviceModel || "",
      syncing: m.syncing,
      maxSessions: st?.maxSessions ?? 0,
      maxRuntimeMode: formatRuntimeModeString(st?.maxRuntimeMode ?? RuntimeMode.UNSPECIFIED),
      methods: [...(st?.methods ?? [])],
      abilities: [...(st?.abilities ?? [])],
      herVersion: her?.version ?? "",
      herModelReady: her?.modelReady === true,
      herHasData: her?.data === true,
      herMeshReady: her?.mesh === true,
      herUnsupported: her?.unsupported ?? "",
      herError: her?.error ?? "",
      updateSupported: st?.update?.supported === true,
      availableUpdateVersion: st?.update?.availableVersion ?? "",
      updatePhase: st?.update?.phase ?? "",
      updateError: st?.update?.error ?? "",
      defaultProxy: mapNetworkProxyView(st?.networkProxy, false),
      problems: (st?.problems ?? []).map((p) => machineProblem(p, m.machineName || st?.name || m.machineId.slice(0, 12))),
      providers,
      providerMaintenance,
      providerOperations,
      projects: this.worldState.projects.filter((p) => p.machineId === machineId).map(mapProject),
    };
  }

  async renameMachine(machineId: string, name: string): Promise<void> {
    await this.client.renameMachine(machineId, name);
  }

  async setMachinePaused(machineId: string, paused: boolean): Promise<void> {
    await this.client.setMachinePaused(machineId, paused);
  }

  async updateMachineDaemon(machineId: string, whenIdle: boolean): Promise<void> {
    await this.client.updateMachine(machineId, whenIdle);
  }

  async removeMachine(machineId: string): Promise<void> {
    await this.client.removeMachine(machineId);
  }

  async removeEnvironmentOrDevice(machineId: string, eraseHer: boolean): Promise<void> {
    const m = this.worldState.machines.find((x) => x.machineId === machineId);
    if (m?.deviceKeyId) {
      await this.client.removeDevice(m.deviceKeyId, eraseHer);
      return;
    }
    if (this.worldState.devices.some((d) => d.keyId === machineId)) {
      await this.client.removeDevice(machineId, eraseHer);
      return;
    }
    await this.client.removeMachine(machineId, eraseHer);
  }

  async setRemoteDesktopPolicy(machineId: string, enabled: boolean): Promise<void> {
    await this.client.setScreenPolicy(machineId, enabled);
  }

  async checkMachineAgents(machineId?: string, limits?: boolean, updates?: boolean): Promise<void> {
    await this.client.checkAgents({
      machineId: machineId ?? "",
      limits: limits === true,
      updates: updates === true,
    });
  }

  async setProviderEnabled(machineId: string, agent: string, enabled: boolean): Promise<void> {
    await this.client.setAgentEnabled({ machineId, agent, enabled });
  }

  async setProviderDefaults(
    machineId: string,
    agent: string,
    model: string,
    effort: string,
    speed?: string,
  ): Promise<void> {
    const normSpeed = (speed ?? "").trim().toLowerCase();
    const protoSpeed =
      normSpeed === "fast"
        ? AgentSpeed.FAST
        : normSpeed === "standard"
          ? AgentSpeed.STANDARD
          : AgentSpeed.UNSPECIFIED;
    await this.client.setAgentDefaults({
      machineId,
      defaults: create(AgentDefaultsSchema, {
        agent,
        model,
        effort,
        speed: protoSpeed,
      }),
    });
  }

  async startHerProviderInstall(
    machineId: string, agent: string, fix: boolean, docUrl: string, loginCmd: string,
  ): Promise<SessionCardDto> {
    const detail = this.getMachineDetail(machineId);
    if (!detail?.machine.canAskHer) throw new Error(L("Offline"));
    const p = detail.providers.find((item) => item.name === agent);
    const locale = currentBcp47Locale();
    const initialPrompt = herProviderInstallPrompt({
      agent, machineName: detail.machine.name, docUrl, loginCmd, locale,
      kind: fix ? (p?.packageName ? "fix_managed" : "fix_broken") : "install",
      packageSpec: p?.packageName ? p.packageName + (p.targetVersion ? "@" + p.targetVersion : "") : "",
      failureDetail: p?.activeOperationDetail || p?.detail,
    });
    const { session } = await this.client.startSession({
      machineId, projectId: SCRATCH_PROJECT, commandId: newCommandId(), locale, initialPrompt,
      modelSelection: create(ModelSelectionSchema, { instanceId: HER_AGENT }),
    });
    if (!session?.sessionId) throw new Error("StartSession returned empty session");
    this.worldState = { ...this.worldState, sessions: mergeSessions(this.worldState.sessions, [session]) };
    return mapSession(session, this.machineNames(), this.readTracker.unreadIds(this.worldState.sessions));
  }

  async maintainAgentProvider(
    machineId: string,
    provider: string,
    action: string,
    requestId?: string,
    expectedVersion?: string,
    targetVersion?: string,
  ): Promise<void> {
    if (action === "cancel" && !requestId) throw new Error("Missing provider operation ID");
    await this.client.maintainProvider({
      machineId,
      operation: create(MaintainProviderSchema, {
        requestId: requestId || newCommandId(),
        provider,
        action,
        expectedVersion: expectedVersion ?? "",
        targetVersion: targetVersion ?? "",
      }),
    });
    this.cachedProvidersByMachine.delete(machineId);
    await this.checkMachineAgents(machineId, false, true).catch(() => {
      // Best-effort refresh: watch updates still deliver updated agent status if this call fails.
    });
    await this.getComposerCatalog(machineId, "", false, true).catch(() => {
      // Best-effort catalog reload so open composers see newly installed or updated models promptly.
    });
  }

  async testAgentProvider(machineId: string, agent: string): Promise<AgentSmokeTestDto> {
    const res = await this.client.testMachineAgent(machineId, agent);
    return {
      ok: res.ok,
      reply: res.reply,
      millis: res.millis,
    };
  }

  async setMachineOrProviderProxy(
    machineId: string,
    agent: string,
    mode: string,
    url: string,
    username: string,
    password: string,
    keepPassword: boolean,
    bypassList: string[],
  ): Promise<void> {
    const config = create(NetworkProxyConfigSchema, {
      mode: parseProxyModeString(mode),
      url: url.trim(),
      username: username.trim(),
      password,
      keepPassword,
      bypassList,
    });
    await this.client.setNetworkProxy({ machineId, agent, config });
  }

  async testMachineOrProviderProxy(
    machineId: string,
    agent: string,
    mode: string,
    url: string,
    username: string,
    password: string,
    keepPassword: boolean,
    bypassList: string[],
  ): Promise<ProxyTestResultDto> {
    const config = create(NetworkProxyConfigSchema, {
      mode: parseProxyModeString(mode),
      url: url.trim(),
      username: username.trim(),
      password,
      keepPassword,
      bypassList,
    });
    const res = await this.client.testNetworkProxy({ machineId, agent, config });
    return {
      ok: res.ok,
      millis: res.millis,
      detail: res.detail,
    };
  }

  async listRecentMachineRepos(machineId: string, under?: string): Promise<MachineRepoDto[]> {
    const res = await this.client.listMachineRepos(machineId, under ?? "");
    return res.repos.map((r) => {
      const sec = Number(r.lastCommit?.seconds ?? 0n);
      return {
        path: r.path,
        name: r.path.split("/").filter(Boolean).pop() ?? r.path,
        branch: r.branch,
        lastCommitSec: sec,
        lastCommitText: sec > 0 ? formatDateTime(sec) : "",
      };
    });
  }

  async browseMachineFolders(
    machineId: string,
    path: string,
    hidden: boolean,
  ): Promise<MachineFolderListDto> {
    const res = await this.client.listMachineFolders(machineId, path, hidden);
    return {
      path: res.path,
      fullPath: res.fullPath,
      filesCount: res.files,
      isRepo: res.repo,
      branch: res.branch,
      defaultBranch: res.defaultBranch,
      branches: [...res.branches],
      worktreeBranches: [...res.worktreeBranches],
      dirty: res.dirty,
      folders: res.folders.map((f) => ({
        name: f.name,
        path: f.path,
        isRepo: f.repo,
        branch: f.branch,
        isProtected: f.protected,
      })),
    };
  }

  async createRemoteFolder(
    machineId: string,
    parent: string,
    name: string,
    gitInit: boolean,
  ): Promise<string> {
    await this.client.createMachineFolder(machineId, parent, name, gitInit);
    const cleanParent = parent.trim();
    return cleanParent.length > 0 ? joinFolderPath(cleanParent, name) : name;
  }

  async addProject(machineId: string, path: string): Promise<void> {
    const folderName = path.split("/").filter(Boolean).pop() ?? "project";
    const taken = this.worldState.projects
      .filter((p) => p.machineId === machineId)
      .map((p) => p.projectId);
    const machine = this.worldState.machines.find((m) => m.machineId === machineId);
    const projectId = projectIdFromFolder(folderName, taken, namesInAnyScript(machine));
    await this.client.addProject({ machineId, projectId, path });
  }

  async saveProjectConfig(
    machineId: string,
    projectId: string,
    path: string,
    useWorktree: boolean,
    defaultBaseRef?: string,
    description?: string,
  ): Promise<void> {
    await this.client.addProject({
      machineId,
      projectId,
      path,
      workspace: useWorktree ? Workspace.WORKTREE : Workspace.IN_PLACE,
      defaultBaseRef: defaultBaseRef ?? "",
      description: description ?? "",
    });
  }

  async saveProjectGroupConfig(
    machineId: string,
    groupId: string,
    rootPath: string,
    description: string,
    memberIds: string[],
    defaultMemberIds: string[],
  ): Promise<void> {
    const defaultSet = new Set(defaultMemberIds);
    const members = memberIds.map((pid) =>
      create(ProjectGroupMemberSchema, {
        projectId: pid,
        offByDefault: defaultMemberIds.length > 0 && !defaultSet.has(pid),
      }),
    );
    await this.client.setProjectGroup({
      machineId,
      group: create(SetProjectGroupSchema, {
        projectId: groupId,
        rootPath,
        description,
        members,
      }),
    });
  }

  async removeProject(machineId: string, projectId: string): Promise<void> {
    await this.client.removeProject(machineId, projectId);
  }

  async loadMachineStorage(machineId: string, cached: boolean): Promise<MachineStorageViewDto> {
    const res = await this.client.listWorkspaces(machineId, cached);
    return {
      workspaces: res.workspaces.map((w) => ({
        sessionId: w.sessionId,
        projectId: w.projectId,
        title: w.title,
        path: w.path,
        branch: w.branch,
        sizeBytes: Number(w.sizeBytes),
        sizeError: w.sizeError,
        status: w.status === SessionStatus.RUNNING ? "running" : w.status === SessionStatus.ARCHIVED ? "archived" : "idle",
        lastActiveSec: Number(w.lastActive?.seconds ?? 0n),
        blockReason: mapWorkspaceBlock(w.block),
        blockPath: w.blockPath,
        releasable: w.block === WorkspaceBlock.UNSPECIFIED,
      })),
      scannedAtSec: Number(res.scannedAt?.seconds ?? 0n),
      autoRelease: res.autoRelease,
      diskFreeBytes: Number(res.diskFreeBytes),
      diskTotalBytes: Number(res.diskTotalBytes),
      dataDir: res.data?.dataDir ?? "",
      dataTotalBytes: Number(res.data?.totalBytes ?? 0n),
      dataReclaimableBytes: Number(res.data?.reclaimableBytes ?? 0n),
      databaseBytes: Number(res.data?.databaseBytes ?? 0n),
      blobsBytes: Number(res.data?.blobsBytes ?? 0n),
      backupsAndLogsBytes: Number(res.data?.backupsAndLogsBytes ?? 0n),
      separateDisk: res.data?.separateDisk === true,
      cleanup: mapStorageCleanup(res.cleanup),
    };
  }

  async releaseMachineWorkspaces(
    machineId: string,
    sessionIds: string[],
    force: boolean,
    compactData: boolean,
    cancel?: boolean,
    allowUnverified?: boolean,
  ): Promise<void> {
    await this.client.releaseWorkspaces({
      machineId,
      sessionIds,
      force,
      compactData,
      async: true,
      cancel: cancel === true,
      allowUnverified: allowUnverified === true,
    });
  }

  async setAutoReleaseWorktrees(machineId: string, autoRelease: boolean): Promise<void> {
    await this.client.setWorkspacePolicy({ machineId, autoRelease });
  }

  getGrantDetail(grantId: string): GrantDetailDto | null {
    const c = this.worldState.clients.find((x) => x.grantId === grantId || x.clientId === grantId);
    if (!c) return null;
    return {
      grant: mapClient(c),
      grantVersion: Number(c.grantVersion),
      icon: c.icon,
      maxRuntimeMode: formatRuntimeModeString(c.spec?.maxRuntimeMode ?? RuntimeMode.UNSPECIFIED),
      maxConcurrentSessions: c.spec?.maxConcurrentSessions ?? 0,
      taskVisibility: c.spec?.taskVisibility === TaskVisibility.ALL ? "all" : "own",
      machineIds: [...(c.spec?.machineIds ?? [])],
      projectIds: [...(c.spec?.projectIds ?? [])],
      agents: [...(c.spec?.agents ?? [])],
      scope: projectGrantScope(c, listedProjects(this.worldState.projects)),
    };
  }

  getGrantScopeEditor(grantId: string): GrantScopeEditorDto {
    const c = this.worldState.clients.find((x) => x.grantId === grantId || x.clientId === grantId);
    return c ? projectGrantScope(c, listedProjects(this.worldState.projects)) : defaultGrantScope();
  }

  async saveGrantScope(grantId: string, choice: GrantScopeEditorDto): Promise<void> {
    const existing = this.worldState.clients.find((x) => x.grantId === grantId);
    const spec = buildGrantSpecFromScope(existing?.label ?? "", choice, existing);
    await this.client.updateClient({ grantId, spec });
  }

  async renewGrantTtl(grantId: string, ttlDays: number): Promise<void> {
    const editor = this.getGrantScopeEditor(grantId);
    await this.saveGrantScope(grantId, { ...editor, ttlDays });
  }

  async renameGrantLabel(grantId: string, label: string): Promise<void> {
    await this.client.renameClient(grantId, label.trim());
  }

  async revokeGrant(grantId: string): Promise<void> {
    await this.client.revokeClient(grantId);
  }

  async setMcpAllowed(allowed: boolean): Promise<void> {
    await this.client.setMcpAllowed(allowed);
  }

  async listClientWakes(clientId: string): Promise<WakeItemDto[] | null> {
    try {
      const res = await this.client.listWakes(clientId);
      return res.wakes.map(mapWake);
    } catch {
      return null;
    }
  }

  async saveClientWake(
    clientId: string,
    name: string,
    url: string,
    bearerKey: string,
    keepEvenIfFailed: boolean,
  ): Promise<WakeSaveResultDto> {
    const cleanKey = bearerKey.trim();
    const authorization =
      cleanKey.length === 0
        ? ""
        : /^bearer\s+/i.test(cleanKey)
          ? cleanKey
          : `Bearer ${cleanKey}`;
    const res = await this.client.setWake({
      clientId,
      name: name.trim(),
      url: url.trim(),
      authorization,
      keep: keepEvenIfFailed,
    });
    return {
      ok: res.check?.ok ?? true,
      status: res.check?.status ?? 200,
      reason: res.check?.reason ?? "",
      signingSecret: res.signingSecret,
      wake: res.wake ? mapWake(res.wake) : null,
    };
  }

  async testClientWake(clientId: string, name: string): Promise<WakeSaveResultDto> {
    const res = await this.client.checkWake(clientId, name.trim());
    return {
      ok: res.check?.ok ?? false,
      status: res.check?.status ?? 0,
      reason: res.check?.reason ?? "",
      signingSecret: "",
      wake: res.wake ? mapWake(res.wake) : null,
    };
  }

  async clearClientWake(clientId: string, name: string): Promise<void> {
    await this.client.clearWake({ clientId, name: name.trim() });
  }

  async openWakeLinkCode(code: string): Promise<void> {
    await this.client.openWakeLink(code.trim());
  }

  async getHerConsoleUrl(machineId: string): Promise<string> {
    const res = await this.client.getHerConsole(machineId);
    return res.url ?? "";
  }

  async removeDevice(keyId: string): Promise<void> {
    await this.client.removeDevice(keyId);
  }

  async leaveAccount(): Promise<void> {
    await this.client.leave();
    this.stopSigningWatch();
  }

  async eraseEverything(): Promise<void> {
    await this.client.eraseEverything();
  }

  // --- Legacy v1 Her View Helpers (100% Backward Compatible) ---

  async loadHerView(machineId: string): Promise<HerViewDto> {
    const res = await this.client.getHerConversation(machineId);
    const dec = new TextDecoder();
    let botId = "her-default";
    let botName = "Her";
    let busy = false;
    const messages: HerMessageDto[] = [];
    const deliverables: HerDeliverableDto[] = [];

    if (res.bot.length > 0) {
      try {
        const b = JSON.parse(dec.decode(res.bot)) as { id?: string; name?: string; busy?: boolean };
        if (b.id) botId = b.id;
        if (b.name) botName = b.name;
        busy = b.busy === true;
      } catch {
        // fallback defaults
      }
    }
    if (res.snapshot.length > 0) {
      try {
        const snap = JSON.parse(dec.decode(res.snapshot)) as {
          messages?: Array<{ id?: string; role?: string; content?: string; text?: string; created_at?: string }>;
        };
        for (const m of snap.messages ?? []) {
          const text = m.content ?? m.text ?? "";
          if (text.length === 0) continue;
          messages.push({
            id: m.id ?? `m-${messages.length}`,
            role: m.role === "user" ? "user" : "assistant",
            text,
            timeText: m.created_at ? m.created_at.slice(11, 16) : "",
          });
        }
      } catch {
        // ignore malformed cached snapshot
      }
    }
    if (res.deliveries.length > 0) {
      try {
        const del = JSON.parse(dec.decode(res.deliveries)) as {
          items?: Array<{ id?: string; name?: string; path?: string; size?: number; created_at?: string }>;
          files?: Array<{ name?: string; path?: string; versions?: Array<{ size?: number; sent_at?: string }> }>;
        };
        for (const d of del.items ?? []) {
          deliverables.push({
            id: d.id ?? `d-${deliverables.length}`,
            name: d.name ?? "file",
            path: d.path ?? "",
            sizeBytes: d.size ?? 0,
            timeText: d.created_at ? d.created_at.slice(0, 10) : "",
          });
        }
        for (const f of del.files ?? []) {
          const latest = f.versions?.[0];
          deliverables.push({
            id: `df-${deliverables.length}`,
            name: f.name ?? "file",
            path: f.path ?? "",
            sizeBytes: latest?.size ?? 0,
            timeText: latest?.sent_at ? latest.sent_at.slice(0, 10) : "",
          });
        }
      } catch {
        // ignore malformed cached deliveries
      }
    }

    return { machineId, botId, botName, busy, messages, deliverables };
  }

  async sendHerMessage(machineId: string, botId: string, text: string): Promise<boolean> {
    const res = await this.client.herSend({ machineId, botId, text });
    return res.delivered;
  }

  async downloadHerDeliverableToDir(
    machineId: string,
    botId: string,
    path: string,
    snapshotPath: string = "",
    localDir: string,
    sha256: string = "",
    cacheDir: string = "",
    cacheHost?: HerFileCacheHost,
  ): Promise<string> {
    const slash = path.replace(/\\/g, "/").lastIndexOf("/");
    const name = slash >= 0 ? path.slice(slash + 1) : path;
    const cachePath = herCacheFilePath(cacheDir, machineId, sha256, name);
    if (cachePath && cacheHost && cacheHost.fileExists(cachePath)) {
      return cachePath;
    }
    const downloadOne = async (target: string): Promise<string> => {
      const res = await this.client.herDownloadToLocalDir(machineId, botId, target, localDir);
      if (cachePath && cacheHost) {
        try {
          const parent = cachePath.slice(0, cachePath.lastIndexOf("/"));
          cacheHost.makeDirectory(parent);
          if (cacheHost.copyFile(res.localPath, cachePath)) {
            return cachePath;
          }
        } catch {
          // Keep the downloaded temporary copy when the disk cache cannot be written.
        }
      }
      return res.localPath;
    };
    // The copy Her kept of a sent file comes first; when it has gone (its snapshot expired),
    // fall back to where the file is now, as iOS does in HerChat.download(_:snapshot:sha256:).
    if (snapshotPath.length > 0 && snapshotPath !== path) {
      try {
        return await downloadOne(snapshotPath);
      } catch {
        return await downloadOne(path);
      }
    }
    return await downloadOne(path);
  }
}

// --- Screen & Parsing Nominal Helpers for ArkTS ---

export function decodeScreenEventToDto(protoBytes: ArrayBuffer | Uint8Array): ScreenEventDto {
  const ev = decodeScreenEvent(protoBytes);
  switch (ev.event.case) {
    case "format":
      return {
        kind: "format",
        width: ev.event.value.width,
        height: ev.event.value.height,
        error: "",
        detail: "",
        canControl: false,
        clipboardText: "",
      };
    case "state":
      return {
        kind: "state",
        width: 0,
        height: 0,
        error: ev.event.value.error,
        detail: ev.event.value.detail,
        canControl: ev.event.value.canControl,
        clipboardText: "",
      };
    case "clipboard":
      return {
        kind: "clipboard",
        width: 0,
        height: 0,
        error: "",
        detail: "",
        canControl: false,
        clipboardText: ev.event.value.text,
      };
    case undefined:
      return {
        kind: "empty",
        width: 0,
        height: 0,
        error: "",
        detail: "",
        canControl: false,
        clipboardText: "",
      };
  }
}

export function memberProjectId(root: string, path: string, taken: string[], anyScript: boolean): string {
  return coreMemberProjectId(root, path, new Set(taken), anyScript);
}

export function projectIdFromFolder(name: string, taken: string[], anyScript: boolean): string {
  return coreProjectIdFromFolder(name, new Set(taken), anyScript);
}

function isSharedSession(world: World, sessionId: string): boolean {
  return world.sharing?.sharedWithMe.some((s) => s.sessionId === sessionId) === true;
}

/** Maps RPC permission/not-found errors on session files to user-facing messages matching iOS SessionFiles.swift. */
async function wrapSessionFileAccess<T>(isShared: boolean, request: () => Promise<T>): Promise<T> {
  try {
    return await request();
  } catch (err) {
    const msg = String(err);
    if (/not[_ ]found/i.test(msg)) {
      throw new Error(L("File not found"));
    }
    if (/permission[_ ]denied|forbidden/i.test(msg)) {
      throw new Error(
        isShared
          ? L("This file isn’t part of the shared session and can’t be opened here")
          : L("This file is outside the session’s folder and can’t be opened here"),
      );
    }
    throw err;
  }
}

/** Extracts the Base64 `hermesh.n` SealedNotice field from Huawei Push Kit RemoteNotificationInfo.data JSON. */
// Match pkg/relay/huawei_push.go notifyIDForThread, independent of local notification IDs.
export function relayNotices(raw: string): { id: number; thread: string; seq: number; retract: boolean }[] {
  try {
    const outer = JSON.parse(raw) as Record<string, unknown>;
    const doc =
      typeof outer.data === "string"
        ? (JSON.parse(outer.data) as Record<string, unknown>)
        : outer.data && typeof outer.data === "object"
          ? (outer.data as Record<string, unknown>)
          : outer;
    const h = doc?.hermesh as Record<string, unknown> | undefined;
    if (!h || typeof h !== "object") return [];
    const entries = h.r && typeof h.r === "object" ? Object.entries(h.r as Record<string, unknown>) : [[h.t, h.s]];
    return entries.flatMap(([thread, seq]) => {
      if (typeof thread !== "string" || !thread || !Number.isSafeInteger(seq) || (seq as number) < 1) return [];
      return [{ id: notifyIdForThread(thread), thread, seq: seq as number, retract: !!h.r }];
    });
  } catch {
    return [];
  }
}

export function computeActivityAlerts(
  osAlertsEnabled: boolean,
  questions: boolean,
  results: boolean,
  herReplies: boolean,
  herRequests: boolean,
): boolean {
  return osAlertsEnabled && questions && results && herReplies && herRequests;
}

export function extractPushEnvelopeKind(rawPayload: string): string {
  if (rawPayload.length === 0) return "";
  try {
    const outer = JSON.parse(rawPayload) as Record<string, unknown>;
    const doc =
      typeof outer.data === "string"
        ? (JSON.parse(outer.data) as Record<string, unknown>)
        : outer.data && typeof outer.data === "object"
          ? (outer.data as Record<string, unknown>)
          : outer;
    const h = doc?.hermesh as Record<string, unknown> | undefined;
    return typeof h?.k === "string" ? h.k : "";
  } catch {
    return "";
  }
}

function readSealedNoticeField(obj: unknown): string {
  if (!obj || typeof obj !== "object" || Array.isArray(obj)) return "";
  const rec = obj as Record<string, unknown>;
  const hermesh = rec.hermesh;
  if (hermesh && typeof hermesh === "object" && !Array.isArray(hermesh)) {
    const nested = (hermesh as Record<string, unknown>).n;
    if (typeof nested === "string" && nested.length > 0) return nested;
  }
  if (typeof rec["hermesh.n"] === "string" && rec["hermesh.n"].length > 0) return rec["hermesh.n"];
  if (typeof rec.hermesh_n === "string" && rec.hermesh_n.length > 0) return rec.hermesh_n;
  return "";
}

export function extractSealedNoticeFromPushPayload(rawPayload: string): string {
  if (rawPayload.length === 0) return "";
  try {
    const outer = JSON.parse(rawPayload) as Record<string, unknown>;
    if (typeof outer.data === "string" && outer.data.length > 0) {
      try {
        const inner = JSON.parse(outer.data) as unknown;
        const fromInner = readSealedNoticeField(inner);
        if (fromInner.length > 0) return fromInner;
      } catch {
        // Malformed extraData JSON; fall back to outer object
      }
    } else if (outer.data && typeof outer.data === "object") {
      const fromInnerObj = readSealedNoticeField(outer.data);
      if (fromInnerObj.length > 0) return fromInnerObj;
    }
    return readSealedNoticeField(outer);
  } catch {
    // Payload was not a JSON object
    return "";
  }
}

/** Decrypts and formats a Base64-encoded SealedNotice in one step for RemoteNotificationExtensionAbility. */
export async function decryptAndFormatSealedNotice(
  sealedBase64: string,
  recipientPriv32: Uint8Array,
  crypto: NoticeCryptoProvider,
  herEnvironments: number = 1,
): Promise<FormattedNoticeContent> {
  const sealedBytes = base64Decode(sealedBase64);
  const notice = await openSealedNotice(sealedBytes, recipientPriv32, crypto);
  return formatNoticeContent(notice, herEnvironments);
}

// --- Top-level Re-exports ---

export {
  installArkJsPolyfills,
  HarmonyClient,
  createDemoController,
  // Controllers & Constants
  HerController,
  browserInstallProgressText,
  herChannelAccountLine,
  herChannelPlaceLine,
  herChannelStateText,
  isHeadlessLinuxBrowser,
  liveBrowserFrameMatches,
  herReadPercent,
  herReadingKey,
  herThinkingForModel,
  parseHerModelReference,
  HER_CURATED_CONNECTOR_CATALOG,
  SessionReadTracker,
  SCRATCH_PROJECT,
  SECTION_INITIAL_LIMIT,
  SECTION_EXPAND_STEP,
  defaultGrantScope,
  isGrantScopeComplete,
  // World & Session Pure Helpers
  applyWatch,
  emptyWorld,
  applySessionEvent,
  mergeSessionProjectionPage,
  paginateSessionProjection,
  composerPrimaryAction,
  countArchivedSearchMatches,
  crossProviderSwitchFrom,
  cycleReasoningSelection,
  evaluateContinueOnMenu,
  phaseText,
  pickAgentMachine,
  pickComposerMachine,
  projectOnMachine,
  removedSharedSessionIds,
  selectModel,
  stateKnown,
  statusTitle,
  toggleInteractionMode,
  withKnownState,
  withReasoning,
  groupChangesByRepo,
  // Deep Links, PKCE, Proxy, Wake, Reminders & Environments Pure Projections
  parseHermeshDeepLink,
  createPkcePair,
  buildHostedLoginUrl,
  resolveConnectUrlFromWellKnown,
  parseRelayConnectAddress,
  isPlainHttpAddress,
  buildJoinInviteUrl,
  normalizeNetworkProxyUrl,
  parseProxyBypassEntries,
  splitWakeWebhookPaste,
  cleanClientDisplayLabel,
  resolveSenderLabel,
  computeReminders,
  withoutSolvedReminders,
  computeEnvironmentCards,
  computeNextGuideStep,
  computeLinkMap,
  computeAgentLimits,
  buildUsageQueries,
  projectUsageView,
  // Strings
  SUPPORTED_LANGUAGES,
  STRING_BUNDLES,
  chooseLanguage,
  applyLanguage as useLanguage,
  currentLanguage,
  currentBcp47Locale,
  mailLocale,
  formatSwiftString,
  translate,
  L,
  kitL,
  sessionsL,
  herL,
  formatDateTime,
  formatDateOnly,
  // SigningPreview
  SigningRefusalError,
  SigningRefusalBatchError,
  signingInput,
  keyId,
  fingerprint,
  verificationCode,
  joinMatch,
  joinMatchCodeForRequest,
  previewSingleRequest,
  previewSigningBatch,
  isFirstSetupBatch,
  isReissueBatch,
  signingAuthReason,
  codingAgentTitle,
  // Notice HPKE & Retraction / Badge
  deriveNoticeHpkeKeyNonce,
  openSealedNotice,
  formatNoticeContent,
  noticeExcerpt,
  noticeBrief,
  quickAnswerable,
  notifyIdForThread,
  noticeAvatarName,
  buildNotificationWantParams,
  noticeDeliveryRecordFromFormatted,
  isNoticeDeliverySettled,
  badgeItemsFromWorld,
  applyNoticeToBadgeItems,
  badgeItemForDelivery,
  type NoticeDeliveryRecord,
  // Markdown & Terminal & Diff
  buildMarkdownBlocks,
  decoratedPrompt,
  decoratedRuns,
  liftMath,
  sanitizeStreamingMarkdown,
  unwrapCarousels,
  parseTerminalLines,
  stripTerminalEscapes,
  inspectRunnableShell,
  isDestructiveShell,
  hasHiddenBidiChars,
  maskSecrets,
  cleanShellCommand,
  effectiveCodeLang,
  parseUnifiedDiff,
  // Screen
  NamedKey,
  encodeScreenMove,
  encodeScreenButton,
  encodeScreenWheel,
  encodeScreenKey,
  encodeScreenText,
  encodeScreenClipboard,
  encodeScreenShowPointer,
  encodeScreenView,
  decodeScreenEvent,
  // Crypto & Bytes
  sha256,
  hexToBytes,
  bytesToHex,
  base64Encode,
  base64Decode,
  // Proto references kept for test convenience
  SessionEventSchema,
  TurnItemKind,
  // Types
  type ArkJsHostConstructors,
  type FfiTransport,
  type StreamHandle,
  type MdBlock,
  type MdInlineRun,
  type TerminalLine,
  type RunnableShellPlan,
  type DiffFile,
  type SigningCard,
  type SigningCardRow,
  type FormattedNoticeContent,
  type NoticeCryptoProvider,
  type World,
  type TodoStepView,
  type TodoSpineWindow,
  type ChangedFileEntry,
  type ChangedRepoGroup,
  type SessionListOptionsDto,
  type SessionSearchFilterDto,
  buildSidePanelTab,
  closeSidePanelTab,
  combineQueuedRunsPayload,
  archiveKeptToastText,
  archiveToastText,
  formatSingleProjectBranches,
  migrationBlockedMessage,
  migrationShortReason,
  openSidePanelTab,
  resolveNewSessionWorkspace,
  type SidePanelTabDto,
  type SidePanelTabKind,
  type SessionTreeRowDto,
  type SessionSectionDto,
  type MarkSeenTriggerDto,
  type SessionReadState,
  type SessionReadTrackerOptions,
  type ComposerReasoningChoiceDto,
  type ComposerModelDto,
  type ComposerProviderDto,
  type ComposerProjectMemberDto,
  type ComposerBranchDto,
  type SessionBranchesDto,
  type GroupBranchDto,
  type BranchListItemDto,
  type ResolvedWorkspaceDto,
  type CombinedQueuePayloadDto,
  type ComposerProjectGroupSummaryDto,
  type ComposerCatalogDto,
  type MessageQuoteDto,
  type ContinueOnMenuStateDto,
  type MigrationPreflightDto,
  type AttachmentRefDto,
  type DeliverableItemDto,
  type ToolCallDetailDto,
  type SettledQuestionChoiceDto,
  type SettledQuestionRowDto,
  type WorkspaceDetailItemDto,
  type RichTranscriptStepDto,
  type FailedWorkspaceSwitchDto,
  type TransientRetryDto,
  type BackgroundTaskDto,
  type QueuedRunDto,
  type RichQuestionOptionDto,
  type RichQuestionStepDto,
  type ToolApprovalDetailDto,
  type PlanReviewDetailDto,
  type SecretInputDetailDto,
  type RichPendingRequestDto,
  type MessageProposalDto,
  type RichCheckpointDto,
  type SessionViewerPresenceDto,
  type SessionShareEntryDto,
  type SessionShareJoinRequestDto,
  type SessionEmailInviteDto,
  type SessionShareInfoDto,
  type PublishedViewerDto,
  type SessionPublishInfoDto,
  type MigrationTargetOptionDto,
  type ResolvedFileMetaDto,
  type RichSessionFailureBannerDto,
  type RichSessionDetailDto,
  type ParsedFileDiff,
  type GroupedDirDiffDto,
  type GrantScopeEditorDto,
  type ParsedDeepLinkDto,
  type PkcePairDto,
  type RelayConnectAddressDto,
  type NormalizedProxyUrlDto,
  type WakeWebhookPartsDto,
  type MachineProblemDto,
  type PutOffReminderDto,
  type ReminderOptionsDto,
  type ReminderDto,
  type EnvironmentAgentDto,
  type EnvironmentCardDto,
  type GuideStepDto,
  type LinkMapBezierDto,
  type LinkMapNodeDto,
  type LinkMapEdgeDto,
  type LinkMapDto,
  type AgentLimitBarDto,
  type AgentLimitCardDto,
  type UsageBucketDto,
  type UsagePartDto,
  type UsageFactDto,
  type UsageMeasureDto,
  type UsageHeatmapCellDto,
  type UsageChoiceItemDto,
  type UsageMachineChoiceDto,
  type UsageFilterChoicesDto,
  type UsageViewDto,
  type HerMachineOptionDto,
  type HerSkillSegmentDto,
  type HerInlineImageDto,
  browserAllSitesEdits,
  browserExtensionEdits,
  browserSiteEdits,
  browserSiteKey,
  extractHerReturnedInput,
  type HerReplyQuoteDto,
  type HerReturnedInputDto,
  type HerAttachmentFileDto,
  type HerSecureCardFieldDto,
  type HerSecureCardDto,
  type HerDelegatedSessionCardDto,
  type HerTeamWorkCardDto,
  type HerWorkGroupDto,
  type HerRoutineEventDto,
  type HerRoutineSourceDto,
  type HerConversationRowDto,
  type HerEditMessageDto,
  type HerPictureInputDto,
  type HerSendMessageOptionsDto,
  type HerModelRefDto,
  type HerThinkingFallbackDto,
  type HerApprovalDiffLineDto,
  type HerApprovalCardDto,
  type HerLiveBrowserFrameDto,
  type HerDelegatedTaskRowDto,
  type HerMainStateDto,
  type HerProgressPostDto,
  type HerStepRowDto,
  type HerProgressAgentDetailDto,
  type HerRoutineItemDto,
  type HerRoutineGroupDto,
  type HerRoutineRunRowDto,
  type HerRoutineDetailDto,
  type HerRoutineRunDetailDto,
  type HerDeliveryVersionDto,
  type HerDeliverableItemDto,
  type HerDeliverableDayGroupDto,
  type HerDeliverySourceOptionDto,
  type HerDeliverablesViewDto,
  type HerModelItemDto,
  type HerModelGroupDto,
  type HerProviderRowDto,
  type HerSubscriptionStatusDto,
  type HerModelsSettingsDto,
  type HerMemoryPageDto,
  type HerMemoryDto,
  type HerSkillItemDto,
  type HerSkillsViewDto,
  type HerSkillFileEntryDto,
  type HerSkillDetailDto,
  type HerSkillInstallResultDto,
  type HerCatalogConnectorDto,
  type HerConnectorItemDto,
  type HerConnectorToolDto,
  type HerConnectorsViewDto,
  type HerConnectorDetailDto,
  type HerConnectorProbeSaveResultDto,
  type HerChannelAccountDto,
  type HerChannelsViewDto,
  type HerChannelRegistrationDto,
  type HerChannelConnectedDto,
  type HerChannelPersonDto,
  type HerChannelPlaceDto,
  type HerChannelAccountDetailDto,
  type HerWebSearchSourceDto,
  type HerWebSearchDto,
  type HerWebSearchTestDto,
  type HerBrowserSiteExceptionDto,
  type HerBrowserSettingsDto,
  type HerLiveBrowserInputDto,
  type HerStoragePartDto,
  type HerStorageUsageDto,
  type HerConsoleHttpResponseDto,
  type HerConsoleLoopbackFetcher,
  type HerOAuthResultDto,
  type OfficePreviewFn,
  type OfficeDocumentPageDto,
  type OfficeReviewChangeLineDto,
  type OfficeReviewGroupDto,
  type OfficeReviewActivityDto,
  type OfficeReviewDto,
  type WorkbookCellDto,
  type WorkbookTileDto,
  HARMONY_BEARER_CELLULAR,
  HARMONY_BEARER_WIFI,
  HARMONY_BEARER_BLUETOOTH,
  HARMONY_BEARER_ETHERNET,
  HARMONY_BEARER_VPN,
  HARMONY_NET_CAP_INTERNET,
  HARMONY_NET_CAP_VALIDATED,
  HARMONY_NET_CAP_PORTAL,
  NetworkMonitorTracker,
  networkSignatureFromCapabilities,
  isCellularOnlySignature,
  type NetworkTransitionAction,
  type NetworkTransitionResult,
};

export { privacyPolicyUrl } from "./strings.ts";

export {
  ROLE_SWIPE_SPACING,
  ROLE_SWIPE_OVERSCROLL_LIMIT,
  ROLE_SWIPE_VELOCITY_HORIZON,
  ROLE_SWIPE_HAPTIC_DEADBAND,
  roleSwipeRubberBand,
  roleSwipeRawProgress,
  roleSwipeDragProgress,
  roleSwipeLandsOnHer,
  roleSwipeInitialSpringVelocity,
  roleSwipeHapticDetent,
} from "./roleSwipe.ts";

export function validEnvironmentName(name: string): boolean {
  return name.length > 0 && !name.includes("/") && new TextEncoder().encode(name).length <= 64;
}

export function clampMenuWidth(width: number, screen: number, panel: boolean): number {
  return Math.max(240, Math.min(width, 400, screen - 400 - (panel ? 380 : 0)));
}

export function sidebarFits(screen: number, menu: number, panel: boolean): boolean {
  return screen >= 722 && screen >= menu + 400 + (panel ? 380 : 0);
}

export { AgentLimitsController } from "./agentLimitsController.ts";
export type { AgentQuotaDto } from "./linksAndStats.ts";
