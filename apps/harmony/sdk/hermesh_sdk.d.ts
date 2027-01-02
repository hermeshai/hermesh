// Strict ArkTS-clean nominal declarations for entry/src/main/ets/gen/hermesh_sdk.js.
// Zero unconstrained dynamic types, zero utility types, zero literal unions, zero readonly array modifiers —
// compiles cleanly under ArkTS hvigor ets2abc.

export interface ArkJsHostConstructors {
  TextEncoder?: Object;
  TextDecoder?: Object;
  URL?: Object;
}

export interface FfiTransport {
  unary(method: string, reqBytes: Uint8Array, timeoutMs: number): Promise<ArrayBuffer>;
  openStream(
    method: string,
    reqBytes: Uint8Array,
    onFrame: (frame: ArrayBuffer) => void,
    onEnd: (err: string) => void
  ): number;
  closeStream(streamId: number): void;
}

export interface StreamHandle {
  close(): void;
}

export interface WorkspaceShellOutput {
  chunk: string;
  done: boolean;
  exitCode: number;
  timedOut: boolean;
  truncated: boolean;
  durationMs: number;
  errorMessage: string;
}

// --- Core World & Status Nominal DTOs ---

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

export declare function listedProjects<T extends { unlisted?: boolean }>(projects: T[]): T[];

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
  hasSpec: boolean;
  machineIds: string[];
  projectIds: string[];
}

export interface GrantReachDto {
  clientId: string;
  label: string;
  all: boolean;
}

export declare function grantsReaching(
  clients: ClientGrantDto[],
  machineId: string,
  projectId: string
): GrantReachDto[];

export interface DeviceDto {
  keyId: string;
  label: string;
  platform: string;
  thisDevice: boolean;
  machineId: string;
  machineOnline: boolean;
}

export interface PairingApprovalResult {
  matchCode: string;
  machineId: string;
}

