import { paletteForMode } from '../design/Palette';
import inputMethod from '@ohos.inputMethod';
import { triggerHaptic } from '../design/Haptic';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { DEBUG } from '../../../../build/default/generated/profile/default/BuildProfile';
// Central reactive store for Hermesh HarmonyOS Stage application:
//   - Manages boot lifecycle (Starting -> Onboarding | Ready | Failed) and post-setup Guide (Guide.ON/LATER/DONE)
//   - Full 1:1 Android/iOS navigation architecture: Root + Route stack (53 routes) + SheetKind host (23+ sheets)
//     + Account Settings stack + adaptive Drawer (< 600vp) / Rail (600..721vp) / Expanded Sidebar (>= 722vp)
//   - Anti-flicker Sync status bar (400ms show delay, 500ms min dwell)
//   - Persistent JSON preferences (prefs.json) and per-session composer drafts/quotes (drafts.json)
//   - Hosted OAuth PKCE browser flow, Universal/App Linking router, @kit.ScanKit QR scan & generate,
//     Photo/Document pickers, notification tap & inline quick-reply, and HUKS + UserIAM signing queue.

import { common, Want } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { window } from '@kit.ArkUI';
import { backgroundTaskManager } from '@kit.BackgroundTasksKit';
import { fileIo, fileUri, picker } from '@kit.CoreFileKit';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { image } from '@kit.ImageKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { deviceInfo } from '@kit.BasicServicesKit';
import { connection, http } from '@kit.NetworkKit';
import { generateBarcode, scanBarcode, scanCore } from '@kit.ScanKit';
import { filePreview } from '@kit.PreviewKit';
import { trimRenderMemory } from '../render/RenderEngines';
import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor } from '@kit.ArkData';
import * as napi from 'libhermesh_napi.so';
import {
  AttachmentRefDto,
  buildHostedLoginUrl,
  computeActivityAlerts,
  createEmptyWorldSnapshot,
  createPkcePair,
  FfiTransport,
  HerConsoleHttpResponseDto,
  HerFileCacheHost,
  HerMainStateDto,
  AgentLimitsController,
  HermeshEngine,
  InviteForMeItemDto,
  JoinMatchResult,
  L,
  MachineDto,
  migrationBlockedMessage,
  MessageQuoteDto,
  MigrationOversizeFileDto,
  MigrationProgressDto,
  NetworkMonitorTracker,
  networkSignatureFromCapabilities,
  NetworkTransitionResult,
  ParsedDeepLinkDto,
  parseHermeshDeepLink,
  PutOffReminderDto,
  QuestionStepAnswerInputDto,
  resolveConnectUrlFromWellKnown,
  EnvironmentConnectionDto,
  resolveEnvironmentConnectionState,
  SessionCardDto,
  SessionSectionDto,
  SessionTreeRowDto,
  SessionListOptionsDto,
  SharingOverviewRequestItemDto,
  SigningBatchDto,
  WorldSnapshotDto,
  sidebarFits,
} from '../gen/hermesh_sdk';
import {
  alertsEnabled,
  clearDesktopBadge,
  decryptPushPayloadNotice,
  invalidatePushRegistration,
  publishNoticeNotification,
  resolveBadgeItemInStore,
  runWithTransientBackgroundTask,
  setupNotificationSlotsAndPush,
  syncDesktopBadge,
  syncRelayNotices,
  tidyNotifications,
  writeHerEnvironmentsCount,
} from '../push/PushManager';
import {
  confirmLocalDeviceOwner,
  deleteAllHuksKeys,
  ensureMasterFileKey,
  readBinaryFile,
  signBatchWithHuks,
  writeBinaryFileAtomic,
} from '../security/HuksSigner';

interface CoreStartJson {
  screenSocket?: string;
  token?: string;
  error?: string;
}

class NativeFfiTransport implements FfiTransport {
  unary(method: string, reqBytes: Uint8Array, timeoutMs: number): Promise<ArrayBuffer> {
    return napi.coreUnary(method, reqBytes, timeoutMs);
  }

  openStream(
    method: string,
    reqBytes: Uint8Array,
    onFrame: (frame: ArrayBuffer) => void,
    onEnd: (err: string) => void
  ): number {
    return napi.coreStreamOpen(method, reqBytes, onFrame, onEnd);
  }

  closeStream(streamId: number): void {
    napi.coreStreamClose(streamId);
  }
}

export interface UndoToastState {
  message: string;
  canUndo: boolean;
  onUndo: () => void;
}

export interface ActiveScreenConfig {
  machineId: string;
  machineName: string;
  isLinux?: boolean;
}

export interface AppRouteEntry {
  kind: string;
  id: string;
  machineId: string;
  projectId: string;
  providerId: string;
  sessionId: string;
  turnId: string;
  path: string;
  line: number;
  endLine: number;
  extra: string;
  attachmentBlobSha256: string;
  attachmentName: string;
  attachmentMimeType: string;
  attachmentSizeBytes: number;
}

export interface AppSheetEntry {
  kind: string;
  id: string;
  machineId: string;
  sessionId: string;
  turn: number;
  flag: boolean;
  extra: string;
  secondExtra: string;
}

export interface ComposerDraftDto {
  text: string;
  planMode: boolean;
  quotes: Array<MessageQuoteDto>;
  attachments: Array<AttachmentRefDto>;
}

export interface PickedLocalFileDto {
  name: string;
  localPath: string;
  mimeType: string;
  bytes: Uint8Array;
}

export interface NotificationPrefsDto {
  onlyInUse: boolean;
  herReplies: boolean;
  results: boolean;
  sessionsStarted: boolean;
  herRequests: boolean;
  questions: boolean;
}

export interface LaunchAutomationParams {
  autoDemo: boolean;
  e2eSetupRelay: string;
  e2eSetupClaim: string;
  e2eJoinRelay: string;
  e2eJoinOwner: string;
  e2eApproveMachine: string;
  e2eAllowNoPin: boolean;
  deepLinkUri: string;
  notifySessionId: string;
  notifyHerMachineId: string;
  notifyBotId: string;
  notifyMachineId: string;
  notifyPairingCode: string;
  notifyShareOfferId: string;
  notifyPublishSessionId: string;
  notifyQuestionId: string;
  notifyItemId: string;
  notifyAnswerOption: string;
  notifyReplyText: string;
  notifyRawPayload: string;
}

export function createEmptyLaunchAutomationParams(): LaunchAutomationParams {
  return {
    autoDemo: false,
    e2eSetupRelay: '',
    e2eSetupClaim: '',
    e2eJoinRelay: '',
    e2eJoinOwner: '',
    e2eApproveMachine: '',
    e2eAllowNoPin: false,
    deepLinkUri: '',
    notifySessionId: '',
    notifyHerMachineId: '',
    notifyBotId: '',
    notifyMachineId: '',
    notifyPairingCode: '',
    notifyShareOfferId: '',
    notifyPublishSessionId: '',
    notifyQuestionId: '',
    notifyItemId: '',
    notifyAnswerOption: '',
    notifyReplyText: '',
    notifyRawPayload: '',
  };
}

export function hasLaunchNotificationParams(params: LaunchAutomationParams): boolean {
  return (
    params.notifySessionId.length > 0 ||
    params.notifyHerMachineId.length > 0 ||
    params.notifyMachineId.length > 0 ||
    params.notifyPairingCode.length > 0 ||
    params.notifyShareOfferId.length > 0 ||
    params.notifyPublishSessionId.length > 0 ||
    params.notifyAnswerOption.length > 0 ||
    params.notifyReplyText.length > 0 ||
    params.notifyRawPayload.length > 0
  );
}

export function createRouteEntry(kind: string, id: string = '', machineId: string = ''): AppRouteEntry {
  return {
    kind: kind,
    id: id,
    machineId: machineId,
    projectId: '',
    providerId: '',
    sessionId: '',
    turnId: '',
    path: '',
    line: 0,
    endLine: 0,
    extra: '',
    attachmentBlobSha256: '',
    attachmentName: '',
    attachmentMimeType: '',
    attachmentSizeBytes: 0,
  };
}

export function createSheetEntry(kind: string, id: string = '', machineId: string = ''): AppSheetEntry {
  return {
    kind: kind,
    id: id,
    machineId: machineId,
    sessionId: '',
    turn: 0,
    flag: false,
    extra: '',
    secondExtra: '',
  };
}

function emptyHerMainState(): HerMainStateDto {
  return {
    machineId: '',
    machineName: '',
    conversationId: '',
    awaitingConversation: false,
    availableMachines: [],
    hasHerMachine: false,
    statusPhase: 'firstRun',
    statusDetail: '',
    convUp: false,
    reconnecting: false,
    convError: '',
    botId: '',
    botName: 'Her',
    botSessionId: '',
    muted: false,
    capsuleText: 'Her',
    capsuleKind: 'quiet',
    capsuleTasks: [],
    busyText: '',
    busyAgentIds: [],
    busyAgentNames: [],
    rows: [],
    pendingApproval: null,
    onboardingNeeded: false,
    hasMoreHistory: false,
    loadingHistory: false,
    currentModel: '',
    currentThinking: '',
    permissionMode: 'auto',
    newDeliveriesCount: 0,
    deliveriesLatest: 0,
    botReadingLatest: 0,
    routinesDot: '',
    liveBrowserFrame: null,
  };
}

function guessMimeFromName(name: string): string {
  const lower = name.toLowerCase();
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.webp')) return 'image/webp';
  if (lower.endsWith('.gif')) return 'image/gif';
  if (lower.endsWith('.pdf')) return 'application/pdf';
  if (lower.endsWith('.json')) return 'application/json';
  if (lower.endsWith('.md') || lower.endsWith('.txt')) return 'text/plain';
  if (lower.endsWith('.zip') || lower.endsWith('.skill')) return 'application/zip';
  if (lower.endsWith('.docx')) return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
  if (lower.endsWith('.pptx')) return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
  if (lower.endsWith('.xlsx')) return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
  return 'application/octet-stream';
}

class HarmonyHerFileCacheHost implements HerFileCacheHost {
  fileExists(path: string): boolean {
    try {
      return fileIo.accessSync(path);
    } catch {
      return false;
    }
  }

  makeDirectory(path: string): void {
    try {
      if (path.length > 0) {
        fileIo.mkdirSync(path, true);
      }
    } catch {
      // Existing folder or unavailable storage
    }
  }

  copyFile(source: string, destination: string): boolean {
    try {
      const bytes = readBinaryFile(source);
      if (bytes === null) {
        return false;
      }
      writeBinaryFileAtomic(destination, bytes);
      return true;
    } catch {
      return false;
    }
  }
}

export function harmonyDeviceDisplayName(): string {
  const market = (deviceInfo.marketName ?? '').trim();
  if (market.length > 0) return market;
  const model = (deviceInfo.productModel ?? '').trim();
  if (model.length > 0) return model;
  return 'HarmonyOS';
}

export interface SessionMigrationJobState {
  migrationId: string;
  sourceSessionId: string;
  targetMachineId: string;
  targetMachineName: string;
  phase: string;
  bytesTransferred: number;
  bytesTotal: number;
  progressPercent: number;
  newSessionId: string;
  error: string;
  warning: string;
  decision: MigrationDecisionState | null;
}

export interface MigrationDecisionState {
  kind: string;
  effectiveLimitBytes: number;
  baseChangesBytes: number;
  totalTransferBytes: number;
  diskFreeBytes: number;
  diskRequiredBytes: number;
  diskMachineName: string;
  oversizeFiles: MigrationOversizeFileDto[];
}

export class AppStore {
  composingHer: boolean = false;

  // Global session-migration tracking, lifted out of the sheet so the session page
  // can keep a progress/failure banner after the sheet is dismissed.
  migrationJobs: Record<string, SessionMigrationJobState> = {};
  migrationJobsVersion: number = 0;

  yieldsDrawer(): boolean {
    return !this.drawerOpen && this.root === 'NewSession' && this.composingHer;
  }

  dismissKeyboard(): void {
    inputMethod.getController().stopInputSession().catch(() => {});
  }

  sessionFolds(key: string): string[] {
    return JSON.parse(this.getPref('sessions.' + this.world.status.ownerId + '.' + key, '[]')) as string[];
  }

  saveSessionFolds(key: string, ids: string[]): void {
    this.setPref('sessions.' + this.world.status.ownerId + '.' + key, JSON.stringify(ids));
    this.notify();
  }

  static readonly instance: AppStore = new AppStore();

  phase: string = 'Starting'; // 'Starting' | 'Onboarding' | 'Ready' | 'Failed'
  bootError: string = '';
  isDemo: boolean = false;
  systemDarkMode: boolean = false;
  appearanceMode: string = 'system'; // 'system' | 'light' | 'dark'
  darkMode: boolean = false;
  wideLayout: boolean = false;
  windowWidthVp: number = 390;
  topInsetVp: number = 36;
  bottomInsetVp: number = 24;
  keyboardHeightVp: number = 0;

  // RESIZE and the persistent Demo bar each move the workspace above the gesture area.
  get workspaceBottomVp(): number {
    return this.isDemo || this.keyboardHeightVp > 0 ? 0 : this.bottomInsetVp;
  }

  // Navigation shell: Root + Route stack + Sheet host + Account Settings sheet + Drawer/Rail
  root: string = 'Her'; // 'Her' | 'Grants' | 'Machines' | 'NewSession' | 'Session'
  activeTab: string = 'Her'; // kept in sync with root for compatibility
  selectedSessionId: string = '';
  selectedMachineId: string = '';
  rootSessionId: string = '';
  rootMachineId: string = '';
  demoAppearanceMode: string = '';
  eraseInProgress: boolean = false;
  onboardingHoldActive: boolean = false;
  isBackgrounded: boolean = false;
  networkKind: string = '';
  knownHerSessionIds: Set<string> = new Set<string>();
  sessionBackHandler: (() => boolean) | null = null;
  sheetBackHandler: (() => boolean) | null = null;
  newSessionTargetMachineId: string = '';
  newSessionTargetProjectId: string = '';
  newSessionTargetAgent: string = '';
  newSessionRoleIsHer: boolean = false;
  newSessionSeq: number = 0;
  herRevealRunId: string = '';
  herRevealMessageKey: string = '';

  routeStack: Array<AppRouteEntry> = [];
  activeSheet: AppSheetEntry | null = null;
  accountSheetOpen: boolean = false;
  accountRouteStack: Array<AppRouteEntry> = [];
  drawerOpen: boolean = false;
  menuRail: boolean = false;
  menuWidth: number = 322;
  panelBeside: boolean = false;
  pendingSidePanelRoute: AppRouteEntry | null = null;

  // Post-setup Guide & Top Sync status bar
  guideState: string = 'done'; // 'on' | 'later' | 'done'
  guideStep: string = '';
  /** The menu's reminders the owner closed, and when (docs/environments.md). Kept on this phone. */
  putOffReminders: Array<PutOffReminderDto> = [];
  /** A machine a reminder led to the environments page for: the page takes it, shows its card and rings it. */
  private shownMachineId: string = '';
  syncText: string = '';
  syncOffline: boolean = false;

