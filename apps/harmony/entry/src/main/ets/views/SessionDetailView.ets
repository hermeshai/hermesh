import { AgentQuotaStrip, QUOTA_LIST_INSET } from './AgentQuotaStrip';
import { ImageLightbox, LightboxItem } from '../render/ImageLightbox';
import { ArchiveConfirmModal, gitMarkGlyphState } from './SessionActions';
// Full Rich SessionDetailView, File/Folder/Attachment Route Viewers, Persistent Drafts & Quoting,
// Inline Expandable Tool Timeline with ANSI SGR & Unified Diff Rendering,
// BackgroundTasksSheet, QueuedStreamBar, Collaborator Proposals, and Multi-Step Runtime Requests.

import { hilog } from '@kit.PerformanceAnalysisKit';
import { KeyboardAvoidMode, LengthMetrics, SymbolGlyphModifier, uiMaterial } from '@kit.ArkUI';
import { util } from '@kit.ArkTS';
import { webview } from '@kit.ArkWeb';
import { image } from '@kit.ImageKit';
import {
  AgentLogoView,
  copyTextToClipboard,
  EnvironmentBadgeView,
  hermeshImmersiveMaterial,
  HermeshMarkView,
  HermeshPalette,
  hermeshPointLightEffect,
  HermeshSegmentControl,
  HermeshSymbol,
  LIGHT_PALETTE,
  MovingMarkView,
  NativeConfirmDialogHost,
  resolveSystemSymbol,
  SessionFileIconView,
  SharedGitDeliveryGlyphView,
  triggerHaptic,
} from '../design/Theme';
import {
  ArchiveCheckResultDto,
  archiveKeptToastText,
  archiveToastText,
  AttachmentRefDto,
  BackgroundTaskDto,
  CheckpointDiffStatDto,
  base64Decode,
  buildSidePanelTab,
  closeSidePanelTab,
  codingAgentTitle,
  combineQueuedRunsPayload,
  ComposerCatalogDto,
  ComposerModelDto,
  ComposerProviderDto,
  ComposerReasoningChoiceDto,
  DeliverableItemDto,
  DiffFile,
  DiffHunk,
  DiffLine,
  FailedWorkspaceSwitchDto,
  FileEntryDto,
  HermeshEngine,
  connectionNoticeFor,
  formatStepClock,
  isRetryingConnectionNotice,
  shouldShowStepWait,
  SessionConnectionFactsDto,
  SessionGitMemberDto,
  MachineDto,
  agoText,
  assetMimeType,
  gitCompareUrl,
  gitOpenBranchUrl,
  pageTabTitle,
  referencedRelativeAssetPaths,
  refersToOwnFiles,
  relativeAssetRequestPath,
  resolveRelativeSessionAssetPath,
  kitL,
  L,
  maskSecrets,
  MessageProposalDto,
  MessageQuoteDto,
  parseUnifiedDiff,
  PlanReviewDetailDto,
  QuestionStepAnswerInputDto,
  QueuedRunDto,
  RichPendingRequestDto,
  RichQuestionOptionDto,
  RichQuestionStepDto,
  preserveHistory,
  decoratedPrompt,
  MdInlineRun,
  RichSessionDetailDto,
  RichSessionFailureBannerDto,
  RichTranscriptStepDto,
  SCRATCH_PROJECT,
  SecretInputDetailDto,
  SideModelDto,
  SessionFileDetailDto,
  usesSystemPreview,
  SessionFolderEntryDto,
  SessionFolderViewDto,
  sessionsL,
  SessionTreeRowDto,
  SessionPullRequestDto,
  SessionViewerPresenceDto,
  SettledQuestionChoiceDto,
  SettledQuestionRowDto,
  StartRichSessionParamsDto,
  sideCommand,
  sideAnswerQuote,
  SideChatInfoDto,
  SidePanelTabDto,
  openSidePanelTab,
  StreamHandle,
  stripTerminalEscapes,
  IndexedTodoStep,
  TodoSpineWindow,
  ToolApprovalDetailDto,
  ToolCallDetailDto,
  TransientRetryDto,
  WorkspaceDetailItemDto,
} from '../gen/hermesh_sdk';
import {
  AppRouteEntry,
  AppStore,
  ComposerDraftDto,
  createRouteEntry,
  createSheetEntry,
  PickedLocalFileDto,
  SessionMigrationJobState,
} from '../model/AppModel';
import { GripHoldManager } from '../model/GripHoldManager';
import { SideChatPanel } from './SideChatPanel';
import { SessionChangesSheetView } from './SessionMigrationAndShareSheets';
import { applyAlphaToHex, AnsiTerminalTextView, BlockRun } from '../render/InlineTerminalDrawer';
import { CollapsibleBubbleText } from '../render/CollapsibleBubbleText';
import { MarkdownView } from '../render/MarkdownView';
import { HighlightedCode, HighlightToken, RenderBridgeManager } from '../render/RenderEngines';

interface TodoSpineRow extends IndexedTodoStep {
  active: boolean;
  total: number;
}

interface NumberedCodeLine {
  lineNo: number;
  text: string;
  highlighted: boolean;
  tokens: Array<HighlightToken>;
}

interface SideTreeRow {
  path: string;
  name: string;
  isDir: boolean;
  sizeBytes: number;
  depth: number;
  expanded: boolean;
  loading: boolean;
}

interface RuntimeModeSpec {
  id: string;
  labelKey: string;
  hintKey: string;
}

interface RememberedComposerChoice {
  providerId?: string;
  modelSlug?: string;
  reasoningEffort?: string;
  runtimeMode?: string;
}

interface PendingCrossProviderSwitch {
  providerId: string;
  modelSlug: string;
  effort: string;
  fromName: string;
  toName: string;
}

interface GitQuickActionSpec {
  id: string;
  titleKey: string;
  askKey: string;
}

const SESSION_MENU_WIDTH: number = 236;
const SESSION_MENU_ROW: number = 38;
const SESSION_MENU_SUBTITLE_ROW: number = 50;
const SESSION_MENU_GAP: number = 7;
const SESSION_MENU_INSET: number = 8;

const RUNTIME_MODES: Array<RuntimeModeSpec> = [
  {
    id: 'supervised',
    labelKey: 'Supervised',
    hintKey: 'Asks before each file change, command or outside tool',
  },
  {
    id: 'auto_edits',
    labelKey: 'Auto-Accept Edits',
    hintKey: 'Changes files in the project; asks before commands and sensitive files',
  },
  {
    id: 'auto',
    labelKey: 'Smart Auto',
    hintKey: 'Changes files and runs routine builds and tests; asks before risky steps',
  },
  {
    id: 'full_access',
    labelKey: 'Full Access',
    hintKey: 'Does anything, within the machine’s limit',
  },
];

const AVATAR_COLORS: Array<string> = [
  '#2563EB',
  '#4F46E5',
  '#7C3AED',
  '#DB2777',
  '#D97706',
  '#0891B2',
  '#16A34A',
  '#854D0E',
];

function formatByteCount(bytes: number): string {
  const safe = Math.max(0, Math.round(bytes));
  if (safe < 1024) {
    return `${safe} B`;
  }
  if (safe < 1024 * 1024) {
    return `${(safe / 1024).toFixed(1)} KB`;
  }
  if (safe < 1024 * 1024 * 1024) {
    return `${(safe / (1024 * 1024)).toFixed(1)} MB`;
  }
  return `${(safe / (1024 * 1024 * 1024)).toFixed(2)} GB`;
}

function fileBaseNameOf(path: string): string {
  const clean = path.replace(/[\\/]+$/, '');
  const parts = clean.split(/[\\/]/);
  const last = parts.length > 0 ? parts[parts.length - 1] : '';
  return last.length > 0 ? last : path;
}

function fileDirOf(path: string): string {
  const idx = path.lastIndexOf('/');
  return idx > 0 ? path.slice(0, idx) : '';
}

function fileExtLang(path: string): string {
  const base = fileBaseNameOf(path);
  const dot = base.lastIndexOf('.');
  if (dot > 0 && dot + 1 < base.length) {
    return base.slice(dot + 1).toLowerCase();
  }
  return base.toLowerCase();
}

function fileNameStemPart(name: string): string {
  const base = fileBaseNameOf(name);
  const dot = base.lastIndexOf('.');
  if (dot > 0 && dot < base.length - 1) {
    return base.slice(0, dot);
  }
  return base;
}

function fileNameExtPart(name: string): string {
  const base = fileBaseNameOf(name);
  const dot = base.lastIndexOf('.');
  if (dot > 0 && dot < base.length - 1) {
    return base.slice(dot);
  }
  return '';
}

function deliverableWellBgHex(kind: string, isDark: boolean): string {
  if (kind === 'html') {
    return isDark ? '#24F78C45' : '#1CD4590F';
  }
  if (kind === 'md') {
    return isDark ? '#2478B8FF' : '#1C2E69C4';
  }
  if (kind === 'pdf') {
    return isDark ? '#24F06B73' : '#1CCF333D';
  }
  return isDark ? '#24B58AF2' : '#1C7D45C4';
}

function isRasterImagePathOrMime(name: string, mime: string): boolean {
  const lowerMime = mime.toLowerCase();
  if (lowerMime.startsWith('image/') && !lowerMime.includes('svg')) {
    return true;
  }
  const lower = name.toLowerCase();
  return (
    lower.endsWith('.png') ||
    lower.endsWith('.jpg') ||
    lower.endsWith('.jpeg') ||
    lower.endsWith('.gif') ||
    lower.endsWith('.webp') ||
    lower.endsWith('.bmp')
  );
}

function isMarkdownPath(name: string): boolean {
  const lower = name.toLowerCase();
  return lower.endsWith('.md') || lower.endsWith('.markdown');
}

function isHtmlPathOrMime(name: string, mime: string): boolean {
  const lowerMime = mime.toLowerCase();
  if (lowerMime.includes('text/html') || lowerMime.includes('application/xhtml')) {
    return true;
  }
  const lower = name.toLowerCase();
  return lower.endsWith('.html') || lower.endsWith('.htm');
}

function isSvgPathOrMime(name: string, mime: string): boolean {
  const lowerMime = mime.toLowerCase();
  if (lowerMime.includes('image/svg')) {
    return true;
  }
  return name.toLowerCase().endsWith('.svg');
}

function runtimeModeRank(mode: string): number {
  const norm = mode.trim().toLowerCase();
  if (norm === 'supervised') return 0;
  if (norm === 'auto_edits') return 1;
  if (norm === 'auto') return 2;
  if (norm === 'full_access') return 3;
  return 2;
}

function isRuntimeModeWithinCeiling(mode: string, maxMode: string): boolean {
  const cleanMax = maxMode.trim().toLowerCase();
  if (cleanMax.length === 0 || cleanMax === 'unspecified') {
    return true;
  }
  return runtimeModeRank(mode) <= runtimeModeRank(cleanMax);
}

function clampRuntimeModeToCeiling(mode: string, maxMode: string): string {
  const clean = mode.trim().toLowerCase();
  const base =
    clean === 'supervised' || clean === 'auto_edits' || clean === 'auto' || clean === 'full_access'
      ? clean
      : 'auto';
  if (isRuntimeModeWithinCeiling(base, maxMode)) {
    return base;
  }
  const cleanMax = maxMode.trim().toLowerCase();
  if (
    cleanMax === 'supervised' ||
    cleanMax === 'auto_edits' ||
    cleanMax === 'auto' ||
    cleanMax === 'full_access'
  ) {
    return cleanMax;
  }
  return 'auto';
}

function runtimeModeHint(mode: string): string {
  const norm = mode.trim().toLowerCase();
  if (norm === 'supervised') return L('Asks before each file change, command or outside tool');
  if (norm === 'auto_edits') return L('Changes files in the project; asks before commands and sensitive files');
  if (norm === 'full_access') return L('Does anything, within the machine’s limit');
  return L('Changes files and runs routine builds and tests; asks before risky steps');
}

function effortDisplayTitle(id: string, fallback: string = ''): string {
  const clean = id.trim().toLowerCase();
  if (clean === 'minimal') return L('Minimal');
  if (clean === 'low') return L('Low');
  if (clean === 'medium') return L('Medium');
  if (clean === 'high') return L('High');
  if (clean === 'xhigh') return L('Extra High');
  if (clean === 'max') return L('Max');
  return fallback.length > 0 ? fallback : id;
}

function formatElapsedDurationSec(totalSec: number): string {
  const safe = Math.max(0, Math.floor(totalSec));
  if (safe < 60) {
    return `${safe}s`;
  }
  const mins = Math.floor(safe / 60);
  const secs = safe % 60;
  if (mins < 60) {
    return secs > 0 ? `${mins}m ${secs}s` : `${mins}m`;
  }
  const hrs = Math.floor(mins / 60);
  const remMins = mins % 60;
  return remMins > 0 ? `${hrs}h ${remMins}m` : `${hrs}h`;
}

function buildSandboxedWebIntercept(
  event: OnInterceptRequestEvent | undefined,
  bodyText: string,
  isSvg: boolean,
  assets?: Map<string, ArrayBuffer>,
  mimes?: Map<string, string>
): WebResourceResponse | null {
  if (!event) {
    return null;
  }
  const reqUrl = event.request.getRequestUrl();
  if (reqUrl === 'https://sandbox.invalid/preview' || reqUrl === 'https://sandbox.invalid/preview/') {
    const resp = new WebResourceResponse();
    resp.setResponseData(bodyText);
    resp.setResponseEncoding('utf-8');
    resp.setResponseMimeType(isSvg ? 'image/svg+xml' : 'text/html');
    resp.setResponseCode(200);
    resp.setReasonMessage('OK');
    return resp;
  }
  if (assets !== undefined && reqUrl.startsWith('https://sandbox.invalid/')) {
    let rest = reqUrl.slice('https://sandbox.invalid'.length);
    const q = rest.indexOf('?');
    if (q >= 0) rest = rest.slice(0, q);
    const h = rest.indexOf('#');
    if (h >= 0) rest = rest.slice(0, h);
    const pathname = rest.startsWith('/') ? rest : `/${rest}`;
    const data = pathname.length > 0 ? assets.get(pathname) : undefined;
    if (data !== undefined) {
      const resp = new WebResourceResponse();
      resp.setResponseData(data);
      resp.setResponseMimeType(mimes?.get(pathname) ?? assetMimeType(pathname));
      resp.setResponseCode(200);
      resp.setReasonMessage('OK');
      return resp;
    }
  }
  const blocked = new WebResourceResponse();
  blocked.setResponseData('');
  blocked.setResponseEncoding('utf-8');
  blocked.setResponseMimeType('text/plain');
  blocked.setResponseCode(403);
  blocked.setReasonMessage('Blocked');
  return blocked;
}

function sandboxedWebTitle(event: OnTitleReceiveEvent | undefined): string {
  if (!event || event.isRealTitle === false) return '';
  const title = event.title.trim();
  if (title.length === 0) return '';
  if (/^(?:https?:\/\/)?sandbox\.invalid(?:[/:]|$)/i.test(title)) return '';
  return title;
}

function handleSandboxedWebLoadIntercept(event: OnLoadInterceptEvent | undefined): boolean {
  if (!event) return false;
  const reqUrl = event.data.getRequestUrl();
  if (
    reqUrl === 'https://sandbox.invalid' ||
    reqUrl.startsWith('https://sandbox.invalid/') ||
    reqUrl.startsWith('about:') ||
    reqUrl.startsWith('data:') ||
    reqUrl.startsWith('blob:')
  ) {
    return false;
  }
  if (
    event.data.isMainFrame() &&
    event.data.isRequestGesture() &&
    (reqUrl.startsWith('https://') || reqUrl.startsWith('http://'))
  ) {
    AppStore.instance.openExternalUrl(reqUrl);
  }
  return true;
}

function decodeUtf8Safe(bytes: Uint8Array): string | null {
  if (bytes.byteLength === 0) {
    return '';
  }
  const checkLen = Math.min(bytes.byteLength, 4096);
  for (let i = 0; i < checkLen; i++) {
    if (bytes[i] === 0) {
      return null;
    }
  }
  try {
    const dec = new util.TextDecoder('utf-8');
    return dec.decodeToString(bytes);
  } catch {
    return null;
  }
}

function avatarColorForSeed(seed: string): string {
  let sum = 0;
  for (let i = 0; i < seed.length; i++) {
    sum = (sum * 31 + seed.charCodeAt(i)) & 0xffff;
  }
  return AVATAR_COLORS[sum % AVATAR_COLORS.length];
}

function avatarInitialForName(name: string): string {
  const trimmed = name.trim();
  if (trimmed.length === 0) {
    return '?';
  }
  return trimmed.slice(0, 1).toUpperCase();
}

function runtimeModeTitle(mode: string): string {
  const norm = mode.trim().toLowerCase();
  if (norm === 'supervised') return L('Supervised');
  if (norm === 'auto_edits') return L('Auto-Accept Edits');
  if (norm === 'full_access') return L('Full Access');
  return L('Smart Auto');
}

function resolveSessionMachineId(propMachineId: string, sessionId: string): string {
  if (propMachineId.length > 0) {
    return propMachineId;
  }
  const sessions = AppStore.instance.world.sessions;
  for (let i = 0; i < sessions.length; i++) {
    if (sessions[i].sessionId === sessionId && sessions[i].machineId.length > 0) {
      return sessions[i].machineId;
    }
  }
  return AppStore.instance.selectedMachineId;
}

@Component
struct VectorChoiceIndicator {
  @Prop selected: boolean = false;
  @Prop multiSelect: boolean = false;
  @Prop accentHex: string = '#3D5BFF';
  @Prop borderHex: string = '#8E8E93';

  build() {
    if (this.multiSelect) {
      Checkbox()
        .select(this.selected)
        .shape(CheckBoxShape.ROUNDED_SQUARE)
        .selectedColor(this.accentHex)
        .unselectedColor(this.borderHex)
        .width(18)
        .height(18)
        .margin(0)
        .hitTestBehavior(HitTestMode.None)
    } else {
      Radio({ value: 'choice', group: '' })
        .checked(this.selected)
        .radioStyle({ checkedBackgroundColor: this.accentHex })
        .width(18)
        .height(18)
        .margin(0)
        .hitTestBehavior(HitTestMode.None)
    }
  }
}

@Component
struct UnifiedDiffFileCard {
  @Prop diffFile: DiffFile = {
    path: '',
    insertions: 0,
    deletions: 0,
    binary: false,
    hunks: [],
  };
  @Prop showHeader: boolean = true;
  @Prop palette: HermeshPalette = LIGHT_PALETTE;

  build() {
    Column({ space: 4 }) {
      if (this.showHeader && this.diffFile.path.length > 0) {
        Row({ space: 8 }) {
          SessionFileIconView({
            name: this.diffFile.path,
            isDir: false,
            sizeVp: 15,
            isDark: this.palette.isDark,
          })
          Text(this.diffFile.path)
            .fontFamily('monospace')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.ink)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          if (this.diffFile.insertions > 0) {
            Text(`+${this.diffFile.insertions}`)
              .fontFamily('monospace')
              .fontSize(11.5)
              .fontColor(this.palette.gitAdd)
          }
          if (this.diffFile.deletions > 0) {
            Text(`−${this.diffFile.deletions}`)
              .fontFamily('monospace')
              .fontSize(11.5)
              .fontColor(this.palette.gitDel)
          }
        }
        .width('100%')
        .padding({ left: 10, right: 10, top: 8, bottom: 6 })
        .border({ width: { bottom: 0.5 }, color: this.palette.borderSubtle })
      }

      if (this.diffFile.binary) {
        Text(L('A binary file'))
          .fontSize(12)
          .fontColor(this.palette.inkSecondary)
          .padding(10)
      } else {
        Scroll() {
          Column({ space: 1 }) {
            ForEach(
              this.diffFile.hunks,
              (hunk: DiffHunk, hIdx: number) => {
                Column({ space: 1 }) {
                  Text(hunk.header)
                    .fontFamily('monospace')
                    .fontSize(11)
                    .fontColor(this.palette.inkTertiary)
                    .padding({ left: 10, right: 10, top: 4, bottom: 3 })

                  ForEach(
                    hunk.lines,
                    (ln: DiffLine, lIdx: number) => {
                      Row({ space: 8 }) {
                        Text(
                          ln.new !== undefined
                            ? `${ln.new}`
                            : ln.old !== undefined
                              ? `${ln.old}`
                              : ''
                        )
                          .width(34)
                          .textAlign(TextAlign.End)
                          .fontFamily('monospace')
                          .fontSize(11)
                          .fontColor(this.palette.inkTertiary)

                        Text(
                          `${
                            ln.kind === 'added'
                              ? '+'
                              : ln.kind === 'removed'
                                ? '-'
                                : ln.kind === 'context'
                                  ? ' '
                                  : ''
                          }${ln.text}`
                        )
                          .fontFamily('monospace')
                          .fontSize(11.5)
                          .fontColor(
                            ln.kind === 'added'
                              ? this.palette.diffAddFg
                              : ln.kind === 'removed'
                                ? this.palette.diffDelFg
                                : this.palette.ink
                          )
                      }
                      .padding({ left: 6, right: 12, top: 1.5, bottom: 1.5 })
                      .backgroundColor(
                        ln.kind === 'added'
                          ? this.palette.diffAddBg
                          : ln.kind === 'removed'
                            ? this.palette.diffDelBg
                            : 'transparent'
                      )
                    },
                    (_ln: DiffLine, lIdx: number) => `dl-${hIdx}-${lIdx}`
                  )
                }
                .alignItems(HorizontalAlign.Start)
              },
              (_h: DiffHunk, hIdx: number) => `hk-${hIdx}`
            )
          }
          .alignItems(HorizontalAlign.Start)
          .padding({ top: 4, bottom: 6 })
        }
        .scrollable(ScrollDirection.Horizontal)
        .align(Alignment.TopStart)
        .width('100%')
      }
    }
    .width('100%')
    .backgroundColor(this.palette.surfaceCode)
    .borderRadius(10)
    .border({ width: 0.5, color: this.palette.border })
    .alignItems(HorizontalAlign.Start)
  }
}

@Component
struct ShellCommandText {
  @Prop @Watch('onCommandChanged') command: string = '';
  @Prop @Watch('onCommandChanged') isDark: boolean = false;
  @Prop palette: HermeshPalette = LIGHT_PALETTE;
  @Prop fontSizeVp: number = 11.5;
  @State highlighted: HighlightedCode = { lines: [] };
  private version: number = 0;

  aboutToAppear(): void {
    this.onCommandChanged();
  }

  onCommandChanged(): void {
    const version = ++this.version;
    if (this.command.length === 0) {
      this.highlighted = { lines: [] };
      return;
    }
    const lang = 'bash';
    this.highlighted = RenderBridgeManager.instance.getCachedHighlight(lang, this.command, this.isDark);
    RenderBridgeManager.instance
      .requestShikiHighlight(lang, this.command, this.isDark, (hl: HighlightedCode) => {
        if (version === this.version) {
          this.highlighted = hl;
        }
      })
      .catch(() => {});
  }

  build() {
    Text() {
      ForEach(
        this.highlighted.lines,
        (line: HighlightToken[], index: number) => {
          if (index > 0) {
            Span(' ')
          }
          ForEach(
            line,
            (tok: HighlightToken) => {
              Span(tok.text)
                .fontColor(tok.color)
                .fontWeight(((tok.style ?? 0) & 2) !== 0 ? FontWeight.Bold : FontWeight.Regular)
                .fontStyle(((tok.style ?? 0) & 1) !== 0 ? FontStyle.Italic : FontStyle.Normal)
            },
            (_tok: HighlightToken, i: number) => `${index}-${i}-${this.version}`
          )
        },
        (_line: HighlightToken[], i: number) => `${i}-${this.version}`
      )
    }
    .fontFamily('monospace')
    .fontSize(this.fontSizeVp)
    .fontColor(this.palette.inkSecondary)
    .opacity(0.92)
    .maxLines(1)
    .textOverflow({ overflow: TextOverflow.Ellipsis })
    .flexShrink(1)
  }
}

@Component
struct ExpandedToolsCard {
  @Prop @Watch('onRunningChanged') running: boolean = false;
  @Prop palette: HermeshPalette = LIGHT_PALETTE;
  @BuilderParam content: () => void = this.defaultContent;

  private scroller: Scroller = new Scroller();
  @State follow: boolean = true;
  @State contentHeight: number = 0;
  @State viewportHeight: number = 0;
  @State atEnd: boolean = true;
  private initialScrolled: boolean = false;
  private scrollTimer: number = -1;

  @Builder
  defaultContent() {
    Column() {}
  }

  aboutToDisappear(): void {
    if (this.scrollTimer >= 0) {
      clearTimeout(this.scrollTimer);
      this.scrollTimer = -1;
    }
  }

  onRunningChanged(): void {
    if (this.running && this.follow) {
      this.scrollToBottom();
    }
  }

  private scrollToBottom(): void {
    if (this.scrollTimer >= 0) clearTimeout(this.scrollTimer);
    this.scrollTimer = setTimeout(() => {
      this.scrollTimer = -1;
      try {
        this.scroller.scrollEdge(Edge.Bottom);
        this.atEnd = true;
      } catch {
        // Scroller may not be attached yet
      }
    }, 0);
  }

  private moreBelow(): boolean {
    return this.contentHeight > this.viewportHeight + 1 && !this.atEnd;
  }

  build() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      Scroll(this.scroller) {
        Column() {
          this.content()
        }
        .width('100%')
        .onSizeChange((_old: SizeOptions, next: SizeOptions) => {
          const h = Number(next.height);
          if (h > 0 && Math.abs(h - this.contentHeight) > 0.5) {
            this.contentHeight = h;
            if (!this.initialScrolled) {
              this.initialScrolled = true;
              this.scrollToBottom();
            } else if (this.running && this.follow) {
              this.scrollToBottom();
            }
          }
        })
      }
      .width('100%')
      .constraintSize({ maxHeight: 260 })
      .fadingEdge(true)
      .align(Alignment.Top)
      .onAreaChange((_old: Area, next: Area) => {
        const vh = Number(next.height);
        if (vh > 0 && Math.abs(vh - this.viewportHeight) > 0.5) {
          this.viewportHeight = vh;
        }
      })
      .onScroll((_x: number, _y: number) => {
        const atEnd = this.scroller.isAtEnd();
        if (this.atEnd !== atEnd) this.atEnd = atEnd;
        if (this.running && atEnd) {
          this.follow = true;
        }
      })
      .onWillScroll((_x: number, y: number, _state: ScrollState, source: ScrollSource) => {
        if (
          y < 0 &&
          source !== ScrollSource.SCROLLER &&
          source !== ScrollSource.SCROLLER_ANIMATION &&
          source !== ScrollSource.EDGE_EFFECT
        ) {
          // The owner scrolled up from the newest step: stay where they left it and offer the arrow back.
          this.follow = false;
        }
      })
      .onReachEnd(() => {
        this.atEnd = true;
        this.follow = true;
      })
      .onScrollEdge((side: Edge) => {
        if (side === Edge.Bottom) {
          this.atEnd = true;
          this.follow = true;
        } else if (side === Edge.Top) {
          this.atEnd = this.contentHeight <= this.viewportHeight + 1;
        }
      })

      if (this.running && !this.follow && this.moreBelow()) {
        Button({ type: ButtonType.Circle, stateEffect: true }) {
          HermeshSymbol({
            name: 'arrow.down',
            sizeVp: 14,
            color: this.palette.ink,
            strokeWidth: 2.2,
          })
        }
        .padding(0)
        .width(30)
        .height(30)
        .buttonStyle(ButtonStyleMode.NORMAL)
        .backgroundColor(this.palette.surface)
        .border({ width: 0.5, color: this.palette.border })
        .shadow(
          this.palette.isDark
            ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
            : { radius: 8, color: '#24000000', offsetX: 0, offsetY: 2 }
        )
        .margin({ right: 8, bottom: 8 })
        .accessibilityText(L('Back to the Bottom'))
        .onClick(() => {
          this.follow = true;
          this.scrollToBottom();
        })
      }
    }
    .width('100%')
    .margin({ left: 3, top: 1 })
  }
}

@Component
export struct SessionDetailView {
  @Prop machineId: string = '';
  @Prop @Watch('onSessionPropChanged') sessionId: string = '';
  @Prop showBackButton: boolean = true;
  @Prop @Watch('onBackgroundEpochChanged') backgroundEpoch: number = 0;
  @Prop palette: HermeshPalette = LIGHT_PALETTE;

  @State detail: RichSessionDetailDto | null = null;
  @State syncText: string = AppStore.instance.syncText;
  @State syncOffline: boolean = AppStore.instance.syncOffline;
  @State sidebarExpanded: boolean = AppStore.instance.isSidebarExpanded();
  @State railVisible: boolean = AppStore.instance.isRailVisible();
  @State attentionBadgeCount: number = AppStore.instance.attentionCount();
  @State isDemoMode: boolean = AppStore.instance.isDemo;
  @State liveNowSec: number = Math.floor(Date.now() / 1000);

  @State pendingMigrationPref: string = '';
  @State migrationJobsVersion: number = 0;
  @State loadingEarlier: boolean = false;
  @State abortingMigration: boolean = false;
  @State expandedStepIds: Array<string> = [];
  @State syncedMigrationStepIds: Array<string> = [];
  @State syncingMigrationStepId: string = '';
  @State copiedReplyStepId: string = '';
  @State flashedText: string = '';
  @State flashedItemId: string = '';
  @State reasoningExpanded: boolean = false;

  // Header More Popover & Action Modals (Rename / Archive / Delete / Remove Share / Git Popover)
  @State moreMenuOpen: boolean = false;
  @State gitPopoverOpen: boolean = false;
  @State gitActionsExpanded: boolean = false;
  @State failureDetailsExpanded: boolean = false;
  @State renameModalOpen: boolean = false;
  @State renameDraft: string = '';
  @State archiveCheck: ArchiveCheckResultDto | null = null;
  @State archiveModalOpen: boolean = false;
  @State deleteModalOpen: boolean = false;
  @State removeShareModalOpen: boolean = false;
  @State actionModalBusy: boolean = false;

  // Mid-Session Catalog, Model / Effort Switcher & Runtime Mode
  @State catalog: ComposerCatalogDto | null = null;
  @State selectedProviderId: string = '';
  @State selectedModelSlug: string = '';
  @State selectedEffort: string = '';
  @State maxRuntimeMode: string = '';
  @State modelSheetOpen: boolean = false;
  @State modelSheetContinuing: boolean = false;
  @State modelSearchQuery: string = '';
  @State pendingProviderSwitch: PendingCrossProviderSwitch | null = null;
  @State rewindAttachments: Array<AttachmentRefDto> = [];
  @State rewindDiffStat: CheckpointDiffStatDto | null = null;
  @State rewindDiffLoading: boolean = false;
  private bgScrollAnchorStepId: string = '';
  private bgScrollAnchorOffset: number = 0;

  // Persistent composer draft state & image thumbnails
  @State composerText: string = '';
  private composerAreaController: TextAreaController = new TextAreaController();
  @State planMode: boolean = false;
  @State runtimeMode: string = 'auto';
  @State draftQuotes: Array<MessageQuoteDto> = [];
  @State draftAttachments: Array<AttachmentRefDto> = [];
  @State galleryOpen: boolean = false;
  @State galleryIndex: number = 0;
  @State galleryItems: LightboxItem[] = [];
  @State attachmentThumbMap: Record<string, image.PixelMap> = {};
  @State attachmentThumbVersion: number = 0;
  @State uploadingCount: number = 0;
  @State sendingMessage: boolean = false;
  @State attachSheetOpen: boolean = false;
  @State quotesListExpanded: boolean = false;
  @State inlinePromptFocused: boolean = false;

  // Mark / Quote note modal
  @State markModalOpen: boolean = false;
  @State markTargetQuote: MessageQuoteDto | null = null;
  @State markEditIndex: number = -1;
  @State markNoteDraft: string = '';

  // Inline Tool Expansion & On-Demand Full Blob Cache
  @State expandedToolIds: Array<string> = [];
  @State toolFullInputMap: Record<string, string> = {};
  @State toolFullOutputMap: Record<string, string> = {};
  @State toolBlobLoadingIds: Array<string> = [];
  @State toolBlobFailedIds: Array<string> = [];
  @State copiedToolId: string = '';

  // BackgroundTasksSheet state
  @State bgSheetOpen: boolean = false;
  @State private bgListMaxHeight: number = 480;
  @State selectedBgTaskId: string = '';
  @State bgFoldRunning: boolean = false;
  @State bgFoldCompleted: boolean = false;
  @State confirmStopAllBg: boolean = false;

  // QueuedStreamBar inline editor state
  @State editingQueueRunId: string = '';
  @State editingQueueText: string = '';
  @State queueBusy: boolean = false;
  private stopTapSessionId: string = '';

  // Collaborator Proposals state
  @State expandedProposalId: string = '';
  @State editingProposalId: string = '';
  @State editingProposalRevision: number = 0;
  @State editingProposalText: string = '';
  @State proposalBusyId: string = '';

  // Runtime Request (Multi-step QuestionSteps / PlanReview / SecretInput / ToolApproval) state
  @State activeRequestId: string = '';
  @State questionStepIdx: number = 0;
  @State questionPickedMap: Record<string, Array<string>> = {};
  @State questionCustomMap: Record<string, string> = {};
  @State questionRevealSecret: boolean = false;
  @State approvalScope: string = 'once';
  @State approvalShowingModes: boolean = false;
  @State approvalPickedFullInModes: boolean = false;
  @State approvalModeNotice: string = '';
  @State planRevising: boolean = false;
  @State planFeedbackText: string = '';
  @State secretInputText: string = '';
  @State secretInputRevealed: boolean = false;
  @State requestSubmitting: boolean = false;
  @State approvalModeBusy: boolean = false;

  // Rewind / Fork modal state
  @State rewindModalOpen: boolean = false;
  @State rewindTurnOrdinal: number = 0;
  @State rewindPromptText: string = '';
  @State rewindCheckpointId: string = '';
  @State rewindMode: string = 'conversation_and_code';
  @State rewindBusy: boolean = false;

  private blockRuns: Map<string, BlockRun> = new Map<string, BlockRun>();

  private subHandle: StreamHandle | null = null;
  private storeUnsub: (() => void) | null = null;
  private liveClockTimer: number = -1;
  private boundSessionId: string = '';
  private wasSharedWithMe: boolean = false;
  private sharedByWas: string = '';
  private linkDownSinceMs: number = 0;
  private relayDownSinceMs: number = 0;
  private catalogLoadedForKey: string = '';
  private runtimeModeUserPicked: boolean = false;
  @State sideInfo: SideChatInfoDto | null = null;
  @State shareGoneName: string = '';
  @State showingSide: boolean = false;
  @State sideQuoteVersion: number = 0;
  @State sideWide: boolean = false;
  @State sidePanelMax: boolean = false;
  @State sidePanelDrawerOpen: boolean = false;
  @State @Watch('syncPanelBeside') sidePanelOpen: boolean = false;
  @State sidePanelTabs: Array<SidePanelTabDto> = [];
  @State sidePanelActiveTab: string = '';
  @State sideFilesError: string = '';
  @State sideTreeExpanded: Array<string> = [];
  @State sideTreeLoading: Array<string> = [];
  @State sideTreeVersion: number = 0;
  private sideTreeCache: Map<string, Array<FileEntryDto>> = new Map<string, Array<FileEntryDto>>();
  @State followEnd: boolean = true;
  private followTimer: number = -1;
  private scrollingTowardEnd: boolean = false;
  private firstVisibleStepId: string = '';
  private backgroundOffset: number = 0;
  private deferredTailProjection: RichSessionDetailDto | null = null;
  private backgroundScrollStepId: string = '';
  private lastProviderVersionsStamp: string = '';
  private readonly closeSessionOverlay = (): boolean => {
    if (this.showingSide || this.sidePanelOpen) {
      this.showingSide = false;
      this.sidePanelOpen = false;
      this.sidePanelMax = false;
      return true;
    }
    if (this.actionModalBusy) return true;
    if (this.attachSheetOpen) this.attachSheetOpen = false;
    else if (this.bgSheetOpen) this.bgSheetOpen = false;
    else if (this.rewindModalOpen) this.rewindModalOpen = false;
    else if (this.deleteModalOpen) this.deleteModalOpen = false;
    else if (this.archiveModalOpen) this.archiveModalOpen = false;
    else if (this.removeShareModalOpen) this.removeShareModalOpen = false;
    else if (this.renameModalOpen) this.renameModalOpen = false;
    else if (this.modelSheetOpen) this.modelSheetOpen = false;
    else if (this.gitPopoverOpen) this.gitPopoverOpen = false;
    else if (this.moreMenuOpen) this.moreMenuOpen = false;
    else return false;
    return true;
  };
  @State visibleStepLimit: number = 24;
  private thumbPreloadTimer: number = -1;
  private readonly thumbInFlight: Set<string> = new Set<string>();
  private readonly listScroller: ListScroller = new ListScroller();
  @State private hasQuotaItems: boolean = false;
  @State private heldLeft: boolean = GripHoldManager.instance.isHeldLeft();
  @State private topInsetVp: number = AppStore.instance.topInsetVp;
  @State private bottomInsetVp: number = AppStore.instance.workspaceBottomVp;
  @State private keyboardHeightVp: number = AppStore.instance.keyboardHeightVp;
  private alive: boolean = false;
  private gripUnsub: (() => void) | null = null;

  aboutToAppear(): void {
    this.alive = true;
    this.heldLeft = GripHoldManager.instance.isHeldLeft();
    this.gripUnsub = GripHoldManager.instance.subscribe((left: boolean) => {
      if (!this.alive) return;
      try {
        this.heldLeft = left;
      } catch {
        // Ignore state updates during teardown
      }
    });
    AppStore.instance.sessionBackHandler = this.closeSessionOverlay;
    try {
      this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
    } catch {
      // Best-effort keyboard avoid mode update
    }
    this.syncFromAppStore();
    this.storeUnsub = AppStore.instance.subscribe(() => {
      this.syncFromAppStore();
    });
    this.liveClockTimer = setInterval(() => {
      this.updateConnectionTimers();
      if (
        this.isSessionRunning() ||
        this.linkDownSinceMs > 0 ||
        this.relayDownSinceMs > 0 ||
        this.bgSheetOpen ||
        Array.from(this.blockRuns.values()).some((run: BlockRun) => run.shellRunning)
      ) {
        this.liveNowSec = Math.floor(Date.now() / 1000);
      }
    }, 1000);
    this.bindSession();
  }

  private syncPanelBeside(): void {
    AppStore.instance.setPanelBeside(this.sidePanelOpen);
  }

  aboutToDisappear(): void {
    this.alive = false;
    if (this.sidePanelOpen) AppStore.instance.setPanelBeside(false);
    if (this.gripUnsub !== null) {
      this.gripUnsub();
      this.gripUnsub = null;
    }
    if (AppStore.instance.sessionBackHandler === this.closeSessionOverlay) {
      AppStore.instance.sessionBackHandler = null;
    }
    clearTimeout(this.followTimer);
    if (this.thumbPreloadTimer >= 0) {
      clearTimeout(this.thumbPreloadTimer);
      this.thumbPreloadTimer = -1;
    }
    if (this.liveClockTimer >= 0) {
      clearInterval(this.liveClockTimer);
      this.liveClockTimer = -1;
    }
    if (this.storeUnsub !== null) {
      this.storeUnsub();
      this.storeUnsub = null;
    }
    if (this.subHandle !== null) {
      this.subHandle.close();
      this.subHandle = null;
    }
    this.clearBlockRuns();
    const eng = AppStore.instance.getEngine();
    if (eng !== null) {
      eng.stopViewingSession();
    }
    this.boundSessionId = '';
  }

  onSessionPropChanged(): void {
    if (this.sessionId === this.boundSessionId) {
      return;
    }
    this.showingSide = false;
    this.sidePanelOpen = false;
    this.sidePanelMax = false;
    this.sidePanelDrawerOpen = false;
    this.sidePanelTabs = [];
    this.sidePanelActiveTab = '';
    this.sideTreeCache.clear();
    this.sideTreeExpanded = [];
    this.sideTreeLoading = [];
    this.sideTreeVersion = 0;
    this.sideFilesError = '';
    this.shareGoneName = '';
    this.wasSharedWithMe = false;
    this.sharedByWas = '';
    this.linkDownSinceMs = 0;
    this.relayDownSinceMs = 0;
    this.firstVisibleStepId = '';
    this.backgroundScrollStepId = '';
    this.lastProviderVersionsStamp = '';
    this.resetTransientSessionState();
    this.bindSession();
  }

  private resetTransientSessionState(): void {
    this.clearBlockRuns();
    this.moreMenuOpen = false;
    this.gitPopoverOpen = false;
    this.gitActionsExpanded = false;
    this.failureDetailsExpanded = false;
    this.renameModalOpen = false;
    this.archiveModalOpen = false;
    this.archiveCheck = null;
    this.deleteModalOpen = false;
    this.removeShareModalOpen = false;
    this.modelSheetOpen = false;
    this.modelSheetContinuing = false;
    this.modelSearchQuery = '';
    this.pendingProviderSwitch = null;
    this.rewindAttachments = [];
    this.rewindDiffStat = null;
    this.rewindDiffLoading = false;
    this.bgScrollAnchorStepId = '';
    this.bgScrollAnchorOffset = 0;
    this.attachSheetOpen = false;
    this.markModalOpen = false;
    this.rewindModalOpen = false;
    this.bgSheetOpen = false;
    this.selectedBgTaskId = '';
    this.confirmStopAllBg = false;
    this.inlinePromptFocused = false;
    this.reasoningExpanded = false;
    this.expandedStepIds = [];
    this.expandedToolIds = [];
    this.toolFullInputMap = {};
    this.toolFullOutputMap = {};
    this.toolBlobLoadingIds = [];
    this.toolBlobFailedIds = [];
    this.editingQueueRunId = '';
    this.editingQueueText = '';
    this.editingProposalId = '';
    this.editingProposalText = '';
    this.catalog = null;
    this.selectedProviderId = '';
    this.selectedModelSlug = '';
    this.selectedEffort = '';
    this.maxRuntimeMode = '';
    this.catalogLoadedForKey = '';
    this.runtimeModeUserPicked = false;
  }

  private effectiveMachineId(): string {
    if (this.detail !== null && this.detail.session !== null && this.detail.session.machineId.length > 0) {
      return this.detail.session.machineId;
    }
    return resolveSessionMachineId(this.machineId, this.sessionId);
  }

  private syncSideInfo(): void {
    const eng = AppStore.instance.getEngine();
    this.sideInfo = eng ? eng.sideChatInfo(this.sessionId) : null;
    if (!this.sideInfo) {
      this.showingSide = false;
      if (this.sidePanelOpen && this.sidePanelActiveTab === 'side') {
        this.closeSidePanelTab('side');
      }
    }
  }

  private openSide(): boolean {
    this.moreMenuOpen = false;
    this.syncSideInfo();
    if (!this.sideInfo?.ready) {
      AppStore.instance.showToast(L('Hermesh on %@ needs an update before it can have side chats',
        this.detail?.session?.machineName ?? this.effectiveMachineId()));
      return false;
    }
    this.showingSide = true;
    if (this.sideWide) {
      this.openSideTab(buildSidePanelTab({ kind: 'side' }));
    }
    return true;
  }

  private openSideTab(tab: SidePanelTabDto): void {
    const res = openSidePanelTab(this.sidePanelTabs, tab);
    this.sidePanelTabs = res.tabs;
    this.sidePanelActiveTab = res.activeTabId;
    this.sidePanelOpen = true;
    this.sidePanelDrawerOpen = false;
    if (tab.kind === 'files' && !this.sideTreeCache.has('') && !this.sideTreeLoading.includes('')) {
      void this.loadSideTreeDir('');
    }
    if (tab.kind === 'side') {
      this.syncSideInfo();
    }
  }

  private activeSideTab(): SidePanelTabDto | null {
    for (let i = 0; i < this.sidePanelTabs.length; i++) {
      if (this.sidePanelTabs[i].id === this.sidePanelActiveTab) {
        return this.sidePanelTabs[i];
      }
    }
    return this.sidePanelTabs.length > 0 ? this.sidePanelTabs[0] : null;
  }

  private sidePanelTabTitle(tab: SidePanelTabDto): string {
    if (tab.kind === 'side') return L('Side Chat');
    if (tab.kind === 'changes') return L('Changes');
    if (tab.kind === 'files') return L('Project Files');
    if (tab.kind === 'file' && isHtmlPathOrMime(tab.path, '')) {
      return pageTabTitle(tab.path, tab.pageTitle);
    }
    if (tab.kind === 'attachment' && tab.attachment !== undefined && isHtmlPathOrMime(tab.attachment.name, tab.attachment.mimeType)) {
      return pageTabTitle(tab.attachment.name, tab.pageTitle);
    }
    if (tab.title.length > 0) return tab.title;
    if (tab.attachment !== undefined && tab.attachment.name.length > 0) return fileBaseNameOf(tab.attachment.name);
    if (tab.path.length > 0) return fileBaseNameOf(tab.path);
    return L('Project Files');
  }

  private updateSidePanelPageTitle(tabId: string, title: string): void {
    const tabs = this.sidePanelTabs.slice();
    let changed = false;
    for (let i = 0; i < tabs.length; i++) {
      if (tabs[i].id !== tabId || tabs[i].pageTitle === title) continue;
      const t = tabs[i];
      const updated: SidePanelTabDto = {
        id: t.id,
        kind: t.kind,
        path: t.path,
        turnId: t.turnId,
        line: t.line,
        endLine: t.endLine,
        turnOrdinal: t.turnOrdinal,
        title: t.title,
        pageTitle: title,
      };
      if (t.attachment !== undefined) {
        updated.attachment = t.attachment;
      }
      tabs[i] = updated;
      changed = true;
    }
    if (changed) {
      this.sidePanelTabs = tabs;
    }
  }

  private openWideSidePanel(kind: string, turnOrdinal: number = 0): void {
    if (kind === 'side') {
      this.openSideTab(buildSidePanelTab({ kind: 'side' }));
    } else if (kind === 'changes') {
      this.openSideTab(buildSidePanelTab({ kind: 'changes', turnOrdinal }));
    } else {
      this.openSideTab(buildSidePanelTab({ kind: 'files' }));
    }
  }

  private selectSidePanelTab(tabId: string): void {
    this.sidePanelActiveTab = tabId;
    this.sidePanelDrawerOpen = false;
    const tab = this.activeSideTab();
    if (tab !== null && tab.kind === 'files' && !this.sideTreeCache.has('') && !this.sideTreeLoading.includes('')) {
      void this.loadSideTreeDir('');
    } else if (tab !== null && tab.kind === 'side') {
      this.syncSideInfo();
    }
  }

  private closeSidePanelTab(tabId: string): void {
    const res = closeSidePanelTab(this.sidePanelTabs, this.sidePanelActiveTab, tabId);
    this.sidePanelTabs = res.tabs;
    this.sidePanelActiveTab = res.activeTabId;
    if (!res.panelOpen) {
      this.sidePanelOpen = false;
      this.showingSide = false;
      this.sidePanelMax = false;
      this.sidePanelDrawerOpen = false;
    } else if (tabId === 'side') {
      this.showingSide = false;
    }
  }

  private async loadSideTreeDir(dir: string): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.sideTreeLoading.includes(dir)) return;
    this.sideTreeLoading = this.sideTreeLoading.concat([dir]);
    if (dir === '') this.sideFilesError = '';
    try {
      const entries = await eng.listWorkspaceFiles(
        this.effectiveMachineId(),
        this.sessionId,
        dir
      );
      entries.sort((a: FileEntryDto, b: FileEntryDto) => {
        if (a.isDir !== b.isDir) return a.isDir ? -1 : 1;
        return a.name.localeCompare(b.name);
      });
      this.sideTreeCache.set(dir, entries);
      this.sideTreeVersion += 1;
    } catch (err) {
      if (dir === '') {
        this.sideFilesError = err instanceof Error ? err.message : String(err);
      } else {
        AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
      }
    } finally {
      this.sideTreeLoading = this.sideTreeLoading.filter((d: string) => d !== dir);
      this.sideTreeVersion += 1;
    }
  }

  private toggleSideTreeDir(dir: string): void {
    if (this.sideTreeExpanded.includes(dir)) {
      this.sideTreeExpanded = this.sideTreeExpanded.filter((d: string) => d !== dir);
      this.sideTreeVersion += 1;
    } else {
      this.sideTreeExpanded = this.sideTreeExpanded.concat([dir]);
      this.sideTreeVersion += 1;
      if (!this.sideTreeCache.has(dir)) {
        void this.loadSideTreeDir(dir);
      }
    }
  }

  private revealPathInSideTree(path: string): void {
    const parts = path.split('/').filter((s: string) => s.length > 0);
    if (!this.sideTreeCache.has('')) {
      void this.loadSideTreeDir('');
    }
    let acc = '';
    for (let i = 0; i < parts.length - 1; i++) {
      acc = acc.length > 0 ? `${acc}/${parts[i]}` : parts[i];
      if (!this.sideTreeExpanded.includes(acc)) {
        this.sideTreeExpanded = this.sideTreeExpanded.concat([acc]);
      }
      if (!this.sideTreeCache.has(acc)) {
        void this.loadSideTreeDir(acc);
      }
    }
    this.sideTreeVersion += 1;
  }

  private buildSideTreeRows(): Array<SideTreeRow> {
    const out: Array<SideTreeRow> = [];
    const walk = (dir: string, depth: number): void => {
      const entries = this.sideTreeCache.get(dir);
      if (entries === undefined) return;
      for (let i = 0; i < entries.length; i++) {
        const e = entries[i];
        const expanded = e.isDir && this.sideTreeExpanded.includes(e.path);
        const loading = e.isDir && this.sideTreeLoading.includes(e.path);
        out.push({
          path: e.path,
          name: e.name,
          isDir: e.isDir,
          sizeBytes: e.sizeBytes,
          depth,
          expanded,
          loading,
        });
        if (expanded) {
          walk(e.path, depth + 1);
        }
      }
    };
    walk('', 0);
    return out;
  }

  private buildRouteForSideTab(tab: SidePanelTabDto): AppRouteEntry {
    if (tab.kind === 'attachment' && tab.attachment !== undefined) {
      const r = createRouteEntry('SessionAttachment', tab.attachment.blobSha256, this.effectiveMachineId());
      r.sessionId = this.sessionId;
      r.attachmentBlobSha256 = tab.attachment.blobSha256;
      r.attachmentName = tab.attachment.name;
      r.attachmentMimeType = tab.attachment.mimeType;
      r.attachmentSizeBytes = tab.attachment.sizeBytes;
      return r;
    }
    const r = createRouteEntry('SessionFile', tab.path, this.effectiveMachineId());
    r.sessionId = this.sessionId;
    r.turnId = tab.turnId;
    r.path = tab.path;
    r.line = tab.line;
    r.endLine = tab.endLine;
    return r;
  }

  private consumeAbsorbedSideRoute(): void {
    if (this.sessionId.length === 0) return;
    const absorbed = AppStore.instance.consumePendingSidePanelRoute(this.sessionId);
    if (absorbed === null) return;
    if (absorbed.kind === 'SessionFile') {
      this.openSideTab(
        buildSidePanelTab({
          kind: 'file',
          path: absorbed.path.length > 0 ? absorbed.path : absorbed.id,
          turnId: absorbed.turnId,
          line: absorbed.line,
          endLine: absorbed.endLine,
        })
      );
    } else if (absorbed.kind === 'SessionAttachment') {
      const att: AttachmentRefDto = {
        blobSha256: absorbed.attachmentBlobSha256.length > 0 ? absorbed.attachmentBlobSha256 : absorbed.id,
        name: absorbed.attachmentName,
        mimeType: absorbed.attachmentMimeType,
        sizeBytes: absorbed.attachmentSizeBytes,
      };
      this.openSideTab(buildSidePanelTab({ kind: 'attachment', attachment: att }));
    } else if (absorbed.kind === 'SessionFolder') {
      if (absorbed.path.length > 0) {
        this.revealPathInSideTree(`${absorbed.path}/_`);
      }
      this.openSideTab(buildSidePanelTab({ kind: 'files' }));
    }
  }

  private currentMachineProviderVersionsStamp(): string {
    const mid = this.effectiveMachineId();
    if (mid.length === 0) return '';
    const eng = AppStore.instance.getEngine();
    const md = eng !== null ? eng.getMachineDetail(mid) : null;
    if (md === null) return '';
    return md.providers
      .map((p) => `${p.name}:${p.version}:${p.managedVersion}:${p.available ? 1 : 0}:${p.disabled ? 1 : 0}`)
      .join('|');
  }

  private onBackgroundEpochChanged(): void {
    if (AppStore.instance.isBackgrounded) {
      if (!this.followEnd && this.firstVisibleStepId.length > 0) {
        this.bgScrollAnchorStepId = this.firstVisibleStepId;
        this.bgScrollAnchorOffset = this.anchorOffset(this.firstVisibleStepId);
      } else {
        this.bgScrollAnchorStepId = '';
        this.bgScrollAnchorOffset = 0;
      }
      return;
    }
    if (!this.followEnd && this.bgScrollAnchorStepId.length > 0) {
      const id = this.bgScrollAnchorStepId;
      const off = this.bgScrollAnchorOffset;
      this.bgScrollAnchorStepId = '';
      this.bgScrollAnchorOffset = 0;
      this.restoreStepScrollAnchor(id, off);
    }
  }

  private anchorOffset(stepId: string): number {
    const index = this.visibleSteps().findIndex((step: RichTranscriptStepDto) => step.id === stepId);
    if (index < 0) return 0;
    try {
      return this.listScroller.getItemRect(this.transcriptHeaderCount() + index).y;
    } catch {
      return 0;
    }
  }

  private restoreStepScrollAnchor(stepId: string, offset: number = 0): void {
    if (stepId.length === 0 || this.detail === null) return;
    const steps = this.visibleSteps();
    for (let i = 0; i < steps.length; i++) {
      if (steps[i].id === stepId) {
        const listIndex = this.transcriptHeaderCount() + i;
        setTimeout(() => {
          if (!this.followEnd) {
            try {
              this.listScroller.scrollToIndex(listIndex, false, ScrollAlign.START, { extraOffset: LengthMetrics.vp(-offset) });
            } catch {
              // Scroller not yet attached
            }
          }
        }, 0);
        return;
      }
    }
  }

  private isStillSharedWithMe(sid: string): boolean {
    const eng = AppStore.instance.getEngine();
    if (eng === null) return false;
    const shared = eng.getSharingOverview().sharedWithMe;
    for (let i = 0; i < shared.length; i++) {
      if (shared[i].sessionId === sid) return true;
    }
    return false;
  }

  private markSharedGone(): void {
    if (this.shareGoneName.length > 0) return;
    const name = this.sharedByWas.length > 0
      ? this.sharedByWas
      : (this.detail?.shareInfo.sharedByName ?? L('Owner'));
    this.shareGoneName = name.length > 0 ? name : L('Owner');
    this.detail = null;
    this.deferredTailProjection = null;
    this.showingSide = false;
    this.sidePanelOpen = false;
    this.sidePanelMax = false;
    if (this.subHandle !== null) {
      this.subHandle.close();
      this.subHandle = null;
    }
    const eng = AppStore.instance.getEngine();
    if (eng !== null) {
      eng.stopViewingSession();
    }
    AppStore.instance.clearComposerDraft(this.sessionId);
  }

  private connectionLinkUp(): boolean {
    const st = AppStore.instance.world.status;
    if (this.isDemoMode) return true;
    if (!AppStore.instance.isNetworkOffline() && st.relayConnected && this.detail !== null && this.detail.session !== null) {
      return this.isSessionMachineOnline(this.detail.session);
    }
    return true;
  }

  private connectionFactsNow(): SessionConnectionFactsDto {
    const sess = this.detail?.session ?? null;
    const mid = sess?.machineId ?? this.effectiveMachineId();
    const world = AppStore.instance.world;
    let machineLocal = false;
    let machineOnline = true;
    let machineUnreachable = false;
    for (let i = 0; i < world.machines.length; i++) {
      if (world.machines[i].machineId === mid) {
        machineLocal = world.machines[i].local;
        machineOnline = world.machines[i].online || world.machines[i].local;
        machineUnreachable = world.machines[i].unreachableError.length > 0;
        break;
      }
    }
    if (sess !== null && this.detail !== null && this.detail.shareInfo.isSharedWithMe) {
      machineOnline = this.isSessionMachineOnline(sess);
    }
    const now = Date.now();
    const relayUp = this.isDemoMode ? true : world.status.relayConnected;
    const linkUp = this.isDemoMode ? true : (AppStore.instance.isNetworkOffline() ? false : (
      machineLocal ? true : (relayUp && machineOnline)
    ));
    return {
      noNetwork: !this.isDemoMode && AppStore.instance.isNetworkOffline(),
      relayUp,
      relayDownFor: this.relayDownSinceMs > 0 ? (now - this.relayDownSinceMs) / 1000 : 0,
      machineLocal,
      machineOnline,
      machineUnreachable,
      linkUp,
      linkDownFor: this.linkDownSinceMs > 0 ? (now - this.linkDownSinceMs) / 1000 : 0,
    };
  }

  private connectionNoticeKind(): string {
    return connectionNoticeFor(this.connectionFactsNow());
  }

  private connectionNoticeWords(notice: string): string {
    const machineName = this.detail?.session?.machineName ?? '';
    if (notice === 'no_network') return L('No network connection');
    if (notice === 'connecting') {
      return machineName.length > 0
        ? L('Connecting to %@…', machineName)
        : L('Connecting to Hermesh…');
    }
    if (notice === 'cant_reach_hermesh') return L('Can’t reach Hermesh · Retrying');
    if (notice === 'offline') {
      return machineName.length > 0
        ? L('%@ is offline · messages wait until it’s back', machineName)
        : L('Offline · messages wait until it’s back');
    }
    if (notice === 'not_responding') {
      return machineName.length > 0
        ? L('%@ isn’t responding · Retrying', machineName)
        : L('Not responding · Retrying');
    }
    return '';
  }

  private connectionLineText(): string {
    const notice = this.connectionNoticeKind();
    const words = this.connectionNoticeWords(notice);
    if (notice.length === 0) return '';
    if (this.isSessionRunning() && isRetryingConnectionNotice(notice)) {
      let work = this.activeWorkHeadline();
      if (work.endsWith('…')) work = work.slice(0, -1);
      else if (work.endsWith('...')) work = work.slice(0, -3);
      return `${work} · ${words}`;
    }
    return words;
  }

  private updateConnectionTimers(): void {
    if (this.isDemoMode) {
      this.relayDownSinceMs = 0;
      this.linkDownSinceMs = 0;
      return;
    }
    const now = Date.now();
    const st = AppStore.instance.world.status;
    const linkUp = this.connectionFactsNow().linkUp;
    if (st.relayConnected) this.relayDownSinceMs = 0;
    else if (this.relayDownSinceMs === 0) this.relayDownSinceMs = now;
    if (linkUp) this.linkDownSinceMs = 0;
    else if (this.linkDownSinceMs === 0) this.linkDownSinceMs = now;
  }

  private syncFromAppStore(): void {
    this.syncSideInfo();
    this.consumeAbsorbedSideRoute();
    this.updateConnectionTimers();
    if (this.wasSharedWithMe && this.sessionId.length > 0 && !this.isStillSharedWithMe(this.sessionId)) {
      this.markSharedGone();
    }
    this.syncText = AppStore.instance.syncText;
    this.syncOffline = AppStore.instance.syncOffline;
    this.sidebarExpanded = AppStore.instance.isSidebarExpanded();
    this.railVisible = AppStore.instance.isRailVisible();
    this.attentionBadgeCount = AppStore.instance.attentionCount();
    this.isDemoMode = AppStore.instance.isDemo;
    this.topInsetVp = AppStore.instance.topInsetVp;
    this.bottomInsetVp = AppStore.instance.workspaceBottomVp;
    this.keyboardHeightVp = AppStore.instance.keyboardHeightVp;
    if (this.sessionId.length > 0) {
      this.pendingMigrationPref = AppStore.instance.getPref(`pendingMigration.${this.sessionId}`, '');
    }
    this.migrationJobsVersion = AppStore.instance.migrationJobsVersion;
    if (AppStore.instance.isBackgrounded) {
      if (!this.followEnd && this.backgroundScrollStepId.length === 0 && this.firstVisibleStepId.length > 0) {
        this.backgroundScrollStepId = this.firstVisibleStepId;
        this.backgroundOffset = this.anchorOffset(this.firstVisibleStepId);
      }
    } else if (this.backgroundScrollStepId.length > 0) {
      const anchor = this.backgroundScrollStepId;
      this.backgroundScrollStepId = '';
      if (!this.followEnd) this.restoreStepScrollAnchor(anchor, this.backgroundOffset);
    }
    const provStamp = this.currentMachineProviderVersionsStamp();
    if (provStamp.length > 0 && this.lastProviderVersionsStamp.length > 0 && provStamp !== this.lastProviderVersionsStamp) {
      this.catalogLoadedForKey = '';
      if (this.detail !== null) {
        const eng = AppStore.instance.getEngine();
        const mid = this.effectiveMachineId();
        const pid = this.detail.session?.projectId ?? '';
        if (eng !== null && mid.length > 0) {
          eng.getComposerCatalog(mid, pid, false, true).then((cat: ComposerCatalogDto) => {
            this.catalog = cat;
          }).catch(() => {});
        }
      }
    }
    if (provStamp.length > 0) {
      this.lastProviderVersionsStamp = provStamp;
    }
  }

  private noteInteraction(): void {
    const eng = AppStore.instance.getEngine();
    if (eng !== null) {
      eng.recordSessionInteraction();
    }
  }

  private bindSession(): void {
    if (this.sessionId.length === 0 || this.sessionId === this.boundSessionId) {
      return;
    }
    const eng = AppStore.instance.getEngine();
    if (this.subHandle !== null) {
      this.subHandle.close();
      this.subHandle = null;
    }
    if (this.boundSessionId.length > 0 && eng !== null) {
      eng.stopViewingSession();
    }
    this.deferredTailProjection = null;
    this.followEnd = true;
    this.activeRequestId = '';
    this.visibleStepLimit = 24;
    this.boundSessionId = this.sessionId;
    this.shareGoneName = '';
    this.wasSharedWithMe = false;
    this.sharedByWas = '';
    this.loadDraftFromStore(this.sessionId);
    this.pendingMigrationPref = AppStore.instance.getPref(`pendingMigration.${this.sessionId}`, '');

    if (eng === null) {
      this.detail = null;
      return;
    }
    eng.beginViewingSession(this.sessionId);
    const mid = resolveSessionMachineId(this.machineId, this.sessionId);
    const targetSid = this.sessionId;
    let receivedSync = false;
    this.subHandle = eng.subscribeRichSessionDetail(mid, targetSid, (d: RichSessionDetailDto) => {
      if (this.sessionId !== targetSid) {
        return;
      }
      if (d.session !== null && d.session.isHer) {
        AppStore.instance.promoteSessionToHer(d.session.sessionId);
        return;
      }
      if (d.shareInfo.isSharedWithMe) {
        this.wasSharedWithMe = true;
        if (d.shareInfo.sharedByName.length > 0) {
          this.sharedByWas = d.shareInfo.sharedByName;
        }
      } else if (this.wasSharedWithMe) {
        this.markSharedGone();
        return;
      }
      const before = this.detail?.session;
      const after = d.session;
      if (before && after && !AppStore.instance.isBackgrounded) {
        const request = d.pendingRequests[0];
        if (request?.kind === 'question' && request.requestId !== this.activeRequestId) {
          triggerHaptic('asks');
        } else if ((before.isActive || before.status === 'waiting') &&
          (after.status === 'idle' || after.status === 'failed') && before.status !== after.status) {
          if (after.isFailed) triggerHaptic('error');
          else if (!d.sessionFailure) triggerHaptic('success');
        }
      }
      receivedSync = true;
      // Keep the visible window stable. Queue, approvals and session status stay live.
      if (!this.followEnd && this.detail !== null && this.detail.steps.length > 0 &&
        (this.deferredTailProjection !== null || this.detail.steps.length !== d.steps.length ||
        this.detail.steps[0].id !== d.steps[0].id ||
        this.detail.steps[this.detail.steps.length - 1].id !== d.steps[d.steps.length - 1].id)) {
        this.deferredTailProjection = d;
        this.detail = preserveHistory(this.detail, d);
      } else {
        this.detail = d;
      }
      d.queuedRuns.forEach((qr: QueuedRunDto) => qr.attachments.forEach((a: AttachmentRefDto) => this.ensureAttachmentThumb(a)));
      this.syncSideInfo();
      this.liveNowSec = Math.floor(Date.now() / 1000);
      this.syncSessionConfigAndCatalog(d);
      this.schedulePreloadTranscriptImageThumbs(d);
      if (d.activeBackgroundCount <= 1 && this.confirmStopAllBg) {
        this.confirmStopAllBg = false;
      }
      const newPrompt = this.hasInlinePrompt() && d.pendingRequests[0].requestId !== this.activeRequestId;
      if (d.pendingRequests.length > 0) {
        const reqId = d.pendingRequests[0].requestId;
        if (reqId !== this.activeRequestId) {
          this.activeRequestId = reqId;
          this.questionStepIdx = 0;
          this.questionPickedMap = {};
          this.questionCustomMap = {};
          this.questionRevealSecret = false;
          this.approvalScope = 'once';
          this.approvalShowingModes = false;
          this.approvalPickedFullInModes = false;
          this.approvalModeNotice = '';
          this.planRevising = false;
          this.planFeedbackText = '';
          this.secretInputText = '';
          this.secretInputRevealed = false;
          this.requestSubmitting = false;
          this.inlinePromptFocused = false;
        }
      } else {
        this.activeRequestId = '';
        this.inlinePromptFocused = false;
      }
      this.scheduleFollowEnd(newPrompt);
    });
    if (!receivedSync) {
      this.detail = null;
    }
  }

  private hasInlinePrompt(): boolean {
    const kind = this.detail?.pendingRequests[0]?.kind;
    return kind === 'question' || kind === 'plan_review';
  }

  private scheduleFollowEnd(newPrompt: boolean = false): void {
    if (!this.followEnd || this.inlinePromptFocused || (this.hasInlinePrompt() && !newPrompt)) return;
    if (this.followTimer >= 0) {
      if (!newPrompt) return;
      clearTimeout(this.followTimer);
    }
    this.followTimer = setTimeout(() => {
      this.followTimer = -1;
      if (this.followEnd && !this.inlinePromptFocused && (newPrompt || !this.hasInlinePrompt())) {
        this.scrollToTranscriptEnd(false);
      }
    }, 0);
  }

  private resumeTail(): void {
    this.followEnd = true;
    if (this.deferredTailProjection !== null) {
      this.detail = this.deferredTailProjection;
      this.visibleStepLimit = 24;
      this.deferredTailProjection = null;
      this.scheduleFollowEnd();
    }
  }

  private scrollToTranscriptEnd(smooth: boolean): void {
    if (this.detail === null) {
      return;
    }
    const trailingStart = this.transcriptHeaderCount() + this.visibleSteps().length;
    try {
      if (this.hasInlinePrompt()) {
        this.listScroller.scrollToIndex(trailingStart, smooth, ScrollAlign.START, {
          extraOffset: LengthMetrics.vp(-(this.topInsetVp + 56)),
        });
      } else {
        this.listScroller.scrollToIndex(trailingStart + this.transcriptTrailingCount() - 1, smooth, ScrollAlign.END);
      }
    } catch {
      // Scroller may not be attached.
    }
  }

  private syncSessionConfigAndCatalog(d: RichSessionDetailDto): void {
    const sess = d.session;
    if (sess === null) {
      return;
    }
    if (this.selectedProviderId.length === 0 && sess.agent.length > 0) {
      this.selectedProviderId = sess.agent;
    }
    if (!this.runtimeModeUserPicked) {
      const savedSessionMode = AppStore.instance.getPref(`session.runtimeMode.${sess.sessionId}`, '');
      if (savedSessionMode.length > 0) {
        this.runtimeMode = clampRuntimeModeToCeiling(savedSessionMode, this.maxRuntimeMode);
      } else {
        const pid = sess.projectId.length > 0 ? sess.projectId : SCRATCH_PROJECT;
        const rawChoice = AppStore.instance.getPref(`composer.choice.${sess.machineId}.${pid}`, '');
        if (rawChoice.length > 0) {
          try {
            const parsed = JSON.parse(rawChoice) as RememberedComposerChoice;
            if (parsed.runtimeMode !== undefined && parsed.runtimeMode.length > 0) {
              this.runtimeMode = clampRuntimeModeToCeiling(parsed.runtimeMode, this.maxRuntimeMode);
            }
          } catch {
            // Ignore malformed remembered choice
          }
        }
      }
    }
    const catKey = `${sess.machineId}:${sess.projectId}:${sess.isHer}`;
    if (this.catalogLoadedForKey !== catKey && sess.machineId.length > 0) {
      this.catalogLoadedForKey = catKey;
      this.fetchComposerCatalog(sess.machineId, sess.projectId, sess.isHer, sess.sessionId);
    }
  }

  private async fetchComposerCatalog(mid: string, projectId: string, isHer: boolean, forSid: string): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || mid.length === 0) {
      return;
    }
    try {
      const cat = await eng.getComposerCatalog(mid, projectId, isHer, false);
      if (this.sessionId !== forSid) {
        return;
      }
      this.catalog = cat;
      this.maxRuntimeMode = cat.maxRuntimeMode;
      if (this.selectedProviderId.length === 0) {
        this.selectedProviderId = cat.selectedProviderId;
      }
      const sessModelLabel = this.detail?.session?.model ?? '';
      if (this.selectedModelSlug.length === 0) {
        let matchedSlug = '';
        for (let p = 0; p < cat.providers.length; p++) {
          if (cat.providers[p].instanceId === this.selectedProviderId) {
            const models = cat.providers[p].models;
            for (let m = 0; m < models.length; m++) {
              if (
                models[m].slug === sessModelLabel ||
                models[m].name === sessModelLabel ||
                models[m].shortName === sessModelLabel
              ) {
                matchedSlug = models[m].slug;
                break;
              }
            }
            if (matchedSlug.length === 0 && cat.providers[p].defaultModelSlug.length > 0) {
              matchedSlug = cat.providers[p].defaultModelSlug;
            }
            break;
          }
        }
        this.selectedModelSlug = matchedSlug.length > 0 ? matchedSlug : cat.selectedModelSlug;
      }
      if (this.selectedEffort.length === 0) {
        this.selectedEffort = cat.selectedReasoningEffort;
      }
      const savedSessionMode = AppStore.instance.getPref(`session.runtimeMode.${forSid}`, '');
      if (!this.runtimeModeUserPicked && savedSessionMode.length === 0 && cat.defaultRuntimeMode.length > 0) {
        this.runtimeMode = clampRuntimeModeToCeiling(cat.defaultRuntimeMode, cat.maxRuntimeMode);
      } else {
        this.runtimeMode = clampRuntimeModeToCeiling(this.runtimeMode, cat.maxRuntimeMode);
      }
    } catch {
      // Offline machine uses cached world agents
    }
  }

  private loadDraftFromStore(sid: string): void {
    const d = AppStore.instance.getComposerDraft(sid);
    this.composerText = d.text;
    this.planMode = d.planMode;
    this.draftQuotes = d.quotes.slice();
    this.draftAttachments = d.attachments.slice();
    for (let i = 0; i < this.draftAttachments.length; i++) {
      this.ensureAttachmentThumb(this.draftAttachments[i]);
    }
  }

  private persistDraftToStore(): void {
    if (this.sessionId.length === 0) {
      return;
    }
    const draft: ComposerDraftDto = {
      text: this.composerText,
      planMode: this.planMode,
      quotes: this.draftQuotes.slice(),
      attachments: this.draftAttachments.slice(),
    };
    AppStore.instance.saveComposerDraft(this.sessionId, draft);
  }

  private schedulePreloadTranscriptImageThumbs(d: RichSessionDetailDto): void {
    if (this.thumbPreloadTimer >= 0) {
      clearTimeout(this.thumbPreloadTimer);
    }
    this.thumbPreloadTimer = setTimeout(() => {
      this.thumbPreloadTimer = -1;
      this.preloadTranscriptImageThumbs(d);
    }, 120);
  }

  private preloadTranscriptImageThumbs(d: RichSessionDetailDto): void {
    const start = Math.max(0, d.steps.length - 8);
    for (let i = start; i < d.steps.length; i++) {
      if (this.thumbInFlight.size >= 3) break;
      const st = d.steps[i];
      if (st.attachments.length > 0) {
        for (let a = 0; a < st.attachments.length; a++) {
          if (this.thumbInFlight.size >= 3) break;
          this.ensureAttachmentThumb(st.attachments[a]);
        }
      }
    }
  }

  private async decodeAndStoreThumb(sha: string, bytes: Uint8Array): Promise<void> {
    if (sha.length === 0 || bytes.byteLength === 0) {
      return;
    }
    try {
      const ab = bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength);
      const src = image.createImageSource(ab);
      const pm = await src.createPixelMap();
      const next: Record<string, image.PixelMap> = {};
      const keys = Object.keys(this.attachmentThumbMap);
      const keepFrom = Math.max(0, keys.length - 28);
      for (let i = keepFrom; i < keys.length; i++) {
        next[keys[i]] = this.attachmentThumbMap[keys[i]];
      }
      next[sha] = pm;
      this.attachmentThumbMap = next;
      this.attachmentThumbVersion += 1;
    } catch {
      // Unreadable raster image falls back to chip
    }
  }

  private ensureAttachmentThumb(att: AttachmentRefDto): void {
    const sha = att.blobSha256;
    if (
      sha.length === 0 ||
      !isRasterImagePathOrMime(att.name, att.mimeType) ||
      this.attachmentThumbMap[sha] !== undefined ||
      this.thumbInFlight.has(sha)
    ) {
      return;
    }
    const eng = AppStore.instance.getEngine();
    if (eng === null) {
      return;
    }
    this.thumbInFlight.add(sha);
    eng
      .downloadBlobBytes(this.effectiveMachineId(), this.sessionId, sha)
      .then((bytes: Uint8Array) => {
        return this.decodeAndStoreThumb(sha, bytes);
      })
      .catch(() => {})
      .finally(() => {
        this.thumbInFlight.delete(sha);
      });
  }

  private sessionTitle(): string {
    if (this.detail !== null && this.detail.session !== null && this.detail.session.title.length > 0) {
      return this.detail.session.title;
    }
    const list = AppStore.instance.world.sessions;
    for (let i = 0; i < list.length; i++) {
      if (list[i].sessionId === this.sessionId && list[i].title.length > 0) {
        return list[i].title;
      }
    }
    return sessionsL('Tasks');
  }

  private agentDisplayName(): string {
    if (this.detail !== null && this.detail.session !== null && this.detail.session.agentTitle.length > 0) {
      return this.detail.session.agentTitle;
    }
    return L('Agent');
  }

  private agentRawId(): string {
    if (this.selectedProviderId.length > 0) {
      return this.selectedProviderId;
    }
    if (this.detail !== null && this.detail.session !== null && this.detail.session.agent.length > 0) {
      return this.detail.session.agent;
    }
    return '';
  }

  private isSessionMachineOnline(sess: SessionTreeRowDto): boolean {
    const machines = AppStore.instance.world.machines;
    for (let i = 0; i < machines.length; i++) {
      if (machines[i].machineId === sess.machineId) {
        return machines[i].online || machines[i].local;
      }
    }
    if (this.detail !== null && this.detail.shareInfo.isSharedWithMe) {
      const eng = AppStore.instance.getEngine();
      if (eng !== null) {
        const shared = eng.getSharingOverview().sharedWithMe;
        for (let i = 0; i < shared.length; i++) {
          if (shared[i].sessionId === sess.sessionId) {
            return shared[i].machineOnline;
          }
        }
      }
    }
    return true;
  }

  private machineSupportsScreen(mid: string): boolean {
    const machines = AppStore.instance.world.machines;
    for (let i = 0; i < machines.length; i++) {
      if (machines[i].machineId === mid) {
        return machines[i].screenAvailable && (machines[i].online || machines[i].local);
      }
    }
    return false;
  }

  private openMachineRemoteDesktop(mid: string): void {
    const machines = AppStore.instance.world.machines;
    for (let i = 0; i < machines.length; i++) {
      if (machines[i].machineId === mid) {
        const isLinux = machines[i].platform.toLowerCase().includes('linux');
        AppStore.instance.openRemoteDesktopWithAuth(machines[i].machineId, machines[i].name, isLinux);
        return;
      }
    }
  }

  private sessionTurnCount(): number {
    const list = AppStore.instance.world.sessions;
    for (let i = 0; i < list.length; i++) {
      if (list[i].sessionId === this.sessionId && list[i].turnCount > 0) {
        return list[i].turnCount;
      }
    }
    let maxTurn = 0;
    if (this.detail !== null) {
      for (let i = 0; i < this.detail.steps.length; i++) {
        if (this.detail.steps[i].turn > maxTurn) {
          maxTurn = this.detail.steps[i].turn;
        }
      }
    }
    return maxTurn;
  }

  private currentTurnStartedAtSec(): number {
    const list = AppStore.instance.world.sessions;
    for (let i = 0; i < list.length; i++) {
      if (list[i].sessionId === this.sessionId && list[i].turnStartedAtSec > 0) {
        return list[i].turnStartedAtSec;
      }
    }
    if (this.detail !== null) {
      for (let i = this.detail.steps.length - 1; i >= 0; i--) {
        if (this.detail.steps[i].kind === 'turn' && this.detail.steps[i].atSec > 0) {
          return this.detail.steps[i].atSec;
        }
      }
    }
    return 0;
  }

  private sessionHasChanges(sess: SessionTreeRowDto): boolean {
    return sess.filesChanged > 0 || sess.insertions > 0 || sess.deletions > 0;
  }

  private shouldShowGitCapsule(): boolean {
    if (this.detail === null || this.detail.session === null) {
      return false;
    }
    const sess = this.detail.session;
    return (
      !this.isObserverOnly() &&
      !sess.isHer &&
      !this.isSessionRunning() &&
      this.detail.pendingRequests.length === 0 &&
      this.detail.steps.length > 0 &&
      (sess.branch.length > 0 || sess.gitPrNumber > 0 || this.sessionHasChanges(sess))
    );
  }

  private isSessionRunning(): boolean {
    if (this.detail === null || this.detail.session === null) {
      return false;
    }
    return this.detail.session.isActive || this.detail.session.status === 'running';
  }

  private hasPendingMigration(): boolean {
    if (this.pendingMigrationPref.length > 0) {
      return true;
    }
    if (this.detail !== null && this.detail.session !== null && this.detail.session.status === 'migrating') {
      return true;
    }
    return false;
  }

  private migrationBannerJob(): SessionMigrationJobState | null {
    const job = AppStore.instance.migrationJobFor(this.sessionId);
    if (job === null || job.phase === 'completed' || job.phase === 'cancelled') {
      return null;
    }
    return job;
  }

  private migrationJobPercent(job: SessionMigrationJobState): number {
    if (job.phase === 'transferring' && job.bytesTotal > 0) {
      return Math.min(99, Math.max(1, Math.round((job.bytesTransferred / Math.max(1, job.bytesTotal)) * 100)));
    }
    return Math.min(92, Math.max(5, Math.round(job.progressPercent)));
  }

  private migrationPhaseLabel(job: SessionMigrationJobState): string {
    if (job.phase === 'waiting') {
      return L('Waiting for current reply to finish…');
    }
    if (job.phase === 'transferring') {
      return L('Transferring · %lld%%', this.migrationJobPercent(job));
    }
    if (job.phase === 'restoring' || job.phase === 'finalizing') {
      return L('Restoring workspace…');
    }
    if (job.phase === 'preparing') {
      return L('Preparing workspace changes…');
    }
    if (job.phase === 'needs_decision') {
      return L('Requires your attention');
    }
    return L('Moving…');
  }

  @Builder
  renderSessionMigrationBanner(job: SessionMigrationJobState) {
    ListItem() {
      Column({ space: 8 }) {
        if (job.phase === 'failed') {
          Row({ space: 8 }) {
            HermeshSymbol({
              name: 'exclamationmark.triangle.fill',
              sizeVp: 15,
              color: this.palette.danger,
            })
            Text(L('Moving failed'))
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.danger)
              .layoutWeight(1)
            Text(L('Dismiss'))
              .fontSize(12.5)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.inkSecondary)
              .onClick(() => {
                AppStore.instance.clearMigrationJob(this.sessionId);
              })
          }
          .width('100%')

          if (job.error.length > 0) {
            Text(job.error)
              .fontSize(12)
              .fontColor(this.palette.inkSecondary)
              .width('100%')
          }

          Row({ space: 10 }) {
            Button(L('Retry'))
              .layoutWeight(1)
              .height(34)
              .fontSize(12.5)
              .fontWeight(FontWeight.Bold)
              .buttonStyle(ButtonStyleMode.EMPHASIZED)
              .backgroundColor(this.palette.brandAccent)
              .fontColor($r('app.color.fixed_light_content'))
              .borderRadius(9)
              .onClick(() => {
                AppStore.instance.clearMigrationJob(this.sessionId);
                this.openMigrateSessionSheet();
              })
            Button(L('Dismiss'))
              .layoutWeight(1)
              .height(34)
              .fontSize(12.5)
              .buttonStyle(ButtonStyleMode.NORMAL)
              .backgroundColor(this.palette.surfaceElevated)
              .fontColor(this.palette.ink)
              .borderRadius(9)
              .onClick(() => {
                AppStore.instance.clearMigrationJob(this.sessionId);
              })
          }
          .width('100%')
        } else {
          Row({ space: 10 }) {
            LoadingProgress()
              .width(16)
              .height(16)
              .color(this.palette.brandAccent)
            Column({ space: 2 }) {
              Text(L('Moving to “%@”', job.targetMachineName.length > 0 ? job.targetMachineName : job.targetMachineId))
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.ink)
              Text(this.migrationPhaseLabel(job))
                .fontSize(11.5)
                .fontColor(this.palette.inkSecondary)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            if (job.phase === 'needs_decision') {
              Text(L('Resume'))
                .fontSize(12.5)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette.brandAccent)
                .onClick(() => {
                  this.openMigrateSessionSheet();
                })
            } else {
              Text(L('Cancel'))
                .fontSize(12.5)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette.danger)
                .onClick(() => {
                  this.abortStuckMigration();
                })
            }
          }
          .width('100%')
        }
      }
      .width('100%')
      .padding(12)
      .backgroundColor(job.phase === 'failed' ? this.palette.dangerSoft : this.palette.warningSoft)
      .borderRadius(10)
      .border({ width: 0.5, color: job.phase === 'failed' ? this.palette.danger : this.palette.warning })
    }
  }

  private bottomLabel(): string {
    const kind = this.detail?.pendingRequests[0]?.kind;
    if (kind === 'question') return L('Back to question');
    if (kind === 'plan_review') return L('Back to plan');
    const count = this.detail?.queuedRuns.length ?? 0;
    return count > 0 ? L('%lld queued', count) : '';
  }

  private isSharedSession(): boolean {
    return this.detail !== null && this.detail.shareInfo.isSharedWithMe;
  }

  private isCollaborator(): boolean {
    return this.isSharedSession() && this.detail!.shareInfo.myRole === 'collaborator';
  }

  private isCollaboratorOffline(): boolean {
    return this.isCollaborator() && !this.detail!.shareInfo.ownerOnline;
  }

  private isObserverOnly(): boolean {
    if (this.detail === null) {
      return false;
    }
    return this.detail.shareInfo.isSharedWithMe && this.detail.shareInfo.myRole === 'observer';
  }

  private myAnswerWaitsForPendingRequest(): boolean {
    if (this.detail === null || this.detail.pendingRequests.length === 0) {
      return false;
    }
    const reqId = this.detail.pendingRequests[0].requestId;
    const me = AppStore.instance.world.status.ownerId;
    if (reqId.length === 0 || me.length === 0) {
      return false;
    }
    for (let i = 0; i < this.detail.proposals.length; i++) {
      const p = this.detail.proposals[i];
      if (p.status === 'pending' && p.requestId === reqId && p.authorId === me) {
        return true;
      }
    }
    return false;
  }

  private answersReadOnly(): boolean {
    return this.isSharedSession() && (!this.isCollaborator() || this.myAnswerWaitsForPendingRequest());
  }

  private editingProposalTarget(): MessageProposalDto | null {
    if (this.editingProposalId.length === 0 || this.detail === null) {
      return null;
    }
    for (let i = 0; i < this.detail.proposals.length; i++) {
      const p = this.detail.proposals[i];
      if (p.proposalId === this.editingProposalId && p.status === 'pending') {
        return p;
      }
    }
    return null;
  }

  private startEditingProposalInComposer(prop: MessageProposalDto): void {
    this.editingProposalId = prop.proposalId;
    this.editingProposalRevision = prop.revision;
    this.editingProposalText = prop.text;
    this.composerText = prop.text;
    this.draftAttachments = prop.attachments.slice();
    this.draftQuotes = prop.quotes.slice();
    this.expandedProposalId = '';
    this.draftAttachments.forEach((a: AttachmentRefDto) => this.ensureAttachmentThumb(a));
  }

  private cancelEditingProposalInComposer(): void {
    this.editingProposalId = '';
    this.editingProposalRevision = 0;
    this.editingProposalText = '';
    this.composerText = '';
    this.draftAttachments = [];
    this.draftQuotes = [];
  }

  private isStepExpanded(id: string): boolean {
    return this.expandedStepIds.includes(id);
  }

  private toggleStepExpanded(id: string): void {
    this.noteInteraction();
    if (this.expandedStepIds.includes(id)) {
      this.expandedStepIds = this.expandedStepIds.filter((x: string) => x !== id);
    } else {
      const next = this.expandedStepIds.slice();
      next.push(id);
      this.expandedStepIds = next;
    }
  }

  private isMigrationSynced(stepId: string): boolean {
    return this.syncedMigrationStepIds.includes(stepId);
  }

  // --- Navigation, Header More Menu & Sheet Openers ---

  private openSessionInfoSheet(): void {
    this.moreMenuOpen = false;
    this.noteInteraction();
    const s = createSheetEntry('SessionInfo', this.sessionId, this.effectiveMachineId());
    s.sessionId = this.sessionId;
    AppStore.instance.openSheet(s);
  }

  private openSessionChangesSheet(turn: number): void {
    this.moreMenuOpen = false;
    this.gitPopoverOpen = false;
    this.gitActionsExpanded = false;
    this.failureDetailsExpanded = false;
    this.noteInteraction();
    if (this.sideWide) {
      this.openWideSidePanel('changes', turn);
      return;
    }
    const s = createSheetEntry('SessionChanges', this.sessionId, this.effectiveMachineId());
    s.sessionId = this.sessionId;
    s.turn = turn;
    AppStore.instance.openSheet(s);
  }

  private openShareWhoSheet(): void {
    this.moreMenuOpen = false;
    this.noteInteraction();
    const s = createSheetEntry('ShareWho', this.sessionId, this.effectiveMachineId());
    s.sessionId = this.sessionId;
    s.flag = true;
    AppStore.instance.openSheet(s);
  }

  private openCollaborateInviteSheet(): void {
    this.moreMenuOpen = false;
    this.noteInteraction();
    const s = createSheetEntry('Share', this.sessionId, this.effectiveMachineId());
    s.sessionId = this.sessionId;
    AppStore.instance.openSheet(s);
  }

  private openPublishWebSheet(): void {
    this.moreMenuOpen = false;
    this.noteInteraction();
    const s = createSheetEntry('Publish', this.sessionId, this.effectiveMachineId());
    s.sessionId = this.sessionId;
    AppStore.instance.openSheet(s);
  }

  private openMigrateSessionSheet(): void {
    this.moreMenuOpen = false;
    this.noteInteraction();
    const firstTarget =
      this.detail !== null && this.detail.migrationTargets.length > 0
        ? this.detail.migrationTargets[0].machineId
        : '';
    const s = createSheetEntry('MigrateSession', this.sessionId, firstTarget);
    s.sessionId = this.sessionId;
    s.extra = firstTarget;
    AppStore.instance.openSheet(s);
  }

  private pushFolderRoute(dir: string = ''): void {
    this.moreMenuOpen = false;
    this.noteInteraction();
    if (this.sideWide) {
      if (dir.length > 0) {
        this.revealPathInSideTree(`${dir}/_`);
      }
      this.openWideSidePanel('files');
      return;
    }
    const r = createRouteEntry('SessionFolder', dir, this.effectiveMachineId());
    r.sessionId = this.sessionId;
    r.path = dir;
    AppStore.instance.pushRoute(r);
  }

  private pushFileRoute(path: string, turnRunId: string, line: number = 0, endLine: number = 0): void {
    this.noteInteraction();
    if (this.sideWide) {
      this.openSideTab(
        buildSidePanelTab({
          kind: 'file',
          path,
          turnId: turnRunId,
          line,
          endLine: endLine > 0 ? endLine : line,
        })
      );
      return;
    }
    const r = createRouteEntry('SessionFile', path, this.effectiveMachineId());
    r.sessionId = this.sessionId;
    r.turnId = turnRunId;
    r.path = path;
    r.line = line;
    r.endLine = endLine > 0 ? endLine : line;
    AppStore.instance.pushRoute(r);
  }

  private showImages(attachments: AttachmentRefDto[], selected: AttachmentRefDto): void {
    this.galleryItems = attachments.filter((a: AttachmentRefDto) =>
      isRasterImagePathOrMime(a.name, a.mimeType))
      .map((a: AttachmentRefDto): LightboxItem => {
        return { path: a.name, sha: a.blobSha256, uri: '' };
      });
    this.galleryIndex = Math.max(0, this.galleryItems.findIndex((item: LightboxItem) => item.sha === selected.blobSha256));
    this.galleryOpen = true;
  }

  @Builder
  gallery() {
    ImageLightbox({
      items: this.galleryItems, start: this.galleryIndex, machineId: this.effectiveMachineId(), sessionId: this.sessionId,
      close: () => { this.galleryOpen = false; }
    })
  }

  private pushAttachmentRoute(att: AttachmentRefDto): void {
    this.noteInteraction();
    if (this.sideWide) {
      this.openSideTab(buildSidePanelTab({ kind: 'attachment', attachment: att }));
      return;
    }
    const r = createRouteEntry('SessionAttachment', att.blobSha256, this.effectiveMachineId());
    r.sessionId = this.sessionId;
    r.attachmentBlobSha256 = att.blobSha256;
    r.attachmentName = att.name;
    r.attachmentMimeType = att.mimeType;
    r.attachmentSizeBytes = att.sizeBytes;
    AppStore.instance.pushRoute(r);
  }

  private async toggleSessionPinnedFromMenu(): Promise<void> {
    this.moreMenuOpen = false;
    const eng = AppStore.instance.getEngine();
    const sess = this.detail?.session ?? null;
    if (eng === null || sess === null || this.actionModalBusy) return;
    this.actionModalBusy = true;
    try {
      await eng.setSessionPinned(this.effectiveMachineId(), this.sessionId, !sess.pinned);
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.actionModalBusy = false;
    }
  }

  private openInlineRenameModal(): void {
    this.moreMenuOpen = false;
    this.renameDraft = this.sessionTitle();
    this.renameModalOpen = true;
  }

  private async commitRenameSession(): Promise<void> {
    const eng = AppStore.instance.getEngine();
    const clean = this.renameDraft.trim();
    if (eng === null || clean.length === 0 || this.actionModalBusy) return;
    this.actionModalBusy = true;
    try {
      await eng.updateSessionConfig(this.effectiveMachineId(), this.sessionId, clean);
      this.renameModalOpen = false;
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.actionModalBusy = false;
    }
  }

  private async forkWholeSessionFromMenu(): Promise<void> {
    this.moreMenuOpen = false;
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.actionModalBusy) return;
    const turn = Math.max(1, this.sessionTurnCount());
    this.actionModalBusy = true;
    try {
      const mid = this.effectiveMachineId();
      const newId = await eng.forkFromTurn(mid, this.sessionId, turn, '');
      if (newId.length > 0) {
        AppStore.instance.openSessionById(newId, mid);
      }
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.actionModalBusy = false;
    }
  }

  private async beginArchiveFromMenu(): Promise<void> {
    this.moreMenuOpen = false;
    const eng = AppStore.instance.getEngine();
    const sess = this.detail?.session ?? null;
    if (eng === null || sess === null || this.actionModalBusy) return;
    const mid = this.effectiveMachineId();
    if (sess.status === 'archived') {
      this.actionModalBusy = true;
      try {
        await eng.archiveSessionTree(mid, this.sessionId, false);
        const title = this.sessionTitle();
        AppStore.instance.showToast(archiveToastText(title, false, 0, false), () => {
          const e = AppStore.instance.getEngine();
          if (e !== null) e.archiveSessionTree(mid, this.sessionId, true, 6, []).catch(() => {});
        });
      } catch (err) {
        AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
      } finally {
        this.actionModalBusy = false;
      }
      return;
    }
    this.actionModalBusy = true;
    try {
      const chk = await eng.checkSessionArchive(mid, this.sessionId);
      const childCount = Math.max(chk.childCount, this.detail?.session?.childCount ?? 0);
      if (chk.hasWarning || chk.uncommittedFiles > 0 || chk.localFiles.length > 0 || chk.childCount > 0) {
        this.archiveCheck = chk;
        this.archiveModalOpen = true;
      } else {
        await this.commitArchiveSession([], childCount, false);
      }
    } catch {
      await this.commitArchiveSession([], 0, false);
    } finally {
      this.actionModalBusy = false;
    }
  }

  private async commitArchiveSession(deleteFiles: Array<string>, childCount: number, keeps: boolean): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    const mid = this.effectiveMachineId();
    const sid = this.sessionId;
    const title = this.sessionTitle();
    try {
      const applied = await eng.archiveSessionTree(mid, sid, true, 6, deleteFiles);
      this.archiveModalOpen = false;
      const undo = () => {
        const e = AppStore.instance.getEngine();
        if (e !== null) {
          e.archiveSessionTree(mid, sid, false).catch(() => hilog.warn(0, 'Hermesh', 'Undo archive failed'));
        }
      };
      AppStore.instance.showToast(archiveToastText(title, true, childCount, keeps), undo);
      if (applied === 'workspace_kept') {
        AppStore.instance.showToast(archiveKeptToastText(title, childCount), undo);
      }
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    }
  }

  private async commitDeleteSessionFromMenu(): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.actionModalBusy) return;
    this.actionModalBusy = true;
    try {
      await eng.deleteSession(this.effectiveMachineId(), this.sessionId);
      this.deleteModalOpen = false;
      AppStore.instance.closeSession();
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.actionModalBusy = false;
    }
  }

  private async commitRemoveThisShare(): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.actionModalBusy) return;
    this.actionModalBusy = true;
    try {
      const overview = eng.getSharingOverview();
      let targetShareId = '';
      for (let i = 0; i < overview.sharedWithMe.length; i++) {
        if (overview.sharedWithMe[i].sessionId === this.sessionId) {
          targetShareId = overview.sharedWithMe[i].shareId;
          break;
        }
      }
      if (targetShareId.length > 0) {
        await eng.leaveSharedSession(targetShareId);
      }
      AppStore.instance.clearComposerDraft(this.sessionId);
      this.removeShareModalOpen = false;
      AppStore.instance.showToast(L('Removed the share'));
      AppStore.instance.closeSession();
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.actionModalBusy = false;
    }
  }

  private async sendQuickPrompt(promptText: string): Promise<void> {
    this.gitPopoverOpen = false;
    const eng = AppStore.instance.getEngine();
    const clean = promptText.trim();
    if (eng === null || clean.length === 0) return;
    this.noteInteraction();
    try {
      await eng.sendRichMessage(
        this.effectiveMachineId(),
        this.sessionId,
        clean,
        [],
        [],
        'code',
        this.runtimeMode
      );
      this.resumeTail();
      setTimeout(() => {
        if (this.followEnd && !this.hasInlinePrompt()) this.scrollToTranscriptEnd(true);
      }, 60);
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    }
  }

  // --- Earlier Pagination, Migration Abort & Sync Ignored Files ---

  private visibleSteps(): Array<RichTranscriptStepDto> {
    if (this.detail === null) return [];
    const steps = this.detail.steps;
    if (steps.length <= this.visibleStepLimit) return steps;
    return steps.slice(steps.length - this.visibleStepLimit);
  }

  private hasMoreVisibleOrRemoteEarlier(): boolean {
    if (this.detail === null) return false;
    return this.detail.steps.length > this.visibleStepLimit || this.detail.hasEarlierItems;
  }

  private async loadEarlierMessages(): Promise<void> {
    if (this.detail === null) return;
    const beforeVisible = this.visibleSteps();
    const anchorStepId = this.firstVisibleStepId.length > 0
      ? this.firstVisibleStepId
      : (beforeVisible.length > 0 ? beforeVisible[0].id : '');
    const offset = this.anchorOffset(anchorStepId);
    if (this.detail.steps.length > this.visibleStepLimit) {
      this.followEnd = false;
      this.visibleStepLimit += 24;
      this.restoreStepScrollAnchor(anchorStepId, offset);
      return;
    }
    if (!this.detail.hasEarlierItems || this.loadingEarlier) {
      return;
    }
    const eng = AppStore.instance.getEngine();
    if (eng === null) {
      return;
    }
    this.loadingEarlier = true;
    this.followEnd = false;
    this.noteInteraction();
    try {
      const sid = this.sessionId;
      const updated = await eng.loadRichSessionDetail(
        this.effectiveMachineId(), sid, this.detail.earliestItemSeq, this.detail
      );
      if (this.sessionId !== sid || this.followEnd || this.detail === null) return;
      this.visibleStepLimit = updated.steps.length;
      this.detail = preserveHistory(updated, this.detail);
      this.restoreStepScrollAnchor(anchorStepId, offset);
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.loadingEarlier = false;
    }
  }

  private async abortStuckMigration(): Promise<void> {
    if (this.abortingMigration) {
      return;
    }
    const eng = AppStore.instance.getEngine();
    if (eng === null) {
      return;
    }
    this.abortingMigration = true;
    try {
      await eng.abortPendingMigration(
        this.effectiveMachineId(),
        this.sessionId,
        this.pendingMigrationPref.length > 0 ? this.pendingMigrationPref : undefined
      );
      AppStore.instance.setPref(`pendingMigration.${this.sessionId}`, '');
      this.pendingMigrationPref = '';
      AppStore.instance.clearMigrationJob(this.sessionId);
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.abortingMigration = false;
    }
  }

  private async syncMigrationFilesForStep(step: RichTranscriptStepDto): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.syncingMigrationStepId.length > 0) {
      return;
    }
    this.syncingMigrationStepId = step.id;
    try {
      await eng.syncIgnoredMigrationFiles(
        this.effectiveMachineId(),
        this.sessionId,
        step.migrationFromMachineId,
        step.migrationFromSessionId
      );
      const next = this.syncedMigrationStepIds.slice();
      next.push(step.id);
      this.syncedMigrationStepIds = next;
      AppStore.instance.showToast(L('Synced local files'));
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.syncingMigrationStepId = '';
    }
  }

  // --- Quoting & Scroll-to-Quoted-Step ---

  private transcriptHeaderCount(): number {
    if (this.detail === null) {
      return 0;
    }
    let count = 1; // Status bar and toolbar spacer.
    if (this.hasMoreVisibleOrRemoteEarlier()) count += 1;
    if ((this.migrationJobsVersion >= 0 && this.migrationBannerJob() !== null) || this.hasPendingMigration()) count += 1;
    if (this.detail.session !== null && this.detail.session.status === 'archived') count += 1;
    return count;
  }

  private transcriptTrailingCount(): number {
    const d = this.detail;
    if (d === null) {
      return 0;
    }
    let count = 0;
    if (
      d.pendingRequests.length > 0 &&
      (d.pendingRequests[0].kind === 'question' || d.pendingRequests[0].kind === 'plan_review')
    ) {
      count += 1;
    }
    if (
      this.todoSpineWindow() !== null ||
      this.isSessionRunning() ||
      d.reasoningText.length > 0 ||
      d.activeBackgroundCount > 0 ||
      d.transientRetry !== null
    ) {
      count += 1;
    }
    if (d.failedWorkspaceSwitch !== null || d.sessionFailure !== null) {
      count += 1;
    }
    if (this.shouldShowGitCapsule()) {
      count += 1;
    }
    if (d.queuedRuns.length > 0 || d.queuePaused) {
      count += 1;
    }
    return count;
  }

  private markTexts(step: RichTranscriptStepDto): string[] {
    return this.draftQuotes.filter((q: MessageQuoteDto) => q.mark && q.itemId === step.itemId)
      .map((q: MessageQuoteDto) => q.text);
  }

  private composerEditMenu(): EditMenuOptions {
    const clearId = TextMenuItemId.of('session_composer_clear');
    return {
      onCreateMenu: (items: TextMenuItem[]): TextMenuItem[] => {
        if (this.composerText.length === 0) return items;
        const clearItem: TextMenuItem = { id: clearId, content: L('Clear') };
        return [clearItem, ...items];
      },
      onMenuItemClick: (item: TextMenuItem, _range: TextRange): boolean => {
        if (!item.id.equals(clearId)) return false;
        try {
          if (this.composerText.length > 0) {
            this.composerAreaController.deleteText({ start: 0, end: this.composerText.length });
          }
        } catch {
          // Fall back to clearing the bound composer text below
        }
        this.composerText = '';
        this.persistDraftToStore();
        return true;
      },
    };
  }

  private canQuoteInSession(): boolean {
    if (this.isObserverOnly() || this.detail === null || this.detail.session === null) {
      return false;
    }
    if (this.detail.session.status === 'archived') {
      return false;
    }
    const mid = this.effectiveMachineId();
    const m = AppStore.instance.world.machines.find((x: MachineDto) => x.machineId === mid);
    if (m !== undefined && m.abilities.length > 0 && !m.abilities.includes('session_quotes')) {
      return false;
    }
    return true;
  }

  private userSelectionMenu(step: RichTranscriptStepDto): EditMenuOptions {
    const reply = TextMenuItemId.of('user_reply');
    const mark = TextMenuItemId.of('user_mark');
    const aside = TextMenuItemId.of('user_aside');
    return {
      onCreateMenu: (items: TextMenuItem[]): TextMenuItem[] => {
        const out: TextMenuItem[] = [];
        if (this.canQuoteInSession()) {
          out.push({ id: reply, content: L('Reply') });
          out.push({ id: mark, content: L('Mark') });
        }
        if (!this.showingSide && this.sideInfo !== null && !this.sideInfo.archived) {
          out.push({ id: aside, content: L('Ask Aside') });
        }
        return [...out, ...items];
      },
      onMenuItemClick: (item: TextMenuItem, range: TextRange): boolean => {
        if (!item.id.equals(mark) && !item.id.equals(reply) && !item.id.equals(aside)) return false;
        const text = step.text.slice(range.start ?? 0, range.end ?? step.text.length).trim();
        if (!text) return true;
        if (item.id.equals(aside)) {
          if (!this.showingSide && this.sideInfo !== null && !this.sideInfo.archived) {
            this.askAside(step, text);
          }
          return true;
        }
        if (this.canQuoteInSession()) {
          this.handleQuoteSelection(step, text, item.id.equals(mark), step.isMine);
        }
        return true;
      },
    };
  }

  private scrollToQuotedItem(itemId: string, text: string = ''): void {
    if (this.detail === null || itemId.length === 0) {
      return;
    }
    this.noteInteraction();
    const steps = this.detail.steps;
    let foundIdx = -1;
    let matchedKey = itemId;
    for (let i = 0; i < steps.length; i++) {
      const st = steps[i];
      if (st.itemId === itemId || st.seq === itemId || st.id === itemId) {
        foundIdx = i;
        matchedKey = st.id;
        break;
      }
    }
    if (foundIdx >= 0) {
      const target = steps[foundIdx];
      const expansion = 'up-' + target.id;
      if (target.kind === 'user' && !this.isStepExpanded(expansion)) {
        this.toggleStepExpanded(expansion);
      }
      this.visibleStepLimit = Math.max(this.visibleStepLimit, steps.length - foundIdx);
      const listIndex = this.transcriptHeaderCount() + foundIdx - Math.max(0, steps.length - this.visibleStepLimit);
      this.followEnd = false;
      setTimeout(() => {
        try {
          this.listScroller.scrollToIndex(listIndex, true, ScrollAlign.CENTER);
        } catch {
          // Scroller may not be attached
        }
      }, 0);
      this.flashedText = text;
      this.flashedItemId = matchedKey;
      setTimeout(() => {
        if (this.flashedItemId === matchedKey) {
          this.flashedItemId = '';
        }
      }, 1800);
    } else {
      AppStore.instance.showToast(L('The message this replies to isn’t here anymore'));
    }
  }

  private bringToMain(step: RichTranscriptStepDto, text: string): void {
    if (!text.trim() || this.sideInfo?.archived) return;
    if (step.kind === 'user') {
      this.composerText = this.composerText ? this.composerText + '\n' + text : text;
    } else {
      const quote = sideAnswerQuote(step.itemId, text, text !== step.text);
      this.draftQuotes = [...this.draftQuotes, quote];
    }
    this.persistDraftToStore();
    if (!this.sideWide) this.showingSide = false;
  }

  private askAside(step: RichTranscriptStepDto, text: string): void {
    if (this.sideInfo?.archived || !this.openSide()) return;
    const key = this.sessionId + ':side';
    const draft = AppStore.instance.getComposerDraft(key);
    const quote: MessageQuoteDto = {
      itemId: step.itemId, text: text, own: step.isMine, partial: text !== step.text, note: '', mark: false,
    };
    draft.quotes = [...draft.quotes, quote];
    AppStore.instance.saveComposerDraft(key, draft);
    this.sideQuoteVersion += 1;
  }

  private handleQuoteSelection(step: RichTranscriptStepDto, selectedText: string, annotate: boolean, own: boolean): void {
    const clean = selectedText.trim();
    if (clean.length === 0) {
      return;
    }
    this.noteInteraction();
    const refId = step.itemId.length > 0 ? step.itemId : step.seq.length > 0 ? step.seq : step.id;
    const isPartial = clean !== step.text.trim();
    const quote: MessageQuoteDto = {
      itemId: refId,
      own: own,
      text: clean,
      partial: isPartial,
      note: '',
      mark: annotate,
    };
    if (annotate) {
      this.markTargetQuote = quote;
      this.markEditIndex = -1;
      this.markNoteDraft = '';
      this.markModalOpen = true;
    } else {
      const next = this.draftQuotes.slice();
      next.push(quote);
      this.draftQuotes = next;
      this.persistDraftToStore();
    }
  }

  private openEditQuoteNote(idx: number): void {
    if (idx < 0 || idx >= this.draftQuotes.length) {
      return;
    }
    const existing = this.draftQuotes[idx];
    this.markTargetQuote = existing;
    this.markEditIndex = idx;
    this.markNoteDraft = existing.note;
    this.markModalOpen = true;
  }

  private saveMarkModal(): void {
    if (this.markTargetQuote === null) {
      this.markModalOpen = false;
      return;
    }
    const updated: MessageQuoteDto = {
      itemId: this.markTargetQuote.itemId,
      own: this.markTargetQuote.own,
      text: this.markTargetQuote.text,
      partial: this.markTargetQuote.partial,
      note: this.markNoteDraft.trim(),
      mark: true,
      side: this.markTargetQuote.side,
    };
    const next = this.draftQuotes.slice();
    if (this.markEditIndex >= 0 && this.markEditIndex < next.length) {
      next[this.markEditIndex] = updated;
    } else {
      next.push(updated);
    }
    this.draftQuotes = next;
    this.markModalOpen = false;
    this.markTargetQuote = null;
    this.markEditIndex = -1;
    this.markNoteDraft = '';
    this.persistDraftToStore();
  }

  private removeDraftQuoteAt(idx: number): void {
    const next: Array<MessageQuoteDto> = [];
    for (let i = 0; i < this.draftQuotes.length; i++) {
      if (i !== idx) {
        next.push(this.draftQuotes[i]);
      }
    }
    this.draftQuotes = next;
    if (this.draftQuotes.length < 2) {
      this.quotesListExpanded = false;
    }
    this.persistDraftToStore();
  }

  // --- Inline Tool Expansion & Automatic On-Demand Full Blob Download ---

  private isToolExpandable(tc: ToolCallDetailDto): boolean {
    const denied = tc.decision === 'deny';
    return (
      denied ||
      tc.input.length > 0 ||
      tc.output.length > 0 ||
      tc.diff.length > 0 ||
      tc.inputBlobSha256.length > 0 ||
      tc.outputBlobSha256.length > 0
    );
  }

  private isToolExpanded(callId: string): boolean {
    return this.expandedToolIds.includes(callId);
  }

  private toggleToolInlineExpanded(tc: ToolCallDetailDto): void {
    if (!this.isToolExpandable(tc)) {
      return;
    }
    this.noteInteraction();
    if (this.expandedToolIds.includes(tc.callId)) {
      this.expandedToolIds = this.expandedToolIds.filter((id: string) => id !== tc.callId);
      return;
    }
    const next = this.expandedToolIds.slice();
    next.push(tc.callId);
    this.expandedToolIds = next;
    if (tc.inputTruncated && tc.inputBlobSha256.length > 0) {
      this.fetchToolBlobIfNeeded(tc.callId, tc.inputBlobSha256, true);
    }
    if (tc.decision !== 'deny' && tc.outputTruncated && tc.outputBlobSha256.length > 0) {
      this.fetchToolBlobIfNeeded(tc.callId, tc.outputBlobSha256, false);
    }
  }

  private async fetchToolBlobIfNeeded(callId: string, sha: string, isInput: boolean): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || sha.length === 0) {
      return;
    }
    const key = `${isInput ? 'in' : 'out'}:${callId}`;
    if (this.toolBlobLoadingIds.includes(key)) {
      return;
    }
    if (isInput && this.toolFullInputMap[callId] !== undefined) {
      return;
    }
    if (!isInput && this.toolFullOutputMap[callId] !== undefined) {
      return;
    }
    const nextLoading = this.toolBlobLoadingIds.slice();
    nextLoading.push(key);
    this.toolBlobLoadingIds = nextLoading;
    const targetSid = this.sessionId;
    try {
      const bytes = await eng.downloadBlobBytes(this.effectiveMachineId(), targetSid, sha);
      if (this.sessionId !== targetSid) {
        return;
      }
      const dec = new util.TextDecoder('utf-8');
      const text = dec.decodeToString(bytes);
      if (isInput) {
        const nextIn: Record<string, string> = {};
        const inKeys = Object.keys(this.toolFullInputMap);
        for (let i = 0; i < inKeys.length; i++) {
          nextIn[inKeys[i]] = this.toolFullInputMap[inKeys[i]];
        }
        nextIn[callId] = text;
        this.toolFullInputMap = nextIn;
      } else {
        const nextOut: Record<string, string> = {};
        const outKeys = Object.keys(this.toolFullOutputMap);
        for (let i = 0; i < outKeys.length; i++) {
          nextOut[outKeys[i]] = this.toolFullOutputMap[outKeys[i]];
        }
        nextOut[callId] = text;
        this.toolFullOutputMap = nextOut;
      }
    } catch {
      if (this.sessionId === targetSid && !this.toolBlobFailedIds.includes(key)) {
        const nextFailed = this.toolBlobFailedIds.slice();
        nextFailed.push(key);
        this.toolBlobFailedIds = nextFailed;
      }
    } finally {
      this.toolBlobLoadingIds = this.toolBlobLoadingIds.filter((x: string) => x !== key);
    }
  }

  private resolvedToolInputText(tc: ToolCallDetailDto): string {
    const full = this.toolFullInputMap[tc.callId];
    const base = full !== undefined && full.length > 0 ? full : tc.input;
    const failed = this.toolBlobFailedIds.includes(`in:${tc.callId}`);
    if (base.length === 0) {
      return failed ? L('… (the rest can’t be read now)') : '';
    }
    if (failed) {
      return `${base}\n${L('… (the rest can’t be read now)')}`;
    }
    if (tc.inputTruncated && tc.inputBlobSha256.length === 0 && full === undefined) {
      return `${base}\n${L('… (truncated)')}`;
    }
    return base;
  }

  private resolvedToolOutputText(tc: ToolCallDetailDto): string {
    if (tc.decision === 'deny') {
      return tc.output.trim().length > 0 ? tc.output : L('Denied');
    }
    const full = this.toolFullOutputMap[tc.callId];
    const base = full !== undefined && full.length > 0 ? full : tc.output;
    const failed = this.toolBlobFailedIds.includes(`out:${tc.callId}`);
    if (base.length === 0) {
      return failed ? L('… (the rest can’t be read now)') : '';
    }
    if (failed) {
      return `${base}\n${L('… (the rest can’t be read now)')}`;
    }
    if (tc.outputTruncated && tc.outputBlobSha256.length === 0 && full === undefined) {
      return `${base}\n${L('… (truncated)')}`;
    }
    return base;
  }

  private isToolBodyLoading(tc: ToolCallDetailDto): boolean {
    return (
      this.toolBlobLoadingIds.includes(`in:${tc.callId}`) ||
      this.toolBlobLoadingIds.includes(`out:${tc.callId}`)
    );
  }

  // --- Rewind & Fork From Turn ---

  private rewindableUserTurns(): Array<RichTranscriptStepDto> {
    const out: Array<RichTranscriptStepDto> = [];
    if (this.detail === null) return out;
    for (let i = this.detail.steps.length - 1; i >= 0; i--) {
      const st = this.detail.steps[i];
      if (st.kind === 'user' && st.turn > 0) {
        out.push(st);
      }
    }
    return out;
  }

  private checkpointForTurn(turn: number): string {
    let cpId = '';
    if (this.detail !== null) {
      const cps = this.detail.checkpoints;
      for (let i = cps.length - 1; i >= 0; i--) {
        if (cps[i].turn < turn || (cps[i].turn === turn && cpId.length === 0)) {
          cpId = cps[i].checkpointId;
          if (cps[i].turn < turn) {
            break;
          }
        }
      }
    }
    return cpId;
  }

  private async loadRewindCheckpointStat(cpId: string): Promise<void> {
    this.rewindDiffStat = null;
    if (cpId.length === 0) {
      this.rewindDiffLoading = false;
      return;
    }
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    this.rewindDiffLoading = true;
    try {
      const stat = await eng.getCheckpointDiffStat(this.effectiveMachineId(), this.sessionId, cpId);
      if (this.rewindCheckpointId === cpId) {
        this.rewindDiffStat = stat;
        if (stat.filesChanged === 0 && this.rewindMode !== 'conversation_only') {
          this.rewindMode = 'conversation_only';
        }
      }
    } catch {
      // Best-effort stat lookup
    } finally {
      if (this.rewindCheckpointId === cpId) {
        this.rewindDiffLoading = false;
      }
    }
  }

  private selectRewindTurnStep(step: RichTranscriptStepDto): void {
    const cpId = this.checkpointForTurn(step.turn);
    this.rewindTurnOrdinal = step.turn;
    this.rewindPromptText = step.text;
    this.rewindAttachments = step.attachments.slice();
    this.rewindCheckpointId = cpId;
    this.rewindMode = cpId.length > 0 ? 'conversation_and_code' : 'conversation_only';
    void this.loadRewindCheckpointStat(cpId);
  }

  private openRewindForTurn(step: RichTranscriptStepDto): void {
    this.noteInteraction();
    this.selectRewindTurnStep(step);
    this.rewindModalOpen = true;
  }

  private async executeRewind(): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.rewindBusy) {
      return;
    }
    this.rewindBusy = true;
    try {
      await eng.rewindToCheckpoint(
        this.effectiveMachineId(),
        this.sessionId,
        this.rewindCheckpointId,
        this.rewindMode
      );
      if (this.rewindMode !== 'code_only' && (this.rewindPromptText.trim().length > 0 || this.rewindAttachments.length > 0)) {
        this.composerText = this.rewindPromptText;
        this.draftAttachments = this.rewindAttachments.slice();
        this.draftAttachments.forEach((a: AttachmentRefDto) => this.ensureAttachmentThumb(a));
        this.persistDraftToStore();
      }
      this.rewindModalOpen = false;
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.rewindBusy = false;
    }
  }

  private async executeForkFromTurn(
    turn: number,
    restorePrompt: string,
    restoreAttachments: Array<AttachmentRefDto> = []
  ): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.rewindBusy) {
      return;
    }
    this.rewindBusy = true;
    try {
      const mid = this.effectiveMachineId();
      const newId = await eng.forkFromTurn(mid, this.sessionId, turn, '');
      this.rewindModalOpen = false;
      if (newId.length > 0) {
        if (restorePrompt.trim().length > 0 || restoreAttachments.length > 0) {
          const forkedDraft: ComposerDraftDto = {
            text: restorePrompt,
            planMode: false,
            quotes: [],
            attachments: restoreAttachments.slice(),
          };
          AppStore.instance.saveComposerDraft(newId, forkedDraft);
        }
        AppStore.instance.openSessionById(newId, mid);
      }
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.rewindBusy = false;
    }
  }

  // --- Destructive-Guarded Workspace Shell (Stop, ANSI Output & Send to Chat) ---

  private clearBlockRuns(): void {
    this.blockRuns.forEach((run: BlockRun) => run.stopRunningShell());
    this.blockRuns.clear();
  }

  private blockRun(key: string): BlockRun {
    const existing = this.blockRuns.get(key);
    if (existing) return existing;
    const run = new BlockRun();
    run.machineId = this.effectiveMachineId();
    run.sessionId = this.sessionId;
    run.noteInteraction = () => { this.noteInteraction(); };
    run.send = async (body: string) => {
      const eng = AppStore.instance.getEngine();
      if (!eng || this.isSharedSession() || this.detail?.session?.status === 'archived' || run.sessionId !== this.sessionId) {
        throw new Error(L('Unavailable'));
      }
      await eng.sendRichMessage(run.machineId, run.sessionId, body, [], [], this.planMode ? 'plan' : 'code', this.runtimeMode);
      if (run.sessionId === this.sessionId) {
        this.resumeTail();
        this.scrollToTranscriptEnd(true);
      }
    };
    this.blockRuns.set(key, run);
    return run;
  }

  // --- Failed Workspace Switch Recovery ---

  private async retryFailedWorkspaceSwitch(sw: FailedWorkspaceSwitchDto): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    const text = sw.prompt.trim().length > 0 ? sw.prompt : L('Continue the interrupted task.');
    try {
      await eng.sendRichMessage(this.effectiveMachineId(), this.sessionId, text);
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    }
  }

  private async continueInCurrentFolder(sw: FailedWorkspaceSwitchDto): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    const sess = this.detail?.session ?? null;
    const mid = this.effectiveMachineId();
    const promptText = sw.prompt.trim().length > 0 ? sw.prompt : L('Continue the interrupted task.');
    try {
      if (sess !== null && sess.projectId.length > 0) {
        const params: StartRichSessionParamsDto = {
          machineId: mid,
          projectId: sess.projectId,
          providerId: sess.agent,
          modelSlug: '',
          useWorktree: false,
          branch: sw.currentBranch,
          prompt: promptText,
        };
        const created = await eng.startRichSession(params);
        if (created.sessionId.length > 0) {
          AppStore.instance.openSessionById(created.sessionId, created.machineId);
          return;
        }
      }
      await eng.sendRichMessage(mid, this.sessionId, promptText);
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    }
  }

  // --- Background Tasks, Queue Management (Withdraw + Undo, Merge, Steer All) & Collaborator Proposals ---

  private async stopBgTask(taskId: string): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    try {
      await eng.stopSessionBackgroundTask(
        this.effectiveMachineId(),
        this.sessionId,
        taskId.length > 0 ? taskId : undefined
      );
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    }
  }

  private async runQueueOp(
    operation: string,
    runId: string = '',
    beforeRunId: string = '',
    text: string = '',
    attachments?: Array<AttachmentRefDto>
  ): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.queueBusy) return;
    this.queueBusy = true;
    try {
      await eng.manageSessionQueue(
        this.effectiveMachineId(),
        this.sessionId,
        operation,
        runId,
        beforeRunId,
        text,
        attachments
      );
      if (operation === 'EDIT') {
        this.editingQueueRunId = '';
        this.editingQueueText = '';
      }
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.queueBusy = false;
    }
  }

  private allQueuedRunsOwnedByOwner(runs: Array<QueuedRunDto>): boolean {
    for (let i = 0; i < runs.length; i++) {
      if (runs[i].sender.length > 0) return false;
    }
    return true;
  }

  private async withdrawQueuedRunWithUndo(qr: QueuedRunDto): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.queueBusy) return;
    const savedText = qr.text;
    const savedAtts = qr.attachments.slice();
    const sid = this.sessionId;
    const mid = this.effectiveMachineId();
    const rMode = qr.runtimeMode.length > 0 ? qr.runtimeMode : this.runtimeMode;
    const iMode = qr.interactionMode.length > 0 ? qr.interactionMode : (this.planMode ? 'plan' : 'code');
    const savedModel: SideModelDto | undefined =
      qr.providerId.length > 0
        ? { instanceId: qr.providerId, model: qr.model, label: qr.model }
        : this.selectedProviderId.length > 0
          ? { instanceId: this.selectedProviderId, model: this.selectedModelSlug, label: this.selectedModelSlug }
          : undefined;
    this.queueBusy = true;
    try {
      await eng.manageSessionQueue(mid, sid, 'CANCEL', qr.runId);
      AppStore.instance.showToast(L('Withdrawn'), () => {
        const e = AppStore.instance.getEngine();
        if (e !== null && (savedText.trim().length > 0 || savedAtts.length > 0)) {
          e.sendRichMessage(mid, sid, savedText, savedAtts, [], iMode, rMode, savedModel, 'queue')
            .catch(() => hilog.warn(0, 'Hermesh', 'Restore queued message failed'));
        }
      });
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.queueBusy = false;
    }
  }

  private async mergeAllQueuedRuns(runs: Array<QueuedRunDto>): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.queueBusy || runs.length < 2) return;
    const merged = combineQueuedRunsPayload(runs);
    const mid = this.effectiveMachineId();
    this.queueBusy = true;
    try {
      await eng.manageSessionQueue(mid, this.sessionId, 'EDIT', runs[0].runId, '', merged.text, merged.attachments);
      for (let i = 1; i < runs.length; i++) {
        await eng.manageSessionQueue(mid, this.sessionId, 'CANCEL', runs[i].runId);
      }
      AppStore.instance.showToast(L('Merged into one message'));
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.queueBusy = false;
    }
  }

  private async steerAllQueuedRuns(runs: Array<QueuedRunDto>): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.queueBusy || runs.length === 0) return;
    const mid = this.effectiveMachineId();
    const allOwner = this.allQueuedRunsOwnedByOwner(runs);
    this.queueBusy = true;
    try {
      if (!allOwner) {
        for (let i = 0; i < runs.length; i++) {
          await eng.manageSessionQueue(mid, this.sessionId, 'PROMOTE_TO_STEER', runs[i].runId);
        }
        return;
      }
      if (runs.length > 1) {
        const merged = combineQueuedRunsPayload(runs);
        await eng.manageSessionQueue(mid, this.sessionId, 'EDIT', runs[0].runId, '', merged.text, merged.attachments);
        for (let i = 1; i < runs.length; i++) {
          await eng.manageSessionQueue(mid, this.sessionId, 'CANCEL', runs[i].runId);
        }
      }
      await eng.manageSessionQueue(mid, this.sessionId, 'PROMOTE_TO_STEER', runs[0].runId);
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.queueBusy = false;
    }
  }

  private async actProposal(
    p: MessageProposalDto,
    action: string,
    editedText?: string,
    editedAttachments?: Array<AttachmentRefDto>,
    editedQuotes?: Array<MessageQuoteDto>
  ): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.proposalBusyId.length > 0) return;
    const info = this.detail?.shareInfo;
    const author = p.authorId.length > 0 && p.authorId === AppStore.instance.world.status.ownerId;
    const hasEditBody =
      (editedText !== undefined && editedText.trim().length > 0) ||
      (editedAttachments !== undefined && editedAttachments.length > 0) ||
      (editedQuotes !== undefined && editedQuotes.length > 0);
    const allowed = action === 'acknowledge' ? author && p.status === 'declined' && !p.acknowledged :
      p.status === 'pending' && (action === 'send' || action === 'decline' ? !info?.isSharedWithMe :
        author && info?.myRole === 'collaborator' && (action === 'withdraw' ||
          (action === 'edit' && !p.requestId && hasEditBody && this.editingProposalRevision === p.revision)));
    if (!info || !allowed) {
      AppStore.instance.showToast(L('Something went wrong'));
      return;
    }
    this.proposalBusyId = p.proposalId;
    try {
      await eng.actOnProposal(
        this.effectiveMachineId(),
        this.sessionId,
        p.proposalId,
        p.revision,
        action,
        editedText,
        editedAttachments,
        editedQuotes
      );
      if (action === 'edit') {
        this.editingProposalId = '';
        this.editingProposalRevision = 0;
        this.editingProposalText = '';
      }
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.proposalBusyId = '';
    }
  }

  // --- Multi-Step QuestionSteps (Wrap-Around & Swipe), ToolApproval Trust-Ladder, PlanReview & SecretInput ---

  private isQuestionOptionPicked(stepId: string, rawLabel: string): boolean {
    const arr = this.questionPickedMap[stepId];
    return arr !== undefined && arr.includes(rawLabel);
  }

  private getQuestionCustomText(stepId: string): string {
    const v = this.questionCustomMap[stepId];
    return v !== undefined ? v : '';
  }

  private isQuestionStepAnswered(step: RichQuestionStepDto): boolean {
    const picked = this.questionPickedMap[step.id] ?? [];
    const custom = (this.questionCustomMap[step.id] ?? '').trim();
    return picked.length > 0 || custom.length > 0;
  }

  private areAllRequiredQuestionsAnswered(steps: Array<RichQuestionStepDto>): boolean {
    for (let i = 0; i < steps.length; i++) {
      if (!steps[i].optional && !this.isQuestionStepAnswered(steps[i])) {
        return false;
      }
    }
    return steps.length > 0;
  }

  private nextUnansweredQuestionStep(steps: Array<RichQuestionStepDto>, fromIdx: number): number {
    const count = steps.length;
    if (count <= 1) {
      return -1;
    }
    for (let offset = 1; offset < count; offset++) {
      const candidate = (fromIdx + offset) % count;
      if (!this.isQuestionStepAnswered(steps[candidate]) && !steps[candidate].optional) {
        return candidate;
      }
    }
    for (let offset = 1; offset < count; offset++) {
      const candidate = (fromIdx + offset) % count;
      if (!this.isQuestionStepAnswered(steps[candidate])) {
        return candidate;
      }
    }
    return -1;
  }

  private toggleQuestionOption(req: RichPendingRequestDto, step: RichQuestionStepDto, opt: RichQuestionOptionDto): void {
    if (this.requestSubmitting) return;
    this.noteInteraction();
    const nextMap: Record<string, Array<string>> = {};
    const keys = Object.keys(this.questionPickedMap);
    for (let i = 0; i < keys.length; i++) {
      nextMap[keys[i]] = this.questionPickedMap[keys[i]].slice();
    }
    const existing = nextMap[step.id] ?? [];
    if (step.multiSelect) {
      if (existing.includes(opt.rawLabel)) {
        nextMap[step.id] = existing.filter((x: string) => x !== opt.rawLabel);
      } else {
        const copy = existing.slice();
        copy.push(opt.rawLabel);
        nextMap[step.id] = copy;
      }
      this.questionPickedMap = nextMap;
    } else {
      nextMap[step.id] = [opt.rawLabel];
      this.questionPickedMap = nextMap;
      // Clear custom text when a radio option is selected
      const nextCustom: Record<string, string> = {};
      const cKeys = Object.keys(this.questionCustomMap);
      for (let i = 0; i < cKeys.length; i++) {
        if (cKeys[i] !== step.id) {
          nextCustom[cKeys[i]] = this.questionCustomMap[cKeys[i]];
        }
      }
      this.questionCustomMap = nextCustom;
      // Auto-advance with wrap-around to next unanswered step in multi-step wizard
      if (req.questionSteps.length > 1) {
        const nextTarget = this.nextUnansweredQuestionStep(req.questionSteps, this.questionStepIdx);
        if (nextTarget >= 0 && nextTarget !== this.questionStepIdx) {
          setTimeout(() => {
            this.questionStepIdx = nextTarget;
          }, 160);
        }
      }
    }
  }

  private updateQuestionCustomText(step: RichQuestionStepDto, val: string): void {
    const nextCustom: Record<string, string> = {};
    const keys = Object.keys(this.questionCustomMap);
    for (let i = 0; i < keys.length; i++) {
      nextCustom[keys[i]] = this.questionCustomMap[keys[i]];
    }
    nextCustom[step.id] = val;
    this.questionCustomMap = nextCustom;
    if (!step.multiSelect && val.trim().length > 0) {
      const nextPicked: Record<string, Array<string>> = {};
      const pKeys = Object.keys(this.questionPickedMap);
      for (let i = 0; i < pKeys.length; i++) {
        if (pKeys[i] !== step.id) {
          nextPicked[pKeys[i]] = this.questionPickedMap[pKeys[i]];
        }
      }
      this.questionPickedMap = nextPicked;
    }
  }

  private async submitQuestionWizard(req: RichPendingRequestDto, decline: boolean): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.requestSubmitting) return;
    this.requestSubmitting = true;
    this.inlinePromptFocused = false;
    try {
      const answers: Array<QuestionStepAnswerInputDto> = [];
      let secretVal = '';
      if (!decline) {
        for (let i = 0; i < req.questionSteps.length; i++) {
          const st = req.questionSteps[i];
          const picked = this.questionPickedMap[st.id] ?? [];
          const custom = (this.questionCustomMap[st.id] ?? '').trim();
          if (st.secret && custom.length > 0) {
            secretVal = custom;
          }
          if (picked.length > 0 || custom.length > 0) {
            const ans: QuestionStepAnswerInputDto = {
              itemId: st.id,
              selectedOptions: picked,
              customText: custom,
            };
            answers.push(ans);
          }
        }
      }
      await eng.answerMultiStepQuestions(
        this.effectiveMachineId(),
        this.sessionId,
        req.requestId,
        answers,
        secretVal.length > 0 ? secretVal : undefined,
        decline
      );
      triggerHaptic('success');
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.requestSubmitting = false;
    }
  }

  private async submitSecretInputRequest(req: RichPendingRequestDto, decline: boolean): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.requestSubmitting) return;
    if (!decline && this.secretInputText.trim().length === 0) return;
    this.requestSubmitting = true;
    try {
      await eng.answerMultiStepQuestions(
        this.effectiveMachineId(),
        this.sessionId,
        req.requestId,
        [],
        decline ? '' : this.secretInputText.trim(),
        decline
      );
      triggerHaptic('success');
      this.secretInputText = '';
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.requestSubmitting = false;
    }
  }

  private availableApprovalScopes(ap: ToolApprovalDetailDto): Array<string> {
    if (ap.toolCategory === 'qwenpaw') {
      return ['once'];
    }
    const scopes: Array<string> = ['once', 'always'];
    if (
      this.runtimeMode !== 'full_access' &&
      isRuntimeModeWithinCeiling('full_access', this.maxRuntimeMode)
    ) {
      scopes.push('full_access');
    }
    return scopes;
  }

  private effectiveApprovalScope(ap: ToolApprovalDetailDto): string {
    const scopes = this.availableApprovalScopes(ap);
    if (scopes.includes(this.approvalScope)) {
      return this.approvalScope;
    }
    return 'once';
  }

  private async approveToolWithScope(req: RichPendingRequestDto, ap: ToolApprovalDetailDto): Promise<void> {
    const scope = this.effectiveApprovalScope(ap);
    if (scope === 'full_access') {
      if (!(await this.applyRuntimeMode('full_access'))) {
        return;
      }
      await this.submitRuntimeDecision(req, 'accept_for_session');
    } else if (scope === 'always') {
      await this.submitRuntimeDecision(req, 'accept_for_session');
    } else {
      await this.submitRuntimeDecision(req, 'accept_once');
    }
  }

  private async submitRuntimeDecision(req: RichPendingRequestDto, decision: string, feedback: string = ''): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.requestSubmitting) return;
    this.requestSubmitting = true;
    this.inlinePromptFocused = false;
    try {
      await eng.decideRuntimeApproval(
        this.effectiveMachineId(),
        this.sessionId,
        req.requestId,
        decision,
        feedback.length > 0 ? feedback : undefined
      );
      if (decision === 'approve_plan' && this.planMode) {
        this.planMode = false;
        this.persistDraftToStore();
      }
      this.planRevising = false;
      this.planFeedbackText = '';
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.requestSubmitting = false;
    }
  }

  // --- Mid-Session Model / Effort Picker & Persistent Composer ---

  private currentModelDisplayLabel(): string {
    if (this.catalog !== null && this.selectedModelSlug.length > 0) {
      for (let p = 0; p < this.catalog.providers.length; p++) {
        const prov = this.catalog.providers[p];
        if (this.selectedProviderId.length === 0 || prov.instanceId === this.selectedProviderId) {
          for (let m = 0; m < prov.models.length; m++) {
            const mod = prov.models[m];
            if (mod.slug === this.selectedModelSlug) {
              return mod.shortName.length > 0 ? mod.shortName : mod.name;
            }
          }
        }
      }
    }
    if (this.detail !== null && this.detail.session !== null && this.detail.session.model.length > 0) {
      return this.detail.session.model;
    }
    if (this.catalog !== null && this.catalog.selectedModelTitle.length > 0) {
      return this.catalog.selectedModelTitle;
    }
    return L('Model');
  }

  private currentReasoningChoices(): Array<ComposerReasoningChoiceDto> {
    if (this.catalog === null) {
      return [];
    }
    for (let p = 0; p < this.catalog.providers.length; p++) {
      const prov = this.catalog.providers[p];
      if (this.selectedProviderId.length === 0 || prov.instanceId === this.selectedProviderId) {
        for (let m = 0; m < prov.models.length; m++) {
          if (prov.models[m].slug === this.selectedModelSlug) {
            return prov.models[m].reasoningChoices;
          }
        }
      }
    }
    return this.catalog.reasoningEfforts;
  }

  private currentEffortDisplayLabel(): string {
    if (this.selectedEffort.length === 0) {
      return '';
    }
    const choices = this.currentReasoningChoices();
    for (let i = 0; i < choices.length; i++) {
      if (choices[i].id === this.selectedEffort) {
        return effortDisplayTitle(choices[i].id, choices[i].label);
      }
    }
    return effortDisplayTitle(this.selectedEffort, '');
  }

  private providerDisplayNameById(providerId: string): string {
    if (this.catalog !== null) {
      for (let i = 0; i < this.catalog.providers.length; i++) {
        if (this.catalog.providers[i].instanceId === providerId && this.catalog.providers[i].displayName.length > 0) {
          return this.catalog.providers[i].displayName;
        }
      }
    }
    return codingAgentTitle(providerId);
  }

  private pickModelFromSheet(prov: ComposerProviderDto, mod: ComposerModelDto): void {
    let nextEffort = this.selectedEffort;
    if (mod.reasoningChoices.length > 0) {
      let valid = false;
      for (let i = 0; i < mod.reasoningChoices.length; i++) {
        if (mod.reasoningChoices[i].id === nextEffort) {
          valid = true;
          break;
        }
      }
      if (!valid) {
        nextEffort = mod.defaultReasoning.length > 0 ? mod.defaultReasoning : mod.reasoningChoices[0].id;
      }
    } else {
      nextEffort = '';
    }

    const curProvider = this.agentRawId();
    if (
      curProvider.length > 0 &&
      prov.instanceId !== curProvider &&
      this.sessionTurnCount() > 0 &&
      !(this.detail?.shareInfo.isSharedWithMe ?? false)
    ) {
      this.pendingProviderSwitch = {
        providerId: prov.instanceId,
        modelSlug: mod.slug,
        effort: nextEffort,
        fromName: this.providerDisplayNameById(curProvider),
        toName: prov.displayName.length > 0 ? prov.displayName : codingAgentTitle(prov.instanceId),
      };
      return;
    }
    this.commitModelAndEffortSelection(prov.instanceId, mod.slug, nextEffort, true);
  }

  private async commitModelAndEffortSelection(
    providerId: string,
    modelSlug: string,
    effort: string,
    closeModal: boolean
  ): Promise<void> {
    this.selectedProviderId = providerId;
    this.selectedModelSlug = modelSlug;
    this.selectedEffort = effort;
    this.pendingProviderSwitch = null;
    const wasContinuing: boolean = this.modelSheetContinuing;
    if (closeModal) {
      this.modelSheetOpen = false;
      this.modelSheetContinuing = false;
    }
    const eng = AppStore.instance.getEngine();
    if (eng !== null && this.sessionId.length > 0 && !(this.detail?.shareInfo.isSharedWithMe ?? false)) {
      try {
        await eng.updateSessionConfig(
          this.effectiveMachineId(),
          this.sessionId,
          undefined,
          providerId,
          modelSlug,
          effort.length > 0 ? effort : undefined,
          undefined
        );
        if (wasContinuing) {
          this.handleRetrySessionFailure();
        }
      } catch (err) {
        AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
      }
    }
  }

  private async pickAndUploadAttachments(photos: boolean): Promise<void> {
    this.attachSheetOpen = false;
    if (this.isDemoMode) {
      return;
    }
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    const picked: Array<PickedLocalFileDto> = photos
      ? await AppStore.instance.pickPhotosFromLibrary(6)
      : await AppStore.instance.pickDocumentsFromSystem(5);
    if (picked.length === 0) return;
    const mid = this.effectiveMachineId();
    this.uploadingCount += picked.length;
    for (let i = 0; i < picked.length; i++) {
      const item = picked[i];
      try {
        const ref = await eng.uploadPromptAttachment(mid, item.name, item.mimeType, item.bytes);
        if (isRasterImagePathOrMime(item.name, item.mimeType)) {
          await this.decodeAndStoreThumb(ref.blobSha256, item.bytes);
        }
        const next = this.draftAttachments.slice();
        next.push(ref);
        this.draftAttachments = next;
        this.persistDraftToStore();
      } catch (err) {
        AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
      } finally {
        this.uploadingCount = Math.max(0, this.uploadingCount - 1);
      }
    }
  }

  private removeDraftAttachmentAt(idx: number): void {
    const next: Array<AttachmentRefDto> = [];
    for (let i = 0; i < this.draftAttachments.length; i++) {
      if (i !== idx) {
        next.push(this.draftAttachments[i]);
      }
    }
    this.draftAttachments = next;
    this.persistDraftToStore();
  }

  private async applyRuntimeMode(modeId: string): Promise<boolean> {
    if (!isRuntimeModeWithinCeiling(modeId, this.maxRuntimeMode)) {
      return false;
    }
    const eng = AppStore.instance.getEngine();
    if (eng !== null && this.sessionId.length > 0 && !(this.detail?.shareInfo.isSharedWithMe ?? false)) {
      try {
        await eng.updateSessionConfig(
          this.effectiveMachineId(),
          this.sessionId,
          undefined,
          undefined,
          undefined,
          undefined,
          modeId
        );
      } catch {
        return false;
      }
    }
    this.runtimeMode = modeId;
    this.runtimeModeUserPicked = true;
    this.attachSheetOpen = false;
    if (!this.isDemoMode && this.sessionId.length > 0) {
      AppStore.instance.setPref(`session.runtimeMode.${this.sessionId}`, modeId);
    }
    return true;
  }

  private async pickApprovalRuntimeMode(spec: RuntimeModeSpec): Promise<void> {
    if (this.approvalModeBusy) {
      return;
    }
    this.approvalModeBusy = true;
    try {
      if (await this.applyRuntimeMode(spec.id)) {
        this.approvalModeNotice = L('Switched to %@', runtimeModeTitle(spec.id));
        this.approvalPickedFullInModes = false;
        this.approvalShowingModes = false;
      }
    } finally {
      this.approvalModeBusy = false;
    }
  }

  private quotesCanSendAlone(): boolean {
    for (let i = 0; i < this.draftQuotes.length; i++) {
      if (this.draftQuotes[i].mark) {
        return true;
      }
    }
    return false;
  }

  private canSendComposer(): boolean {
    if (this.sendingMessage || this.uploadingCount > 0) {
      return false;
    }
    return (
      this.composerText.trim().length > 0 ||
      this.draftAttachments.length > 0 ||
      this.quotesCanSendAlone()
    );
  }

  private sessionSupportsLiveSteer(): boolean {
    return this.catalog !== null && this.catalog.supportsLiveSteer;
  }

  private isSelectedMachineOnline(): boolean {
    const mid: string = this.effectiveMachineId();
    const machines = AppStore.instance.world.machines;
    for (let i = 0; i < machines.length; i++) {
      if (machines[i].machineId === mid) {
        return machines[i].online || machines[i].local;
      }
    }
    return true;
  }

  private canAltSendComposer(): boolean {
    return (
      this.canSendComposer() &&
      this.isSelectedMachineOnline() &&
      !this.isDirectShellDraft() &&
      this.isSessionRunning() &&
      this.detail?.session?.status !== 'waiting'
    );
  }

  private addableProjectIds(): Array<string> {
    const sess = this.detail?.session ?? null;
    if (sess === null || sess.isHer || sess.status === 'archived') return [];
    const eng = AppStore.instance.getEngine();
    if (eng === null) return [];
    return eng.getSessionAddableProjectIds(
      sess.machineId.length > 0 ? sess.machineId : this.effectiveMachineId(),
      sess.projectId,
      sess.sessionId
    );
  }

  private addRepositoryToSession(projectId: string): void {
    this.moreMenuOpen = false;
    const sid: string = this.detail?.session?.sessionId ?? this.sessionId;
    if (this.isSessionRunning() || this.detail?.session?.status === 'waiting') {
      AppStore.instance.showToast(L('Once the session is idle'));
      return;
    }
    if (!this.isSelectedMachineOnline()) return;
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    eng
      .addSessionRepository(this.effectiveMachineId(), sid, projectId)
      .then(() => {
        AppStore.instance.showToast(
          L('Added %@; the agent hears of it on the next turn', projectId)
        );
      })
      .catch((err: Error) => {
        AppStore.instance.showToast(err.message);
      });
  }

  private isDirectShellDraft(): boolean {
    const trimmed = this.composerText.replace(/^[ \t]+/, '');
    return trimmed.startsWith('!');
  }

  private async sendComposerMessage(explicitIntent: string = ''): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || !this.canSendComposer()) {
      return;
    }
    const text = this.composerText.trim();
    const atts = this.draftAttachments.slice();
    const quotes = this.draftQuotes.slice();
    const editingProp = this.editingProposalTarget();
    if (editingProp !== null) {
      this.sendingMessage = true;
      this.proposalBusyId = editingProp.proposalId;
      try {
        await eng.actOnProposal(
          this.effectiveMachineId(),
          this.sessionId,
          editingProp.proposalId,
          editingProp.revision,
          'edit',
          text,
          atts,
          quotes
        );
        this.editingProposalId = '';
        this.editingProposalRevision = 0;
        this.editingProposalText = '';
        this.composerText = '';
        this.draftAttachments = [];
        this.draftQuotes = [];
        this.quotesListExpanded = false;
        AppStore.instance.clearComposerDraft(this.sessionId);
        triggerHaptic('sent');
      } catch (err) {
        triggerHaptic('error');
        AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
      } finally {
        this.proposalBusyId = '';
        this.sendingMessage = false;
      }
      return;
    }
    if (text === '/rewind' && !this.isSharedSession() && this.detail?.session?.status !== 'archived' && !(this.detail?.session?.isHer ?? false)) {
      const turns = this.rewindableUserTurns();
      this.composerText = '';
      this.persistDraftToStore();
      if (turns.length === 0) {
        AppStore.instance.showToast(L('Nothing to rewind yet'));
        return;
      }
      this.openRewindForTurn(turns[0]);
      return;
    }
    const aside = sideCommand(text);
    if (aside !== null) {
      if (this.sideInfo === null || this.sideInfo.archived) {
        AppStore.instance.showToast(L('Read-only'));
        return;
      }
      const parent = this.sessionId;
      const mid = this.effectiveMachineId();
      if (!this.sideInfo.ready) {
        this.openSide();
        return;
      }
      this.sendingMessage = true;
      try {
        if (aside || atts.length || quotes.length) {
          const id = await eng.openSideChat(parent);
          await eng.sendRichMessage(mid, id, aside || (quotes.length ? L('Explain this part.') : ''), atts, quotes);
          if (this.sessionId !== parent) return;
          this.syncSideInfo();
          if (this.sideInfo) this.sideInfo.id = id;
        }
        if (this.composerText.trim() === text) {
          this.composerText = '';
          this.draftAttachments = [];
          this.draftQuotes = [];
          this.persistDraftToStore();
        }
        this.openSide();
      } catch (err) {
        AppStore.instance.showToast(err instanceof Error ? err.message : L('Something went wrong'));
      } finally {
        this.sendingMessage = false;
      }
      return;
    }
    const interaction = this.planMode ? 'plan' : 'code';
    const rMode = this.detail?.shareInfo.isSharedWithMe ? undefined : this.runtimeMode;
    const waitingInput: boolean = this.detail?.session?.status === 'waiting';
    const queueByDefault: boolean =
      !this.isSelectedMachineOnline() ||
      (this.isSessionRunning() && !waitingInput && !this.sessionSupportsLiveSteer());
    const intent: string =
      explicitIntent.length > 0 ? explicitIntent : queueByDefault ? 'queue' : 'auto';

    this.sendingMessage = true;
    this.composerText = '';
    this.draftAttachments = [];
    this.draftQuotes = [];
    this.quotesListExpanded = false;
    AppStore.instance.clearComposerDraft(this.sessionId);
    this.noteInteraction();

    try {
      await eng.sendRichMessage(
        this.effectiveMachineId(),
        this.sessionId,
        text,
        atts,
        quotes,
        interaction,
        rMode,
        undefined,
        intent
      );
      triggerHaptic('sent');
      this.resumeTail();
      setTimeout(() => {
        if (this.followEnd && !this.hasInlinePrompt()) this.scrollToTranscriptEnd(true);
      }, 60);
    } catch (err) {
      triggerHaptic('error');
      // Restore draft on failure so user loses zero work
      this.composerText = text;
      this.draftAttachments = atts;
      this.draftQuotes = quotes;
      this.persistDraftToStore();
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.sendingMessage = false;
    }
  }

  private isPlanModeActive(): boolean {
    return this.planMode;
  }

  private currentMachinePlatform(): string {
    const mid = this.effectiveMachineId();
    const machines = AppStore.instance.world.machines;
    for (let i = 0; i < machines.length; i++) {
      if (machines[i].machineId === mid) {
        return machines[i].platform;
      }
    }
    return 'macos';
  }

  private uploadingPlaceholderIndices(): Array<number> {
    const out: Array<number> = [];
    for (let i = 0; i < this.uploadingCount; i++) {
      out.push(i);
    }
    return out;
  }

  private foldedMarksPreviewLine(): string {
    if (this.draftQuotes.length === 0) {
      return '';
    }
    const latest = this.draftQuotes[this.draftQuotes.length - 1];
    if (latest.note.trim().length > 0) {
      return `${latest.note.trim()} — “${latest.text}”`;
    }
    return `“${latest.text}”`;
  }

  private todoSpineWindow(): TodoSpineWindow | null {
    const window = this.detail?.todoWindow;
    if (!window || !Array.isArray(window.all) || !Array.isArray(window.active) ||
      window.all.length === 0 || window.total !== window.all.length) return null;
    for (let i = 0; i < window.all.length; i++) {
      const step = window.all[i];
      if (!step || step.index !== i || typeof step.text !== 'string' || typeof step.status !== 'string') return null;
    }
    return window;
  }

  private visibleTodoSteps(): TodoSpineRow[] {
    const window = this.todoSpineWindow();
    if (!window) return [];
    const active = new Set<number>();
    window.active.forEach((step: IndexedTodoStep) => {
      if (step && Number.isInteger(step.index)) active.add(step.index);
    });
    return window.all.map((step: IndexedTodoStep): TodoSpineRow => {
      return {
        index: step.index, text: step.text, status: step.status, rail: typeof step.rail === 'string' ? step.rail : undefined,
        active: active.has(step.index), total: window.total,
      };
    });
  }

  private archivedBannerText(): string {
    if (this.detail === null || this.detail.session === null) return L('Archived: read-only.');
    const sess = this.detail.session;
    if (this.detail.shareInfo.isSharedWithMe) {
      const name = this.detail.shareInfo.sharedByName.length > 0
        ? this.detail.shareInfo.sharedByName
        : L('Owner');
      return L('%@ archived this session. It’s read-only.', name);
    }
    const parts: Array<string> = [L('Archived: read-only.')];
    if (sess.workspaceMode === 'worktree' && !sess.archiveCleanupPending) {
      if (sess.archivedUncommittedFiles > 0) {
        parts.push(L('%lld files were not committed; unarchive to restore them.', sess.archivedUncommittedFiles));
      }
      if (sess.worktreeKept) {
        parts.push(L('Local files kept.'));
      } else if (sess.archivedUncommittedFiles === 0) {
        parts.push(L('All code is on the branch.'));
      }
    }
    return parts.join(' ');
  }

  private activeWorkHeadline(): string {
    if (this.detail === null) {
      return L('Working…');
    }
    const waitSecs = shouldShowStepWait(
      this.currentTurnStartedAtSec(),
      this.detail.quietSinceSec,
      this.liveNowSec
    );
    if (waitSecs > 0) {
      const clock = formatStepClock(waitSecs);
      if (this.detail.waitKind === 'generating_content') {
        return L('Generating content (step %@)…', clock);
      }
      if (this.detail.waitKind === 'analyzing_results') {
        return L('Analyzing results (step %@)…', clock);
      }
      return L('Waiting for model response (step %@)…', clock);
    }
    if (this.detail.focusText.length > 0) {
      return this.detail.focusText;
    }
    if (this.detail.workState === 'tool') return L('Running tools…');
    if (this.detail.workState === 'thinking') return L('Thinking…');
    if (this.detail.workState === 'replying') return L('Replying…');
    if (this.detail.workState === 'waiting') return L('Waiting for model response…');
    return L('Working…');
  }

  private hasParsedToolDiff(tc: ToolCallDetailDto): boolean {
    return tc.diff.length > 0 && parseUnifiedDiff(tc.diff).length > 0;
  }

  private pendingProposals(): Array<MessageProposalDto> {
    if (this.detail === null) {
      return [];
    }
    return this.detail.proposals.filter((p: MessageProposalDto) => p.status === 'pending');
  }

  private unacknowledgedDeclinedProposals(): Array<MessageProposalDto> {
    if (this.detail === null) {
      return [];
    }
    const myId = AppStore.instance.world.status.ownerId;
    return this.detail.proposals.filter(
      (p: MessageProposalDto) => p.status === 'declined' && !p.acknowledged && p.authorId === myId
    );
  }

  private proposalAuthorLabel(prop: MessageProposalDto): string {
    const myId = AppStore.instance.world.status.ownerId;
    if (myId.length > 0 && prop.authorId === myId) {
      return `${prop.authorName} (${L('You')})`;
    }
    return prop.authorName;
  }

  private proposalOneLinePreview(prop: MessageProposalDto): string {
    const clean = prop.text.replace(/\s+/g, ' ').trim();
    if (prop.approvePlan && clean.length === 0) {
      return L('Approve & Start');
    }
    if (prop.requestId.length > 0 && clean.length > 0) {
      return `${L('Answer')}: ${clean}`;
    }
    if (clean.length > 0) {
      return clean;
    }
    if (prop.attachmentsCount > 0) {
      return `${prop.attachmentsCount} ${L('Files')}`;
    }
    return L('Message');
  }

  private proposalFacts(prop: MessageProposalDto): string {
    const parts: Array<string> = [];
    if (prop.requestId.length > 0) {
      parts.push(L('Answers a question'));
    }
    const at = prop.updatedAtSec > 0 ? prop.updatedAtSec : prop.createdAtSec;
    if (at > 0) {
      parts.push(agoText(new Date(at * 1000), new Date()));
    }
    if (prop.revision > 1) {
      parts.push(L('Edited'));
    }
    return parts.join(' · ');
  }

  private proposalBodyText(prop: MessageProposalDto): string {
    const trimmed = prop.text.trim();
    if (prop.requestId.length > 0) {
      return this.proposalOneLinePreview(prop);
    }
    if (trimmed.length > 0) {
      return prop.text;
    }
    if (prop.quotes.length === 0) {
      return this.proposalOneLinePreview(prop);
    }
    return '';
  }

  private resolvedBaseBranch(sess: SessionTreeRowDto): string {
    if (this.catalog !== null && this.catalog.defaultBranch.trim().length > 0) {
      return this.catalog.defaultBranch.trim();
    }
    const projs = AppStore.instance.world.projects;
    for (let i = 0; i < projs.length; i++) {
      if (
        projs[i].machineId === sess.machineId &&
        projs[i].projectId === sess.projectId &&
        projs[i].defaultBranch.trim().length > 0
      ) {
        return projs[i].defaultBranch.trim();
      }
    }
    if (sess.branch.length > 0 && sess.branch !== 'main' && sess.branch !== 'master') {
      return 'main';
    }
    return '';
  }

  // The capsule's left segment, as iOS draws it: the PR's glyph, or the branch glyph beside a branch name.
  private gitGlyphState(sess: SessionTreeRowDto): string {
    if (sess.gitPrNumber > 0) {
      const st = sess.gitPrState.trim().toLowerCase();
      if (st === 'merged' || (sess.gitState === 'merged' && st !== 'closed')) return 'merged';
      return 'pr_open';
    }
    if (sess.gitState === 'unpushed' || sess.gitState === 'dirty') {
      return 'unpushed';
    }
    return 'branch';
  }

  // The popover header is iOS SessionGitDeliveryBox's state line, so a delivered session shows its mark there.
  private gitDeliveryGlyphState(sess: SessionTreeRowDto): string {
    if (sess.gitMark.length > 0) {
      return gitMarkGlyphState(sess.gitMark);
    }
    return this.gitGlyphState(sess);
  }

  private gitToneHex(sess: SessionTreeRowDto): string {
    if (sess.gitState === 'dirty') return this.palette.gitDirty;
    if (sess.gitState === 'unpushed') return this.palette.brandAccent;
    if (sess.gitPrNumber > 0) {
      const st = sess.gitPrState.trim().toLowerCase();
      if (st === 'merged') return this.palette.gitMerged;
      if (st === 'closed' || st === 'draft') return this.palette.inkSecondary;
      return this.palette.gitAdd;
    }
    if (sess.gitState === 'pushed') return this.palette.gitAdd;
    if (sess.gitState === 'merged') return this.palette.gitMerged;
    if (this.sessionHasChanges(sess)) {
      return this.palette.gitDirty;
    }
    if (sess.gitMark === 'pushed') {
      return this.palette.gitAdd;
    }
    return this.palette.inkSecondary;
  }

  private gitPrimaryActionBgHex(sess: SessionTreeRowDto): string {
    return applyAlphaToHex(this.gitToneHex(sess), this.palette.isDark ? '2E' : '1F');
  }

  private gitPrimaryActionBorderHex(sess: SessionTreeRowDto): string {
    return applyAlphaToHex(this.gitToneHex(sess), this.palette.isDark ? '54' : '42');
  }

  private gitPrStateColor(state: string): string {
    const st = state.trim().toLowerCase();
    if (st === 'merged') return this.palette.gitMerged;
    if (st === 'closed' || st === 'draft') return this.palette.inkSecondary;
    return this.palette.gitAdd;
  }

  private gitPrStateLabel(pr: SessionPullRequestDto, sess: SessionTreeRowDto): string {
    const st = pr.state.trim().toLowerCase();
    if (st === 'merged') {
      const base = this.resolvedBaseBranch(sess);
      return base.length > 0 ? L('PR #%lld · Merged into %@', pr.number, base) : `PR #${pr.number} · ${L('Merged')}`;
    }
    if (st === 'draft') return L('PR #%lld · Draft', pr.number);
    if (st === 'closed') return L('PR #%lld · Closed', pr.number);
    return L('PR #%lld · Open', pr.number);
  }

  private gitPopoverCardBgHex(sess: SessionTreeRowDto): string {
    if (sess.pullRequests.length > 1) {
      const states = new Set<string>(sess.pullRequests.map((pr: SessionPullRequestDto) => pr.state.trim().toLowerCase()));
      if (states.size > 1) return this.palette.surface;
    }
    return this.palette.surface;
  }

  private gitPopoverTintOverlayHex(sess: SessionTreeRowDto): string {
    if (sess.pullRequests.length > 1 && !this.sessionHasChanges(sess)) {
      const states = new Set<string>(sess.pullRequests.map((pr: SessionPullRequestDto) => pr.state.trim().toLowerCase()));
      if (states.size > 1) return '#00000000';
    }
    const tone = this.gitToneHex(sess);
    if (tone === this.palette.inkSecondary) return '#00000000';
    return applyAlphaToHex(tone, this.palette.isDark ? '1C' : '13');
  }

  private gitDeliveryHeadline(sess: SessionTreeRowDto): string {
    if (sess.gitPrNumber > 0) {
      const st = sess.gitPrState.trim().toLowerCase();
      const stateWord =
        st === 'merged'
          ? L('Merged')
          : st === 'draft'
            ? 'Draft'
            : st === 'closed'
              ? 'Closed'
              : L('Open');
      return `#${sess.gitPrNumber} · ${stateWord}`;
    }
    if (sess.gitState === 'dirty' || this.sessionHasChanges(sess)) {
      return L('Uncommitted changes');
    }
    if (sess.gitState === 'unpushed') {
      return L('Unpushed commits');
    }
    if (sess.gitState === 'pushed') {
      return L('Pushed');
    }
    if (sess.gitState === 'merged') {
      return L('Merged');
    }
    return L('Branch');
  }

  private availableGitQuickActions(sess: SessionTreeRowDto): Array<GitQuickActionSpec> {
    if (sess.branch.length === 0 || sess.gitMemberCount > 0) {
      return [];
    }
    const prSt = sess.gitPrState.trim().toLowerCase();
    if (prSt === 'merged' || sess.gitState === 'merged') {
      return [];
    }
    const hasOpenPr = sess.gitPrNumber > 0 && prSt !== 'closed';
    const dirty = sess.gitState === 'dirty' || (sess.gitState.length === 0 && this.sessionHasChanges(sess));
    if (dirty) {
      if (hasOpenPr) {
        return [
          {
            id: 'commitPush',
            titleKey: 'Commit & Push',
            askKey: 'Commit and push the current changes',
          },
          {
            id: 'commitOnly',
            titleKey: 'Commit Only',
            askKey: 'Commit the current changes without pushing',
          },
        ];
      }
      return [
        {
          id: 'commitPushPr',
          titleKey: 'Commit, Push & Create PR',
          askKey: 'Commit and push the current changes, then open a pull request',
        },
        {
          id: 'commitPushDraft',
          titleKey: 'Commit, Push & Create Draft PR',
          askKey: 'Commit and push the current changes, then open a draft pull request',
        },
        {
          id: 'commitPush',
          titleKey: 'Commit & Push',
          askKey: 'Commit and push the current changes',
        },
        {
          id: 'commitOnly',
          titleKey: 'Commit Only',
          askKey: 'Commit the current changes without pushing',
        },
      ];
    }
    if (sess.gitState === 'unpushed') {
      if (hasOpenPr) {
        return [
          {
            id: 'push',
            titleKey: 'Push',
            askKey: 'Push the local commits',
          },
        ];
      }
      return [
        {
          id: 'pushPr',
          titleKey: 'Push & Create PR',
          askKey: 'Push the local commits, then open a pull request',
        },
        {
          id: 'pushDraft',
          titleKey: 'Push & Create Draft PR',
          askKey: 'Push the local commits, then open a draft pull request',
        },
        {
          id: 'push',
          titleKey: 'Push',
          askKey: 'Push the local commits',
        },
      ];
    }
    if (sess.gitState === 'pushed') {
      if (hasOpenPr) return [];
      return [
        {
          id: 'createPr',
          titleKey: 'Create PR',
          askKey: 'Open a pull request for this branch',
        },
        {
          id: 'createDraft',
          titleKey: 'Create Draft PR',
          askKey: 'Open a draft pull request for this branch',
        },
      ];
    }
    return [];
  }

  private gitQuickActionSlot(sess: SessionTreeRowDto): string {
    const hasOpenPr = sess.gitPrNumber > 0 && sess.gitPrState.trim().toLowerCase() !== 'closed';
    const dirty = sess.gitState === 'dirty' || (sess.gitState.length === 0 && this.sessionHasChanges(sess));
    if (dirty) return hasOpenPr ? 'dirtyPr' : 'dirty';
    if (sess.gitState === 'unpushed') return hasOpenPr ? 'unpushedPr' : 'unpushed';
    if (sess.gitState === 'pushed') return 'pushed';
    return '';
  }

  private preferredGitQuickActionId(sess: SessionTreeRowDto): string {
    const actions = this.availableGitQuickActions(sess);
    if (actions.length === 0) return '';
    const slot = this.gitQuickActionSlot(sess);
    if (slot.length > 0) {
      try {
        const raw = AppStore.instance.getPref('gitQuickActions', '');
        if (raw.length > 0) {
          const parsed = JSON.parse(raw) as Record<string, string>;
          const picked = parsed[slot] ?? '';
          if (actions.some((a: GitQuickActionSpec) => a.id === picked)) return picked;
        }
      } catch {
        // Corrupt preference falls back to the default primary action.
      }
    }
    return actions[0].id;
  }

  private primaryGitQuickAction(sess: SessionTreeRowDto): GitQuickActionSpec {
    const actions = this.availableGitQuickActions(sess);
    const id = this.preferredGitQuickActionId(sess);
    for (let i = 0; i < actions.length; i++) {
      if (actions[i].id === id) return actions[i];
    }
    if (actions.length > 0) return actions[0];
    return { id: '', titleKey: '', askKey: '' };
  }

  private rememberGitQuickAction(sess: SessionTreeRowDto, actionId: string): void {
    const slot = this.gitQuickActionSlot(sess);
    if (slot.length === 0) return;
    let map: Record<string, string> = {};
    try {
      const raw = AppStore.instance.getPref('gitQuickActions', '');
      if (raw.length > 0) {
        const parsed = JSON.parse(raw) as Record<string, string>;
        if (parsed !== null && typeof parsed === 'object') map = parsed;
      }
    } catch {
      map = {};
    }
    map[slot] = actionId;
    AppStore.instance.setPref('gitQuickActions', JSON.stringify(map));
  }

  private gitGithubUrl(sess: SessionTreeRowDto): string {
    if (
      sess.gitPrNumber > 0 &&
      sess.pullRequests.length <= 1 &&
      sess.gitPrUrl.startsWith('https://')
    ) {
      return sess.gitPrUrl;
    }
    return gitOpenBranchUrl(
      sess.gitRepoUrl,
      sess.gitPrUrl,
      sess.branch,
      sess.gitState,
      sess.gitPrNumber,
      sess.gitPrState
    );
  }

  private gitGithubLabel(sess: SessionTreeRowDto): string {
    if (sess.gitPrNumber > 0 && sess.pullRequests.length <= 1) {
      return L('Open PR #%lld on GitHub', sess.gitPrNumber);
    }
    return L('Open Branch on GitHub');
  }

  private gitCompareUrlFor(sess: SessionTreeRowDto): string {
    const activePr = sess.gitPrNumber > 0 && sess.gitPrState.trim().toLowerCase() !== 'closed' ? sess.gitPrNumber : 0;
    return gitCompareUrl(sess.gitRepoUrl, sess.gitPrUrl, sess.branch, sess.gitState, activePr);
  }

  private handleMoreRemoteDesktop(): void {
    const mid = this.detail?.session?.machineId ?? '';
    this.moreMenuOpen = false;
    if (mid.length > 0) {
      this.openMachineRemoteDesktop(mid);
    }
  }

  private handleUnarchiveCurrentSession(): void {
    const eng = AppStore.instance.getEngine();
    if (eng !== null) {
      const mid = this.effectiveMachineId();
      const sid = this.sessionId;
      const title = this.sessionTitle();
      eng.archiveSessionTree(mid, sid, false).then(() => {
        AppStore.instance.showToast(archiveToastText(title, false, 0, false), () => {
          const e = AppStore.instance.getEngine();
          if (e !== null) e.archiveSessionTree(mid, sid, true, 6, []).catch(() => {});
        });
      }).catch(() => hilog.warn(0, 'Hermesh', 'Unarchive failed'));
    }
  }

  private copyAgentStepReply(step: RichTranscriptStepDto): void {
    const payload = step.copyableTurnReply.length > 0 ? step.copyableTurnReply : step.text;
    copyTextToClipboard(payload);
    this.copiedReplyStepId = step.id;
    setTimeout(() => {
      if (this.copiedReplyStepId === step.id) {
        this.copiedReplyStepId = '';
      }
    }, 1500);
  }

  private handleInterruptCurrentSession(): void {
    const eng = AppStore.instance.getEngine();
    if (eng !== null) {
      const force: boolean = this.stopTapSessionId === this.sessionId;
      this.stopTapSessionId = this.sessionId;
      eng.interruptSession(this.effectiveMachineId(), this.sessionId, force).catch(() => {});
    }
  }

  private handleContinueInCurrentFolder(): void {
    const sw = this.detail?.failedWorkspaceSwitch ?? null;
    if (sw !== null) {
      this.continueInCurrentFolder(sw);
    }
  }

  private handleRetryWorkspaceSwitch(): void {
    const sw = this.detail?.failedWorkspaceSwitch ?? null;
    if (sw !== null) {
      this.retryFailedWorkspaceSwitch(sw);
    }
  }

  private handleRetrySessionFailure(): void {
    const eng = AppStore.instance.getEngine();
    if (eng !== null) {
      eng
        .sendRichMessage(
          this.effectiveMachineId(),
          this.sessionId,
          L('Continue the interrupted task.')
        )
        .catch(() => hilog.warn(0, 'Hermesh', 'Retry message failed'));
    }
  }

  private handleMoveQueuedRunUp(runId: string, idx: number): void {
    const runs = this.detail?.queuedRuns ?? [];
    if (idx > 0 && idx < runs.length) {
      this.runQueueOp('REORDER', runId, runs[idx - 1].runId);
    }
  }

  private handleMergeAllQueuedRuns(): void {
    const runs = this.detail?.queuedRuns ?? [];
    this.mergeAllQueuedRuns(runs);
  }

  private handleResumeOrSteerQueue(): void {
    if (this.detail !== null && this.detail.queuePaused) {
      this.runQueueOp('RESUME_QUEUE');
    } else {
      const runs = this.detail?.queuedRuns ?? [];
      this.steerAllQueuedRuns(runs);
    }
  }

  private stepQuestionDelta(delta: number): void {
    const total = this.detail?.pendingRequests[0]?.questionSteps.length ?? 0;
    const cur = this.clampedQuestionIdx(total);
    const nextIdx = cur + delta;
    if (nextIdx >= 0 && nextIdx < total) {
      this.inlinePromptFocused = false;
      this.questionStepIdx = nextIdx;
    }
  }

  private handleQuestionInputSubmit(): void {
    const req = this.detail?.pendingRequests[0] ?? null;
    if (req === null) {
      return;
    }
    if (this.areAllRequiredQuestionsAnswered(req.questionSteps)) {
      this.submitQuestionWizard(req, false);
    } else if (req.questionSteps.length > 1) {
      const nxt = this.nextUnansweredQuestionStep(req.questionSteps, this.questionStepIdx);
      if (nxt >= 0) {
        this.questionStepIdx = nxt;
      }
    }
  }

  private handleQuestionAction(dismiss: boolean): void {
    const req = this.detail?.pendingRequests[0] ?? null;
    if (req !== null) {
      this.submitQuestionWizard(req, dismiss);
    }
  }

  private advanceToNextUnansweredQuestion(): void {
    const req = this.detail?.pendingRequests[0] ?? null;
    if (req !== null) {
      const nxt = this.nextUnansweredQuestionStep(
        req.questionSteps,
        this.clampedQuestionIdx(req.questionSteps.length)
      );
      if (nxt >= 0) {
        this.inlinePromptFocused = false;
        this.questionStepIdx = nxt;
      }
    }
  }

  private handleQuestionHorizontalSwipe(offsetX: number): void {
    const total = this.detail?.pendingRequests[0]?.questionSteps.length ?? 0;
    if (total <= 1 || this.inlinePromptFocused || this.requestSubmitting) {
      return;
    }
    const cur = this.clampedQuestionIdx(total);
    if (offsetX < -36 && cur + 1 < total) {
      this.questionStepIdx = cur + 1;
    } else if (offsetX > 36 && cur > 0) {
      this.questionStepIdx = cur - 1;
    }
  }

  private async handleGrantFullAccessApproval(): Promise<void> {
    const req = this.detail?.pendingRequests[0] ?? null;
    if (req !== null) {
      this.approvalScope = 'full_access';
      this.approvalPickedFullInModes = false;
      this.approvalShowingModes = false;
      if (await this.applyRuntimeMode('full_access')) {
        await this.submitRuntimeDecision(req, 'accept_for_session');
      }
    }
  }

  private handleApproveActiveTool(): void {
    const req = this.detail?.pendingRequests[0] ?? null;
    const ap = req?.toolApproval ?? null;
    if (req !== null && ap !== null) {
      this.approveToolWithScope(req, ap);
    }
  }

  private handleDeclineActiveRequest(): void {
    const req = this.detail?.pendingRequests[0] ?? null;
    if (req !== null && !this.requestSubmitting) {
      this.submitRuntimeDecision(req, 'decline');
    }
  }

  private handleReviseActivePlan(): void {
    const req = this.detail?.pendingRequests[0] ?? null;
    if (req !== null && this.planFeedbackText.trim().length > 0) {
      this.submitRuntimeDecision(req, 'revise_plan', this.planFeedbackText.trim());
    }
  }

  private handleApproveActivePlan(): void {
    const req = this.detail?.pendingRequests[0] ?? null;
    if (req !== null) {
      this.submitRuntimeDecision(req, 'approve_plan');
    }
  }

  private handleSecretInputAction(dismiss: boolean): void {
    const req = this.detail?.pendingRequests[0] ?? null;
    if (req !== null) {
      this.submitSecretInputRequest(req, dismiss);
    }
  }

  private handleStopSelectedBgTask(): void {
    const id = this.selectedBackgroundTask()?.taskId ?? '';
    if (id.length > 0) {
      this.stopBgTask(id);
    }
  }

  private copyCurrentGitBranch(): void {
    const b = this.detail?.session?.branch ?? '';
    if (b.length > 0) {
      copyTextToClipboard(b);
      AppStore.instance.showToast(L('Copied'));
    }
  }

  private openCurrentGitPrUrl(): void {
    const sess = this.detail?.session ?? null;
    const url = sess !== null ? this.gitGithubUrl(sess) : '';
    if (url.length > 0) {
      this.gitPopoverOpen = false;
      AppStore.instance.openExternalUrl(url);
    }
  }

  private triggerPrimaryGitDeliveryAction(): void {
    const sess = this.detail?.session ?? null;
    if (sess !== null) {
      const primary = this.primaryGitQuickAction(sess);
      if (primary.id.length > 0) {
        this.sendQuickPrompt(L(primary.askKey));
      }
    }
  }

  private async discardOfflineQueuedSession(): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    try {
      await eng.deleteSession(this.effectiveMachineId(), this.sessionId);
      AppStore.instance.clearComposerDraft(this.sessionId);
      AppStore.instance.closeSession();
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    }
  }

  private currentPreferredGitQuickActionId(): string {
    const sess = this.detail?.session ?? null;
    return sess !== null ? this.preferredGitQuickActionId(sess) : '';
  }

  private rememberCurrentGitQuickAction(actionId: string): void {
    const sess = this.detail?.session ?? null;
    if (sess !== null) this.rememberGitQuickAction(sess, actionId);
  }

  private currentGitGithubLabel(): string {
    const sess = this.detail?.session ?? null;
    return sess !== null ? this.gitGithubLabel(sess) : '';
  }

  private currentGitCompareUrl(): string {
    const sess = this.detail?.session ?? null;
    return sess !== null ? this.gitCompareUrlFor(sess) : '';
  }

  private currentGitPrStateLabel(pr: SessionPullRequestDto): string {
    const sess = this.detail?.session ?? null;
    return sess !== null ? this.gitPrStateLabel(pr, sess) : '';
  }

  private confirmPendingProviderSwitch(): void {
    const sw = this.pendingProviderSwitch;
    if (sw !== null) {
      this.commitModelAndEffortSelection(sw.providerId, sw.modelSlug, sw.effort, true);
    }
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Row() {
        if (!(this.sidePanelOpen && this.sideWide && this.sidePanelMax)) {
          Column() {
            if (this.shareGoneName.length > 0) {
              this.renderSharedGoneView()
            } else {
              this.mainSession()
            }
          }.layoutWeight(1).height('100%')
        }
        if (this.sidePanelOpen && this.sideWide) {
          Column() {
            this.renderWideSidePanelStrip()
            Column() {
              this.renderWideSidePanelBody()
            }.layoutWeight(1).width('100%')
            .safeAreaPadding({ bottom: this.activeSideTab()?.kind === 'side' ? 0 : this.bottomInsetVp })
          }
          .width(this.sidePanelMax ? '100%' : '45%')
          .constraintSize({ minWidth: 380 })
          .height('100%')
          .safeAreaPadding({ top: this.topInsetVp })
          .backgroundColor(this.palette.bg)
          .border({ width: { left: this.sidePanelMax ? 0 : 1 }, color: this.palette.border })
        }
      }.width('100%').height('100%')

      // Narrow-screen Side Chat hosted in native API 26 bindSheet
      Column()
        .width(0)
        .height(0)
        .hitTestBehavior(HitTestMode.None)
        .bindSheet(this.showingSide && !this.sideWide && this.sideInfo !== null, this.renderNarrowSideChatSheet(), {
          height: '82%',
          preferType: SheetType.BOTTOM,
          dragBar: true,
          showClose: false,
          backgroundColor: this.palette.bg,
          systemMaterial: hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THICK, false),
          onWillDismiss: (action: DismissSheetAction) => {
            this.showingSide = false;
            action.dismiss();
          },
        })
    }.width('100%').height('100%')
    .onSizeChange((_old: SizeOptions, next: SizeOptions) => {
      // Resolve the scroll limit against the page, not the FIT_CONTENT sheet.
      this.bgListMaxHeight = Math.min(520, Number(next.height) * 0.6);
      // Allow opening when switching the sidebar to its 74vp rail makes room.
      this.sideWide = Math.max(Number(next.width), AppStore.instance.windowWidthVp - 74) >= 780;
      if (!this.sideWide) {
        this.sidePanelMax = false;
        this.sidePanelOpen = false;
      }
    })
  }

  @Builder
  renderNarrowSideChatSheet() {
    Column() {
      if (this.sideInfo !== null) {
        this.sidePanel()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.palette.bg)
  }

  @Builder
  renderSidePanelNewMenu() {
    Menu() {
      MenuItem({
        symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.difference')).fontColor([this.palette.ink]),
        content: L('Changes'),
      })
        .onClick(() => {
          this.openWideSidePanel('changes');
        })
      if (!(this.detail?.shareInfo.isSharedWithMe ?? false)) {
        MenuItem({
          symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.folder')).fontColor([this.palette.ink]),
          content: L('Project Files'),
        })
          .onClick(() => {
            this.openWideSidePanel('files');
          })
      }
    }
  }

  @Builder
  renderWideSidePanelStrip() {
    Row({ space: 6 }) {
      Scroll() {
        Row({ space: 6 }) {
          ForEach(
            this.sidePanelTabs,
            (tab: SidePanelTabDto) => {
              Row({ space: 5 }) {
                if (tab.kind === 'side') {
                  HermeshSymbol({
                    name: 'bubble.left',
                    sizeVp: 14,
                    color: this.sidePanelActiveTab === tab.id ? this.palette.brandAccent : this.palette.inkSecondary,
                  })
                } else if (tab.kind === 'changes') {
                  HermeshSymbol({
                    name: 'plusminus',
                    sizeVp: 14,
                    color: this.sidePanelActiveTab === tab.id ? this.palette.brandAccent : this.palette.inkSecondary,
                  })
                } else if (tab.kind === 'files') {
                  HermeshSymbol({
                    name: 'folder',
                    sizeVp: 14,
                    color: this.sidePanelActiveTab === tab.id ? this.palette.brandAccent : this.palette.inkSecondary,
                  })
                } else {
                  SessionFileIconView({
                    name: tab.kind === 'attachment' ? (tab.attachment?.name ?? tab.path) : tab.path,
                    isDir: false,
                    sizeVp: 15,
                    isDark: this.palette.isDark,
                  })
                }
                Text(this.sidePanelTabTitle(tab))
                  .fontSize(13)
                  .fontWeight(this.sidePanelActiveTab === tab.id ? FontWeight.Medium : FontWeight.Regular)
                  .fontColor(this.sidePanelActiveTab === tab.id ? this.palette.ink : this.palette.inkSecondary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .constraintSize({ maxWidth: 140 })
                if (this.sidePanelActiveTab === tab.id) {
                  Button({ type: ButtonType.Circle, stateEffect: true }) {
                    HermeshSymbol({
                      name: 'xmark',
                      sizeVp: 10,
                      color: this.palette.inkSecondary,
                      strokeWidth: 2.1,
                    })
                  }
                  .buttonStyle(ButtonStyleMode.TEXTUAL)
                  .backgroundColor(Color.Transparent)
                  .padding(0)
                  .width(20)
                  .height(20)
                  .accessibilityText(L('Close'))
                  .onClick(() => {
                    this.closeSidePanelTab(tab.id);
                  })
                }
              }
              .height(34)
              .padding({ left: 11, right: this.sidePanelActiveTab === tab.id ? 4 : 11 })
              .backgroundColor(
                this.sidePanelActiveTab === tab.id ? this.palette.surface : this.palette.surfaceElevated
              )
              .borderRadius(17)
              .border({
                width: 0.5,
                color: this.sidePanelActiveTab === tab.id ? this.palette.brandAccent : this.palette.border,
              })
              .onClick(() => {
                this.selectSidePanelTab(tab.id);
              })
            },
            (tab: SidePanelTabDto) => `side-tab-${tab.id}-${this.sidePanelActiveTab}-${this.palette.isDark}`
          )
        }
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .layoutWeight(1)

      // Trailing compact capsule (＋, Enlarge/Shrink, Hide) matching iOS SessionSidePanel.swift:296-322
      Row({ space: 2 }) {
        Button({ type: ButtonType.Circle, stateEffect: true }) {
          HermeshSymbol({
            name: 'plus',
            sizeVp: 15,
            color: this.palette.ink,
            strokeWidth: 1.9,
          })
        }
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .backgroundColor(Color.Transparent)
        .padding(0)
        .id('side-panel-new')
        .width(34)
        .height(34)
        .accessibilityText(L('New Tab'))
        .bindMenu(this.renderSidePanelNewMenu())

        Button({ type: ButtonType.Circle, stateEffect: true }) {
          HermeshSymbol({
            name: this.sidePanelMax ? 'arrow.down.right.and.arrow.up.left' : 'arrow.up.left.and.arrow.down.right',
            sizeVp: 14,
            color: this.palette.ink,
            strokeWidth: 1.85,
          })
        }
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .backgroundColor(Color.Transparent)
        .padding(0)
        .id('side-panel-max')
        .width(34)
        .height(34)
        .accessibilityText(this.sidePanelMax ? L('Shrink') : L('Enlarge'))
        .onClick(() => {
          this.sidePanelMax = !this.sidePanelMax;
        })

        Button({ type: ButtonType.Circle, stateEffect: true }) {
          HermeshSymbol({
            name: 'sidebar.right',
            sizeVp: 15,
            color: this.palette.brandAccent,
            strokeWidth: 1.85,
          })
        }
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .backgroundColor(Color.Transparent)
        .padding(0)
        .id('side-panel-hide')
        .width(34)
        .height(34)
        .accessibilityText(L('Hide Side Panel'))
        .onClick(() => {
          this.sidePanelOpen = false;
          this.showingSide = false;
          this.sidePanelMax = false;
        })
      }
      .height(38)
      .padding({ left: 3, right: 3 })
      .backgroundColor(this.palette.surface)
      .borderRadius(19)
      .border({ width: 0.5, color: this.palette.border })
    }
    .id('side-panel-strip')
    .width('100%')
    .padding({ left: 10, right: 10, top: 6, bottom: 6 })
    .border({ width: { bottom: 0.5 }, color: this.palette.borderSubtle })
  }

  @Builder
  renderWideSidePanelBody() {
    if (this.activeSideTab() === null) {
      Column().width('100%').height('100%')
    } else if (this.activeSideTab()!.kind === 'side') {
      if (this.sideInfo !== null) {
        this.sidePanel()
      } else {
        Column({ space: 10 }) {
          HermeshSymbol({
            name: 'bubble.left',
            sizeVp: 26,
            color: this.palette.inkTertiary,
          })
          Text(L('Side Chat'))
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.ink)
          Text(L('Hermesh on %@ needs an update before it can have side chats', this.detail?.session?.machineName ?? this.effectiveMachineId()))
            .fontSize(12.5)
            .fontColor(this.palette.inkSecondary)
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .height('100%')
        .padding(24)
        .justifyContent(FlexAlign.Center)
      }
    } else if (this.activeSideTab()!.kind === 'changes') {
      SessionChangesSheetView({
        sessionId: this.sessionId,
        machineId: this.effectiveMachineId(),
        turnOrdinal: this.activeSideTab()!.turnOrdinal,
        palette: this.palette,
        embedded: true,
        onOpenFile: (path: string, turnId: string) => {
          this.openSideTab(buildSidePanelTab({ kind: 'file', path, turnId }));
        },
      })
    } else if (this.activeSideTab()!.kind === 'file') {
      Column() {
        SessionFileRouteView({
          route: this.buildRouteForSideTab(this.activeSideTab()!),
          palette: this.palette,
          embedded: true,
          showFolderDrawerBar: !(this.detail?.shareInfo.isSharedWithMe ?? false),
          onPageTitle: (title: string) => {
            const tab = this.activeSideTab();
            if (tab !== null) this.updateSidePanelPageTitle(tab.id, title);
          },
          onOpenFolderDrawer: () => {
            this.revealPathInSideTree(this.activeSideTab()!.path);
            this.sidePanelDrawerOpen = true;
          },
        })
      }
      .width('100%')
      .height('100%')
      .bindSheet(this.sidePanelDrawerOpen, this.renderSideFilesDrawerSheet(), {
        height: '64%',
        preferType: SheetType.BOTTOM,
        dragBar: true,
        showClose: false,
        backgroundColor: this.palette.bg,
        systemMaterial: hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THICK, false),
        onWillDismiss: (action: DismissSheetAction) => {
          this.sidePanelDrawerOpen = false;
          action.dismiss();
        },
      })
    } else if (this.activeSideTab()!.kind === 'attachment') {
      SessionAttachmentRouteView({
        route: this.buildRouteForSideTab(this.activeSideTab()!),
        palette: this.palette,
        embedded: true,
        onPageTitle: (title: string) => {
          const tab = this.activeSideTab();
          if (tab !== null) this.updateSidePanelPageTitle(tab.id, title);
        },
      })
    } else {
      this.renderSideFilesPanel(false)
    }
  }

  @Builder
  renderSideFilesDrawerSheet() {
    Column() {
      Row({ space: 8 }) {
        Text(L('Project Files'))
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.ink)
          .layoutWeight(1)
        this.renderSheetCloseButton(() => {
          this.sidePanelDrawerOpen = false;
        })
      }
      .width('100%')
      .padding({ left: 14, right: 12, top: 10, bottom: 8 })
      .border({ width: { bottom: 0.5 }, color: this.palette.borderSubtle })

      this.renderSideFilesPanel(true)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.palette.bg)
  }

  @Builder
  renderSideFilesPanel(inDrawer: boolean = false) {
    Column({ space: 0 }) {
      if (!inDrawer) {
        Row({ space: 8 }) {
          Text(this.detail?.session?.projectId ? this.detail.session.projectId : L('Project Files'))
            .fontFamily('monospace')
            .fontSize(12.5)
            .fontColor(this.palette.inkSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          Button({ type: ButtonType.Circle, stateEffect: true }) {
            HermeshSymbol({
              name: 'arrow.clockwise',
              sizeVp: 13,
              color: this.palette.inkSecondary,
              strokeWidth: 2.0,
            })
          }
          .padding(0)
          .width(28)
          .height(28)
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(this.palette.surfaceElevated)
          .accessibilityText(L('Refresh'))
          .onClick(() => {
            this.sideTreeCache.clear();
            this.sideTreeExpanded = [];
            void this.loadSideTreeDir('');
          })
        }
        .width('100%')
        .padding({ left: 14, right: 12, top: 8, bottom: 8 })
        .border({ width: { bottom: 0.5 }, color: this.palette.borderSubtle })
      }

      if (this.sideTreeLoading.includes('') && !this.sideTreeCache.has('')) {
        Column({ space: 8 }) {
          LoadingProgress()
            .width(24)
            .height(24)
            .color(this.palette.inkSecondary)
          Text(L('Reading the session…'))
            .fontSize(12.5)
            .fontColor(this.palette.inkSecondary)
        }
        .width('100%')
        .padding(24)
        .justifyContent(FlexAlign.Center)
      } else if (this.sideFilesError.length > 0) {
        Text(this.sideFilesError)
          .fontSize(13)
          .fontColor(this.palette.danger)
          .padding(20)
          .width('100%')
          .textAlign(TextAlign.Center)
      } else if (this.buildSideTreeRows().length === 0) {
        Text(L('No files yet'))
          .fontSize(13)
          .fontColor(this.palette.inkSecondary)
          .padding(20)
          .width('100%')
          .textAlign(TextAlign.Center)
      } else {
        List({ space: 0 }) {
          ForEach(
            this.buildSideTreeRows(),
            (row: SideTreeRow) => {
              ListItem() {
                Button({ type: ButtonType.Normal, stateEffect: true }) {
                  Row({ space: 8 }) {
                    if (row.isDir) {
                      HermeshSymbol({
                        name: row.expanded ? 'chevron.down' : 'chevron.right',
                        sizeVp: 10.5,
                        color: this.palette.inkTertiary,
                        strokeWidth: 2.0,
                      })
                    } else {
                      Row().width(10.5)
                    }
                    SessionFileIconView({
                      name: row.name,
                      isDir: row.isDir,
                      sizeVp: 16,
                      isDark: this.palette.isDark,
                    })
                    Text(row.name)
                      .fontSize(13.5)
                      .fontColor(this.palette.ink)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .layoutWeight(1)
                    if (row.loading) {
                      LoadingProgress().width(14).height(14).color(this.palette.inkTertiary)
                    } else if (!row.isDir) {
                      Text(formatByteCount(row.sizeBytes))
                        .fontSize(11)
                        .fontColor(this.palette.inkTertiary)
                    }
                  }
                  .width('100%')
                }
                .width('100%')
                .borderRadius(0)
                .buttonStyle(ButtonStyleMode.TEXTUAL)
                .backgroundColor(Color.Transparent)
                .padding({ left: 12 + row.depth * 16, right: 14, top: 9, bottom: 9 })
                .onClick(() => {
                  if (row.isDir) {
                    this.toggleSideTreeDir(row.path);
                  } else {
                    this.sidePanelDrawerOpen = false;
                    this.openSideTab(buildSidePanelTab({ kind: 'file', path: row.path }));
                  }
                })
              }
            },
            (row: SideTreeRow) =>
              `side-tree-${this.sideTreeVersion}-${row.path}-${row.expanded ? 'e' : 'c'}-${row.loading ? 'l' : 'i'}`
          )
        }
        .width('100%')
        .layoutWeight(1)
      }
    }
    .width('100%')
    .layoutWeight(1)
    .backgroundColor(this.palette.bg)
  }

  @Builder
  sidePanel() {
    SideChatPanel({
      keyboardOpen: this.keyboardHeightVp > 0, bottomInsetVp: this.bottomInsetVp,
      parentId: this.sessionId, machineId: this.effectiveMachineId(), info: this.sideInfo!,
      quoteVersion: this.sideQuoteVersion,
      palette: this.palette, mainStatus: this.detail?.session?.status ?? '',
      bring: (step: RichTranscriptStepDto, text: string) => { this.bringToMain(step, text); },
      jumpToMainQuote: (itemId: string, text: string) => {
        if (!this.sideWide) this.showingSide = false;
        this.scrollToQuotedItem(itemId, text);
      },
      openFile: (path: string, line: number, end: number) => {
        if (!this.sideWide) this.showingSide = false;
        this.pushFileRoute(path, '', line, end);
      },
      openAttachment: (att: AttachmentRefDto) => {
        if (!this.sideWide) this.showingSide = false;
        this.pushAttachmentRoute(att);
      },
      close: () => {
        if (this.sideWide) {
          this.closeSidePanelTab('side');
        } else {
          this.showingSide = false;
        }
      },
    })
  }

  @Builder
  renderSharedGoneView() {
    Column({ space: 14 }) {
      HermeshSymbol({
        name: 'link',
        sizeVp: 44,
        color: this.palette.inkSecondary,
      })
      Text(L('%@ stopped sharing this session', this.shareGoneName))
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.palette.ink)
        .textAlign(TextAlign.Center)
      Text(L('What this device saved of it is cleared. To see it again, %@ needs to invite you again.', this.shareGoneName))
        .fontSize(14)
        .fontColor(this.palette.inkSecondary)
        .textAlign(TextAlign.Center)
      Button(L('OK'))
        .width(220)
        .height(46)
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.fixed_light_content'))
        .buttonStyle(ButtonStyleMode.EMPHASIZED)
        .backgroundColor(this.palette.brandAccent)
        .borderRadius(14)
        .onClick(() => {
          AppStore.instance.closeSession();
        })
    }
    .width('100%')
    .height('100%')
    .padding(32)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.palette.bg)
  }

  @Builder
  mainSession() {
    Stack({ alignContent: Alignment.Top }) {
      Column() {
        if (this.detail === null) {
          Column({ space: 12 }) {
            MovingMarkView({
              sizeVp: 28,
              motion: 'pulse',
              isDark: this.palette.isDark,
            })
            Text(L('Reading the session…'))
              .fontSize(13)
              .fontColor(this.palette.inkSecondary)
          }
          .width('100%')
          .layoutWeight(1)
          .padding({ top: this.topInsetVp + 56 })
          .justifyContent(FlexAlign.Center)
        } else {
          // Main Scrollable Transcript List (scrolls smoothly behind the frosted floating top bar)
          Stack({ alignContent: this.heldLeft ? Alignment.BottomStart : Alignment.BottomEnd }) {
            this.renderTranscriptList()
            AgentQuotaStrip({ hasItems: $hasQuotaItems, palette: this.palette, heldLeft: this.heldLeft, aboveButton: !this.followEnd })
            if (!this.followEnd) {
              Button({ type: ButtonType.Capsule }) {
                Row({ space: 6 }) {
                  if (this.bottomLabel()) {
                    if (this.detail.pendingRequests[0]?.kind === 'question' || this.detail.pendingRequests[0]?.kind === 'plan_review') {
                      AgentLogoView({ agentId: this.agentRawId(), sizeVp: 18, isDark: this.palette.isDark })
                    }
                    Text(this.bottomLabel()).fontSize(13).fontColor(this.palette.ink).maxLines(1)
                  }
                  SymbolGlyph($r('sys.symbol.arrow_down')).fontSize(22).fontColor([this.palette.ink])
                }.padding({ left: 11, right: 11 })
              }
                .id('session-bottom')
                .accessibilityText(this.bottomLabel() || L('Scroll to bottom'))
                .height(44)
                .padding(0)
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor(this.palette.surface)
                .border({ width: 1, color: this.palette.border })
                .margin({ left: 16, right: 16, bottom: 12 })
                .onClick(() => {
                  this.resumeTail();
                  this.scrollToTranscriptEnd(true);
                })
            }
          }
          .width('100%')
          .layoutWeight(1)
          .bindContentCover($$this.galleryOpen, this.gallery)


          // Pinned Bottom Stack: ONLY Collaborator Proposals + ToolApproval / SecretInput
          this.renderBottomPinnedStack()

          // Persistent Composer (hidden while inline question/plan feedback TextInput is focused) or ObserverBar
          this.renderComposerArea()
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(this.palette.bg)

      // Floating Frosted Top Bar (extends behind status bar)
      this.renderTopBar()

      if (this.archiveModalOpen) {
        ArchiveConfirmModal({
          title: this.sessionTitle(), check: this.archiveCheck, palette: this.palette,
          onClose: () => { this.archiveModalOpen = false; },
          onConfirm: (files: string[]) => {
            const chk = this.archiveCheck;
            const keeps = chk !== null && chk.localFiles.length > 0 && files.length === 0;
            this.commitArchiveSession(
              files,
              chk !== null ? Math.max(chk.childCount, this.detail?.session?.childCount ?? 0) : 0,
              keeps
            );
          },
        })
      }

      if (this.deleteModalOpen) {
        NativeConfirmDialogHost({
          title: L('Delete…'),
          message: this.sessionTitle(),
          confirmLabel: L('Delete'),
          cancelLabel: L('Cancel'),
          destructive: true,
          palette: this.palette,
          onConfirm: () => {
            if (!this.actionModalBusy) {
              this.deleteModalOpen = false;
              void this.commitDeleteSessionFromMenu();
            }
          },
          onCancel: () => {
            if (!this.actionModalBusy) {
              this.deleteModalOpen = false;
            }
          },
        })
      }

      if (this.removeShareModalOpen) {
        NativeConfirmDialogHost({
          title: L('Remove This Share…'),
          message: this.sessionTitle(),
          confirmLabel: L('Remove'),
          cancelLabel: L('Cancel'),
          destructive: true,
          palette: this.palette,
          onConfirm: () => {
            if (!this.actionModalBusy) {
              this.removeShareModalOpen = false;
              void this.commitRemoveThisShare();
            }
          },
          onCancel: () => {
            if (!this.actionModalBusy) {
              this.removeShareModalOpen = false;
            }
          },
        })
      }
    }
    .width('100%')
    .height('100%')
    .bindSheet(this.modelSheetOpen || this.renameModalOpen ||
      (this.bgSheetOpen && this.detail !== null) || this.markModalOpen || this.rewindModalOpen || this.attachSheetOpen,
      this.renderSessionSheet(), {
        height: SheetSize.FIT_CONTENT,
        preferType: SheetType.BOTTOM,
        dragBar: true,
        showClose: false,
        backgroundColor: this.modelSheetOpen || this.bgSheetOpen ? this.palette.bg : this.palette.surface,
        systemMaterial: hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THICK, false),
        onWillDismiss: (action: DismissSheetAction) => {
          if ((this.rewindModalOpen && this.rewindBusy) ||
            (this.renameModalOpen && this.actionModalBusy)) return;
          if (this.modelSheetOpen) this.pendingProviderSwitch = null;
          if (this.bgSheetOpen) {
            this.confirmStopAllBg = false;
            this.selectedBgTaskId = '';
          }
          this.modelSheetOpen = false;
          this.renameModalOpen = false;
          this.bgSheetOpen = false;
          this.markModalOpen = false;
          this.rewindModalOpen = false;
          this.attachSheetOpen = false;
          action.dismiss();
        },
      })
  }

  @Builder
  renderSessionSheet() {
    Column() {
      if (this.modelSheetOpen) {
        this.renderModelPickerModal()
      } else if (this.renameModalOpen) {
        this.renderRenameSessionModal()
      } else if (this.bgSheetOpen) {
        this.renderBackgroundTasksSheet()
      } else if (this.markModalOpen) {
        this.renderMarkNoteModal()
      } else if (this.rewindModalOpen) {
        this.renderRewindForkModal()
      } else if (this.attachSheetOpen) {
        this.renderAttachAndModeModal()
      }
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 10, bottom: 22 })
  }

  // --- Top Bar, Collaborator Faces & Anchored Action Menu ---

  @Builder
  renderAgentIcon(agentIdOrName: string, sizeVp: number) {
    AgentLogoView({
      agentId: agentIdOrName,
      sizeVp: sizeVp,
      isDark: this.palette.isDark,
    })
  }

  @Builder
  renderTopBar() {
    Stack({ alignContent: Alignment.Center }) {
      // Layer 1: Left & Right 40vp circular vector action buttons
      Row({ space: 8 }) {
        if (this.showBackButton) {
          Button({ type: ButtonType.Circle, stateEffect: true }) {
            HermeshSymbol({
              name: 'chevron.left',
              sizeVp: 18,
              color: this.palette.ink,
              strokeWidth: 2.0,
            })
          }
          .padding(0)
          .width(40)
          .height(40)
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(this.palette.surface)
          .border({ width: 0.5, color: this.palette.border })
          .systemMaterial(hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THIN, true))
          .visualEffect(hermeshPointLightEffect(this.palette.isDark, false))
          .id('session-back')
          .accessibilityText(L('Back'))
          .onClick(() => {
            AppStore.instance.closeSession();
          })
        } else if (!this.sidebarExpanded && !this.railVisible) {
          Badge({
            value: '',
            position: BadgePosition.RightTop,
            style: {
              badgeSize: this.attentionBadgeCount > 0 ? 8.5 : 0,
              badgeColor: this.palette.indicatorOrange,
            },
          }) {
            Button({ type: ButtonType.Circle, stateEffect: true }) {
              HermeshSymbol({
                name: 'sidebar.left',
                sizeVp: 18,
                color: this.palette.ink,
                strokeWidth: 1.9,
              })
            }
            .padding(0)
            .width(40)
            .height(40)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surface)
            .border({ width: 0.5, color: this.palette.border })
            .systemMaterial(hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THIN, true))
            .visualEffect(hermeshPointLightEffect(this.palette.isDark, false))
            .id('session-sessions')
            .accessibilityText(L('Sessions'))
            .onClick(() => {
              AppStore.instance.setDrawerOpen(true);
            })
          }
          .width(40)
          .height(40)
        } else {
          Row()
            .width(40)
            .height(40)
        }

        Blank()

        Row({ space: 6 }) {
          if (this.isObserverOnly()) {
            Button({ type: ButtonType.Circle, stateEffect: true }) {
              HermeshSymbol({ name: 'plusminus', sizeVp: 18, color: this.palette.ink })
            }.width(40).height(40).buttonStyle(ButtonStyleMode.NORMAL).backgroundColor(this.palette.surface)
              .accessibilityText(L('Changes')).onClick(() => { this.openSessionChangesSheet(0); })
          }
          if (this.detail !== null && this.detail.presence.length > 0 && !this.isObserverOnly()) {
            this.renderPresenceCircles()
          }

          if (this.sideWide && !this.sidePanelOpen) {
            Button({ type: ButtonType.Circle, stateEffect: true }) {
              HermeshSymbol({
                name: 'sidebar.right',
                sizeVp: 18,
                color: this.palette.ink,
                strokeWidth: 1.9,
              })
            }
            .width(40)
            .height(40)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surface)
            .border({ width: 0.5, color: this.palette.border })
            .systemMaterial(hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THIN, true))
            .visualEffect(hermeshPointLightEffect(this.palette.isDark, false))
            .id('session-side-panel-toggle')
            .accessibilityText(L('Show Side Panel'))
            .onClick(() => {
              this.openWideSidePanel(this.sideInfo !== null ? 'side' : 'changes');
            })
          }

          Badge({
            value: '',
            position: BadgePosition.RightTop,
            style: {
              badgeSize: this.sideInfo?.unread && !this.showingSide ? 10 : 0,
              badgeColor: this.palette.brandAccent,
            },
          }) {
            Button({ type: ButtonType.Circle, stateEffect: true }) {
              HermeshSymbol({
                name: 'ellipsis',
                sizeVp: 18,
                color: this.palette.ink,
              })
            }
            .width(40)
            .height(40)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surface)
            .border({ width: 0.5, color: this.palette.border })
            .systemMaterial(hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THIN, true))
            .visualEffect(hermeshPointLightEffect(this.palette.isDark, false))
            .id('session-more')
            .accessibilityText(this.sideInfo?.unread ? L('New answer in the side chat') : L('Session actions'))
            .onClick(() => {
              this.moreMenuOpen = !this.moreMenuOpen && this.detail?.session != null;
            })
            .bindMenu(this.moreMenuOpen, this.moreActions(), {
              onDisappear: () => { this.moreMenuOpen = false; },
              placement: Placement.BottomRight,
              backgroundColor: this.palette.surface,
            })
          }
        }
      }
      .width('100%')

      // Layer 2: Mathematically centered 42vp Title Capsule -> SessionInfoSheet
      Button({ type: ButtonType.Capsule, stateEffect: true }) {
        Column({ space: 1 }) {
          Text(this.sessionTitle())
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.ink)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })

          if (this.syncText.length > 0) {
            Text(this.syncText)
              .fontSize(10.5)
              .fontColor(this.syncOffline ? this.palette.warning : this.palette.inkSecondary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          } else if (this.detail !== null && this.detail.session !== null) {
            Row({ space: 4 }) {
              if (!this.isSessionMachineOnline(this.detail.session)) {
                Row()
                  .width(5.5)
                  .height(5.5)
                  .borderRadius(3)
                  .backgroundColor(this.palette.indicatorOrange)
              }
              Text(
                `${
                  this.detail.shareInfo.isSharedWithMe && this.detail.shareInfo.sharedByName.length > 0
                    ? `${this.detail.shareInfo.sharedByName} · `
                    : ''
                }${this.detail.session.machineName}/${this.detail.session.projectId}`
              )
                .fontSize(10.5)
                .fontColor(this.palette.inkSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
          }
        }
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      }
      .height(42)
      .padding({ left: 16, right: 16 })
      .constraintSize({
        maxWidth:
          this.detail !== null && this.detail.presence.length > 0 && !this.isObserverOnly()
            ? 166
            : 220,
      })
      .buttonStyle(ButtonStyleMode.NORMAL)
      .backgroundColor(this.palette.surface)
      .border({ width: 0.5, color: this.palette.border })
      .systemMaterial(hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THIN, true))
      .visualEffect(hermeshPointLightEffect(this.palette.isDark, false))
      .onClick(() => {
        this.openSessionInfoSheet();
      })
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: this.topInsetVp + 6, bottom: 8 })
    .backgroundBlurStyle(BlurStyle.COMPONENT_THIN, {
      colorMode: this.palette.isDark ? ThemeColorMode.DARK : ThemeColorMode.LIGHT,
      adaptiveColor: AdaptiveColor.DEFAULT,
      scale: 0.4,
    })
  }

  @Builder
  renderPresenceCircles() {
    if (this.detail !== null && this.detail.presence.length > 0) {
      Button({ type: ButtonType.Capsule, stateEffect: true }) {
        Row({ space: -6 }) {
          ForEach(
            this.detail.presence.slice(0, 2),
            (v: SessionViewerPresenceDto, idx: number) => {
              Stack({ alignContent: Alignment.BottomEnd }) {
                Stack() {
                  Row() {
                    Text(avatarInitialForName(v.name))
                      .fontSize(11)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.fixed_light_content'))
                  }
                  .width(24)
                  .height(24)
                  .borderRadius(12)
                  .justifyContent(FlexAlign.Center)
                  .backgroundColor(avatarColorForSeed(v.ownerId.length > 0 ? v.ownerId : v.name))

                  if (v.avatarUrl.trim().startsWith('https://')) {
                    Image(v.avatarUrl.trim())
                      .width(24)
                      .height(24)
                      .borderRadius(12)
                      .objectFit(ImageFit.Cover)
                  }
                }
                .width(24)
                .height(24)
                .borderRadius(12)
                .clip(true)
                .opacity(v.online ? 1.0 : 0.48)
                .border({ width: 1.5, color: this.palette.surface })

                if (v.online) {
                  Row()
                    .width(8)
                    .height(8)
                    .borderRadius(4)
                    .backgroundColor(this.palette.success)
                    .border({ width: 1.2, color: this.palette.surface })
                }
              }
              .zIndex(10 - idx)
            },
            (v: SessionViewerPresenceDto, idx: number) => `pres-${v.ownerId}-${v.online}-${v.avatarUrl}-${idx}`
          )
          if (this.detail.presence.length > 2) {
            Stack({ alignContent: Alignment.Center }) {
              Text(`+${this.detail.presence.length - 2}`)
                .fontSize(10)
                .fontWeight(FontWeight.Bold)
                .fontFeature('"tnum" 1')
                .fontColor(this.palette.inkSecondary)
            }
            .width(24)
            .height(24)
            .borderRadius(12)
            .backgroundColor(this.palette.surfaceElevated)
            .border({ width: 1.5, color: this.palette.surface })
            .zIndex(7)
          }
        }
        .alignItems(VerticalAlign.Center)
      }
      .height(40)
      .padding({ left: 8, right: 8 })
      .buttonStyle(ButtonStyleMode.NORMAL)
      .backgroundColor(this.palette.surface)
      .border({ width: 0.5, color: this.palette.border })
      .shadow(
        this.palette.isDark
          ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
          : {
              radius: 6,
              color: this.palette.shadowSmall,
              offsetX: 0,
              offsetY: 2,
            }
      )
      .onClick(() => {
        this.openShareWhoSheet();
      })
    }
  }

  @Builder
  renderBubbleMenuRow(iconName: string, label: string, subtitle: string, destructive: boolean, action: () => void, enabled: boolean = true) {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Row({ space: 10 }) {
        HermeshSymbol({
          name: iconName,
          sizeVp: 17,
          color: destructive ? this.palette.danger : this.palette.inkSecondary,
        })
        Column({ space: 1 }) {
          Text(label)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(destructive ? this.palette.danger : this.palette.ink)
          if (subtitle.length > 0) {
            Text(subtitle)
              .fontSize(11)
              .fontColor(this.palette.inkSecondary)
          }
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
    }
    .borderRadius(0)
    .buttonStyle(ButtonStyleMode.TEXTUAL)
    .backgroundColor(Color.Transparent)
    .width('100%')
    .padding({ left: 14, right: 14, top: 10, bottom: 10 })
    .id(iconName === 'bubble.left' ? 'session-side-chat' : '')
    .opacity(enabled ? 1.0 : this.palette.disabledOpacity)
    .enabled(enabled)
    .onClick(() => {
      action();
    })
  }

  @Builder
  renderMoreMenuRow(iconName: string, label: string, subtitle: string, destructive: boolean, action: () => void, enabled: boolean = true) {
    MenuItem(() => {
      this.renderSessionMenuLabel(iconName, label, subtitle, destructive);
    })
      .constraintSize({ minHeight: subtitle.length > 0 ? SESSION_MENU_SUBTITLE_ROW : SESSION_MENU_ROW })
      .padding({ left: SESSION_MENU_INSET, right: SESSION_MENU_INSET, top: 3, bottom: 3 })
      .id(iconName === 'bubble.left' ? 'session-side-chat' : '')
      .enabled(enabled)
      .onClick(() => { action(); })
  }

  @Builder
  renderSessionMenuLabel(iconName: string, label: string, subtitle: string, destructive: boolean) {
    Row({ space: SESSION_MENU_GAP }) {
      if (iconName === 'session.fork') {
        HermeshSymbol({ name: 'git.branch', sizeVp: 17, color: this.palette.inkSecondary })
      } else {
        SymbolGlyph(iconName === 'session.tasks' ? $r('sys.symbol.code_square') :
          resolveSystemSymbol(iconName) ?? $r('sys.symbol.folder'))
          .fontSize(17)
          .fontColor([destructive ? this.palette.danger : this.palette.inkSecondary])
      }
      Column({ space: 1 }) {
        Text(label)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(destructive ? this.palette.danger : this.palette.ink)
        if (subtitle.length > 0) {
          Text(subtitle).fontSize(11).fontColor(this.palette.inkSecondary)
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
  }

  @Builder
  renderRepositoryItems() {
    ForEach(
      this.addableProjectIds(),
      (repoId: string) => {
        this.renderMoreMenuRow('folder', L('Add Repository'),
          this.isSessionRunning() || this.detail?.session?.status === 'waiting'
            ? `${repoId} · ${L('Once the session is idle')}` : repoId,
          false, () => { this.addRepositoryToSession(repoId); })
      },
      (repoId: string) => `add-repo-${repoId}`
    )
  }

  @Builder
  renderRepositoryMenu() {
    Menu() {
      this.renderRepositoryItems()
    }
    .width(SESSION_MENU_WIDTH)
    .padding(4)
  }

  @Builder
  renderGitMenuLabel(gm: SessionGitMemberDto) {
    Row({ space: SESSION_MENU_GAP }) {
      Text(gm.projectId)
        .fontSize(12.5)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.palette.ink)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
      Text(
        gm.pullRequests.length > 0
          ? `PR #${gm.pullRequests[0].number}${gm.pullRequests.length > 1 ? ` +${gm.pullRequests.length - 1}` : ''}`
          : gm.state === 'dirty' || gm.dirtyFiles > 0
            ? (gm.dirtyFiles === 1 ? L('1 uncommitted file') : L('%lld uncommitted files', Math.max(1, gm.dirtyFiles)))
            : gm.state === 'unpushed' || gm.commitsAhead > 0
              ? (Math.max(1, gm.commitsAhead) === 1 ? L('1 local commit unpushed') : L('%lld local commits unpushed', Math.max(1, gm.commitsAhead)))
              : gm.state === 'pushed'
                ? L('Committed & pushed')
                : gm.state === 'merged'
                  ? L('Merged')
                  : L('No code changes')
      )
        .fontSize(11.5)
        .fontColor(
          gm.state === 'dirty' || gm.state === 'unpushed' || gm.dirtyFiles > 0 || gm.commitsAhead > 0
            ? this.palette.gitDirty
            : gm.state === 'merged' || gm.pullRequests[0]?.state === 'merged'
              ? this.palette.gitMergedBadge
              : gm.state === 'pushed' || gm.pullRequests.length > 0
                ? this.palette.gitAdd
                : this.palette.inkSecondary
        )
      if (gm.pullRequests.length > 0 && /^https?:\/\//i.test(gm.pullRequests[0].url)) {
        HermeshSymbol({
          name: 'arrow.up.right',
          sizeVp: 11,
          color: this.palette.inkSecondary,
          strokeWidth: 2.0,
        })
      }
    }
    .width('100%')
    .padding({ top: 3, bottom: 3 })
  }

  @Builder
  moreActions() {
    if (this.detail !== null && this.detail.session !== null) {
      Menu() {
        if (this.sideInfo !== null) {
          this.renderMoreMenuRow('bubble.left', L('Side Chat'), this.sideInfo.unread ? L('New answer') :
            this.sideInfo.turns > 0 ? L('%lld questions', this.sideInfo.turns) : L('Read-only'), false, () => {
            this.openSide();
          })
        }
        this.renderMoreMenuRow('wifi', L('Network Diagnostics'), '', false, () => {
          this.moreMenuOpen = false;
          AppStore.instance.pushRoute(createRouteEntry('NetworkDiagnostics', '', this.effectiveMachineId()));
        })
        if (this.detail.shareInfo.isSharedWithMe) {
          this.renderMoreMenuRow('plusminus', L('Changes'), '', false, () => {
            this.openSessionChangesSheet(0);
          })
          if (this.detail.presence.length > 0) {
            this.renderMoreMenuRow('person.2', L('Who’s Here'), '', false, () => {
              this.openShareWhoSheet();
            })
          }
          this.renderMoreMenuRow('trash', L('Remove This Share…'), '', true, () => {
            this.moreMenuOpen = false;
            this.removeShareModalOpen = true;
          })
        } else {
          this.renderMoreMenuRow('folder', L('Project Files'), '', false, () => {
            this.pushFolderRoute('');
          })

          if (this.detail.session.gitMembers.length > 0) {
            ForEach(
              this.detail.session.gitMembers,
              (gm: SessionGitMemberDto) => {
                MenuItem(() => { this.renderGitMenuLabel(gm); })
                  .height(SESSION_MENU_ROW)
                  .padding({ left: SESSION_MENU_INSET, right: SESSION_MENU_INSET })
                  .onClick(() => {
                    if (gm.pullRequests.length > 0 && /^https?:\/\//i.test(gm.pullRequests[0].url)) {
                      this.gitPopoverOpen = false;
                      AppStore.instance.openExternalUrl(gm.pullRequests[0].url);
                    }
                  })
              },
              (gm: SessionGitMemberDto) => `gm-${gm.projectId}-${gm.state}-${gm.dirtyFiles}-${gm.commitsAhead}`
            )
          }

          if (this.sessionHasChanges(this.detail.session)) {
            this.renderMoreMenuRow('plusminus', L('Changes'), '', false, () => {
              this.openSessionChangesSheet(0);
            })
          }

          if (this.detail.backgroundTasks.length > 0) {
            this.renderMoreMenuRow(
              'session.tasks',
              L('Background Tasks'),
              this.detail.activeBackgroundCount > 0 ? L('%lld running', this.detail.activeBackgroundCount) : '',
              false,
              () => {
                this.moreMenuOpen = false;
                this.selectedBgTaskId = '';
                this.confirmStopAllBg = false;
                this.bgSheetOpen = true;
              }
            )
          }

          if (!this.detail.session.isHer) {
            if (AppStore.instance.world.sharingAvailable || AppStore.instance.world.status.selfHosted) {
              this.renderMoreMenuRow('person.badge.plus', L('Invite to Collaborate…'), '', false, () => {
                this.openCollaborateInviteSheet();
              })
            }

            if (this.detail.shareInfo.shares.length > 0 || this.detail.presence.length > 0) {
              this.renderMoreMenuRow('person.2', L('Who’s Here'), '', false, () => {
                this.openShareWhoSheet();
              })
            }

            if (this.detail.publishInfo.canPublish) {
              this.renderMoreMenuRow('square.and.arrow.up', L('Share…'), '', false, () => {
                this.openPublishWebSheet();
              })
            }

            if (this.sessionTurnCount() > 0 && this.isSessionMachineOnline(this.detail.session)) {
              this.renderMoreMenuRow('session.fork', L('Fork Session'), '', false, () => {
                this.forkWholeSessionFromMenu();
              })
            }

            if (this.detail.migrationTargets.length > 0) {
              this.renderMoreMenuRow('arrow.left.arrow.right', L('Continue On'), '', false, () => {
                this.openMigrateSessionSheet();
              })
            }

            if (this.addableProjectIds().length > 1) {
              MenuItem({
                content: L('Add Repository'),
                symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.folder')).fontSize(17).fontColor([this.palette.inkSecondary]),
                builder: () => { this.renderRepositoryMenu(); },
              })
                .height(SESSION_MENU_ROW)
                .padding({ left: SESSION_MENU_INSET, right: SESSION_MENU_INSET })
                .contentFont({ size: 14 })
            } else if (this.addableProjectIds().length === 1) {
              this.renderRepositoryItems()
            }
          }

          if (this.machineSupportsScreen(this.detail.session.machineId)) {
            this.renderMoreMenuRow('display', L('Remote Desktop'), '', false, () => {
              this.handleMoreRemoteDesktop();
            })
          }


          this.renderMoreMenuRow(
            this.detail.session.pinned ? 'pin.slash' : 'pin',
            this.detail.session.pinned ? L('Unpin') : L('Pin'),
            '',
            false,
            () => {
              this.toggleSessionPinnedFromMenu();
            }
          )

          this.renderMoreMenuRow('pencil', L('Rename'), '', false, () => {
            this.openInlineRenameModal();
          })

          this.renderMoreMenuRow(
            this.detail.session.status === 'archived' ? 'tray.and.arrow.up' : 'archivebox',
            this.detail.session.status === 'archived'
              ? L('Unarchive')
              : !this.detail.session.isArchivable && this.detail.session.childCount > 0
                ? L('Tasks are still running')
                : this.detail.session.childCount > 0
                  ? L('Archive…')
                  : L('Archive'),
            '',
            false,
            () => {
              this.beginArchiveFromMenu();
            },
            this.detail.session.status === 'archived' || this.detail.session.isArchivable
          )


          this.renderMoreMenuRow('trash', L('Delete…'), '', true, () => {
            this.moreMenuOpen = false;
            this.deleteModalOpen = true;
          })
        }
      }
      .width(SESSION_MENU_WIDTH)
      .padding(4)
      .menuItemDivider({ strokeWidth: LengthMetrics.vp(0.5), color: this.palette.borderSubtle })
      .borderRadius(16)
      .border({ width: 0.5, color: this.palette.border })
    }
  }

  // --- Scrollable Transcript List (Steps + Inline Active Spine, Git Capsule, Queue, Question & Plan Review) ---

  @Builder
  renderTranscriptList() {
    if (this.detail !== null) {
      List({ space: 13, scroller: this.listScroller }) {
        // Top clearance for floating frosted top bar + status bar
        ListItem() {
          Row()
            .width('100%')
            .height(this.topInsetVp + 56)
        }

        // Earlier history pagination button (expands local 24-step window first, then remote page)
        if (this.hasMoreVisibleOrRemoteEarlier()) {
          ListItem() {
            Row({ space: 8 }) {
              if (this.loadingEarlier) {
                LoadingProgress()
                  .width(15)
                  .height(15)
                  .color(this.palette.inkSecondary)
              }
              Text(L('Load More'))
                .fontSize(12.5)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.ink)
            }
            .padding({ left: 14, right: 14, top: 7, bottom: 7 })
            .backgroundColor(this.palette.surfaceElevated)
            .borderRadius(16)
            .onClick(() => {
              this.loadEarlierMessages();
            })
          }
          .width('100%')
        }

        // Session migration banner (global job tracking: progress + failure retry)
        if (this.migrationJobsVersion >= 0 && this.migrationBannerJob() !== null) {
          this.renderSessionMigrationBanner(this.migrationBannerJob()!)
        } else if (this.hasPendingMigration()) {
          ListItem() {
            Row({ space: 10 }) {
              LoadingProgress()
                .width(16)
                .height(16)
                .color(this.palette.warning)
              Text(L('Moving…'))
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.ink)
                .layoutWeight(1)
              Text(L('Cancel'))
                .fontSize(12.5)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette.danger)
                .onClick(() => {
                  this.abortStuckMigration();
                })
            }
            .width('100%')
            .padding(12)
            .backgroundColor(this.palette.warningSoft)
            .borderRadius(10)
            .border({ width: 0.5, color: this.palette.warning })
          }
        }

        // Archived read-only banner with leading 'archivebox' icon
        if (this.detail.session !== null && this.detail.session.status === 'archived') {
          ListItem() {
            Row({ space: 8 }) {
              HermeshSymbol({
                name: 'archivebox',
                sizeVp: 15,
                color: this.palette.inkSecondary,
              })
              Text(this.archivedBannerText())
                .fontSize(12.5)
                .fontColor(this.palette.inkSecondary)
                .layoutWeight(1)
              if (!this.detail.shareInfo.isSharedWithMe) {
                Text(L('Unarchive'))
                  .fontSize(12.5)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.palette.brandAccent)
                  .onClick(() => {
                    this.handleUnarchiveCurrentSession();
                  })
              }
            }
            .width('100%')
            .padding({ left: 12, right: 12, top: 9, bottom: 9 })
            .backgroundColor(this.palette.fill)
            .borderRadius(10)
          }
        }

        // Transcript steps (windowed to last visibleStepLimit steps matching iOS initialStepWindow = 24)
        // Keep RepeatItem live through nested builders so replacement DTOs update the same ListItem.
        Repeat<RichTranscriptStepDto>(this.visibleSteps())
          .each((entry: RepeatItem<RichTranscriptStepDto>) => {
            ListItem() {
              this.renderTranscriptStep(entry)
            }
          })
          .key((step: RichTranscriptStepDto) => step.id)

        // Trailing Item 1: Inline QuestionSteps or PlanReview
        if (this.hasInlinePrompt()) {
          ListItem() {
            this.renderInlineQuestionOrPlanItem()
          }
          .id('session-inline-prompt')
          .width('100%')
        }

        // Trailing Item 2: De-boxed TodoSpine + Live WorkStatus + Borderless Thinking + Background tasks + Transient retry
        if (
          this.todoSpineWindow() !== null ||
          this.isSessionRunning() ||
          this.detail.reasoningText.length > 0 ||
          this.detail.activeBackgroundCount > 0 ||
          this.detail.transientRetry !== null
        ) {
          ListItem() {
            this.renderActiveSpineAndWorkState()
          }
          .width('100%')
        }

        // Trailing Item 3: Failure / Workspace Switch Recovery Card
        if (this.detail.failedWorkspaceSwitch !== null || this.detail.sessionFailure !== null) {
          ListItem() {
            this.renderFailureRecoveryItem()
          }
          .width('100%')
        }

        // Trailing Item 4: Settled Workspace Footer SessionGitCapsule [ #42 (or branch) | +14 −2 ]
        if (this.shouldShowGitCapsule()) {
          ListItem() {
            this.renderSessionGitCapsule()
          }
          .width('100%')
        }

        // Trailing Item 5: Right-Aligned QueuedStreamBar
        if (this.detail.queuedRuns.length > 0 || this.detail.queuePaused) {
          ListItem() {
            this.renderQueuedStreamBar()
          }
          .width('100%')
        }
      }
      .width('100%')
      .height('100%')
      .onWillScroll((offset: number, _state: ScrollState, source: ScrollSource) => {
        const user = source === ScrollSource.DRAG || source === ScrollSource.FLING ||
          source === ScrollSource.SCROLL_BAR || source === ScrollSource.SCROLL_BAR_FLING ||
          source === ScrollSource.OTHER_USER_INPUT;
        this.scrollingTowardEnd = user && offset > 0;
        if (user && offset < 0) this.followEnd = false;
      })
      .onDidScroll(() => {
        if (this.scrollingTowardEnd && !this.followEnd && !this.hasInlinePrompt() &&
          !this.inlinePromptFocused && this.listScroller.isAtEnd()) {
          this.resumeTail();
        }
        this.scrollingTowardEnd = false;
      })
      .onSizeChange(() => { this.scheduleFollowEnd(); })
      .padding({
        left: this.hasQuotaItems && this.heldLeft ? QUOTA_LIST_INSET : 18,
        right: this.hasQuotaItems && !this.heldLeft ? QUOTA_LIST_INSET : 18,
        top: 10, bottom: this.keyboardHeightVp > 0 ? 32 : 28,
      })
      .onScrollIndex((start: number, _end: number) => {
        this.noteInteraction();
        const stepIdx = start - this.transcriptHeaderCount();
        const steps = this.visibleSteps();
        if (stepIdx >= 0 && stepIdx < steps.length) {
          this.firstVisibleStepId = steps[stepIdx].id;
        }
      })
    }
  }

  @Builder
  renderTranscriptStep(entry: RepeatItem<RichTranscriptStepDto>) {
    if (entry.item.kind === 'turnEnd' && !entry.item.isInterruption && entry.item.turnTimeLine.length === 0) {
      Column()
        .width(0)
        .height(0)
    } else if (entry.item.kind === 'turn' && entry.item.wakeReason.length === 0 && entry.item.turnTimeLine.length === 0) {
      Column()
        .width(0)
        .height(0)
    } else {
      Column({ space: 6 }) {
        // Centered muted time divider when turnTimeLine is non-empty
        if (entry.item.turnTimeLine.length > 0) {
          Text(entry.item.turnTimeLine)
            .fontSize(11.5)
            .fontColor(this.palette.inkTertiary)
            .width('100%')
            .textAlign(TextAlign.Center)
            .padding({ top: 4, bottom: 2 })
        }

        if (entry.item.kind === 'turn') {
          if (entry.item.wakeReason.length > 0) {
            Row({ space: 6 }) {
              Text(L('%@ finished', entry.item.wakeReason))
                .fontSize(13)
                .fontColor(this.palette.inkSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              HermeshSymbol({
                name: 'chevron.right',
                sizeVp: 11,
                color: this.palette.inkTertiary,
                strokeWidth: 2.0,
              })
            }
            .padding({ top: 2, bottom: 2 })
            .onClick(() => {
              this.selectedBgTaskId = entry.item.wakeReason;
              this.confirmStopAllBg = false;
              this.bgSheetOpen = true;
            })
          }
        } else if (entry.item.kind === 'user') {
          this.renderUserPromptStep(entry)
        } else if (entry.item.kind === 'agent') {
          this.renderAgentStep(entry)
        } else if (entry.item.kind === 'tools') {
          this.renderToolsStep(entry)
        } else if (entry.item.kind === 'question') {
          this.renderSettledQuestionStep(entry)
        } else if (entry.item.kind === 'settledPlanReview') {
          this.renderSettledPlanReviewStep(entry)
        } else if (entry.item.kind === 'message') {
          this.renderMailMessageStep(entry)
        } else if (entry.item.kind === 'modelSwitch') {
          this.renderModelSwitchStep(entry)
        } else if (entry.item.kind === 'workspace') {
          this.renderWorkspaceStep(entry)
        } else if (entry.item.kind === 'migration') {
          this.renderMigrationStep(entry)
        } else if (entry.item.kind === 'turnEnd') {
          this.renderTurnEndStep(entry)
        } else if (entry.item.kind === 'error') {
          this.renderErrorStep(entry)
        }
      }
      .width('100%')
      .padding(this.flashedText.length === 0 && this.flashedItemId === entry.item.id ? 6 : 0)
      .backgroundColor(this.flashedText.length === 0 && this.flashedItemId === entry.item.id ? this.palette.warningSoft : 'transparent')
      .borderRadius(12)
    }
  }

  private isHumanSenderStep(step: RichTranscriptStepDto): boolean {
    if (step.person.length > 0 || step.actorKind === 'person') {
      return true;
    }
    if (
      this.detail !== null &&
      this.detail.shareInfo.isSharedWithMe &&
      (step.actorKind === 'owner' || step.actorKind.length === 0)
    ) {
      return true;
    }
    return false;
  }

  @Builder
  renderUserBubbleContextMenu(entry: RepeatItem<RichTranscriptStepDto>) {
    Column() {
      if (this.canQuoteInSession() && entry.item.text.length > 0) {
        this.renderBubbleMenuRow('arrowshape.turn.up.left', L('Reply'), '', false, () => {
          this.handleQuoteSelection(entry.item, entry.item.text, false, entry.item.isMine);
        })
        if (!this.showingSide && this.sideInfo && !this.sideInfo.archived) {
          this.renderBubbleMenuRow('bubble.left', L('Ask Aside'), '', false, () => {
            this.askAside(entry.item, entry.item.text);
          })
        }
        this.renderBubbleMenuRow('pencil', L('Mark'), '', false, () => {
          this.handleQuoteSelection(entry.item, entry.item.text, true, entry.item.isMine);
        })
      } else if (!this.showingSide && this.sideInfo && !this.sideInfo.archived && entry.item.text.length > 0) {
        this.renderBubbleMenuRow('bubble.left', L('Ask Aside'), '', false, () => {
          this.askAside(entry.item, entry.item.text);
        })
      }
      if (entry.item.text.length > 0) {
        this.renderBubbleMenuRow('doc.on.doc', L('Copy'), '', false, () => {
          copyTextToClipboard(entry.item.text);
          AppStore.instance.showToast(L('Copied'));
        })
      }
      if (
        !this.isSharedSession() &&
        entry.item.turn > 0 &&
        !(this.detail?.session?.offlineQueued ?? false) &&
        this.detail?.session?.status !== 'archived' &&
        !(this.detail?.session?.isHer ?? false)
      ) {
        Divider()
          .color(this.palette.borderSubtle)
          .strokeWidth(0.5)
        this.renderBubbleMenuRow('arrow.uturn.backward', L('Rewind to Here…'), '', false, () => {
          this.openRewindForTurn(entry.item);
        })
        this.renderBubbleMenuRow('arrow.triangle.branch', L('Fork from Here'), '', false, () => {
          this.executeForkFromTurn(entry.item.turn, entry.item.text, entry.item.attachments);
        })
      }
    }
    .width(206)
    .backgroundColor(this.palette.surface)
    .borderRadius(14)
    .clip(true)
  }

  private ownsQueuedRun(qr: QueuedRunDto): boolean {
    if (this.isObserverOnly()) return false;
    const me = AppStore.instance.world.status.ownerId;
    return qr.authorId.length > 0 ? qr.authorId === me : this.detail?.shareInfo.isSharedWithMe === false;
  }

  @Builder
  renderRunAttachments(rowId: string, attachments: AttachmentRefDto[]) {
    // Attachments: 72x72 photo thumbnails when cached, or vector SessionFileIconView chips -> pushRoute(SessionAttachment)
    if (attachments.length > 0) {
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.End }) {
        ForEach(
          attachments,
          (att: AttachmentRefDto, aIdx: number) => {
            if (
              isRasterImagePathOrMime(att.name, att.mimeType) &&
              this.attachmentThumbMap[att.blobSha256] !== undefined
            ) {
              Image(this.attachmentThumbMap[att.blobSha256])
                .width(72)
                .height(72)
                .borderRadius(12)
                .objectFit(ImageFit.Cover)
                .margin({ left: 6, bottom: 4 })
                .border({ width: 0.5, color: this.palette.border })
                .onClick(() => {
                  this.showImages(attachments, att);
                })
            } else {
              Row({ space: 6 }) {
                SessionFileIconView({
                  name: att.name,
                  isDir: false,
                  sizeVp: 15,
                  isDark: this.palette.isDark,
                })
                Text(fileBaseNameOf(att.name))
                  .fontSize(12.5)
                  .fontColor(this.palette.ink)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .constraintSize({ maxWidth: 180 })
              }
              .height(32)
              .padding({ left: 10, right: 11 })
              .margin({ left: 6, bottom: 4 })
              .backgroundColor(this.palette.surfaceElevated)
              .borderRadius(16)
              .onClick(() => {
                if (isRasterImagePathOrMime(att.name, att.mimeType)) this.showImages(attachments, att);
                else this.pushAttachmentRoute(att);
              })
            }
          },
          (att: AttachmentRefDto, aIdx: number) =>
            `uatt-${rowId}-${att.blobSha256}-${this.attachmentThumbMap[att.blobSha256] !== undefined}-${aIdx}`
        )
      }
      .width('100%')
    }

  }

  @Builder
  renderUserPromptStep(entry: RepeatItem<RichTranscriptStepDto>) {
    Column({ space: 5 }) {
      // Non-owner sender header: human person avatar OR external agent / Her logo via AgentLogoView
      if (!entry.item.isMine) {
        Row({ space: 5 }) {
          if (this.isHumanSenderStep(entry.item)) {
            Row() {
              Text(
                avatarInitialForName(
                  entry.item.person.length > 0
                    ? entry.item.person
                    : entry.item.actorLabel.length > 0
                      ? entry.item.actorLabel
                      : this.detail?.shareInfo.sharedByName ?? '?'
                )
              )
                .fontSize(9.5)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.fixed_light_content'))
            }
            .width(16)
            .height(16)
            .borderRadius(8)
            .justifyContent(FlexAlign.Center)
            .backgroundColor(
              avatarColorForSeed(
                entry.item.person.length > 0
                  ? entry.item.person
                  : entry.item.actorLabel.length > 0
                    ? entry.item.actorLabel
                    : this.detail?.shareInfo.sharedByName ?? '?'
              )
            )
          } else {
            AgentLogoView({
              agentId: entry.item.actorLabel.length > 0 ? entry.item.actorLabel : 'Agent',
              sizeVp: 16,
              isDark: this.palette.isDark,
            })
          }

          Text(
            entry.item.person.length > 0
              ? entry.item.person
              : entry.item.actorLabel.length > 0
                ? entry.item.actorLabel
                : this.detail?.shareInfo.sharedByName ?? L('Agent')
          )
            .fontSize(11.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.inkSecondary)
        }
      }

      this.renderRunAttachments(entry.item.id, entry.item.attachments)
      // Right-aligned prompt bubble: brand blue (this.palette.bubble) for owner, borderless surfaceElevated for non-owner
      if (entry.item.text.length > 0 || entry.item.quotes.length > 0) {
        Column({ space: 7 }) {
          // Quoted snippets inside bubble -> tap scrolls to quoted step
          if (entry.item.quotes.length > 0) {
            ForEach(
              entry.item.quotes,
              (q: MessageQuoteDto, qIdx: number) => {
                Row({ space: 8 }) {
                  Column()
                    .width(3)
                    .borderRadius(1.5)
                    .alignSelf(ItemAlign.Stretch)
                    .backgroundColor(
                      q.mark
                        ? this.palette.mark
                        : (entry.item.isMine ? this.palette.bubbleText : this.palette.brandAccent)
                    )
                  Column({ space: 2 }) {
                    Text(q.side ? L('From the side chat') : q.own ? L('You') : this.agentDisplayName())
                      .fontSize(11)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(entry.item.isMine ? this.palette.bubbleText : this.palette.ink)
                      .opacity(entry.item.isMine ? 0.92 : 1.0)
                    Text(`“${q.text}”`)
                      .fontSize(12)
                      .fontColor(entry.item.isMine ? this.palette.bubbleText : this.palette.inkSecondary)
                      .opacity(entry.item.isMine ? 0.86 : 1.0)
                      .maxLines(2)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    if (q.note.length > 0) {
                      Text(q.note)
                        .fontSize(12)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(entry.item.isMine ? this.palette.bubbleText : this.palette.ink)
                    }
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)
                }
                .width('100%')
                .padding(8)
                .backgroundColor(entry.item.isMine ? 'rgba(255,255,255,0.16)' : this.palette.bg)
                .borderRadius(9)
                .onClick(() => {
                  if (q.side) {
                    if (this.sideInfo?.id) this.openSide();
                  } else {
                    this.scrollToQuotedItem(q.itemId, q.text);
                  }
                })
              },
              (_q: MessageQuoteDto, qIdx: number) => `uq-${entry.item.id}-${qIdx}`
            )
          }

          if (entry.item.text.length > 0) {
            CollapsibleBubbleText({
              expanded: this.isStepExpanded(`up-${entry.item.id}`),
              fadeColor: entry.item.isMine ? this.palette.bubble : this.palette.surfaceElevated,
              foreground: entry.item.isMine ? this.palette.bubbleText : this.palette.ink,
              accent: entry.item.isMine ? '#E0FFFFFF' : this.palette.brandAccent,
              spacing: 22,
              menu: this.userSelectionMenu(entry.item),
              onToggle: () => {
                this.followEnd = false;
                this.toggleStepExpanded(`up-${entry.item.id}`);
              },
            }) {
              ForEach(decoratedPrompt(entry.item.text, this.markTexts(entry.item),
                this.flashedItemId === entry.item.id ? this.flashedText : ''), (part: MdInlineRun) => {
                Span(part.text)
                  .decoration({ type: part.style.mark ? TextDecorationType.Underline : TextDecorationType.None })
                  .textBackgroundStyle({ color: part.style.flash ? '#66F6B63C' : 'transparent', radius: 3 })
              })
            }
          }
        }
        .margin({ left: 48 })
        .constraintSize({ maxWidth: '86%' })
        .padding({ left: 14, right: 14, top: 9, bottom: 9 })
        .backgroundColor(entry.item.isMine ? this.palette.bubble : this.palette.surfaceElevated)
        .borderRadius(18)
        .clip(true)
        .alignItems(HorizontalAlign.Start)
        .bindContextMenu(this.renderUserBubbleContextMenu(entry), ResponseType.LongPress)
      }
      if (this.detail !== null && this.detail.session !== null && this.detail.session.offlineQueued && entry.item.isMine) {
        Row({ space: 8 }) {
          Text(L('Delivered when %@ is back', this.detail.session.machineName))
            .fontSize(11.5)
            .fontColor(this.palette.inkTertiary)
          Text(L('Discard'))
            .fontSize(11.5)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.inkSecondary)
            .onClick(() => {
              this.discardOfflineQueuedSession();
            })
        }
        .padding({ top: 2, right: 4 })
      } else if (entry.item.steered) {
        Text(L('Joined this turn'))
          .fontSize(11.5)
          .fontColor(this.palette.inkTertiary)
          .padding({ top: 2, right: 4 })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.End)
  }

  @Builder
  renderAgentStep(entry: RepeatItem<RichTranscriptStepDto>) {
    Column({ space: 6 }) {
      MarkdownView({
        markdown: entry.item.text,
        resolvedFiles: this.detail?.resolvedFiles ?? [],
        sessionId: this.sessionId,
        machineId: this.effectiveMachineId(),
        runId: entry.item.runId,
        marks: this.markTexts(entry.item),
        flash: this.flashedItemId === entry.item.id ? this.flashedText : '',
        allowAside: !this.showingSide && this.sideInfo !== null && !this.sideInfo.archived,
        allowQuote: this.canQuoteInSession(),
        onAskAside: (text: string) => { this.askAside(entry.item, text); },
        streaming: entry.item.streaming,
        palette: this.palette,
        onQuoteReply: (selectedText: string, annotate: boolean) => {
          if (this.canQuoteInSession()) {
            this.handleQuoteSelection(entry.item, selectedText, annotate, false);
          }
        },
        onOpenFileRef: (path: string, line: number | null, endLine?: number | null) => {
          this.pushFileRoute(path, entry.item.runId, line ?? 0, endLine ?? 0);
        },
        canRun: !this.isSharedSession() && this.detail?.session?.status !== 'archived' && !entry.item.streaming,
        runFor: (key: string) => this.blockRun(`${entry.item.id}:${key}`),
      })

      // Deliverable preview chips with 22x22 borderRadius(6) tinted DeliverableIconWell + SessionFileIconView
      if (entry.item.deliverables.length > 0) {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(
            entry.item.deliverables,
            (deliv: DeliverableItemDto, dIdx: number) => {
              Row({ space: 8 }) {
                Stack({ alignContent: Alignment.Center }) {
                  if (deliv.kind === 'html') {
                    HermeshSymbol({
                      name: 'globe',
                      sizeVp: 14,
                      color: this.palette.fileOrange,
                    })
                  } else {
                    SessionFileIconView({
                      name: deliv.path.length > 0 ? deliv.path : deliv.label,
                      isDir: false,
                      sizeVp: 14,
                      isDark: this.palette.isDark,
                    })
                  }
                }
                .width(22)
                .height(22)
                .borderRadius(6)
                .backgroundColor(deliverableWellBgHex(deliv.kind, this.palette.isDark))

                Text(deliv.label)
                  .fontFamily(deliv.mono ? 'monospace' : 'sans-serif')
                  .fontSize(deliv.mono ? 12.5 : 13.5)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.ink)
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .padding({ left: 6.5, right: 11.5, top: 5.5, bottom: 5.5 })
              .margin({ right: 7, bottom: 7 })
              .backgroundColor(this.palette.surface)
              .borderRadius(10)
              .border({ width: 0.5, color: this.palette.border })
              .shadow(
                this.palette.isDark
                  ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
                  : {
                      radius: 3,
                      color: this.palette.shadowSmall,
                      offsetX: 0,
                      offsetY: 1,
                    }
              )
              .onClick(() => {
                this.pushFileRoute(deliv.path, entry.item.runId, 0, 0);
              })
            },
            (deliv: DeliverableItemDto, dIdx: number) => `deliv-${entry.item.id}-${deliv.path}-${dIdx}`
          )
        }
        .width('100%')
        .padding({ top: 3 })
      }

      // Quiet 28x28 icon-only Copy Reply button aligned with leading prose edge
      if (entry.item.isReplyEnd && !entry.item.streaming) {
        Row() {
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            HermeshSymbol({
              name: this.copiedReplyStepId === entry.item.id ? 'checkmark' : 'doc.on.doc',
              sizeVp: 14,
              color: this.copiedReplyStepId === entry.item.id ? this.palette.success : this.palette.inkTertiary,
              strokeWidth: this.copiedReplyStepId === entry.item.id ? 2.2 : 1.75,
            })
          }
          .buttonStyle(ButtonStyleMode.TEXTUAL)
          .backgroundColor(Color.Transparent)
          .padding(0)
          .width(28)
          .height(28)
          .borderRadius(7)
          .onClick(() => {
            this.copyAgentStepReply(entry.item);
          })
        }
        .width('100%')
        .margin({ left: -6 })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  renderToolsStep(entry: RepeatItem<RichTranscriptStepDto>) {
    if (entry.item.toolCalls.length === 1) {
      ForEach(entry.item.toolCalls, (tool: ToolCallDetailDto) => {
        this.renderSingleToolRow(tool, false)
      })
    } else if (entry.item.toolCalls.length > 1) {
      Column({ space: 6 }) {
        // Folded multi-call summary header (no LoadingProgress spinner; rotating vector chevron)
        Row({ space: 6 }) {
          Text(entry.item.stepSummary)
            .fontSize(13)
            .fontColor(this.palette.inkSecondary)
            .opacity(entry.item.runningToolCount > 0 ? (this.liveNowSec % 2 === 0 ? 1.0 : 0.65) : 1.0)
            .animation({ duration: 600, curve: Curve.EaseInOut })
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          HermeshSymbol({
            name: 'chevron.right',
            sizeVp: 11,
            color: this.palette.inkTertiary,
            strokeWidth: 2.0,
          })
          .rotate({ angle: this.isStepExpanded(entry.item.id) ? 90 : 0 })
          .animation({ duration: 180, curve: Curve.FastOutSlowIn })
        }
        .padding({ top: 2, bottom: 2 })
        .onClick(() => {
          this.toggleStepExpanded(entry.item.id);
        })

        // Expanded individual ToolCallDetailDto rows indented with a clean 1.5vp left hairline
        if (this.isStepExpanded(entry.item.id)) {
          ExpandedToolsCard({
            running: entry.item.runningToolCount > 0,
            palette: this.palette,
          }) {
            this.renderExpandedToolRows(entry)
          }
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  renderExpandedToolRows(entry: RepeatItem<RichTranscriptStepDto>) {
    Column({ space: 2 }) {
      ForEach(
        entry.item.toolCalls,
        (tc: ToolCallDetailDto, tIdx: number) => {
          this.renderSingleToolRow(tc, true)
        },
        (tc: ToolCallDetailDto, tIdx: number) =>
          `tc-${entry.item.id}-${tc.callId}-${tc.running}-${tc.output.length}-${this.isToolExpanded(tc.callId)}-${this.isToolBodyLoading(tc)}-${this.toolFullInputMap[tc.callId]?.length ?? 0}-${this.toolFullOutputMap[tc.callId]?.length ?? 0}-${tIdx}`
      )
    }
    .width('100%')
    .padding({ left: 11, top: 1, bottom: 1 })
    .border({ width: { left: 1.5 }, color: this.palette.border })
  }

  @Builder
  renderSingleToolRow(tc: ToolCallDetailDto, inGroupList: boolean) {
    Column({ space: 0 }) {
      Row({ space: 5 }) {
        Text(tc.toolVerb.length > 0 ? tc.toolVerb : tc.toolName)
          .fontSize(inGroupList ? 12.5 : 13)
          .fontWeight(FontWeight.Medium)
          .fontColor(tc.isError || tc.decision === 'deny' ? this.palette.danger : this.palette.inkSecondary)
          .opacity(tc.running && !tc.isError ? (this.liveNowSec % 2 === 0 ? 1.0 : 0.65) : 1.0)
          .animation({ duration: 600, curve: Curve.EaseInOut })
        if (tc.toolObject.length > 0) {
          if (tc.toolKind === 'shell') {
            ShellCommandText({
              command: tc.toolObject,
              isDark: this.palette.isDark,
              palette: this.palette,
              fontSizeVp: inGroupList ? 11.5 : 12,
            })
          } else {
            Text(tc.toolObject)
              .fontFamily('sans-serif')
              .fontSize(inGroupList ? 11.5 : 12)
              .fontColor(this.palette.inkSecondary)
              .opacity(0.85)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .flexShrink(1)
          }
        }
        if (this.isToolExpandable(tc)) {
          HermeshSymbol({
            name: 'chevron.right',
            sizeVp: 10.5,
            color: this.palette.inkTertiary,
            strokeWidth: 2.0,
          })
          .rotate({ angle: this.isToolExpanded(tc.callId) ? 90 : 0 })
          .animation({ duration: 180, curve: Curve.FastOutSlowIn })
        }
        Blank()
      }
      .width('100%')
      .padding({
        top: inGroupList ? 4.5 : 3,
        bottom: inGroupList ? 4.5 : 3,
      })
      .onClick(() => {
        this.toggleToolInlineExpanded(tc);
      })

      // Inline expanded Diff / Input / ANSI-colored Output right under the row
      if (this.isToolExpanded(tc.callId) && this.isToolExpandable(tc)) {
        Scroll() {
          Column({ space: 8 }) {
            if (this.hasParsedToolDiff(tc)) {
              ForEach(
                parseUnifiedDiff(tc.diff),
                (df: DiffFile, dIdx: number) => {
                  UnifiedDiffFileCard({
                    diffFile: df,
                    showHeader: true,
                    palette: this.palette,
                  })
                },
                (df: DiffFile, dIdx: number) => `ildf-${tc.callId}-${df.path}-${dIdx}`
              )
            }

            // Do not duplicate raw JSON Input when structured unified diff is already shown
            if (!this.hasParsedToolDiff(tc) && this.resolvedToolInputText(tc).length > 0) {
              Column({ space: 3 }) {
                Text(L('Input'))
                  .fontSize(10.5)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.inkTertiary)
                AnsiTerminalTextView({
                  rawText: this.resolvedToolInputText(tc),
                  palette: this.palette,
                  forceDark: false,
                  fontSizeVp: 11.5,
                })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            if (!this.hasParsedToolDiff(tc) || tc.decision === 'deny') {
              Column({ space: 3 }) {
                if (this.resolvedToolInputText(tc).length > 0 || this.resolvedToolOutputText(tc).length > 0) {
                  Row() {
                    if (this.resolvedToolInputText(tc).length > 0) {
                      Text(L('Output'))
                        .fontSize(10.5)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.palette.inkTertiary)
                    }
                    Blank()
                    if (!this.isToolBodyLoading(tc) && this.resolvedToolOutputText(tc).length > 0) {
                      Button({ type: ButtonType.Normal, stateEffect: true }) {
                        Row({ space: 4 }) {
                          HermeshSymbol({
                            name: this.copiedToolId === tc.callId ? 'checkmark' : 'doc.on.doc',
                            sizeVp: 11,
                            color:
                              this.copiedToolId === tc.callId
                                ? this.palette.success
                                : this.palette.inkTertiary,
                          })
                          Text(this.copiedToolId === tc.callId ? L('Copied') : L('Copy Output'))
                            .fontSize(10.5)
                            .fontColor(
                              this.copiedToolId === tc.callId
                                ? this.palette.success
                                : this.palette.inkTertiary
                            )
                        }
                      }
                      .borderRadius(0)
                      .buttonStyle(ButtonStyleMode.TEXTUAL)
                      .backgroundColor(Color.Transparent)
                      .padding(0)
                      .onClick(() => {
                        copyTextToClipboard(stripTerminalEscapes(this.resolvedToolOutputText(tc)));
                        this.copiedToolId = tc.callId;
                        setTimeout(() => {
                          if (this.copiedToolId === tc.callId) {
                            this.copiedToolId = '';
                          }
                        }, 1400);
                      })
                    }
                  }
                  .width('100%')
                }

                if (tc.decision === 'deny') {
                  Text(this.resolvedToolOutputText(tc))
                    .fontFamily('monospace')
                    .fontSize(11.5)
                    .fontColor(this.palette.danger)
                    .width('100%')
                } else if (this.resolvedToolOutputText(tc).length > 0) {
                  AnsiTerminalTextView({
                    rawText: this.resolvedToolOutputText(tc),
                    palette: this.palette,
                    forceDark: false,
                    fontSizeVp: 11.5,
                  })
                } else {
                  Text(
                    tc.running || this.isToolBodyLoading(tc)
                      ? L('Waiting for output…')
                      : L('(no output)')
                  )
                    .fontFamily('monospace')
                    .fontSize(11.5)
                    .fontColor(this.palette.inkTertiary)
                }
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
        .align(Alignment.Top)
        .constraintSize({ maxHeight: inGroupList ? 180 : 320 })
        .width('100%')
        .padding(this.hasParsedToolDiff(tc) && tc.decision !== 'deny' ? 0 : { left: 10, right: 10, top: 8, bottom: 8 })
        .margin({ top: 4, bottom: 5 })
        .backgroundColor(
          this.hasParsedToolDiff(tc) && tc.decision !== 'deny'
            ? Color.Transparent
            : this.palette.surfaceCode
        )
        .borderRadius(8)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  renderSettledQuestionStep(entry: RepeatItem<RichTranscriptStepDto>) {
    if (entry.item.settledQuestionRows.length > 0) {
      Column({ space: 9 }) {
        if (entry.item.questionResolutionTitle.length > 0) {
          Text(entry.item.questionResolutionTitle)
            .fontSize(11.5)
            .fontColor(this.palette.inkSecondary)
        }
        ForEach(
          entry.item.settledQuestionRows,
          (qr: SettledQuestionRowDto, qIdx: number) => {
            Column({ space: 5 }) {
              if (qr.prompt.length > 0) {
                Text(qr.prompt)
                  .fontSize(12.5)
                  .fontColor(this.palette.inkSecondary)
              }
              if (qr.choices.length > 0) {
                Column({ space: 0 }) {
                  ForEach(
                    qr.choices,
                    (ch: SettledQuestionChoiceDto, cIdx: number) => {
                      Column() {
                        if (cIdx > 0) {
                          Divider().color(this.palette.borderSubtle).strokeWidth(0.5)
                        }
                        Row({ space: 8 }) {
                          Row() {
                            HermeshSymbol({
                              name: 'checkmark',
                              sizeVp: 9.5,
                              color: this.palette.inkSecondary,
                              strokeWidth: 2.2,
                            })
                          }
                          .width(15)
                          .height(15)
                          .borderRadius(7.5)
                          .justifyContent(FlexAlign.Center)
                          .backgroundColor(this.palette.fill2)

                          Text(ch.text)
                            .fontSize(13.5)
                            .fontColor(this.palette.ink)
                          if (ch.recommended) {
                            Text(L('Recommended'))
                              .fontSize(10.5)
                              .fontColor(this.palette.inkSecondary)
                              .padding({ left: 6, right: 6, top: 1, bottom: 1 })
                              .borderRadius(5)
                              .border({ width: 0.5, color: this.palette.border })
                          }
                        }
                        .padding({ left: 10, right: 12, top: 7, bottom: 7 })
                      }
                    },
                    (_c: SettledQuestionChoiceDto, cIdx: number) => `sqc-${entry.item.id}-${qIdx}-${cIdx}`
                  )
                }
                .backgroundColor(this.palette.surface)
                .borderRadius(9)
                .border({ width: 0.5, color: this.palette.border })
                .shadow(
                  this.palette.isDark
                    ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
                    : {
                        radius: 2,
                        color: this.palette.shadowSmall,
                        offsetX: 0,
                        offsetY: 1,
                      }
                )
              } else if (qr.statusText.length > 0) {
                Row({ space: 8 }) {
                  Row() {
                    HermeshSymbol({
                      name: qr.status === 'timedOut' ? 'clock' : 'minus',
                      sizeVp: 9.5,
                      color: qr.status === 'timedOut' ? this.palette.indicatorOrange : this.palette.inkSecondary,
                      strokeWidth: 2.0,
                    })
                  }
                  .width(15)
                  .height(15)
                  .borderRadius(7.5)
                  .justifyContent(FlexAlign.Center)
                  .backgroundColor(qr.status === 'timedOut' ? this.palette.warningSoft : this.palette.fill2)

                  Text(qr.statusText)
                    .fontSize(12.5)
                    .fontColor(this.palette.inkSecondary)
                }
                .padding({ left: 10, right: 12, top: 7, bottom: 7 })
                .borderRadius(9)
                .border({ width: 0.5, color: this.palette.border })
              }
            }
            .alignItems(HorizontalAlign.Start)
          },
          (_qr: SettledQuestionRowDto, qIdx: number) => `sqr-${entry.item.id}-${qIdx}`
        )
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  renderSettledPlanReviewStep(entry: RepeatItem<RichTranscriptStepDto>) {
    Row({ space: 9 }) {
      Row() {
        HermeshSymbol({
          name: entry.item.settledPlanApproved ? 'checkmark' : 'pencil',
          sizeVp: 10.5,
          color: entry.item.settledPlanApproved ? this.palette.success : this.palette.inkSecondary,
          strokeWidth: 2.1,
        })
      }
      .width(18)
      .height(18)
      .borderRadius(9)
      .justifyContent(FlexAlign.Center)
      .backgroundColor(entry.item.settledPlanApproved ? this.palette.successSoft : this.palette.fill2)
      .border({
        width: entry.item.settledPlanApproved ? 0.5 : 0,
        color: this.palette.success,
      })

      Column({ space: 3 }) {
        Row({ space: 4 }) {
          Text(
            entry.item.questionResolutionTitle.length > 0
              ? entry.item.questionResolutionTitle
              : entry.item.settledPlanApproved
                ? L('Plan approved')
                : L('Plan revision requested')
          )
            .fontSize(12.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(entry.item.settledPlanApproved ? this.palette.ink : this.palette.inkSecondary)

          if (entry.item.settledPlanApproved && entry.item.actorKind === 'owner') {
            Text('·')
              .fontSize(12)
              .fontColor(this.palette.inkTertiary)
            Text(L('Starting code'))
              .fontSize(12)
              .fontColor(this.palette.inkSecondary)
          }
        }

        if (!entry.item.settledPlanApproved && entry.item.settledPlanFeedback.trim().length > 0) {
          Text(entry.item.settledPlanFeedback.trim())
            .fontSize(12)
            .fontColor(this.palette.inkSecondary)
        } else if (entry.item.text.trim().length > 0) {
          Text(entry.item.text.trim())
            .fontSize(12)
            .fontColor(this.palette.inkSecondary)
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 10, bottom: 10 })
    .backgroundColor(this.palette.fill)
    .borderRadius(14)
    .border({ width: 0.5, color: this.palette.border })
    .alignItems(VerticalAlign.Top)
  }

  @Builder
  renderMailMessageStep(entry: RepeatItem<RichTranscriptStepDto>) {
    Column({ space: 6 }) {
      Row({ space: 6 }) {
        HermeshSymbol({
          name: 'envelope',
          sizeVp: 13,
          color: this.palette.inkSecondary,
        })
        Text(
          entry.item.mailDirection === 'incoming'
            ? L('Message from %@', entry.item.mailName)
            : L('Message to %@', entry.item.mailName)
        )
          .fontSize(11.5)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.inkSecondary)
      }

      MarkdownView({
        markdown: entry.item.text,
        resolvedFiles: this.detail?.resolvedFiles ?? [],
        sessionId: this.sessionId,
        machineId: this.effectiveMachineId(),
        runId: entry.item.runId,
        marks: this.markTexts(entry.item),
        flash: this.flashedItemId === entry.item.id ? this.flashedText : '',
        streaming: false,
        palette: this.palette,
      })
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 10, bottom: 10 })
    .backgroundColor(this.palette.fill)
    .borderRadius(12)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  renderModelSwitchStep(entry: RepeatItem<RichTranscriptStepDto>) {
    Row({ space: 10 }) {
      Divider()
        .strokeWidth(0.5)
        .color(this.palette.separator)
        .layoutWeight(1)

      Row({ space: 5 }) {
        if (entry.item.switchFromInstanceId.length > 0) {
          AgentLogoView({
            agentId: entry.item.switchFromInstanceId,
            sizeVp: 14,
            isDark: this.palette.isDark,
          })
        }
        Text(entry.item.switchFromLabel)
          .fontSize(11.5)
          .fontColor(this.palette.inkSecondary)
          .maxLines(1)

        HermeshSymbol({
          name: 'arrow.right',
          sizeVp: 10.5,
          color: this.palette.inkTertiary,
          strokeWidth: 2.0,
        })

        if (entry.item.switchCrossProvider && entry.item.switchToInstanceId.length > 0) {
          AgentLogoView({
            agentId: entry.item.switchToInstanceId,
            sizeVp: 14,
            isDark: this.palette.isDark,
          })
        }
        Text(entry.item.switchToLabel)
          .fontSize(11.5)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette.ink)
          .maxLines(1)
      }

      Divider()
        .strokeWidth(0.5)
        .color(this.palette.separator)
        .layoutWeight(1)
    }
    .width('100%')
    .padding({ top: 4, bottom: 4 })
  }

  @Builder
  renderWorkspaceStep(entry: RepeatItem<RichTranscriptStepDto>) {
    Column({ space: 6 }) {
      Row({ space: 6 }) {
        HermeshSymbol({
          name: entry.item.workspaceState === 'failed' ? 'exclamationmark.triangle' : 'git.branch',
          sizeVp: 13,
          color: entry.item.workspaceState === 'failed' ? this.palette.danger : this.palette.inkTertiary,
        })
        Text(entry.item.workspaceTitleText)
          .fontSize(13)
          .fontColor(entry.item.workspaceState === 'failed' ? this.palette.danger : this.palette.inkSecondary)
        if (entry.item.workspaceTitleCode.length > 0) {
          Text(entry.item.workspaceTitleCode)
            .fontFamily('monospace')
            .fontSize(12)
            .fontColor(this.palette.inkSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .flexShrink(1)
        }
        if (entry.item.workspaceDetails.length > 0 || entry.item.workspaceFailure.length > 0) {
          HermeshSymbol({
            name: 'chevron.right',
            sizeVp: 10.5,
            color: this.palette.inkTertiary,
            strokeWidth: 2.0,
          })
          .rotate({ angle: this.isStepExpanded(entry.item.id) ? 90 : 0 })
          .animation({ duration: 180, curve: Curve.FastOutSlowIn })
        }
        Blank()
      }
      .width('100%')
      .onClick(() => {
        if (entry.item.workspaceDetails.length > 0 || entry.item.workspaceFailure.length > 0) {
          this.toggleStepExpanded(entry.item.id);
        }
      })

      if (this.isStepExpanded(entry.item.id)) {
        Column({ space: 4 }) {
          ForEach(
            entry.item.workspaceDetails,
            (item: WorkspaceDetailItemDto, wIdx: number) => {
              Row({ space: 12 }) {
                Text(item.label)
                  .fontSize(11.5)
                  .fontColor(this.palette.inkTertiary)
                  .width(84)
                Text(item.value)
                  .fontFamily('monospace')
                  .fontSize(11.5)
                  .fontColor(this.palette.inkSecondary)
                  .layoutWeight(1)
                  .copyOption(CopyOptions.LocalDevice)
              }
              .width('100%')
            },
            (_item: WorkspaceDetailItemDto, wIdx: number) => `wsd-${entry.item.id}-${wIdx}`
          )
          if (entry.item.workspaceFailure.length > 0) {
            Text(entry.item.workspaceFailure)
              .fontFamily('monospace')
              .fontSize(11.5)
              .fontColor(this.palette.danger)
          }
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 9, bottom: 9 })
        .backgroundColor(this.palette.fill)
        .borderRadius(12)
        .alignItems(HorizontalAlign.Start)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  renderMigrationStep(entry: RepeatItem<RichTranscriptStepDto>) {
    Column({ space: 6 }) {
      Row({ space: 10 }) {
        Divider()
          .strokeWidth(0.5)
          .color(this.palette.separator)
          .layoutWeight(1)
        Text(
          `${L(
            'Moved from “%@” to “%@”',
            entry.item.migrationFromMachineName.length > 0 ? entry.item.migrationFromMachineName : entry.item.migrationFromMachineId,
            entry.item.migrationToMachineName.length > 0 ? entry.item.migrationToMachineName : entry.item.migrationToMachineId
          )}${
            entry.item.migrationToAgent.length > 0 && entry.item.migrationFromAgent !== entry.item.migrationToAgent
              ? ` · ${codingAgentTitle(entry.item.migrationToAgent)}`
              : ''
          }`
        )
          .fontSize(11.5)
          .fontColor(this.palette.inkSecondary)
        Divider()
          .strokeWidth(0.5)
          .color(this.palette.separator)
          .layoutWeight(1)
      }
      .width('100%')

      if (entry.item.skippedIgnoredFiles.length > 0) {
        if (entry.item.ignoredFilesSynced || this.isMigrationSynced(entry.item.id)) {
          Text(L('Synced local files'))
            .fontSize(11.5)
            .fontColor(this.palette.inkTertiary)
        } else {
          Row({ space: 8 }) {
            Text(L('Not synced: %@', entry.item.skippedIgnoredFiles.join(', ')))
              .fontSize(11.5)
              .fontColor(this.palette.inkTertiary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .constraintSize({ maxWidth: '68%' })

            Text(this.syncingMigrationStepId === entry.item.id ? L('Syncing…') : L('Sync now'))
              .fontSize(11.5)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.ink)
              .padding({ left: 8, right: 8, top: 3, bottom: 3 })
              .backgroundColor(this.palette.surfaceElevated)
              .borderRadius(6)
              .onClick(() => {
                this.syncMigrationFilesForStep(entry.item);
              })
          }
        }
      }
    }
    .width('100%')
    .padding({ top: 4, bottom: 4 })
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  renderTurnEndStep(entry: RepeatItem<RichTranscriptStepDto>) {
    if (entry.item.isInterruption) {
      Column() {
        Text(
          entry.item.interruptedByName.length > 0
            ? L('%@ interrupted this turn', entry.item.interruptedByName)
            : L('This turn was interrupted')
        )
          .fontSize(12)
          .fontColor(this.palette.inkSecondary)
          .padding({ left: 12, right: 12, top: 5, bottom: 5 })
          .backgroundColor(this.palette.fill)
          .borderRadius(14)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
    }
  }

  @Builder
  renderErrorStep(entry: RepeatItem<RichTranscriptStepDto>) {
    if (entry.item.isInterruption) {
      Column() {
        Text(
          entry.item.interruptedByName.length > 0
            ? L('%@ interrupted this turn', entry.item.interruptedByName)
            : L('This turn was interrupted')
        )
          .fontSize(12)
          .fontColor(this.palette.inkSecondary)
          .padding({ left: 12, right: 12, top: 5, bottom: 5 })
          .backgroundColor(this.palette.fill)
          .borderRadius(14)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
    } else {
      // De-boxed compact red error row matching iOS FailLine
      Column({ space: 5 }) {
        Row({ space: 7 }) {
          HermeshSymbol({
            name: 'exclamationmark.circle',
            sizeVp: 14,
            color: this.palette.danger,
          })
          Text(
            entry.item.failureHeadline.length > 0
              ? entry.item.failureHeadline
              : entry.item.failureTitle.length > 0
                ? entry.item.failureTitle
                : L('Failed')
          )
            .fontSize(12.5)
            .fontColor(this.palette.danger)
            .flexShrink(1)

          if (entry.item.text.length > 0 || entry.item.failureAdvice.length > 0) {
            HermeshSymbol({
              name: 'chevron.right',
              sizeVp: 10.5,
              color: this.palette.danger,
              strokeWidth: 2.0,
            })
            .rotate({ angle: this.isStepExpanded(entry.item.id) ? 90 : 0 })
            .animation({ duration: 180, curve: Curve.FastOutSlowIn })
          }
        }
        .onClick(() => {
          if (entry.item.text.length > 0 || entry.item.failureAdvice.length > 0) {
            this.toggleStepExpanded(entry.item.id);
          }
        })

        if (this.isStepExpanded(entry.item.id) && (entry.item.text.length > 0 || entry.item.failureAdvice.length > 0)) {
          Column({ space: 5 }) {
            if (entry.item.failureAdvice.length > 0) {
              Text(entry.item.failureAdvice)
                .fontSize(12)
                .fontColor(this.palette.inkSecondary)
            }
            if (entry.item.text.length > 0) {
              Text(entry.item.text)
                .fontFamily('monospace')
                .fontSize(11.5)
                .fontColor(this.palette.inkSecondary)
                .padding({ left: 10, right: 10, top: 8, bottom: 8 })
                .width('100%')
                .backgroundColor(this.palette.surfaceCode)
                .borderRadius(8)
                .border({ width: 0.5, color: this.palette.border })
                .copyOption(CopyOptions.LocalDevice)
            }
          }
          .width('100%')
          .padding({ left: 21 })
          .alignItems(HorizontalAlign.Start)
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  // --- In-Stream Trailing Active Items (Question/Plan, De-boxed TodoSpine+WorkStatus, Failure, GitCapsule, Queue) ---

  @Builder
  renderObserverWaitingHeader() {
    if (this.detail !== null && this.detail.shareInfo.isSharedWithMe) {
      Row({ space: 6 }) {
        HermeshSymbol({
          name: 'eye',
          sizeVp: 13.5,
          color: this.palette.inkSecondary,
        })
        Text(
          L(
            'Waiting for %@',
            this.detail.shareInfo.sharedByName.length > 0 ? this.detail.shareInfo.sharedByName : L('Owner')
          )
        )
          .fontSize(11.5)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette.inkSecondary)
      }
      .padding({ left: 4, bottom: 2 })
    }
  }

  @Builder
  renderInlineQuestionOrPlanItem() {
    if (this.detail !== null && this.detail.pendingRequests.length > 0) {
      Column({ space: 4 }) {
        if (this.isObserverOnly()) {
          this.renderObserverWaitingHeader()
        } else if (this.myAnswerWaitsForPendingRequest()) {
          Row({ space: 6 }) {
            HermeshSymbol({
              name: 'clock',
              sizeVp: 13,
              color: this.palette.inkSecondary,
            })
            Text(
              L(
                'Your answer waits for %@ to confirm it.',
                this.detail.shareInfo.sharedByName.length > 0
                  ? this.detail.shareInfo.sharedByName
                  : L('the owner')
              )
            )
              .fontSize(11.5)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.inkSecondary)
          }
          .padding({ left: 4, bottom: 2 })
        }
        if (
          this.detail.pendingRequests[0].kind === 'question' &&
          this.detail.pendingRequests[0].questionSteps.length > 0
        ) {
          this.renderQuestionStepsWizard()
        } else if (
          this.detail.pendingRequests[0].kind === 'plan_review' &&
          this.detail.pendingRequests[0].planReview !== null
        ) {
          this.renderPlanReviewCard()
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  renderActiveSpineAndWorkState() {
    if (this.detail !== null) {
      Column({ space: 8 }) {
        if (this.detail.transientRetry !== null) {
          this.renderTransientRetryBanner()
        }

        // De-boxed TodoSpine directly on the page canvas (zero outer card, zero "Plan Progress" header)
        if (this.todoSpineWindow() !== null) {
          Column({ space: 0 }) {
            ForEach(
              this.visibleTodoSteps(),
              (td: TodoSpineRow) => {
                Row({ space: 9 }) {
                  // 18vp glyph column with 1vp vertical spine connector below
                  Column({ space: 0 }) {
                    Stack({ alignContent: Alignment.Center }) {
                      if (td.status === 'completed') {
                        HermeshSymbol({
                          name: 'checkmark',
                          sizeVp: 11.5,
                          color: this.palette.gitAdd,
                          strokeWidth: 2.2,
                        })
                      } else if (td.status === 'in_progress') {
                        // Quiet accent dot with soft static ring (no redundant pulse; iOS #253 TodoRunningDot parity)
                        Stack({ alignContent: Alignment.Center }) {
                          Row()
                            .width(14)
                            .height(14)
                            .borderRadius(7)
                            .border({ width: 1, color: this.palette.brandAccent })
                            .opacity(0.4)
                          Row()
                            .width(6)
                            .height(6)
                            .borderRadius(3)
                            .backgroundColor(this.palette.brandAccent)
                        }
                        .width(18)
                        .height(20)
                      } else if (td.status === 'failed') {
                        HermeshSymbol({
                          name: 'xmark',
                          sizeVp: 11,
                          color: this.palette.danger,
                          strokeWidth: 2.2,
                        })
                      } else if (td.status === 'skipped') {
                        HermeshSymbol({
                          name: 'minus',
                          sizeVp: 11,
                          color: this.palette.inkTertiary,
                          strokeWidth: 2.0,
                        })
                      } else {
                        Row()
                          .width(9.5)
                          .height(9.5)
                          .borderRadius(4.75)
                          .border({ width: 1.35, color: this.palette.inkTertiary })
                          .opacity(0.6)
                      }
                    }
                    .width(18)
                    .height(20)
                    .backgroundColor(td.rail ? this.palette.brandAccentSoft : Color.Transparent)

                    if (td.rail === 'first' || td.rail === 'middle') {
                      Column().width(18).height(12).backgroundColor(this.palette.brandAccentSoft)
                    } else if (td.index < td.total - 1) {
                      Column()
                        .width(1)
                        .height(12)
                        .backgroundColor(td.status === 'completed' ? this.palette.gitAdd : this.palette.separator)
                        .opacity(td.status === 'completed' ? 0.42 : 0.85)
                    }
                  }
                  .width(18)
                  .alignItems(HorizontalAlign.Center)

                  // Step text + inline step index / skipped tag
                  Row({ space: 6 }) {
                    Text(td.text)
                      .fontSize(13.5)
                      .lineHeight(19)
                      .fontWeight(td.active ? FontWeight.Medium : FontWeight.Regular)
                      .fontColor(
                        td.status === 'failed'
                          ? this.palette.danger
                          : td.active
                            ? this.palette.ink
                            : td.status === 'pending'
                              ? this.palette.inkSecondary
                              : this.palette.inkTertiary
                      )
                      .layoutWeight(1)

                    if (td.active && td.status !== 'failed') {
                      Text(`${td.index + 1}/${td.total}`)
                        .fontFamily('monospace')
                        .fontSize(11.5)
                        .fontColor(this.palette.inkTertiary)
                    } else if (td.status === 'skipped') {
                      Text(L('Skipped'))
                        .fontSize(10.5)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.palette.inkTertiary)
                        .padding({ left: 5, right: 5, top: 1, bottom: 1 })
                        .backgroundColor(this.palette.fill2)
                        .borderRadius(4)
                    }
                  }
                  .layoutWeight(1)
                  .padding({ top: 0.5, bottom: td.index < td.total - 1 ? 8 : 2 })
                  .alignItems(VerticalAlign.Top)
                }
                .width('100%')
                .alignItems(VerticalAlign.Top)
              },
              (td: TodoSpineRow) => `todo-${td.index}-${td.total}-${td.active}-${td.rail}-${td.status}-${td.text}`
            )
          }
          .width('100%')
          .padding({ top: 2 })
        }

        // Inline connection line (ConnectionCapsule.swift parity): what the page's connection says while down.
        if (this.connectionNoticeKind().length > 0) {
          Row({ space: 8 }) {
            if (this.connectionNoticeKind() === 'no_network') {
              HermeshSymbol({
                name: 'wifi.slash',
                sizeVp: 14,
                color: this.palette.indicatorOrange,
                strokeWidth: 2.0,
              })
            } else if (this.connectionNoticeKind() === 'cant_reach_hermesh') {
              HermeshSymbol({
                name: 'icloud.slash',
                sizeVp: 14,
                color: this.palette.indicatorOrange,
                strokeWidth: 2.0,
              })
            } else if (this.connectionNoticeKind() === 'offline') {
              Row()
                .width(8)
                .height(8)
                .borderRadius(4)
                .border({ width: 1.5, color: this.palette.inkSecondary })
            } else {
              MovingMarkView({
                sizeVp: 18,
                motion: 'wait',
                mono: true,
                monoHex: this.palette.inkSecondary,
                isDark: this.palette.isDark,
              })
            }
            Text(this.connectionLineText())
              .fontSize(13.5)
              .fontColor(this.palette.inkSecondary)
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
            HermeshSymbol({
              name: 'chevron.right',
              sizeVp: 10.5,
              color: this.palette.inkTertiary,
              strokeWidth: 2.0,
            })
          }
          .width('100%')
          .padding({ top: 2, bottom: 2 })
          .onClick(() => {
            AppStore.instance.pushRoute(createRouteEntry('NetworkDiagnostics', '', this.effectiveMachineId()));
          })
        }

        // De-boxed Working line with 3-Beam MovingMarkView + borderless liveThinking below
        if ((this.isSessionRunning() && this.connectionNoticeKind().length === 0) || this.detail.reasoningText.trim().length > 0) {
          Column({ space: 5 }) {
            Row({ space: 9 }) {
              if (this.isSessionRunning()) {
                MovingMarkView({
                  sizeVp: 18,
                  motion: 'pulse',
                  isDark: this.palette.isDark,
                })
              } else {
                HermeshMarkView({
                  sizeVp: 18,
                  mono: true,
                  monoHex: this.palette.inkTertiary,
                  isDark: this.palette.isDark,
                })
              }

              Text(this.activeWorkHeadline())
                .fontSize(13.5)
                .fontColor(this.palette.inkSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .flexShrink(1)

              if (
                this.isSessionRunning() &&
                this.currentTurnStartedAtSec() > 0 &&
                this.liveNowSec >= this.currentTurnStartedAtSec()
              ) {
                Text(formatElapsedDurationSec(this.liveNowSec - this.currentTurnStartedAtSec()))
                  .fontFamily('monospace')
                  .fontSize(12)
                  .fontColor(this.palette.inkTertiary)
              }

              Blank()

              if (this.detail.reasoningText.trim().length > 0) {
                Button({ type: ButtonType.Normal, stateEffect: true }) {
                  HermeshSymbol({
                    name: this.reasoningExpanded ? 'chevron.up' : 'chevron.down',
                    sizeVp: 11.5,
                    color: this.palette.inkTertiary,
                    strokeWidth: 2.0,
                  })
                }
                .borderRadius(0)
                .buttonStyle(ButtonStyleMode.TEXTUAL)
                .backgroundColor(Color.Transparent)
                .padding(0)
                .width(24)
                .height(24)
                .onClick(() => {
                  this.reasoningExpanded = !this.reasoningExpanded;
                })
              }
            }
            .width('100%')

            // Borderless liveThinking trace directly on page canvas aligned with working text
            if (this.detail.reasoningText.trim().length > 0) {
              if (this.reasoningExpanded) {
                Scroll() {
                  Text(this.detail.reasoningText.trim())
                    .fontSize(12.5)
                    .lineHeight(18.5)
                    .fontColor(this.palette.inkSecondary)
                    .width('100%')
                }
                .align(Alignment.Top)
                .constraintSize({ maxHeight: 170 })
                .width('100%')
                .padding({ left: 27, top: 1, bottom: 2 })
              } else {
                Text(this.detail.reasoningText.trim())
                  .fontSize(12.5)
                  .lineHeight(18)
                  .fontColor(this.palette.inkTertiary)
                  .maxLines(3)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
                  .padding({ left: 27, top: 1, bottom: 2 })
                  .onClick(() => {
                    this.reasoningExpanded = true;
                  })
              }
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        if (this.detail.activeBackgroundCount > 0) {
          Row({ space: 5 }) {
            Text(L('%lld background tasks running', this.detail.activeBackgroundCount))
              .fontSize(12.5)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.accentText)
            HermeshSymbol({
              name: 'chevron.right',
              sizeVp: 11,
              color: this.palette.accentText,
              strokeWidth: 2.0,
            })
          }
          .padding({ left: 10, right: 10, top: 6, bottom: 6 })
          .backgroundColor(this.palette.brandAccentSoft)
          .borderRadius(8)
          .onClick(() => {
            this.selectedBgTaskId = '';
            this.confirmStopAllBg = false;
            this.bgSheetOpen = true;
          })
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  renderTransientRetryBanner() {
    if (this.detail !== null && this.detail.transientRetry !== null) {
      Row({ space: 10 }) {
        MovingMarkView({
          sizeVp: 18,
          motion: 'wait',
          mono: true,
          monoHex: this.palette.warning,
          isDark: this.palette.isDark,
        })
        Column({ space: 2 }) {
          Text(
            this.detail.transientRetry.reason.length > 0
              ? this.detail.transientRetry.reason
              : L('Retrying…')
          )
            .fontSize(12.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.warning)
            .maxLines(2)
          if (
            this.detail.transientRetry.retryInSeconds > 0 ||
            this.detail.transientRetry.maxAttempts > 0
          ) {
            Text(
              this.detail.transientRetry.maxAttempts > 0
                ? `${this.detail.transientRetry.attempt}/${this.detail.transientRetry.maxAttempts}${
                    this.detail.transientRetry.retryInSeconds > 0
                      ? ` · ${this.detail.transientRetry.retryInSeconds}s`
                      : ''
                  }`
                : `${this.detail.transientRetry.retryInSeconds}s`
            )
              .fontFamily('monospace')
              .fontSize(11)
              .fontColor(this.palette.inkSecondary)
          }
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        if (!this.isObserverOnly()) {
          Button(L('Interrupt'))
            .height(30)
            .fontSize(12)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.dangerSoft)
            .fontColor(this.palette.danger)
            .borderRadius(8)
            .onClick(() => {
              this.handleInterruptCurrentSession();
            })
        }
      }
      .width('100%')
      .padding(10)
      .backgroundColor(this.palette.warningSoft)
      .borderRadius(10)
      .border({ width: 0.5, color: this.palette.warning })
    }
  }

  @Builder
  renderFailureRecoveryItem() {
    if (this.detail !== null) {
      if (this.detail.failedWorkspaceSwitch !== null) {
        Row({ space: 10 }) {
          HermeshSymbol({
            name: 'exclamationmark.circle',
            sizeVp: 16,
            color: this.palette.danger,
          })
          Column({ space: 6 }) {
            Text(this.detail.failedWorkspaceSwitch.headline)
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.ink)
            if (this.detail.failedWorkspaceSwitch.hint.length > 0) {
              Text(this.detail.failedWorkspaceSwitch.hint)
                .fontSize(12.5)
                .fontColor(this.palette.inkSecondary)
            }
            if (!this.isObserverOnly()) {
              Row({ space: 14 }) {
                if (!this.detail.failedWorkspaceSwitch.busy) {
                  Text(
                    this.detail.failedWorkspaceSwitch.stayLabel.length > 0
                      ? this.detail.failedWorkspaceSwitch.stayLabel
                      : L('Continue')
                  )
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.palette.brandAccent)
                    .onClick(() => {
                      this.handleContinueInCurrentFolder();
                    })
                }
                Button({ type: ButtonType.Normal, stateEffect: true }) {
                  Row({ space: 4 }) {
                    HermeshSymbol({
                      name: 'arrow.clockwise',
                      sizeVp: 12,
                      color: !this.detail.failedWorkspaceSwitch.busy
                        ? this.palette.inkSecondary
                        : this.palette.brandAccent,
                      strokeWidth: 2.0,
                    })
                    Text(L('Retry'))
                      .fontSize(13)
                      .fontWeight(
                        !this.detail.failedWorkspaceSwitch.busy ? FontWeight.Regular : FontWeight.Medium
                      )
                      .fontColor(
                        !this.detail.failedWorkspaceSwitch.busy
                          ? this.palette.inkSecondary
                          : this.palette.brandAccent
                      )
                  }
                }
                .borderRadius(0)
                .buttonStyle(ButtonStyleMode.TEXTUAL)
                .backgroundColor(Color.Transparent)
                .padding(0)
                .onClick(() => {
                  this.handleRetryWorkspaceSwitch();
                })
              }
              .padding({ top: 3 })
            }
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 12, bottom: 12 })
        .backgroundColor(this.palette.fill)
        .borderRadius(13)
        .border({ width: 0.5, color: this.palette.border })
        .alignItems(VerticalAlign.Top)
      } else if (this.detail.sessionFailure !== null) {
        Row({ space: 10 }) {
          HermeshSymbol({
            name: 'exclamationmark.circle',
            sizeVp: 16,
            color: this.palette.danger,
          })
          Column({ space: 5 }) {
            Text(
              this.detail.sessionFailure.headline.length > 0
                ? this.detail.sessionFailure.headline
                : this.detail.sessionFailure.title
            )
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.ink)

            if (this.detail.sessionFailure.advice.length > 0) {
              Text(this.detail.sessionFailure.advice)
                .fontSize(12.5)
                .fontColor(this.palette.inkSecondary)
            }

            Row({ space: 14 }) {
              if (this.detail.sessionFailure.message.trim().length > 0) {
                Row({ space: 3 }) {
                  Text(L('Details'))
                    .fontSize(12.5)
                    .fontColor(this.palette.inkSecondary)
                  HermeshSymbol({
                    name: 'chevron.right',
                    sizeVp: 10.5,
                    color: this.palette.inkSecondary,
                    strokeWidth: 2.0,
                  })
                  .rotate({ angle: this.failureDetailsExpanded ? 90 : 0 })
                  .animation({ duration: 180, curve: Curve.FastOutSlowIn })
                }
                .onClick(() => {
                  this.failureDetailsExpanded = !this.failureDetailsExpanded;
                })
              }

              if (!this.isSharedSession()) {
                Button({ type: ButtonType.Normal, stateEffect: true }) {
                  Row({ space: 4 }) {
                    HermeshSymbol({
                      name: 'arrow.clockwise',
                      sizeVp: 12,
                      color: this.palette.brandAccent,
                      strokeWidth: 2.0,
                    })
                    Text(L('Retry'))
                      .fontSize(12.5)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.palette.brandAccent)
                  }
                }
                .borderRadius(0)
                .buttonStyle(ButtonStyleMode.TEXTUAL)
                .backgroundColor(Color.Transparent)
                .padding(0)
                .onClick(() => {
                  this.handleRetrySessionFailure();
                })

                if (
                  this.detail.sessionFailure.kind === 2 ||
                  this.detail.sessionFailure.kind === 3 ||
                  this.detail.sessionFailure.kind === 4 ||
                  this.detail.sessionFailure.kind === 7 ||
                  this.detail.sessionFailure.kind === 10
                ) {
                  Text(
                    this.detail.sessionFailure.kind === 2
                      ? L('Try another Agent')
                      : L('Try another model')
                  )
                    .fontSize(12.5)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.palette.inkSecondary)
                    .onClick(() => {
                      this.modelSheetContinuing = true;
                      this.modelSearchQuery = '';
                      this.modelSheetOpen = true;
                    })
                }
              }
            }
            .padding({ top: 3 })

            if (this.failureDetailsExpanded && this.detail.sessionFailure.message.trim().length > 0) {
              Text(this.detail.sessionFailure.message.trim())
                .fontFamily('monospace')
                .fontSize(11.5)
                .fontColor(this.palette.inkSecondary)
                .padding({ left: 10, right: 10, top: 8, bottom: 8 })
                .width('100%')
                .backgroundColor(this.palette.surfaceCode)
                .borderRadius(8)
                .border({ width: 0.5, color: this.palette.border })
                .copyOption(CopyOptions.LocalDevice)
            }
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 12, bottom: 12 })
        .backgroundColor(this.palette.fill)
        .borderRadius(13)
        .border({ width: 0.5, color: this.palette.border })
        .alignItems(VerticalAlign.Top)
      }
    }
  }

  @Builder
  renderSessionGitCapsule() {
    if (this.detail !== null && this.detail.session !== null) {
      Row({ space: 0 }) {
        // Left segment: #PR (in palette.ink) or branch name or Project Files -> opens SessionGitPopoverModal
        Button({ type: ButtonType.Capsule, stateEffect: true }) {
          Row({ space: 6 }) {
            if (this.detail.session.gitPrNumber > 0) {
              SharedGitDeliveryGlyphView({
                state: this.gitGlyphState(this.detail.session),
                sizeVp: 15,
                color: this.gitToneHex(this.detail.session),
                isDark: this.palette.isDark,
              })
              Text(`#${this.detail.session.gitPrNumber}`)
                .fontFamily('monospace')
                .fontSize(13.5)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.ink)
              if (this.detail.session.pullRequests.length > 1) {
                Text(`+${this.detail.session.pullRequests.length - 1}`)
                  .fontFamily('monospace')
                  .fontSize(11)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.inkSecondary)
                  .padding({ left: 5, right: 5, top: 1.5, bottom: 1.5 })
                  .backgroundColor(this.palette.fill2)
                  .borderRadius(999)
              }
              if (this.detail.session.gitMembers.length > 0) {
                Divider()
                  .color(this.palette.borderSubtle)
                  .strokeWidth(0.5)
                Column({ space: 6 }) {
                  ForEach(
                    this.detail.session.gitMembers,
                    (gm: SessionGitMemberDto) => {
                      Row({ space: 6 }) {
                        Text(gm.projectId)
                          .fontSize(12.5)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(this.palette.ink)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .layoutWeight(1)
                        Text(
                          gm.pullRequests.length > 0
                            ? `PR #${gm.pullRequests[0].number}${gm.pullRequests.length > 1 ? ` +${gm.pullRequests.length - 1}` : ''}`
                            : gm.state === 'dirty' || gm.dirtyFiles > 0
                              ? (gm.dirtyFiles === 1 ? L('1 uncommitted file') : L('%lld uncommitted files', Math.max(1, gm.dirtyFiles)))
                              : gm.state === 'unpushed' || gm.commitsAhead > 0
                                ? (Math.max(1, gm.commitsAhead) === 1 ? L('1 local commit unpushed') : L('%lld local commits unpushed', Math.max(1, gm.commitsAhead)))
                                : gm.state === 'pushed'
                                  ? L('Committed & pushed')
                                  : gm.state === 'merged'
                                    ? L('Merged')
                                    : L('No code changes')
                        )
                          .fontSize(11.5)
                          .fontColor(
                            gm.state === 'dirty' || gm.state === 'unpushed' || gm.dirtyFiles > 0 || gm.commitsAhead > 0
                              ? this.palette.gitDirty
                              : gm.state === 'merged' || gm.pullRequests[0]?.state === 'merged'
                                ? this.palette.gitMergedBadge
                                : gm.state === 'pushed' || gm.pullRequests.length > 0
                                  ? this.palette.gitAdd
                                  : this.palette.inkSecondary
                          )
                        if (gm.pullRequests.length > 0 && /^https?:\/\//i.test(gm.pullRequests[0].url)) {
                          HermeshSymbol({
                            name: 'arrow.up.right',
                            sizeVp: 11,
                            color: this.palette.inkSecondary,
                            strokeWidth: 2.0,
                          })
                        }
                      }
                      .width('100%')
                      .padding({ top: 3, bottom: 3 })
                      .onClick(() => {
                        if (gm.pullRequests.length > 0 && /^https?:\/\//i.test(gm.pullRequests[0].url)) {
                          this.gitPopoverOpen = false;
                          AppStore.instance.openExternalUrl(gm.pullRequests[0].url);
                        }
                      })
                    },
                    (gm: SessionGitMemberDto) => `gm-${gm.projectId}-${gm.state}-${gm.dirtyFiles}-${gm.commitsAhead}`
                  )
                }
                .width('100%')
              }

              if (this.sessionHasChanges(this.detail.session)) {
                Row()
                  .width(6)
                  .height(6)
                  .borderRadius(3)
                  .backgroundColor(this.palette.gitDirty)
              }
            } else if (this.detail.session.branch.length > 0) {
              SharedGitDeliveryGlyphView({
                state: 'branch',
                sizeVp: 15,
                color: this.gitToneHex(this.detail.session),
                isDark: this.palette.isDark,
              })
              Text(this.detail.session.branch)
                .fontFamily('monospace')
                .fontSize(13)
                .fontColor(this.gitPopoverOpen ? this.palette.ink : this.palette.inkSecondary)
                .constraintSize({ maxWidth: 216 })
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              if (this.detail.session.gitState === 'unpushed') {
                Row()
                  .width(6)
                  .height(6)
                  .borderRadius(3)
                  .backgroundColor(this.palette.brandAccent)
              }
            } else {
              HermeshSymbol({
                name: 'folder',
                sizeVp: 14,
                color: this.palette.inkSecondary,
              })
              Text(L('Project Files'))
                .fontSize(13)
                .fontColor(this.palette.inkSecondary)
            }
          }
        }
        .height(30)
        .padding({ left: 11, right: 11 })
        .buttonStyle(ButtonStyleMode.NORMAL)
        .backgroundColor(this.gitPopoverOpen ? this.palette.fill2 : Color.Transparent)
        .onClick(() => {
          if (
            this.detail !== null &&
            this.detail.session !== null &&
            this.detail.session.branch.length === 0 &&
            this.detail.session.gitPrNumber === 0
          ) {
            if (!this.detail.shareInfo.isSharedWithMe) {
              this.pushFolderRoute('');
            }
          } else {
            const eng = AppStore.instance.getEngine();
            if (eng !== null && this.sessionId.length > 0) {
              eng.inspectSessionsGit([this.sessionId]).catch(() => {
                // Opening the card still works with the cached status if inspection fails.
              });
            }
            this.gitActionsExpanded = false;
            this.gitPopoverOpen = !this.gitPopoverOpen;
          }
        })
        .bindPopup(this.gitPopoverOpen && this.detail !== null && this.detail.session !== null, {
          builder: () => {
            this.renderSessionGitPopoverModal();
          },
          placement: Placement.TopLeft,
          popupColor: Color.Transparent,
          backgroundBlurStyle: BlurStyle.NONE,
          enableArrow: false,
          mask: true,
          autoCancel: true,
          radius: 18,
          targetSpace: 8,
          shadow: this.palette.isDark
            ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
            : { radius: 24, color: 'rgba(0, 0, 0, 0.22)', offsetX: 0, offsetY: 8 },
          onStateChange: (e) => {
            if (!e.isVisible && this.gitPopoverOpen) {
              this.gitPopoverOpen = false;
            }
          },
        })
        .bindContextMenu(this.renderGitCapsuleContextMenu(), ResponseType.LongPress)

        // Right segment (only when hasChanges): +ins (gitAdd) −del (gitDel) -> SessionChanges
        if (this.sessionHasChanges(this.detail.session)) {
          Divider()
            .vertical(true)
            .strokeWidth(0.5)
            .height(13)
            .color(this.palette.separator)

          Button({ type: ButtonType.Capsule, stateEffect: true }) {
            Row({ space: 4.5 }) {
              if (this.detail.session.insertions > 0 || this.detail.session.deletions > 0) {
                if (this.detail.session.insertions > 0 || this.detail.session.deletions === 0) {
                  Text(`+${this.detail.session.insertions}`)
                    .fontFamily('monospace')
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.palette.gitAdd)
                }
                if (this.detail.session.deletions > 0) {
                  Text(`−${this.detail.session.deletions}`)
                    .fontFamily('monospace')
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.palette.gitDel)
                }
              } else {
                Text(
                  this.detail.session.filesChanged === 1
                    ? L('Changed 1 file')
                    : L('Changed %lld files', this.detail.session.filesChanged)
                )
                  .fontSize(13)
                  .fontColor(this.palette.inkSecondary)
              }
            }
          }
          .height(30)
          .padding({ left: 11, right: 11 })
          .buttonStyle(ButtonStyleMode.TEXTUAL)
          .backgroundColor(Color.Transparent)
          .onClick(() => {
            this.openSessionChangesSheet(0);
          })
        }
      }
      .padding(2)
      .backgroundColor(this.palette.fill)
      .borderRadius(17)
      .border({ width: 0.5, color: this.palette.border })
    }
  }

  @Builder
  renderGitCapsuleContextMenu() {
    if (this.detail !== null && this.detail.session !== null) {
      Menu() {
        if (this.availableGitQuickActions(this.detail.session).length > 0) {
          ForEach(
            this.availableGitQuickActions(this.detail.session),
            (act: GitQuickActionSpec) => {
              MenuItem({
                content:
                  (act.id === this.currentPreferredGitQuickActionId() ? '✓ ' : '') +
                  L(act.titleKey),
              }).onClick(() => {
                this.rememberCurrentGitQuickAction(act.id);
                this.sendQuickPrompt(L(act.askKey));
              })
            },
            (act: GitQuickActionSpec) => `git-ctx-${act.id}`
          )
        }
        if (this.detail.session.branch.length > 0) {
          MenuItem({ content: L('Copy Branch Name') }).onClick(() => {
            this.copyCurrentGitBranch();
          })
        }
      }
    }
  }

  @Builder
  renderQueuedStreamBar() {
    if (this.detail !== null && (this.detail.queuedRuns.length > 0 || this.detail.queuePaused)) {
      Column({ space: 10 }) {
        if (this.detail.queuedRuns.length === 0 && this.detail.queuePaused) {
          Row({ space: 8 }) {
            Text(L('Queue paused'))
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.indicatorOrange)
            if (!this.detail.shareInfo.isSharedWithMe) {
              Text('·')
                .fontSize(12)
                .fontColor(this.palette.inkTertiary)
              Text(L('Resume queue'))
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.brandAccent)
                .onClick(() => {
                  this.runQueueOp('RESUME_QUEUE');
                })
            }
          }
        }

        ForEach(
          this.detail.queuedRuns,
          (qr: QueuedRunDto, idx: number) => {
            Column({ space: 5 }) {
              if (this.ownsQueuedRun(qr) && this.editingQueueRunId === qr.runId) {
                Column({ space: 8 }) {
                  TextArea({ text: this.editingQueueText })
                    .width('100%')
                    .constraintSize({ minHeight: 40, maxHeight: 110 })
                    .fontSize(14)
                    .fontColor(this.palette.ink)
                    .backgroundColor(this.palette.bg)
                    .borderRadius(10)
                    .onChange((v: string) => {
                      this.editingQueueText = v;
                    })
                  Row({ space: 14 }) {
                    Blank()
                    Text(L('Cancel'))
                      .fontSize(12.5)
                      .fontColor(this.palette.inkSecondary)
                      .onClick(() => {
                        this.editingQueueRunId = '';
                        this.editingQueueText = '';
                      })
                    Text(L('Save'))
                      .fontSize(12.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(
                        this.editingQueueText.trim().length > 0 || qr.attachments.length > 0
                          ? this.palette.brandAccent
                          : this.palette.inkTertiary
                      )
                      .onClick(() => {
                        if (this.editingQueueText.trim().length > 0 || qr.attachments.length > 0) {
                          this.runQueueOp('EDIT', qr.runId, '', this.editingQueueText.trim(), qr.attachments);
                        }
                      })
                  }
                  .width('100%')
                }
                .constraintSize({ maxWidth: '84%' })
                .padding({ left: 13, right: 13, top: 9, bottom: 9 })
                .backgroundColor(this.palette.surface)
                .borderRadius(16)
                .border({ width: 1, color: this.palette.brandAccent })
              } else {
                this.renderRunAttachments(qr.runId, qr.attachments)
                // Right-aligned pending bubble
                Column({ space: 4 }) {
                  if (qr.sender.length > 0 && !this.ownsQueuedRun(qr)) {
                    Text(L('Message from %@', qr.sender))
                      .fontSize(11)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.palette.inkSecondary)
                  }
                  Text(qr.text)
                    .fontSize(14.5)
                    .lineHeight(21)
                    .fontColor(this.palette.ink)
                }
                .constraintSize({ maxWidth: '84%' })
                .padding({ left: 14, right: 14, top: 9, bottom: 9 })
                .backgroundColor(this.palette.surfaceElevated)
                .borderRadius(18)
                .border({ width: 0.5, color: this.palette.border })
                .alignItems(HorizontalAlign.Start)
                .onClick(() => {
                  if (this.ownsQueuedRun(qr)) {
                    this.editingQueueRunId = qr.runId;
                    this.editingQueueText = qr.text;
                  }
                })

                // Action caption line under pending bubble
                Row({ space: 6 }) {
                  Text(
                    this.detail !== null && this.detail.queuePaused && idx === 0
                      ? L('Queue paused')
                      : this.detail !== null && this.detail.queuedRuns.length > 1
                        ? L('Next #%lld', idx + 1)
                        : L('Next turn')
                  )
                    .fontSize(11.5)
                    .fontColor(
                      this.detail !== null && this.detail.queuePaused && idx === 0
                        ? this.palette.indicatorOrange
                        : this.palette.inkTertiary
                    )

                  if (!this.isObserverOnly()) {
                    if (!(this.detail?.shareInfo.isSharedWithMe ?? false)) {
                      Text('·')
                        .fontSize(11.5)
                        .fontColor(this.palette.inkTertiary)
                      Text(
                        this.detail !== null && this.detail.queuePaused && !this.isSessionRunning()
                          ? L('Resume')
                          : L('Steer')
                      )
                        .fontSize(11.5)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.palette.brandAccent)
                        .onClick(() => {
                          if (this.detail !== null && this.detail.queuePaused && !this.isSessionRunning()) {
                            this.runQueueOp('RESUME_QUEUE');
                          } else {
                            this.runQueueOp('PROMOTE_TO_STEER', qr.runId);
                          }
                        })
                    }

                    if (this.ownsQueuedRun(qr)) {
                      Text('·')
                        .fontSize(11.5)
                        .fontColor(this.palette.inkTertiary)
                      Text(L('Edit'))
                        .fontSize(11.5)
                        .fontColor(this.palette.inkSecondary)
                        .onClick(() => {
                          this.editingQueueRunId = qr.runId;
                          this.editingQueueText = qr.text;
                        })
                    }

                    if (idx > 0 && !(this.detail?.shareInfo.isSharedWithMe ?? false)) {
                      Text('·')
                        .fontSize(11.5)
                        .fontColor(this.palette.inkTertiary)
                      Text(L('Move up'))
                        .fontSize(11.5)
                        .fontColor(this.palette.inkSecondary)
                        .onClick(() => {
                          this.handleMoveQueuedRunUp(qr.runId, idx);
                        })
                    }

                    if (this.ownsQueuedRun(qr)) {
                      Text('·')
                        .fontSize(11.5)
                        .fontColor(this.palette.inkTertiary)
                      Text(L('Withdraw'))
                        .fontSize(11.5)
                        .fontColor(this.palette.inkSecondary)
                        .onClick(() => {
                          this.withdrawQueuedRunWithUndo(qr);
                        })
                    }
                  }
                }
                .padding({ right: 2 })
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.End)
          },
          (qr: QueuedRunDto, idx: number) =>
            `qr-${qr.runId}-${qr.queueOrder}-${qr.text}-${qr.authorId}-${this.ownsQueuedRun(qr)}-${qr.attachments.map((a: AttachmentRefDto) => a.blobSha256).join()}-${this.editingQueueRunId === qr.runId}-${idx}`
        )

        // Batch Footer when >= 2 queued items: Merge into one · Steer all / Resume queue
        if (this.detail.queuedRuns.length >= 2 && !this.detail.shareInfo.isSharedWithMe) {
          Row({ space: 6 }) {
            Text(L('%lld queued', this.detail.queuedRuns.length))
              .fontSize(11.5)
              .fontColor(this.palette.inkTertiary)

            if (this.allQueuedRunsOwnedByOwner(this.detail.queuedRuns)) {
              Text('·')
                .fontSize(11.5)
                .fontColor(this.palette.inkTertiary)

              Text(L('Merge into one'))
                .fontSize(11.5)
                .fontColor(this.palette.inkSecondary)
                .onClick(() => {
                  this.handleMergeAllQueuedRuns();
                })
            }

            Text('·')
              .fontSize(11.5)
              .fontColor(this.palette.inkTertiary)

            Text(this.detail.queuePaused ? L('Resume queue') : L('Steer all'))
              .fontSize(11.5)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.brandAccent)
              .onClick(() => {
                this.handleResumeOrSteerQueue();
              })
          }
          .padding({ right: 2 })
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.End)
    }
  }

  // --- Pinned Bottom Stack (ONLY Collaborator Proposals + ToolApproval / SecretInput) ---

  @Builder
  renderBottomPinnedStack() {
    if (
      this.detail !== null &&
      (this.pendingProposals().length > 0 ||
        this.unacknowledgedDeclinedProposals().length > 0 ||
        (this.detail.pendingRequests.length > 0 &&
          (this.detail.pendingRequests[0].kind === 'tool_approval' ||
            this.detail.pendingRequests[0].kind === 'secret_input')))
    ) {
      Column() {
        Column({ space: 8 }) {
          if (this.pendingProposals().length > 0 || this.unacknowledgedDeclinedProposals().length > 0) {
            this.renderProposalsCard()
          }
          if (
            this.detail.pendingRequests.length > 0 &&
            (this.detail.pendingRequests[0].kind === 'tool_approval' ||
              this.detail.pendingRequests[0].kind === 'secret_input')
          ) {
            this.renderPinnedRuntimeApprovalCard()
          }
        }
        .width('100%')
        .constraintSize({ maxWidth: 768 })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 4, bottom: 2 })
      .alignItems(HorizontalAlign.Center)
    }
  }

  private proposalBadges(prop: MessageProposalDto): Array<string> {
    const out: Array<string> = [];
    const curAgent: string = this.detail?.session?.agent ?? '';
    const curModel: string = this.detail?.session?.model ?? '';
    if (prop.modelInstanceId.length > 0 || prop.model.length > 0) {
      if (prop.modelInstanceId.length > 0 && prop.modelInstanceId !== curAgent) {
        const title: string = codingAgentTitle(prop.modelInstanceId);
        out.push(prop.model.length > 0 ? `${title} · ${prop.model}` : title);
      } else if (prop.model.length > 0 && prop.model !== curModel) {
        out.push(L('Model %@', prop.model));
      }
    }
    if (prop.interactionMode.length > 0 && prop.interactionMode !== 'unspecified') {
      out.push(prop.interactionMode === 'plan' ? L('Plan') : L('Code'));
    }
    if (prop.intent === 'steer') {
      out.push(L('Steer'));
    } else if (prop.intent === 'fresh_context') {
      out.push(L('Fresh context'));
    }
    return out;
  }

  @Builder
  renderProposalsCard() {
    if (this.detail !== null) {
      Column({ space: 6 }) {
        // Grouped pending proposals inside ONE borderRadius(18) card with "Waiting for ..." header
        if (this.pendingProposals().length > 0) {
          Column({ space: 2 }) {
            Row({ space: 6 }) {
              Text(
                !(this.detail.shareInfo.isSharedWithMe)
                  ? L('Waiting for You')
                  : L('Waiting for %@ to confirm', this.detail.shareInfo.sharedByName)
              )
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor(
                  !(this.detail.shareInfo.isSharedWithMe)
                    ? this.palette.indicatorOrange
                    : this.palette.inkSecondary
                )
              Text(`${this.pendingProposals().length}`)
                .fontFamily('monospace')
                .fontSize(12)
                .fontColor(this.palette.inkTertiary)
              Blank()
            }
            .width('100%')
            .padding({ left: 10, right: 10, top: 4, bottom: 2 })

            ForEach(
              this.pendingProposals(),
              (prop: MessageProposalDto) => {
                if (this.expandedProposalId === prop.proposalId || this.editingProposalId === prop.proposalId) {
                  // Expanded proposal view
                  Column({ space: 8 }) {
                    Row({ space: 8 }) {
                      Row() {
                        Text(avatarInitialForName(prop.authorName))
                          .fontSize(10)
                          .fontWeight(FontWeight.Bold)
                          .fontColor($r('app.color.fixed_light_content'))
                      }
                      .width(20)
                      .height(20)
                      .borderRadius(10)
                      .justifyContent(FlexAlign.Center)
                      .backgroundColor(avatarColorForSeed(prop.authorId))

                      Text(this.proposalAuthorLabel(prop))
                        .fontSize(13.5)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(this.palette.ink)
                        .maxLines(1)

                      Text(this.proposalFacts(prop))
                        .fontSize(11)
                        .fontColor(this.palette.inkTertiary)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .layoutWeight(1)

                      HermeshSymbol({
                        name: 'chevron.down',
                        sizeVp: 11.5,
                        color: this.palette.inkTertiary,
                        strokeWidth: 2.0,
                      })
                    }
                    .width('100%')
                    .onClick(() => {
                      this.expandedProposalId = '';
                    })

                    if (prop.quotes.length > 0) {
                        Column({ space: 4 }) {
                          ForEach(
                            prop.quotes,
                            (q: MessageQuoteDto, qIdx: number) => {
                              Row({ space: 7 }) {
                                Column()
                                  .width(2.5)
                                  .borderRadius(1.5)
                                  .alignSelf(ItemAlign.Stretch)
                                  .backgroundColor(
                                    q.mark
                                      ? this.palette.mark
                                      : this.palette.brandAccent
                                  )
                                Column({ space: 2 }) {
                                  Text(q.own ? L('You') : this.agentDisplayName())
                                    .fontSize(10.5)
                                    .fontWeight(FontWeight.Bold)
                                    .fontColor(this.palette.inkSecondary)
                                  Text(`“${q.text}”`)
                                    .fontSize(12)
                                    .fontColor(this.palette.inkSecondary)
                                    .maxLines(2)
                                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                                  if (q.note.length > 0) {
                                    Text(q.note)
                                      .fontSize(12)
                                      .fontWeight(FontWeight.Medium)
                                      .fontColor(this.palette.ink)
                                  }
                                }
                                .layoutWeight(1)
                                .alignItems(HorizontalAlign.Start)
                              }
                              .width('100%')
                              .padding(6)
                              .backgroundColor(this.palette.surface)
                              .borderRadius(8)
                              .onClick(() => {
                                this.scrollToQuotedItem(q.itemId, q.text);
                              })
                            },
                            (q: MessageQuoteDto, qIdx: number) => `pq-${prop.proposalId}-${qIdx}`
                          )
                        }
                        .width('100%')
                        .padding({ left: 28 })
                      }

                      Text(this.proposalBodyText(prop))
                        .fontSize(13.5)
                        .lineHeight(19.5)
                        .fontColor(this.palette.ink)
                        .width('100%')
                        .padding({ left: 28 })
                        .copyOption(CopyOptions.LocalDevice)

                      if (prop.attachments.length > 0 || this.proposalBadges(prop).length > 0) {
                        Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(6), cross: LengthMetrics.vp(6) } }) {
                          ForEach(
                            prop.attachments,
                            (att: AttachmentRefDto) => {
                              Button({ type: ButtonType.Normal, stateEffect: true }) {
                                Row({ space: 4 }) {
                                  HermeshSymbol({
                                    name: 'doc',
                                    sizeVp: 12,
                                    color: this.palette.inkSecondary,
                                  })
                                  Text(fileBaseNameOf(att.name))
                                    .fontSize(11.5)
                                    .fontColor(this.palette.ink)
                                    .maxLines(1)
                                    .constraintSize({ maxWidth: 150 })
                                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                                }
                              }
                              .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                              .buttonStyle(ButtonStyleMode.NORMAL)
                              .backgroundColor(this.palette.surface)
                              .borderRadius(10)
                              .onClick(() => {
                                if (isRasterImagePathOrMime(att.name, att.mimeType)) {
                                  this.showImages(prop.attachments, att);
                                } else {
                                  this.pushAttachmentRoute(att);
                                }
                              })
                            },
                            (att: AttachmentRefDto) => `patt-${prop.proposalId}-${att.blobSha256}`
                          )
                          ForEach(
                            this.proposalBadges(prop),
                            (tag: string) => {
                              Text(tag)
                                .fontSize(11)
                                .fontWeight(FontWeight.Medium)
                                .fontColor(this.palette.inkSecondary)
                                .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                                .backgroundColor(this.palette.fill2)
                                .borderRadius(999)
                            },
                            (tag: string) => `ptag-${prop.proposalId}-${tag}`
                          )
                        }
                        .width('100%')
                        .padding({ left: 28 })
                      }

                      Row({ space: 8 }) {
                        Text(
                          !(this.detail?.shareInfo.isSharedWithMe ?? false)
                            ? L('Runs in “%@” once sent', runtimeModeTitle(this.runtimeMode))
                            : L('Waiting for %@ to confirm', this.detail?.shareInfo.sharedByName ?? '')
                        )
                          .fontSize(11)
                          .fontColor(this.palette.inkTertiary)
                          .maxLines(2)
                          .layoutWeight(1)

                        if (!(this.detail?.shareInfo.isSharedWithMe ?? false)) {
                          Button(L('Decline'))
                            .height(30)
                            .fontSize(12)
                            .buttonStyle(ButtonStyleMode.NORMAL)
                            .backgroundColor(this.palette.surfaceElevated)
                            .fontColor(this.palette.danger)
                            .borderRadius(9)
                            .enabled(this.proposalBusyId !== prop.proposalId)
                            .onClick(() => {
                              this.actProposal(prop, 'decline');
                            })
                          Button(L('Send'))
                            .height(30)
                            .fontSize(12)
                            .fontWeight(FontWeight.Bold)
                            .buttonStyle(ButtonStyleMode.EMPHASIZED)
                            .backgroundColor(this.palette.brandAccent)
                            .fontColor($r('app.color.fixed_light_content'))
                            .borderRadius(9)
                            .enabled(this.proposalBusyId !== prop.proposalId)
                            .onClick(() => {
                              this.actProposal(prop, 'send');
                            })
                        } else if (this.detail?.shareInfo.myRole === 'collaborator' && prop.authorId === AppStore.instance.world.status.ownerId) {
                          if (prop.requestId.length === 0) {
                            Button(L('Edit'))
                              .height(30)
                              .fontSize(12)
                              .buttonStyle(ButtonStyleMode.NORMAL)
                              .backgroundColor(this.palette.surfaceElevated)
                              .fontColor(this.palette.ink)
                              .borderRadius(9)
                              .enabled(this.proposalBusyId !== prop.proposalId)
                              .onClick(() => {
                                this.startEditingProposalInComposer(prop);
                              })
                          }
                          Button(L('Withdraw'))
                            .height(30)
                            .fontSize(12)
                            .buttonStyle(ButtonStyleMode.NORMAL)
                            .backgroundColor(this.palette.surfaceElevated)
                            .fontColor(this.palette.danger)
                            .borderRadius(9)
                            .enabled(this.proposalBusyId !== prop.proposalId)
                            .onClick(() => {
                              this.actProposal(prop, 'withdraw');
                            })
                        }
                      }
                      .width('100%')
                      .padding({ left: 28 })
                  }
                  .width('100%')
                  .padding(10)
                  .backgroundColor(this.palette.fill)
                  .borderRadius(12)
                } else {
                  // Compact collapsed sender row
                  Row({ space: 8 }) {
                    Row() {
                      Text(avatarInitialForName(prop.authorName))
                        .fontSize(10)
                        .fontWeight(FontWeight.Bold)
                        .fontColor($r('app.color.fixed_light_content'))
                    }
                    .width(20)
                    .height(20)
                    .borderRadius(10)
                    .justifyContent(FlexAlign.Center)
                    .backgroundColor(avatarColorForSeed(prop.authorId))

                    Text(this.proposalAuthorLabel(prop))
                      .fontSize(13.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.palette.ink)
                      .maxLines(1)

                    Text(this.proposalOneLinePreview(prop))
                      .fontSize(13.5)
                      .fontColor(this.palette.inkSecondary)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .layoutWeight(1)

                    HermeshSymbol({
                      name: 'chevron.right',
                      sizeVp: 11.5,
                      color: this.palette.inkTertiary,
                      strokeWidth: 2.0,
                    })
                  }
                  .width('100%')
                  .constraintSize({ minHeight: 36 })
                  .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                  .onClick(() => {
                    this.expandedProposalId = prop.proposalId;
                  })
                }
              },
              (prop: MessageProposalDto) =>
                `pwait-${prop.proposalId}-${prop.revision}-${this.expandedProposalId === prop.proposalId}-${this.editingProposalId === prop.proposalId}-${this.proposalBusyId === prop.proposalId}`
            )
          }
          .width('100%')
          .padding(6)
          .backgroundColor(this.palette.surface)
          .borderRadius(18)
          .border({ width: 0.5, color: this.palette.border })
          .shadow(
            this.palette.isDark
              ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
              : {
                  radius: 12,
                  color: this.palette.shadowCard,
                  offsetX: 0,
                  offsetY: 3,
                }
          )
        }

        // Unacknowledged declined proposal notices
        ForEach(
          this.unacknowledgedDeclinedProposals(),
          (prop: MessageProposalDto) => {
            Row({ space: 8 }) {
              Row() {
                Text(avatarInitialForName(this.detail?.shareInfo.sharedByName ?? ''))
                  .fontSize(10)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.fixed_light_content'))
              }
              .width(20)
              .height(20)
              .borderRadius(10)
              .justifyContent(FlexAlign.Center)
              .backgroundColor(avatarColorForSeed(this.detail?.shareInfo.sharedByName ?? 'owner'))

              Text(L('%@ didn’t send this message', this.detail?.shareInfo.sharedByName ?? ''))
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.ink)
                .maxLines(1)

              Text(this.proposalOneLinePreview(prop))
                .fontSize(13)
                .fontColor(this.palette.inkSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)

              Button(L('Got it'))
                .height(28)
                .fontSize(11.5)
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor(this.palette.surfaceElevated)
                .fontColor(this.palette.ink)
                .borderRadius(9)
                .enabled(this.proposalBusyId !== prop.proposalId)
                .onClick(() => {
                  this.actProposal(prop, 'acknowledge');
                })
            }
            .width('100%')
            .padding({ left: 12, right: 12, top: 9, bottom: 9 })
            .backgroundColor(this.palette.surface)
            .borderRadius(18)
            .border({ width: 0.5, color: this.palette.border })
          },
          (prop: MessageProposalDto) => `pdecl-${prop.proposalId}-${prop.revision}-${prop.acknowledged}`
        )
      }
      .width('100%')
    }
  }

  @Builder
  renderPinnedRuntimeApprovalCard() {
    if (this.detail !== null && this.detail.pendingRequests.length > 0) {
      Column({ space: 4 }) {
        if (this.isSharedSession()) {
          this.renderObserverWaitingHeader()
        }
        if (
          this.detail.pendingRequests[0].kind === 'tool_approval' &&
          this.detail.pendingRequests[0].toolApproval !== null
        ) {
          this.renderToolApprovalCard()
        } else if (
          this.detail.pendingRequests[0].kind === 'secret_input' &&
          this.detail.pendingRequests[0].secretInput !== null
        ) {
          this.renderSecretInputCard()
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  // --- QuestionSteps Wizard, ToolApproval Trust-Ladder, PlanReview & SecretInput ---

  private clampedQuestionIdx(total: number): number {
    if (total <= 0) {
      return 0;
    }
    return Math.min(Math.max(0, this.questionStepIdx), total - 1);
  }

  @Builder
  renderQuestionStepsWizard() {
    if (
      this.detail !== null &&
      this.detail.pendingRequests.length > 0 &&
      this.detail.pendingRequests[0].questionSteps.length > 0
    ) {
      Column({ space: 11 }) {
        // Header: AgentLogoView + "%@ asks" + expiry + 1/N vector stepper
        Row({ space: 6 }) {
          AgentLogoView({
            agentId: this.agentRawId().length > 0 ? this.agentRawId() : this.agentDisplayName(),
            sizeVp: 18,
            isDark: this.palette.isDark,
          })
          Text(L('%@ asks', this.agentDisplayName()))
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.inkSecondary)
            .maxLines(1)

          if (this.detail.pendingRequests[0].expiresLeftText.length > 0) {
            Text('·')
              .fontSize(12)
              .fontColor(this.palette.inkTertiary)
            Text(this.detail.pendingRequests[0].expiresLeftText)
              .fontFamily('monospace')
              .fontSize(11.5)
              .fontColor(this.palette.indicatorOrange)
          }

          Blank()

          if (this.detail.pendingRequests[0].questionSteps.length > 1) {
            Row({ space: 2 }) {
              Button({ type: ButtonType.Normal, stateEffect: true }) {
                HermeshSymbol({
                  name: 'chevron.left',
                  sizeVp: 12,
                  color:
                    this.clampedQuestionIdx(this.detail.pendingRequests[0].questionSteps.length) > 0
                      ? this.palette.ink
                      : this.palette.inkTertiary,
                  strokeWidth: 2.1,
                })
              }
              .borderRadius(0)
              .buttonStyle(ButtonStyleMode.TEXTUAL)
              .backgroundColor(Color.Transparent)
              .padding(0)
              .width(26)
              .height(24)
              .accessibilityText(L('Previous'))
              .onClick(() => {
                this.stepQuestionDelta(-1);
              })

              Text(
                `${this.clampedQuestionIdx(this.detail.pendingRequests[0].questionSteps.length) + 1}/${
                  this.detail.pendingRequests[0].questionSteps.length
                }`
              )
                .fontFamily('monospace')
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette.ink)
                .padding({ left: 3, right: 3 })

              Button({ type: ButtonType.Normal, stateEffect: true }) {
                HermeshSymbol({
                  name: 'chevron.right',
                  sizeVp: 12,
                  color:
                    this.clampedQuestionIdx(this.detail.pendingRequests[0].questionSteps.length) + 1 <
                      this.detail.pendingRequests[0].questionSteps.length
                      ? this.palette.ink
                      : this.palette.inkTertiary,
                  strokeWidth: 2.1,
                })
              }
              .borderRadius(0)
              .buttonStyle(ButtonStyleMode.TEXTUAL)
              .backgroundColor(Color.Transparent)
              .padding(0)
              .width(26)
              .height(24)
              .onClick(() => {
                this.stepQuestionDelta(1);
              })
            }
            .padding({ left: 4, right: 4, top: 2, bottom: 2 })
            .backgroundColor(this.palette.fill2)
            .borderRadius(14)
          }
        }
        .width('100%')

        ForEach(
          [
            this.detail.pendingRequests[0].questionSteps[
              this.clampedQuestionIdx(this.detail.pendingRequests[0].questionSteps.length)
            ],
          ],
          (step: RichQuestionStepDto) => {
            Column({ space: 9 }) {
              if (step.header.trim().length > 0 && step.header.trim() !== step.text.trim()) {
                Text(step.header.trim())
                  .fontSize(11.5)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.inkSecondary)
              }

              Text(
                `${step.text}${step.multiSelect ? ` ${L('Select multiple')}` : ''}${
                  step.optional ? L(' (optional)') : ''
                }`
              )
                .fontSize(14.5)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette.ink)

              if (step.options.length > 0) {
                Column({ space: 7 }) {
                  ForEach(
                    step.options,
                    (opt: RichQuestionOptionDto) => {
                      Row({ space: 10 }) {
                        Column() {
                          VectorChoiceIndicator({
                            selected: this.isQuestionOptionPicked(step.id, opt.rawLabel),
                            multiSelect: step.multiSelect,
                            accentHex: this.palette.brandAccent,
                            borderHex: this.palette.inkTertiary,
                          })
                        }
                        .padding({ top: 1 })

                        Column({ space: 3 }) {
                          Row({ space: 6 }) {
                            Text(opt.label)
                              .fontSize(13.5)
                              .fontWeight(FontWeight.Medium)
                              .fontColor(this.palette.ink)
                              .layoutWeight(1)
                            if (opt.recommended) {
                              Text(L('Recommended'))
                                .fontSize(10.5)
                                .fontWeight(FontWeight.Bold)
                                .fontColor(
                                  this.isQuestionOptionPicked(step.id, opt.rawLabel)
                                    ? '#FFFFFF'
                                    : this.palette.brandAccent
                                )
                                .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                                .backgroundColor(
                                  this.isQuestionOptionPicked(step.id, opt.rawLabel)
                                    ? this.palette.brandAccent
                                    : this.palette.brandAccentSoft
                                )
                                .borderRadius(5)
                            }
                          }
                          .width('100%')

                          if (opt.description.length > 0) {
                            Text(opt.description)
                              .fontSize(12)
                              .fontColor(this.palette.inkSecondary)
                          }
                        }
                        .layoutWeight(1)
                        .alignItems(HorizontalAlign.Start)
                      }
                      .width('100%')
                      .padding({ left: 12, right: 12, top: 10, bottom: 10 })
                      .alignItems(VerticalAlign.Top)
                      .backgroundColor(
                        this.isQuestionOptionPicked(step.id, opt.rawLabel)
                          ? this.palette.brandAccentSoft
                          : this.palette.fill
                      )
                      .borderRadius(15)
                      .border({
                        width: this.isQuestionOptionPicked(step.id, opt.rawLabel) ? 1.3 : 0.5,
                        color: this.isQuestionOptionPicked(step.id, opt.rawLabel)
                          ? this.palette.brandAccent
                          : this.palette.border,
                      })
                      .onClick(() => {
                        if (!this.answersReadOnly() && this.detail !== null && this.detail.pendingRequests.length > 0) {
                          this.toggleQuestionOption(this.detail.pendingRequests[0], step, opt);
                        }
                      })
                    },
                    (opt: RichQuestionOptionDto) =>
                      `qopt-${step.id}-${opt.id}-${opt.rawLabel}-${this.isQuestionOptionPicked(step.id, opt.rawLabel)}`
                  )
                }
                .width('100%')
              }

              // Custom text or secret field with leading 'lock' / 'square.and.pencil' & 'eye' / 'eye.slash'
              if (step.allowOther || step.options.length === 0) {
                Row({ space: 8 }) {
                  HermeshSymbol({
                    name: step.secret ? 'lock' : 'square.and.pencil',
                    sizeVp: 14.5,
                    color:
                      this.getQuestionCustomText(step.id).trim().length > 0
                        ? this.palette.brandAccent
                        : this.palette.inkSecondary,
                  })

                  TextInput({
                    text: this.getQuestionCustomText(step.id),
                    placeholder: step.secret
                      ? L('Your answer (secret: only the agent gets it, nothing records it)')
                      : step.options.length === 0
                        ? L('Write your answer…')
                        : L('Or write your own answer…'),
                  })
                    .type(step.secret && !this.questionRevealSecret ? InputType.Password : InputType.Normal)
                    .showPasswordIcon(false)
                    .layoutWeight(1)
                    .height(38)
                    .fontSize(13.5)
                    .fontColor(this.palette.ink)
                    .placeholderColor(this.palette.inkTertiary)
                    .backgroundColor(Color.Transparent)
                    .padding({ left: 0, right: 0 })
                    .enabled(!this.answersReadOnly())
                    .onEditChange((editing: boolean) => {
                      this.inlinePromptFocused = editing;
                    })
                    .onChange((v: string) => {
                      this.updateQuestionCustomText(step, v);
                    })
                    .onSubmit(() => {
                      this.handleQuestionInputSubmit();
                    })

                  if (step.secret) {
                    Button({ type: ButtonType.Normal, stateEffect: true }) {
                      HermeshSymbol({
                        name: this.questionRevealSecret ? 'eye.slash' : 'eye',
                        sizeVp: 16,
                        color: this.palette.inkSecondary,
                      })
                    }
                    .borderRadius(0)
                    .buttonStyle(ButtonStyleMode.TEXTUAL)
                    .backgroundColor(Color.Transparent)
                    .padding(0)
                    .width(28)
                    .height(28)
                    .onClick(() => {
                      this.questionRevealSecret = !this.questionRevealSecret;
                    })
                  }
                }
                .width('100%')
                .padding({ left: 12, right: 10, top: 2, bottom: 2 })
                .backgroundColor(
                  this.getQuestionCustomText(step.id).trim().length > 0 && !this.inlinePromptFocused
                    ? this.palette.brandAccentSoft
                    : this.palette.fill
                )
                .borderRadius(14)
                .border({
                  width: this.getQuestionCustomText(step.id).trim().length > 0 || this.inlinePromptFocused ? 1.1 : 0.5,
                  color:
                    this.getQuestionCustomText(step.id).trim().length > 0 || this.inlinePromptFocused
                      ? this.palette.brandAccent
                      : this.palette.border,
                })
              }

              // 2-Button Footer: Don't Answer + dynamic Continue / Skip / Answer
              if (!this.answersReadOnly() && this.detail !== null && this.detail.pendingRequests.length > 0) {
                Row({ space: 10 }) {
                  Button(L('Don’t Answer'))
                    .layoutWeight(1)
                    .height(38)
                    .fontSize(13)
                    .buttonStyle(ButtonStyleMode.NORMAL)
                    .backgroundColor(this.palette.surfaceElevated)
                    .fontColor(this.palette.ink)
                    .borderRadius(12)
                    .enabled(!this.requestSubmitting)
                    .onClick(() => {
                      this.handleQuestionAction(true);
                    })

                  if (
                    !this.areAllRequiredQuestionsAnswered(this.detail.pendingRequests[0].questionSteps) &&
                    this.detail.pendingRequests[0].questionSteps.length > 1 &&
                    this.isQuestionStepAnswered(step) &&
                    this.nextUnansweredQuestionStep(
                      this.detail.pendingRequests[0].questionSteps,
                      this.clampedQuestionIdx(this.detail.pendingRequests[0].questionSteps.length)
                    ) >= 0
                  ) {
                    Button(L('Continue'))
                      .layoutWeight(1)
                      .height(38)
                      .fontSize(13)
                      .fontWeight(FontWeight.Bold)
                      .buttonStyle(ButtonStyleMode.EMPHASIZED)
                      .backgroundColor(this.palette.brandAccent)
                      .fontColor($r('app.color.fixed_light_content'))
                      .borderRadius(12)
                      .onClick(() => {
                        this.advanceToNextUnansweredQuestion();
                      })
                  } else if (
                    !this.areAllRequiredQuestionsAnswered(this.detail.pendingRequests[0].questionSteps) &&
                    this.detail.pendingRequests[0].questionSteps.length > 1 &&
                    step.optional &&
                    this.nextUnansweredQuestionStep(
                      this.detail.pendingRequests[0].questionSteps,
                      this.clampedQuestionIdx(this.detail.pendingRequests[0].questionSteps.length)
                    ) >= 0
                  ) {
                    Button(L('Skip'))
                      .layoutWeight(1)
                      .height(38)
                      .fontSize(13)
                      .buttonStyle(ButtonStyleMode.NORMAL)
                      .backgroundColor(this.palette.surfaceElevated)
                      .fontColor(this.palette.ink)
                      .borderRadius(12)
                      .onClick(() => {
                        this.advanceToNextUnansweredQuestion();
                      })
                  } else {
                    Button(L('Answer'))
                      .layoutWeight(1)
                      .height(38)
                      .fontSize(13)
                      .fontWeight(FontWeight.Bold)
                      .buttonStyle(ButtonStyleMode.EMPHASIZED)
                      .backgroundColor(this.palette.brandAccent)
                      .fontColor($r('app.color.fixed_light_content'))
                      .opacity(
                        !this.requestSubmitting &&
                          this.areAllRequiredQuestionsAnswered(this.detail.pendingRequests[0].questionSteps)
                          ? 1.0
                          : 0.42
                      )
                      .borderRadius(12)
                      .enabled(
                        !this.requestSubmitting &&
                          this.areAllRequiredQuestionsAnswered(this.detail.pendingRequests[0].questionSteps)
                      )
                      .onClick(() => {
                        this.handleQuestionAction(false);
                      })
                  }
                }
                .width('100%')
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          },
          (st: RichQuestionStepDto) =>
            `qstep-${this.activeRequestId}-${st.id}-${this.questionStepIdx}`
        )
      }
      .width('100%')
      .padding(14)
      .backgroundColor(this.palette.surface)
      .borderRadius(22)
      .border({ width: 0.5, color: this.palette.border })
      .shadow(
        this.palette.isDark
          ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
          : {
              radius: 12,
              color: this.palette.shadowCard,
              offsetX: 0,
              offsetY: 3,
            }
      )
      .alignItems(HorizontalAlign.Start)
      .gesture(
        PanGesture({ fingers: 1, direction: PanDirection.Horizontal, distance: 32 }).onActionEnd(
          (ev: GestureEvent) => {
            this.handleQuestionHorizontalSwipe(ev.offsetX);
          }
        )
      )
    }
  }

  @Builder
  renderToolApprovalCard() {
    if (
      this.detail !== null &&
      this.detail.pendingRequests.length > 0 &&
      this.detail.pendingRequests[0].toolApproval !== null
    ) {
      Column({ space: 10 }) {
        if (this.approvalShowingModes && !this.isSharedSession()) {
          // In-card Permission Mode Picker
          Row() {
            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Row({ space: 4 }) {
                HermeshSymbol({
                  name: 'chevron.left',
                  sizeVp: 14,
                  color: this.palette.brandAccent,
                  strokeWidth: 2.1,
                })
                Text(L('Back'))
                  .fontSize(13.5)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.brandAccent)
              }
            }
            .borderRadius(0)
            .buttonStyle(ButtonStyleMode.TEXTUAL)
            .backgroundColor(Color.Transparent)
            .padding(0)
            .onClick(() => {
              this.approvalPickedFullInModes = false;
              this.approvalShowingModes = false;
            })
            Blank()
            Text(L('Permission Mode'))
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.ink)
            Blank()
            Row().width(48).height(18)
          }
          .width('100%')

          ForEach(
            RUNTIME_MODES,
            (spec: RuntimeModeSpec) => {
              Row({ space: 10 }) {
                Stack({ alignContent: Alignment.Center }) {
                  if (spec.id === 'full_access') {
                    HermeshSymbol({
                      name: 'bolt.fill',
                      sizeVp: 14,
                      color: this.palette.indicatorOrange,
                    })
                  } else if (!this.approvalPickedFullInModes && this.runtimeMode === spec.id) {
                    HermeshSymbol({
                      name: 'checkmark',
                      sizeVp: 14,
                      color: this.palette.brandAccent,
                      strokeWidth: 2.2,
                    })
                  }
                }
                .width(18)
                .height(18)

                Column({ space: 2 }) {
                  Text(L(spec.labelKey))
                    .fontSize(13.5)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(spec.id === 'full_access' ? this.palette.indicatorOrange : this.palette.ink)
                  Text(
                    isRuntimeModeWithinCeiling(spec.id, this.maxRuntimeMode)
                      ? L(spec.hintKey)
                      : L('Above the limit this machine or grant allows')
                  )
                    .fontSize(11.5)
                    .fontColor(this.palette.inkSecondary)
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
              }
              .width('100%')
              .padding({ left: 11, right: 11, top: 9, bottom: 9 })
              .opacity(isRuntimeModeWithinCeiling(spec.id, this.maxRuntimeMode) ? 1.0 : this.palette.disabledOpacity)
              .backgroundColor(
                spec.id === 'full_access' && this.approvalPickedFullInModes
                  ? this.palette.warningSoft
                  : !this.approvalPickedFullInModes && this.runtimeMode === spec.id
                    ? this.palette.brandAccentSoft
                    : this.palette.fill
              )
              .borderRadius(12)
              .border({
                width:
                  (spec.id === 'full_access' && this.approvalPickedFullInModes) ||
                  (!this.approvalPickedFullInModes && this.runtimeMode === spec.id)
                    ? 1.1
                    : 0.5,
                color:
                  spec.id === 'full_access' && this.approvalPickedFullInModes
                    ? this.palette.indicatorOrange
                    : !this.approvalPickedFullInModes && this.runtimeMode === spec.id
                      ? this.palette.brandAccent
                      : this.palette.border,
              })
              .onClick(() => {
                if (!isRuntimeModeWithinCeiling(spec.id, this.maxRuntimeMode) || this.requestSubmitting) {
                  return;
                }
                if (spec.id === 'full_access') {
                  this.approvalPickedFullInModes = true;
                  return;
                }
                this.pickApprovalRuntimeMode(spec);
              })
            },
            (spec: RuntimeModeSpec) =>
              `aprm-${spec.id}-${this.runtimeMode}-${this.approvalPickedFullInModes}-${this.maxRuntimeMode}`
          )

          if (this.approvalPickedFullInModes) {
            Text(
              L(
                'All commands and file edits in this session will run without asking, including this one.'
              )
            )
              .fontSize(11.5)
              .fontColor(this.palette.inkSecondary)
              .padding(10)
              .width('100%')
              .backgroundColor(this.palette.warningSoft)
              .borderRadius(11)
              .border({ width: 0.5, color: this.palette.indicatorOrange })

            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Row({ space: 6 }) {
                HermeshSymbol({
                  name: 'bolt.fill',
                  sizeVp: 15,
                  color: this.palette.fixedLight,
                })
                Text(L('Turn On Full Access & Allow'))
                  .fontSize(13.5)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.fixed_light_content'))
              }
              .width('100%')
              .justifyContent(FlexAlign.Center)
            }
            .padding(0)
            .width('100%')
            .height(44)
            .buttonStyle(ButtonStyleMode.EMPHASIZED)
            .backgroundColor(this.palette.indicatorOrange)
            .borderRadius(14)
            .opacity(this.requestSubmitting ? 0.5 : 1.0)
            .enabled(!this.requestSubmitting)
            .onClick(() => {
              this.handleGrantFullAccessApproval();
            })
          }
        } else {
          // Main Approval Card Body
          Row({ space: 8 }) {
            AgentLogoView({
              agentId: this.agentRawId().length > 0 ? this.agentRawId() : this.agentDisplayName(),
              sizeVp: 20,
              isDark: this.palette.isDark,
            })
            Text(this.detail.pendingRequests[0].title)
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.ink)
              .maxLines(2)
              .layoutWeight(1)
            if (this.detail.pendingRequests[0].toolApproval.outsideWorkspace) {
              Text(L('Outside the project'))
                .fontSize(11)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette.indicatorOrange)
                .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                .backgroundColor(this.palette.warningSoft)
                .borderRadius(10)
            }
          }
          .width('100%')

          if (this.detail.pendingRequests[0].toolApproval.reason.length > 0) {
            Text(this.detail.pendingRequests[0].toolApproval.reason)
              .fontSize(12.5)
              .fontColor(this.palette.inkSecondary)
          }

          if (this.approvalModeNotice.length > 0) {
            Row({ space: 5 }) {
              HermeshSymbol({
                name: 'checkmark.circle.fill',
                sizeVp: 13.5,
                color: this.palette.success,
              })
              Text(this.approvalModeNotice)
                .fontSize(11.5)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.success)
            }
            .padding({ left: 9, right: 10, top: 4, bottom: 4 })
            .backgroundColor(this.palette.successSoft)
            .borderRadius(12)
          }

          if (
            this.detail.pendingRequests[0].toolApproval.command.length > 0 ||
            this.detail.pendingRequests[0].toolApproval.targetPath.length > 0
          ) {
            Scroll() {
              Text(
                this.detail.pendingRequests[0].toolApproval.command.length > 0
                  ? this.detail.pendingRequests[0].toolApproval.command
                  : this.detail.pendingRequests[0].toolApproval.targetPath
              )
                .fontFamily('monospace')
                .fontSize(12)
                .fontColor(this.palette.ink)
                .width('100%')
                .copyOption(CopyOptions.LocalDevice)
            }
            .align(Alignment.Top)
            .constraintSize({ maxHeight: 128 })
            .padding({ left: 11, right: 11, top: 9, bottom: 9 })
            .width('100%')
            .backgroundColor(this.palette.surfaceCode)
            .borderRadius(13)
            .border({ width: 0.5, color: this.palette.borderSubtle })
          }

          if (this.detail.pendingRequests[0].toolApproval.diffPreview.length > 0) {
            this.renderDiffPreviewSnippet(
              this.detail.pendingRequests[0].toolApproval.diffPreview,
              parseUnifiedDiff(this.detail.pendingRequests[0].toolApproval.diffPreview)
            )
          }

          if (!this.isSharedSession()) {
            // Trust-ladder native CapsuleSegmentButtonV2 scope selector [Once | Always Allow | Full Access]
            if (this.availableApprovalScopes(this.detail.pendingRequests[0].toolApproval).length > 1) {
              HermeshSegmentControl({
                labels: this.availableApprovalScopes(this.detail.pendingRequests[0].toolApproval).map((sc: string) =>
                  sc === 'full_access' ? L('Full Access') : sc === 'always' ? L('Always Allow') : L('Once')
                ),
                selectedIndex: Math.max(
                  0,
                  this.availableApprovalScopes(this.detail.pendingRequests[0].toolApproval).indexOf(
                    this.effectiveApprovalScope(this.detail.pendingRequests[0].toolApproval!)
                  )
                ),
                palette: this.palette,
                compact: true,
                onSelect: (idx: number) => {
                  const scopes = this.availableApprovalScopes(this.detail!.pendingRequests[0].toolApproval!);
                  if (!this.requestSubmitting && idx >= 0 && idx < scopes.length) {
                    this.approvalScope = scopes[idx];
                  }
                },
              })
                .width('100%')
            }

            // Scope hint caption
            Text(
              this.effectiveApprovalScope(this.detail.pendingRequests[0].toolApproval) === 'full_access'
                ? L('Switch to Full Access — stop asking for this session.')
                : this.effectiveApprovalScope(this.detail.pendingRequests[0].toolApproval) === 'always'
                  ? L('Don’t ask again for similar actions in this session.')
                  : L('Allow this once and ask again next time.')
            )
              .fontSize(11.5)
              .fontColor(
                this.effectiveApprovalScope(this.detail.pendingRequests[0].toolApproval) === 'full_access'
                  ? this.palette.indicatorOrange
                  : this.palette.inkSecondary
              )

            // Full-width Primary Confirm Button (vector bolt.fill when full_access)
            Row({ space: 6 }) {
              if (this.effectiveApprovalScope(this.detail.pendingRequests[0].toolApproval) === 'full_access') {
                HermeshSymbol({
                  name: 'bolt.fill',
                  sizeVp: 15,
                  color: this.palette.fixedLight,
                })
              }
              Text(
                this.effectiveApprovalScope(this.detail.pendingRequests[0].toolApproval) === 'full_access'
                  ? L('Turn On Full Access & Allow')
                  : this.effectiveApprovalScope(this.detail.pendingRequests[0].toolApproval) === 'always'
                    ? L('Always Allow')
                    : L('Allow Once')
              )
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.fixed_light_content'))
            }
            .width('100%')
            .height(44)
            .justifyContent(FlexAlign.Center)
            .backgroundColor(
              this.effectiveApprovalScope(this.detail.pendingRequests[0].toolApproval) === 'full_access'
                ? this.palette.indicatorOrange
                : this.palette.brandAccent
            )
            .borderRadius(14)
            .opacity(this.requestSubmitting ? 0.5 : 1.0)
            .enabled(!this.requestSubmitting)
            .onClick(() => {
              this.handleApproveActiveTool();
            })

            // Footer Bar: Deny + Mode: ...
            Row({ space: 8 }) {
              Text(L('Deny'))
                .fontSize(13.5)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.danger)
                .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                .onClick(() => {
                  this.handleDeclineActiveRequest();
                })

              Blank()

              if (
                this.detail.pendingRequests[0].toolApproval.toolCategory !== 'qwenpaw' &&
                !this.detail.shareInfo.isSharedWithMe
              ) {
                Row({ space: 5 }) {
                  HermeshSymbol({
                    name: this.runtimeMode === 'full_access' ? 'bolt.fill' : 'shield',
                    sizeVp: 13,
                    color:
                      this.runtimeMode === 'full_access'
                        ? this.palette.indicatorOrange
                        : this.palette.inkSecondary,
                  })
                  Text(L('Mode: %@', runtimeModeTitle(this.runtimeMode)))
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.palette.inkSecondary)
                  HermeshSymbol({
                    name: 'chevron.right',
                    sizeVp: 10.5,
                    color: this.palette.inkTertiary,
                    strokeWidth: 2.0,
                  })
                }
                .height(32)
                .padding({ left: 10, right: 10 })
                .backgroundColor(this.palette.fill)
                .borderRadius(10)
                .border({ width: 0.5, color: this.palette.border })
                .onClick(() => {
                  this.approvalPickedFullInModes = false;
                  this.approvalShowingModes = true;
                })
              }
            }
            .width('100%')
          }
        }
      }
      .width('100%')
      .padding(14)
      .backgroundColor(this.palette.surface)
      .borderRadius(24)
      .border({ width: 0.5, color: this.palette.border })
      .shadow(
        this.palette.isDark
          ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
          : {
              radius: 16,
              color: this.palette.shadowCard,
              offsetX: 0,
              offsetY: 4,
            }
      )
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  renderDiffPreviewSnippet(rawPreview: string, parsed: Array<DiffFile>) {
    Scroll() {
      if (parsed.length > 0) {
        Column({ space: 6 }) {
          ForEach(
            parsed,
            (df: DiffFile, idx: number) => {
              UnifiedDiffFileCard({
                diffFile: df,
                showHeader: true,
                palette: this.palette,
              })
            },
            (df: DiffFile, idx: number) => `apdf-${df.path}-${idx}`
          )
        }
        .width('100%')
      } else {
        Text(rawPreview)
          .fontFamily('monospace')
          .fontSize(11.5)
          .fontColor(this.palette.ink)
          .padding(10)
          .width('100%')
          .backgroundColor(this.palette.surfaceCode)
          .borderRadius(8)
      }
    }
    .align(Alignment.Top)
    .constraintSize({ maxHeight: 140 })
    .width('100%')
  }

  @Builder
  renderPlanReviewCard() {
    if (
      this.detail !== null &&
      this.detail.pendingRequests.length > 0 &&
      this.detail.pendingRequests[0].planReview !== null
    ) {
      Column({ space: 11 }) {
        // Header: AgentLogoView + "%@ · Plan ready" + gated "Plan -> Code" badge
        Row({ space: 6 }) {
          AgentLogoView({
            agentId: this.agentRawId().length > 0 ? this.agentRawId() : this.agentDisplayName(),
            sizeVp: 18,
            isDark: this.palette.isDark,
          })
          Text(L('%@ · Plan ready', this.agentDisplayName()))
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.inkSecondary)
            .layoutWeight(1)

          if (this.isPlanModeActive()) {
            Row({ space: 4 }) {
              Text(L('Plan'))
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.inkSecondary)
              HermeshSymbol({
                name: 'arrow.right',
                sizeVp: 10,
                color: this.palette.inkTertiary,
                strokeWidth: 2.0,
              })
              Text(L('Code'))
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.inkSecondary)
            }
            .padding({ left: 8, right: 8, top: 3, bottom: 3 })
            .backgroundColor(this.palette.fill2)
            .borderRadius(10)
          }
        }
        .width('100%')

        Text(
          this.detail.pendingRequests[0].planReview.title.trim().length > 0
            ? this.detail.pendingRequests[0].planReview.title.trim()
            : L('Start on this plan?')
        )
          .fontSize(14.5)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.ink)

        if (!this.answersReadOnly()) {
          if (this.planRevising) {
            Row({ space: 8 }) {
              HermeshSymbol({
                name: 'square.and.pencil',
                sizeVp: 14.5,
                color:
                  this.planFeedbackText.trim().length > 0 || this.inlinePromptFocused
                    ? this.palette.brandAccent
                    : this.palette.inkSecondary,
              })
              TextInput({
                text: this.planFeedbackText,
                placeholder: L('Tell %@ what to adjust…', this.agentDisplayName()),
              })
                .layoutWeight(1)
                .height(38)
                .fontSize(13.5)
                .fontColor(this.palette.ink)
                .placeholderColor(this.palette.inkTertiary)
                .backgroundColor(Color.Transparent)
                .padding({ left: 0, right: 0 })
                .onEditChange((editing: boolean) => {
                  this.inlinePromptFocused = editing;
                })
                .onChange((v: string) => {
                  this.planFeedbackText = v;
                })
                .onSubmit(() => {
                  this.handleReviseActivePlan();
                })
            }
            .width('100%')
            .padding({ left: 12, right: 12, top: 2, bottom: 2 })
            .backgroundColor(
              this.planFeedbackText.trim().length > 0 && !this.inlinePromptFocused
                ? this.palette.brandAccentSoft
                : this.palette.fill
            )
            .borderRadius(14)
            .border({
              width: this.planFeedbackText.trim().length > 0 || this.inlinePromptFocused ? 1.1 : 0.5,
              color:
                this.planFeedbackText.trim().length > 0 || this.inlinePromptFocused
                  ? this.palette.brandAccent
                  : this.palette.border,
            })

            Row({ space: 10 }) {
              Button(L('Cancel'))
                .layoutWeight(1)
                .height(38)
                .fontSize(13)
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor(this.palette.surfaceElevated)
                .fontColor(this.palette.ink)
                .borderRadius(12)
                .onClick(() => {
                  this.inlinePromptFocused = false;
                  this.planRevising = false;
                  this.planFeedbackText = '';
                })
              Button(L('Send Feedback'))
                .layoutWeight(1)
                .height(38)
                .fontSize(13)
                .fontWeight(FontWeight.Bold)
                .buttonStyle(ButtonStyleMode.EMPHASIZED)
                .backgroundColor(this.palette.brandAccent)
                .fontColor($r('app.color.fixed_light_content'))
                .opacity(!this.requestSubmitting && this.planFeedbackText.trim().length > 0 ? 1.0 : this.palette.disabledOpacity)
                .borderRadius(12)
                .enabled(!this.requestSubmitting && this.planFeedbackText.trim().length > 0)
                .onClick(() => {
                  this.handleReviseActivePlan();
                })
            }
            .width('100%')
          } else {
            Row({ space: 10 }) {
              Button(L('Request Changes'))
                .layoutWeight(1)
                .height(38)
                .fontSize(13)
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor(this.palette.surfaceElevated)
                .fontColor(this.palette.ink)
                .borderRadius(12)
                .enabled(!this.requestSubmitting)
                .onClick(() => {
                  this.planRevising = true;
                })
              Button(L('Approve & Start'))
                .layoutWeight(1)
                .height(38)
                .fontSize(13)
                .fontWeight(FontWeight.Bold)
                .buttonStyle(ButtonStyleMode.EMPHASIZED)
                .backgroundColor(this.palette.brandAccent)
                .fontColor($r('app.color.fixed_light_content'))
                .borderRadius(12)
                .enabled(!this.requestSubmitting)
                .onClick(() => {
                  this.handleApproveActivePlan();
                })
            }
            .width('100%')
          }
        }
      }
      .width('100%')
      .padding(14)
      .backgroundColor(this.palette.surface)
      .borderRadius(22)
      .border({ width: 0.5, color: this.palette.border })
      .shadow(
        this.palette.isDark
          ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
          : {
              radius: 12,
              color: this.palette.shadowCard,
              offsetX: 0,
              offsetY: 3,
            }
      )
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  renderSecretInputCard() {
    if (
      this.detail !== null &&
      this.detail.pendingRequests.length > 0 &&
      this.detail.pendingRequests[0].secretInput !== null
    ) {
      Column({ space: 10 }) {
        Row({ space: 8 }) {
          AgentLogoView({
            agentId: this.agentRawId().length > 0 ? this.agentRawId() : this.agentDisplayName(),
            sizeVp: 20,
            isDark: this.palette.isDark,
          })
          Text(
            this.detail.pendingRequests[0].secretInput.label.length > 0
              ? this.detail.pendingRequests[0].secretInput.label
              : sessionsL('Needs a secret')
          )
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.ink)
            .layoutWeight(1)
        }
        .width('100%')

        if (this.detail.pendingRequests[0].secretInput.reason.length > 0) {
          Text(this.detail.pendingRequests[0].secretInput.reason)
            .fontSize(12.5)
            .fontColor(this.palette.inkSecondary)
        }

        if (this.detail.pendingRequests[0].secretInput.delivery.length > 0) {
          Text(this.detail.pendingRequests[0].secretInput.delivery)
            .fontFamily('monospace')
            .fontSize(11.5)
            .fontColor(this.palette.inkTertiary)
        }

        if (!this.isSharedSession()) {
          Row({ space: 8 }) {
            HermeshSymbol({
              name: 'lock',
              sizeVp: 15,
              color:
                this.secretInputText.trim().length > 0
                  ? this.palette.brandAccent
                  : this.palette.inkSecondary,
            })

            TextInput({
              text: this.secretInputText,
              placeholder:
                this.detail.pendingRequests[0].secretInput.placeholder.length > 0
                  ? this.detail.pendingRequests[0].secretInput.placeholder
                  : L('Your answer (secret: only the agent gets it, nothing records it)'),
            })
              .type(this.secretInputRevealed ? InputType.Normal : InputType.Password)
              .showPasswordIcon(false)
              .layoutWeight(1)
              .height(38)
              .fontSize(13.5)
              .fontColor(this.palette.ink)
              .placeholderColor(this.palette.inkTertiary)
              .backgroundColor(Color.Transparent)
              .padding({ left: 0, right: 0 })
              .onChange((v: string) => {
                this.secretInputText = v;
              })

            Button({ type: ButtonType.Normal, stateEffect: true }) {
              HermeshSymbol({
                name: this.secretInputRevealed ? 'eye.slash' : 'eye',
                sizeVp: 16,
                color: this.palette.inkSecondary,
              })
            }
            .borderRadius(0)
            .buttonStyle(ButtonStyleMode.TEXTUAL)
            .backgroundColor(Color.Transparent)
            .padding(0)
            .width(30)
            .height(30)
            .onClick(() => {
              this.secretInputRevealed = !this.secretInputRevealed;
            })
          }
          .width('100%')
          .padding({ left: 12, right: 10, top: 2, bottom: 2 })
          .backgroundColor(this.palette.fill)
          .borderRadius(14)
          .border({
            width: this.secretInputText.trim().length > 0 ? 1 : 0.5,
            color: this.secretInputText.trim().length > 0 ? this.palette.brandAccent : this.palette.border,
          })

          Row({ space: 10 }) {
            Button(L('Don’t Answer'))
              .layoutWeight(1)
              .height(38)
              .fontSize(13)
              .buttonStyle(ButtonStyleMode.NORMAL)
              .backgroundColor(this.palette.surfaceElevated)
              .fontColor(this.palette.ink)
              .borderRadius(12)
              .enabled(!this.requestSubmitting)
              .onClick(() => {
                this.handleSecretInputAction(true);
              })
            Button(L('Send'))
              .layoutWeight(1)
              .height(38)
              .fontSize(13)
              .fontWeight(FontWeight.Bold)
              .buttonStyle(ButtonStyleMode.EMPHASIZED)
              .backgroundColor(this.palette.brandAccent)
              .fontColor($r('app.color.fixed_light_content'))
              .opacity(!this.requestSubmitting && this.secretInputText.trim().length > 0 ? 1.0 : this.palette.disabledOpacity)
              .borderRadius(12)
              .enabled(!this.requestSubmitting && this.secretInputText.trim().length > 0)
              .onClick(() => {
                this.handleSecretInputAction(false);
              })
          }
          .width('100%')
        }
      }
      .width('100%')
      .padding(14)
      .backgroundColor(this.palette.surface)
      .borderRadius(24)
      .border({ width: 0.5, color: this.palette.border })
      .shadow(
        this.palette.isDark
          ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
          : {
              radius: 16,
              color: this.palette.shadowCard,
              offsetX: 0,
              offsetY: 4,
            }
      )
      .alignItems(HorizontalAlign.Start)
    }
  }

  // --- Unified Floating Bottom Composer Card & Floating ObserverBar ---

  @Builder
  renderComposerArea() {
    if (this.detail !== null) {
      if (this.isObserverOnly()) {
        // Floating ObserverBar with crisp vector 'eye' symbol
        Column() {
          Row({ space: 10 }) {
            HermeshSymbol({
              name: 'eye',
              sizeVp: 16,
              color: this.palette.inkSecondary,
            })
            Column({ space: 2 }) {
              Text(L('Observing only'))
                .fontSize(13)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette.ink)
              Text(L('This is %@’s session. You can’t send messages.', this.detail.shareInfo.sharedByName))
                .fontSize(11.5)
                .fontColor(this.palette.inkSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            if (this.detail.presence.length > 0) {
              this.renderPresenceCircles()
            }
          }
          .width('100%')
          .constraintSize({ maxWidth: 768 })
          .padding({ left: 16, right: 12, top: 10, bottom: 10 })
          .backgroundColor(this.palette.surface)
          .borderRadius(24)
          .border({ width: 0.5, color: this.palette.border })
          .systemMaterial(hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.REGULAR, false))
        }
        .width('100%')
        .margin({ left: 0, right: 0, top: 4, bottom: this.keyboardHeightVp > 0 ? 8 : Math.max(10, this.bottomInsetVp) })
        .padding({ left: 12, right: 12 })
        .alignItems(HorizontalAlign.Center)
      } else if (
        (this.detail.session !== null && this.detail.session.status === 'archived') ||
        this.inlinePromptFocused
      ) {
        Column()
          .width(0)
          .height(0)
      } else if (this.isCollaboratorOffline()) {
        Column() {
          Text(
            L(
              '%@’s %@ is offline. You can send messages once it’s back.',
              this.detail.shareInfo.sharedByName.length > 0
                ? this.detail.shareInfo.sharedByName
                : L('the owner'),
              this.detail.session?.machineName ?? ''
            )
          )
            .fontSize(13.5)
            .fontColor(this.palette.inkSecondary)
            .width('100%')
            .constraintSize({ maxWidth: 768 })
            .padding({ left: 16, right: 16, top: 12, bottom: 12 })
            .backgroundColor(this.palette.surface)
            .borderRadius(24)
            .border({ width: 0.5, color: this.palette.border })
            .shadow(
              this.palette.isDark
                ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
                : {
                    radius: 16,
                    color: this.palette.shadowCard,
                    offsetX: 0,
                    offsetY: 4,
                  }
            )
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 4, bottom: 8 })
        .alignItems(HorizontalAlign.Center)
      } else {
        // Outer wrapper on page bg; inside is ONE unified floating Column({ space: 6 }) card
        Column({ space: 4 }) {
          Column({ space: 6 }) {
            if (this.editingProposalTarget() !== null) {
              Row({ space: 8 }) {
                Text(L('Editing a message that waits'))
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.brandAccent)
                  .layoutWeight(1)
                Button({ type: ButtonType.Capsule, stateEffect: true }) {
                  Text(L('Cancel'))
                    .fontSize(12)
                    .fontColor(this.palette.inkSecondary)
                }
                .height(24)
                .padding({ left: 8, right: 8 })
                .buttonStyle(ButtonStyleMode.TEXTUAL)
                .backgroundColor(Color.Transparent)
                .onClick(() => {
                  this.cancelEditingProposalInComposer();
                })
              }
              .width('100%')
              .padding({ left: 8, right: 8, top: 4 })
            }
            if (this.sideInfo && !this.sideInfo.archived && sideCommand(this.composerText) !== null) {
              Text(L('Goes to the side chat')).fontSize(12).fontColor(this.palette.brandAccent)
            }
            // 1. DraftQuotesTray directly inside card top (zero nested grey box)
            if (this.draftQuotes.length > 0) {
              this.renderDraftQuotesTray()
            }

            // 2. AttachmentsStrip: 54x54 borderRadius(10) thumbs + 20x20 vector xmark; 32vp SessionFileIconView capsules; looped uploading placeholders
            if (this.draftAttachments.length > 0 || this.uploadingCount > 0) {
              Scroll() {
                Row({ space: 6 }) {
                  ForEach(
                    this.draftAttachments,
                    (att: AttachmentRefDto, idx: number) => {
                      if (
                        isRasterImagePathOrMime(att.name, att.mimeType) &&
                        this.attachmentThumbMap[att.blobSha256] !== undefined
                      ) {
                        Stack({ alignContent: Alignment.TopEnd }) {
                          Image(this.attachmentThumbMap[att.blobSha256])
                            .width(54)
                            .height(54)
                            .borderRadius(10)
                            .objectFit(ImageFit.Cover)
                            .border({ width: 0.5, color: this.palette.border })
                            .onClick(() => {
                              this.showImages(this.draftAttachments, att);
                            })

                          Button({ type: ButtonType.Circle, stateEffect: true }) {
                            HermeshSymbol({
                              name: 'xmark',
                              sizeVp: 10.5,
                              color: this.palette.fixedLight,
                              strokeWidth: 2.2,
                            })
                          }
                          .padding(0)
                          .width(20)
                          .height(20)
                          .margin(3)
                          .buttonStyle(ButtonStyleMode.NORMAL)
                          .backgroundColor('#99000000')
                          .accessibilityText(L('Remove'))
                          .onClick(() => {
                            this.removeDraftAttachmentAt(idx);
                          })
                        }
                        .width(54)
                        .height(54)
                      } else {
                        Row({ space: 6 }) {
                          SessionFileIconView({
                            name: att.name,
                            isDir: false,
                            sizeVp: 15,
                            isDark: this.palette.isDark,
                          })
                          Text(fileBaseNameOf(att.name))
                            .fontSize(12.5)
                            .fontColor(this.palette.ink)
                            .maxLines(1)
                            .constraintSize({ maxWidth: 150 })
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                            .onClick(() => {
                              this.pushAttachmentRoute(att);
                            })
                          Button({ type: ButtonType.Normal, stateEffect: true }) {
                            HermeshSymbol({
                              name: 'xmark.circle.fill',
                              sizeVp: 15,
                              color: this.palette.inkTertiary,
                            })
                          }
                          .borderRadius(0)
                          .buttonStyle(ButtonStyleMode.TEXTUAL)
                          .backgroundColor(Color.Transparent)
                          .padding(0)
                          .width(18)
                          .height(18)
                          .onClick(() => {
                            this.removeDraftAttachmentAt(idx);
                          })
                        }
                        .height(32)
                        .padding({ left: 10, right: 8 })
                        .backgroundColor(this.palette.surfaceElevated)
                        .borderRadius(16)
                      }
                    },
                    (att: AttachmentRefDto, idx: number) =>
                      `datt-${att.blobSha256}-${this.attachmentThumbMap[att.blobSha256] !== undefined}-${idx}`
                  )

                  ForEach(
                    this.uploadingPlaceholderIndices(),
                    (uIdx: number) => {
                      Row() {
                        LoadingProgress()
                          .width(18)
                          .height(18)
                          .color(this.palette.inkSecondary)
                      }
                      .width(54)
                      .height(54)
                      .justifyContent(FlexAlign.Center)
                      .backgroundColor(this.palette.surfaceElevated)
                      .borderRadius(10)
                    },
                    (uIdx: number) => `upl-${uIdx}-${this.uploadingCount}`
                  )
                }
                .padding({ left: 4, right: 4, top: 4 })
              }
              .scrollable(ScrollDirection.Horizontal)
              .scrollBar(BarState.Off)
              .width('100%')
            }

            // 3. Seamless Transparent Auto-Growing TextArea
            TextArea({
              text: this.composerText,
              placeholder: this.isSessionRunning()
                ? this.catalog !== null && !this.catalog.supportsLiveSteer
                  ? L('Say more; it goes to the next turn')
                  : L('Say more to steer this turn')
                : L('Keep going'),
              controller: this.composerAreaController,
            })
              .editMenuOptions(this.composerEditMenu())
              .width('100%')
              .constraintSize({ minHeight: 36, maxHeight: 168 })
              .fontFamily(this.isDirectShellDraft() ? 'monospace' : 'sans-serif')
              .fontSize(15)
              .placeholderFont({ size: 15 })
              .placeholderColor(this.palette.inkTertiary)
              .fontColor(this.palette.ink)
              .backgroundColor(Color.Transparent)
              .borderRadius(0)
              .padding({ left: 10, right: 10, top: 6, bottom: 4 })
              .onChange((v: string) => {
                this.composerText = v;
                this.persistDraftToStore();
              })

            // 4. Unified 36vp Bottom Toolbar Row
            Row({ space: 6 }) {
              // 36x36 circular 'plus' button (disabled in Demo Mode)
              Badge({
                value: '',
                position: BadgePosition.RightTop,
                style: {
                  badgeSize: this.runtimeMode === 'full_access' ? 8.5 : 0,
                  badgeColor: this.palette.indicatorOrange,
                },
              }) {
                Button({ type: ButtonType.Circle, stateEffect: true }) {
                  HermeshSymbol({
                    name: 'plus',
                    sizeVp: 17,
                    color: this.palette.ink,
                    strokeWidth: 1.9,
                  })
                }
                .padding(0)
                .width(36)
                .height(36)
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor(this.palette.surfaceElevated)
                .opacity(this.isDemoMode ? 0.42 : 1.0)
                .enabled(!this.isDemoMode)
                .accessibilityText(L('Add'))
                .onClick(() => {
                  if (!this.isDemoMode) {
                    this.attachSheetOpen = true;
                  }
                })
              }
              .width(36)
              .height(36)

              // 36vp Agent · Model · Effort capsule
              if (this.detail.session !== null) {
                Button({ type: ButtonType.Capsule, stateEffect: true }) {
                  Row({ space: 5 }) {
                    AgentLogoView({
                      agentId: this.agentRawId().length > 0 ? this.agentRawId() : this.agentDisplayName(),
                      sizeVp: 16,
                      isDark: this.palette.isDark,
                    })
                    Text(this.currentModelDisplayLabel())
                      .fontSize(12.5)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.palette.ink)
                      .constraintSize({ maxWidth: 118 })
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    if (this.currentEffortDisplayLabel().length > 0) {
                      Text(this.currentEffortDisplayLabel())
                        .fontSize(12)
                        .fontColor(this.palette.inkSecondary)
                        .maxLines(1)
                    }
                    HermeshSymbol({
                      name: 'chevron.down',
                      sizeVp: 10,
                      color: this.palette.inkTertiary,
                      strokeWidth: 2.0,
                    })
                  }
                }
                .height(36)
                .padding({ left: 10, right: 10 })
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor(this.palette.surfaceElevated)
                .onClick(() => {
                  this.pendingProviderSwitch = null;
                  this.modelSearchQuery = '';
                  this.modelSheetOpen = true;
                })
              }

              // 36vp Plan capsule (brandAccentSoft + brandAccent when active, surfaceElevated + inkSecondary inactive)
              if (!(this.detail.session?.isHer ?? false)) {
                Button({ type: ButtonType.Capsule, stateEffect: true }) {
                  Text(L('Plan'))
                    .fontSize(12.5)
                    .fontWeight(this.planMode ? FontWeight.Bold : FontWeight.Medium)
                    .fontColor(this.planMode ? this.palette.brandAccent : this.palette.inkSecondary)
                }
                .height(36)
                .padding({ left: 12, right: 12 })
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor(this.planMode ? this.palette.brandAccentSoft : this.palette.surfaceElevated)
                .accessibilitySelected(this.planMode)
                .onClick(() => {
                  this.planMode = !this.planMode;
                  this.persistDraftToStore();
                })
              }

              // Tappable 36vp Direct shell capsule ('terminal' icon + brandAccent on brandAccentSoft)
              if (this.isDirectShellDraft()) {
                Button({ type: ButtonType.Capsule, stateEffect: true }) {
                  Row({ space: 5 }) {
                    HermeshSymbol({
                      name: 'terminal',
                      sizeVp: 13,
                      color: this.palette.brandAccent,
                    })
                    Text(L('Direct shell'))
                      .fontSize(12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.palette.brandAccent)
                  }
                }
                .height(36)
                .padding({ left: 10, right: 10 })
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor(this.palette.brandAccentSoft)
                .onClick(() => {
                  this.composerText = this.composerText.replace(/^[ \t]*![ \t]?/, '');
                  this.persistDraftToStore();
                })
              }

              Blank()

              // 36x36 circular Stop ('stop.fill')
              if (this.isSessionRunning()) {
                Button({ type: ButtonType.Circle, stateEffect: true }) {
                  HermeshSymbol({
                    name: 'stop.fill',
                    sizeVp: 14,
                    color: this.palette.ink,
                  })
                }
                .padding(0)
                .width(36)
                .height(36)
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor(this.palette.surfaceElevated)
                .accessibilityText(L('Stop'))
                .onClick(() => {
                  this.handleInterruptCurrentSession();
                })
              }

              // 36vp Save/Submit capsule (collaborator) or 36x36 circular Send ('arrow.up')
              if (this.editingProposalTarget() !== null || this.isCollaborator()) {
                Button({ type: ButtonType.Capsule, stateEffect: true }) {
                  Text(this.editingProposalTarget() !== null ? L('Save') : L('Submit'))
                    .fontSize(13)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.canSendComposer() ? this.palette.fixedLight : this.palette.inkTertiary)
                }
                .height(36)
                .padding({ left: 14, right: 14 })
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor(this.canSendComposer() ? this.palette.brandAccent : this.palette.surfaceElevated)
                .id('session-send')
                .accessibilityText(this.editingProposalTarget() !== null ? L('Save') : L('Send'))
                .enabled(this.canSendComposer())
                .onClick(() => {
                  this.sendComposerMessage();
                })
              } else {
                Button({ type: ButtonType.Circle, stateEffect: true }) {
                  HermeshSymbol({
                    name: 'arrow.up',
                    sizeVp: 16,
                    color: this.canSendComposer() ? this.palette.fixedLight : this.palette.inkTertiary,
                    strokeWidth: 2.2,
                  })
                }
                .padding(0)
                .width(36)
                .height(36)
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor(this.canSendComposer() ? this.palette.brandAccent : this.palette.surfaceElevated)
                .enabled(this.canSendComposer())
                .accessibilityText(L('Send'))
                .bindContextMenu(this.renderSendAltMenu(), ResponseType.LongPress)
                .onClick(() => {
                  this.sendComposerMessage();
                })
              }
            }
            .width('100%')
          }
          .width('100%')
          .constraintSize({ maxWidth: 768 })
          .padding(6)
          .backgroundColor(this.palette.surface)
          .borderRadius(24)
          .border({ width: 0.5, color: this.palette.border })
          .systemMaterial(hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.REGULAR, true))

          if (this.isCollaborator()) {
            Text(
              this.editingProposalTarget() !== null
                ? L('Editing a message that waits')
                : L(
                    'Sent once %@ confirms',
                    this.detail.shareInfo.sharedByName.length > 0
                      ? this.detail.shareInfo.sharedByName
                      : L('the owner')
                  )
            )
              .fontSize(11.5)
              .fontColor(this.palette.inkSecondary)
              .padding({ top: 2 })
          }
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 4, bottom: this.keyboardHeightVp > 0 ? 8 : Math.max(10, this.bottomInsetVp) })
        .alignItems(HorizontalAlign.Center)
      }
    }
  }

  @Builder
  renderSendAltMenu() {
    Menu() {
      if (this.canAltSendComposer()) {
        if (this.sessionSupportsLiveSteer()) {
          MenuItem({ content: L('Queue for Next Turn') })
            .onClick(() => {
              this.sendComposerMessage('queue');
            })
        } else {
          MenuItem({ content: L('Interrupt & Send Now') })
            .onClick(() => {
              this.sendComposerMessage('steer');
            })
        }
      }
    }
  }

  @Builder
  renderDraftQuotesTray() {
    if (this.draftQuotes.length === 1 && !this.draftQuotes[0].mark) {
      // Single reply quote directly inside card top (no nested grey box)
      Row({ space: 8 }) {
        Column()
          .width(3)
          .borderRadius(1.5)
          .alignSelf(ItemAlign.Stretch)
          .backgroundColor(this.palette.brandAccent)

        Column({ space: 2 }) {
          Text(
            this.draftQuotes[0].side ? L('From the side chat') : this.draftQuotes[0].own
              ? L('Quoting your own message')
              : L('Replying to %@', this.agentDisplayName())
          )
            .fontSize(11.5)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.brandAccent)
          Text(`“${this.draftQuotes[0].text}”`)
            .fontSize(12.5)
            .fontColor(this.palette.inkSecondary)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        .onClick(() => {
          this.openEditQuoteNote(0);
        })

        Button({ type: ButtonType.Normal, stateEffect: true }) {
          HermeshSymbol({
            name: 'xmark.circle.fill',
            sizeVp: 18,
            color: this.palette.inkTertiary,
          })
        }
        .borderRadius(0)
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .backgroundColor(Color.Transparent)
        .padding(0)
        .width(26)
        .height(26)
        .onClick(() => {
          this.removeDraftQuoteAt(0);
        })
      }
      .width('100%')
      .padding({ left: 6, right: 4, top: 4, bottom: 2 })
    } else if (!this.quotesListExpanded) {
      // Folded marks bar with 3vp full-height amber bar + 2nd preview line + xmark.circle.fill
      Row({ space: 8 }) {
        Column()
          .width(3)
          .borderRadius(1.5)
          .alignSelf(ItemAlign.Stretch)
          .backgroundColor(this.palette.mark)

        Column({ space: 2 }) {
          Row({ space: 5 }) {
            Text(L('%lld Marked', this.draftQuotes.length))
              .fontSize(12)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.markText)
            HermeshSymbol({
              name: 'chevron.down',
              sizeVp: 10.5,
              color: this.palette.inkTertiary,
              strokeWidth: 2.0,
            })
          }
          Text(this.foldedMarksPreviewLine())
            .fontSize(12)
            .fontColor(this.palette.inkSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        .onClick(() => {
          this.quotesListExpanded = true;
        })

        Button({ type: ButtonType.Normal, stateEffect: true }) {
          HermeshSymbol({
            name: 'xmark.circle.fill',
            sizeVp: 18,
            color: this.palette.inkTertiary,
          })
        }
        .borderRadius(0)
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .backgroundColor(Color.Transparent)
        .padding(0)
        .width(26)
        .height(26)
        .onClick(() => {
          this.draftQuotes = [];
          this.quotesListExpanded = false;
          this.persistDraftToStore();
        })
      }
      .width('100%')
      .padding({ left: 6, right: 4, top: 4, bottom: 2 })
    } else {
      // Expanded marks list directly inside card top
      Column({ space: 6 }) {
        Row({ space: 5 }) {
          Text(L('%lld Marked', this.draftQuotes.length))
            .fontSize(12)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.markText)
          HermeshSymbol({
            name: 'chevron.up',
            sizeVp: 10.5,
            color: this.palette.inkTertiary,
            strokeWidth: 2.0,
          })
          Blank()
        }
        .width('100%')
        .onClick(() => {
          this.quotesListExpanded = false;
        })

        ForEach(
          this.draftQuotes,
          (q: MessageQuoteDto, idx: number) => {
            Row({ space: 8 }) {
              Column()
                .width(3)
                .borderRadius(1.5)
                .alignSelf(ItemAlign.Stretch)
                .backgroundColor(
                  q.mark ? this.palette.mark : this.palette.brandAccent
                )

              Column({ space: 2 }) {
                Text(`“${q.text}”`)
                  .fontSize(12)
                  .fontColor(this.palette.ink)
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                if (q.note.length > 0) {
                  Text(q.note)
                    .fontSize(11.5)
                    .fontColor(this.palette.inkSecondary)
                }
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
              .onClick(() => {
                this.openEditQuoteNote(idx);
              })

              Button({ type: ButtonType.Normal, stateEffect: true }) {
                HermeshSymbol({
                  name: 'xmark.circle.fill',
                  sizeVp: 18,
                  color: this.palette.inkTertiary,
                })
              }
              .borderRadius(0)
              .buttonStyle(ButtonStyleMode.TEXTUAL)
              .backgroundColor(Color.Transparent)
              .padding(0)
              .width(24)
              .height(24)
              .onClick(() => {
                this.removeDraftQuoteAt(idx);
              })
            }
            .width('100%')
            .padding({ top: 3, bottom: 3 })
          },
          (_q: MessageQuoteDto, idx: number) => `dq-${idx}`
        )
      }
      .width('100%')
      .padding({ left: 6, right: 4, top: 4, bottom: 2 })
    }
  }

  @Builder
  renderSheetCloseButton(action: () => void) {
    Button({ type: ButtonType.Circle, stateEffect: true }) {
      HermeshSymbol({
        name: 'xmark',
        sizeVp: 13,
        color: this.palette.inkSecondary,
        strokeWidth: 2.1,
      })
    }
    .padding(0)
    .width(30)
    .height(30)
    .buttonStyle(ButtonStyleMode.NORMAL)
    .backgroundColor(this.palette.fill2)
    .accessibilityText(L('Close'))
    .onClick(() => {
      action();
    })
  }

  // --- Modal Sub-Sheets ---

  private runningBackgroundTasks(): Array<BackgroundTaskDto> {
    if (this.detail === null) {
      return [];
    }
    return this.detail.backgroundTasks.filter((bt: BackgroundTaskDto) => bt.status === 'running');
  }

  private finishedBackgroundTasks(): Array<BackgroundTaskDto> {
    if (this.detail === null) {
      return [];
    }
    return this.detail.backgroundTasks.filter((bt: BackgroundTaskDto) => bt.status !== 'running');
  }

  private selectedBackgroundTask(): BackgroundTaskDto | null {
    if (this.detail === null || this.selectedBgTaskId.length === 0) {
      return null;
    }
    for (let i = 0; i < this.detail.backgroundTasks.length; i++) {
      if (this.detail.backgroundTasks[i].taskId === this.selectedBgTaskId) {
        return this.detail.backgroundTasks[i];
      }
    }
    return null;
  }

  @Builder
  renderBackgroundTaskCard(bt: BackgroundTaskDto) {
    Row({ space: 11 }) {
      Column() {
        HermeshSymbol({
          name:
            bt.kind === 'subagent'
              ? 'sparkles'
              : bt.kind === 'schedule'
                ? 'clock'
                : bt.kind === 'daemon'
                  ? 'waveform'
                  : 'terminal',
          sizeVp: 16,
          color: bt.status === 'running' ? this.palette.ink : this.palette.inkSecondary,
        })
      }
      .padding({ top: 1 })

      Column({ space: 5 }) {
        Text(bt.title || bt.command || bt.taskId)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette.ink)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        Row({ space: 8 }) {
          Text(
            bt.kind === 'subagent'
              ? L('Sub-agent')
              : bt.kind === 'schedule'
                ? L('Schedule')
                : bt.kind === 'daemon'
                  ? L('Service')
                  : 'Shell'
          )
            .fontSize(11.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.inkSecondary)

          Text(
            bt.status === 'running'
              ? L('Running')
              : bt.status === 'completed'
                ? L('Completed')
                : bt.status === 'failed'
                  ? L('Failed')
                  : L('Stopped')
          )
            .fontSize(11.5)
            .fontColor(
              bt.status === 'running'
                ? this.palette.success
                : bt.status === 'failed'
                  ? this.palette.danger
                  : this.palette.inkTertiary
            )

          if (bt.startedAtSec > 0) {
            Text(
              formatElapsedDurationSec(
                bt.status === 'running'
                  ? Math.max(0, this.liveNowSec - bt.startedAtSec)
                  : Math.max(0, (bt.completedAtSec > 0 ? bt.completedAtSec : this.liveNowSec) - bt.startedAtSec)
              )
            )
              .fontFamily('monospace')
              .fontSize(11)
              .fontColor(this.palette.inkTertiary)
          }
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      if (bt.status === 'running' && !this.isObserverOnly()) {
        Button(L('Stop'))
          .height(28)
          .fontSize(11.5)
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(this.palette.dangerSoft)
          .fontColor(this.palette.danger)
          .borderRadius(9)
          .onClick(() => {
            this.stopBgTask(bt.taskId);
          })
      } else {
        HermeshSymbol({
          name: 'chevron.right',
          sizeVp: 13,
          color: this.palette.inkTertiary,
          strokeWidth: 2.0,
        })
      }
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 12, bottom: 12 })
    .backgroundColor(this.palette.surface)
    .borderRadius(18)
    .border({ width: 0.5, color: this.palette.border })
    .alignItems(VerticalAlign.Center)
    .onClick(() => {
      this.selectedBgTaskId = bt.taskId;
    })
  }

  private backgroundListMinHeight(): number {
    const running = this.runningBackgroundTasks().length;
    const finished = this.finishedBackgroundTasks().length;
    const visible = (this.bgFoldRunning ? 0 : running) + (this.bgFoldCompleted ? 0 : finished);
    // Reserve one line per section and the minimum card height. Wrapped titles can grow further.
    return (running > 0 ? 20 : 0) + (finished > 0 ? 20 : 0) + visible * 60;
  }

  @Builder
  renderBackgroundTasksSheet() {
      Column({ space: 12 }) {
        if (this.selectedBackgroundTask() !== null) {
          // Dark #0A0B0F terminal output detail view for selected background task
          Row({ space: 8 }) {
            Button({ type: ButtonType.Circle, stateEffect: true }) {
              HermeshSymbol({
                name: 'chevron.left',
                sizeVp: 15,
                color: this.palette.ink,
                strokeWidth: 2.1,
              })
            }
            .padding(0)
            .width(30)
            .height(30)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.fill2)
            .accessibilityText(L('Back'))
            .onClick(() => {
              this.selectedBgTaskId = '';
            })

            Text(
              (this.selectedBackgroundTask()?.title ?? '').length > 0
                ? (this.selectedBackgroundTask()?.title ?? '')
                : (this.selectedBackgroundTask()?.command ?? '')
            )
              .fontSize(15.5)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.ink)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)

            if (this.selectedBackgroundTask()?.status === 'running' && !this.isObserverOnly()) {
              Button(L('Stop'))
                .height(28)
                .fontSize(11.5)
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor(this.palette.dangerSoft)
                .fontColor(this.palette.danger)
                .borderRadius(9)
                .onClick(() => {
                  this.handleStopSelectedBgTask();
                })
            }

            this.renderSheetCloseButton(() => {
              this.selectedBgTaskId = '';
              this.bgSheetOpen = false;
            })
          }
          .width('100%')

          if ((this.selectedBackgroundTask()?.command ?? '').length > 0) {
            Text(`$ ${this.selectedBackgroundTask()?.command ?? ''}`)
              .fontFamily('monospace')
              .fontSize(11.5)
              .fontColor('#A3A19A')
              .padding(11)
              .width('100%')
              .backgroundColor('#14151B')
              .borderRadius(12)
              .copyOption(CopyOptions.LocalDevice)
          }

          Scroll() {
            Column({ space: 6 }) {
              if ((this.selectedBackgroundTask()?.outputTail ?? '').trim().length > 0) {
                AnsiTerminalTextView({
                  rawText: this.selectedBackgroundTask()?.outputTail ?? '',
                  palette: this.palette,
                  forceDark: true,
                  fontSizeVp: 11.5,
                })
              } else {
                Text(L('No output yet'))
                  .fontFamily('monospace')
                  .fontSize(11.5)
                  .fontColor('#8E8C84')
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
          .align(Alignment.Top)
          .width('100%')
          .constraintSize({ minHeight: 160, maxHeight: 380 })
          .padding(12)
          .backgroundColor('#0A0B0F')
          .borderRadius(16)
        } else {
          // Grouped Running (N) / Completed (N) list with 2-tap Stop All confirmation
          Row({ space: 10 }) {
            Text(L('Background Tasks'))
              .fontSize(17)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.ink)
              .layoutWeight(1)

            if (this.detail !== null && this.detail.activeBackgroundCount > 1 && !this.isObserverOnly()) {
              if (this.confirmStopAllBg) {
                Row({ space: 6 }) {
                  Button({ type: ButtonType.Capsule, stateEffect: true }) {
                    Text(L('Cancel'))
                      .fontSize(12)
                      .fontColor(this.palette.inkSecondary)
                  }
                  .height(28)
                  .padding({ left: 8, right: 8 })
                  .buttonStyle(ButtonStyleMode.TEXTUAL)
                  .backgroundColor(Color.Transparent)
                  .onClick(() => {
                    this.confirmStopAllBg = false;
                  })
                  Button(L('Stop All'))
                    .height(28)
                    .fontSize(11.5)
                    .buttonStyle(ButtonStyleMode.EMPHASIZED)
                    .backgroundColor(this.palette.danger)
                    .fontColor($r('app.color.fixed_light_content'))
                    .borderRadius(9)
                    .onClick(() => {
                      this.confirmStopAllBg = false;
                      this.stopBgTask('');
                    })
                }
              } else {
                Button(L('Stop All'))
                  .height(30)
                  .fontSize(12)
                  .buttonStyle(ButtonStyleMode.NORMAL)
                  .backgroundColor(this.palette.dangerSoft)
                  .fontColor(this.palette.danger)
                  .borderRadius(15)
                  .onClick(() => {
                    this.confirmStopAllBg = true;
                  })
              }
            }

            this.renderSheetCloseButton(() => {
              this.confirmStopAllBg = false;
              this.bgSheetOpen = false;
            })
          }
          .width('100%')

          Scroll() {
            Column({ space: 12 }) {
              if (this.runningBackgroundTasks().length > 0) {
                Column({ space: 8 }) {
                  Row({ space: 6 }) {
                    Text(L('Running'))
                      .fontSize(12.5)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.palette.inkSecondary)
                    Text(`${this.runningBackgroundTasks().length}`)
                      .fontFamily('monospace')
                      .fontSize(12)
                      .fontColor(this.palette.inkTertiary)
                    HermeshSymbol({
                      name: 'chevron.down',
                      sizeVp: 11,
                      color: this.palette.inkTertiary,
                      strokeWidth: 2.0,
                    })
                    .rotate({ angle: this.bgFoldRunning ? -90 : 0 })
                    .animation({ duration: 180, curve: Curve.FastOutSlowIn })
                    Blank()
                  }
                  .width('100%')
                  .padding({ left: 4, right: 4 })
                  .onClick(() => {
                    this.bgFoldRunning = !this.bgFoldRunning;
                  })

                  if (!this.bgFoldRunning) {
                    ForEach(
                      this.runningBackgroundTasks(),
                      (bt: BackgroundTaskDto) => {
                        this.renderBackgroundTaskCard(bt)
                      },
                      (bt: BackgroundTaskDto) => `btr-${bt.taskId}-${bt.status}-${bt.outputTail?.length ?? 0}`
                    )
                  }
                }
                .width('100%')
              }

              if (this.finishedBackgroundTasks().length > 0) {
                Column({ space: 8 }) {
                  Row({ space: 6 }) {
                    Text(L('Completed'))
                      .fontSize(12.5)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.palette.inkSecondary)
                    Text(`${this.finishedBackgroundTasks().length}`)
                      .fontFamily('monospace')
                      .fontSize(12)
                      .fontColor(this.palette.inkTertiary)
                    HermeshSymbol({
                      name: 'chevron.down',
                      sizeVp: 11,
                      color: this.palette.inkTertiary,
                      strokeWidth: 2.0,
                    })
                    .rotate({ angle: this.bgFoldCompleted ? -90 : 0 })
                    .animation({ duration: 180, curve: Curve.FastOutSlowIn })
                    Blank()
                  }
                  .width('100%')
                  .padding({ left: 4, right: 4 })
                  .onClick(() => {
                    this.bgFoldCompleted = !this.bgFoldCompleted;
                  })

                  if (!this.bgFoldCompleted) {
                    ForEach(
                      this.finishedBackgroundTasks(),
                      (bt: BackgroundTaskDto) => {
                        this.renderBackgroundTaskCard(bt)
                      },
                      (bt: BackgroundTaskDto) => `btf-${bt.taskId}-${bt.status}-${bt.outputTail?.length ?? 0}`
                    )
                  }
                }
                .width('100%')
              }
            }
            .width('100%')
          }
          .align(Alignment.Top)
          .width('100%')
          .constraintSize({
            minHeight: Math.min(this.bgListMaxHeight, this.backgroundListMinHeight()),
            maxHeight: this.bgListMaxHeight,
          })
        }
      }
      .width('100%')
  }

  @Builder
  renderMarkNoteModal() {
      Column({ space: 12 }) {
        Row({ space: 8 }) {
          this.renderSheetCloseButton(() => {
            this.markModalOpen = false;
          })
          Blank()
          Text(L('Mark'))
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.ink)
          Blank()
          Button({ type: ButtonType.Capsule, stateEffect: true }) {
            Text(L('Done'))
              .fontSize(14.5)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.brandAccent)
          }
          .buttonStyle(ButtonStyleMode.TEXTUAL)
          .backgroundColor(Color.Transparent)
          .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .onClick(() => {
            this.saveMarkModal();
          })
        }
        .width('100%')

        if (this.markTargetQuote !== null) {
          Row({ space: 10 }) {
            Column()
              .width(3)
              .borderRadius(1.5)
              .alignSelf(ItemAlign.Stretch)
              .backgroundColor(this.palette.mark)

            Text(`“${this.markTargetQuote.text}”`)
              .fontSize(13)
              .lineHeight(19)
              .fontColor(this.palette.inkSecondary)
              .maxLines(4)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
          }
          .padding(11)
          .width('100%')
          .backgroundColor(this.palette.fill)
          .borderRadius(12)
        }

        TextInput({
          text: this.markNoteDraft,
          placeholder: L('Ask, or Say Something (Optional)'),
        })
          .width('100%')
          .height(44)
          .fontSize(14.5)
          .fontColor(this.palette.ink)
          .placeholderColor(this.palette.inkTertiary)
          .backgroundColor(this.palette.fill)
          .borderRadius(12)
          .border({ width: 0.5, color: this.palette.border })
          .onChange((v: string) => {
            this.markNoteDraft = v;
          })
          .onSubmit(() => {
            this.saveMarkModal();
          })
      }
      .width('100%')
  }

  @Builder
  renderRewindForkModal() {
      Column({ space: 12 }) {
        Row({ space: 8 }) {
          Text(L('Rewind to Here?'))
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.ink)
            .layoutWeight(1)

          this.renderSheetCloseButton(() => {
            if (!this.rewindBusy) {
              this.rewindModalOpen = false;
            }
          })
        }
        .width('100%')

        if (this.rewindableUserTurns().length > 1) {
          Scroll() {
            Row({ space: 6 }) {
              ForEach(
                this.rewindableUserTurns(),
                (turnStep: RichTranscriptStepDto) => {
                  Button({ type: ButtonType.Capsule, stateEffect: true }) {
                    Text(`#${turnStep.turn}`)
                      .fontSize(12)
                      .fontWeight(this.rewindTurnOrdinal === turnStep.turn ? FontWeight.Bold : FontWeight.Medium)
                      .fontColor(this.rewindTurnOrdinal === turnStep.turn ? this.palette.fixedLight : this.palette.ink)
                  }
                  .height(28)
                  .padding({ left: 10, right: 10 })
                  .buttonStyle(ButtonStyleMode.NORMAL)
                  .backgroundColor(
                    this.rewindTurnOrdinal === turnStep.turn
                      ? this.palette.brandAccent
                      : this.palette.surfaceElevated
                  )
                  .accessibilitySelected(this.rewindTurnOrdinal === turnStep.turn)
                  .onClick(() => {
                    this.selectRewindTurnStep(turnStep);
                  })
                },
                (turnStep: RichTranscriptStepDto) => `rwturn-${turnStep.id}-${turnStep.turn}`
              )
            }
          }
          .scrollable(ScrollDirection.Horizontal)
          .scrollBar(BarState.Off)
          .width('100%')
        }

        if (this.rewindPromptText.length > 0) {
          Text(`#${this.rewindTurnOrdinal} · ${this.rewindPromptText}`)
            .fontSize(13)
            .fontColor(this.palette.inkSecondary)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .padding(11)
            .width('100%')
            .backgroundColor(this.palette.fill)
            .borderRadius(12)
        }

        if (this.rewindCheckpointId.length > 0) {
          if (this.rewindDiffLoading) {
            Row({ space: 6 }) {
              LoadingProgress().width(13).height(13).color(this.palette.inkSecondary)
              Text(L('Checking file changes…'))
                .fontSize(12)
                .fontColor(this.palette.inkSecondary)
            }
            .width('100%')
          } else if (this.rewindDiffStat !== null) {
            Text(
              this.rewindDiffStat.filesChanged === 0
                ? L('No file changes since this message.')
                : `${this.rewindDiffStat.filesChanged === 1 ? L('1 file changed') : L('%lld files changed', this.rewindDiffStat.filesChanged)} (+${this.rewindDiffStat.insertions} −${this.rewindDiffStat.deletions})`
            )
              .fontSize(12)
              .fontColor(this.palette.inkSecondary)
              .width('100%')
          }

          if (this.rewindDiffStat === null || this.rewindDiffStat.filesChanged > 0) {
            Column({ space: 8 }) {
              this.renderRewindOptionRow(
                'conversation_and_code',
                L('Code and Conversation'),
                L('Restore workspace files to before this message and rewind later turns.')
              )
              this.renderRewindOptionRow(
                'conversation_only',
                L('Conversation Only'),
                L('Keep current workspace files untouched and rewind later turns.')
              )
              this.renderRewindOptionRow(
                'code_only',
                L('Code Only'),
                L('Restore workspace files to before this message while keeping the conversation.')
              )
            }
            .width('100%')
          }
        } else {
          // Non-Git folder explanation
          Row({ space: 10 }) {
            HermeshSymbol({
              name: 'info.circle',
              sizeVp: 16,
              color: this.palette.inkSecondary,
            })
            Text(
              L(
                'This folder has no Git checkpoints. Messages from here onward will be rewound and this prompt will return to the composer.'
              )
            )
              .fontSize(12.5)
              .lineHeight(18)
              .fontColor(this.palette.inkSecondary)
              .layoutWeight(1)
          }
          .padding(12)
          .width('100%')
          .backgroundColor(this.palette.fill)
          .borderRadius(12)
          .border({ width: 0.5, color: this.palette.borderSubtle })
        }

        if (
          this.isSessionRunning() ||
          (this.detail?.backgroundTasks ?? []).some((t: BackgroundTaskDto) => t.status === 'running') ||
          (this.composerText.trim().length > 0 && this.rewindMode !== 'code_only')
        ) {
          Column({ space: 4 }) {
            if (this.isSessionRunning()) {
              Text(L('Its turn in progress is interrupted first.'))
                .fontSize(12)
                .fontColor(this.palette.indicatorOrange)
            }
            if ((this.detail?.backgroundTasks ?? []).some((t: BackgroundTaskDto) => t.status === 'running')) {
              Text(L('Running background tasks will be stopped.'))
                .fontSize(12)
                .fontColor(this.palette.indicatorOrange)
            }
            if (this.composerText.trim().length > 0 && this.rewindMode !== 'code_only') {
              Text(L('Your unsent draft will be replaced.'))
                .fontSize(12)
                .fontColor(this.palette.inkSecondary)
            }
          }
          .width('100%')
          .padding(10)
          .backgroundColor(this.palette.warningSoft)
          .borderRadius(10)
          .alignItems(HorizontalAlign.Start)
        }

        Row({ space: 10 }) {
          Button(L('Fork from Here'))
            .layoutWeight(1)
            .height(42)
            .fontSize(13.5)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surfaceElevated)
            .fontColor(this.palette.ink)
            .borderRadius(12)
            .enabled(!this.rewindBusy)
            .onClick(() => {
              this.executeForkFromTurn(this.rewindTurnOrdinal, this.rewindPromptText, this.rewindAttachments);
            })

          Button(
            this.rewindCheckpointId.length > 0 && this.rewindMode === 'code_only'
              ? L('Restore Code')
              : L('Rewind')
          )
            .layoutWeight(1)
            .height(42)
            .fontSize(13.5)
            .fontWeight(FontWeight.Bold)
            .buttonStyle(ButtonStyleMode.EMPHASIZED)
            .backgroundColor(this.palette.brandAccent)
            .fontColor($r('app.color.fixed_light_content'))
            .borderRadius(12)
            .enabled(!this.rewindBusy)
            .onClick(() => {
              this.executeRewind();
            })
        }
        .width('100%')
      }
      .width('100%')
  }

  @Builder
  renderRewindOptionRow(modeId: string, title: string, subtitle: string) {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Row({ space: 10 }) {
        Column() {
          VectorChoiceIndicator({
            selected: this.rewindMode === modeId,
            multiSelect: false,
            accentHex: this.palette.brandAccent,
            borderHex: this.palette.inkTertiary,
          })
        }
        .padding({ top: 1 })

        Column({ space: 2 }) {
          Text(title)
            .fontSize(13.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.ink)
          Text(subtitle)
            .fontSize(11.5)
            .fontColor(this.palette.inkSecondary)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
    }
    .width('100%')
    .padding(11)
    .buttonStyle(ButtonStyleMode.NORMAL)
    .backgroundColor(this.rewindMode === modeId ? this.palette.brandAccentSoft : this.palette.fill)
    .borderRadius(12)
    .border({
      width: this.rewindMode === modeId ? 1.1 : 0.5,
      color: this.rewindMode === modeId ? this.palette.brandAccent : this.palette.border,
    })
    .accessibilitySelected(this.rewindMode === modeId)
    .onClick(() => {
      this.rewindMode = modeId;
    })
  }

  @Builder
  renderAttachAndModeModal() {
      Column({ space: 14 }) {
        Row() {
          Text(L('Add Photos or Files'))
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.ink)
            .layoutWeight(1)
          this.renderSheetCloseButton(() => {
            this.attachSheetOpen = false;
          })
        }
        .width('100%')

        // Two crisp borderRadius(16) surface tiles with 22vp brandAccent 'photo' & 'folder' vector icons
        if (!this.isDemoMode) {
          Row({ space: 10 }) {
            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Column({ space: 10 }) {
                HermeshSymbol({
                  name: 'photo',
                  sizeVp: 22,
                  color: this.palette.brandAccent,
                })
                Text(L('Photos'))
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.ink)
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
            .layoutWeight(1)
            .padding(14)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surface)
            .borderRadius(16)
            .border({ width: 0.5, color: this.palette.border })
            .onClick(() => {
              this.pickAndUploadAttachments(true);
            })

            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Column({ space: 10 }) {
                HermeshSymbol({
                  name: 'folder',
                  sizeVp: 22,
                  color: this.palette.brandAccent,
                })
                Text(L('Files'))
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.ink)
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
            .layoutWeight(1)
            .padding(14)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surface)
            .borderRadius(16)
            .border({ width: 0.5, color: this.palette.border })
            .onClick(() => {
              this.pickAndUploadAttachments(false);
            })
          }
          .width('100%')
        }

        if (this.detail?.shareInfo.isSharedWithMe) {
          Text(L('%@ chooses the permission mode. Your messages run in this session’s mode.', this.detail.shareInfo.sharedByName))
            .fontSize(13).fontColor(this.palette.inkSecondary)
        }
        // Inset-grouped Permission Mode card
        if (!(this.detail?.session?.isHer ?? false) && !(this.detail?.shareInfo.isSharedWithMe ?? false)) {
          Column({ space: 6 }) {
            Text(L('Permission mode'))
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.inkSecondary)
              .padding({ left: 6 })

            Column() {
              ForEach(
                RUNTIME_MODES,
                (spec: RuntimeModeSpec, idx: number) => {
                  Column() {
                    if (idx > 0) {
                      Divider()
                        .color(this.palette.borderSubtle)
                        .strokeWidth(0.5)
                        .margin({ left: 40 })
                    }
                    Button({ type: ButtonType.Normal, stateEffect: true }) {
                      Row({ space: 10 }) {
                        Stack({ alignContent: Alignment.Center }) {
                          if (this.runtimeMode === spec.id) {
                            HermeshSymbol({
                              name: 'checkmark',
                              sizeVp: 15,
                              color: this.palette.brandAccent,
                              strokeWidth: 2.2,
                            })
                          }
                        }
                        .width(18)
                        .height(18)

                        Column({ space: 2 }) {
                          Text(L(spec.labelKey))
                            .fontSize(14)
                            .fontWeight(FontWeight.Medium)
                            .fontColor(
                              spec.id === 'full_access' ? this.palette.indicatorOrange : this.palette.ink
                            )
                          Text(
                            isRuntimeModeWithinCeiling(spec.id, this.maxRuntimeMode)
                              ? L(spec.hintKey)
                              : L('Above the limit this machine or grant allows')
                          )
                            .fontSize(12)
                            .fontColor(this.palette.inkSecondary)
                        }
                        .layoutWeight(1)
                        .alignItems(HorizontalAlign.Start)
                      }
                      .width('100%')
                    }
                    .borderRadius(0)
                    .buttonStyle(ButtonStyleMode.TEXTUAL)
                    .backgroundColor(Color.Transparent)
                    .width('100%')
                    .padding({ left: 14, right: 14, top: 11, bottom: 11 })
                    .opacity(isRuntimeModeWithinCeiling(spec.id, this.maxRuntimeMode) ? 1.0 : this.palette.disabledOpacity)
                    .enabled(isRuntimeModeWithinCeiling(spec.id, this.maxRuntimeMode))
                    .accessibilitySelected(this.runtimeMode === spec.id)
                    .onClick(() => {
                      if (isRuntimeModeWithinCeiling(spec.id, this.maxRuntimeMode)) {
                        this.applyRuntimeMode(spec.id);
                      }
                    })
                  }
                },
                (spec: RuntimeModeSpec, idx: number) =>
                  `rm-${spec.id}-${this.runtimeMode}-${this.maxRuntimeMode}-${idx}`
              )
            }
            .width('100%')
            .backgroundColor(this.palette.surface)
            .borderRadius(16)
            .clip(true)
            .border({ width: 0.5, color: this.palette.border })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
      }
      .width('100%')
  }

  private filteredCatalogProviders(): Array<ComposerProviderDto> {
    if (this.catalog === null) {
      return [];
    }
    const q = this.modelSearchQuery.trim().toLowerCase();
    if (q.length === 0) {
      return this.catalog.providers;
    }
    const out: Array<ComposerProviderDto> = [];
    for (let p = 0; p < this.catalog.providers.length; p++) {
      const prov = this.catalog.providers[p];
      const matchedModels = prov.models.filter(
        (m: ComposerModelDto) =>
          m.name.toLowerCase().includes(q) ||
          m.shortName.toLowerCase().includes(q) ||
          m.slug.toLowerCase().includes(q) ||
          prov.displayName.toLowerCase().includes(q)
      );
      if (matchedModels.length > 0) {
        const copy: ComposerProviderDto = {
          instanceId: prov.instanceId,
          displayName: prov.displayName,
          driver: prov.driver,
          enabled: prov.enabled,
          installed: prov.installed,
          authenticated: prov.authenticated,
          unusableReason: prov.unusableReason,
          version: prov.version,
          supportsImages: prov.supportsImages,
          supportsFiles: prov.supportsFiles,
          supportsLiveSteer: prov.supportsLiveSteer,
          supportedRuntimeModes: prov.supportedRuntimeModes,
          defaultModelSlug: prov.defaultModelSlug,
          models: matchedModels,
        };
        out.push(copy);
      }
    }
    return out;
  }

  @Builder
  renderSessionGitPopoverModal() {
    // Single-layer state-tinted popover card hosted by native bindPopup (iOS #271 SessionGitPopoverCard parity)
    if (this.detail !== null && this.detail.session !== null) {
      Stack() {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor(this.gitPopoverTintOverlayHex(this.detail.session))

        Column({ space: 8 }) {
          // 1. Header Row: Status Headline + Subtle Utility Icon Buttons (Copy Branch / Secondary Open GitHub)
          Row({ space: 6 }) {
            SharedGitDeliveryGlyphView({
              state: this.gitDeliveryGlyphState(this.detail.session),
              sizeVp: 15,
              color: this.gitToneHex(this.detail.session),
              isDark: this.palette.isDark,
            })

            Text(this.gitDeliveryHeadline(this.detail.session))
              .fontSize(13.5)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.gitToneHex(this.detail.session))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)

            if (this.detail.session.branch.length > 0) {
              Button({ type: ButtonType.Circle, stateEffect: true }) {
                HermeshSymbol({
                  name: 'doc.on.doc',
                  sizeVp: 14,
                  color: this.palette.inkSecondary,
                })
              }
              .buttonStyle(ButtonStyleMode.TEXTUAL)
              .backgroundColor(Color.Transparent)
              .padding(0)
              .width(28)
              .height(28)
              .accessibilityText(L('Copy Branch Name'))
              .onClick(() => {
                this.copyCurrentGitBranch();
              })
            }

            if (
              this.gitGithubUrl(this.detail.session).length > 0 &&
              !this.isObserverOnly() &&
              this.isSessionMachineOnline(this.detail.session) &&
              this.detail.session.status !== 'archived' &&
              this.availableGitQuickActions(this.detail.session).length > 0
            ) {
              Button({ type: ButtonType.Circle, stateEffect: true }) {
                HermeshSymbol({
                  name: 'arrow.up.right',
                  sizeVp: 14,
                  color: this.palette.inkSecondary,
                  strokeWidth: 2.0,
                })
              }
              .buttonStyle(ButtonStyleMode.TEXTUAL)
              .backgroundColor(Color.Transparent)
              .padding(0)
              .width(28)
              .height(28)
              .accessibilityText(this.currentGitGithubLabel())
              .onClick(() => {
                this.openCurrentGitPrUrl();
              })
            }
          }
          .width('100%')

          // 2. Tracked Pull Requests List (when multiple PRs exist, or a single PR beside dirty/unpushed work)
          if (
            this.detail.session.pullRequests.length > 0 &&
            (
              this.detail.session.pullRequests.length > 1 ||
              this.sessionHasChanges(this.detail.session) ||
              this.detail.session.gitState === 'unpushed'
            )
          ) {
            Scroll() {
              Column({ space: 4 }) {
                ForEach(this.detail.session.pullRequests, (pr: SessionPullRequestDto) => {
                  Button({ type: ButtonType.Normal, stateEffect: true }) {
                    Row({ space: 6 }) {
                      SharedGitDeliveryGlyphView({
                        state: pr.state === 'merged' ? 'merged' : 'pr_open',
                        sizeVp: 13.5,
                        color: this.gitPrStateColor(pr.state),
                        isDark: this.palette.isDark,
                      })
                      Text(this.currentGitPrStateLabel(pr))
                        .fontSize(13)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.gitPrStateColor(pr.state))
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .layoutWeight(1)
                      if (/^https?:\/\//i.test(pr.url)) {
                        HermeshSymbol({
                          name: 'arrow.up.right',
                          sizeVp: 11,
                          color: this.gitPrStateColor(pr.state),
                          strokeWidth: 2.0,
                        })
                      }
                    }
                    .width('100%')
                  }
                  .width('100%')
                  .padding({ top: 5, bottom: 5 })
                  .borderRadius(8)
                  .buttonStyle(ButtonStyleMode.TEXTUAL)
                  .backgroundColor(Color.Transparent)
                  .onClick(() => {
                    if (/^https?:\/\//i.test(pr.url)) {
                      this.gitPopoverOpen = false;
                      AppStore.instance.openExternalUrl(pr.url);
                    }
                  })
                }, (pr: SessionPullRequestDto) => `${pr.url}#${pr.number}-${pr.state}`)
              }
              .width('100%')
            }
            .constraintSize({ maxHeight: 140 })
            .width('100%')
          }

          // 3. Embedded Branch -> Base Row (single-layer, no nested card box)
          if (this.detail.session.branch.length > 0) {
            Row({ space: 6 }) {
              SharedGitDeliveryGlyphView({
                state: 'branch',
                sizeVp: 13.5,
                color: this.palette.inkSecondary,
                isDark: this.palette.isDark,
              })
              Text(this.detail.session.branch)
                .fontFamily('monospace')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.ink)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .flexShrink(1)

              if (
                this.resolvedBaseBranch(this.detail.session).length > 0 &&
                this.resolvedBaseBranch(this.detail.session) !== this.detail.session.branch
              ) {
                HermeshSymbol({
                  name: 'arrow.right',
                  sizeVp: 10.5,
                  color: this.palette.inkTertiary,
                  strokeWidth: 2.0,
                })
                Text(this.resolvedBaseBranch(this.detail.session))
                  .fontFamily('monospace')
                  .fontSize(12.5)
                  .fontColor(this.palette.inkSecondary)
                  .maxLines(1)
              }

              Blank()
            }
            .width('100%')
            .padding({ top: 2, bottom: 2 })
          }

          if (this.detail.session.headCommit.length > 0) {
            Row({ space: 6 }) {
              HermeshSymbol({
                name: 'checkmark.circle',
                sizeVp: 13.5,
                color: this.palette.inkSecondary,
              })
              Text(
                this.detail.session.headSubject.length > 0
                  ? this.detail.session.headSubject
                  : this.detail.session.headCommit.slice(0, 8)
              )
                .fontSize(12.5)
                .fontColor(this.palette.inkSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)
              Text(this.detail.session.headCommit.slice(0, 8))
                .fontFamily('monospace')
                .fontSize(11.5)
                .fontColor(this.palette.inkTertiary)
            }
            .width('100%')
            .padding({ top: 2, bottom: 2 })
          }

          if (this.detail.session.gitMembers.length > 0) {
            Divider()
              .color(this.palette.borderSubtle)
              .strokeWidth(0.5)
            Column({ space: 6 }) {
              ForEach(
                this.detail.session.gitMembers,
                (gm: SessionGitMemberDto) => {
                  Button({ type: ButtonType.Normal, stateEffect: true }) {
                    Row({ space: 6 }) {
                      Text(gm.projectId)
                        .fontSize(12.5)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.palette.ink)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .layoutWeight(1)
                      Text(
                        gm.pullRequests.length > 0
                          ? `PR #${gm.pullRequests[0].number}${gm.pullRequests.length > 1 ? ` +${gm.pullRequests.length - 1}` : ''}`
                          : gm.state === 'dirty' || gm.dirtyFiles > 0
                            ? (gm.dirtyFiles === 1 ? L('1 uncommitted file') : L('%lld uncommitted files', Math.max(1, gm.dirtyFiles)))
                            : gm.state === 'unpushed' || gm.commitsAhead > 0
                              ? (Math.max(1, gm.commitsAhead) === 1 ? L('1 local commit unpushed') : L('%lld local commits unpushed', Math.max(1, gm.commitsAhead)))
                              : gm.state === 'pushed'
                                ? L('Committed & pushed')
                                : gm.state === 'merged'
                                  ? L('Merged')
                                  : L('No code changes')
                      )
                        .fontSize(11.5)
                        .fontColor(
                          gm.state === 'dirty' || gm.state === 'unpushed' || gm.dirtyFiles > 0 || gm.commitsAhead > 0
                            ? this.palette.gitDirty
                            : gm.state === 'merged' || gm.pullRequests[0]?.state === 'merged'
                              ? this.palette.gitMergedBadge
                              : gm.state === 'pushed' || gm.pullRequests.length > 0
                                ? this.palette.gitAdd
                                : this.palette.inkSecondary
                        )
                      if (gm.pullRequests.length > 0 && /^https?:\/\//i.test(gm.pullRequests[0].url)) {
                        HermeshSymbol({
                          name: 'arrow.up.right',
                          sizeVp: 11,
                          color: this.palette.inkSecondary,
                          strokeWidth: 2.0,
                        })
                      }
                    }
                    .width('100%')
                  }
                  .width('100%')
                  .padding({ top: 3, bottom: 3 })
                  .borderRadius(6)
                  .buttonStyle(ButtonStyleMode.TEXTUAL)
                  .backgroundColor(Color.Transparent)
                  .onClick(() => {
                    if (gm.pullRequests.length > 0 && /^https?:\/\//i.test(gm.pullRequests[0].url)) {
                      this.gitPopoverOpen = false;
                      AppStore.instance.openExternalUrl(gm.pullRequests[0].url);
                    }
                  })
                },
                (gm: SessionGitMemberDto) => `gm-${gm.projectId}-${gm.state}-${gm.dirtyFiles}-${gm.commitsAhead}`
              )
            }
            .width('100%')
          }

          if (this.sessionHasChanges(this.detail.session)) {
            Divider()
              .color(this.palette.borderSubtle)
              .strokeWidth(0.5)
            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Row({ space: 8 }) {
                HermeshSymbol({
                  name: 'plusminus',
                  sizeVp: 13.5,
                  color: this.palette.inkSecondary,
                })
                Text(L('Changes'))
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.ink)
                  .layoutWeight(1)
                if (this.detail.session.insertions > 0 || this.detail.session.deletions === 0) {
                  Text(`+${this.detail.session.insertions}`)
                    .fontFamily('monospace')
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.palette.gitAdd)
                }
                if (this.detail.session.deletions > 0) {
                  Text(`−${this.detail.session.deletions}`)
                    .fontFamily('monospace')
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.palette.gitDel)
                }
                HermeshSymbol({
                  name: 'chevron.right',
                  sizeVp: 11.5,
                  color: this.palette.inkTertiary,
                  strokeWidth: 2.0,
                })
              }
              .width('100%')
            }
            .width('100%')
            .padding({ top: 4, bottom: 4 })
            .borderRadius(8)
            .buttonStyle(ButtonStyleMode.TEXTUAL)
            .backgroundColor(Color.Transparent)
            .onClick(() => {
              this.openSessionChangesSheet(0);
            })
          }

          // 4. State-Tinted Primary Delivery Split CTA OR Promoted Open-on-GitHub CTA
          if (
            !this.isObserverOnly() &&
            this.isSessionMachineOnline(this.detail.session) &&
            this.detail.session.status !== 'archived' &&
            this.availableGitQuickActions(this.detail.session).length > 0
          ) {
            Row({ space: 0 }) {
              Button({ type: ButtonType.Normal, stateEffect: true }) {
                Row({ space: 7 }) {
                  SharedGitDeliveryGlyphView({
                    state:
                      this.primaryGitQuickAction(this.detail.session).id === 'commitPush' ||
                      this.primaryGitQuickAction(this.detail.session).id === 'push' ||
                      this.primaryGitQuickAction(this.detail.session).id === 'pushPr' ||
                      this.primaryGitQuickAction(this.detail.session).id === 'pushDraft'
                        ? 'unpushed'
                        : this.primaryGitQuickAction(this.detail.session).id === 'commitOnly'
                          ? 'dirty'
                          : 'pr_open',
                    sizeVp: 15,
                    color: this.gitToneHex(this.detail.session),
                    isDark: this.palette.isDark,
                  })
                  Text(L(this.primaryGitQuickAction(this.detail.session).titleKey))
                    .fontSize(13.5)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.palette.ink)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .justifyContent(FlexAlign.Center)
              }
              .layoutWeight(1)
              .height(40)
              .borderRadius(0)
              .buttonStyle(ButtonStyleMode.TEXTUAL)
              .backgroundColor(Color.Transparent)
              .padding({ left: 12, right: 10 })
              .onClick(() => {
                this.triggerPrimaryGitDeliveryAction();
              })

              if (this.availableGitQuickActions(this.detail.session).length > 1 || this.gitCompareUrlFor(this.detail.session).length > 0) {
                Divider()
                  .vertical(true)
                  .strokeWidth(0.5)
                  .height(40)
                  .color(this.gitPrimaryActionBorderHex(this.detail.session))

                Button({ type: ButtonType.Normal, stateEffect: true }) {
                  HermeshSymbol({
                    name: this.gitActionsExpanded ? 'chevron.up' : 'chevron.down',
                    sizeVp: 13,
                    color: this.palette.inkSecondary,
                    strokeWidth: 2.0,
                  })
                }
                .borderRadius(0)
                .buttonStyle(ButtonStyleMode.TEXTUAL)
                .backgroundColor(Color.Transparent)
                .padding(0)
                .width(42)
                .height(40)
                .onClick(() => {
                  this.gitActionsExpanded = !this.gitActionsExpanded;
                })
              }
            }
            .width('100%')
            .height(40)
            .margin({ top: 2 })
            .backgroundColor(this.gitPrimaryActionBgHex(this.detail.session))
            .borderRadius(12)
            .clip(true)
            .border({ width: 0.5, color: this.gitPrimaryActionBorderHex(this.detail.session) })

            if (this.gitActionsExpanded && (this.availableGitQuickActions(this.detail.session).length > 1 || this.gitCompareUrlFor(this.detail.session).length > 0)) {
              Column() {
                ForEach(
                  this.availableGitQuickActions(this.detail.session),
                  (act: GitQuickActionSpec, aIdx: number) => {
                    Column() {
                      if (aIdx > 0) {
                        Divider()
                          .color(this.palette.borderSubtle)
                          .strokeWidth(0.5)
                      }
                      Button({ type: ButtonType.Normal, stateEffect: true }) {
                        Row({ space: 8 }) {
                          SharedGitDeliveryGlyphView({
                            state:
                              act.id === 'commitPushPr' ||
                              act.id === 'commitPushDraft' ||
                              act.id === 'createPr' ||
                              act.id === 'createDraft'
                                ? 'pr_open'
                                : 'unpushed',
                            sizeVp: 14,
                            color: this.palette.inkSecondary,
                            isDark: this.palette.isDark,
                          })
                          Text(
                            (act.id === this.currentPreferredGitQuickActionId() ? '✓ ' : '') +
                              L(act.titleKey)
                          )
                            .fontSize(13)
                            .fontWeight(FontWeight.Medium)
                            .fontColor(this.palette.ink)
                            .layoutWeight(1)
                        }
                        .width('100%')
                      }
                      .borderRadius(0)
                      .buttonStyle(ButtonStyleMode.TEXTUAL)
                      .backgroundColor(Color.Transparent)
                      .width('100%')
                      .padding({ left: 10, right: 10, top: 9, bottom: 9 })
                      .onClick(() => {
                        this.gitActionsExpanded = false;
                        this.rememberCurrentGitQuickAction(act.id);
                        this.sendQuickPrompt(L(act.askKey));
                      })
                    }
                  },
                  (act: GitQuickActionSpec) => `gqa-${act.id}`
                )
                if (this.gitCompareUrlFor(this.detail.session).length > 0) {
                  Divider()
                    .color(this.palette.borderSubtle)
                    .strokeWidth(0.5)
                  Button({ type: ButtonType.Normal, stateEffect: true }) {
                    Row({ space: 8 }) {
                      HermeshSymbol({
                        name: 'arrow.up.right',
                        sizeVp: 13.5,
                        color: this.palette.inkSecondary,
                        strokeWidth: 2.0,
                      })
                      Text(L('Create Pull Request on GitHub'))
                        .fontSize(13)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.palette.ink)
                        .layoutWeight(1)
                    }
                    .width('100%')
                  }
                  .borderRadius(0)
                  .buttonStyle(ButtonStyleMode.TEXTUAL)
                  .backgroundColor(Color.Transparent)
                  .width('100%')
                  .padding({ left: 10, right: 10, top: 9, bottom: 9 })
                  .onClick(() => {
                    const url = this.currentGitCompareUrl();
                    this.gitActionsExpanded = false;
                    this.gitPopoverOpen = false;
                    if (url.length > 0) AppStore.instance.openExternalUrl(url);
                  })
                }
              }
              .width('100%')
            }
          } else if (this.gitGithubUrl(this.detail.session).length > 0) {
            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Row({ space: 6 }) {
                Text(this.gitGithubLabel(this.detail.session))
                  .fontSize(13.5)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.palette.ink)
                  .maxLines(1)
                HermeshSymbol({
                  name: 'arrow.up.right',
                  sizeVp: 12.5,
                  color: this.gitToneHex(this.detail.session),
                  strokeWidth: 2.0,
                })
              }
              .justifyContent(FlexAlign.Center)
            }
            .width('100%')
            .height(40)
            .margin({ top: 2 })
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.gitPrimaryActionBgHex(this.detail.session))
            .borderRadius(12)
            .border({ width: 0.5, color: this.gitPrimaryActionBorderHex(this.detail.session) })
            .onClick(() => {
              this.openCurrentGitPrUrl();
            })
          }
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 12, bottom: 12 })
      }
      .id('session-git-popover')
      .width(308)
      .constraintSize({ maxWidth: 320 })
      .backgroundColor(this.gitPopoverCardBgHex(this.detail.session))
      .borderRadius(18)
      .border({ width: 0.5, color: this.palette.border })
      .clip(true)
    }
  }

  @Builder
  renderModelPickerModal() {
      Column({ space: 12 }) {
        Row({ space: 8 }) {
          if (this.detail !== null && this.detail.session !== null) {
            EnvironmentBadgeView({
              platform: this.currentMachinePlatform(),
              machineName: this.detail.session.machineName,
              online: this.isSessionMachineOnline(this.detail.session),
              sizeVp: 22,
              tiled: false,
              showDot: false,
              isDark: this.palette.isDark,
            })
          }
          Text(L('Model'))
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.ink)
            .layoutWeight(1)
          this.renderSheetCloseButton(() => {
            this.pendingProviderSwitch = null;
            this.modelSheetOpen = false;
          })
        }
        .width('100%')

        if (this.pendingProviderSwitch !== null) {
          Column({ space: 12 }) {
            Row({ space: 6 }) {
              Text(this.pendingProviderSwitch.fromName)
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette.ink)
              HermeshSymbol({
                name: 'arrow.right',
                sizeVp: 13,
                color: this.palette.inkSecondary,
                strokeWidth: 2.0,
              })
              Text(this.pendingProviderSwitch.toName)
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette.ink)
            }
            Text(this.runningBackgroundTasks().length > 0
              ? L('Workspace file changes are kept. On your next message, running background tasks in %@ will stop and earlier conversation will be summarized for %@.',
                this.pendingProviderSwitch.fromName, this.pendingProviderSwitch.toName)
              : L('Workspace file changes are kept. On your next message, earlier conversation with %@ will be summarized for %@ without full raw tool outputs.',
                this.pendingProviderSwitch.fromName, this.pendingProviderSwitch.toName))
              .fontSize(14).fontColor(this.palette.inkSecondary)
            Row({ space: 10 }) {
              Button(L('Cancel'))
                .layoutWeight(1)
                .height(40)
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor(this.palette.surfaceElevated)
                .fontColor(this.palette.ink)
                .borderRadius(12)
                .onClick(() => {
                  this.pendingProviderSwitch = null;
                })
              Button(L('Continue'))
                .layoutWeight(1)
                .height(40)
                .fontWeight(FontWeight.Bold)
                .buttonStyle(ButtonStyleMode.EMPHASIZED)
                .backgroundColor(this.palette.brandAccent)
                .fontColor($r('app.color.fixed_light_content'))
                .borderRadius(12)
                .onClick(() => {
                  this.confirmPendingProviderSwitch();
                })
            }
            .width('100%')
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.palette.surface)
          .borderRadius(16)
          .border({ width: 0.5, color: this.palette.border })
          .alignItems(HorizontalAlign.Start)
        } else {
          if (this.detail?.session !== null && !this.isSessionMachineOnline(this.detail!.session!)) {
            Row({ space: 8 }) {
              HermeshSymbol({
                name: 'wifi.slash',
                sizeVp: 14,
                color: this.palette.inkSecondary,
              })
              Text(L('%@ is offline: these are the models last read there', this.detail!.session!.machineName))
                .fontSize(12.5)
                .fontColor(this.palette.inkSecondary)
                .layoutWeight(1)
            }
            .width('100%')
            .padding({ left: 10, right: 10, top: 8, bottom: 8 })
            .backgroundColor(this.palette.fill)
            .borderRadius(10)
          }

          // Native Search Bar
          Search({ value: this.modelSearchQuery, placeholder: L('Search') })
            .width('100%')
            .height(36)
            .margin(0)
            .textFont({ size: 13.5 })
            .placeholderFont({ size: 13.5 })
            .fontColor(this.palette.ink)
            .placeholderColor(this.palette.inkTertiary)
            .backgroundColor(this.palette.surface)
            .borderRadius(12)
            .border({ width: 0.5, color: this.palette.border })
            .onChange((v: string) => {
              this.modelSearchQuery = v;
            })

          // Concentric Segmented Reasoning Effort Track
          if (this.currentReasoningChoices().length > 0) {
            Column({ space: 8 }) {
              Row({ space: 6 }) {
                HermeshSymbol({
                  name: 'gauge',
                  sizeVp: 14,
                  color: this.palette.inkSecondary,
                })
                Text(L('Reasoning Effort'))
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.inkSecondary)
              }
              .padding({ left: 4 })

              HermeshSegmentControl({
                labels: this.currentReasoningChoices().map((ch: ComposerReasoningChoiceDto) =>
                  effortDisplayTitle(ch.id, ch.label)
                ),
                selectedIndex: Math.max(
                  0,
                  this.currentReasoningChoices().findIndex((ch: ComposerReasoningChoiceDto) => ch.id === this.selectedEffort)
                ),
                palette: this.palette,
                compact: true,
                onSelect: (idx: number) => {
                  const choices = this.currentReasoningChoices();
                  if (idx >= 0 && idx < choices.length) {
                    this.commitModelAndEffortSelection(
                      this.selectedProviderId,
                      this.selectedModelSlug,
                      choices[idx].id,
                      false
                    );
                  }
                },
              })
                .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          Scroll() {
            Column({ space: 12 }) {
              ForEach(
                this.filteredCatalogProviders(),
                (prov: ComposerProviderDto) => {
                  Column({ space: 6 }) {
                    Row({ space: 6 }) {
                      AgentLogoView({
                        agentId: prov.driver.length > 0 ? prov.driver : prov.instanceId,
                        sizeVp: 16,
                        isDark: this.palette.isDark,
                      })
                      Text(
                        !prov.authenticated
                          ? `${prov.displayName.length > 0 ? prov.displayName : codingAgentTitle(prov.instanceId)} · ${L('Signed out')}`
                          : (prov.displayName.length > 0 ? prov.displayName : codingAgentTitle(prov.instanceId))
                      )
                        .fontSize(12)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(this.palette.inkSecondary)
                    }
                    .width('100%')
                    .padding({ left: 4 })

                    Column() {
                      ForEach(
                        prov.models,
                        (mod: ComposerModelDto, mIdx: number) => {
                          Column() {
                            if (mIdx > 0) {
                              Divider()
                                .color(this.palette.borderSubtle)
                                .strokeWidth(0.5)
                                .margin({ left: 38 })
                            }
                            Button({ type: ButtonType.Normal, stateEffect: true }) {
                              Row({ space: 10 }) {
                                Stack({ alignContent: Alignment.Center }) {
                                  if (
                                    this.selectedProviderId === prov.instanceId &&
                                    this.selectedModelSlug === mod.slug
                                  ) {
                                    HermeshSymbol({
                                      name: 'checkmark',
                                      sizeVp: 14.5,
                                      color: this.palette.brandAccent,
                                      strokeWidth: 2.2,
                                    })
                                  }
                                }
                                .width(18)
                                .height(18)

                                Column({ space: 2 }) {
                                  Text(mod.name.length > 0 ? mod.name : mod.slug)
                                    .fontSize(14)
                                    .fontWeight(FontWeight.Medium)
                                    .fontColor(this.palette.ink)
                                  if (mod.badge.length > 0) {
                                    Text(mod.badge)
                                      .fontSize(11)
                                      .fontColor(this.palette.brandAccent)
                                      .maxLines(1)
                                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                                  }
                                }
                                .layoutWeight(1)
                                .alignItems(HorizontalAlign.Start)
                              }
                              .width('100%')
                            }
                            .borderRadius(0)
                            .buttonStyle(ButtonStyleMode.TEXTUAL)
                            .backgroundColor(Color.Transparent)
                            .width('100%')
                            .padding({ left: 12, right: 12, top: 10, bottom: 10 })
                            .accessibilitySelected(
                              this.selectedProviderId === prov.instanceId &&
                              this.selectedModelSlug === mod.slug
                            )
                            .onClick(() => {
                              this.pickModelFromSheet(prov, mod);
                            })
                          }
                        },
                        (mod: ComposerModelDto) => `pm-${prov.instanceId}-${mod.slug}-${this.selectedModelSlug}`
                      )
                    }
                    .width('100%')
                    .backgroundColor(this.palette.surface)
                    .borderRadius(16)
                    .clip(true)
                    .border({ width: 0.5, color: this.palette.border })
                  }
                  .width('100%')
                },
                (prov: ComposerProviderDto) => `prov-${prov.instanceId}-${prov.models.length}`
              )
            }
            .width('100%')
          }
          .align(Alignment.Top)
          .width('100%')
          .constraintSize({ maxHeight: 360 })
        }
      }
      .width('100%')
  }

  @Builder
  renderRenameSessionModal() {
      Column({ space: 12 }) {
        Row({ space: 8 }) {
          this.renderSheetCloseButton(() => {
            if (!this.actionModalBusy) {
              this.renameModalOpen = false;
            }
          })
          Blank()
          Text(L('Rename Session'))
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.ink)
          Blank()
          Button({ type: ButtonType.Capsule, stateEffect: true }) {
            Text(L('Save'))
              .fontSize(14.5)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.renameDraft.trim().length > 0 ? this.palette.brandAccent : this.palette.inkTertiary)
          }
          .buttonStyle(ButtonStyleMode.TEXTUAL)
          .backgroundColor(Color.Transparent)
          .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .enabled(this.renameDraft.trim().length > 0 && !this.actionModalBusy)
          .onClick(() => {
            this.commitRenameSession();
          })
        }
        .width('100%')

        TextInput({ text: this.renameDraft, placeholder: L('Rename Session') })
          .width('100%')
          .height(42)
          .fontSize(14.5)
          .fontColor(this.palette.ink)
          .placeholderColor(this.palette.inkTertiary)
          .backgroundColor(this.palette.fill)
          .borderRadius(12)
          .border({ width: 0.5, color: this.palette.border })
          .onChange((v: string) => {
            this.renameDraft = v;
          })
          .onSubmit(() => {
            this.commitRenameSession();
          })
      }
      .width('100%')
  }
}

// ============================================================================
// 2. SessionFileRouteView
// ============================================================================

@Component
export struct SessionFileRouteView {
  @Prop @Watch('onRouteChanged') route: AppRouteEntry = createRouteEntry('SessionFile');
  @Prop palette: HermeshPalette = LIGHT_PALETTE;
  @Prop embedded: boolean = false;
  @Prop showFolderDrawerBar: boolean = false;
  onOpenFolderDrawer: () => void = () => {};
  onPageTitle: (title: string) => void = () => {};

  @State fileDetail: SessionFileDetailDto | null = null;
  @State activeTurnId: string = '';
  @State loading: boolean = true;
  @State errorText: string = '';
  @State showRawSource: boolean = false;
  @State imagePixelMap: image.PixelMap | null = null;
  @State zoomScale: number = 1.0;
  @State exporting: boolean = false;
  @State codeLines: Array<NumberedCodeLine> = [];
  @State webPreviewReady: boolean = false;
  @State pageTitle: string = '';

  private readonly webPreviewAssets: Map<string, ArrayBuffer> = new Map();
  private readonly webPreviewMimes: Map<string, string> = new Map();
  private readonly codeScroller: Scroller = new Scroller();
  private readonly webPreviewCtrl: webview.WebviewController = new webview.WebviewController();
  private pinchStartScale: number = 1.0;

  private lastLoadedRouteKey: string = '';

  aboutToAppear(): void {
    this.activeTurnId = this.route.turnId;
    this.lastLoadedRouteKey = `${this.resolvedSessionId()}:${this.resolvedPath()}:${this.activeTurnId}`;
    this.loadFile(this.activeTurnId);
  }

  private onRouteChanged(): void {
    const key = `${this.resolvedSessionId()}:${this.resolvedPath()}:${this.route.turnId}`;
    if (key === this.lastLoadedRouteKey) return;
    this.lastLoadedRouteKey = key;
    this.activeTurnId = this.route.turnId;
    this.showRawSource = false;
    this.pageTitle = '';
    this.loadFile(this.activeTurnId);
  }

  private resolvedSessionId(): string {
    return this.route.sessionId.length > 0 ? this.route.sessionId : AppStore.instance.selectedSessionId;
  }

  private resolvedMachineId(): string {
    return resolveSessionMachineId(this.route.machineId, this.resolvedSessionId());
  }

  private resolvedPath(): string {
    return this.route.path.length > 0 ? this.route.path : this.route.id;
  }

  private isSharedSession(): boolean {
    const sid = this.resolvedSessionId();
    if (sid.length === 0) {
      return false;
    }
    const eng = AppStore.instance.getEngine();
    if (eng === null) {
      return false;
    }
    const shared = eng.getSharingOverview().sharedWithMe;
    for (let i = 0; i < shared.length; i++) {
      if (shared[i].sessionId === sid) {
        return true;
      }
    }
    return false;
  }

  private openFolderTreeFromFile(): void {
    if (this.embedded) {
      this.onOpenFolderDrawer();
      return;
    }
    const r = createRouteEntry('SessionFolder', fileDirOf(this.resolvedPath()), this.resolvedMachineId());
    r.sessionId = this.resolvedSessionId();
    r.path = fileDirOf(this.resolvedPath());
    AppStore.instance.pushRoute(r);
  }

  private hasRichPreview(): boolean {
    const d = this.fileDetail;
    if (d === null || d.kind !== 'text') {
      return false;
    }
    return (
      d.viewKind === 'markdown' ||
      isHtmlPathOrMime(d.path, '') ||
      isSvgPathOrMime(d.path, '')
    );
  }

  private htmlPageDisplayTitle(): string {
    const d = this.fileDetail;
    if (d === null || d.kind !== 'text' || !isHtmlPathOrMime(d.path, d.mimeType)) {
      return '';
    }
    return pageTabTitle(d.path, this.pageTitle);
  }

  private async loadFile(turnRunId: string): Promise<void> {
    const eng = AppStore.instance.getEngine();
    const sid = this.resolvedSessionId();
    const mid = this.resolvedMachineId();
    const path = this.resolvedPath();
    if (eng === null || sid.length === 0 || path.length === 0) {
      this.loading = false;
      this.errorText = L('File not found');
      return;
    }
    this.loading = true;
    this.errorText = '';
    this.imagePixelMap = null;
    this.codeLines = [];
    this.webPreviewReady = false;
    this.pageTitle = '';
    this.webPreviewAssets.clear();
    this.webPreviewMimes.clear();
    try {
      const detail = await eng.readSessionFileDetail(mid, sid, turnRunId, path);
      this.fileDetail = detail;
      if (detail.imageBase64.length > 0) {
        await this.decodeBase64Image(detail.imageBase64);
      } else if (detail.kind === 'text') {
        if (isHtmlPathOrMime(detail.path, '') || isSvgPathOrMime(detail.path, '')) {
          await this.loadWebPreviewAssets(eng, mid, sid, turnRunId, detail);
          this.webPreviewReady = true;
        } else {
          this.prepareCodeLines(detail.text, detail.path);
        }
      }
    } catch (err) {
      this.errorText = err instanceof Error ? err.message : String(err);
    } finally {
      this.loading = false;
    }
  }

  private async loadWebPreviewAssets(
    eng: HermeshEngine,
    mid: string,
    sid: string,
    turnRunId: string,
    detail: SessionFileDetailDto
  ): Promise<void> {
    if (detail.text.length === 0) return;
    const refs = referencedRelativeAssetPaths(detail.text);
    let loaded = 0;
    for (let i = 0; i < refs.length && loaded < 32; i++) {
      const assetPath = resolveRelativeSessionAssetPath(detail.path, refs[i]);
      const reqPath = relativeAssetRequestPath(refs[i]);
      if (assetPath.length === 0 || reqPath.length === 0 || this.webPreviewAssets.has(reqPath)) continue;
      try {
        const bytes = await eng.readWholeSessionFileBytes(mid, sid, turnRunId, assetPath);
        const buffer = bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer;
        this.webPreviewAssets.set(reqPath, buffer);
        this.webPreviewMimes.set(reqPath, assetMimeType(assetPath));
        loaded += 1;
      } catch {
        // Missing or forbidden relative asset: keep the 403 sandbox response for that request.
      }
    }
  }

  private async decodeBase64Image(b64: string): Promise<void> {
    try {
      const bytes = base64Decode(b64);
      const ab = bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength);
      const src = image.createImageSource(ab);
      this.imagePixelMap = await src.createPixelMap();
      this.zoomScale = 1.0;
    } catch {
      this.imagePixelMap = null;
    }
  }

  private prepareCodeLines(rawText: string, path: string): void {
    const normalized = rawText.replace(/\r\n/g, '\n');
    const rawLines = normalized.split('\n');
    const startLine = this.route.line > 0 ? this.route.line : 0;
    const endLine = this.route.endLine >= startLine && startLine > 0 ? this.route.endLine : startLine;
    const lang = fileExtLang(path);
    const cached =
      normalized.length <= 48000
        ? RenderBridgeManager.instance.getCachedHighlight(lang, normalized, this.palette.isDark)
        : null;

    this.codeLines = this.buildNumberedLines(rawLines, startLine, endLine, cached);

    if (normalized.length <= 48000) {
      RenderBridgeManager.instance.requestShikiHighlight(
        lang,
        normalized,
        this.palette.isDark,
        (hl: HighlightedCode) => {
          this.codeLines = this.buildNumberedLines(rawLines, startLine, endLine, hl);
        }
      );
    }

    if (startLine > 0) {
      const scrollTarget = Math.max(0, startLine - 5);
      setTimeout(() => {
        try {
          this.codeScroller.scrollToIndex(scrollTarget, false, ScrollAlign.START);
        } catch {
          // Scroller may not be attached
        }
      }, 60);
    }
  }

  private buildNumberedLines(
    rawLines: Array<string>,
    startLine: number,
    endLine: number,
    hl: HighlightedCode | null
  ): Array<NumberedCodeLine> {
    const out: Array<NumberedCodeLine> = [];
    for (let i = 0; i < rawLines.length; i++) {
      const no = i + 1;
      const inRange = startLine > 0 && no >= startLine && no <= endLine;
      const toks: Array<HighlightToken> =
        hl !== null && i < hl.lines.length ? hl.lines[i] : [];
      const row: NumberedCodeLine = {
        lineNo: no,
        text: rawLines[i],
        highlighted: inRange,
        tokens: toks,
      };
      out.push(row);
    }
    return out;
  }

  private quoteFileInSession(): void {
    const sid = this.resolvedSessionId();
    const detail = this.fileDetail;
    if (sid.length === 0 || detail === null) return;
    const lines = detail.text.replace(/\r\n/g, '\n').split('\n');
    const sLine = this.route.line > 0 ? this.route.line : 1;
    const eLine =
      this.route.line > 0
        ? Math.min(lines.length, Math.max(this.route.line, this.route.endLine))
        : Math.min(lines.length, 24);
    const snippet = lines.slice(Math.max(0, sLine - 1), Math.max(sLine, eLine)).join('\n');
    const label =
      this.route.line > 0 ? `${detail.path}:${sLine}-${eLine}` : detail.path;
    const quote: MessageQuoteDto = {
      itemId: '',
      own: false,
      text: `${label}\n${snippet}`,
      partial: true,
      note: '',
      mark: false,
    };
    const existing = AppStore.instance.getComposerDraft(sid);
    const nextQuotes = existing.quotes.slice();
    nextQuotes.push(quote);
    const updated: ComposerDraftDto = {
      text: existing.text,
      planMode: existing.planMode,
      quotes: nextQuotes,
      attachments: existing.attachments,
    };
    AppStore.instance.saveComposerDraft(sid, updated);
    AppStore.instance.popRoute();
  }

  private copyFullFilePath(): void {
    const full =
      this.fileDetail !== null && this.fileDetail.folder.length > 0
        ? `${this.fileDetail.folder}/${this.fileDetail.path}`
        : this.resolvedPath();
    copyTextToClipboard(full);
    AppStore.instance.showToast(L('Copied'));
  }

  private openReferencedFile(targetPath: string, ln: number | null, endLn?: number | null): void {
    const r = createRouteEntry('SessionFile', targetPath, this.resolvedMachineId());
    r.sessionId = this.resolvedSessionId();
    r.turnId = this.activeTurnId;
    r.path = targetPath;
    r.line = ln ?? 0;
    r.endLine = endLn ?? (ln ?? 0);
    AppStore.instance.pushRoute(r);
  }

  private async saveFileImageToPhotos(): Promise<void> {
    const b64 = this.fileDetail?.imageBase64 ?? '';
    if (b64.length === 0) return;
    const lower = this.resolvedPath().toLowerCase();
    const ext = lower.endsWith('.png')
      ? 'png'
      : lower.endsWith('.webp')
        ? 'webp'
        : lower.endsWith('.gif')
          ? 'gif'
          : 'jpg';
    const ok = await AppStore.instance.saveImageToPhotos(base64Decode(b64), ext);
    AppStore.instance.showToast(ok ? L('Saved to Photos') : L('Couldn’t save to Photos'));
  }

  private async exportWholeFile(preview: boolean = false): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.exporting) return;
    this.exporting = true;
    try {
      const path = this.resolvedPath();
      const bytes = await eng.readWholeSessionFileBytes(
        this.resolvedMachineId(),
        this.resolvedSessionId(),
        this.activeTurnId,
        path
      );
      const name = fileBaseNameOf(path);
      if (preview) {
        if (bytes.length < (this.fileDetail?.sizeBytes ?? 0)) {
          AppStore.instance.showToast(L('This file is %@, too large to show here', formatByteCount(this.fileDetail?.sizeBytes ?? 0)));
          return;
        }
        await AppStore.instance.previewBytes(name, bytes, this.fileDetail?.mimeType ?? '');
        return;
      }
      const shared = await AppStore.instance.shareBytes(name, bytes);
      if (!shared) {
        await AppStore.instance.saveBytesWithDocumentPicker(name, bytes);
      }
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.exporting = false;
    }
  }

  @Builder
  renderFileMoreMenu() {
    Menu() {
      if (this.fileDetail !== null && this.fileDetail.kind === 'text') {
        MenuItem({
          symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.arrowshape_turn_up_left')).fontColor([this.palette.ink]),
          content: L('Quote in chat'),
        })
          .onClick(() => {
            this.quoteFileInSession();
          })
      }

      MenuItem({
        symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.rectangle_on_rectangle')).fontColor([this.palette.ink]),
        content: L('Copy Path'),
      })
        .onClick(() => {
          this.copyFullFilePath();
        })

      MenuItem({
        symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.share')).fontColor([this.palette.ink]),
        content: L('Share…'),
      })
        .onClick(() => {
          this.exportWholeFile();
        })
    }
  }

  build() {
    Column() {
      // Clean Top Navigation Bar (Back + File Icon + Stem/Ext Title + Dir + Preview/Source Toggle + Native More Menu)
      Row({ space: 10 }) {
        if (!this.embedded) {
          Button({ type: ButtonType.Circle, stateEffect: true }) {
            HermeshSymbol({
              name: 'chevron.left',
              sizeVp: 18,
              color: this.palette.ink,
              strokeWidth: 2.1,
            })
          }
          .padding(0)
          .width(40)
          .height(40)
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(this.palette.surface)
          .border({ width: 0.5, color: this.palette.border })
          .accessibilityText(L('Back'))
          .onClick(() => {
            AppStore.instance.popRoute();
          })
        }

        Row({ space: 8 }) {
          SessionFileIconView({
            name: fileBaseNameOf(this.resolvedPath()),
            isDir: false,
            sizeVp: 18,
            isDark: this.palette.isDark,
          })

          Column({ space: 1.5 }) {
            if (this.htmlPageDisplayTitle().length > 0) {
              Text(this.htmlPageDisplayTitle())
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette.ink)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            } else {
              Text() {
                Span(fileNameStemPart(this.resolvedPath()))
                  .fontColor(this.palette.ink)
                  .fontWeight(FontWeight.Bold)
                if (fileNameExtPart(this.resolvedPath()).length > 0) {
                  Span(fileNameExtPart(this.resolvedPath()))
                    .fontColor(this.palette.inkTertiary)
                    .fontWeight(FontWeight.Medium)
                }
              }
              .fontSize(15)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            }

            if (this.htmlPageDisplayTitle().length > 0 && this.pageTitle.trim().length > 0) {
              Text(this.resolvedPath())
                .fontFamily('monospace')
                .fontSize(11)
                .fontColor(this.palette.inkSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            } else if (fileDirOf(this.resolvedPath()).length > 0) {
              Text(fileDirOf(this.resolvedPath()))
                .fontFamily('monospace')
                .fontSize(11)
                .fontColor(this.palette.inkSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }
        .layoutWeight(1)
        .alignItems(VerticalAlign.Center)

        if (this.hasRichPreview() && this.route.line <= 0) {
          Button({ type: ButtonType.Capsule, stateEffect: true }) {
            Row({ space: 5 }) {
              HermeshSymbol({
                name: this.showRawSource ? 'eye' : 'code',
                sizeVp: 13.5,
                color: this.palette.ink,
                strokeWidth: 1.9,
              })
              Text(this.showRawSource ? L('Preview') : L('Source'))
                .fontSize(12.5)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.ink)
            }
          }
          .height(34)
          .padding({ left: 11, right: 11 })
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(this.palette.surface)
          .border({ width: 0.5, color: this.palette.border })
          .onClick(() => {
            this.showRawSource = !this.showRawSource;
          })
        }

        Button({ type: ButtonType.Circle, stateEffect: true }) {
          HermeshSymbol({
            name: 'ellipsis',
            sizeVp: 18,
            color: this.palette.ink,
            strokeWidth: 2.0,
          })
        }
        .padding(0)
        .width(40)
        .height(40)
        .buttonStyle(ButtonStyleMode.NORMAL)
        .backgroundColor(this.palette.surface)
        .border({ width: 0.5, color: this.palette.border })
        .accessibilityText(L('More'))
        .bindMenu(this.renderFileMoreMenu())
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 8, bottom: 8 })
      .backgroundColor(this.palette.bg)

      // Body
      if (this.loading) {
        Column() {
          MovingMarkView({
            sizeVp: 26,
            motion: 'pulse',
            isDark: this.palette.isDark,
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.errorText.length > 0 || this.fileDetail === null) {
        Column({ space: 12 }) {
          Row() {
            SessionFileIconView({
              name: fileBaseNameOf(this.resolvedPath()),
              isDir: false,
              sizeVp: 26,
              isDark: this.palette.isDark,
            })
          }
          .width(52)
          .height(52)
          .borderRadius(14)
          .justifyContent(FlexAlign.Center)
          .backgroundColor(this.palette.surfaceElevated)

          Text() {
            Span(fileNameStemPart(this.resolvedPath()))
              .fontColor(this.palette.ink)
              .fontWeight(FontWeight.Bold)
            if (fileNameExtPart(this.resolvedPath()).length > 0) {
              Span(fileNameExtPart(this.resolvedPath()))
                .fontColor(this.palette.inkTertiary)
                .fontWeight(FontWeight.Medium)
            }
          }
          .fontSize(15)

          Text(this.errorText.length > 0 ? this.errorText : L('File not found'))
            .fontSize(13)
            .fontColor(this.palette.inkSecondary)
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .layoutWeight(1)
        .padding(24)
        .justifyContent(FlexAlign.Center)
      } else {
        this.renderFileContentBody()
        this.renderVersionBar()
      }
      if ((this.embedded && this.showFolderDrawerBar) || (!this.embedded && !this.isSharedSession())) {
        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Row({ space: 8 }) {
            HermeshSymbol({
              name: 'folder',
              sizeVp: 14,
              color: this.palette.inkSecondary,
            })
            Text(fileDirOf(this.resolvedPath()).length > 0 ? fileDirOf(this.resolvedPath()) : L('Project Files'))
              .fontFamily('monospace')
              .fontSize(12)
              .fontColor(this.palette.inkSecondary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
            HermeshSymbol({
              name: 'chevron.up',
              sizeVp: 12,
              color: this.palette.inkTertiary,
            })
          }
          .width('100%')
        }
        .width('100%')
        .height(40)
        .borderRadius(0)
        .padding({ left: 14, right: 14 })
        .buttonStyle(ButtonStyleMode.NORMAL)
        .backgroundColor(this.palette.surface)
        .border({ width: { top: 0.5 }, color: this.palette.borderSubtle })
        .onClick(() => {
          this.openFolderTreeFromFile();
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.palette.bg)
    .onSizeChange((_old: SizeOptions, next: SizeOptions) => {
      if (!this.embedded && Math.max(Number(next.width), AppStore.instance.windowWidthVp - 74) >= 780) {
        AppStore.instance.absorbSidePanelRoute(this.route);
      }
    })
  }

  @Builder
  renderFileContentBody() {
    if (this.fileDetail !== null) {
      if (this.imagePixelMap !== null) {
        Column({ space: 10 }) {
          Scroll() {
            Image(this.imagePixelMap)
              .width(`${Math.round(this.zoomScale * 100)}%`)
              .objectFit(ImageFit.Contain)
              .gesture(
                PinchGesture()
                  .onActionStart(() => {
                    this.pinchStartScale = this.zoomScale;
                  })
                  .onActionUpdate((event: GestureEvent) => {
                    this.zoomScale = Math.min(4.0, Math.max(0.5, this.pinchStartScale * event.scale));
                  })
              )
          }
          .scrollable(ScrollDirection.Free)
          .layoutWeight(1)
          .width('100%')

          Row({ space: 12 }) {
            SaveButton({
              icon: SaveIconStyle.FULL_FILLED,
              text: SaveDescription.SAVE_IMAGE,
            })
              .height(32)
              .fontSize(12.5)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.brandAccent)
              .backgroundColor(this.palette.surface)
              .borderRadius(16)
              .onClick((_event: ClickEvent, result: SaveButtonOnClickResult) => {
                if (result === SaveButtonOnClickResult.SUCCESS) {
                  void this.saveFileImageToPhotos();
                }
              })

            Button({ type: ButtonType.Circle, stateEffect: true }) {
              HermeshSymbol({
                name: 'minus',
                sizeVp: 14,
                color: this.palette.ink,
                strokeWidth: 2.1,
              })
            }
            .padding(0)
            .width(32)
            .height(32)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surface)
            .border({ width: 0.5, color: this.palette.border })
            .accessibilityText(L('Zoom Out'))
            .onClick(() => {
              this.zoomScale = Math.max(0.5, this.zoomScale - 0.25);
            })

            Button({ type: ButtonType.Capsule, stateEffect: true }) {
              Text(`${Math.round(this.zoomScale * 100)}%`)
                .fontFamily('monospace')
                .fontSize(12)
                .fontColor(this.palette.inkSecondary)
            }
            .height(28)
            .padding({ left: 8, right: 8 })
            .buttonStyle(ButtonStyleMode.TEXTUAL)
            .backgroundColor(Color.Transparent)
            .onClick(() => {
              this.zoomScale = 1.0;
            })

            Button({ type: ButtonType.Circle, stateEffect: true }) {
              HermeshSymbol({
                name: 'plus',
                sizeVp: 14,
                color: this.palette.ink,
                strokeWidth: 2.1,
              })
            }
            .padding(0)
            .width(32)
            .height(32)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surface)
            .border({ width: 0.5, color: this.palette.border })
            .accessibilityText(L('Zoom In'))
            .onClick(() => {
              this.zoomScale = Math.min(4.0, this.zoomScale + 0.25);
            })
          }
          .alignItems(VerticalAlign.Center)
          .padding({ bottom: 12 })
        }
        .width('100%')
        .layoutWeight(1)
      } else if (this.fileDetail.viewKind === 'markdown' && !this.showRawSource && this.route.line <= 0) {
        Scroll() {
          Column() {
            MarkdownView({
              markdown: this.fileDetail.text,
              sessionId: this.resolvedSessionId(),
              machineId: this.resolvedMachineId(),
              basePath: this.resolvedPath().slice(0, Math.max(0, this.resolvedPath().lastIndexOf('/'))),
              runId: this.route.turnId,
              allowQuote: false,
              streaming: false,
              palette: this.palette,
              onOpenFileRef: (targetPath: string, ln: number | null, endLn?: number | null) => {
                this.openReferencedFile(targetPath, ln, endLn);
              },
            })
          }
          .width('100%')
          .padding({ left: 18, right: 18, top: 14, bottom: 24 })
        }
        .align(Alignment.Top)
        .width('100%')
        .layoutWeight(1)
      } else if (
        this.fileDetail.kind === 'text' &&
        (isHtmlPathOrMime(this.fileDetail.path, '') || isSvgPathOrMime(this.fileDetail.path, '')) &&
        !this.showRawSource &&
        this.route.line <= 0
      ) {
        // Sandboxed live Web preview for HTML / SVG files (zero external network access)
        if (!this.webPreviewReady) {
          Column({ space: 10 }) {
            LoadingProgress()
              .width(28)
              .height(28)
              .color(this.palette.brandAccent)
            Text(L('Reading the session…'))
              .fontSize(12.5)
              .fontColor(this.palette.inkSecondary)
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else {
          Web({ src: 'https://sandbox.invalid/preview', controller: this.webPreviewCtrl })
            .javaScriptAccess(!isSvgPathOrMime(this.fileDetail.path, ''))
            .fileAccess(false)
            .domStorageAccess(false)
            .multiWindowAccess(true)
            .onWindowNew((event) => {
              if (!event) return;
              const url = event.targetUrl;
              if (url.startsWith('https://') || url.startsWith('http://')) {
                AppStore.instance.openExternalUrl(url);
              }
              event.handler.setWebController(null);
            })
            .onTitleReceive((event: OnTitleReceiveEvent | undefined) => {
              const title = sandboxedWebTitle(event);
              if (title.length === 0) return;
              this.pageTitle = title;
              this.onPageTitle(title);
            })
            .onLoadIntercept((event: OnLoadInterceptEvent | undefined) => {
              return handleSandboxedWebLoadIntercept(event);
            })
            .onInterceptRequest((event: OnInterceptRequestEvent | undefined) => {
              return buildSandboxedWebIntercept(
                event,
                this.fileDetail?.text ?? '',
                isSvgPathOrMime(this.fileDetail?.path ?? '', ''),
                this.webPreviewAssets,
                this.webPreviewMimes
              );
            })
            .width('100%')
            .layoutWeight(1)
        }
      } else if (
        usesSystemPreview(this.fileDetail.path, this.fileDetail.mimeType) ||
        this.fileDetail.kind === 'binary' ||
        this.fileDetail.kind === 'too_large' ||
        this.fileDetail.kind === 'image'
      ) {
        Column({ space: 12 }) {
          Row() {
            SessionFileIconView({
              name: fileBaseNameOf(this.fileDetail.path),
              isDir: false,
              sizeVp: 28,
              isDark: this.palette.isDark,
            })
          }
          .width(56)
          .height(56)
          .borderRadius(16)
          .justifyContent(FlexAlign.Center)
          .backgroundColor(this.palette.surface)
          .border({ width: 0.5, color: this.palette.border })

          Text() {
            Span(fileNameStemPart(this.fileDetail.path))
              .fontColor(this.palette.ink)
              .fontWeight(FontWeight.Bold)
            if (fileNameExtPart(this.fileDetail.path).length > 0) {
              Span(fileNameExtPart(this.fileDetail.path))
                .fontColor(this.palette.inkTertiary)
                .fontWeight(FontWeight.Medium)
            }
          }
          .fontSize(15.5)

          if (usesSystemPreview(this.fileDetail.path, this.fileDetail.mimeType)) {
            Button(L('Preview'))
              .buttonStyle(ButtonStyleMode.EMPHASIZED)
              .backgroundColor(this.palette.brandAccent)
              .fontColor($r('app.color.fixed_light_content'))
              .enabled(!this.exporting)
              .onClick(() => { this.exportWholeFile(true); })
          } else {
            Text(
              this.fileDetail.kind === 'too_large'
                ? L('This file is %@, too large to show here', formatByteCount(this.fileDetail.sizeBytes))
                : L('This file isn’t text, so it isn’t shown here')
            )
              .fontSize(13)
              .fontColor(this.palette.inkSecondary)
              .textAlign(TextAlign.Center)
          }
          Text(formatByteCount(this.fileDetail.sizeBytes))
            .fontFamily('monospace')
            .fontSize(12)
            .fontColor(this.palette.inkTertiary)

          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Row({ space: 7 }) {
              HermeshSymbol({
                name: 'square.and.arrow.up',
                sizeVp: 15,
                color: this.palette.fixedLight,
                strokeWidth: 2.0,
              })
              Text(this.exporting ? L('Reading the session…') : L('Share…'))
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.fixed_light_content'))
            }
          }
          .height(40)
          .padding({ left: 18, right: 18 })
          .buttonStyle(ButtonStyleMode.EMPHASIZED)
          .backgroundColor(this.palette.brandAccent)
          .borderRadius(20)
          .opacity(this.exporting ? 0.65 : 1.0)
          .onClick(() => {
            if (!this.exporting) {
              this.exportWholeFile();
            }
          })
        }
        .width('100%')
        .layoutWeight(1)
        .padding(24)
        .justifyContent(FlexAlign.Center)
      } else {
        // Line-numbered monospace code/text with 2.5vp amber highlight bar & 0.5vp gutter separator
        Scroll() {
          List({ space: 0, scroller: this.codeScroller }) {
            ForEach(
              this.codeLines,
              (ln: NumberedCodeLine) => {
                ListItem() {
                  Row({ space: 0 }) {
                    Column()
                      .width(2.5)
                      .alignSelf(ItemAlign.Stretch)
                      .backgroundColor(
                        ln.highlighted
                          ? this.palette.isDark
                            ? '#FBBF24'
                            : '#E8A000'
                          : Color.Transparent
                      )

                    Text(`${ln.lineNo}`)
                      .width(46)
                      .padding({ right: 8, top: 1.5, bottom: 1.5 })
                      .textAlign(TextAlign.End)
                      .fontFamily('monospace')
                      .fontSize(12)
                      .lineHeight(19)
                      .fontColor(ln.highlighted ? this.palette.warning : this.palette.inkTertiary)

                    Divider()
                      .vertical(true)
                      .strokeWidth(0.5)
                      .alignSelf(ItemAlign.Stretch)
                      .color(this.palette.borderSubtle)

                    if (ln.tokens.length > 0) {
                      Text() {
                        ForEach(
                          ln.tokens,
                          (tok: HighlightToken, tIdx: number) => {
                            Span(tok.text).fontColor(tok.color)
                          },
                          (_tok: HighlightToken, tIdx: number) => `ft-${ln.lineNo}-${tIdx}`
                        )
                      }
                      .padding({ left: 11, right: 16, top: 1.5, bottom: 1.5 })
                      .fontFamily('monospace')
                      .fontSize(12.5)
                      .lineHeight(19)
                      .copyOption(CopyOptions.LocalDevice)
                    } else {
                      Text(ln.text.length > 0 ? ln.text : ' ')
                        .padding({ left: 11, right: 16, top: 1.5, bottom: 1.5 })
                        .fontFamily('monospace')
                        .fontSize(12.5)
                        .lineHeight(19)
                        .fontColor(this.palette.ink)
                        .copyOption(CopyOptions.LocalDevice)
                    }
                  }
                  .constraintSize({ minWidth: '100%' })
                  .backgroundColor(ln.highlighted ? this.palette.warningSoft : Color.Transparent)
                }
              },
              (ln: NumberedCodeLine) => `cl-${ln.lineNo}-${ln.highlighted}-${ln.tokens.length}`
            )
          }
          .height('100%')
          .padding({ top: 8, bottom: 8 })
          .backgroundColor(this.palette.surfaceCode)
        }
        .scrollable(ScrollDirection.Horizontal)
        .align(Alignment.TopStart)
        .width('100%')
        .layoutWeight(1)
      }
    }
  }

  @Builder
  renderVersionBar() {
    if (this.fileDetail !== null) {
      if (this.activeTurnId.length > 0 && this.fileDetail.turn > 0 && this.fileDetail.nowState === 'changed') {
        Row({ space: 10 }) {
          Text(L('This is the file as turn %u left it; it has changed since', this.fileDetail.turn))
            .fontSize(12)
            .fontColor(this.palette.inkSecondary)
            .layoutWeight(1)
          Button({ type: ButtonType.Capsule, stateEffect: true }) {
            Text(L('Show Current Version'))
              .fontSize(12)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.ink)
          }
          .height(28)
          .padding({ left: 10, right: 10 })
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(this.palette.surfaceElevated)
          .onClick(() => {
            this.activeTurnId = '';
            this.loadFile('');
          })
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 10, bottom: 10 })
        .backgroundColor(this.palette.surface)
        .border({ width: { top: 0.5 }, color: this.palette.border })
      } else if (this.activeTurnId.length > 0 && this.fileDetail.turn > 0 && this.fileDetail.nowState === 'gone') {
        Row() {
          Text(L('This is the file as turn %u left it; it has since been deleted', this.fileDetail.turn))
            .fontSize(12)
            .fontColor(this.palette.inkSecondary)
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 10, bottom: 10 })
        .backgroundColor(this.palette.surface)
        .border({ width: { top: 0.5 }, color: this.palette.border })
      } else if (this.activeTurnId.length > 0 && this.fileDetail.turn > 0 && this.fileDetail.nowState === 'unknown') {
        Row() {
          Text(L('The workspace was released; this is the file as turn %u left it', this.fileDetail.turn))
            .fontSize(12)
            .fontColor(this.palette.inkSecondary)
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 10, bottom: 10 })
        .backgroundColor(this.palette.surface)
        .border({ width: { top: 0.5 }, color: this.palette.border })
      } else if (this.activeTurnId.length === 0 && this.route.turnId.length > 0) {
        Row({ space: 10 }) {
          Text(L('This is the current version'))
            .fontSize(12)
            .fontColor(this.palette.inkSecondary)
            .layoutWeight(1)
          Button({ type: ButtonType.Capsule, stateEffect: true }) {
            Text(L('Show Version at Reply'))
              .fontSize(12)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.ink)
          }
          .height(28)
          .padding({ left: 10, right: 10 })
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(this.palette.surfaceElevated)
          .onClick(() => {
            this.activeTurnId = this.route.turnId;
            this.loadFile(this.route.turnId);
          })
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 10, bottom: 10 })
        .backgroundColor(this.palette.surface)
        .border({ width: { top: 0.5 }, color: this.palette.border })
      }
    }
  }
}

// ============================================================================
// 3. SessionFolderRouteView
// ============================================================================

@Component
export struct SessionFolderRouteView {
  @Prop route: AppRouteEntry = createRouteEntry('SessionFolder');
  @Prop palette: HermeshPalette = LIGHT_PALETTE;

  @State currentDir: string = '';
  @State folderView: SessionFolderViewDto | null = null;
  @State loading: boolean = true;
  @State errorText: string = '';
  @State filterQuery: string = '';
  @State ptrRefreshing: boolean = false;

  private prevBackHandler: (() => boolean) | null = null;
  private readonly folderBackHandler = (): boolean => {
    if (this.currentDir.length > 0) {
      const idx = this.currentDir.lastIndexOf('/');
      const parentDir = idx > 0 ? this.currentDir.slice(0, idx) : '';
      this.loadDirectory(parentDir);
      return true;
    }
    return false;
  };

  aboutToAppear(): void {
    this.prevBackHandler = AppStore.instance.sessionBackHandler;
    AppStore.instance.sessionBackHandler = this.folderBackHandler;
    this.currentDir = this.route.path.length > 0 ? this.route.path : this.route.extra;
    this.loadDirectory(this.currentDir);
  }

  aboutToDisappear(): void {
    if (AppStore.instance.sessionBackHandler === this.folderBackHandler) {
      AppStore.instance.sessionBackHandler = this.prevBackHandler;
    }
  }

  private resolvedSessionId(): string {
    return this.route.sessionId.length > 0 ? this.route.sessionId : AppStore.instance.selectedSessionId;
  }

  private resolvedMachineId(): string {
    return resolveSessionMachineId(this.route.machineId, this.resolvedSessionId());
  }

  private workspaceRootLabel(): string {
    if (this.folderView !== null && this.folderView.folder.length > 0) {
      return fileBaseNameOf(this.folderView.folder);
    }
    const sid = this.resolvedSessionId();
    const sessions = AppStore.instance.world.sessions;
    for (let i = 0; i < sessions.length; i++) {
      if (sessions[i].sessionId === sid && sessions[i].projectId.length > 0) {
        return fileBaseNameOf(sessions[i].projectId);
      }
    }
    return L('Project Files');
  }

  private async loadDirectory(dir: string): Promise<void> {
    const eng = AppStore.instance.getEngine();
    const sid = this.resolvedSessionId();
    const mid = this.resolvedMachineId();
    if (eng === null || sid.length === 0) {
      this.loading = false;
      return;
    }
    this.currentDir = dir;
    this.loading = true;
    this.errorText = '';
    try {
      this.folderView = await eng.listSessionDirectory(
        mid,
        sid,
        dir,
        this.route.turnId.length > 0 ? this.route.turnId : undefined
      );
    } catch (err) {
      this.errorText = err instanceof Error ? err.message : String(err);
    } finally {
      this.loading = false;
    }
  }

  private normalizedEntries(): Array<SessionFolderEntryDto> {
    if (this.folderView === null) {
      return [];
    }
    const cleanDir = this.currentDir.replace(/^\/+|\/+$/g, '');
    const dirPrefix = cleanDir.length > 0 ? `${cleanDir}/` : '';
    const out: Array<SessionFolderEntryDto> = [];
    for (let i = 0; i < this.folderView.entries.length; i++) {
      const e = this.folderView.entries[i];
      let relName = e.name.replace(/^\/+|\/+$/g, '');
      if (dirPrefix.length > 0 && relName.startsWith(dirPrefix)) {
        relName = relName.slice(dirPrefix.length);
      }
      if (relName.length === 0) {
        continue;
      }
      const rawPath = e.path.replace(/^\/+|\/+$/g, '');
      const fullPath =
        rawPath.length > 0
          ? rawPath
          : dirPrefix.length > 0
            ? `${dirPrefix}${relName}`
            : relName;
      const item: SessionFolderEntryDto = {
        name: relName,
        path: fullPath,
        isDir: e.isDir,
        isLink: e.isLink,
        isCopy: e.isCopy,
        sizeBytes: e.sizeBytes,
      };
      out.push(item);
    }
    return out;
  }

  private immediateEntries(): Array<SessionFolderEntryDto> {
    const norm = this.normalizedEntries();
    const childDirs = new Set<string>();
    for (let i = 0; i < norm.length; i++) {
      const ne = norm[i];
      if (ne.isDir && !ne.name.includes('/')) {
        childDirs.add(ne.name);
      }
    }
    return norm.filter((ne: SessionFolderEntryDto) => {
      const slashIdx = ne.name.indexOf('/');
      if (slashIdx > 0) {
        const firstSeg = ne.name.slice(0, slashIdx);
        if (childDirs.has(firstSeg)) {
          return false;
        }
      }
      return true;
    });
  }

  private activeEntries(): Array<SessionFolderEntryDto> {
    const q = this.filterQuery.trim().toLowerCase();
    if (q.length === 0) {
      return this.immediateEntries();
    }
    return this.normalizedEntries().filter((e: SessionFolderEntryDto) =>
      e.name.toLowerCase().includes(q)
    );
  }

  private shouldShowFilterBar(): boolean {
    return this.immediateEntries().length >= 5 || this.filterQuery.length > 0;
  }

  private filteredDirs(): Array<SessionFolderEntryDto> {
    return this.activeEntries().filter((e: SessionFolderEntryDto) => e.isDir);
  }

  private filteredFiles(): Array<SessionFolderEntryDto> {
    return this.activeEntries().filter((e: SessionFolderEntryDto) => !e.isDir);
  }

  private entryStemText(name: string): string {
    const slash = name.lastIndexOf('/');
    const prefix = slash >= 0 ? name.slice(0, slash + 1) : '';
    return `${prefix}${fileNameStemPart(name)}`;
  }

  private folderCountsSummary(): string {
    const dCount = this.filteredDirs().length;
    const fCount = this.filteredFiles().length;
    if (dCount > 0 && fCount > 0) {
      return `${dCount} ${L('Folders')} · ${fCount} ${L('Files')}`;
    }
    if (dCount > 0) {
      return `${dCount} ${L('Folders')}`;
    }
    return `${fCount} ${L('Files')}`;
  }

  private dirSegments(): Array<string> {
    if (this.currentDir.length === 0) return [];
    return this.currentDir.split('/').filter((s: string) => s.length > 0);
  }

  private jumpToBreadcrumbIndex(idx: number): void {
    const target = this.dirSegments().slice(0, idx + 1).join('/');
    if (target !== this.currentDir) {
      this.loadDirectory(target);
    }
  }

  private openFolderEntry(entry: SessionFolderEntryDto): void {
    const nextPath =
      entry.path.length > 0
        ? entry.path
        : this.currentDir.length > 0
          ? `${this.currentDir}/${entry.name}`
          : entry.name;
    this.loadDirectory(nextPath);
  }

  private openFileEntry(entry: SessionFolderEntryDto): void {
    const filePath =
      entry.path.length > 0
        ? entry.path
        : this.currentDir.length > 0
          ? `${this.currentDir}/${entry.name}`
          : entry.name;
    const r = createRouteEntry('SessionFile', filePath, this.resolvedMachineId());
    r.sessionId = this.resolvedSessionId();
    r.turnId = this.route.turnId;
    r.path = filePath;
    AppStore.instance.pushRoute(r);
  }

  private handleBack(): void {
    const initialDir = this.route.path.length > 0 ? this.route.path : this.route.extra;
    if (this.currentDir !== initialDir && this.currentDir.length > 0) {
      const parent = fileDirOf(this.currentDir);
      this.loadDirectory(parent);
      return;
    }
    AppStore.instance.popRoute();
  }

  build() {
    Column() {
      // Top Bar
      Row({ space: 10 }) {
        Button({ type: ButtonType.Circle, stateEffect: true }) {
          HermeshSymbol({
            name: 'chevron.left',
            sizeVp: 18,
            color: this.palette.ink,
            strokeWidth: 2.1,
          })
        }
        .padding(0)
        .width(40)
        .height(40)
        .buttonStyle(ButtonStyleMode.NORMAL)
        .backgroundColor(this.palette.surface)
        .border({ width: 0.5, color: this.palette.border })
        .accessibilityText(L('Back'))
        .onClick(() => {
          this.handleBack();
        })

        Row({ space: 8 }) {
          HermeshSymbol({
            name: 'folder',
            sizeVp: 18,
            color: this.palette.brandAccent,
            strokeWidth: 1.9,
          })

          Column({ space: 1.5 }) {
            Text(this.currentDir.length === 0 ? this.workspaceRootLabel() : fileBaseNameOf(this.currentDir))
              .fontSize(15.5)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.ink)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            if (!this.loading && this.folderView !== null) {
              Text(this.folderCountsSummary())
                .fontSize(11)
                .fontColor(this.palette.inkSecondary)
            }
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }
        .layoutWeight(1)
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 8, bottom: 8 })
      .backgroundColor(this.palette.bg)

      // Breadcrumb + Conditional Filter (>= 5 immediate entries or active query) + folderGone banner
      Column({ space: 8 }) {
        Row({ space: 8 }) {
          Scroll() {
            Row({ space: 4 }) {
              Text(this.workspaceRootLabel())
                .fontFamily('monospace')
                .fontSize(12)
                .fontWeight(this.currentDir.length === 0 ? FontWeight.Bold : FontWeight.Regular)
                .fontColor(this.currentDir.length === 0 ? this.palette.ink : this.palette.inkSecondary)
                .onClick(() => {
                  if (this.currentDir.length > 0) {
                    this.loadDirectory('');
                  }
                })

              ForEach(
                this.dirSegments(),
                (seg: string, idx: number) => {
                  Row({ space: 4 }) {
                    Text('/')
                      .fontFamily('monospace')
                      .fontSize(12)
                      .fontColor(this.palette.inkTertiary)
                    Text(seg)
                      .fontFamily('monospace')
                      .fontSize(12)
                      .fontWeight(idx === this.dirSegments().length - 1 ? FontWeight.Bold : FontWeight.Regular)
                      .fontColor(idx === this.dirSegments().length - 1 ? this.palette.ink : this.palette.inkSecondary)
                      .onClick(() => {
                        this.jumpToBreadcrumbIndex(idx);
                      })
                  }
                },
                (seg: string, idx: number) => `crumb-${idx}-${seg}`
              )
            }
          }
          .scrollable(ScrollDirection.Horizontal)
          .align(Alignment.TopStart)
          .scrollBar(BarState.Off)
          .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: 4, right: 4 })

        if (this.shouldShowFilterBar()) {
          Search({ value: this.filterQuery, placeholder: L('Filter files') })
            .width('100%')
            .height(36)
            .margin(0)
            .textFont({ size: 14 })
            .placeholderFont({ size: 14 })
            .placeholderColor(this.palette.inkTertiary)
            .fontColor(this.palette.ink)
            .backgroundColor(this.palette.surface)
            .borderRadius(12)
            .border({ width: 0.5, color: this.palette.border })
            .onChange((v: string) => {
              this.filterQuery = v;
            })
        }

        if (this.folderView !== null && this.folderView.folderGone) {
          Text(L('The workspace was released; these are the files as turn %u left them', this.folderView.turn))
            .fontSize(12)
            .fontColor(this.palette.warning)
            .padding(10)
            .width('100%')
            .backgroundColor(this.palette.warningSoft)
            .borderRadius(10)
        }
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 4, bottom: 6 })

      if (this.loading) {
        Column() {
          MovingMarkView({
            sizeVp: 26,
            motion: 'pulse',
            isDark: this.palette.isDark,
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.errorText.length > 0) {
        Column() {
          Text(this.errorText)
            .fontSize(13)
            .fontColor(this.palette.danger)
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .layoutWeight(1)
        .padding(24)
        .justifyContent(FlexAlign.Center)
      } else {
        Refresh({ refreshing: $$this.ptrRefreshing }) {
          Scroll() {
            Column({ space: 14 }) {
              if (this.filteredDirs().length === 0 && this.filteredFiles().length === 0) {
              Column() {
                Text(L('Nothing Found'))
                  .fontSize(13.5)
                  .fontColor(this.palette.inkSecondary)
              }
              .width('100%')
              .padding(20)
              .backgroundColor(this.palette.surface)
              .borderRadius(14)
              .border({ width: 0.5, color: this.palette.border })
            }

            if (this.filteredDirs().length > 0) {
              Column() {
                if (this.filteredFiles().length > 0) {
                  Row() {
                    Text(L('Folders'))
                      .fontSize(12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.palette.inkSecondary)
                    Blank()
                    Text(`${this.filteredDirs().length}`)
                      .fontFamily('monospace')
                      .fontSize(12)
                      .fontColor(this.palette.inkTertiary)
                  }
                  .width('100%')
                  .padding({ left: 6, right: 6, bottom: 6 })
                }

                Column() {
                  ForEach(
                    this.filteredDirs(),
                    (entry: SessionFolderEntryDto, idx: number) => {
                      Column() {
                        if (idx > 0) {
                          Divider()
                            .color(this.palette.borderSubtle)
                            .strokeWidth(0.5)
                            .margin({ left: 47 })
                        }
                        Row({ space: 11 }) {
                          Row() {
                            SessionFileIconView({
                              name: entry.name,
                              isDir: true,
                              sizeVp: 19,
                              isDark: this.palette.isDark,
                            })
                          }
                          .width(22)
                          .justifyContent(FlexAlign.Center)

                          Text(entry.name)
                            .fontSize(15)
                            .fontWeight(FontWeight.Medium)
                            .fontColor(this.palette.ink)
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                            .layoutWeight(1)

                          HermeshSymbol({
                            name: 'chevron.right',
                            sizeVp: 13,
                            color: this.palette.inkTertiary,
                            strokeWidth: 2.0,
                          })
                        }
                        .width('100%')
                        .alignItems(VerticalAlign.Center)
                        .padding({ left: 14, right: 14, top: 11.5, bottom: 11.5 })
                        .onClick(() => {
                          this.openFolderEntry(entry);
                        })
                      }
                    },
                    (entry: SessionFolderEntryDto) => `dir-${entry.path}-${entry.name}`
                  )
                }
                .width('100%')
                .backgroundColor(this.palette.surface)
                .borderRadius(14)
                .border({ width: 0.5, color: this.palette.border })
              }
              .width('100%')
            }

            if (this.filteredFiles().length > 0) {
              Column() {
                if (this.filteredDirs().length > 0) {
                  Row() {
                    Text(L('Files'))
                      .fontSize(12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.palette.inkSecondary)
                    Blank()
                    Text(`${this.filteredFiles().length}`)
                      .fontFamily('monospace')
                      .fontSize(12)
                      .fontColor(this.palette.inkTertiary)
                  }
                  .width('100%')
                  .padding({ left: 6, right: 6, bottom: 6 })
                }

                Column() {
                  ForEach(
                    this.filteredFiles(),
                    (entry: SessionFolderEntryDto, idx: number) => {
                      Column() {
                        if (idx > 0) {
                          Divider()
                            .color(this.palette.borderSubtle)
                            .strokeWidth(0.5)
                            .margin({ left: 47 })
                        }
                        Row({ space: 11 }) {
                          Row() {
                            SessionFileIconView({
                              name: entry.name,
                              isDir: false,
                              sizeVp: 19,
                              isDark: this.palette.isDark,
                            })
                          }
                          .width(22)
                          .justifyContent(FlexAlign.Center)

                          Text() {
                            Span(this.entryStemText(entry.name))
                              .fontColor(this.palette.ink)
                            if (fileNameExtPart(entry.name).length > 0) {
                              Span(fileNameExtPart(entry.name))
                                .fontColor(this.palette.inkTertiary)
                            }
                          }
                          .fontSize(15)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .layoutWeight(1)

                          Text(formatByteCount(entry.sizeBytes))
                            .fontFamily('monospace')
                            .fontSize(11.5)
                            .fontColor(this.palette.inkTertiary)
                        }
                        .width('100%')
                        .alignItems(VerticalAlign.Center)
                        .padding({ left: 14, right: 14, top: 11.5, bottom: 11.5 })
                        .onClick(() => {
                          this.openFileEntry(entry);
                        })
                      }
                    },
                    (entry: SessionFolderEntryDto) => `file-${entry.path}-${entry.name}`
                  )
                }
                .width('100%')
                .backgroundColor(this.palette.surface)
                .borderRadius(14)
                .border({ width: 0.5, color: this.palette.border })
              }
              .width('100%')
            }
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 6, bottom: 28 })
        }
        .align(Alignment.Top)
        .width('100%')
        .height('100%')
        }
        .layoutWeight(1)
        .width('100%')
        .onRefreshing(() => {
          this.loadDirectory(this.currentDir).finally(() => {
            this.ptrRefreshing = false;
          });
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.palette.bg)
    .onSizeChange((_old: SizeOptions, next: SizeOptions) => {
      if (Math.max(Number(next.width), AppStore.instance.windowWidthVp - 74) >= 780) {
        AppStore.instance.absorbSidePanelRoute(this.route);
      }
    })
  }
}

// ============================================================================
// 4. SessionAttachmentRouteView
// ============================================================================

@Component
export struct SessionAttachmentRouteView {
  @Prop @Watch('onRouteChanged') route: AppRouteEntry = createRouteEntry('SessionAttachment');
  @Prop palette: HermeshPalette = LIGHT_PALETTE;
  @Prop embedded: boolean = false;
  onPageTitle: (title: string) => void = () => {};

  @State loading: boolean = true;
  @State errorText: string = '';
  @State rawBytes: Uint8Array | null = null;
  @State pixelMap: image.PixelMap | null = null;
  @State utf8Text: string | null = null;
  @State showRawSource: boolean = false;
  @State codeLines: Array<NumberedCodeLine> = [];
  @State zoomScale: number = 1.0;
  @State pageTitle: string = '';
  @State hasOrphanResources: boolean = false;

  private readonly webPreviewCtrl: webview.WebviewController = new webview.WebviewController();
  private pinchStartScale: number = 1.0;

  private lastLoadedAttKey: string = '';

  aboutToAppear(): void {
    this.lastLoadedAttKey = `${this.resolvedSessionId()}:${this.resolvedBlobSha()}`;
    this.loadAttachment();
  }

  private onRouteChanged(): void {
    const key = `${this.resolvedSessionId()}:${this.resolvedBlobSha()}`;
    if (key === this.lastLoadedAttKey) return;
    this.lastLoadedAttKey = key;
    this.showRawSource = false;
    this.pageTitle = '';
    this.hasOrphanResources = false;
    this.loadAttachment();
  }

  private resolvedSessionId(): string {
    return this.route.sessionId.length > 0 ? this.route.sessionId : AppStore.instance.selectedSessionId;
  }

  private resolvedMachineId(): string {
    return resolveSessionMachineId(this.route.machineId, this.resolvedSessionId());
  }

  private resolvedBlobSha(): string {
    return this.route.attachmentBlobSha256.length > 0 ? this.route.attachmentBlobSha256 : this.route.id;
  }

  private resolvedName(): string {
    return this.route.attachmentName.length > 0 ? this.route.attachmentName : fileBaseNameOf(this.route.path);
  }

  private hasRichAttachmentPreview(): boolean {
    if (this.utf8Text === null) {
      return false;
    }
    const name = this.resolvedName();
    return (
      isMarkdownPath(name) ||
      isHtmlPathOrMime(name, this.route.attachmentMimeType) ||
      isSvgPathOrMime(name, this.route.attachmentMimeType)
    );
  }

  private attachmentDisplayTitle(): string {
    if (!isHtmlPathOrMime(this.resolvedName(), this.route.attachmentMimeType)) {
      return '';
    }
    return pageTabTitle(this.resolvedName(), this.pageTitle);
  }

  private prepareHighlightedLines(rawText: string, fileName: string): void {
    const normalized = rawText.replace(/\r\n/g, '\n');
    const rawLines = normalized.split('\n');
    const lang = fileExtLang(fileName);
    const cached =
      normalized.length <= 48000
        ? RenderBridgeManager.instance.getCachedHighlight(lang, normalized, this.palette.isDark)
        : null;
    this.codeLines = this.buildNumberedLines(rawLines, cached);
    if (normalized.length <= 48000) {
      RenderBridgeManager.instance.requestShikiHighlight(
        lang,
        normalized,
        this.palette.isDark,
        (hl: HighlightedCode) => {
          this.codeLines = this.buildNumberedLines(rawLines, hl);
        }
      );
    }
  }

  private buildNumberedLines(rawLines: Array<string>, hl: HighlightedCode | null): Array<NumberedCodeLine> {
    const out: Array<NumberedCodeLine> = [];
    for (let i = 0; i < rawLines.length; i++) {
      const row: NumberedCodeLine = {
        lineNo: i + 1,
        text: rawLines[i],
        highlighted: false,
        tokens: hl !== null && i < hl.lines.length ? hl.lines[i] : [],
      };
      out.push(row);
    }
    return out;
  }

  private async loadAttachment(): Promise<void> {
    const eng = AppStore.instance.getEngine();
    const sha = this.resolvedBlobSha();
    if (eng === null || sha.length === 0) {
      this.loading = false;
      this.errorText = L('File not found');
      return;
    }
    this.loading = true;
    this.errorText = '';
    this.pixelMap = null;
    this.utf8Text = null;
    this.codeLines = [];
    this.pageTitle = '';
    this.hasOrphanResources = false;
    try {
      const bytes = await eng.downloadBlobBytes(this.resolvedMachineId(), this.resolvedSessionId(), sha);
      this.rawBytes = bytes;
      if (isRasterImagePathOrMime(this.resolvedName(), this.route.attachmentMimeType)) {
        try {
          const ab = bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength);
          const src = image.createImageSource(ab);
          this.pixelMap = await src.createPixelMap();
        } catch {
          this.pixelMap = null;
        }
      }
      if (this.pixelMap === null && !usesSystemPreview(this.resolvedName(), this.route.attachmentMimeType)) {
        const decoded = decodeUtf8Safe(bytes);
        this.utf8Text = decoded;
        if (decoded !== null) {
          this.prepareHighlightedLines(decoded, this.resolvedName());
          if (isHtmlPathOrMime(this.resolvedName(), this.route.attachmentMimeType)) {
            this.hasOrphanResources = refersToOwnFiles(decoded);
          }
        }
      }
    } catch (err) {
      this.errorText = err instanceof Error ? err.message : String(err);
    } finally {
      this.loading = false;
    }
  }

  private async saveAttachmentImageToPhotos(): Promise<void> {
    if (this.rawBytes === null) return;
    const lower = this.resolvedName().toLowerCase();
    const ext = lower.endsWith('.png')
      ? 'png'
      : lower.endsWith('.webp')
        ? 'webp'
        : lower.endsWith('.gif')
          ? 'gif'
          : 'jpg';
    const ok = await AppStore.instance.saveImageToPhotos(this.rawBytes, ext);
    AppStore.instance.showToast(ok ? L('Saved to Photos') : L('Couldn’t save to Photos'));
  }

  private async exportAttachment(): Promise<void> {
    if (this.rawBytes === null) return;
    const name = this.resolvedName().length > 0 ? this.resolvedName() : 'attachment';
    const shared = await AppStore.instance.shareBytes(name, this.rawBytes);
    if (!shared) {
      await AppStore.instance.saveBytesWithDocumentPicker(name, this.rawBytes);
    }
  }

  build() {
    Column() {
      // Top Bar
      Row({ space: 10 }) {
        if (!this.embedded) {
          Button({ type: ButtonType.Circle, stateEffect: true }) {
            HermeshSymbol({
              name: 'chevron.left',
              sizeVp: 18,
              color: this.palette.ink,
              strokeWidth: 2.1,
            })
          }
          .padding(0)
          .width(40)
          .height(40)
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(this.palette.surface)
          .border({ width: 0.5, color: this.palette.border })
          .accessibilityText(L('Back'))
          .onClick(() => {
            AppStore.instance.popRoute();
          })
        }

        Row({ space: 8 }) {
          SessionFileIconView({
            name: fileBaseNameOf(this.resolvedName()),
            isDir: false,
            sizeVp: 18,
            isDark: this.palette.isDark,
          })

          Column({ space: 1.5 }) {
            if (this.attachmentDisplayTitle().length > 0) {
              Text(this.attachmentDisplayTitle())
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette.ink)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            } else {
              Text() {
                Span(fileNameStemPart(this.resolvedName()))
                  .fontColor(this.palette.ink)
                  .fontWeight(FontWeight.Bold)
                if (fileNameExtPart(this.resolvedName()).length > 0) {
                  Span(fileNameExtPart(this.resolvedName()))
                    .fontColor(this.palette.inkTertiary)
                    .fontWeight(FontWeight.Medium)
                }
              }
              .fontSize(15)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            }

            Text(
              L(
                'Attachment · %@',
                formatByteCount(
                  this.rawBytes !== null ? this.rawBytes.byteLength : this.route.attachmentSizeBytes
                )
              )
            )
              .fontSize(11)
              .fontColor(this.palette.inkSecondary)
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }
        .layoutWeight(1)
        .alignItems(VerticalAlign.Center)

        if (this.hasRichAttachmentPreview()) {
          Button({ type: ButtonType.Capsule, stateEffect: true }) {
            Row({ space: 5 }) {
              HermeshSymbol({
                name: this.showRawSource ? 'eye' : 'code',
                sizeVp: 13.5,
                color: this.palette.ink,
                strokeWidth: 1.9,
              })
              Text(this.showRawSource ? L('Preview') : L('Source'))
                .fontSize(12.5)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.ink)
            }
          }
          .height(34)
          .padding({ left: 11, right: 11 })
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(this.palette.surface)
          .border({ width: 0.5, color: this.palette.border })
          .onClick(() => {
            this.showRawSource = !this.showRawSource;
          })
        }

        if (this.rawBytes !== null) {
          Button({ type: ButtonType.Circle, stateEffect: true }) {
            HermeshSymbol({
              name: 'square.and.arrow.up',
              sizeVp: 17,
              color: this.palette.ink,
              strokeWidth: 1.95,
            })
          }
          .padding(0)
          .width(40)
          .height(40)
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(this.palette.surface)
          .border({ width: 0.5, color: this.palette.border })
          .accessibilityText(L('Share'))
          .onClick(() => {
            this.exportAttachment();
          })
        }
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 8, bottom: 8 })
      .backgroundColor(this.palette.bg)

      if (this.loading) {
        Column() {
          MovingMarkView({
            sizeVp: 26,
            motion: 'pulse',
            isDark: this.palette.isDark,
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.errorText.length > 0) {
        Column({ space: 12 }) {
          Row() {
            SessionFileIconView({
              name: fileBaseNameOf(this.resolvedName()),
              isDir: false,
              sizeVp: 26,
              isDark: this.palette.isDark,
            })
          }
          .width(52)
          .height(52)
          .borderRadius(14)
          .justifyContent(FlexAlign.Center)
          .backgroundColor(this.palette.surfaceElevated)

          Text() {
            Span(fileNameStemPart(this.resolvedName()))
              .fontColor(this.palette.ink)
              .fontWeight(FontWeight.Bold)
            if (fileNameExtPart(this.resolvedName()).length > 0) {
              Span(fileNameExtPart(this.resolvedName()))
                .fontColor(this.palette.inkTertiary)
                .fontWeight(FontWeight.Medium)
            }
          }
          .fontSize(15)

          Text(this.errorText)
            .fontSize(13)
            .fontColor(this.palette.danger)
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .layoutWeight(1)
        .padding(24)
        .justifyContent(FlexAlign.Center)
      } else if (this.pixelMap !== null) {
        Column({ space: 10 }) {
          Scroll() {
            Image(this.pixelMap)
              .width(`${Math.round(this.zoomScale * 100)}%`)
              .objectFit(ImageFit.Contain)
              .gesture(
                PinchGesture()
                  .onActionStart(() => {
                    this.pinchStartScale = this.zoomScale;
                  })
                  .onActionUpdate((event: GestureEvent) => {
                    this.zoomScale = Math.min(4.0, Math.max(0.5, this.pinchStartScale * event.scale));
                  })
              )
          }
          .scrollable(ScrollDirection.Free)
          .layoutWeight(1)
          .width('100%')

          Row({ space: 12 }) {
            SaveButton({
              icon: SaveIconStyle.FULL_FILLED,
              text: SaveDescription.SAVE_IMAGE,
            })
              .height(32)
              .fontSize(12.5)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.brandAccent)
              .backgroundColor(this.palette.surface)
              .borderRadius(16)
              .onClick((_event: ClickEvent, result: SaveButtonOnClickResult) => {
                if (result === SaveButtonOnClickResult.SUCCESS) {
                  void this.saveAttachmentImageToPhotos();
                }
              })

            Button({ type: ButtonType.Circle, stateEffect: true }) {
              HermeshSymbol({
                name: 'minus',
                sizeVp: 14,
                color: this.palette.ink,
                strokeWidth: 2.1,
              })
            }
            .padding(0)
            .width(32)
            .height(32)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surface)
            .border({ width: 0.5, color: this.palette.border })
            .accessibilityText(L('Zoom Out'))
            .onClick(() => {
              this.zoomScale = Math.max(0.5, this.zoomScale - 0.25);
            })

            Button({ type: ButtonType.Capsule, stateEffect: true }) {
              Text(`${Math.round(this.zoomScale * 100)}%`)
                .fontFamily('monospace')
                .fontSize(12)
                .fontColor(this.palette.inkSecondary)
            }
            .height(28)
            .padding({ left: 8, right: 8 })
            .buttonStyle(ButtonStyleMode.TEXTUAL)
            .backgroundColor(Color.Transparent)
            .onClick(() => {
              this.zoomScale = 1.0;
            })

            Button({ type: ButtonType.Circle, stateEffect: true }) {
              HermeshSymbol({
                name: 'plus',
                sizeVp: 14,
                color: this.palette.ink,
                strokeWidth: 2.1,
              })
            }
            .padding(0)
            .width(32)
            .height(32)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surface)
            .border({ width: 0.5, color: this.palette.border })
            .accessibilityText(L('Zoom In'))
            .onClick(() => {
              this.zoomScale = Math.min(4.0, this.zoomScale + 0.25);
            })
          }
          .alignItems(VerticalAlign.Center)
          .padding({ bottom: 12 })
        }
        .width('100%')
        .layoutWeight(1)
      } else if (this.utf8Text !== null) {
        if (isMarkdownPath(this.resolvedName()) && !this.showRawSource) {
          Scroll() {
            Column() {
              MarkdownView({
                markdown: this.utf8Text,
                streaming: false,
                allowQuote: false,
                palette: this.palette,
              })
            }
            .width('100%')
            .padding({ left: 18, right: 18, top: 14, bottom: 24 })
          }
          .align(Alignment.Top)
          .width('100%')
          .layoutWeight(1)
        } else if (
          (isHtmlPathOrMime(this.resolvedName(), this.route.attachmentMimeType) ||
            isSvgPathOrMime(this.resolvedName(), this.route.attachmentMimeType)) &&
          !this.showRawSource
        ) {
          Column() {
            Web({ src: 'https://sandbox.invalid/preview', controller: this.webPreviewCtrl })
              .javaScriptAccess(!isSvgPathOrMime(this.resolvedName(), this.route.attachmentMimeType))
              .fileAccess(false)
              .domStorageAccess(false)
              .multiWindowAccess(true)
              .onWindowNew((event) => {
                if (!event) return;
                const url = event.targetUrl;
                if (url.startsWith('https://') || url.startsWith('http://')) {
                  AppStore.instance.openExternalUrl(url);
                }
                event.handler.setWebController(null);
              })
              .onTitleReceive((event: OnTitleReceiveEvent | undefined) => {
                const title = sandboxedWebTitle(event);
                if (title.length === 0) return;
                this.pageTitle = title;
                this.onPageTitle(title);
              })
              .onLoadIntercept((event: OnLoadInterceptEvent | undefined) => {
                return handleSandboxedWebLoadIntercept(event);
              })
              .onInterceptRequest((event: OnInterceptRequestEvent | undefined) => {
                return buildSandboxedWebIntercept(
                  event,
                  this.utf8Text ?? '',
                  isSvgPathOrMime(this.resolvedName(), this.route.attachmentMimeType)
                );
              })
              .width('100%')
              .layoutWeight(1)

            if (isHtmlPathOrMime(this.resolvedName(), this.route.attachmentMimeType) && this.hasOrphanResources) {
              Text(L('Only this file was sent; the files the page refers to aren’t here'))
                .fontSize(12.5)
                .fontColor(this.palette.inkSecondary)
                .width('100%')
                .padding({ left: 16, right: 16, top: 10, bottom: 10 })
                .backgroundColor(this.palette.surface)
                .border({ width: { top: 0.5 }, color: this.palette.borderSubtle })
            }
          }
          .width('100%')
          .layoutWeight(1)
        } else {
          // Shiki syntax-highlighted code lines with 0.5vp gutter separator & horizontal scrolling
          Scroll() {
            List({ space: 0 }) {
              ForEach(
                this.codeLines,
                (ln: NumberedCodeLine) => {
                  ListItem() {
                    Row({ space: 0 }) {
                      Text(`${ln.lineNo}`)
                        .width(46)
                        .padding({ right: 8, top: 1.5, bottom: 1.5 })
                        .textAlign(TextAlign.End)
                        .fontFamily('monospace')
                        .fontSize(12)
                        .lineHeight(19)
                        .fontColor(this.palette.inkTertiary)

                      Divider()
                        .vertical(true)
                        .strokeWidth(0.5)
                        .alignSelf(ItemAlign.Stretch)
                        .color(this.palette.borderSubtle)

                      if (ln.tokens.length > 0) {
                        Text() {
                          ForEach(
                            ln.tokens,
                            (tok: HighlightToken, tIdx: number) => {
                              Span(tok.text).fontColor(tok.color)
                            },
                            (_tok: HighlightToken, tIdx: number) => `aft-${ln.lineNo}-${tIdx}`
                          )
                        }
                        .padding({ left: 11, right: 16, top: 1.5, bottom: 1.5 })
                        .fontFamily('monospace')
                        .fontSize(12.5)
                        .lineHeight(19)
                        .copyOption(CopyOptions.LocalDevice)
                      } else {
                        Text(ln.text.length > 0 ? ln.text : ' ')
                          .padding({ left: 11, right: 16, top: 1.5, bottom: 1.5 })
                          .fontFamily('monospace')
                          .fontSize(12.5)
                          .lineHeight(19)
                          .fontColor(this.palette.ink)
                          .copyOption(CopyOptions.LocalDevice)
                      }
                    }
                    .constraintSize({ minWidth: '100%' })
                  }
                },
                (ln: NumberedCodeLine) => `acl-${ln.lineNo}-${ln.tokens.length}`
              )
            }
            .height('100%')
            .padding({ top: 8, bottom: 8 })
            .backgroundColor(this.palette.surfaceCode)
          }
          .scrollable(ScrollDirection.Horizontal)
          .align(Alignment.TopStart)
          .width('100%')
          .layoutWeight(1)
        }
      } else {
        Column({ space: 12 }) {
          Row() {
            SessionFileIconView({
              name: fileBaseNameOf(this.resolvedName()),
              isDir: false,
              sizeVp: 28,
              isDark: this.palette.isDark,
            })
          }
          .width(56)
          .height(56)
          .borderRadius(16)
          .justifyContent(FlexAlign.Center)
          .backgroundColor(this.palette.surface)
          .border({ width: 0.5, color: this.palette.border })

          Text() {
            Span(fileNameStemPart(this.resolvedName()))
              .fontColor(this.palette.ink)
              .fontWeight(FontWeight.Bold)
            if (fileNameExtPart(this.resolvedName()).length > 0) {
              Span(fileNameExtPart(this.resolvedName()))
                .fontColor(this.palette.inkTertiary)
                .fontWeight(FontWeight.Medium)
            }
          }
          .fontSize(15.5)

          if (this.rawBytes !== null && usesSystemPreview(this.resolvedName(), this.route.attachmentMimeType)) {
            Button(L('Preview'))
              .buttonStyle(ButtonStyleMode.EMPHASIZED)
              .backgroundColor(this.palette.brandAccent)
              .fontColor($r('app.color.fixed_light_content'))
              .onClick(() => {
                if (this.rawBytes !== null) {
                  AppStore.instance.previewBytes(this.resolvedName(), this.rawBytes, this.route.attachmentMimeType);
                }
              })
          } else {
            Text(L('This file isn’t text, so it isn’t shown here'))
              .fontSize(13)
              .fontColor(this.palette.inkSecondary)
              .textAlign(TextAlign.Center)
          }

          Button({ type: ButtonType.Capsule, stateEffect: true }) {
            Row({ space: 7 }) {
              HermeshSymbol({
                name: 'square.and.arrow.up',
                sizeVp: 15,
                color: this.palette.fixedLight,
                strokeWidth: 2.0,
              })
              Text(L('Share…'))
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.fixed_light_content'))
            }
          }
          .height(40)
          .padding({ left: 18, right: 18 })
          .buttonStyle(ButtonStyleMode.EMPHASIZED)
          .backgroundColor(this.palette.brandAccent)
          .onClick(() => {
            this.exportAttachment();
          })
        }
        .width('100%')
        .layoutWeight(1)
        .padding(24)
        .justifyContent(FlexAlign.Center)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.palette.bg)
    .onSizeChange((_old: SizeOptions, next: SizeOptions) => {
      if (!this.embedded && Math.max(Number(next.width), AppStore.instance.windowWidthVp - 74) >= 780) {
        AppStore.instance.absorbSidePanelRoute(this.route);
      }
    })
  }
}