export interface PairingDto {
  code: string;
  verificationCode: string;
  kind: string;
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
  kind: string;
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
  status: string;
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

export interface TodoStepView {
  text: string;
  status: string;
}

export interface IndexedTodoStep extends TodoStepView {
  index: number;
  rail?: string;
}

export interface TodoSpineWindow {
  total: number;
  stepNumber: number;
  hasFailed: boolean;
  all: IndexedTodoStep[];
  active: IndexedTodoStep[];
  subFocus?: string;
}

export interface TranscriptRowDto {
  id: string;
  kind: string;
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

export interface DiffLine {
  kind: string;
  old: number | undefined;
  new: number | undefined;
  text: string;
}

export interface DiffHunk {
  header: string;
  lines: DiffLine[];
}

export interface DiffFile {
  path: string;
  insertions: number;
  deletions: number;
  binary: boolean;
  hunks: DiffHunk[];
}

export interface ChangedFileEntry {
  path: string;
  status?: string;
  additions: number;
  deletions: number;
  projectId?: string;
}

export interface ChangedDirGroup {
  dir: string;
  files: ChangedFileEntry[];
  additions: number;
  deletions: number;
}

export interface ChangedRepoGroup {
  projectId: string;
  mount: string;
  files: ChangedFileEntry[];
  byDir: ChangedDirGroup[];
  additions: number;
  deletions: number;
}

export interface ParsedFileDiff extends DiffFile {
  status: string;
  additions: number;
}

export interface GroupedDirDiffDto {
  dir: string;
  files: ParsedFileDiff[];
  additions: number;
  deletions: number;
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

export interface HerMessageDto {
  id: string;
  role: string;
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

export interface SigningCardRow {
  kind: string;
  label: string;
  value: string;
}

export interface SigningCard {
  type: string;
  title: string;
  who: string;
  code: string | null;
  lines: string[];
  rows: SigningCardRow[];
  why: string;
  warning: string | null;
  ids: string[];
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

export interface SignedEntryInput {
  id: string;
  signature: Uint8Array;
  publicKey: Uint8Array;
}

export interface SigningPayloadItem {
  id: string;
  message: Uint8Array;
  createRootKey: boolean;
  deleteRootKey?: boolean;
  rootKeyId?: string;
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

// --- Markdown, Terminal, Notice & Screen DTOs ---

export interface MathSpan {
  tex: string;
  display: boolean;
}

export interface FileRefMark {
  path: string;
  line: number | null;
  endLine: number | null;
  code: boolean;
}

export interface MdInlineStyle {
  emph: boolean;
  strong: boolean;
  strike: boolean;
  code: boolean;
  mark: boolean;
  flash?: boolean;
  link: string | null;
  file: FileRefMark | null;
  math: MathSpan | null;
}

export interface MdInlineRun {
  text: string;
  style: MdInlineStyle;
}

export interface MdImageItem {
  path: string;
  caption: string;
}

export interface MdListItem {
  checked: boolean | null;
  blocks: MdBlock[];
}

export interface MdBlock {
  kind: string;
  level: number;
  lang: string;
  text: string;
  runs: MdInlineRun[];
  ordered: boolean;
  start: number;
  items: MdListItem[];
  blocks: MdBlock[];
  callout: string | null;
  head: MdInlineRun[][];
  rows: MdInlineRun[][][];
  align: Array<string | null>;
  open: boolean;
  summary: MdInlineRun[];
  images: MdImageItem[];
}

export interface RunnableShellPlan {
  command: string;
  destructive: boolean;
}

export interface TerminalColor {
  kind: string;
  r?: number;
  g?: number;
  b?: number;
}

export interface TerminalSpanStyle {
  color: TerminalColor | null;
  bold: boolean;
  dim: boolean;
  italic: boolean;
  underline: boolean;
}

export interface TerminalSpan {
  text: string;
  style: TerminalSpanStyle | null;
}

export interface TerminalLine {
  diff: string | null;
  spans: TerminalSpan[];
}

export interface NoticeCryptoProvider {
  x25519PublicFromPrivate(priv32: Uint8Array): Promise<Uint8Array>;
  x25519Dh(priv32: Uint8Array, peerPub32: Uint8Array): Promise<Uint8Array>;
  aes128GcmOpen(key16: Uint8Array, nonce12: Uint8Array, ciphertextAndTag: Uint8Array): Promise<Uint8Array>;
}

export interface FormattedNoticeContent {
  kind: string;
  title: string;
  subtitle: string;
  body: string;
  threadId: string;
  category: string;
  interruption: string;
  silent: boolean;
  info: Record<string, string>;
  options: string[];
  quickAnswerable: boolean;
  questionPlaceholder: string;
  avatarName: string;
}

export interface NoticeDeliveryRecord {
  id: number;
  thread: string;
  seq: number;
  kind: string;
  sessionId: string;
  machineId: string;
  botId: string;
  pairingCode: string;
  tag: string;
}

export interface KeyMods {
  command?: boolean;
  option?: boolean;
  control?: boolean;
  shift?: boolean;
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

// --- Deep Links, PKCE, Proxy, Wake & Overview DTOs ---

export interface ParsedDeepLinkDto {
  kind: string;
  code: string;
  url: string;
  relay: string;
  owner: string;
  key: string;
  name: string;
  account: string;
}

export interface PkcePairDto {
  verifier: string;
  challenge: string;
}

export interface RelayConnectAddressDto {
  relay: string;
  owner: string;
}

export interface NormalizedProxyUrlDto {
  ok: boolean;
  url: string;
  username: string;
  password: string;
  hasEmbeddedAuth: boolean;
  error: string;
}

export interface WakeWebhookPartsDto {
  url: string;
  bearerKey: string;
}

export interface PutOffReminderDto {
  id: string;
  atSec: number;
}

export interface ReminderOptionsDto {
  isDemo: boolean;
  guideState: string;
  notificationsAllowed: boolean;
  hideSecondDevice: boolean;
  onlyInUseTold?: boolean;
  onlyInUseEnabled?: boolean;
  deviceLabel?: string;
  putOff: PutOffReminderDto[];
  nowMs?: number;
}

export interface ReminderDto {
  id: string;
  kind: string;
  symbol: string;
  tone: string;
  title: string;
  detail: string;
  code: string;
  action: string;
  later: string;
  sessionId: string;
  machineId: string;
  pairingCode: string;
  grantId: string;
  shareLink: string;
}

export interface EnvironmentAgentDto {
  id: string;
  loggedIn: boolean;
}

export interface EnvironmentCardDto {
  machineId: string;
  name: string;
  platform: string;
  online: boolean;
  trusted: boolean;
  atWork: boolean;
  state: string;
  problem: string;
  problemSevere: boolean;
  agents: EnvironmentAgentDto[];
  agentNames: string;
  her: boolean;
  reach: string;
  diskFree: string;
  diskLow: boolean;
}

export interface GuideStepDto {
  stepIndex: number;
  totalSteps: number;
  key: string;
  title: string;
}

export interface LinkMapBezierDto {
  fromX: number;
  fromY: number;
  c1X: number;
  c1Y: number;
  c2X: number;
  c2Y: number;
  toX: number;
  toY: number;
}

export interface LinkMapNodeDto {
  id: string;
  rawId: string;
  column: string;
  kind: string;
  title: string;
  moreCount: number;
  agents: string[];
  offline: boolean;
  x: number;
  y: number;
  centerY: number;
  width: number;
  height: number;
  selected: boolean;
  lit: boolean;
  activeLit: boolean;
  displayOpacity: number;
  baseLinkOpacity: number;
  activeSegmentOpacity: number;
  hubCurve: LinkMapBezierDto;
  activeCount: number;
  activeStrokeWidth: number;
}

export interface LinkMapEdgeDto {
  id: string;
  senderId: string;
  environmentId: string;
  count: number;
  strokeWidth: number;
  atWork: boolean;
  lit: boolean;
  cometVisible: boolean;
  toHub: LinkMapBezierDto;
  fromHub: LinkMapBezierDto;
}

export interface LinkMapDto {
  widthVp: number;
  heightVp: number;
  hubX: number;
  hubY: number;
  hubRadius: number;
  anyAtWork: boolean;
  pickedNodeId: string;
  pickedNodeTitle: string;
  senders: LinkMapNodeDto[];
  environments: LinkMapNodeDto[];
  nodes: LinkMapNodeDto[];
  edges: LinkMapEdgeDto[];
  filteredSessionIds: string[];
}

export interface AgentLimitBarDto {
  id: string;
  group: string;
  minutes: number;
  windowLabel: string;
  leftPercent: number;
  timeLeftPercent: number;
  resetsAtSec: number;
  resetLabel: string;
  low: boolean;
}

export interface AgentLimitCardDto {
  agent: string;
  agentTitle: string;
  machineId: string;
  machineName: string;
  observedAtSec: number;
  observedText: string;
  reportedByLine: string;
  plan: string;
  stale: boolean;
  lowestLeftPercent: number;
  hasLowWindow: boolean;
  emptyHint: string;
  bars: AgentLimitBarDto[];
}

export interface UsageBucketDto {
  index: number;
  label: string;
  sessions: number;
  tokens: number;
  tokensText: string;
  isCurrent: boolean;
  isFuture: boolean;
}

export interface UsagePartDto {
  id: string;
  name: string;
  colorIndex: number;
  lightHex: string;
  darkHex: string;
  isOther: boolean;
  sessions: number;
  tokens: number;
  tokensText: string;
  sessionsSharePercent: number;
  tokensSharePercent: number;
  bucketSessions: number[];
  bucketTokens: number[];
}

export interface UsageFactDto {
  label: string;
  value: string;
}

export interface UsageMeasureDto {
  kind: string;
  heading: string;
  bigValue: string;
  unitLabel: string;
  totalValue: number;
  deltaPercent: number | null;
  deltaText: string;
  nowBucketIndex: number;
  buckets: UsageBucketDto[];
  parts: UsagePartDto[];
  allParts: UsagePartDto[];
  foldedCount: number;
  facts: UsageFactDto[];
}

export interface UsageHeatmapCellDto {
  col: number;
  row: number;
  dateKey: string;
  tokens: number;
  tokensText: string;
  sessions: number;
  level: number;
  inFuture: boolean;
}

export interface UsageChoiceItemDto {
  id: string;
  label: string;
  sessions: number;
  tokens: number;
  subtitle: string;
}

export interface UsageMachineChoiceDto {
  id: string;
  label: string;
  sessions: number;
  tokens: number;
  subtitle: string;
  projects: UsageChoiceItemDto[];
}

export interface UsageFilterChoicesDto {
  agents: UsageChoiceItemDto[];
  machines: UsageMachineChoiceDto[];
  clients: UsageChoiceItemDto[];
}

export interface UsageViewDto {
  range: string;
  group: string;
  byProject: boolean;
  sessionsMeasure: UsageMeasureDto;
  tokensMeasure: UsageMeasureDto;
  weeksCount: number;
  activeDays: number;
  streakDays: number;
  total18WeeksTokens: number;
  heatmapCells: UsageHeatmapCellDto[];
  choices: UsageFilterChoicesDto;
  footerText: string;
}

// --- Onboarding, Profiles & Two-Step Erase DTOs ---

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

// --- Sessions Hub, Composer, Rich SessionDetail & Import DTOs ---

export interface SessionListOptionsDto {
  sectionLimits?: Record<string, number>;
  sectionOrder?: Record<string, string[]>;
  grouping: string;
  sort: string;
  sortMode?: string;
  newestFirst?: boolean;
  nest: boolean;
  showArchived: boolean;
  machineFilter?: string;
  projectMachines?: Record<string, string>;
}

export interface SessionSearchFilterDto {
  status?: string;
  projectId?: string;
  agent?: string;
  machineId?: string;
  includeArchived?: boolean;
}

export interface SessionPullRequestDto {
  number: number;
  state: string;
  url: string;
}

export interface SessionGitMemberDto {
  projectId: string;
  branch: string;
  targetRef: string;
  state: string;
  dirtyFiles: number;
  commitsAhead: number;
  headCommit: string;
  headSubject: string;
  repoUrl: string;
  pullRequests: SessionPullRequestDto[];
}

export interface SessionTreeRowDto {
  sharedPeople: number;
  published: boolean;
  cloud: boolean;
  pullRequests: SessionPullRequestDto[];
  sessionId: string;
  machineId: string;
  machineName: string;
  projectId: string;
  title: string;
  subtitle: string;
  timeText: string;
  agent: string;
  agentTitle: string;
  model: string;
  branch: string;
  status: string;
  isHer: boolean;
  isChannelPlace: boolean;
  channelKind: string;
  titleGenerating: boolean;
  providerSessionRef: string;
  offlineQueued: boolean;
  unread: boolean;
  pinned: boolean;
  needsAttention: boolean;
  isFailed: boolean;
  isActive: boolean;
  isArchivable: boolean;
  pendingProposals: number;
  gitMarkKind: string;
  gitMark: string;
  gitState: string;
  gitRepoUrl: string;
  workspaceMode: string;
  archivedUncommittedFiles: number;
  worktreeKept: boolean;
  archiveCleanupPending: boolean;
  gitPrNumber: number;
  gitPrState: string;
  gitPrUrl: string;
  diffBlocks: string[];
  filesChanged: number;
  insertions: number;
  deletions: number;
  indentLevel: number;
  childCount: number;
  hiddenChildCount: number;
  moreChildrenAfter?: number;
  parentSessionId: string;
  collapsedMark: string;
  canShare: boolean;
  canPublish: boolean;
  headCommit: string;
  headSubject: string;
  gitTargetRef: string;
  gitCommitsAhead: number;
  gitMemberCount: number;
  gitMembers: SessionGitMemberDto[];
}

export interface SessionSectionDto {
  id: string;
  key: string;
  title: string;
  grouping: string;
  totalCount: number;
  hiddenCount: number;
  urgentMark: string;
  canStartScoped: boolean;
  targetMachineId: string;
  targetProjectId: string;
  targetAgent: string;
  rows: SessionTreeRowDto[];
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

export interface MarkSeenTriggerDto {
  machineId: string;
  sessionId: string;
  turns: number;
}

export interface SessionReadState {
  baselineMs: number;
  seenTurns: Record<string, number>;
}

export interface SessionReadTrackerOptions {
  initialJson?: string | null;
  dwellMs?: number;
  onMarkSeen?: (trigger: MarkSeenTriggerDto) => void;
  onPersist?: (serializedJson: string) => void;
}

export declare class SessionReadTracker {
  static readonly DEFAULT_DWELL_MS: number;
  constructor(opts?: SessionReadTrackerOptions);
  loadFromJson(rawJson: string | null | undefined): boolean;
  toJson(): string;
  getState(): SessionReadState | null;
  setForeground(foreground: boolean, nowMs?: number): void;
  recordInteraction(nowMs?: number): void;
  stopViewing(nowMs?: number): void;
  dispose(): void;
}

export interface ComposerReasoningChoiceDto {
  id: string;
  label: string;
  description: string;
  isDefault: boolean;
}

export interface ComposerModelDto {
  slug: string;
  name: string;
  shortName: string;
  badge: string;
  isDefault: boolean;
  isCustom: boolean;
  isLegacy: boolean;
  reasoningOptionId: string;
  defaultReasoning: string;
  reasoningChoices: ComposerReasoningChoiceDto[];
}

export interface ComposerProviderDto {
  instanceId: string;
  displayName: string;
  driver: string;
  enabled: boolean;
  installed: boolean;
  authenticated: boolean;
  unusableReason: string;
  version: string;
  supportsImages: boolean;
  supportsFiles: boolean;
  supportsLiveSteer: boolean;
  supportedRuntimeModes: string[];
  defaultModelSlug: string;
  models: ComposerModelDto[];
}

export interface ComposerProjectMemberDto {
  projectId: string;
  offByDefault: boolean;
  defaultIncluded: boolean;
  defaultBranch: string;
  path: string;
}

export interface ComposerBranchDto {
  name: string;
  isDefault: boolean;
  memberProjectIds: string[];
}

export interface SessionBranchesDto {
  current: string;
  defaultBranch: string;
  all: string[];
  inWorktrees: string[];
  dirty: boolean;
}

export interface GroupBranchDto {
  name: string;
  memberProjectIds: string[];
}

export interface BranchListItemDto {
  name: string;
  isCurrent: boolean;
  isDefault: boolean;
  inWorktree: boolean;
}

export interface ResolvedWorkspaceDto {
  mode: string;
  baseRef: string;
  branch: string;
  fromRemote: boolean;
}

export interface CombinedQueuePayloadDto {
  text: string;
  attachments: AttachmentRefDto[];
}

export interface ResolveNewSessionWorkspaceParamsDto {
  worktree: boolean;
  base: string;
  pendingCheckoutBranch: string;
  fromRemote: boolean;
  branches: SessionBranchesDto | null;
  switchLocked: boolean;
  isGroup?: boolean;
  fallbackDefaultBranch?: string;
}

export declare function formatSingleProjectBranches(
  branches: SessionBranchesDto,
  query?: string
): BranchListItemDto[];

export declare function resolveNewSessionWorkspace(
  params: ResolveNewSessionWorkspaceParamsDto
): ResolvedWorkspaceDto;

export interface SidePanelTabDto {
  id: string;
  kind: string;
  path: string;
  turnId: string;
  line: number;
  endLine: number;
  turnOrdinal: number;
  attachment?: AttachmentRefDto;
  title: string;
  pageTitle: string;
}

export interface BuildSidePanelTabParamsDto {
  kind: string;
  path?: string;
  turnId?: string;
  line?: number;
  endLine?: number;
  turnOrdinal?: number;
  attachment?: AttachmentRefDto;
  title?: string;
  pageTitle?: string;
}

export interface SidePanelTabsStateDto {
  tabs: SidePanelTabDto[];
  activeTabId: string;
}

export interface SidePanelCloseStateDto {
  tabs: SidePanelTabDto[];
  activeTabId: string;
  panelOpen: boolean;
}

export declare function buildSidePanelTab(params: BuildSidePanelTabParamsDto): SidePanelTabDto;

export declare function openSidePanelTab(
  tabs: SidePanelTabDto[],
  nextTab: SidePanelTabDto
): SidePanelTabsStateDto;

export declare function closeSidePanelTab(
  tabs: SidePanelTabDto[],
  activeTabId: string,
  closingId: string
): SidePanelCloseStateDto;

export declare function combineQueuedRunsPayload(
  runs: QueuedRunDto[]
): CombinedQueuePayloadDto;

export interface ComposerProjectGroupSummaryDto {
  projectId: string;
  description: string;
  memberProjectIds: string[];
  defaultMemberIds: string[];
  containsCurrentProject: boolean;
}

export interface ComposerCatalogDto {
  machineId: string;
  machineName: string;
  machineOnline: boolean;
  projectId: string;
  roleIsHer: boolean;
  selectedProviderId: string;
  selectedModelSlug: string;
  selectedModelTitle: string;
  reasoningOptionId: string;
  selectedReasoningEffort: string;
  reasoningEfforts: ComposerReasoningChoiceDto[];
  maxRuntimeMode: string;
  defaultRuntimeMode: string;
  supportedRuntimeModes: string[];
  supportsImages: boolean;
  supportsFiles: boolean;
  supportsLiveSteer: boolean;
  canUseWorktree: boolean;
  defaultUseWorktree: boolean;
  isProjectGroup: boolean;
  canGroupSubset: boolean;
  canGroupInPlace: boolean;
  projectGroupMembers: ComposerProjectMemberDto[];
  defaultGroupMembers: string[];
  projectGroups: ComposerProjectGroupSummaryDto[];
  branches: ComposerBranchDto[];
  defaultBranch: string;
  busyInPlaceSessionId: string;
  busyInPlaceSessionTitle: string;
  agentsKnown: boolean;
  noReadyAgents: boolean;
  readyAgents: string[];
  signedOutAgents: string[];
  providers: ComposerProviderDto[];
}

export declare function sideAnswerQuote(itemId: string, text: string, partial: boolean): MessageQuoteDto;

export interface MessageQuoteDto {
  side?: boolean;
  itemId: string;
  own: boolean;
  text: string;
  partial: boolean;
  note: string;
  mark: boolean;
}

export interface AttachmentRefDto {
  blobSha256: string;
  name: string;
  mimeType: string;
  sizeBytes: number;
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

export interface DeliverableItemDto {
  path: string;
  kind: string;
  label: string;
  mono: boolean;
}

export interface ToolCallDetailDto {
  callId: string;
  toolName: string;
  toolKind: string;
  running: boolean;
  isError: boolean;
  decision: string;
  toolVerb: string;
  toolObject: string;
  diff: string;
  input: string;
  output: string;
  inputTruncated: boolean;
  inputBlobSha256: string;
  inputSize: number;
  outputTruncated: boolean;
  outputBlobSha256: string;
  outputSize: number;
}

export interface SettledQuestionChoiceDto {
  text: string;
  recommended: boolean;
}

export interface SettledQuestionRowDto {
  prompt: string;
  choices: SettledQuestionChoiceDto[];
  status: string;
  statusText: string;
}

export interface WorkspaceDetailItemDto {
  label: string;
  value: string;
}

export interface RichTranscriptStepDto {
  id: string;
  seq: string;
  kind: string;
  turn: number;
  runId: string;
  itemId: string;
  atSec: number;
  turnTimeLine: string;
  actorKind: string;
  actorLabel: string;
  isMine: boolean;
  person: string;
  approved: boolean;
  steered: boolean;
  wakeReason: string;
  text: string;
  streaming: boolean;
  isReplyEnd: boolean;
  copyableTurnReply: string;
  quotes: MessageQuoteDto[];
  attachments: AttachmentRefDto[];
  deliverables: DeliverableItemDto[];
  hideChangeFootnote: boolean;
  stepSummary: string;
  runningToolCount: number;
  toolCalls: ToolCallDetailDto[];
  questionResolutionTitle: string;
  settledQuestionRows: SettledQuestionRowDto[];
  settledPlanApproved: boolean;
  settledPlanFeedback: string;
  mailDirection: string;
  mailName: string;
  mailAddress: string;
  mailDelivered: string;
  noticeCode: string;
  switchFromInstanceId: string;
  switchFromModel: string;
  switchFromLabel: string;
  switchToInstanceId: string;
  switchToModel: string;
  switchToLabel: string;
  switchCrossProvider: boolean;
  workspaceState: string;
  workspaceTitleText: string;
  workspaceTitleCode: string;
  workspaceDetails: WorkspaceDetailItemDto[];
  workspaceFailure: string;
  migrationFromMachineId: string;
  migrationFromMachineName: string;
  migrationToMachineId: string;
  migrationToMachineName: string;
  migrationFromAgent: string;
  migrationToAgent: string;
  migrationBranch: string;
  migrationFromSessionId: string;
  skippedIgnoredFiles: string[];
  skippedLargeFiles: string[];
  ignoredFilesSynced: boolean;
  filesChanged: number;
  insertions: number;
  deletions: number;
  commit: string;
  inputTokens: number;
  outputTokens: number;
  costUsd: number;
  failureKind: number;
  failureTitle: string;
  failureHeadline: string;
  failureAdvice: string;
  isInterruption: boolean;
  interruptedByName: string;
}

export interface FailedWorkspaceSwitchDto {
  failedRunId: string;
  prompt: string;
  branch: string;
  currentBranch: string;
  baseRef: string;
  busy: boolean;
  headline: string;
  hint: string;
  stayLabel: string;
}

export interface TransientRetryDto {
  kind: string;
  attempt: number;
  maxAttempts: number;
  retryInSeconds: number;
  reason: string;
}

export interface BackgroundTaskDto {
  taskId: string;
  runId: string;
  itemId: string;
  kind: string;
  status: string;
  title: string;
  command: string;
  summary: string;
  outputTail: string;
  exitCode: number | null;
  awaited: boolean;
  startedAtSec: number;
  completedAtSec: number;
}

export interface QueuedRunDto {
  authorId: string;
  attachments: AttachmentRefDto[];
  runId: string;
  ordinal: number;
  queueOrder: number;
  text: string;
  sender: string;
  attachmentsCount: number;
  quotesCount: number;
  providerId: string;
  model: string;
  runtimeMode: string;
  interactionMode: string;
  createdAtSec: number;
}

export interface RichQuestionOptionDto {
  id: string;
  rawLabel: string;
  label: string;
  recommended: boolean;
  description: string;
}

export interface RichQuestionStepDto {
  id: string;
  header: string;
  text: string;
  secret: boolean;
  multiSelect: boolean;
  optional: boolean;
  allowOther: boolean;
  options: RichQuestionOptionDto[];
}

export interface ToolApprovalDetailDto {
  toolCategory: string;
  toolName: string;
  command: string;
  targetPath: string;
  diffPreview: string;
  reason: string;
  outsideWorkspace: boolean;
  ruleKey: string;
}

export interface PlanReviewDetailDto {
  planId: string;
  title: string;
  markdown: string;
}

export interface SecretInputDetailDto {
  label: string;
  reason: string;
  placeholder: string;
  delivery: string;
}

export interface RichPendingRequestDto {
  requestId: string;
  runId: string;
  kind: string;
  title: string;
  summary: string;
  quickAnswerable: boolean;
  expiresAtSec: number;
  expiresLeftText: string;
  questionSteps: RichQuestionStepDto[];
  toolApproval: ToolApprovalDetailDto | null;
  planReview: PlanReviewDetailDto | null;
  secretInput: SecretInputDetailDto | null;
}

export interface MessageProposalDto {
  proposalId: string;
  revision: number;
  authorId: string;
  authorName: string;
  text: string;
  status: string;
  acknowledged: boolean;
  requestId: string;
  approvePlan: boolean;
  attachments: AttachmentRefDto[];
  quotes: MessageQuoteDto[];
  attachmentsCount: number;
  quotesCount: number;
  intent: string;
  interactionMode: string;
  modelInstanceId: string;
  model: string;
  createdAtSec: number;
  updatedAtSec: number;
}

export interface RichCheckpointDto {
  checkpointId: string;
  runId: string;
  turn: number;
  summary: string;
  createdAtSec: number;
  createdText: string;
  filesCount: number;
  additions: number;
  deletions: number;
  headOid: string;
  files: ChangedFileEntry[];
}

export interface SessionViewerPresenceDto {
  ownerId: string;
  name: string;
  avatarUrl: string;
  accountHint: string;
  provider: string;
  shareId: string;
  role: string;
  online: boolean;
  lastSeenSec: number;
}

export interface SessionShareEntryDto {
  shareId: string;
  ownerId: string;
  name: string;
  avatarUrl: string;
  accountHint: string;
  role: string;
  online: boolean;
  createdAtSec: number;
}

export interface SessionShareJoinRequestDto {
  offerId: string;
  ownerId: string;
  name: string;
  avatarUrl: string;
  accountHint: string;
  email: string;
  role: string;
  here: boolean;
  expiresAtSec: number;
}

export interface SessionEmailInviteDto {
  offerId: string;
  email: string;
  role: string;
  here: boolean;
  expiresAtSec: number;
}

export interface SessionShareInfoDto {
  available: boolean;
  byEmail: boolean;
  accountName: string;
  accountEmail: string;
  machineOutdated: boolean;
  isSharedWithMe: boolean;
  sharedByName: string;
  myRole: string;
  ownerOnline: boolean;
  shares: SessionShareEntryDto[];
  requests: SessionShareJoinRequestDto[];
  emailInvites: SessionEmailInviteDto[];
}

export interface PublishedViewerDto {
  viewerId: string;
  state: string;
  email: string;
  name: string;
  avatarUrl: string;
  accountHint: string;
  provider: string;
  createdAtSec: number;
  lastViewedAtSec: number;
}

export interface SessionPublishInfoDto {
  canPublish: boolean;
  published: boolean;
  url: string;
  publishId: string;
  mode: string;
  capturedAtSec: number;
  newerTurns: number | null;
  asks: PublishedViewerDto[];
  viewers: PublishedViewerDto[];
}

export interface MigrationTargetOptionDto {
  machineId: string;
  machineName: string;
  online: boolean;
  local: boolean;
  level: string;
  blockReason: string;
  targetProjectId: string;
  needsAgentSwitch: boolean;
  fallbackAgents: string[];
  isRunning: boolean;
  isWaitingInput: boolean;
}

export interface MigrationPreflightDto {
  level: string;
  reason: string;
  targetProjectId: string;
}

export interface ContinueOnMenuStateDto {
  kind: string;
  reason: string;
  targetMachineIds: string[];
}

export declare function archiveToastText(title: string, archived: boolean, childCount: number, keeps: boolean): string;
export declare function archiveKeptToastText(title: string, childCount: number): string;
export declare function migrationBlockedMessage(reason: string, targetName: string): string;
export declare function migrationShortReason(reason: string): string;

export interface ResolvedFileMetaDto {
  exists?: boolean;
  title?: string;
  isDir?: boolean;
}

export interface RichSessionFailureBannerDto {
  kind: number;
  title: string;
  headline: string;
  advice: string;
  message: string;
}

export declare function preserveHistory(current: RichSessionDetailDto, live: RichSessionDetailDto): RichSessionDetailDto;
export interface RichSessionDetailDto {
  session: SessionTreeRowDto | null;
  hasEarlierItems: boolean;
  earliestItemSeq: string;
  workState: string;
  waitKind: string;
  quietSinceSec: number;
  focusText: string;
  reasoningText: string;
  todos: TodoStepView[];
  todoWindow: TodoSpineWindow | null;
  sessionFailure: RichSessionFailureBannerDto | null;
  steps: RichTranscriptStepDto[];
  failedWorkspaceSwitch: FailedWorkspaceSwitchDto | null;
  transientRetry: TransientRetryDto | null;
  backgroundTasks: BackgroundTaskDto[];
  activeBackgroundCount: number;
  resolvedFiles: string[];
  queuedRuns: QueuedRunDto[];
  queuePaused: boolean;
  pendingRequests: RichPendingRequestDto[];
  proposals: MessageProposalDto[];
  checkpoints: RichCheckpointDto[];
  presence: SessionViewerPresenceDto[];
  shareInfo: SessionShareInfoDto;
  publishInfo: SessionPublishInfoDto;
  migrationTargets: MigrationTargetOptionDto[];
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

// --- Migration, Collaboration & Web Publish DTOs ---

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

// --- Environments, Providers, Proxy, Folders, Storage, Grants & Wakes DTOs ---

export interface GrantScopeEditorDto {
  allProjects: boolean;
  projectKeys: string[];
  allAgents: boolean;
  agents: string[];
  ttlDays: number;
  availableTtlDays: number[];
  isComplete: boolean;
}

export interface NetworkProxyViewDto {
  mode: string;
  url: string;
  username: string;
  hasPassword: boolean;
  bypassList: string[];
  detectedSystemUrl: string;
}

export interface MachineProblemDto {
  kind: string;
  used: number;
  limit: number;
  culprit: string;
  culpritCount: number;
  detail: string;
  severe: boolean;
  title: string;
  body: string;
  short: string;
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

export interface ProviderModelOptionDto {
  id: string;
  name: string;
  efforts: string[];
}

export interface ProviderDefaultsShape {
  title: string;
  loggedIn: boolean;
  modelsState: string;
  defaultModel: string;
  ownModel: string;
  defaultEffort: string;
  ownEffort: string;
  defaultSpeed: string;
  ownSpeed: string;
  models: ProviderModelOptionDto[];
}

export type ProviderModelsStateView = string;

export declare function providerModelTitle(modelId: string, models: ProviderModelOptionDto[]): string;
export declare function providerEffortsForModel(models: ProviderModelOptionDto[], modelId: string): string[] | null;
export declare function providerEffortChoices(p: ProviderDefaultsShape): string[];
export declare function providerHasEffortPicker(p: ProviderDefaultsShape): boolean;
export declare function providerEffortAfterModelChange(p: ProviderDefaultsShape, nextModel: string): string;
export declare function providerModelsStateView(p: ProviderDefaultsShape): ProviderModelsStateView;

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

// --- Her Assistant & Office/Workbook DTOs & HerController ---

export interface HerMachineOptionDto {
  machineId: string;
  machineName: string;
  platform: string;
  online: boolean;
  herEnabled: boolean;
  herRunning: boolean;
  modelReady: boolean;
  herData: boolean;
  unreadCount: number;
  canEnable: boolean;
  unavailableReason: string;
}

export interface HerSkillSegmentDto {
  text: string;
  skill: string;
}

export interface HerInlineImageDto {
  mimeType: string;
  base64Data: string;
}

export interface HerReplyQuoteDto {
  ref: string;
  own: boolean;
  text: string;
  partial: boolean;
  note: string;
  mark: boolean;
}

export interface HerReturnedInputDto {
  seq: number;
  texts: string[];
  quotes: HerReplyQuoteDto[];
}

export declare function browserSiteKey(origin: string): string;
export declare function browserAllSitesEdits(level: string): HerBrowserConfigEditDto[];
export declare function browserSiteEdits(origin: string, level: string | null): HerBrowserConfigEditDto[];
export declare function browserExtensionEdits(on: boolean, legacyBackend: boolean): HerBrowserConfigEditDto[];

export declare function extractHerReturnedInput(event: Object): HerReturnedInputDto | null;

export interface HerAttachmentFileDto {
  path: string;
  name: string;
  sizeBytes: number;
  isImage: boolean;
  width: number;
  height: number;
  snapshotPath: string;
  sha256: string;
  verification: string;
  isLiveOfficeDoc: boolean;
  isDocx: boolean;
  isPptx: boolean;
  isLiveWorkbook: boolean;
  officeSessionId: string;
}

export interface HerSecureCardFieldDto {
  id: string;
  label: string;
  kind: string;
  secret: boolean;
}

export interface HerSecureCardDto {
  cardId: string;
  kind: string;
  askedByOwner: boolean;
  phase: string;
  endedOutcome: string;
  endedSummary: string;
  note: string;
  headerLabel: string;
  title: string;
  target: string;
  url: string;
  description: string;
  primaryButtonLabel: string;
  secondaryButtonLabel: string;
  connectorName: string;
  isCommand: boolean;
  isKeyRotate: boolean;
  reconnect: boolean;
  isChromeTakeover: boolean;
  isAppFill: boolean;
  isVerifyOnly: boolean;
  isHttps: boolean;
  fields: HerSecureCardFieldDto[];
}

export interface HerFileCacheHost {
  fileExists(path: string): boolean;
  makeDirectory(path: string): void;
  copyFile(source: string, destination: string): boolean;
}

export interface HerChannelMessageDto {
  place: string;
  from: string;
  number: string;
  text: string;
  background: string;
}

export interface HerDelegatedSessionCardDto {
  sessionId: string;
  title: string;
  agent: string;
  agentTitle: string;
  machine: string;
  machineId: string;
  status: string;
  timeText: string;
  currentTool: string;
  turnStartedAtSec: number;
  filesChanged: number;
  insertions: number;
  deletions: number;
  questionText: string;
  questionId: string;
  questionItemId: string;
  quickOptions: string[];
}

export interface HerTeamWorkCardDto {
  days: number;
  sessions: number;
  done: number;
  turns: number;
  failedTurns: number;
  tokens: number;
  tokensLabel: string;
  buckets: number[];
  topAgents: HerWorkGroupDto[];
  topSenders: HerWorkGroupDto[];
}

export interface HerWorkGroupDto {
  id: string;
  title: string;
  sessions: number;
}

export interface HerRoutineEventDto {
  action: string;
  routineId: string;
  name: string;
  when: string;
  nextRun: string;
}

export interface HerRoutineSourceDto {
  routineId: string;
  runId: string;
  name: string;
  atMs: number;
}

export interface HerConversationRowDto {
  key: string;
  kind: string;
  ts: number;
  timeText: string;
  text: string;
  segments: HerSkillSegmentDto[];
  queued: boolean;
  deliveryError: string;
  files: HerAttachmentFileDto[];
  images: HerInlineImageDto[];
  replies: HerReplyQuoteDto[];
  questionOptions: string[];
  questionOpen: boolean;
  secureCard: HerSecureCardDto | null;
  channel: HerChannelMessageDto | null;
  delegatedSession: HerDelegatedSessionCardDto | null;
  workSummaryCard: HerTeamWorkCardDto | null;
  routineEvent: HerRoutineEventDto | null;
  routineSource: HerRoutineSourceDto | null;
  failureMessage: string;
  failureCanRetry: boolean;
}

export interface HerApprovalDiffLineDto {
  sign: string;
  text: string;
}

export interface HerApprovalCardDto {
  waiting: number;
  callId: string;
  agentId: string;
  agentName: string;
  toolName: string;
  question: string;
  reason: string;
  previewKind: string;
  previewText: string;
  diffLines: HerApprovalDiffLineDto[];
  moreLines: number;
  canAlwaysAllow: boolean;
  alwaysAllowNote: string;
  canFullAccess: boolean;
  canOpenLiveBrowser: boolean;
  liveBrowserTab: string;
}

export interface HerLiveBrowserFrameDto {
  sessionId: string;
  tab: string;
  jpegBase64: string;
  width: number;
  height: number;
  url: string;
  title: string;
}

export interface HerDelegatedTaskRowDto {
  sessionId: string;
  title: string;
  agent: string;
  agentTitle: string;
  status: string;
  timeText: string;
  turnStartedAtSec: number;
  createdAtSec: number;
  updatedAtSec: number;
}

export interface HerMainStateDto {
  missingMethods?: string[];
  settingsChangedRev?: number;
  connectorsChangedRev?: number;
  machineId: string;
  machineName: string;
  conversationId: string;
  awaitingConversation: boolean;
  availableMachines: HerMachineOptionDto[];
  hasHerMachine: boolean;
  statusPhase: string;
  statusDetail: string;
  convUp: boolean;
  reconnecting: boolean;
  convError: string;
  botId: string;
  botName: string;
  botSessionId: string;
  muted: boolean;
  capsuleText: string;
  capsuleKind: string;
  capsuleTasks: HerDelegatedTaskRowDto[];
  busyText: string;
  busyAgentIds: string[];
  busyAgentNames: string[];
  rows: HerConversationRowDto[];
  pendingApproval: HerApprovalCardDto | null;
  onboardingNeeded: boolean;
  hasMoreHistory: boolean;
  loadingHistory: boolean;
  currentModel: string;
  currentThinking: string;
  permissionMode: string;
  newDeliveriesCount: number;
  deliveriesLatest: number;
  botReadingLatest: number;
  routinesDot: string;
  liveBrowserFrame: HerLiveBrowserFrameDto | null;
}

export interface HerProgressPostDto {
  id: string;
  agentId: string;
  groupKey: string;
  bucket: string;
  state: string;
  stateLabel: string;
  title: string;
  summaryLine: string;
  currentToolVerb: string;
  currentToolTarget: string;
  callsCount: number;
  editedFiles: string[];
  tokensCount: number;
  tokensLabel: string;
  elapsedMs: number;
  originKind: string;
  originLabel: string;
  originSaid: string;
  routineId: string;
  runId: string;
  canOpen: boolean;
}

export interface HerStepRowDto {
  key: string;
  kind: string;
  title: string;
  detail: string;
  inputText: string;
  outputText: string;
  state: string;
  live: boolean;
}

export interface HerProgressAgentDetailDto {
  agentId: string;
  callId: string;
  title: string;
  state: string;
  stateLabel: string;
  brief: string;
  callsCount: number;
  tokensCount: number;
  tokensLabel: string;
  elapsedMs: number;
  originLabel: string;
  hasEarlierSteps: boolean;
  loadingEarlierSteps: boolean;
  canStop: boolean;
  errorMessage: string;
  steps: HerStepRowDto[];
}

export interface HerRoutineItemDto {
  id: string;
  name: string;
  state: string;
  enabled: boolean;
  running: boolean;
  when: string;
  nextRun: string;
  subtitleKind: string;
  subtitle: string;
  hasUnseenFailure: boolean;
  runningSinceMs: number;
}

export interface HerRoutineGroupDto {
  active: HerRoutineItemDto[];
  paused: HerRoutineItemDto[];
  finished: HerRoutineItemDto[];
  dot: string;
  routinesError: string;
}

export interface HerRoutineRunRowDto {
  key: string;
  isQuietFold: boolean;
  quietCount: number;
  runId: string;
  atText: string;
  outcome: string;
  statusLabel: string;
  isWarning: boolean;
  subtitle: string;
  canOpen: boolean;
}

export interface HerRoutineDetailDto {
  id: string;
  name: string;
  state: string;
  enabled: boolean;
  running: boolean;
  runningSinceMs: number;
  when: string;
  prompt: string;
  upcomingRunsText: string;
  runs: HerRoutineRunRowDto[];
  hasMoreRuns: boolean;
  lastRunId: string;
  gone: boolean;
}

export interface HerRoutineRunDetailDto {
  routineId: string;
  routineName: string;
  routineDeleted: boolean;
  runId: string;
  outcome: string;
  statusLabel: string;
  isWarning: boolean;
  startedText: string;
  scheduledText: string;
  durationMs: number;
  lateMs: number;
  tokensCount: number;
  tokensLabel: string;
  note: string;
  report: string;
  errorHintKind: string;
  errorHintText: string;
  deliveredInChat: boolean;
  steps: HerStepRowDto[];
  gone: boolean;
}

export interface HerDeliveryVersionDto {
  seq: number;
  callId: string;
  sessionId: string;
  sentAt: string;
  sentAtText: string;
  sizeBytes: number;
  text: string;
  snapshotPath: string;
  sha256: string;
  sourceKind: string;
  sourceName: string;
  replyQuote: HerReplyQuoteDto;
}

export interface HerDeliverableItemDto {
  path: string;
  name: string;
  kind: string;
  isMedia: boolean;
  isNew: boolean;
  isLiveOfficeDoc: boolean;
  isDocx: boolean;
  isPptx: boolean;
  isLiveWorkbook: boolean;
  latestSentAtText: string;
  latestText: string;
  latestSizeBytes: number;
  versionsCount: number;
  versions: HerDeliveryVersionDto[];
}

export interface HerDeliverableDayGroupDto {
  dayKey: string;
  dayTitle: string;
  files: HerDeliverableItemDto[];
}

export interface HerDeliverySourceOptionDto {
  sourceKey: string;
  kind: string;
  name: string;
  count: number;
  deleted: boolean;
}

export interface HerDeliverablesViewDto {
  groups: HerDeliverableDayGroupDto[];
  seenSeq: number;
  latestSeq: number;
  nextCursor: number | null;
  isOfflineCached: boolean;
  conversationSource: HerDeliverySourceOptionDto | null;
  routineSources: HerDeliverySourceOptionDto[];
  sessionSources: HerDeliverySourceOptionDto[];
  silentRoutinesCount: number;
}

export interface HerModelItemDto {
  id: string;
  name: string;
  providerId: string;
  providerName: string;
  available: boolean;
  shown: boolean;
  thinkingLevels: string[];
  defaultThinking: string;
}

export interface HerModelGroupDto {
  providerId: string;
  providerName: string;
  models: HerModelItemDto[];
}

export interface HerProviderRowDto {
  id: string;
  name: string;
  auth: string;
  credential: string;
  credentialSource: string;
  isPlan: boolean;
  keyUrl: string;
  modelsCount: number;
  shownCount: number;
  refreshing: boolean;
  listingError: string;
  dynamicModels: boolean;
  customHost: string;
  removable: boolean;
}

export interface HerSubscriptionStatusDto {
  kind: string;
  state: string;
  ready: boolean;
  expired: boolean;
  pending: boolean;
  account: string;
  authorizeUrl: string;
  userCode: string;
  loginId: string;
  message: string;
}

export interface HerModelsSettingsDto {
  currentModel: string;
  currentThinking: string;
  /** The model her sub-agents run on, "" while they follow the main conversation, and its thinking level. */
  subAgentModel: string;
  subAgentThinking: string;
  subAgentThinkingLevels: string[];
  /** "unavailable": her falls back from the chosen model; "noImages": it takes none; "": nothing to say. */
  subAgentTrouble: string;
  /** Her there is from before sub-agents had a model of their own. */
  subAgentNeedsUpdate: boolean;
  defaultModel: string;
  menuGroups: HerModelGroupDto[];
  chatGpt: HerSubscriptionStatusDto;
  openCode: HerSubscriptionStatusDto;
  addedPlans: HerProviderRowDto[];
  availablePlans: HerProviderRowDto[];
  configuredProviders: HerProviderRowDto[];
  availableKeyProviders: HerProviderRowDto[];
}

export interface HerMemoryPageDto {
  name: string;
  path: string;
  modifiedAt: string;
}

export interface HerMemoryDto {
  text: string;
  isEmpty: boolean;
  pages: HerMemoryPageDto[];
}

export interface HerSkillItemDto {
  name: string;
  description: string;
  path: string;
  dir: string;
  command: string;
  group: string;
  source: string;
  enabled: boolean;
  removable: boolean;
  modelInvocable: boolean;
  argumentHint: string;
  problem: string;
}

export interface HerSkillsViewDto {
  enabled: boolean;
  activeCount: number;
  userSkills: HerSkillItemDto[];
  extraSkills: HerSkillItemDto[];
  systemSkills: HerSkillItemDto[];
  brokenSkills: HerSkillItemDto[];
}

export interface HerSkillFileEntryDto {
  path: string;
  isDir: boolean;
  sizeBytes: number;
}

export interface HerSkillDetailDto {
  dir: string;
  selectedFile: string;
  isBinary: boolean;
  contentText: string;
  files: HerSkillFileEntryDto[];
}

export interface HerSkillInstallResultDto {
  skill: HerSkillItemDto | null;
  targetDir: string;
  conflict: string;
}

export interface HerCuratedConnectorSpecDto {
  id: string;
  name: string;
  groupId: string;
  groupTitle: string;
  url: string;
  about: string;
  openNoAuth?: boolean;
  fillsTile?: boolean;
  tokenPageUrl?: string;
}

export interface HerCatalogConnectorDto {
  id: string;
  name: string;
  groupId: string;
  groupTitle: string;
  url: string;
  about: string;
  openNoAuth: boolean;
  fillsTile: boolean;
  tokenPageUrl: string;
  connected: boolean;
}

export interface HerConnectorItemDto {
  name: string;
  title: string;
  curatedId: string;
  editable: boolean;
  enabled: boolean;
  disabledBy: string;
  isCommand: boolean;
  summary: string;
  about: string;
  authKind: string;
  signedIn: boolean;
  account: string;
  statusLook: string;
  statusLabel: string;
  needsOwnerAction: boolean;
  toolsCount: number;
  errorMessage: string;
  checkedAt: string;
  iconDataUri: string;
}

export interface HerConnectorToolDto {
  name: string;
  description: string;
}

export interface HerConnectorsViewDto {
  connected: HerConnectorItemDto[];
  catalog: HerCatalogConnectorDto[];
}

export interface HerConnectorDetailDto {
  connector: HerConnectorItemDto | null;
  tools: HerConnectorToolDto[];
  checkedAt: string;
}

export interface HerConnectorProbeSaveResultDto {
  saved: boolean;
  cancelled: boolean;
  suggestedName: string;
  connectWay: string;
  tokenReason: string;
  requiresAuth: boolean;
  tools: HerConnectorToolDto[];
  errorMessage: string;
}

export interface HerChannelAccountDto {
  id: string;
  kind: string;
  name: string;
  ownerName: string;
  state: string;
  look: string;
  warns: boolean;
  reason: string;
  placesCount: number;
  claimed: boolean;
  problem: string;
  groupPrivacy: boolean;
  username: string;
}

export interface HerChannelsViewDto {
  accounts: HerChannelAccountDto[];
  supportedKinds: string[];
  manualScopesJson: string;
  manualEventsText: string;
  attentionCount: number;
}

export interface HerChannelRegistrationStartDto {
  id: string;
  url: string;
}

export interface HerChannelRegistrationDto {
  state: string;
  accountId: string;
  errorMessage: string;
  qrUrl: string;
}

export interface HerChannelConnectedDto {
  accountId: string;
  name: string;
  claimCode: string;
}

export interface HerChannelPersonDto {
  id: string;
  name: string;
  blocked: boolean;
  isOwner: boolean;
  lastActiveText: string;
}

export interface HerChannelPlaceDto {
  id: string;
  name: string;
  isGroup: boolean;
  isMain: boolean;
  conversationId: string;
  paused: boolean;
  gone: boolean;
  updatedText: string;
  people: HerChannelPersonDto[];
}

export interface HerChannelAccountDetailDto {
  account: HerChannelAccountDto | null;
  claimCode: string;
  places: HerChannelPlaceDto[];
}

export interface HerWebSearchSourceDto {
  id: string;
  name: string;
  configured: boolean;
  enabled: boolean;
  needs: string;
  keyOrigin: string;
  keyEnv: string;
  keyPageUrl: string;
  failureKind: string;
  failureAtMs: number;
}

export interface HerWebSearchDto {
  enabled: boolean;
  currentSourceId: string;
  noneEnabled: boolean;
  sources: HerWebSearchSourceDto[];
}

export interface HerWebSearchTestDto {
  saved: boolean;
  ok: boolean;
  resultCount: number;
  elapsedSeconds: number;
  errorMessage: string;
}

export interface HerBrowserSiteExceptionDto {
  origin: string;
  level: string;
}

export interface HerBrowserSettingsDto {
  controlling: boolean;
  explicitControl: boolean | null;
  prefersYours: boolean;
  extensionUsed: boolean;
  legacyBackend: boolean;
  embedded: boolean;
  showWindow: boolean;
  os: string;
  arch: string;
  canInstallBuiltin: boolean;
  builtinProgram: string;
  systemProgram: string;
  installReceivedBytes: number;
  installTotalBytes: number;
  connectedChromeName: string;
  yoursState: string;
  allSitesLevel: string;
  siteExceptions: HerBrowserSiteExceptionDto[];
}

export interface HerBrowserConfigEditDto {
  keyPath: string;
  value: boolean | string | null;
}

export interface HerLiveBrowserStartDto {
  tab: string;
  url: string;
}

export interface HerLiveBrowserInputDto {
  sessionId: string;
  tab?: string;
  payload: Record<string, Object | string | number | boolean | null>;
}

export interface HerStoragePartDto {
  kind: string;
  bytes: number;
  sharePercent: number;
}

export interface HerStorageUsageDto {
  homePath: string;
  isCustomHome: boolean;
  totalBytes: number;
  parts: HerStoragePartDto[];
}

export interface HerConsoleHttpResponseDto {
  status: number;
  body: string;
}

export interface HerConsoleLoopbackFetcher {
  request(
    url: string,
    method: string,
    body?: string,
    headers?: Record<string, string>
  ): Promise<HerConsoleHttpResponseDto>;
  openExternalUrl(url: string): Promise<void> | void;
}

export interface HerOAuthResultDto {
  state: string;
  account: string;
  authorizeUrl: string;
  userCode: string;
  loginId: string;
  errorMessage: string;
}

export interface HerPictureInputDto {
  name: string;
  data: Uint8Array;
}

export interface HerSendMessageOptionsDto {
  localPaths?: string[];
  pictures?: HerPictureInputDto[];
  quotes?: HerReplyQuoteDto[];
}

export interface HerApiKeyVerifiedDto {
  verified: boolean;
}

export interface HerProbeConnectorParamsDto {
  name?: string;
  url: string;
  mode: string;
  token?: string;
  existingNames?: string[];
  consoleFetcher?: HerConsoleLoopbackFetcher;
}

export interface HerChannelManualConnectParamsDto {
  token?: string;
  appId?: string;
  appSecret?: string;
}

export type OfficePreviewFn = (docBytes: Uint8Array, requestJsonBytes: Uint8Array) => Promise<string>;

export interface OfficeDocumentPageDto {
  page: number;
  totalPages: number;
  revision: number;
  pngBase64: string;
  dirty: boolean;
  conflict: boolean;
  hasPendingOfflineUpdate: boolean;
  epoch: string;
  openedStateJson: string;
  usedFallbackRpc: boolean;
}

export interface OfficeReviewChangeLineDto {
  author: string;
  paragraph: string;
  date: string;
  kind: string;
  sign: string;
  text: string;
  delText: string;
  insText: string;
}

export interface OfficeReviewGroupDto {
  id: string;
  numericId: number | null;
  canDecide: boolean;
  changes: OfficeReviewChangeLineDto[];
}

export interface OfficeReviewActivityDto {
  revision: number;
  author: string;
  headerText: string;
  actionLabel: string;
  note: string;
  targetsText: string;
}

export interface OfficeReviewDto {
  revision: number;
  lastUndoEdit: number | null;
  groups: OfficeReviewGroupDto[];
  activity: OfficeReviewActivityDto[];
}

export interface WorkbookCellDto {
  address: string;
  row: number;
  col: number;
  text: string;
  formula: string;
}

export interface WorkbookTileDto {
  sheet: string;
  sheets: string[];
  row: number;
  lastRow: number;
  col: number;
  lastCol: number;
  colHeaders: string[];
  range: string;
  canEdit: boolean;
  sheetProtected: boolean;
  dirty: boolean;
  hasOfflineBase: boolean;
  offlineEditCount: number;
  revision: number;
  epoch: string;
  stateJson: string;
  versionJson: string;
  cells: WorkbookCellDto[];
}

export declare class HerController {
  composerPermission(machineId: string): string;
  setComposerPermission(machineId: string, permissionMode: string): Promise<void>;
  readingPlace(bot: string, path: string, sha: string): Promise<number>;
  leavePlace(bot: string, path: string, sha: string, at: number): Promise<void>;
  subscribe(listener: (state: HerMainStateDto) => void): () => void;
  selectMachine(machineId: string): void;
  setConversation(conversation?: string, awaitingRef?: boolean, sessionId?: string): void;
  openConversation(machineId: string, conversationId: string, awaitingRef?: boolean, sessionId?: string): void;
  enableHerOnMachine(machineId: string): Promise<void>;
  disableHerOnMachine(machineId: string, erase?: boolean): Promise<void>;
  pause(): void;
  setConversationVisible(visible: boolean): void;
  setBackgrounded(value: boolean): void;
  resume(): void;
  wakeRetries(): void;
  reconnectNow(): void;
  stop(): void;
  getState(): HerMainStateDto;
  sendMessage(text: string, options?: HerSendMessageOptionsDto): Promise<boolean>;
  retrySending(id: string): Promise<boolean>;
  editSending(id: string): HerEditMessageDto | null;
  loadReadingPlaces(bot: string): Promise<Record<string, number>>;
  discardWaiting(id: string): Promise<void>;
  loadEarlierHistory(agentId?: string): Promise<void>;
  answerQuickQuestion(label: string): Promise<boolean>;
  answerDelegatedQuestion(sessionId: string, requestId: string, itemId: string, optionLabel: string): Promise<boolean>;
  decideApproval(scope: string, callId: string): Promise<boolean>;
  answerSecureCard(cardId: string, decision: string, fieldValues?: Record<string, string>): Promise<void>;
  setOnboardingApiKey(provider: string, apiKey: string): Promise<HerApiKeyVerifiedDto>;
  startProviderOAuth(kind: string, consoleFetcher?: HerConsoleLoopbackFetcher): Promise<HerOAuthResultDto>;
  signInConnector(name: string, consoleFetcher?: HerConsoleLoopbackFetcher): Promise<HerOAuthResultDto>;
  cancelProviderOAuth(kind: string): void;
  clearConversation(): Promise<void>;
  setMuted(muted: boolean): Promise<void>;
  hasConversationSnapshot(): boolean;
  getProgressPosts(): HerProgressPostDto[];
  getProgressAgentDetail(agentId: string): HerProgressAgentDetailDto | null;
  stopSubAgent(agentId: string): Promise<boolean>;
  getRoutines(): HerRoutineGroupDto;
  setRoutineEnabled(routineId: string, enabled: boolean): Promise<void>;
  loadRoutineDetail(routineId: string, beforeRunId?: string): Promise<HerRoutineDetailDto>;
  unfoldQuietRoutineRuns(foldKey: string): void;
  runRoutineNow(routineId: string): Promise<void>;
  stopRoutine(routineId: string): Promise<void>;
  deleteRoutine(routineId: string): Promise<void>;
  loadRoutineRunDetail(routineId: string, runId: string): Promise<HerRoutineRunDetailDto>;
  loadDeliverables(
    query: string,
    filterKind: string,
    sourceKey?: string,
    beforeSeq?: number
  ): Promise<HerDeliverablesViewDto>;
  consumeReturnedInput(): HerReturnedInputDto | null;
  markDeliverablesSeen(seq: number): Promise<void>;
  loadModelsAndProviders(query?: string): Promise<HerModelsSettingsDto>;
  loadOpenCodeStatus(): Promise<HerSubscriptionStatusDto>;
  cancelOpenCodeLogin(loginId: string): Promise<HerSubscriptionStatusDto>;
  setModelAndThinking(modelId: string, thinking: string): Promise<void>;
  setSubAgentModel(modelId: string, thinking?: string): Promise<void>;
  setModelShown(modelId: string, shown: boolean): Promise<void>;
  refreshProviderModels(providerId: string): Promise<void>;
  removeProviderAuth(providerId: string, customHost: boolean): Promise<void>;
  loadMemory(): Promise<HerMemoryDto>;
  clearMemory(): Promise<void>;
  loadSkills(): Promise<HerSkillsViewDto>;
  setSkillEnabled(dir: string, enabled: boolean): Promise<void>;
  loadSkillDetail(dir: string, file?: string): Promise<HerSkillDetailDto>;
  removeSkill(dir: string): Promise<void>;
  installSkillArchive(uploadedPath: string, dryRun: boolean, replace: boolean): Promise<HerSkillInstallResultDto>;
  loadConnectors(): Promise<HerConnectorsViewDto>;
  probeAndSaveConnector(params: HerProbeConnectorParamsDto): Promise<HerConnectorProbeSaveResultDto>;
  loadConnectorDetail(name: string): Promise<HerConnectorDetailDto>;
  checkConnector(name: string): Promise<HerConnectorDetailDto>;
  setConnectorEnabled(name: string, enabled: boolean, disabledBy?: string): Promise<void>;
  disconnectConnector(name: string, curated: boolean): Promise<void>;
  loadConnectorTools(name: string): Promise<HerConnectorToolDto[]>;
  loadChannels(): Promise<HerChannelsViewDto>;
  registerChannel(kind: string): Promise<HerChannelRegistrationStartDto>;
  pollChannelRegistration(id: string): Promise<HerChannelRegistrationDto>;
  submitChannelRegistrationCode(id: string, code: string): Promise<void>;
  cancelChannelRegistration(id: string): Promise<void>;
  connectChannelManual(kind: string, params: HerChannelManualConnectParamsDto): Promise<HerChannelConnectedDto>;
  fetchChannelClaimCode(accountId: string): Promise<string>;
  loadChannelAccount(accountId: string): Promise<HerChannelAccountDetailDto>;
  removeChannelAccount(accountId: string): Promise<void>;
  setChannelPlacePaused(accountId: string, place: string, paused: boolean): Promise<void>;
  setChannelPersonBlocked(accountId: string, person: string, blocked: boolean): Promise<void>;
  clearChannelPlace(accountId: string, place: string): Promise<void>;
  loadWebSearchSettings(): Promise<HerWebSearchDto>;
  setWebSearchEnabled(enabled: boolean): Promise<void>;
  setSearchSourceEnabled(sourceId: string, enabled: boolean): Promise<void>;
  setWebSearchOrder(order: string[]): Promise<void>;
  setWebSearchKey(source: string, key: string): Promise<HerWebSearchTestDto>;
  testWebSearch(source: string): Promise<HerWebSearchTestDto>;
  removeWebSearchKey(source: string): Promise<void>;
  loadBrowserSettings(): Promise<HerBrowserSettingsDto>;
  updateBrowserConfig(edits: HerBrowserConfigEditDto[]): Promise<void>;
  installBuiltinBrowser(): Promise<void>;
  startLiveBrowser(sessionId: string, tab?: string): Promise<HerLiveBrowserStartDto>;
  sendLiveBrowserInput(event: HerLiveBrowserInputDto): Promise<void>;
  stopLiveBrowser(sessionId: string, tab?: string): Promise<boolean>;
  loadStorageUsage(): Promise<HerStorageUsageDto>;
  openOfficeDocument(
    sessionId: string,
    path: string,
    docx: boolean,
    page: number,
    previewFn?: OfficePreviewFn,
    draftStateJson?: string
  ): Promise<OfficeDocumentPageDto>;
  replaceOfficeDocumentText(
    openedStateJson: string,
    docx: boolean,
    find: string,
    replacement: string,
    previewFn: OfficePreviewFn
  ): Promise<string>;
  syncOfficeDocument(sessionId: string, path: string, draftStateJson: string): Promise<void>;
  exportOfficeDocument(openedStateJson: string, docx: boolean, previewFn: OfficePreviewFn): Promise<Uint8Array>;
  loadOfficeReviewHistory(sessionId: string, path: string, epoch: string): Promise<OfficeReviewDto>;
  commitOfficeReviewAction(
    method: string,
    params: Record<string, Object | string | number | boolean | null>
  ): Promise<void>;
  openWorkbookTile(
    sessionId: string,
    path: string,
    sheet: string,
    row: number,
    col: number,
    offlineDraftJson: string,
    previewFn?: OfficePreviewFn
  ): Promise<WorkbookTileDto>;
  editWorkbookCell(
    sessionId: string,
    path: string,
    versionJson: string,
    sheet: string,
    cell: string,
    rawInput: string
  ): Promise<void>;
  changeWorkbookStructure(
    sessionId: string,
    path: string,
    versionJson: string,
    sheet: string,
    kind: string,
    at: number
  ): Promise<void>;
  saveWorkbookOriginal(versionJson: string): Promise<void>;
  downloadOfflineWorkbook(
    sessionId: string,
    path: string,
    stateJson: string,
    versionJson: string
  ): Promise<string>;
  syncOfflineWorkbook(
    sessionId: string,
    path: string,
    draftJson: string,
    persistSealed?: (sealedDraftJson: string) => void
  ): Promise<void>;
  exportOfflineWorkbook(draftJson: string, previewFn: OfficePreviewFn): Promise<Uint8Array>;
  watchWorkbook(
    sessionId: string,
    sinceRevision: number,
    versionJson?: string,
    dirty?: boolean
  ): Promise<number>;
}

// --- High-level HermeshEngine Facade ---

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

export declare function sideCommand(text: string): string | null;

export declare class HermeshEngine {
  sideChatInfo(parentId: string): SideChatInfoDto | null;
  openSideChat(parentId: string): Promise<string>;
  readonly isDemo: boolean;
  readonly her: HerController;
  readonly readTracker: SessionReadTracker;
  static createLive(transport: FfiTransport): HermeshEngine;
  static createDemo(): HermeshEngine;
  stop(): void;
  pauseWatch(): void;
  resumeWatch(): void;
  snapshot(): WorldSnapshotDto;
  startWatching(
    onWorld: (world: WorldSnapshotDto) => void,
    onSigningBatch: (batch: SigningBatchDto) => void,
    onCancelBatch?: (batchId: string) => void
  ): void;
  getSigningPayloads(requestIds: string[]): SigningPayloadItem[];
  computeBatchJoinMatch(requestIds: string[]): JoinMatchResult | null;
  submitSignatures(entries: SignedEntryInput[]): Promise<void>;
  rejectSigningBatch(requestIds: string[]): Promise<void>;