  // World, Her, Signing, Screen, Toast, Deep Links & OAuth PKCE
  world: WorldSnapshotDto = createEmptyWorldSnapshot();
  herState: HerMainStateDto = emptyHerMainState();
  signingBatch: SigningBatchDto | null = null;
  signingBusy: boolean = false;
  signingError: string = '';
  private silentSigningBatch: SigningBatchDto | null = null;
  private setupCancelled: boolean = false;
  joinMatchOverlay: JoinMatchResult | null = null;
  activeScreen: ActiveScreenConfig | null = null;
  toast: UndoToastState | null = null;
  problemAlert: string = '';
  pendingDeepLink: string = '';
  private pendingNotificationParams: LaunchAutomationParams | null = null;
  private lastKnownMachineSig: string = '';
  private lastKnownOwnerId: string = '';
  onboardingJoinInvite: ParsedDeepLinkDto | null = null;
  onboardingOAuthLinkCode: string = '';
  onboardingOAuthRelay: string = '';
  pendingOAuthVerifier: string = '';
  pendingOAuthCenter: string = 'https://hermesh.io';
  pendingOAuthResuming: boolean = false;

  backgroundEpoch: number = 0;
  screenSocket: string = '';
  coreToken: string = '';
  bundleLibDir: string = '';
  el2FilesDir: string = '';
  tempDir: string = '';
  e2eAllowNoPin: boolean = false;

  private engine: HermeshEngine | null = null;
  private herUnsub: (() => void) | null = null;
  private lastReadStateJson: string = '';
  private worldSaveTimer: number = -1;
  private pendingWorldToSave: WorldSnapshotDto | null = null;
  private worldSaveInFlight: boolean = false;
  private herNotifyTimer: number = -1;
  private abilityCtx: common.UIAbilityContext | null = null;
  private mainWindow: window.Window | null = null;
  private netConn: connection.NetConnection | null = null;
  private lastDefaultNetId: number = 0;
  isBackgroundPaused: boolean = false;
  private pauseGraceTimer: number = -1;
  private bgSuspendDelayId: number = -1;
  private activityHeartbeatTimer: number = -1;
  private activityReportChain: Promise<void> = Promise.resolve();
  private readonly networkTracker: NetworkMonitorTracker = new NetworkMonitorTracker();
  private static readonly BACKGROUND_GRACE_MS: number = 15000;
  private static readonly ACTIVITY_HEARTBEAT_MS: number = 10000;
  private toastTimer: number = -1;
  private prefsMap: Record<string, string> = {};
  private draftsMap: Record<string, ComposerDraftDto> = {};
  private relayDownSinceMs: number = 0;
  private syncVisibleSinceMs: number = 0;
  private syncShowTimer: number = -1;
  private syncHideTimer: number = -1;
  private syncTickTimer: number = -1;
  private watchedLive: boolean = false;
  private signingQueue: Array<SigningBatchDto> = [];
  private dismissedPairingCodes: Set<string> = new Set<string>();
  private readonly listeners: Set<() => void> = new Set<() => void>();
  private readonly herFileCacheHost: HerFileCacheHost = new HarmonyHerFileCacheHost();
  private leavingOwner: boolean = false;
  private privacyReasons: Set<string> = new Set<string>();

  subscribe(fn: () => void): () => void {
    this.listeners.add(fn);
    return () => {
      this.listeners.delete(fn);
    };
  }

  readonly agentLimits: AgentLimitsController = new AgentLimitsController();

  private syncAgentLimits(): void {
    const ready = this.phase === 'Ready' && (this.isDemo || !this.world.status.signedOut);
    const routes = this.accountSheetOpen ? this.accountRouteStack : this.routeStack;
    const inConversation = routes.length > 0 ? routes[routes.length - 1].kind === 'Session' :
      !this.accountSheetOpen && (this.root === 'Her' || this.selectedSessionId.length > 0);
    this.agentLimits.sync(ready ? this.engine : null, this.world.status.ownerId,
      inConversation && !this.isBackgrounded && this.activeSheet === null, this.world);
  }

  notify(): void {
    this.syncAgentLimits();
    this.listeners.forEach((fn: () => void) => {
      fn();
    });
  }

  getEngine(): HermeshEngine | null {
    return this.engine;
  }

  migrationJobFor(sourceSessionId: string): SessionMigrationJobState | null {
    const job = this.migrationJobs[sourceSessionId];
    return job !== undefined ? job : null;
  }

  noteMigrationProgress(sourceSessionId: string, targetMachineId: string, targetMachineName: string, prog: MigrationProgressDto): void {
    const prev = this.migrationJobs[sourceSessionId];
    const phase = prog.phase;
    const decision: MigrationDecisionState | null = prog.decision !== null
      ? {
          kind: prog.decision.kind,
          effectiveLimitBytes: prog.decision.effectiveLimitBytes,
          baseChangesBytes: prog.decision.baseChangesBytes,
          totalTransferBytes: prog.decision.totalTransferBytes,
          diskFreeBytes: prog.decision.diskFreeBytes,
          diskRequiredBytes: prog.decision.diskRequiredBytes,
          diskMachineName: prog.decision.diskMachineName,
          oversizeFiles: prog.decision.oversizeFiles.slice(),
        }
      : (prev !== undefined ? prev.decision : null);
    this.migrationJobs[sourceSessionId] = {
      migrationId: prog.migrationId.length > 0 ? prog.migrationId : (prev?.migrationId ?? ''),
      sourceSessionId,
      targetMachineId,
      targetMachineName,
      phase,
      bytesTransferred: prog.bytesTransferred,
      bytesTotal: prog.bytesTotal,
      progressPercent: prog.progressPercent,
      newSessionId: prog.newSessionId,
      error: prog.error,
      warning: prog.warning,
      decision,
    } as SessionMigrationJobState;
    this.migrationJobsVersion++;
    this.notify();
  }

  noteMigrationFailed(sourceSessionId: string, error: string): void {
    const prev = this.migrationJobs[sourceSessionId];
    this.migrationJobs[sourceSessionId] = {
      migrationId: prev?.migrationId ?? '',
      sourceSessionId,
      targetMachineId: prev?.targetMachineId ?? '',
      targetMachineName: prev?.targetMachineName ?? '',
      phase: 'failed',
      bytesTransferred: prev?.bytesTransferred ?? 0,
      bytesTotal: prev?.bytesTotal ?? 1,
      progressPercent: prev?.progressPercent ?? 0,
      newSessionId: prev?.newSessionId ?? '',
      error: error.length > 0 ? error : (prev?.error ?? ''),
      warning: '',
      decision: prev?.decision ?? null,
    } as SessionMigrationJobState;
    this.migrationJobsVersion++;
    this.notify();
  }

  noteMigrationCompleted(sourceSessionId: string, newSessionId: string, warning: string): void {
    const prev = this.migrationJobs[sourceSessionId];
    this.migrationJobs[sourceSessionId] = {
      migrationId: prev?.migrationId ?? '',
      sourceSessionId,
      targetMachineId: prev?.targetMachineId ?? '',
      targetMachineName: prev?.targetMachineName ?? '',
      phase: 'completed',
      bytesTransferred: prev?.bytesTransferred ?? 0,
      bytesTotal: prev?.bytesTotal ?? 1,
      progressPercent: 100,
      newSessionId,
      error: '',
      warning,
      decision: null,
    } as SessionMigrationJobState;
    this.migrationJobsVersion++;
    this.notify();
  }

  clearMigrationJob(sourceSessionId: string): void {
    if (this.migrationJobs[sourceSessionId] === undefined) {
      return;
    }
    const next: Record<string, SessionMigrationJobState> = {};
    const keys = Object.keys(this.migrationJobs);
    for (let i = 0; i < keys.length; i++) {
      if (keys[i] !== sourceSessionId) {
        next[keys[i]] = this.migrationJobs[keys[i]];
      }
    }
    this.migrationJobs = next;
    this.migrationJobsVersion++;
    this.notify();
  }

  incomingMigrationsFor(targetMachineId: string): SessionMigrationJobState[] {
    const out: SessionMigrationJobState[] = [];
    const keys = Object.keys(this.migrationJobs);
    for (let i = 0; i < keys.length; i++) {
      const job = this.migrationJobs[keys[i]];
      if (job !== undefined && job.targetMachineId === targetMachineId && job.phase !== 'completed' && job.phase !== 'cancelled' && job.phase !== 'failed') {
        out.push(job);
      }
    }
    return out;
  }

  getAbilityContext(): common.UIAbilityContext | null {
    return this.abilityCtx;
  }

  getHerFileCacheDir(): string {
    return this.el2FilesDir.length > 0 ? `${this.el2FilesDir}/Her Files` : '';
  }

  getHerFileCacheHost(): HerFileCacheHost {
    return this.herFileCacheHost;
  }

  async openLocalFileWithSystemPreview(localPath: string, title: string, mimeType: string): Promise<boolean> {
    if (this.abilityCtx === null || localPath.length === 0) {
      return false;
    }
    const uri: string = localPath.startsWith('file://') ? localPath : `file://${localPath}`;
    const name: string = title.length > 0 ? title : localPath;
    const mime: string = mimeType.length > 0 ? mimeType : guessMimeFromName(name);
    try {
      await filePreview.openPreview(this.abilityCtx, { uri, title: name, mimeType: mime });
      return true;
    } catch {
      // Fall back to the system's external viewer when Preview Kit can't show this file.
    }
    try {
      const want: Want = {
        action: 'ohos.want.action.viewData',
        uri,
      };
      await this.abilityCtx.startAbility(want);
      return true;
    } catch {
      return false;
    }
  }

  attachWindow(win: window.Window): void {
    this.mainWindow = win;
    if (this.privacyReasons.size > 0) void this.applyPrivacyScreen();
    this.updateSystemBars();
  }

  detachWindow(win?: window.Window | null): void {
    if (win === undefined || win === null || this.mainWindow === win) {
      this.mainWindow = null;
    }
  }

  private updateSystemBars(): void {
    if (this.mainWindow === null) return;
    const palette = paletteForMode(this.darkMode);
    const ink = palette.ink;
    const bgHex = palette.bg;
    try {
      this.mainWindow.setWindowBackgroundColor(bgHex);
    } catch {
      // Best-effort immersive window background sync
    }
    try {
      this.mainWindow.setWindowSystemBarProperties({
        statusBarColor: '#00000000',
        navigationBarColor: '#00000000',
        statusBarContentColor: ink,
        navigationBarContentColor: ink,
      }).catch(() => {});
    } catch {
      // Window may already be destroyed or unavailable
    }
  }

  private async applyPrivacyScreen(): Promise<boolean> {
    const enabled: boolean = this.privacyReasons.size > 0;
    const win = this.mainWindow;
    if (win === null) return false;
    try {
      await win.setWindowPrivacyMode(enabled);
      return win === this.mainWindow;
    } catch {
      hilog.warn(0, 'Hermesh', 'Window privacy update failed');
      return false;
    }
  }

  async retainPrivacyScreen(reason: string): Promise<boolean> {
    this.privacyReasons.add(reason);
    return this.applyPrivacyScreen();
  }

  releasePrivacyScreen(reason: string): void {
    if (!this.privacyReasons.delete(reason)) return;
    void this.applyPrivacyScreen();
  }

  clearPrivacyScreen(): void {
    this.privacyReasons.clear();
    void this.applyPrivacyScreen();
  }

  async setPrivacyScreen(enabled: boolean): Promise<boolean> {
    if (enabled) {
      this.privacyReasons.add('signing');
    } else {
      this.privacyReasons.delete('signing');
    }
    return this.applyPrivacyScreen();
  }

  setKeepScreenOn(enabled: boolean): void {
    if (this.mainWindow === null) {
      return;
    }
    try {
      this.mainWindow.setWindowKeepScreenOn(enabled).catch(() => hilog.warn(0, 'Hermesh', 'Keep screen on failed'));
    } catch {
      // Best-effort keep-screen-on
    }
  }

  setLayoutMetrics(wide: boolean, topVp: number, bottomVp: number, widthVp: number = 390): void {
    this.wideLayout = wide;
    this.windowWidthVp = widthVp > 0 ? widthVp : wide ? 800 : 390;
    this.topInsetVp = topVp;
    this.bottomInsetVp = bottomVp;
    this.notify();
  }

  setKeyboardHeightVp(heightVp: number): void {
    const next = heightVp > 0 ? Math.round(heightVp) : 0;
    if (this.keyboardHeightVp === next) return;
    this.keyboardHeightVp = next;
    this.notify();
  }

  sidebarFits(): boolean {
    return this.wideLayout && sidebarFits(this.windowWidthVp, this.menuWidth, this.panelBeside);
  }

  setPanelBeside(open: boolean): void {
    if (this.panelBeside === open) return;
    this.panelBeside = open;
    this.notify();
  }

  absorbSidePanelRoute(route: AppRouteEntry): void {
    this.pendingSidePanelRoute = route;
    const sid = route.sessionId;
    this.routeStack = this.routeStack.filter((r: AppRouteEntry) =>
      !(
        r.sessionId === sid &&
        (r.kind === 'SessionFile' || r.kind === 'SessionFolder' || r.kind === 'SessionAttachment')
      )
    );
    this.notify();
  }

  consumePendingSidePanelRoute(sessionId: string): AppRouteEntry | null {
    if (this.pendingSidePanelRoute !== null && this.pendingSidePanelRoute.sessionId === sessionId) {
      const r = this.pendingSidePanelRoute;
      this.pendingSidePanelRoute = null;
      return r;
    }
    return null;
  }

  isSidebarExpanded(): boolean {
    return this.sidebarFits() && !this.menuRail;
  }

  isRailVisible(): boolean {
    return this.wideLayout && !this.isSidebarExpanded();
  }

  setSystemColorMode(isDark: boolean): void {
    this.systemDarkMode = isDark;
    this.applyAppearanceMode();
  }

  setAppearanceMode(mode: string): void {
    if (this.isDemo) {
      this.demoAppearanceMode = mode;
      this.applyAppearanceMode();
      this.notify();
      return;
    }
    this.appearanceMode = mode;
    this.setPref('appearance', mode);
    this.applyAppearanceMode();
    this.notify();
  }

  effectiveAppearanceMode(): string {
    if (this.isDemo && this.demoAppearanceMode.length > 0) {
      return this.demoAppearanceMode;
    }
    return this.appearanceMode;
  }

  toggleDarkMode(): void {
    const next = this.darkMode ? 'light' : 'dark';
    this.setAppearanceMode(next);
  }

  private applyAppearanceMode(): void {
    const active = this.effectiveAppearanceMode();
    if (active === 'dark') {
      this.darkMode = true;
    } else if (active === 'light') {
      this.darkMode = false;
    } else {
      this.darkMode = this.systemDarkMode;
    }
    this.updateSystemBars();
  }

  // --- Preferences & Persistent Composer Drafts ---

  getPref(key: string, fallback: string = ''): string {
    const v = this.prefsMap[key];
    return v !== undefined ? v : fallback;
  }

  setPref(key: string, value: string): void {
    this.prefsMap[key] = value;
    if (key === 'guide') {
      this.guideState = value;
    } else if (key === 'guide.step') {
      this.guideStep = value;
    }
    this.persistPrefs();
  }

  hasCustomSessionOrder(): boolean {
    const orders = this.sessionOrders();
    const keys = Object.keys(orders);
    for (let i = 0; i < keys.length; i++) {
      const ids = orders[keys[i]];
      if (Array.isArray(ids) && ids.length > 0) return true;
    }
    return false;
  }