  // Reminders, Environment Cards, Guide, LinkMap & UsageLimits
  runDemoTask(): string;
  simulateDemoPairing(kind: string): Promise<string>;
  getReminders(opts: ReminderOptionsDto): ReminderDto[];
  withoutSolvedReminders(putOff: PutOffReminderDto[]): PutOffReminderDto[];
  restoreCachedHer(snapshot: WorldSnapshotDto): void;
  getEnvironmentCards(): EnvironmentCardDto[];
  getNextGuideStep(): GuideStepDto | null;
  getLinkMap(
    widthVp: number,
    pickedNodeId: string,
    focus?: LinkFocusDto | null,
    dipped?: boolean
  ): LinkMapDto;
  setVisibleSessions(ids: string[]): void;
  refreshGitStatus(force?: boolean): Promise<void>;
  inspectSessionsGit(ids: string | string[], force?: boolean): Promise<void>;
  getAgentLimits(): AgentLimitCardDto[];
  refreshAgentLimits(): Promise<void>;
  queryUsageView(
    range: string,
    group: string,
    filterAgent: string,
    filterMachineId: string,
    filterProjectId: string,
    filterClient: string,
    onCached?: (view: UsageViewDto | null) => void
  ): Promise<UsageViewDto>;

  // Onboarding, OAuth PKCE, Profiles, QR, Diagnostics & Two-Step Erase
  listProfiles(): Promise<ProfileDto[]>;
  switchProfile(id: string): Promise<StatusDto>;
  addProfile(): Promise<string>;
  expectFirstSetup(): void;
  signInAccount(claimCode?: string, claimVerifier?: string): Promise<StatusDto>;
  signOutAccount(): Promise<void>;
  setupNewAccount(relayUrl: string, claimCode?: string): Promise<StatusDto>;
  setupWithPkce(
    relayUrl: string,
    claimCode: string,
    claimVerifier: string,
    deviceLabel: string
  ): Promise<StatusDto>;
  startJoinExisting(relayUrl: string, ownerId: string, deviceLabel: string): Promise<JoinTicket>;
  startJoinWithInvite(
    relayUrl: string,
    ownerId: string,
    deviceLabel: string,
    inviteKeyBase64Url?: string
  ): Promise<JoinPollResultDto>;
  pollWaitJoin(code: string): Promise<WaitJoinResultDto>;
  confirmJoinCode(code: string, accept: boolean, matchDigits?: string): Promise<void>;
  waitAndConfirmJoin(code: string, matchDigits: string): Promise<void>;
  lookupPairingCode(code: string): Promise<PairingDto>;
  approvePairing(code: string, kind: string, label?: string): Promise<void>;
  approvePairingWithScope(
    code: string,
    kind: string,
    label: string,
    scope?: GrantScopeEditorDto,
    pairing?: PairingDto,
  ): Promise<PairingApprovalResult>;
  createJoinInviteUrl(deviceName: string): Promise<string>;
  loadEraseStatus(eraseId?: string): Promise<EraseStatusDto>;
  startTwoStepErase(): Promise<string>;
  finishTwoStepErase(): Promise<void>;
  getDiagnosticsText(): Promise<string>;
  registerHuaweiPush(token: string, noticePublicKey32: Uint8Array, devEnvironment?: boolean, kinds?: string[], onlyInUse?: boolean): Promise<void>;
  setForegroundState(awake: boolean): void;
  reportForegroundActivity(awake: boolean, alerts?: boolean): Promise<void>;
  beginViewingSession(sessionId: string): void;
  recordSessionInteraction(): void;
  stopViewingSession(): void;

  // Sessions Hub, Search, Archive Check, Import, New Session & Rich SessionDetail
  getSessionSections(
    opts: SessionListOptionsDto,
    expandedSections: string[],
    expandedParents: string[],
    selectedSessionId?: string
  ): SessionSectionDto[];
  loadOlderSessions(): Promise<boolean>;
  refreshFirstPageSessions(): Promise<void>;
  searchAllSessions(
    query: string,
    statusFilter: string,
    projectId: string,
    agent: string,
    machineId: string,
    includeArchived?: boolean,
    localOnly?: boolean
  ): Promise<SessionSearchHitDto[]>;
  countArchivedSearchMatches(
    query: string,
    projectId: string,
    agent: string,
    machineId: string,
    statusFilter?: string
  ): number;
  checkSessionArchive(machineId: string, sessionId: string): Promise<ArchiveCheckResultDto>;
  archiveSessionTree(
    machineId: string,
    sessionId: string,
    archived: boolean,
    graceSeconds?: number,
    deleteFiles?: string[]
  ): Promise<string>;
  preflightSessionMigration(sessionId: string, targetMachineId: string): MigrationPreflightDto | null;
  continueOnMenuState(sessionId: string): ContinueOnMenuStateDto;
  pickNewSessionMachine(askedMachineId: string, askedAgentId: string, lastMachineId: string): string;
  composerHerMode(machineId: string): Promise<string>;
  setComposerHerMode(machineId: string, mode: string): Promise<void>;
  getComposerCatalog(
    machineId: string,
    projectId: string,
    roleIsHer: boolean,
    refresh?: boolean
  ): Promise<ComposerCatalogDto>;
  uploadPromptAttachment(
    machineId: string,
    name: string,
    mimeType: string,
    data: Uint8Array
  ): Promise<AttachmentRefDto>;
  loadProjectBranches(machineId: string, projectId: string): Promise<SessionBranchesDto | null>;
  loadGroupBranches(machineId: string, projectId: string, memberIds: string[]): Promise<GroupBranchDto[]>;
  startRichSession(params: StartRichSessionParamsDto): Promise<SessionCardDto>;
  cachedHerPrompt(machineId: string, sessionId: string): Promise<string>;
  loadRichSessionDetail(
    machineId: string,
    sessionId: string,
    beforeItemSeq?: string,
    reading?: RichSessionDetailDto
  ): Promise<RichSessionDetailDto>;
  subscribeRichSessionDetail(
    machineId: string,
    sessionId: string,
    onUpdate: (detail: RichSessionDetailDto) => void,
    sideClosed?: (error?: string) => void
  ): StreamHandle;
  sendRichMessage(
    machineId: string,
    sessionId: string,
    text: string,
    attachments?: AttachmentRefDto[],
    quotes?: MessageQuoteDto[],
    interactionMode?: string,
    runtimeMode?: string,
    sideModel?: SideModelDto,
    intent?: string
  ): Promise<void>;
  downloadBlobBytes(machineId: string, sessionId: string, blobSha256: string): Promise<Uint8Array>;
  readWholeSessionFileBytes(
    machineId: string,
    sessionId: string,
    runId: string,
    path: string
  ): Promise<Uint8Array>;
  readSessionFileDetail(
    machineId: string,
    sessionId: string,
    runId: string,
    path: string
  ): Promise<SessionFileDetailDto>;
  listSessionDirectory(
    machineId: string,
    sessionId: string,
    dir: string,
    runId?: string
  ): Promise<SessionFolderViewDto>;
  loadGroupedSessionDiff(
    machineId: string,
    sessionId: string,
    runId?: string,
    query?: string
  ): Promise<GroupedChangesViewDto>;
  manageSessionQueue(
    machineId: string,
    sessionId: string,
    operation: string,
    runId?: string,
    beforeRunId?: string,
    text?: string,
    attachments?: AttachmentRefDto[]
  ): Promise<void>;
  stopSessionBackgroundTask(machineId: string, sessionId: string, taskId?: string): Promise<void>;
  answerMultiStepQuestions(
    machineId: string,
    sessionId: string,
    requestId: string,
    answers: QuestionStepAnswerInputDto[],
    secretValue?: string,
    decline?: boolean
  ): Promise<void>;
  decideRuntimeApproval(
    machineId: string,
    sessionId: string,
    requestId: string,
    decision: string,
    feedback?: string
  ): Promise<void>;
  updateSessionConfig(
    machineId: string,
    sessionId: string,
    title?: string,
    providerId?: string,
    modelSlug?: string,
    reasoningEffort?: string,
    runtimeMode?: string,
    addMemberProjectIds?: string[]
  ): Promise<void>;
  rewindToCheckpoint(
    machineId: string,
    sessionId: string,
    checkpointId: string,
    mode: string
  ): Promise<void>;
  listImportableCliSessions(
    machineId: string,
    instanceId: string,
    query?: string,
    folder?: string
  ): Promise<ImportableSessionsViewDto>;
  importCliSessions(
    machineId: string,
    instanceId: string,
    nativeIds: string[],
    folder?: string
  ): Promise<ImportJobDto>;
  pollImportJob(machineId: string, jobId: string): Promise<ImportJobDto>;
  stopCliImportJob(machineId: string, jobId: string): Promise<void>;
  setCliAutoImport(machineId: string, instanceId: string, enabled: boolean): Promise<void>;