  resetCustomSessionOrder(): void {
    this.prefsMap['session.order.' + this.world.status.ownerId] = '{}';
    this.persistPrefs();
    this.notify();
  }

  isWatchedLive(): boolean {
    return this.watchedLive;
  }

  getNetworkKind(): string {
    return this.networkKind;
  }

  isNetworkOffline(): boolean {
    return this.networkKind === 'offline';
  }

  environmentConnection(m: MachineDto): EnvironmentConnectionDto {
    const st = this.world.status;
    const relayDown = this.relayDownSinceMs > 0 && Date.now() - this.relayDownSinceMs > 10000;
    return resolveEnvironmentConnectionState(
      {
        local: m.local,
        online: m.online,
        paused: m.paused,
        syncing: m.syncing,
        unreachable: m.unreachableError.length > 0,
        tunnelPhase: m.tunnelPhase,
        tunnelRttMs: m.tunnelRttMs,
        runningSessions: m.runningSessions,
      },
      {
        networkOffline: this.networkKind === 'offline',
        watched: this.watchedLive,
        relayConnected: st.relayConnected,
        relayReconnecting: st.relayRetryCount > 0 || relayDown,
      }
    );
  }

  getBoolPref(key: string, fallback: boolean = false): boolean {
    const v = this.prefsMap[key];
    if (v === undefined) return fallback;
    return v === 'true' || v === '1';
  }

  setBoolPref(key: string, value: boolean): void {
    this.setPref(key, value ? 'true' : 'false');
  }

  sessionOrders(): Record<string, string[]> {
    try {
      return JSON.parse(this.getPref('session.order.' + this.world.status.ownerId, '{}')) as Record<string, string[]>;
    } catch {
      return {};
    }
  }

  dropSession(id: string, section: SessionSectionDto, target: string): void {
    const source = this.world.sessions.find((s: SessionCardDto) => s.sessionId === id);
    if (!source || source.status === 'archived' || !id || id === target) return;
    if (section.grouping === 'machine' && source.machineId !== section.key) {
      this.dropSessionOnMachine(id, section.key, section.title);
      return;
    }
    if (section.grouping === 'pinned' && !source.pinned) {
      const eng = this.getEngine();
      if (eng !== null) {
        eng.setSessionPinned(source.machineId, id, true).catch(() => {});
      }
      const ordered = section.rows
        .filter((r: SessionTreeRowDto) => !r.indentLevel && r.sessionId !== id)
        .map((r: SessionTreeRowDto) => r.sessionId);
      const slot = target.length > 0 && ordered.includes(target) ? ordered.indexOf(target) : 0;
      ordered.splice(slot, 0, id);
      const orders = this.sessionOrders();
      const rest = (orders[section.id] ?? []).filter((sid: string) => !ordered.includes(sid));
      orders[section.id] = ordered.concat(rest);
      this.setPref('session.order.' + this.world.status.ownerId, JSON.stringify(orders));
      triggerHaptic('selection');
      this.notify();
      return;
    }
    const ordered = section.rows.filter((r: SessionTreeRowDto) => !r.indentLevel).map((r: SessionTreeRowDto) => r.sessionId);
    if (!ordered.includes(id) || !ordered.includes(target) || section.grouping === 'archived') return;
    const slot = ordered.indexOf(target);
    ordered.splice(ordered.indexOf(id), 1);
    ordered.splice(slot, 0, id);
    const orders = this.sessionOrders();
    const rest = (orders[section.id] ?? []).filter((sid: string) => !ordered.includes(sid));
    orders[section.id] = ordered.concat(rest);
    this.setPref('session.order.' + this.world.status.ownerId, JSON.stringify(orders));
    this.notify();
  }

  dropSessionOnMachine(id: string, targetMachineId: string, targetMachineName: string = ''): void {
    const source = this.world.sessions.find((s: SessionCardDto) => s.sessionId === id);
    if (!source || source.status === 'archived' || !id || source.machineId === targetMachineId) return;
    let name = targetMachineName.trim();
    if (name.length === 0) {
      const target = this.world.machines.find((m: MachineDto) => m.machineId === targetMachineId);
      name = target !== undefined ? target.name : targetMachineId;
    }
    const eng = this.getEngine();
    const pre = eng !== null ? eng.preflightSessionMigration(id, targetMachineId) : null;
    if (pre !== null && pre.level === 'blocked') {
      triggerHaptic('warning');
      this.showToast(migrationBlockedMessage(pre.reason, name));
      return;
    }
    this.openSheet(createSheetEntry('MigrateSession', id, targetMachineId));
  }

  getNotificationPrefs(): NotificationPrefsDto {
    const raw = this.getPref('notificationPrefs', '');
    if (raw.length > 0) {
      try {
        const p = JSON.parse(raw) as NotificationPrefsDto;
        return {
          onlyInUse: p.onlyInUse === true,
          herReplies: p.herReplies !== false,
          results: p.results !== false,
          sessionsStarted: p.sessionsStarted === true,
          herRequests: p.herRequests !== false,
          questions: p.questions !== false,
        };
      } catch {
        // Use defaults
      }
    }
    return {
      onlyInUse: false,
      herReplies: true,
      results: true,
      sessionsStarted: false,
      herRequests: true,
      questions: true,
    };
  }

  setNotificationPrefs(prefs: NotificationPrefsDto): void {
    this.setPref('notificationPrefs', JSON.stringify(prefs));
    invalidatePushRegistration();
    this.refreshPushRegistration();
    this.notify();
  }

  getComposerDraft(key: string): ComposerDraftDto {
    const hit = this.draftsMap[key];
    if (hit !== undefined) {
      return {
        text: hit.text ?? '',
        planMode: hit.planMode === true,
        quotes: hit.quotes ?? [],
        attachments: hit.attachments ?? [],
      };
    }
    return { text: '', planMode: false, quotes: [], attachments: [] };
  }

  saveComposerDraft(key: string, draft: ComposerDraftDto): void {
    if (
      draft.text.trim().length === 0 &&
      !draft.planMode &&
      draft.quotes.length === 0 &&
      draft.attachments.length === 0
    ) {
      this.clearComposerDraft(key);
      return;
    }
    this.draftsMap[key] = {
      text: draft.text,
      planMode: draft.planMode,
      quotes: draft.quotes,
      attachments: draft.attachments,
    };
    this.persistDrafts();
  }

  clearComposerDraft(key: string): void {
    const next: Record<string, ComposerDraftDto> = {};
    const keys = Object.keys(this.draftsMap);
    for (let i = 0; i < keys.length; i++) {
      const k = keys[i];
      if (k !== key) {
        next[k] = this.draftsMap[k];
      }
    }
    this.draftsMap = next;
    this.persistDrafts();
  }

  private loadPrefsAndDrafts(): void {
    if (this.el2FilesDir.length === 0) return;
    const dec = new util.TextDecoder('utf-8');
    try {
      const rawP = readBinaryFile(`${this.el2FilesDir}/prefs.json`);
      if (rawP !== null && rawP.length > 1) {
        this.prefsMap = JSON.parse(dec.decodeToString(rawP)) as Record<string, string>;
      }
    } catch {
      this.prefsMap = {};
    }
    this.appearanceMode = this.getPref('appearance', 'system');
    this.applyAppearanceMode();
    this.guideState = this.getPref('guide', 'done');
    this.guideStep = this.getPref('guide.step', '');
    this.menuRail = this.getBoolPref('menuRail', false);
    this.menuWidth = Math.max(240, Math.min(400, Number(this.getPref('menuWidth')) || 322));
    const defaultRoot = this.getBoolPref('herLater', false) ? 'NewSession' : 'Her';
    this.root = defaultRoot;
    this.activeTab = defaultRoot;

    try {
      const rawD = readBinaryFile(`${this.el2FilesDir}/drafts.json`);
      if (rawD !== null && rawD.length > 1) {
        this.draftsMap = JSON.parse(dec.decodeToString(rawD)) as Record<string, ComposerDraftDto>;
      }
    } catch {
      this.draftsMap = {};
    }
  }

  private persistPrefs(): void {
    if (this.el2FilesDir.length === 0) return;
    try {
      const enc = new util.TextEncoder();
      writeBinaryFileAtomic(`${this.el2FilesDir}/prefs.json`, enc.encodeInto(JSON.stringify(this.prefsMap)));
    } catch {
      // Best-effort persistence
    }
  }

  private persistDrafts(): void {
    if (this.el2FilesDir.length === 0) return;
    try {
      const enc = new util.TextEncoder();
      writeBinaryFileAtomic(`${this.el2FilesDir}/drafts.json`, enc.encodeInto(JSON.stringify(this.draftsMap)));
    } catch {
      // Best-effort persistence
    }
  }

  // --- Navigation Actions (Root / Route Stack / Sheets / Drawer / Back) ---

  revealHerRun(runId: string): void {
    this.herRevealRunId = runId;
    this.herRevealMessageKey = '';
    this.notify();
  }

  revealHerMessage(messageKey: string): void {
    this.herRevealMessageKey = messageKey;
    this.herRevealRunId = '';
    this.notify();
  }

  consumeHerReveal(): void {
    if (this.herRevealRunId.length === 0 && this.herRevealMessageKey.length === 0) return;
    this.herRevealRunId = '';
    this.herRevealMessageKey = '';
    this.notify();
  }

  openRoot(
    rootName: string,
    machineId: string = '',
    projectId: string = '',
    agent: string = '',
    roleIsHer: boolean = false
  ): void {
    this.root = rootName;
    this.activeTab = rootName === 'Machines' ? 'Environments' : rootName;
    this.routeStack = [];
    this.drawerOpen = false;
    this.accountSheetOpen = false;
    this.accountRouteStack = [];
    this.activeSheet = null;
    this.sheetBackHandler = null;
    if (rootName === 'NewSession') {
      this.newSessionTargetMachineId = machineId;
      this.newSessionTargetProjectId = projectId;
      this.newSessionTargetAgent = agent;
      this.newSessionRoleIsHer = roleIsHer;
      this.newSessionSeq++;
      this.selectedSessionId = '';
      this.rootSessionId = '';
      this.rootMachineId = '';
    } else if (rootName === 'Session') {
      this.selectedMachineId = machineId;
      this.selectedSessionId = projectId;
      this.rootMachineId = machineId;
      this.rootSessionId = projectId;
    } else {
      if (rootName === 'Her' && this.engine !== null) {
        this.engine.her.setConversation('', false, '');
      }
      this.selectedSessionId = '';
      this.rootSessionId = '';
      this.rootMachineId = '';
    }
    this.notify();
  }

  openSessionById(sessionId: string, machineId: string = '', asRoot: boolean = false): void {
    if (sessionId.length === 0) return;
    let resolvedMachine = machineId;
    for (let i = 0; i < this.world.sessions.length; i++) {
      if (this.world.sessions[i].sessionId === sessionId) {
        if (resolvedMachine.length === 0) {
          resolvedMachine = this.world.sessions[i].machineId;
        }
        break;
      }
    }
    this.drawerOpen = false;
    this.accountSheetOpen = false;
    this.accountRouteStack = [];
    this.activeSheet = null;
    this.sheetBackHandler = null;
    this.selectedMachineId = resolvedMachine;
    this.selectedSessionId = sessionId;
    if (asRoot) {
      this.root = 'Session';
      this.rootSessionId = sessionId;
      this.rootMachineId = resolvedMachine;
      this.routeStack = [];
    } else {
      if (
        this.routeStack.length === 0 &&
        this.root === 'Session' &&
        this.rootSessionId === sessionId
      ) {
        this.notify();
        return;
      }
      if (this.routeStack.length > 0) {
        const top = this.routeStack[this.routeStack.length - 1];
        const topSid = top.sessionId.length > 0 ? top.sessionId : top.id;
        if (top.kind === 'Session' && topSid === sessionId) {
          this.notify();
          return;
        }
      }
      const r = createRouteEntry('Session', sessionId, resolvedMachine);
      r.sessionId = sessionId;
      this.routeStack = [...this.routeStack, r];
    }
    this.notify();
  }

  openSession(session: SessionCardDto): void {
    this.openSessionById(session.sessionId, session.machineId, false);
  }

  closeSession(): void {
    if (this.routeStack.length > 0 && this.routeStack[this.routeStack.length - 1].kind === 'Session') {
      this.popRoute();
      return;
    }
    this.selectedSessionId = '';
    this.rootSessionId = '';
    this.rootMachineId = '';
    if (this.root === 'Session') {
      this.openRoot('NewSession');
      return;
    }
    this.notify();
  }

  pushRoute(entry: AppRouteEntry): void {
    this.drawerOpen = false;
    if (this.accountSheetOpen) {
      this.accountRouteStack = [...this.accountRouteStack, entry];
    } else {
      this.routeStack = [...this.routeStack, entry];
    }
    this.notify();
  }

  pushMainRoute(entry: AppRouteEntry): void {
    this.drawerOpen = false;
    this.accountSheetOpen = false;
    this.accountRouteStack = [];
    this.routeStack = [...this.routeStack, entry];
    this.notify();
  }

  popRoute(): boolean {
    if (this.accountSheetOpen) {
      if (this.eraseInProgress) {
        return true;
      }
      if (this.accountRouteStack.length > 0) {
        this.accountRouteStack = this.accountRouteStack.slice(0, this.accountRouteStack.length - 1);
        this.notify();
        return true;
      }
      this.closeAccountSettings();
      return true;
    }
    if (this.routeStack.length > 0) {
      if (this.eraseInProgress) {
        return true;
      }
      this.routeStack = this.routeStack.slice(0, this.routeStack.length - 1);
      if (this.routeStack.length === 0) {
        this.selectedSessionId = this.root === 'Session' ? this.rootSessionId : '';
        this.selectedMachineId = this.root === 'Session' ? this.rootMachineId : '';
      } else {
        const top = this.routeStack[this.routeStack.length - 1];
        if (top.kind === 'Session') {
          this.selectedSessionId = top.sessionId.length > 0 ? top.sessionId : top.id;
          this.selectedMachineId = top.machineId;
        }
      }
      this.notify();
      return true;
    }
    return false;
  }

  openAccountSettings(): void {
    this.drawerOpen = false;
    this.accountRouteStack = [];
    this.accountSheetOpen = true;
    this.notify();
  }

  closeAccountSettings(): void {
    if (this.eraseInProgress) {
      return;
    }
    this.accountSheetOpen = false;
    this.accountRouteStack = [];
    this.notify();
  }

  openSheet(entry: AppSheetEntry): void {
    if (entry.kind === 'Account') {
      this.openAccountSettings();
      return;
    }
    this.sheetBackHandler = null;
    this.activeSheet = entry;
    this.notify();
  }

  closeSheet(): void {
    this.sheetBackHandler = null;
    this.activeSheet = null;
    this.notify();
  }

  setSheetBackHandler(handler: (() => boolean) | null): void {
    this.sheetBackHandler = handler;
  }

  dismissPairingCode(code: string): void {
    if (code.length > 0) {
      this.dismissedPairingCodes.add(code);
      this.notify();
    }
  }

  isPairingDismissed(code: string): boolean {
    return this.dismissedPairingCodes.has(code);
  }

  reconnectNetworkNow(): void {
    try {
      napi.coreNetworkChanged();
    } catch {
      // Ignore in Demo mode
    }
    if (this.engine !== null) {
      this.engine.her.reconnectNow();
    }
  }

  setDrawerOpen(open: boolean): void {
    if (open) this.dismissKeyboard();
    this.drawerOpen = open;
    this.notify();
  }

  saveMenuWidth(width: number): void {
    this.menuWidth = width;
    this.setPref('menuWidth', String(width));
    this.notify();
  }

  setMenuRail(rail: boolean): void {
    this.menuRail = rail;
    this.setBoolPref('menuRail', rail);
    this.notify();
  }

  promoteSessionToHer(sessionId: string): void {
    if (sessionId.length === 0 || this.knownHerSessionIds.has(sessionId)) {
      return;
    }
    this.knownHerSessionIds.add(sessionId);
    this.notify();
  }

  isKnownHerSession(sessionId: string): boolean {
    if (sessionId.length === 0) return false;
    if (this.knownHerSessionIds.has(sessionId)) return true;
    for (let i = 0; i < this.world.sessions.length; i++) {
      if (this.world.sessions[i].sessionId === sessionId) {
        return this.world.sessions[i].isHer;
      }
    }
    return false;
  }

  activeHerDraftKey(): string {
    for (let i = this.routeStack.length - 1; i >= 0; i--) {
      const r = this.routeStack[i];
      if (r.kind === 'Session') {
        const sid = r.sessionId.length > 0 ? r.sessionId : r.id;
        if (sid.length > 0 && this.isKnownHerSession(sid)) {
          return `her-conv:${sid}`;
        }
        break;
      }
    }
    if (this.selectedSessionId.length > 0 && this.isKnownHerSession(this.selectedSessionId)) {
      return `her-conv:${this.selectedSessionId}`;
    }
    if (this.root === 'Session' && this.rootSessionId.length > 0 && this.isKnownHerSession(this.rootSessionId)) {
      return `her-conv:${this.rootSessionId}`;
    }
    return 'her-main';
  }

  setGuideState(state: string, step: string = ''): void {
    this.guideState = state;
    this.guideStep = step;
    this.setPref('guide', state);
    this.setPref('guide.step', step);
    this.notify();
  }

  putOffReminder(id: string): void {
    const closed: PutOffReminderDto = { id: id, atSec: Math.floor(Date.now() / 1000) };
    this.keepPutOffReminders([...this.putOffReminders.filter((x: PutOffReminderDto) => x.id !== id), closed]);
    this.notify();
  }

  private keepPutOffReminders(list: Array<PutOffReminderDto>): void {
    this.putOffReminders = list;
    if (!this.isDemo) {
      this.setPref('reminders.putOff', JSON.stringify(list));
    }
  }

  private savedPutOffReminders(): Array<PutOffReminderDto> {
    try {
      return JSON.parse(this.getPref('reminders.putOff', '[]')) as Array<PutOffReminderDto>;
    } catch {
      return [];
    }
  }

  /** A closed reminder of a problem that is over may come again, and a guide put off with no step left is done. */
  private settleReminders(eng: HermeshEngine): void {
    if (this.isDemo || !this.world.loaded) {
      return;
    }
    const left = eng.withoutSolvedReminders(this.putOffReminders);
    if (left.length !== this.putOffReminders.length) {
      this.keepPutOffReminders(left);
    }
    if (this.guideState === 'later' && eng.getNextGuideStep() === null) {
      this.setPref('guide', 'done');
    }
  }

  /** Opens the environments page for one of them: its card is in view, and ringed for a moment. */
  showMachine(machineId: string): void {
    this.shownMachineId = machineId;
    this.openRoot('Machines');
  }

  takeShownMachine(): string {
    const id = this.shownMachineId;
    this.shownMachineId = '';
    return id;
  }

  handleBackPress(): boolean {
    if (this.problemAlert.length > 0) {
      this.dismissProblem();
      return true;
    }
    if (this.signingBatch !== null) {
      if (!this.signingBusy) {
        this.cancelCurrentSigningBatch();
      }
      return true;
    }
    if (this.joinMatchOverlay !== null) {
      this.dismissJoinMatchOverlay();
      return true;
    }
    if (this.activeScreen !== null) {
      this.closeScreenControl();
      return true;
    }
    if (this.activeSheet !== null) {
      if (this.sheetBackHandler !== null && this.sheetBackHandler()) {
        return true;
      }
      this.closeSheet();
      return true;
    }
    if (this.eraseInProgress) {
      return true;
    }
    if (this.accountSheetOpen) {
      if (this.accountRouteStack.length > 0) {
        this.popRoute();
      } else {
        this.closeAccountSettings();
      }
      return true;
    }
    if (this.drawerOpen) {
      this.setDrawerOpen(false);
      return true;
    }
    if (this.sessionBackHandler?.()) {
      return true;
    }
    if (this.popRoute()) {
      return true;
    }
    if (this.selectedSessionId.length > 0) {
      this.closeSession();
      return true;
    }
    return false;
  }

  attentionCount(): number {
    let count = 0;
    for (let i = 0; i < this.world.pairings.length; i++) {
      if (!this.isPairingDismissed(this.world.pairings[i].code)) {
        count += 1;
      }
    }
    for (let i = 0; i < this.world.sessions.length; i++) {
      if (this.world.sessions[i].needsAttention) {
        count += 1;
      }
    }
    return count;
  }

  // --- Anti-flicker Sync Status Bar Evaluation ---

  private evaluateSyncLine(snapshot: WorldSnapshotDto): void {
    if (this.phase !== 'Ready' || this.isDemo) {
      this.clearSyncBannerImmediate();
      return;
    }
    let nextText = '';
    let nextOffline = false;
    if (!this.watchedLive || !snapshot.loaded) {
      nextText = L('Connecting to Hermesh…');
    } else if (!snapshot.status.relayConnected) {
      const now = Date.now();
      if (this.relayDownSinceMs === 0) {
        this.relayDownSinceMs = now;
      }
      if (now - this.relayDownSinceMs > 10000) {
        nextText = L('Can’t reach Hermesh');
        nextOffline = true;
      } else {
        nextText = L('Connecting to Hermesh…');
        if (this.syncTickTimer < 0) {
          this.syncTickTimer = setTimeout(() => {
            this.syncTickTimer = -1;
            this.evaluateSyncLine(this.world);
            this.notify();
          }, 1000);
        }
      }
    } else {
      this.relayDownSinceMs = 0;
      if (this.syncTickTimer >= 0) {
        clearTimeout(this.syncTickTimer);
        this.syncTickTimer = -1;
      }
      const syncingNames: Array<string> = [];
      for (let i = 0; i < snapshot.machines.length; i++) {
        const m = snapshot.machines[i];
        if (m.online && m.syncing) {
          syncingNames.push(m.name);
        }
      }
      if (syncingNames.length === 1) {
        nextText = L('Updating from %@…', syncingNames[0]);
      } else if (syncingNames.length > 1) {
        nextText = L('Updating from %lld machines…', syncingNames.length);
      }
    }

    if (nextText.length > 0) {
      if (this.syncHideTimer >= 0) {
        clearTimeout(this.syncHideTimer);
        this.syncHideTimer = -1;
      }
      if (this.syncText.length > 0) {
        this.syncText = nextText;
        this.syncOffline = nextOffline;
      } else if (this.syncShowTimer < 0) {
        const pendingText = nextText;
        const pendingOffline = nextOffline;
        this.syncShowTimer = setTimeout(() => {
          this.syncShowTimer = -1;
          this.syncText = pendingText;
          this.syncOffline = pendingOffline;
          this.syncVisibleSinceMs = Date.now();
          this.notify();
        }, 400);
      }
    } else {
      if (this.syncShowTimer >= 0) {
        clearTimeout(this.syncShowTimer);
        this.syncShowTimer = -1;
      }
      if (this.syncText.length > 0 && this.syncHideTimer < 0) {
        const elapsed = Date.now() - this.syncVisibleSinceMs;
        const waitMs = Math.max(0, 500 - elapsed);
        if (waitMs === 0) {
          this.syncText = '';
          this.syncOffline = false;
        } else {
          this.syncHideTimer = setTimeout(() => {
            this.syncHideTimer = -1;
            this.syncText = '';
            this.syncOffline = false;
            this.notify();
          }, waitMs);
        }
      }
    }
  }

  private clearSyncBannerImmediate(): void {
    if (this.syncShowTimer >= 0) {
      clearTimeout(this.syncShowTimer);
      this.syncShowTimer = -1;
    }
    if (this.syncHideTimer >= 0) {
      clearTimeout(this.syncHideTimer);
      this.syncHideTimer = -1;
    }
    if (this.syncTickTimer >= 0) {
      clearTimeout(this.syncTickTimer);
      this.syncTickTimer = -1;
    }
    this.syncText = '';
    this.syncOffline = false;
  }

  showToast(message: string, onUndo: (() => void) | null = null): void {
    if (this.toastTimer >= 0) {
      clearTimeout(this.toastTimer);
      this.toastTimer = -1;
    }
    this.toast = {
      message: message,
      canUndo: onUndo !== null,
      onUndo: onUndo ?? (() => {}),
    };
    this.notify();
    const durationMs: number = onUndo !== null ? 5000 : 2400;
    this.toastTimer = setTimeout(() => {
      this.toast = null;
      this.toastTimer = -1;
      this.notify();
    }, durationMs);
  }

  dismissToast(): void {
    if (this.toastTimer >= 0) {
      clearTimeout(this.toastTimer);
      this.toastTimer = -1;
    }
    this.toast = null;
    this.notify();
  }

  showProblem(message: string): void {
    this.problemAlert = message;
    this.notify();
  }

  dismissProblem(): void {
    this.problemAlert = '';
    this.notify();
  }

  // --- Boot & Engine Lifecycle ---

  private saveDebugJoinTicket(json: string): void {
    if (DEBUG) {
      const enc = new util.TextEncoder();
      writeBinaryFileAtomic(`${this.el2FilesDir}/e2e-join-ticket.json`, enc.encodeInto(json));
    }
  }

  async boot(
    ctx: common.UIAbilityContext,
    bundleLibDir: string,
    el2FilesDir: string,
    params: LaunchAutomationParams,
    tempDir: string = ''
  ): Promise<void> {
    this.abilityCtx = ctx;
    this.bundleLibDir = bundleLibDir;
    this.el2FilesDir = el2FilesDir;
    this.tempDir = tempDir.length > 0 ? tempDir : `${el2FilesDir}/tmp`;
    this.e2eAllowNoPin = DEBUG && params.e2eAllowNoPin;

    this.loadPrefsAndDrafts();

    if (params.deepLinkUri.length > 0) {
      this.pendingDeepLink = params.deepLinkUri;
    }

    if (params.autoDemo) {
      this.enterDemoMode();
      return;
    }

    this.loadCachedWorld();

    try {
      const masterKey = await ensureMasterFileKey(el2FilesDir);
      try {
        const rc = napi.coreSetFileKey(masterKey);
        if (rc !== 0) {
          throw new Error(`HermeshCoreSetFileKey returned ${rc}`);
        }
      } finally {
        for (let i = 0; i < masterKey.length; i++) {
          masterKey[i] = 0;
        }
      }

      const rawStart = await napi.coreStartAsync(bundleLibDir, `${el2FilesDir}/hermesh`);
      const parsed = JSON.parse(rawStart) as CoreStartJson;
      if (parsed.error && parsed.error.length > 0) {
        throw new Error(parsed.error);
      }
      this.screenSocket = parsed.screenSocket ?? '';
      this.coreToken = parsed.token ?? '';

      this.startNetworkMonitor();
      this.connectLiveEngine();

      if (DEBUG) {
        if (params.e2eSetupRelay.length > 0 && this.engine !== null) {
          await this.engine.setupNewAccount(params.e2eSetupRelay, params.e2eSetupClaim);
        } else if (params.e2eJoinRelay.length > 0 && this.engine !== null) {
          const ticket = await this.engine.startJoinExisting(
            params.e2eJoinRelay,
            params.e2eJoinOwner,
            harmonyDeviceDisplayName()
          );
          this.saveDebugJoinTicket(JSON.stringify(ticket));
        }
      }

      if (hasLaunchNotificationParams(params)) {
        void this.dispatchLaunchNotificationParams(params);
      }
      if (this.pendingDeepLink.length > 0) {
        const link = this.pendingDeepLink;
        this.pendingDeepLink = '';
        await this.handleDeepLinkUri(link);
      }
    } catch (err) {
      this.phase = 'Failed';
      this.bootError = err instanceof Error ? err.message : JSON.stringify(err);
      this.notify();
    }
  }

  private connectLiveEngine(): void {
    this.detachEngine();
    this.isDemo = false;
    this.putOffReminders = this.savedPutOffReminders();
    const live = HermeshEngine.createLive(new NativeFfiTransport());
    this.engine = live;
    this.bindEngineStreams(live);
  }

  enterDemoMode(): void {
    this.detachEngine();
    this.isDemo = true;
    this.putOffReminders = [];
    this.demoAppearanceMode = '';
    this.applyAppearanceMode();
    const demo = HermeshEngine.createDemo();
    this.engine = demo;
    this.phase = 'Ready';
    this.root = 'Her';
    this.activeTab = 'Her';
    this.selectedSessionId = '';
    this.rootSessionId = '';
    this.rootMachineId = '';
    this.routeStack = [];
    this.activeSheet = null;
    this.sheetBackHandler = null;
    this.accountSheetOpen = false;
    this.accountRouteStack = [];
    this.bindEngineStreams(demo);
    this.notify();
  }

  exitDemoMode(openScanner: boolean = false): void {
    if (!this.isDemo) {
      return;
    }
    this.detachEngine();
    this.isDemo = false;
    this.selectedSessionId = '';
    this.routeStack = [];
    this.activeSheet = null;
    this.accountSheetOpen = false;
    this.world = createEmptyWorldSnapshot();
    if (this.coreToken.length > 0) {
      this.connectLiveEngine();
      if (openScanner) {
        this.scanAndRouteQr();
      }
    } else if (this.abilityCtx !== null) {
      const emptyParams = createEmptyLaunchAutomationParams();
      emptyParams.e2eAllowNoPin = this.e2eAllowNoPin;
      this.boot(this.abilityCtx, this.bundleLibDir, this.el2FilesDir, emptyParams, this.tempDir).then(() => {
        if (openScanner) {
          this.scanAndRouteQr();
        }
      });
    } else {
      this.phase = 'Onboarding';
      this.notify();
    }
  }

  resetSigning(): void {
    this.signingQueue = [];
    this.signingBatch = null;
    this.silentSigningBatch = null;
    this.signingBusy = false;
    this.signingError = '';
    this.dismissJoinMatchOverlay();
    this.releasePrivacyScreen('signing');
    this.releasePrivacyScreen('joinMatch');
  }

  detachEngine(): void {
    this.resetSigning();
    this.watchedLive = false;
    this.stopActivityHeartbeat();
    if (this.herUnsub !== null) {
      this.herUnsub();
      this.herUnsub = null;
    }
    if (this.engine !== null) {
      this.engine.stop();
      this.engine = null;
      this.syncAgentLimits();
    }
  }