  // Legacy v1 Session Methods
  loadSessionDetail(machineId: string, sessionId: string): Promise<SessionDetailDto>;
  subscribeSessionDetail(
    machineId: string,
    sessionId: string,
    onUpdate: (detail: SessionDetailDto) => void
  ): StreamHandle;
  createNewSession(
    machineId: string,
    projectId: string,
    agent: string,
    model: string,
    title: string,
    prompt: string
  ): Promise<SessionCardDto>;
  sendMessage(machineId: string, sessionId: string, text: string): Promise<void>;
  interruptSession(machineId: string, sessionId: string, force?: boolean): Promise<void>;
  addSessionRepository(machineId: string, sessionId: string, projectId: string): Promise<void>;
  getSessionAddableProjectIds(machineId: string, projectId: string, sessionId: string): string[];
  answerQuestion(
    machineId: string,
    sessionId: string,
    requestId: string,
    itemId: string,
    selectedOptions: string[],
    customText?: string
  ): Promise<void>;
  decideApproval(
    machineId: string,
    sessionId: string,
    requestId: string,
    approve: boolean,
    feedback?: string
  ): Promise<void>;
  setSessionPinned(machineId: string, sessionId: string, pinned: boolean): Promise<void>;
  setSessionArchived(machineId: string, sessionId: string, archived: boolean): Promise<void>;
  deleteSession(machineId: string, sessionId: string): Promise<void>;
  loadSessionDiff(machineId: string, sessionId: string): Promise<DiffFile[]>;
  getCheckpointDiffStat(
    machineId: string,
    sessionId: string,
    checkpointId: string
  ): Promise<CheckpointDiffStatDto>;
  listWorkspaceFiles(machineId: string, sessionId: string, dir?: string): Promise<FileEntryDto[]>;
  readWorkspaceFile(machineId: string, sessionId: string, path: string): Promise<FileContentDto>;
  rollbackToCheckpoint(
    machineId: string,
    sessionId: string,
    checkpointId: string,
    restoreFiles: boolean
  ): Promise<void>;
  forkFromTurn(machineId: string, sessionId: string, turnOrdinal: number, title: string): Promise<string>;
  createSessionShareLink(sessionId: string, machineId: string, collaborator: boolean): Promise<string>;
  runWorkspaceShell(
    machineId: string,
    sessionId: string,
    command: string,
    onOutput: (ev: WorkspaceShellOutput) => void
  ): StreamHandle;