  private bindEngineStreams(eng: HermeshEngine): void {
    const savedReadJson = this.getPref('sessions.readState', '');
    this.lastReadStateJson = savedReadJson;
    if (savedReadJson.length > 0) {
      eng.readTracker.loadFromJson(savedReadJson);
    }
    const rememberedHerEnv = this.getPref('her-env', '');
    if (rememberedHerEnv.length > 0) {
      eng.her.selectMachine(rememberedHerEnv);
    }
    if (this.world.cached && !this.isDemo) eng.restoreCachedHer(this.world);
    this.herState = eng.her.getState();
    this.herUnsub = eng.her.subscribe((st: HerMainStateDto) => {
      this.herState = st;
      if (st.machineId.length > 0 && st.machineId !== this.getPref('her-env', '')) {
        this.setPref('her-env', st.machineId);
      }
      // Coalesce Her updates triggered synchronously inside applyWatchEvent so each Watch frame notifies once.
      if (this.herNotifyTimer < 0) {
        this.herNotifyTimer = setTimeout(() => {
          this.herNotifyTimer = -1;
          this.notify();
        }, 0);
      }
    });

    let initialRootPicked = false;
    let initialPushTriggered = false;
    let startChecked = false;
    eng.startWatching(
      (snapshot: WorldSnapshotDto) => {
        const wasRelayConnected = this.world.status.relayConnected;
        if (this.world.cached && !snapshot.loaded && !snapshot.status.signedOut &&
          (!snapshot.status.ownerId || snapshot.status.ownerId === this.world.status.ownerId)) return;
        this.watchedLive = true;
        this.world = snapshot;
        this.settleReminders(eng);
        this.scheduleTidy();
        if (this.herNotifyTimer >= 0) {
          clearTimeout(this.herNotifyTimer);
          this.herNotifyTimer = -1;
        }
        const readJson = eng.readTracker.toJson();
        if (readJson.length > 2 && readJson !== this.lastReadStateJson) {
          this.lastReadStateJson = readJson;
          this.setPref('sessions.readState', readJson);
        }
        const readyNow = this.isDemo || (snapshot.status.initialized && !snapshot.status.signedOut);
        if (readyNow) {
          const wasOnboarding = this.phase !== 'Ready';
          if (!this.onboardingHoldActive) {
            this.phase = 'Ready';
          }
          if (!this.isDemo) {
            const ownerChanged =
              this.lastKnownOwnerId.length > 0 &&
              snapshot.status.ownerId.length > 0 &&
              snapshot.status.ownerId !== this.lastKnownOwnerId;
            if (ownerChanged) {
              this.resetOwnerNotificationState(false);
            }
            if (snapshot.status.ownerId.length > 0) {
              this.lastKnownOwnerId = snapshot.status.ownerId;
            }
          }
          if (!this.isDemo && !wasRelayConnected && snapshot.status.relayConnected) {
            eng.her.wakeRetries();
          }
          if (wasOnboarding && this.phase === 'Ready') {
            this.flushPendingNetworkChange();
          }
          if (!initialRootPicked && !this.isDemo) {
            initialRootPicked = true;
            if (this.routeStack.length === 0 && this.selectedSessionId.length === 0) {
              this.root = this.getBoolPref('herLater', false) ? 'NewSession' : 'Her';
              this.activeTab = this.root;
            }
          }
          // Corrected once the machines are known: with none, Environments has the way to a first one.
          if (!startChecked && !this.isDemo && snapshot.loaded) {
            startChecked = true;
            const anyHer = snapshot.machines.some((m: MachineDto) => m.herEnabled);
            if (anyHer && this.getBoolPref('herLater', false)) {
              this.setBoolPref('herLater', false);
            }
            if (this.routeStack.length === 0 && this.selectedSessionId.length === 0 &&
              (this.root === 'Her' || this.root === 'NewSession')) {
              if (snapshot.machines.length === 0) {
                this.root = 'Machines';
                this.activeTab = 'Environments';
              } else if (anyHer) {
                this.root = 'Her';
                this.activeTab = 'Her';
              }
            }
          }
          if (!this.isDemo && this.abilityCtx !== null && this.phase === 'Ready') {
            const herEnvCount = this.countHerEnvironments(snapshot.machines);
            writeHerEnvironmentsCount(this.el2FilesDir, herEnvCount);
            const machineSig = snapshot.machines
              .map((m) => `${m.machineId}:${m.herEnabled ? 1 : 0}`)
              .sort()
              .join(',');
            const machinesChanged = this.lastKnownMachineSig.length > 0 && machineSig !== this.lastKnownMachineSig;
            this.lastKnownMachineSig = machineSig;
            if (machinesChanged) {
              invalidatePushRegistration();
            }
            if (wasOnboarding || !initialPushTriggered || machinesChanged) {
              initialPushTriggered = true;
              this.refreshPushRegistration();
            }
            if (snapshot.loaded) {
              this.syncBadge(wasOnboarding);
            }
            this.reconcileActivityHeartbeat();
            if (snapshot.loaded) this.scheduleSaveCachedWorld(snapshot);
          }
          if (wasOnboarding && this.phase === 'Ready' && this.pendingNotificationParams !== null) {
            const pendingNotif = this.pendingNotificationParams;
            this.pendingNotificationParams = null;
            void this.dispatchLaunchNotificationParams(pendingNotif);
          }
          if (wasOnboarding && this.phase === 'Ready' && this.pendingDeepLink.length > 0) {
            const link = this.pendingDeepLink;
            this.pendingDeepLink = '';
            this.handleDeepLinkUri(link);
          }
        } else {
          if (this.phase === 'Ready' || this.lastKnownOwnerId.length > 0) {
            this.resetOwnerNotificationState(false);
          }
          this.phase = 'Onboarding';
          this.knownHerSessionIds.clear();
          this.forgetCachedWorld();
        }
        this.evaluateSyncLine(snapshot);
        this.notify();
      },
      (batch: SigningBatchDto) => {
        if (batch.refusalError.length > 0) {
          eng.rejectSigningBatch(batch.requestIds).catch(() => hilog.warn(0, 'Hermesh', 'Signing rejection failed'));
          this.showProblem(batch.refusalError);
          this.drainNextSigningBatch();
          return;
        }
        this.signingQueue.push(batch);
        this.drainNextSigningBatch();
      },
      (cancelledBatchId: string) => {
        this.signingQueue = this.signingQueue.filter((b: SigningBatchDto) => b.batchId !== cancelledBatchId);
        if (this.signingBatch?.batchId === cancelledBatchId) {
          this.signingBatch = null;
          this.signingError = '';
        }
        if (this.silentSigningBatch?.batchId === cancelledBatchId) {
          this.silentSigningBatch = null;
        }
        this.drainNextSigningBatch();
      }
    );
  }

  private isSilentSigningBatch(batch: SigningBatchDto): boolean {
    return batch.deleteOnly === true ||
      batch.createRootOnly === true ||
      (DEBUG && this.e2eAllowNoPin) ||
      batch.expected === true;
  }

  private drainNextSigningBatch(): void {
    if (this.signingBusy || this.signingBatch !== null || this.joinMatchOverlay !== null) return;
    const batch = this.signingQueue.shift();
    if (!batch) {
      this.setPrivacyScreen(false);
      this.notify();
      return;
    }
    if (batch.firstSetup) {
      this.setupCancelled = false;
    }
    this.signingError = '';
    this.setPrivacyScreen(true);
    if (this.isSilentSigningBatch(batch)) {
      this.silentSigningBatch = batch;
      this.runSigningBatch(batch, true);
      return;
    }
    this.signingBatch = batch;
    this.notify();
  }

  async approveCurrentSigningBatch(): Promise<void> {
    const batch = this.signingBatch;
    const eng = this.engine;
    if (batch === null || eng === null || this.signingBusy) {
      return;
    }
    if (batch.refusalError.length > 0) {
      await this.cancelCurrentSigningBatch();
      return;
    }
    await this.runSigningBatch(batch, false);
  }

  private async runSigningBatch(batch: SigningBatchDto, silent: boolean): Promise<void> {
    const eng = this.engine;
    if (eng === null || this.signingBusy) return;
    const active = (): boolean =>
      this.engine === eng && (silent ? this.silentSigningBatch === batch : this.signingBatch === batch);
    this.signingBusy = true;
    this.signingError = '';
    if (!silent) this.notify();
    try {
      const payloads = eng.getSigningPayloads(batch.requestIds);
      const matchInfo =
        batch.deleteOnly === true ? null : eng.computeBatchJoinMatch(batch.requestIds);
      const signed = await signBatchWithHuks(
        payloads,
        batch.reason,
        DEBUG && this.e2eAllowNoPin
      );
      if (!active()) return;
      if (matchInfo !== null && !(await this.setPrivacyScreen(true))) {
        throw new Error(L('Could not protect the pairing code from screenshots. Try again.'));
      }
      if (!active()) return;
      await eng.submitSignatures(signed);
      if (!active()) return;
      if (silent) {
        if (this.silentSigningBatch === batch) this.silentSigningBatch = null;
      } else {
        this.signingBatch = null;
      }
      if (matchInfo !== null) {
        this.joinMatchOverlay = matchInfo;
      }
    } catch (err) {
      if (!active()) return;
      const msg = err instanceof Error ? err.message : JSON.stringify(err);
      const lowerMsg = msg.toLowerCase();
      const authCancelled =
        msg.indexOf('authentication failed') === 0 ||
        lowerMsg.indexOf('authentication cancel') >= 0 ||
        msg.indexOf('12500003') >= 0 ||
        msg.indexOf('12500011') >= 0;
      const authDismissed = batch.firstSetup && batch.expected === true && authCancelled;
      if (authDismissed) {
        // iOS Signer.approve(quiet:): a cancelled first-setup biometric denies the batch silently.
        this.setupCancelled = true;
        if (silent) {
          if (this.silentSigningBatch === batch) this.silentSigningBatch = null;
        } else {
          this.signingBatch = null;
        }
        this.signingError = '';
        try {
          await eng.rejectSigningBatch(batch.requestIds);
        } catch {
          // Best-effort rejection; the waiting setup RPC reports the denied batch.
        }
        return;
      }
      const displayMsg =
        msg === 'DEVICE_LOCK_REQUIRED'
          ? L('Set a screen lock PIN or biometric in HarmonyOS Settings to protect your Hermesh owner key.')
          : msg;
      if (silent) {
        // Match iOS Signer.approve(_:quiet:): fall back to the signing sheet so the user can retry or deny cleanly.
        if (this.silentSigningBatch === batch) this.silentSigningBatch = null;
        this.signingBatch = batch;
        this.signingError = authCancelled ? '' : displayMsg;
        this.setPrivacyScreen(true);
      } else {
        this.signingError = authCancelled ? '' : displayMsg;
      }
    } finally {
      if (this.engine === eng) {
        if (silent && this.silentSigningBatch === batch) {
          this.silentSigningBatch = null;
        }
        this.signingBusy = false;
        this.drainNextSigningBatch();
        this.notify();
      }
    }
  }

  async cancelCurrentSigningBatch(): Promise<void> {
    if (this.signingBusy) return;
    const batch = this.signingBatch;
    const eng = this.engine;
    this.signingBatch = null;
    this.signingError = '';
    this.drainNextSigningBatch();
    if (batch !== null && eng !== null) {
      await eng.rejectSigningBatch(batch.requestIds);
    }
  }

  dismissJoinMatchOverlay(): void {
    this.joinMatchOverlay = null;
    this.drainNextSigningBatch();
  }

  consumeSetupCancelled(): boolean {
    const cancelled = this.setupCancelled;
    this.setupCancelled = false;
    return cancelled;
  }

  async confirmOwnerBiometric(promptTitle: string): Promise<boolean> {
    if (this.isDemo) {
      return true;
    }
    try {
      return await confirmLocalDeviceOwner(promptTitle, this.e2eAllowNoPin);
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      this.showProblem(
        msg === 'DEVICE_LOCK_REQUIRED'
          ? L('Set a screen lock PIN or biometric in HarmonyOS Settings to protect your Hermesh owner key.')
          : msg
      );
      return false;
    }
  }

  openScreenControl(machineId: string, machineName: string, isLinux: boolean = false): void {
    this.activeScreen = { machineId: machineId, machineName: machineName, isLinux: isLinux };
    this.setKeepScreenOn(true);
    this.notify();
  }

  async openRemoteDesktopWithAuth(machineId: string, machineName: string, isLinux: boolean = false): Promise<void> {
    const ok = await this.confirmOwnerBiometric(L('Control %@', machineName));
    if (!ok) return;
    this.openScreenControl(machineId, machineName, isLinux);
  }

  closeScreenControl(): void {
    this.activeScreen = null;
    this.setKeepScreenOn(false);
    this.notify();
  }

  // --- External Browser, HTTP Loopback/Discovery, Hosted OAuth PKCE, Deep Links & Notification Actions ---

  async openExternalUrl(targetUrl: string): Promise<void> {
    if (this.abilityCtx === null || targetUrl.length === 0) return;
    try {
      const want: Want = {
        action: 'ohos.want.action.viewData',
        entities: ['entity.system.browsable'],
        uri: targetUrl,
      };
      await this.abilityCtx.startAbility(want);
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      this.showToast(msg);
    }
  }

  async fetchConsoleHttp(
    targetUrl: string,
    method: string = 'GET',
    headers: Record<string, string> = {},
    bodyBytes?: Uint8Array
  ): Promise<HerConsoleHttpResponseDto> {
    const client = http.createHttp();
    try {
      const reqMethod =
        method === 'POST'
          ? http.RequestMethod.POST
          : method === 'DELETE'
            ? http.RequestMethod.DELETE
            : http.RequestMethod.GET;
      const opts: http.HttpRequestOptions = {
        method: reqMethod,
        header: headers,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 15000,
        readTimeout: 30000,
      };
      if (bodyBytes !== undefined && bodyBytes.byteLength > 0) {
        opts.extraData = bodyBytes.buffer.slice(bodyBytes.byteOffset, bodyBytes.byteOffset + bodyBytes.byteLength);
      }
      const res = await client.request(targetUrl, opts);
      const bodyStr = typeof res.result === 'string' ? res.result : JSON.stringify(res.result ?? '');
      return {
        status: res.responseCode,
        body: bodyStr,
      };
    } finally {
      client.destroy();
    }
  }

  async resolveCenterConnectUrl(centerUrl: string): Promise<string> {
    const clean = centerUrl.trim().replace(/\/+$/, '');
    try {
      const wellKnown = `${clean}/.well-known/hermesh.json`;
      const res = await this.fetchConsoleHttp(wellKnown, 'GET');
      return resolveConnectUrlFromWellKnown(clean, res.status, res.body);
    } catch {
      return clean;
    }
  }

  async startHostedOAuthSignIn(center: string = 'https://hermesh.io', resumeOwnerId: string = ''): Promise<void> {
    const rand = cryptoFramework.createRandom();
    const seed = new Uint8Array(rand.generateRandomSync(32).data);
    const pkce = createPkcePair(seed);
    this.pendingOAuthVerifier = pkce.verifier;
    this.pendingOAuthCenter = center.trim().length > 0 ? center.trim() : 'https://hermesh.io';
    this.pendingOAuthResuming = resumeOwnerId.length > 0;
    const owners: Array<string> = resumeOwnerId.length > 0 ? [resumeOwnerId] : [];
    const loginUrl = buildHostedLoginUrl(this.pendingOAuthCenter, pkce.challenge, owners, false);
    await this.openExternalUrl(loginUrl);
  }