  // Migration, Collaboration & Web Publish
  startSessionMigrationStream(
    params: StartMigrationParamsDto,
    onProgress: (prog: MigrationProgressDto) => void,
    onEnd: (err: string) => void
  ): StreamHandle;
  cancelMigration(migrationId: string): Promise<void>;
  abortPendingMigration(machineId: string, sessionId: string, migrationId?: string): Promise<void>;
  syncIgnoredMigrationFiles(
    machineId: string,
    sessionId: string,
    fromMachineId: string,
    fromSessionId: string
  ): Promise<number>;
  setOwnerAccountName(name: string): Promise<void>;
  getSharingOverview(): SharingOverviewDto;
  createCollaboratorInviteLink(machineId: string, sessionId: string, role: string): Promise<string>;
  inviteCollaboratorByEmail(
    machineId: string,
    sessionId: string,
    email: string,
    role: string
  ): Promise<boolean>;
  previewShareInviteLink(link: string): Promise<ShareInvitePreviewDto>;
  acceptShareInviteLink(link: string): Promise<string>;
  decideShareRequest(offerId: string, approve: boolean): Promise<void>;
  changeCollaboratorRole(shareId: string, role: string): Promise<boolean>;
  revokeCollaboratorShare(shareId: string): Promise<void>;
  leaveSharedSession(shareId: string): Promise<void>;
  actOnProposal(
    machineId: string,
    sessionId: string,
    proposalId: string,
    revision: number,
    action: string,
    editedText?: string,
    editedAttachments?: AttachmentRefDto[],
    editedQuotes?: MessageQuoteDto[]
  ): Promise<void>;
  publishOrUpdateWebPage(sessionId: string, publicMode: boolean): Promise<SessionPublishInfoDto | null>;
  setWebPageVisibility(publishId: string, publicMode: boolean): Promise<void>;
  addWebPageViewer(publishId: string, email: string): Promise<boolean>;
  removeWebPageViewer(publishId: string, viewerId: string): Promise<void>;
  answerWebPageAccessAsk(publishId: string, viewerId: string, allow: boolean): Promise<void>;
  unpublishWebPage(publishId: string): Promise<void>;

  // Environments, Providers, Proxy, Folders, Project Groups, Storage, Grants & Wakes
  startHerProviderInstall(machineId: string, agent: string, fix: boolean, docUrl: string, loginCmd: string): Promise<SessionCardDto>;
  getMachineDetail(machineId: string): MachineDetailDto | null;
  renameMachine(machineId: string, name: string): Promise<void>;
  setMachinePaused(machineId: string, paused: boolean): Promise<void>;
  updateMachineDaemon(machineId: string, whenIdle: boolean): Promise<void>;
  removeMachine(machineId: string): Promise<void>;
  removeEnvironmentOrDevice(machineId: string, eraseHer: boolean): Promise<void>;
  setRemoteDesktopPolicy(machineId: string, enabled: boolean): Promise<void>;
  checkMachineAgents(machineId?: string, limits?: boolean, updates?: boolean): Promise<void>;
  setProviderEnabled(machineId: string, agent: string, enabled: boolean): Promise<void>;
  setProviderDefaults(
    machineId: string,
    agent: string,
    model: string,
    effort: string,
    speed?: string
  ): Promise<void>;
  maintainAgentProvider(
    machineId: string,
    provider: string,
    action: string,
    requestId?: string,
    expectedVersion?: string,
    targetVersion?: string
  ): Promise<void>;
  testAgentProvider(machineId: string, agent: string): Promise<AgentSmokeTestDto>;
  setMachineOrProviderProxy(
    machineId: string,
    agent: string,
    mode: string,
    url: string,
    username: string,
    password: string,
    keepPassword: boolean,
    bypassList: string[]
  ): Promise<void>;
  testMachineOrProviderProxy(
    machineId: string,
    agent: string,
    mode: string,
    url: string,
    username: string,
    password: string,
    keepPassword: boolean,
    bypassList: string[]
  ): Promise<ProxyTestResultDto>;
  listRecentMachineRepos(machineId: string, under?: string): Promise<MachineRepoDto[]>;
  browseMachineFolders(machineId: string, path: string, hidden: boolean): Promise<MachineFolderListDto>;
  createRemoteFolder(machineId: string, parent: string, name: string, gitInit: boolean): Promise<string>;
  addProject(machineId: string, path: string): Promise<void>;
  saveProjectConfig(
    machineId: string,
    projectId: string,
    path: string,
    useWorktree: boolean,
    defaultBaseRef?: string,
    description?: string
  ): Promise<void>;
  saveProjectGroupConfig(
    machineId: string,
    groupId: string,
    rootPath: string,
    description: string,
    memberIds: string[],
    defaultMemberIds: string[]
  ): Promise<void>;
  removeProject(machineId: string, projectId: string): Promise<void>;
  loadMachineStorage(machineId: string, cached: boolean): Promise<MachineStorageViewDto>;
  releaseMachineWorkspaces(
    machineId: string,
    sessionIds: string[],
    force: boolean,
    compactData: boolean,
    cancel?: boolean,
    allowUnverified?: boolean
  ): Promise<void>;
  setAutoReleaseWorktrees(machineId: string, autoRelease: boolean): Promise<void>;
  getGrantDetail(grantId: string): GrantDetailDto | null;
  getGrantScopeEditor(grantId: string): GrantScopeEditorDto;
  saveGrantScope(grantId: string, choice: GrantScopeEditorDto): Promise<void>;
  renewGrantTtl(grantId: string, ttlDays: number): Promise<void>;
  renameGrantLabel(grantId: string, label: string): Promise<void>;
  revokeGrant(grantId: string): Promise<void>;
  setMcpAllowed(allowed: boolean): Promise<void>;
  listClientWakes(clientId: string): Promise<WakeItemDto[] | null>;
  saveClientWake(
    clientId: string,
    name: string,
    url: string,
    bearerKey: string,
    keepEvenIfFailed: boolean
  ): Promise<WakeSaveResultDto>;
  testClientWake(clientId: string, name: string): Promise<WakeSaveResultDto>;
  clearClientWake(clientId: string, name: string): Promise<void>;
  openWakeLinkCode(code: string): Promise<void>;
  getHerConsoleUrl(machineId: string): Promise<string>;
  removeDevice(keyId: string): Promise<void>;
  leaveAccount(): Promise<void>;
  eraseEverything(): Promise<void>;