  async handleDeepLinkUri(rawUri: string): Promise<void> {
    if (rawUri.trim().length === 0) return;
    const parsed = parseHermeshDeepLink(rawUri.trim());
    const eng = this.engine;
    if (eng === null) {
      this.pendingDeepLink = rawUri;
      return;
    }

    if (parsed.kind === 'pairing') {
      if (this.phase === 'Ready') {
        try {
          await eng.lookupPairingCode(parsed.code);
        } catch (err) {
          this.showProblem(err instanceof Error ? err.message : String(err));
          return;
        }
        this.openSheet(createSheetEntry('Pairing', parsed.code));
      } else {
        this.pendingDeepLink = rawUri;
      }
      return;
    }

    if (parsed.kind === 'shareInvite') {
      if (this.phase === 'Ready') {
        const s = createSheetEntry('AcceptShare', parsed.url);
        s.extra = parsed.url;
        this.openSheet(s);
      } else {
        this.pendingDeepLink = rawUri;
      }
      return;
    }

    if (parsed.kind === 'wake') {
      if (this.phase === 'Ready') {
        try {
          await eng.openWakeLinkCode(parsed.code);
          this.openRoot('Grants');
        } catch (err) {
          this.showProblem(err instanceof Error ? err.message : String(err));
        }
      } else {
        this.pendingDeepLink = rawUri;
      }
      return;
    }

    if (parsed.kind === 'joinInvite') {
      if (this.phase === 'Ready') {
        this.showToast(L('This iPhone has already joined'));
        return;
      }
      const switched = await this.tryResumeExistingProfile(parsed.owner);
      if (!switched) {
        this.onboardingJoinInvite = parsed;
        this.notify();
      }
      return;
    }

    if (parsed.kind === 'oauthJoin') {
      if (this.phase === 'Ready') return;
      const switched = await this.tryResumeExistingProfile(parsed.owner);
      if (!switched) {
        const relay = await this.resolveCenterConnectUrl(this.pendingOAuthCenter);
        this.onboardingJoinInvite = {
          kind: 'joinInvite',
          code: '',
          url: rawUri,
          relay: relay,
          owner: parsed.owner,
          key: '',
          name: '',
          account: parsed.account,
        };
        this.notify();
      }
      return;
    }

    if (parsed.kind === 'oauthLink') {
      if (this.phase === 'Ready') return;
      const relay = await this.resolveCenterConnectUrl(this.pendingOAuthCenter);
      if (this.pendingOAuthResuming) {
        const verifier = this.pendingOAuthVerifier;
        this.pendingOAuthResuming = false;
        this.pendingOAuthVerifier = '';
        try {
          await eng.signInAccount(parsed.code, verifier);
          this.phase = 'Ready';
          this.notify();
        } catch (err) {
          const msg = err instanceof Error ? err.message : String(err);
          const lower = msg.toLowerCase();
          if (lower.includes('another') || lower.includes('owner') || lower.includes('mismatch') || lower.includes('account')) {
            this.showProblem(
              L('This iPhone belongs to another Hermesh account. Sign in with that account, or choose Other Ways… to switch accounts.')
            );
          } else {
            this.showProblem(msg);
          }
        }
      } else {
        this.onboardingOAuthLinkCode = parsed.code;
        this.onboardingOAuthRelay = relay;
        this.notify();
      }
      return;
    }

    if (parsed.kind === 'unknown') {
      this.showToast(L('That isn’t a Hermesh code.'));
    }
  }

  private async tryResumeExistingProfile(ownerId: string): Promise<boolean> {
    if (this.engine === null || ownerId.length === 0) return false;
    try {
      const profiles = await this.engine.listProfiles();
      for (let i = 0; i < profiles.length; i++) {
        if (profiles[i].ownerId === ownerId) {
          const st = profiles[i].current ? this.world.status : await this.engine.switchProfile(profiles[i].id);
          if (!st.signedOut) {
            this.phase = 'Ready';
            this.notify();
            return true;
          }
          if (!st.hosted) {
            await this.engine.signInAccount();
            this.phase = 'Ready';
            this.notify();
            return true;
          }
          await this.startHostedOAuthSignIn(this.pendingOAuthCenter, ownerId);
          return true;
        }
      }
    } catch {
      // Fall back to fresh join flow
    }
    return false;
  }

  private countHerEnvironments(machines: Array<MachineDto>): number {
    let n = 0;
    for (let i = 0; i < machines.length; i++) {
      if (machines[i].herEnabled) n += 1;
    }
    return n;
  }

  syncBadge(force: boolean = false): void {
    if (this.isDemo || this.phase !== 'Ready' || !this.world.loaded || this.el2FilesDir.length === 0) {
      return;
    }
    syncDesktopBadge(
      this.el2FilesDir,
      this.world.sessions,
      this.world.pairings,
      this.world.machines,
      force
    );
  }

  noteHerRead(machineId: string): void {
    if (this.isDemo || machineId.length === 0 || this.el2FilesDir.length === 0) {
      return;
    }
    resolveBadgeItemInStore(this.el2FilesDir, `her:${machineId}`);
  }

  private resetOwnerNotificationState(keepOwnerPrefs: boolean): void {
    this.stopActivityHeartbeat();
    this.lastKnownOwnerId = '';
    this.lastKnownMachineSig = '';
    invalidatePushRegistration();
    if (this.el2FilesDir.length > 0) {
      clearDesktopBadge(this.el2FilesDir);
    }
    if (!keepOwnerPrefs) {
      const prefs = this.getNotificationPrefs();
      if (prefs.onlyInUse) {
        prefs.onlyInUse = false;
        this.setPref('notificationPrefs', JSON.stringify(prefs));
      }
      this.setBoolPref('notificationPrefs.onlyInUseTold', false);
    }
  }

  isShowingSession(sessionId: string): boolean {
    if (
      this.isBackgrounded ||
      this.phase !== 'Ready' ||
      this.drawerOpen ||
      this.activeSheet !== null ||
      this.accountSheetOpen ||
      sessionId.length === 0
    ) {
      return false;
    }
    if (this.routeStack.length > 0) {
      const top = this.routeStack[this.routeStack.length - 1];
      return top.kind === 'Session' && (top.sessionId === sessionId || top.id === sessionId);
    }
    return this.root === 'Session' && (this.rootSessionId === sessionId || this.selectedSessionId === sessionId);
  }

  isShowingHer(machineId: string, botId: string): boolean {
    if (
      this.isBackgrounded ||
      this.phase !== 'Ready' ||
      this.root !== 'Her' ||
      this.routeStack.length > 0 ||
      this.drawerOpen ||
      this.activeSheet !== null ||
      this.accountSheetOpen ||
      machineId.length === 0
    ) {
      return false;
    }
    if (this.herState.machineId !== machineId) {
      return false;
    }
    if (botId.length > 0 && this.herState.botId.length > 0 && this.herState.botId !== botId) {
      return false;
    }
    return true;
  }

  isShowingPairing(code: string): boolean {
    return (
      !this.isBackgrounded &&
      this.phase === 'Ready' &&
      this.activeSheet !== null &&
      this.activeSheet.kind === 'Pairing' &&
      this.activeSheet.id === code
    );
  }

  async handleForegroundPushPayload(rawPayload: string): Promise<void> {
    if (this.isDemo || this.el2FilesDir.length === 0 || rawPayload.length === 0) {
      return;
    }
    if (await syncRelayNotices(this.el2FilesDir, rawPayload)) {
      this.syncBadge(true);
      return;
    }
    const herEnvs = this.countHerEnvironments(this.world.machines);
    const notice = await decryptPushPayloadNotice(this.el2FilesDir, rawPayload, herEnvs);
    if (notice === null) {
      return;
    }
    if (notice.silent) {
      await syncRelayNotices(this.el2FilesDir, rawPayload);
      this.syncBadge(true);
      return;
    }

    // Foreground banner suppression matching iOS HermeshApp.swift:84-103
    const herMachine = notice.info['her'] ?? '';
    const herBot = notice.info['bot'] ?? '';
    if (herMachine.length > 0 && this.isShowingHer(herMachine, herBot)) {
      this.syncBadge(true);
      return;
    }
    const sessionId = notice.info['session'] ?? '';
    if (sessionId.length > 0 && this.isShowingSession(sessionId)) {
      this.syncBadge(true);
      return;
    }
    const pairingCode = notice.info['pairing'] ?? '';
    if (pairingCode.length > 0 && this.isShowingPairing(pairingCode)) {
      this.syncBadge(true);
      return;
    }
    if (this.abilityCtx !== null) {
      await publishNoticeNotification(this.abilityCtx, this.el2FilesDir, notice, rawPayload);
    }
  }

  private async openShareNotice(offerId: string): Promise<void> {
    const eng = this.engine;
    if (eng === null || offerId.length === 0) return;
    let req: SharingOverviewRequestItemDto | undefined = undefined;
    let inv: InviteForMeItemDto | undefined = undefined;
    for (let attempt = 0; attempt < 11; attempt++) {
      const ov = eng.getSharingOverview();
      req = ov.requests.find((r: SharingOverviewRequestItemDto) => r.offerId === offerId);
      inv = ov.invitesForMe.find((v: InviteForMeItemDto) => v.offerId === offerId);
      if (req !== undefined || inv !== undefined) {
        break;
      }
      if (attempt < 10) {
        await new Promise<void>((resolve) => setTimeout(resolve, 100));
      }
    }
    this.drawerOpen = false;
    if (req !== undefined) {
      if (req.here) {
        const s = createSheetEntry('Share', req.sessionId, req.machineId);
        s.sessionId = req.sessionId;
        this.openSheet(s);
      } else {
        this.activeSheet = null;
        this.showToast(L('Confirm it on the device where you made the invite.'));
        this.notify();
      }
      return;
    }
    if (inv !== undefined) {
      const s = createSheetEntry('AcceptShare', inv.link);
      s.extra = inv.link;
      this.openSheet(s);
    }
  }

  async dispatchLaunchNotificationParams(params: LaunchAutomationParams): Promise<void> {
    if (!hasLaunchNotificationParams(params)) {
      return;
    }
    const eng = this.engine;
    if (eng === null || this.phase !== 'Ready') {
      this.pendingNotificationParams = params;
      return;
    }

    let resolved = params;
    if (
      resolved.notifyRawPayload.length > 0 &&
      resolved.notifySessionId.length === 0 &&
      resolved.notifyHerMachineId.length === 0 &&
      resolved.notifyMachineId.length === 0 &&
      resolved.notifyPairingCode.length === 0 &&
      resolved.notifyShareOfferId.length === 0 &&
      resolved.notifyPublishSessionId.length === 0
    ) {
      try {
        const decoded = await decryptPushPayloadNotice(
          this.el2FilesDir,
          resolved.notifyRawPayload,
          this.countHerEnvironments(this.world.machines)
        );
        if (decoded !== null) {
          const next = createEmptyLaunchAutomationParams();
          next.notifySessionId = decoded.info['session'] ?? '';
          next.notifyHerMachineId = decoded.info['her'] ?? '';
          next.notifyBotId = decoded.info['bot'] ?? '';
          next.notifyMachineId = decoded.info['machine'] ?? '';
          next.notifyPairingCode = decoded.info['pairing'] ?? '';
          next.notifyShareOfferId = decoded.info['shareOffer'] ?? '';
          next.notifyPublishSessionId = decoded.info['publish'] ?? '';
          next.notifyQuestionId = decoded.info['question'] ?? '';
          next.notifyItemId = decoded.info['item'] ?? '';
          next.notifyAnswerOption = resolved.notifyAnswerOption;
          next.notifyReplyText = resolved.notifyReplyText;
          resolved = next;
        }
      } catch {
        // Best-effort fallback decryption
      }
    }

    // 1. Inline option or free-text quick reply for a pending question
    if (
      resolved.notifySessionId.length > 0 &&
      resolved.notifyQuestionId.length > 0 &&
      (resolved.notifyAnswerOption.length > 0 || resolved.notifyReplyText.length > 0)
    ) {
      const ans: QuestionStepAnswerInputDto = {
        itemId: resolved.notifyItemId,
        selectedOptions: resolved.notifyAnswerOption.length > 0 ? [resolved.notifyAnswerOption] : [],
        customText: resolved.notifyReplyText,
      };
      try {
        await runWithTransientBackgroundTask('HermeshQuickAnswer', async () => {
          await eng.answerMultiStepQuestions(
            resolved.notifyMachineId,
            resolved.notifySessionId,
            resolved.notifyQuestionId,
            [ans],
            '',
            false
          );
        });
      } catch (err) {
        hilog.warn(0, 'Hermesh', 'Notification answer failed');
        this.showProblem(err instanceof Error ? err.message : String(err));
      }
      return;
    }

    // 2. Pairing request
    if (resolved.notifyPairingCode.length > 0) {
      const code = resolved.notifyPairingCode;
      this.dismissedPairingCodes.delete(code);
      if (!this.world.pairings.some((p) => p.code === code)) {
        try {
          await eng.lookupPairingCode(code);
        } catch {
          // Best-effort lookup before opening pairing sheet
        }
      }
      this.openSheet(createSheetEntry('Pairing', code));
      return;
    }

    // 3. Collaboration share offer (share_request / share_invite)
    if (resolved.notifyShareOfferId.length > 0) {
      await this.openShareNotice(resolved.notifyShareOfferId);
      return;
    }

    // 4. Published web page access request
    if (resolved.notifyPublishSessionId.length > 0) {
      this.drawerOpen = false;
      const pubSheet = createSheetEntry('Publish', resolved.notifyPublishSessionId);
      pubSheet.sessionId = resolved.notifyPublishSessionId;
      this.openSheet(pubSheet);
      return;
    }

    // 5. Coding / shared session deep link
    if (resolved.notifySessionId.length > 0) {
      this.activeSheet = null;
      this.drawerOpen = false;
      if (!this.world.sessions.some((s) => s.sessionId === resolved.notifySessionId)) {
        try {
          await eng.refreshFirstPageSessions();
        } catch {
          // Best-effort fetch first page
        }
      }
      this.openSessionById(resolved.notifySessionId, resolved.notifyMachineId, false);
      return;
    }

    // 6. Her assistant notice (machineId + optional botId)
    if (resolved.notifyHerMachineId.length > 0) {
      this.activeSheet = null;
      eng.her.selectMachine(resolved.notifyHerMachineId);
      this.openRoot('Her');
      return;
    }

    // 7. Environment / machine update notice (distinct from Her!)
    if (resolved.notifyMachineId.length > 0) {
      this.activeSheet = null;
      this.drawerOpen = false;
      this.openRoot('Machines');
      this.routeStack = [createRouteEntry('Machine', resolved.notifyMachineId, resolved.notifyMachineId)];
      this.notify();
    }
  }

  // --- QR Scan / Generate & Photo / Document Pickers ---

  async scanQrCode(): Promise<string> {
    if (this.abilityCtx === null) return '';
    try {
      const opts: scanBarcode.ScanOptions = {
        scanTypes: [scanCore.ScanType.QR_CODE],
        enableMultiMode: false,
        enableAlbum: true,
      };
      const res = await scanBarcode.startScanForResult(this.abilityCtx, opts);
      if (res.originalValue && parseHermeshDeepLink(res.originalValue).kind !== 'unknown') triggerHaptic('success');
      return res.originalValue ?? '';
    } catch {
      return '';
    }
  }

  async scanAndRouteQr(): Promise<void> {
    const value = await this.scanQrCode();
    if (value.length > 0) {
      await this.handleDeepLinkUri(value);
    }
  }

  async generateQrPixelMap(content: string, sizePx: number = 512): Promise<image.PixelMap | null> {
    if (content.length === 0) return null;
    try {
      const opts: generateBarcode.CreateOptions = {
        scanType: scanCore.ScanType.QR_CODE,
        width: sizePx,
        height: sizePx,
      };
      return await generateBarcode.createBarcode(content, opts);
    } catch {
      return null;
    }
  }

  private copyUriToLocalTemp(uri: string): PickedLocalFileDto | null {
    try {
      const srcFile = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
      try {
        const stat = fileIo.statSync(srcFile.fd);
        if (stat.size <= 0 || stat.size > 64 * 1024 * 1024) {
          return null;
        }
        const ab = new ArrayBuffer(stat.size);
        fileIo.readSync(srcFile.fd, ab);
        const rawName = decodeURIComponent(uri.split('/').pop() ?? `file-${Date.now()}`);
        const safeName = rawName.replace(/[^A-Za-z0-9._\-\u4e00-\u9fa5]/g, '_');
        const dir = `${this.tempDir}/picked`;
        try {
          fileIo.mkdirSync(dir, true);
        } catch {
          // Directory already exists
        }
        const localPath = `${dir}/${Date.now()}-${safeName}`;
        const bytes = new Uint8Array(ab);
        writeBinaryFileAtomic(localPath, bytes);
        return {
          name: safeName,
          localPath: localPath,
          mimeType: guessMimeFromName(safeName),
          bytes: bytes,
        };
      } finally {
        fileIo.closeSync(srcFile);
      }
    } catch {
      return null;
    }
  }