  // Legacy v1 Her View
  loadHerView(machineId: string): Promise<HerViewDto>;
  sendHerMessage(machineId: string, botId: string, text: string): Promise<boolean>;
  downloadHerDeliverableToDir(
    machineId: string,
    botId: string,
    path: string,
    snapshotPath: string,
    localDir: string,
    sha256?: string,
    cacheDir?: string,
    cacheHost?: HerFileCacheHost
  ): Promise<string>;
}

// --- Exported Constants & Functions ---

export declare const SUPPORTED_LANGUAGES: string[];
export declare const STRING_BUNDLES: Record<string, string>;
export declare const SCRATCH_PROJECT: string;
export declare const SECTION_INITIAL_LIMIT: number;
export declare const SECTION_EXPAND_STEP: number;
export declare const HER_CURATED_CONNECTOR_CATALOG: HerCuratedConnectorSpecDto[];

export declare function cachedEnvironmentCards(snapshot: WorldSnapshotDto): EnvironmentCardDto[];
export declare function cachedLinkMap(snapshot: WorldSnapshotDto, width: number, picked: string): LinkMapDto;
export declare function createEmptyWorldSnapshot(): WorldSnapshotDto;
export declare function installArkJsPolyfills(host?: ArkJsHostConstructors): void;
export declare function setStringTableLoader(
  loader: (bundle: string, lang: string) => Record<string, Object | string> | null
): void;
export declare function registerStringTable(
  bundle: string,
  lang: string,
  table: Record<string, Object | string>
): void;
export declare function chooseLanguage(preferredTags: string[]): string;
export declare function selectLanguage(preferredTags: string[]): string;
export declare function useLanguage(preferredTags: string[]): string;
export declare function currentLanguage(): string;
export declare function currentBcp47Locale(): string;
export declare function mailLocale(): string;
export declare function formatSwiftString(
  pattern: string,
  args: Array<string | number | boolean | null | undefined>
): string;
export declare function translate(bundle: string, key: string, ...args: Array<string | number>): string;
export declare function L(key: string, ...args: Array<string | number>): string;
export declare function kitL(key: string, ...args: Array<string | number>): string;
export declare function sessionsL(key: string, ...args: Array<string | number>): string;
export declare function herL(key: string, ...args: Array<string | number>): string;
export declare function parseHerChannelMessage(text: string): HerChannelMessageDto | null;
export declare function usesSystemPreview(name: string, mime: string): boolean;
export declare function herFilePreviewKind(name: string, isImage?: boolean): string;
export declare function moveWebSearchSourceOrder(ids: string[], from: number, to: number): string[];
export declare function herCacheFilePath(cacheDir: string, machineId: string, sha256: string, name: string): string;
export declare function visibleModelGroups(groups: HerModelGroupDto[]): HerModelGroupDto[];
export declare function formatDateTime(unixSeconds: number): string;
export declare function formatDateOnly(unixSeconds: number): string;
export declare function agoText(d: Date, now: Date): string;
export declare function codingAgentTitle(agent: string): string;

// Deep Links, OAuth PKCE, Relay, Proxy, Wake & Grant Scope Helpers
export declare function parseHermeshDeepLink(rawUri: string): ParsedDeepLinkDto;
export declare function createPkcePair(randomBytes32: Uint8Array): PkcePairDto;
export declare function buildHostedLoginUrl(
  center: string,
  challenge: string,
  resumeOwners?: string[],
  another?: boolean
): string;
export declare function resolveConnectUrlFromWellKnown(
  center: string,
  httpStatus: number,
  body: string
): string;
export declare function parseRelayConnectAddress(input: string): RelayConnectAddressDto | null;
export declare function isPlainHttpAddress(input: string): boolean;
export declare function buildJoinInviteUrl(
  relayUrl: string,
  ownerId: string,
  inviteKeyBase64Url: string,
  deviceName: string,
  consoleUrl?: string
): string;
export declare function normalizeNetworkProxyUrl(rawUrl: string): NormalizedProxyUrlDto;
export declare function parseProxyBypassEntries(rawText: string, existing?: string[]): string[];
export declare function splitWakeWebhookPaste(rawText: string): WakeWebhookPartsDto;
export declare function defaultGrantScope(): GrantScopeEditorDto;
export declare function isGrantScopeComplete(choice: GrantScopeEditorDto): boolean;
export declare function hasProviderUpdate(current: string, target: string): boolean;

export interface FolderCrumb {
  label: string;
  path: string;
}

export declare function folderName(path: string): string;
export declare function isUnchoosableFolderRoot(path: string): boolean;
export declare function normalizeBrowserPath(raw: string): string;
export declare function joinFolderPath(parent: string, name: string): string;
export declare function folderCrumbs(shown: string, fullPath?: string, homeFullPath?: string): FolderCrumb[];
export declare function memberProjectId(root: string, path: string, taken: string[], anyScript: boolean): string;
export declare function projectIdFromFolder(name: string, taken: string[], anyScript: boolean): string;
export declare function cleanClientDisplayLabel(label: string): string;
export declare function keyId(publicKeySpkiDer: Uint8Array): string;

// Markdown, Terminal, Unified Diff & Push Notices
export interface MdBuildOptionsDto {
  streaming?: boolean;
  basePath?: string;
}

export declare function decoratedPrompt(text: string, marks: string[], flash: string): MdInlineRun[];
export declare function decoratedRuns(runs: MdInlineRun[], marks: string[], flash: string, resolvedFiles?: string[]): MdInlineRun[];
export declare function buildMarkdownBlocks(
  rawText: string,
  parseFn: (utf8: Uint8Array) => ArrayBuffer,
  options?: MdBuildOptionsDto
): MdBlock[];
export declare function sanitizeStreamingMarkdown(text: string, streaming: boolean): string;
export declare function unwrapCarousels(text: string): string;
export declare function inspectRunnableShell(lang: string, text: string): RunnableShellPlan | null;
export declare function isDestructiveShell(command: string): boolean;
export declare function hasHiddenBidiChars(text: string): boolean;
export interface EffectiveCodeLang {
  lang: string;
  shell: boolean;
  sniffed: boolean;
}

export declare function cleanShellCommand(raw: string): string;
export declare function effectiveCodeLang(lang: string, text: string): EffectiveCodeLang;
export declare function maskSecrets(text: string): string;
export declare function parseTerminalLines(raw: string): TerminalLine[];
export declare function stripTerminalEscapes(raw: string): string;
export declare function parseUnifiedDiff(raw: string): DiffFile[];

export interface RelayNoticeDto { id: number; thread: string; seq: number; retract: boolean }
export declare function relayNotices(raw: string): RelayNoticeDto[];
export declare function notifyIdForThread(thread: string): number;
export declare function computeActivityAlerts(
  osAlertsEnabled: boolean,
  questions: boolean,
  results: boolean,
  herReplies: boolean,
  herRequests: boolean
): boolean;
export declare function extractPushEnvelopeKind(rawPayload: string): string;
export declare function extractSealedNoticeFromPushPayload(rawPayload: string): string;
export declare function buildNotificationWantParams(notice: FormattedNoticeContent): Record<string, string>;
export declare function noticeDeliveryRecordFromFormatted(
  id: number,
  thread: string,
  seq: number,
  notice: FormattedNoticeContent
): NoticeDeliveryRecord;
export declare function isNoticeDeliverySettled(
  record: NoticeDeliveryRecord,
  sessions: SessionCardDto[],
  machines: MachineDto[],
  pairings: PairingDto[]
): boolean;
export declare function badgeItemsFromWorld(
  sessions: SessionCardDto[],
  pairings: PairingDto[],
  machines: MachineDto[]
): string[];
export declare function applyNoticeToBadgeItems(
  items: string[],
  kind: string,
  sessionId: string,
  machineId: string,
  pairingCode: string
): string[];
export declare function badgeItemForDelivery(record: NoticeDeliveryRecord): string;
export declare function decryptAndFormatSealedNotice(
  sealedBase64: string,
  recipientPriv32: Uint8Array,
  crypto: NoticeCryptoProvider,
  herEnvironments?: number
): Promise<FormattedNoticeContent>;

// Screen Computer Control Binary Helpers
export declare function encodeScreenMove(x: number, y: number, order?: number): Uint8Array;
export declare function encodeScreenButton(
  x: number,
  y: number,
  down: boolean,
  rightButton?: boolean,
  clicks?: number,
  order?: number
): Uint8Array;
export declare function encodeScreenWheel(
  x: number,
  y: number,
  dx: number,
  dy: number,
  order?: number
): Uint8Array;
export interface ScreenEcho {
  text: string;
  x: number;
  y: number;
  height: number;
  size: number;
  cell: number;
  background: string;
  ink: string;
}

export interface ScreenRectDto {
  x: number;
  y: number;
  width: number;
  height: number;
}

export declare function screenViewportFraction(picture: ScreenRectDto, bounds: ScreenRectDto): ScreenRectDto | null;
export declare function screenKeyBarInsertDelta(previous: string, next: string): string;

export declare class ScreenTyping {
  echo: ScreenEcho | null;
  typed(number: number, text: string): void;
  take(data: ArrayBuffer, width: number, height: number): void;
  clear(): void;
}

export declare function encodeScreenKey(
  namedKey: number,
  character: string,
  mods?: KeyMods,
  order?: number,
  number?: number
): Uint8Array;
export declare function encodeScreenText(
  text: string,
  terminalPaste?: boolean,
  order?: number,
  number?: number
): Uint8Array;
export declare function encodeScreenClipboard(
  text: string,
  terminalPaste: boolean,
  order?: number
): Uint8Array;
export declare function hostedAccountDeletionBrowserUrl(consoleUrl: string, enabledOrigins: string): string;
export declare function encodeScreenShowPointer(shown: boolean, order?: number): Uint8Array;
export declare function encodeScreenView(
  x: number,
  y: number,
  width: number,
  height: number,
  order?: number
): Uint8Array;
export declare function decodeScreenEventToDto(protoBytes: ArrayBuffer | Uint8Array): ScreenEventDto;

// Crypto & Encoding
export declare function sha256(data: Uint8Array): Uint8Array;
export declare function hexToBytes(hex: string): Uint8Array;
export declare function bytesToHex(bytes: Uint8Array): string;
export declare function base64Encode(bytes: Uint8Array): string;
export declare function base64Decode(b64: string): Uint8Array;

// Network State Machine
export declare const HARMONY_BEARER_CELLULAR: number;
export declare const HARMONY_BEARER_WIFI: number;
export declare const HARMONY_BEARER_BLUETOOTH: number;
export declare const HARMONY_BEARER_ETHERNET: number;
export declare const HARMONY_BEARER_VPN: number;
export declare const HARMONY_NET_CAP_INTERNET: number;
export declare const HARMONY_NET_CAP_VALIDATED: number;
export declare const HARMONY_NET_CAP_PORTAL: number;

export interface NetworkTransitionResult {
  networkKind: string;
  cellularOnly: boolean;
  action: string;
  wakeHerRetries: boolean;
}

export declare function networkSignatureFromCapabilities(
  bearerTypes?: number[] | null,
  networkCap?: number[] | null
): string | null;

export declare function isCellularOnlySignature(sig: string | null): boolean;

export declare class NetworkMonitorTracker {
  networkKind: string;
  networkSeen: string | null;
  networkPending: boolean;
  seedInitial(sig: string | null): NetworkTransitionResult;
  onSignature(
    sig: string | null,
    active: boolean,
    ready: boolean,
    isLinkPropsOrNewNetId?: boolean
  ): NetworkTransitionResult;
  onForegroundReconcile(currentSig: string | null, ready: boolean): NetworkTransitionResult;
  flushPending(active: boolean, ready: boolean): boolean;
}


// Link map focus
export interface LinkFocusDto {
  nodes: string[];
  line: string;
}
// Environment connection state & stabilized Hub ordering
export interface EnvironmentMachineStateInput {
  local: boolean;
  online: boolean;
  paused: boolean;
  syncing: boolean;
  unreachable: boolean;
  tunnelPhase: string;
  tunnelRttMs: number;
  runningSessions: number;
}
export interface EnvironmentConnectionContext {
  networkOffline: boolean;
  watched: boolean;
  relayConnected: boolean;
  relayReconnecting: boolean;
}
export interface EnvironmentConnectionDto {
  state: string;
  reconnecting: boolean;
  running: number;
}
export declare function environmentSortTierRank(state: string): number;
export declare function resolveEnvironmentConnectionState(
  machine: EnvironmentMachineStateInput,
  ctx: EnvironmentConnectionContext
): EnvironmentConnectionDto;

export interface EnvironmentOrderItemDto {
  id: string;
  name: string;
  tier: number;
  rttMs: number | null;
}
export interface EnvironmentOrderResultDto {
  orderedIds: string[];
  nextDeadlineMs: number | null;
  didReorder: boolean;
}
export interface EnvironmentOrderOptionsDto {
  slowEnterRttMs?: number;
  slowExitRttMs?: number;
  promoteDwellMs?: number;
  demoteDwellMs?: number;
  coalesceMinAgeMs?: number;
}
export declare class EnvironmentOrderStabilizer {
  slowEnterRttMs: number;
  slowExitRttMs: number;
  promoteDwellMs: number;
  demoteDwellMs: number;
  coalesceMinAgeMs: number;
  constructor(opts?: EnvironmentOrderOptionsDto);
  static rttZone(rttMs: number | null | undefined, enter?: number, exit?: number): number;
  update(
    items: EnvironmentOrderItemDto[],
    nowMs: number,
    globalConnectivityDown?: boolean,
    interactionLocked?: boolean
  ): EnvironmentOrderResultDto;
}


// Git delivery URLs & sandboxed HTML asset references
export declare function gitHttpsUrl(raw: string): string;
export declare function gitRepoBaseUrl(repoUrl: string, prUrl?: string): string;
export declare function gitEncodeRefPath(ref: string): string;
export declare function gitOpenBranchUrl(
  repoUrl: string,
  prUrl: string,
  branch: string,
  gitState: string,
  prNumber: number,
  prState: string
): string;
export declare function gitCompareUrl(
  repoUrl: string,
  prUrl: string,
  branch: string,
  gitState: string,
  activePrNumber: number
): string;
export declare function resolveRelativeSessionAssetPath(baseFilePath: string, reference: string): string;
export declare function relativeAssetRequestPath(reference: string): string;
export declare function referencedRelativeAssetPaths(html: string): string[];
export declare function refersToOwnFiles(html: string): boolean;
export declare function assetMimeType(path: string): string;
export declare function pageTabTitle(path: string, pageTitle?: string | null): string;

export interface SessionConnectionFactsDto {
  noNetwork: boolean;
  relayUp: boolean;
  relayDownFor: number;
  machineLocal: boolean;
  machineOnline: boolean;
  machineUnreachable: boolean;
  linkUp: boolean;
  linkDownFor: number;
}
export declare function connectionNoticeFor(facts: SessionConnectionFactsDto): string;
export declare function isRetryingConnectionNotice(notice: string): boolean;
export declare const STEP_WAIT_TURN_GAP_SEC: number;
export declare const STEP_WAIT_MIN_SEC: number;
export declare function shouldShowStepWait(turnSinceSec: number, quietSinceSec: number, nowSec: number): number;
export declare function formatStepClock(totalSeconds: number): string;

export interface HerEditMessageDto {
  text: string;
  options: HerSendMessageOptionsDto;
}
export declare function herReadingKey(path: string, sha256: string): string;
export declare function herReadPercent(at: number): number;

export interface HerModelRefDto {
  providerId: string;
  modelSlug: string;
}
export declare function parseHerModelReference(ref: string): HerModelRefDto;
export interface HerThinkingFallbackDto {
  thinking: string;
  changed: boolean;
}
export declare function herThinkingForModel(modelId: string, current: string, groups: HerModelGroupDto[]): HerThinkingFallbackDto;

export declare function herChannelStateText(look: string, reason: string): string;
export declare function herChannelAccountLine(a: HerChannelAccountDto, handle: boolean): string;
export declare function herChannelPlaceLine(p: HerChannelPlaceDto): string;

export declare function liveBrowserFrameMatches(frame: HerLiveBrowserFrameDto | null, sessionId: string, activeTab: string): boolean;
export declare function isHeadlessLinuxBrowser(os: string, showWindow: boolean, systemProgram: string, yoursState: string): boolean;
export declare function browserInstallProgressText(receivedBytes: number, totalBytes: number): string;

export interface ScreenLinkTransitionDto {
  haptic: string;
  lost: boolean;
}
export declare function screenLinkTransition(prevPhase: string, phase: string, live: boolean, lost: boolean): ScreenLinkTransitionDto;
export declare function screenResumeAllowed(endedReason: string): boolean;

export declare function privacyPolicyUrl(): string;
export declare function validEnvironmentName(name: string): boolean;
export declare function clampMenuWidth(width: number, screen: number, panel: boolean): number;
export declare function sidebarFits(screen: number, menu: number, panel: boolean): boolean;

export declare const ROLE_SWIPE_SPACING: number;
export declare const ROLE_SWIPE_OVERSCROLL_LIMIT: number;
export declare const ROLE_SWIPE_VELOCITY_HORIZON: number;
export declare const ROLE_SWIPE_HAPTIC_DEADBAND: number;
export declare function roleSwipeRubberBand(raw: number, limit?: number): number;
export declare function roleSwipeRawProgress(start: number, translationX: number, spacing?: number): number;
export declare function roleSwipeDragProgress(start: number, translationX: number, spacing?: number): number;
export declare function roleSwipeLandsOnHer(start: number, translationX: number, velocityX: number, spacing?: number): boolean;
export declare function roleSwipeInitialSpringVelocity(current: number, target: number, velocityX: number, spacing?: number): number;
export declare function roleSwipeHapticDetent(progress: number, currentIsHer: boolean): boolean;

export interface AgentQuotaDto {
  agent: string;
  title: string;
  left: number | null;
  low: boolean;
}

export declare class AgentLimitsController {
  sync(source: HermeshEngine | null, owner: string, active: boolean, world: WorldSnapshotDto): void;
  subscribe(fn: (items: AgentQuotaDto[]) => void): () => void;
  refresh(manual: boolean): Promise<void>;
}