  private async compressImageBytesToJpeg(bytes: Uint8Array, name: string): Promise<PickedLocalFileDto | null> {
    try {
      const source = image.createImageSource(bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength));
      try {
        const info = await source.getImageInfo();
        const maxSide = Math.max(info.size.width, info.size.height);
        const scale = Math.min(1, 2048 / maxSide);
        const pm: image.PixelMap = scale < 1
          ? await source.createPixelMap({
              desiredSize: {
                width: Math.max(1, Math.round(info.size.width * scale)),
                height: Math.max(1, Math.round(info.size.height * scale)),
              },
            })
          : await source.createPixelMap();
        try {
          const packer = image.createImagePacker();
          const opts: image.PackingOption = { format: 'image/jpeg', quality: 85 };
          const outBuf = await packer.packing(pm, opts);
          const out = new Uint8Array(outBuf);
          const jpegName = name.replace(/\.(png|webp|gif|bmp|heic|heif)$/i, '.jpg');
          const dir = `${this.tempDir}/picked`;
          try {
            fileIo.mkdirSync(dir, true);
          } catch {
            // Directory already exists
          }
          const localPath = `${dir}/${Date.now()}-${jpegName}`;
          writeBinaryFileAtomic(localPath, out);
          return {
            name: jpegName,
            localPath: localPath,
            mimeType: 'image/jpeg',
            bytes: out,
          };
        } finally {
          pm.release();
        }
      } finally {
        source.release();
      }
    } catch {
      return null;
    }
  }

  async pickPhotosFromLibrary(maxCount: number = 10): Promise<Array<PickedLocalFileDto>> {
    const out: Array<PickedLocalFileDto> = [];
    try {
      const photoPicker = new photoAccessHelper.PhotoViewPicker();
      const opts = new photoAccessHelper.PhotoSelectOptions();
      opts.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      opts.maxSelectNumber = maxCount;
      const result = await photoPicker.select(opts);
      const uris = result.photoUris ?? [];
      for (let i = 0; i < uris.length; i++) {
        const raw = this.copyUriToLocalTemp(uris[i]);
        if (raw === null) continue;
        // Photos go to the model as JPEG: at most 2048 points on the longer side, quality 85.
        const compressed = await this.compressImageBytesToJpeg(raw.bytes, raw.name);
        if (compressed !== null) {
          out.push(compressed);
        } else {
          out.push(raw);
        }
      }
    } catch {
      // User cancelled or picker unavailable
    }
    return out;
  }

  async pickDocumentsFromSystem(maxCount: number = 5): Promise<Array<PickedLocalFileDto>> {
    const out: Array<PickedLocalFileDto> = [];
    try {
      const docPicker = new picker.DocumentViewPicker();
      const opts = new picker.DocumentSelectOptions();
      opts.maxSelectNumber = maxCount;
      const uris = await docPicker.select(opts);
      for (let i = 0; i < uris.length; i++) {
        const item = this.copyUriToLocalTemp(uris[i]);
        if (item !== null) {
          out.push(item);
        }
      }
    } catch {
      // User cancelled or picker unavailable
    }
    return out;
  }

  private async presentSystemShare(record: systemShare.SharedRecord): Promise<boolean> {
    const ctx = this.abilityCtx;
    if (ctx === null) return false;
    try {
      const data = new systemShare.SharedData(record);
      const controller = new systemShare.ShareController(data);
      const options: systemShare.ShareControllerOptions = {
        previewMode: systemShare.SharePreviewMode.DETAIL,
      };
      await controller.show(ctx, options);
      return true;
    } catch {
      return false;
    }
  }

  async shareText(text: string, title: string = ''): Promise<boolean> {
    const trimmed = text.trim();
    if (trimmed.length === 0) return false;
    const isUrl = /^https?:\/\//i.test(trimmed);
    const record: systemShare.SharedRecord = {
      utd: isUrl
        ? uniformTypeDescriptor.UniformDataType.HYPERLINK
        : uniformTypeDescriptor.UniformDataType.PLAIN_TEXT,
      content: text,
    };
    if (title.length > 0) record.title = title;
    return this.presentSystemShare(record);
  }

  async shareUrl(url: string, title: string = ''): Promise<boolean> {
    return this.shareText(url, title);
  }

  async shareFile(localPath: string, mimeType: string = '', title: string = ''): Promise<boolean> {
    if (localPath.length === 0) return false;
    let uri = localPath;
    try {
      uri = localPath.startsWith('file://') ? localPath : fileUri.getUriFromPath(localPath);
    } catch {
      uri = localPath.startsWith('file://') ? localPath : `file://${localPath}`;
    }
    const name = title.length > 0 ? title : localPath.slice(localPath.lastIndexOf('/') + 1);
    const mime = mimeType.length > 0 ? mimeType : guessMimeFromName(name);
    let utd = uniformTypeDescriptor.UniformDataType.FILE;
    if (mime === 'image/png') utd = uniformTypeDescriptor.UniformDataType.PNG;
    else if (mime === 'image/jpeg') utd = uniformTypeDescriptor.UniformDataType.JPEG;
    else if (mime === 'application/pdf') utd = uniformTypeDescriptor.UniformDataType.PDF;
    const record: systemShare.SharedRecord = { utd, uri };
    if (name.length > 0) record.title = name;
    return this.presentSystemShare(record);
  }

  private stageBytes(name: string, bytes: Uint8Array): string {
    const safeName = name.length > 0 ? name : `file-${Date.now()}`;
    const dir = `${this.tempDir}/shared`;
    try {
      fileIo.mkdirSync(dir, true);
    } catch {
      // Existing directory
    }
    const localPath = `${dir}/${Date.now()}-${safeName.replace(/[^A-Za-z0-9._\-\u4e00-\u9fa5]/g, '_')}`;
    try {
      writeBinaryFileAtomic(localPath, bytes);
    } catch {
      return '';
    }
    return localPath;
  }

  async shareBytes(name: string, bytes: Uint8Array, mimeType: string = ''): Promise<boolean> {
    const path = this.stageBytes(name, bytes);
    return path.length > 0 && this.shareFile(path, mimeType, name);
  }

  async previewBytes(name: string, bytes: Uint8Array, mimeType: string): Promise<void> {
    const path = this.stageBytes(name, bytes);
    if (!await this.openLocalFileWithSystemPreview(path, name, mimeType)) {
      this.showToast(L('Can’t Open This File'));
    }
  }

  async saveImageToPhotos(bytes: Uint8Array, extension: string = 'png'): Promise<boolean> {
    const ctx = this.abilityCtx;
    if (ctx === null || bytes.length === 0) return false;
    let ext = extension.toLowerCase().replace(/^\./, '');
    if (ext === 'jpeg') ext = 'jpg';
    if (!['png', 'jpg', 'webp', 'gif', 'bmp', 'heic'].includes(ext)) ext = 'png';
    try {
      const helper = photoAccessHelper.getPhotoAccessHelper(ctx);
      const uri = await helper.createAsset(photoAccessHelper.PhotoType.IMAGE, ext, {
        title: `Hermesh_${Date.now()}`,
      });
      const dst = fileIo.openSync(uri, fileIo.OpenMode.WRITE_ONLY);
      try {
        fileIo.writeSync(dst.fd, bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength));
      } finally {
        fileIo.closeSync(dst);
      }
      return true;
    } catch {
      return false;
    }
  }

  async saveBytesWithDocumentPicker(suggestedName: string, bytes: Uint8Array): Promise<boolean> {
    try {
      const docPicker = new picker.DocumentViewPicker();
      const opts = new picker.DocumentSaveOptions();
      opts.newFileNames = [suggestedName];
      const uris = await docPicker.save(opts);
      if (uris.length === 0) return false;
      const dst = fileIo.openSync(uris[0], fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
      try {
        fileIo.writeSync(dst.fd, bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength));
      } finally {
        fileIo.closeSync(dst);
      }
      return true;
    } catch {
      return false;
    }
  }

  // --- App Lifecycle & Network Monitor ---

  async wipeLocalDevice(): Promise<void> {
    this.detachEngine();
    this.forgetCachedWorld();
    this.resetOwnerNotificationState(false);
    this.knownHerSessionIds.clear();
    await deleteAllHuksKeys(this.el2FilesDir);
    this.world = createEmptyWorldSnapshot();
    this.keepPutOffReminders([]);
    this.phase = 'Onboarding';
    this.notify();
  }

  private tidyTimer: number = -1;

  private scheduleTidy(): void {
    if (this.tidyTimer >= 0 || this.isDemo || this.isBackgrounded) return;
    this.tidyTimer = setTimeout(() => {
      this.tidyTimer = -1;
      if (!this.isBackgrounded && this.phase === 'Ready' && this.watchedLive && this.world.loaded) {
        void tidyNotifications(
          this.el2FilesDir,
          this.world.sessions,
          this.world.machines,
          this.world.pairings
        );
      }
    }, 2000);
  }

  private currentActivityAlerts(): boolean {
    const p = this.getNotificationPrefs();
    return computeActivityAlerts(alertsEnabled(), p.questions, p.results, p.herReplies, p.herRequests);
  }

  private reportActivityIfEnabled(awake: boolean): void {
    const eng = this.engine;
    if (eng === null || this.isDemo) return;
    eng.setForegroundState(awake);
    if (this.phase !== 'Ready' || this.world.activity === null || !this.world.activity.on) {
      return;
    }
    const alerts = this.currentActivityAlerts();
    this.activityReportChain = this.activityReportChain
      .then(async () => {
        if (this.engine === eng && !this.isDemo && this.world.activity !== null && this.world.activity.on) {
          await eng.reportForegroundActivity(awake, alerts);
        }
      })
      .catch(() => {});
  }

  private stopActivityHeartbeat(): void {
    if (this.activityHeartbeatTimer >= 0) {
      clearInterval(this.activityHeartbeatTimer);
      this.activityHeartbeatTimer = -1;
    }
  }

  private reconcileActivityHeartbeat(): void {
    const shouldRun =
      !this.isDemo &&
      !this.isBackgrounded &&
      this.phase === 'Ready' &&
      this.engine !== null &&
      this.world.activity !== null &&
      this.world.activity.on;
    if (shouldRun) {
      if (this.activityHeartbeatTimer < 0) {
        this.reportActivityIfEnabled(true);
        this.activityHeartbeatTimer = setInterval(() => {
          this.reportActivityIfEnabled(true);
        }, AppStore.ACTIVITY_HEARTBEAT_MS);
      }
    } else {
      this.stopActivityHeartbeat();
    }
  }

  refreshPushRegistration(): void {
    if (!this.isDemo && this.abilityCtx !== null && this.engine !== null) {
      const p = this.getNotificationPrefs();
      const kinds: string[] = [];
      if (p.sessionsStarted) kinds.push('session_started');
      if (p.questions) kinds.push('question', 'session_request');
      if (p.results) kinds.push('failure', 'turn_done');
      if (p.herReplies && p.herRequests) kinds.push('her');
      else if (p.herReplies) kinds.push('her_reply');
      else if (p.herRequests) kinds.push('her_request');
      void setupNotificationSlotsAndPush(
        this.abilityCtx,
        this.el2FilesDir,
        this.engine,
        this.world.status.ownerId,
        kinds,
        p.onlyInUse,
        this.countHerEnvironments(this.world.machines)
      );
      this.reconcileActivityHeartbeat();
      if (this.world.activity !== null && this.world.activity.on) {
        this.reportActivityIfEnabled(!this.isBackgrounded);
      }
    }
  }

  private endBackgroundSuspendDelay(): void {
    if (this.bgSuspendDelayId >= 0) {
      const id = this.bgSuspendDelayId;
      this.bgSuspendDelayId = -1;
      try {
        backgroundTaskManager.cancelSuspendDelay(id);
      } catch {
        // Suspend delay may already have expired
      }
    }
  }

  private performFullPause(): void {
    if (this.pauseGraceTimer >= 0) {
      clearTimeout(this.pauseGraceTimer);
      this.pauseGraceTimer = -1;
    }
    if (!this.isBackgrounded) {
      this.endBackgroundSuspendDelay();
      return;
    }
    if (!this.isBackgroundPaused) {
      this.isBackgroundPaused = true;
      if (this.engine !== null) {
        this.engine.pauseWatch();
        this.engine.her.pause();
      }
      if (!this.isDemo) {
        napi.corePause();
      }
    }
    this.endBackgroundSuspendDelay();
    this.notify();
  }

  onForeground(): void {
    this.isBackgrounded = false;
    this.syncAgentLimits();
    this.engine?.her.setBackgrounded(false);
    const hadPendingGrace = this.pauseGraceTimer >= 0;
    if (this.pauseGraceTimer >= 0) {
      clearTimeout(this.pauseGraceTimer);
      this.pauseGraceTimer = -1;
    }
    this.endBackgroundSuspendDelay();

    if (this.isDemo) {
      this.isBackgroundPaused = false;
      if (this.engine !== null) {
        this.engine.resumeWatch();
        this.engine.her.resume();
      }
      this.notify();
      return;
    }

    const fgSig = this.queryDefaultNetworkSignature();
    const netRes = this.networkTracker.onForegroundReconcile(fgSig, this.phase === 'Ready');
    this.networkKind = netRes.networkKind;
    napi.coreSetCellular(netRes.cellularOnly);

    // Short app switch (< 15s): Go core and active streams stayed live during grace window.
    if (hadPendingGrace && !this.isBackgroundPaused) {
      if (netRes.action === 'networkChanged') {
        napi.coreNetworkChanged();
      }
      if (this.engine !== null) {
        if (netRes.wakeHerRetries) {
          this.engine.her.wakeRetries();
        }
        this.engine.her.resume();
        this.engine.setForegroundState(true);
        this.scheduleTidy();
        if (this.phase === 'Ready') {
          this.refreshPushRegistration();
          this.reconcileActivityHeartbeat();
        }
      }
      this.notify();
      return;
    }

    // Returning from full pause: if the network changed while suspended/frozen, notify Go
    // before coreResume so stale old-interface kept sockets are dropped upfront.
    if (netRes.action === 'networkChanged') {
      napi.coreNetworkChanged();
    }
    const resumePromise = napi.coreResume();
    void Promise.resolve(resumePromise).then(() => {
      if (this.isBackgrounded) return;
      this.isBackgroundPaused = false;
      if (this.engine !== null) {
        this.engine.resumeWatch();
        this.engine.her.resume();
        this.engine.setForegroundState(true);
        if (netRes.wakeHerRetries) {
          this.engine.her.wakeRetries();
        }
        this.scheduleTidy();
        if (this.phase === 'Ready') {
          this.refreshPushRegistration();
          this.reconcileActivityHeartbeat();
        }
      }
      this.notify();
    });
  }

  clearErasedDeviceSettings(): void {
    this.prefsMap = {};
    this.appearanceMode = 'system';
    this.applyAppearanceMode();
    this.menuRail = false;
    this.menuWidth = 322;
    this.notify();
    const notice = `${this.el2FilesDir}/notice-key.bin`;
    const prefs = `${this.el2FilesDir}/prefs.json`;
    try {
      if (fileIo.accessSync(notice)) fileIo.unlinkSync(notice);
    } finally {
      if (fileIo.accessSync(prefs)) fileIo.unlinkSync(prefs);
    }
  }

  /** Signed out, left or erased: forget the owner's world and show onboarding (iOS ownerGone). */
  async ownerGone(keepOwnerPrefs: boolean = false): Promise<void> {
    if (this.leavingOwner) return;
    this.leavingOwner = true;
    try {
      this.resetSigning();
      this.clearPrivacyScreen();
      this.stopActivityHeartbeat();
      if (this.tidyTimer >= 0) {
        clearTimeout(this.tidyTimer);
        this.tidyTimer = -1;
      }
      if (this.worldSaveTimer >= 0) {
        clearTimeout(this.worldSaveTimer);
        this.worldSaveTimer = -1;
      }
      this.clearSyncBannerImmediate();
      this.resetOwnerNotificationState(keepOwnerPrefs);
      this.knownHerSessionIds.clear();
      this.lastKnownOwnerId = '';
      this.lastKnownMachineSig = '';
      this.pendingWorldToSave = null;
      this.world = createEmptyWorldSnapshot();
      this.herState = emptyHerMainState();
      this.forgetCachedWorld();
      if (!keepOwnerPrefs) {
        this.draftsMap = {};
        this.persistDrafts();
        const keys = Object.keys(this.prefsMap);
        const keptPrefs: Record<string, string> = {};
        for (let i = 0; i < keys.length; i++) {
          const k = keys[i];
          if (
            k !== 'guide' &&
            k !== 'guide.step' &&
            k !== 'sessions.readState' &&
            k !== 'her-env' &&
            !k.startsWith('session.order.') &&
            !k.startsWith('publish.capturedAt.')
          ) {
            keptPrefs[k] = this.prefsMap[k];
          }
        }
        this.prefsMap = keptPrefs;
        this.guideState = 'done';
        this.guideStep = '';
        this.persistPrefs();
      }
      this.drawerOpen = false;
      this.routeStack = [];
      this.activeSheet = null;
      this.sheetBackHandler = null;
      this.accountSheetOpen = false;
      this.accountRouteStack = [];
      this.selectedSessionId = '';
      this.rootSessionId = '';
      this.rootMachineId = '';
      this.root = 'Her';
      this.activeTab = 'Her';
      this.phase = 'Onboarding';
      this.isBackgroundPaused = false;
      if (!this.isDemo && this.coreToken.length > 0) {
        try {
          await napi.coreResume();
        } catch {
          // Core resume is best-effort; Watch also reconnects on its own
        }
      }
      if (this.engine !== null) {
        this.engine.resumeWatch();
        this.engine.her.resume();
      }
      this.notify();
    } finally {
      this.leavingOwner = false;
    }
  }

  /** Releases all transient caches and streams when the ability is destroyed. */
  shutdown(): void {
    this.stopActivityHeartbeat();
    if (this.tidyTimer >= 0) {
      clearTimeout(this.tidyTimer);
      this.tidyTimer = -1;
    }
    if (this.worldSaveTimer >= 0) {
      clearTimeout(this.worldSaveTimer);
      this.worldSaveTimer = -1;
    }
    if (this.toastTimer >= 0) {
      clearTimeout(this.toastTimer);
      this.toastTimer = -1;
    }
    this.clearSyncBannerImmediate();
    this.endBackgroundSuspendDelay();
    if (this.pauseGraceTimer >= 0) {
      clearTimeout(this.pauseGraceTimer);
      this.pauseGraceTimer = -1;
    }
    this.detachEngine();
  }

  /** Releases render caches when the system reports memory pressure. */
  onMemoryLevel(level: number): void {
    if (level >= 1) {
      trimRenderMemory();
    }
    if (level >= 2) {
      // Never drop signingQueue without rejecting pending WatchSigningRequests batches.
      this.dismissedPairingCodes.clear();
      this.knownHerSessionIds.clear();
    }
  }

  onBackground(): void {
    this.isBackgrounded = true;
    this.syncAgentLimits();
    this.engine?.her.setBackgrounded(true);
    this.backgroundEpoch += 1;
    this.stopActivityHeartbeat();
    if (this.isDemo) {
      this.performFullPause();
      return;
    }
    this.reportActivityIfEnabled(false);
    if (this.phase === 'Ready') {
      this.syncBadge(true);
      this.pendingWorldToSave = this.world;
      void this.flushCachedWorldAsync();
    }
    if (this.pauseGraceTimer >= 0) {
      clearTimeout(this.pauseGraceTimer);
      this.pauseGraceTimer = -1;
    }
    this.endBackgroundSuspendDelay();
    try {
      const delayInfo = backgroundTaskManager.requestSuspendDelay('hermesh.graceful-pause', () => {
        this.performFullPause();
      });
      this.bgSuspendDelayId = delayInfo.requestId;
      this.pauseGraceTimer = setTimeout(() => {
        this.pauseGraceTimer = -1;
        this.performFullPause();
      }, AppStore.BACKGROUND_GRACE_MS);
    } catch {
      this.performFullPause();
      return;
    }
    this.notify();
  }

  private queryDefaultNetworkSignature(): string | null {
    try {
      const defNet = connection.getDefaultNetSync();
      if (!defNet || defNet.netId === 0) {
        this.lastDefaultNetId = 0;
        return null;
      }
      this.lastDefaultNetId = defNet.netId;
      const caps = connection.getNetCapabilitiesSync(defNet);
      return networkSignatureFromCapabilities(caps?.bearerTypes, caps?.networkCap);
    } catch {
      return null;
    }
  }

  private isCurrentDefaultNet(netHandle?: connection.NetHandle | null): boolean {
    if (!netHandle || netHandle.netId === 0) {
      return false;
    }
    try {
      const defNet = connection.getDefaultNetSync();
      if (!defNet || defNet.netId === 0) {
        return false;
      }
      return defNet.netId === netHandle.netId;
    } catch {
      return true;
    }
  }

  private applyNetworkTransition(res: NetworkTransitionResult): void {
    this.networkKind = res.networkKind;
    if (!this.isDemo) {
      napi.coreSetCellular(res.cellularOnly);
      if (res.action === 'networkChanged') {
        napi.coreNetworkChanged();
      } else if (res.action === 'pathChanged') {
        napi.corePathChanged();
      }
    }
    if (res.wakeHerRetries && this.engine !== null) {
      this.engine.her.wakeRetries();
    }
  }

  private flushPendingNetworkChange(): void {
    if (this.isDemo) {
      return;
    }
    if (this.networkTracker.flushPending(!this.isBackgrounded, this.phase === 'Ready')) {
      napi.coreNetworkChanged();
      if (this.engine !== null) {
        this.engine.her.wakeRetries();
      }
    }
  }

  private startNetworkMonitor(): void {
    if (this.netConn !== null) {
      return;
    }
    // Seed initial default-network cellularOnly state synchronously before streams start dialing.
    const initialSig = this.queryDefaultNetworkSignature();
    this.applyNetworkTransition(this.networkTracker.seedInitial(initialSig));

    try {
      const nc = connection.createNetConnection();
      nc.register(() => {});
      nc.on('netAvailable', (netHandle: connection.NetHandle) => {
        const prevNetId = this.lastDefaultNetId;
        let sig: string | null = null;
        if (this.isCurrentDefaultNet(netHandle)) {
          this.lastDefaultNetId = netHandle.netId;
          try {
            const caps = connection.getNetCapabilitiesSync(netHandle);
            sig = networkSignatureFromCapabilities(caps?.bearerTypes, caps?.networkCap);
          } catch {
            sig = this.queryDefaultNetworkSignature();
          }
        } else {
          sig = this.queryDefaultNetworkSignature();
        }
        const netIdChanged = prevNetId !== 0 && this.lastDefaultNetId !== 0 && prevNetId !== this.lastDefaultNetId;
        const res = this.networkTracker.onSignature(
          sig,
          !this.isBackgrounded,
          this.phase === 'Ready',
          netIdChanged
        );
        this.applyNetworkTransition(res);
      });
      nc.on('netCapabilitiesChange', (data: connection.NetCapabilityInfo) => {
        let sig: string | null;
        if (this.isCurrentDefaultNet(data.netHandle)) {
          this.lastDefaultNetId = data.netHandle.netId;
          sig = networkSignatureFromCapabilities(data.netCap?.bearerTypes, data.netCap?.networkCap);
        } else {
          sig = this.queryDefaultNetworkSignature();
        }
        const res = this.networkTracker.onSignature(sig, !this.isBackgrounded, this.phase === 'Ready', false);
        this.applyNetworkTransition(res);
      });
      nc.on('netConnectionPropertiesChange', (data: connection.NetConnectionPropertyInfo) => {
        if (!this.isCurrentDefaultNet(data.netHandle)) {
          return;
        }
        const curSig = this.queryDefaultNetworkSignature() ?? this.networkTracker.networkSeen;
        if (curSig === null) {
          return;
        }
        const res = this.networkTracker.onSignature(curSig, !this.isBackgrounded, this.phase === 'Ready', true);
        this.applyNetworkTransition(res);
      });
      nc.on('netLost', () => {
        const nextSig = this.queryDefaultNetworkSignature();
        const res = this.networkTracker.onSignature(nextSig, !this.isBackgrounded, this.phase === 'Ready', false);
        this.applyNetworkTransition(res);
      });
      nc.on('netUnavailable', () => {
        this.lastDefaultNetId = 0;
        const res = this.networkTracker.onSignature(null, !this.isBackgrounded, this.phase === 'Ready', false);
        this.applyNetworkTransition(res);
      });
      this.netConn = nc;
    } catch {
      // Network listener unavailable in restricted sandbox
    }
  }

  private scheduleSaveCachedWorld(snapshot: WorldSnapshotDto): void {
    if (this.el2FilesDir.length === 0) {
      return;
    }
    this.pendingWorldToSave = snapshot;
    if (this.worldSaveTimer >= 0) {
      clearTimeout(this.worldSaveTimer);
    }
    this.worldSaveTimer = setTimeout(() => {
      this.worldSaveTimer = -1;
      void this.flushCachedWorldAsync();
    }, 3000);
  }

  private async flushCachedWorldAsync(): Promise<void> {
    if (this.worldSaveInFlight || this.el2FilesDir.length === 0) {
      return;
    }
    const snapshot = this.pendingWorldToSave;
    if (snapshot === null) {
      return;
    }
    this.pendingWorldToSave = null;
    this.worldSaveInFlight = true;
    try {
      const capped: WorldSnapshotDto = {
        status: snapshot.status,
        machines: snapshot.machines,
        projects: snapshot.projects,
        clients: snapshot.clients,
        devices: snapshot.devices,
        pairings: snapshot.pairings,
        sessions: snapshot.sessions.length > 200 ? snapshot.sessions.slice(0, 200) : snapshot.sessions,
        loaded: snapshot.loaded,
        workVersion: snapshot.workVersion,
        hasMoreSessions: snapshot.hasMoreSessions,
        sharingAvailable: snapshot.sharingAvailable,
        accountName: snapshot.accountName,
        accountEmail: snapshot.accountEmail,
        publishedAvailable: snapshot.publishedAvailable,
        unreadSessionIds: snapshot.unreadSessionIds,
        activity: snapshot.activity,
      };
      const enc = new util.TextEncoder();
      const bytes = enc.encodeInto(JSON.stringify(capped));
      const tmpPath = `${this.el2FilesDir}/world.json.tmp`;
      const dstPath = `${this.el2FilesDir}/world.json`;
      const f = await fileIo.open(
        tmpPath,
        fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC
      );
      try {
        await fileIo.write(f.fd, bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength));
      } finally {
        await fileIo.close(f.fd);
      }
      await fileIo.rename(tmpPath, dstPath);
    } catch {
      // Cache write is best-effort
    } finally {
      this.worldSaveInFlight = false;
      if (this.pendingWorldToSave !== null && this.worldSaveTimer < 0) {
        this.scheduleSaveCachedWorld(this.pendingWorldToSave);
      }
    }
  }

  private forgetCachedWorld(): void {
    this.pendingWorldToSave = null;
    if (this.worldSaveTimer >= 0) {
      clearTimeout(this.worldSaveTimer);
      this.worldSaveTimer = -1;
    }
    if (this.el2FilesDir.length === 0) {
      return;
    }
    try {
      const dstPath = `${this.el2FilesDir}/world.json`;
      if (fileIo.accessSync(dstPath)) {
        fileIo.unlinkSync(dstPath);
      }
    } catch {
      // Best-effort cleanup
    }
  }

  private loadCachedWorld(): void {
    if (this.el2FilesDir.length === 0) {
      return;
    }
    try {
      const raw = readBinaryFile(`${this.el2FilesDir}/world.json`);
      if (raw !== null && raw.length > 2) {
        const dec = new util.TextDecoder('utf-8');
        const parsed = JSON.parse(dec.decodeToString(raw)) as WorldSnapshotDto;
        if (parsed.status && parsed.status.initialized && !parsed.status.signedOut) {
          parsed.status.relayConnected = false;
          parsed.loaded = false;
          parsed.cached = true;
          parsed.pairings = [];
          parsed.activity = parsed.activity ?? null;
          this.world = parsed;
          if (parsed.machines.length === 0 && this.root === 'Her') {
            this.root = 'Machines';
            this.activeTab = 'Environments';
          }
          this.phase = 'Ready';
          this.evaluateSyncLine(parsed);
          this.notify();
        }
      }
    } catch {
      // Ignore stale cache
    }
  }
}
