// Drawer/Rail Navigation, Usage & Limits Sheet (Agent Limits + Stacked Bar Charts + 18x7 Weeks Heatmap),
// and sidebar reminders for HarmonyOS NEXT.

import { MachineMenuItems } from './EnvironmentsGrantsAccountView';
import {
  SessionActions, SessionRowContextMenu, ArchiveConfirmModal, sessionDeleteMessage, gitMarkGlyphState, gitMarkTone,
} from './SessionActions';
import { uiMaterial } from '@kit.ArkUI';
import {
  AgentLogoView,
  EnvironmentBadgeView,
  hermeshImmersiveMaterial,
  HermeshMarkView,
  HermeshPalette,
  HermeshSegmentControl,
  HermeshSymbol,
  HerSmallCatView,
  hexWithAlpha,
  LIGHT_PALETTE,
  NativeConfirmDialogHost,
  rawfileIconForChannel,
  RunningWaveDotsView,
  RunningTitleView,
  SharedGitDeliveryGlyphView,
} from '../design/Theme';
import {
  AgentLimitBarDto,
  AgentLimitCardDto,
  ArchiveCheckResultDto,
  archiveKeptToastText,
  archiveToastText,
  codingAgentTitle,
  currentBcp47Locale,
  currentLanguage,
  EnvironmentCardDto,
  L,
  MachineDto,
  PendingAcceptedShareDto,
  SCRATCH_PROJECT,
  SessionCardDto,
  SessionListOptionsDto,
  SessionSectionDto,
  sessionsL,
  SessionTreeRowDto,
  SharedWithMeItemDto,
  SharingOverviewDto,
  UsageBucketDto,
  UsageChoiceItemDto,
  UsageFactDto,
  UsageHeatmapCellDto,
  UsageMachineChoiceDto,
  UsageMeasureDto,
  UsagePartDto,
  UsageViewDto,
  WorldSnapshotDto,
  SECTION_INITIAL_LIMIT,
  SECTION_EXPAND_STEP,
} from '../gen/hermesh_sdk';
import {
  AppSheetEntry,
  AppStore,
  createSheetEntry,
  SessionMigrationJobState,
} from '../model/AppModel';
import { RemindersView } from './RemindersView';

interface StringChoiceSpec {
  id: string;
  labelKey: string;
}

interface DrawerArchiveDialogState {
  row: SessionTreeRowDto;
  check: ArchiveCheckResultDto;
}

interface TokenUnitScale {
  scale: number;
  suffix: string;
}

const ZH_TOKEN_UNITS: Array<TokenUnitScale> = [
  { scale: 1000, suffix: '千' },
  { scale: 10000, suffix: '万' },
  { scale: 100000000, suffix: '亿' },
  { scale: 1000000000000, suffix: '万亿' },
];

const JA_TOKEN_UNITS: Array<TokenUnitScale> = [
  { scale: 1000, suffix: '千' },
  { scale: 10000, suffix: '万' },
  { scale: 100000000, suffix: '億' },
  { scale: 1000000000000, suffix: '兆' },
];

const KO_TOKEN_UNITS: Array<TokenUnitScale> = [
  { scale: 10000, suffix: '만' },
  { scale: 100000000, suffix: '억' },
  { scale: 1000000000000, suffix: '조' },
];

const DE_TOKEN_UNITS: Array<TokenUnitScale> = [
  { scale: 1000000, suffix: ' Mio.' },
  { scale: 1000000000, suffix: ' Mrd.' },
  { scale: 1000000000000, suffix: ' Bio.' },
];

const EN_TOKEN_UNITS: Array<TokenUnitScale> = [
  { scale: 1000000, suffix: 'M' },
  { scale: 1000000000, suffix: 'B' },
  { scale: 1000000000000, suffix: 'T' },
];

const SESSION_GROUP_SPECS: Array<StringChoiceSpec> = [
  { id: 'status', labelKey: 'By Status' },
  { id: 'date', labelKey: 'By Date' },
  { id: 'project', labelKey: 'By Project' },
  { id: 'agent', labelKey: 'By Agent' },
  { id: 'machine', labelKey: 'By Machine' },
];

const USAGE_RANGE_SPECS: Array<StringChoiceSpec> = [
  { id: 'today', labelKey: 'Today' },
  { id: 'week', labelKey: '7 Days' },
  { id: 'month', labelKey: '30 Days' },
];

const HOUR_AXIS_MARKS: Array<number> = [0, 6, 12, 18, 24];

interface ActiveAgentRailGroup {
  agent: string;
  title: string;
  monogram: string;
  hasWaiting: boolean;
  hasFailed: boolean;
  hasRunning: boolean;
  isSelected: boolean;
  sessions: Array<SessionCardDto>;
}

interface ActiveFilterChipSpec {
  id: string;
  label: string;
}

interface StackedSegmentSpec {
  id: string;
  colorHex: string;
  heightVp: number;
}

function monogramForAgent(agent: string): string {
  const clean: string = agent.trim().toLowerCase();
  if (clean === 'claude' || clean === 'claude-code') return 'C';
  if (clean === 'codex') return 'Cx';
  if (clean === 'antigravity') return 'A';
  if (clean === 'cursor') return 'Cu';
  if (clean === 'opencode') return 'Oc';
  if (clean === 'her') return 'H';
  return agent.trim().length > 0 ? agent.trim().slice(0, 1).toUpperCase() : 'H';
}

function formatLocalizedTokensText(rawCount: number): string {
  const n: number = Math.max(0, Math.trunc(rawCount));
  if (n < 1000) {
    return `${n}`;
  }
  const rawLang: string = currentLanguage().toLowerCase();
  const dashIdx: number = rawLang.search(/[-_]/);
  const lang: string = dashIdx > 0 ? rawLang.slice(0, dashIdx) : rawLang;
  if (lang === 'ko' && n < 10000) {
    return `${Math.trunc(n / 1000)},${`${n % 1000}`.padStart(3, '0')}`;
  }
  let cjkUnits: Array<TokenUnitScale> | null = null;
  if (lang === 'zh') {
    cjkUnits = ZH_TOKEN_UNITS;
  } else if (lang === 'ja') {
    cjkUnits = JA_TOKEN_UNITS;
  } else if (lang === 'ko') {
    cjkUnits = KO_TOKEN_UNITS;
  }
  if (cjkUnits === null && n < 1000000) {
    return `${Math.trunc(n / 1000)}K`;
  }
  const units: Array<TokenUnitScale> =
    cjkUnits !== null ? cjkUnits : lang === 'de' ? DE_TOKEN_UNITS : EN_TOKEN_UNITS;
  let chosen: TokenUnitScale = units[0];
  for (let i: number = 0; i < units.length; i++) {
    const next: TokenUnitScale = units[i];
    if (n < next.scale - Math.trunc(chosen.scale / 20)) {
      break;
    }
    chosen = next;
  }
  if (chosen.suffix === 'M' || chosen.suffix === ' Mio.') {
    const numStr: string = (
      n % 1000000 === 250000 ? `${Math.trunc(n / 1000000)}.2` : (n / 1000000).toFixed(1)
    ).replace(/\.0$/, '');
    return `${lang === 'de' ? numStr.replace('.', ',') : numStr}${chosen.suffix}`;
  }
  const tenths: number = Math.trunc(
    (n + Math.trunc(chosen.scale / 20)) / Math.trunc(chosen.scale / 10)
  );
  const formatted: string = `${tenths / 10}`;
  return `${lang === 'de' ? formatted.replace('.', ',') : formatted}${chosen.suffix}`;
}

function formatDayAxisMonthDay(
  bucketIdx: number,
  totalBuckets: number,
  fallbackLabel: string
): string {
  const now: Date = new Date();
  const d: Date = new Date(
    now.getFullYear(),
    now.getMonth(),
    now.getDate() - (Math.max(1, totalBuckets) - 1 - bucketIdx)
  );
  try {
    return new Intl.DateTimeFormat(currentBcp47Locale(), {
      month: 'short',
      day: 'numeric',
    }).format(d);
  } catch {
    const commaIdx: number = fallbackLabel.indexOf(',');
    if (commaIdx > 0) {
      return fallbackLabel.slice(0, commaIdx).trim();
    }
    return fallbackLabel;
  }
}

const HEATMAP_LEVEL_ALPHAS: Array<number> = [0.1, 0.3, 0.5, 0.75, 1.0];

function hasAnyHerMachine(world: WorldSnapshotDto): boolean {
  for (let i: number = 0; i < world.machines.length; i++) {
    if (world.machines[i].herEnabled) {
      return true;
    }
  }
  return false;
}

function computeHerUnreadCount(): number {
  const opts = AppStore.instance.herState.availableMachines;
  let total: number = 0;
  for (let i: number = 0; i < opts.length; i++) {
    total += opts[i].unreadCount;
  }
  return total;
}

function accountSubtitleLine(world: WorldSnapshotDto): string {
  const who: string =
    world.status.hosted && world.status.account.length > 0
      ? world.status.account
      : world.status.hosted
        ? L('Hermesh service')
        : L('Your own server');
  const conn: string = world.status.relayConnected ? L('Connected') : L('Not connected');
  return `${who} · ${conn}`;
}

function lowestAgentLimitSubtitle(): string {
  const eng = AppStore.instance.getEngine();
  if (eng === null) {
    return '';
  }
  const cards: Array<AgentLimitCardDto> = eng.getAgentLimits();
  let bestCard: AgentLimitCardDto | null = null;
  for (let i: number = 0; i < cards.length; i++) {
    if (cards[i].hasLowWindow) {
      if (bestCard === null || cards[i].lowestLeftPercent < bestCard.lowestLeftPercent) {
        bestCard = cards[i];
      }
    }
  }
  if (bestCard === null) {
    return '';
  }
  return L('%@ %lld%% left', bestCard.agentTitle, bestCard.lowestLeftPercent);
}

function hostedAccountInitial(world: WorldSnapshotDto): string {
  const acc: string = world.status.account.trim();
  if (acc.length > 0) {
    return acc.slice(0, 1).toUpperCase();
  }
  return '';
}

function personInitialText(name: string): string {
  const trimmed: string = name.trim();
  if (trimmed.length > 0) {
    return trimmed.slice(0, 1).toUpperCase();
  }
  return '?';
}

@Builder
function sidebarBottomFade(color: string, inset: number) {
  Row()
    .width('100%')
    .height(22 + Math.max(10, inset))
    .linearGradient({
      direction: GradientDirection.Bottom,
      colors: [[hexWithAlpha(color, 0), 0], [color, 1]],
    })
    .hitTestBehavior(HitTestMode.None)
}

@Component
struct AccountAvatarBadgeView {
  @Prop world: WorldSnapshotDto = AppStore.instance.world;
  @Prop sizeVp: number = 44;
  @Prop palette: HermeshPalette = LIGHT_PALETTE;

  @State loadedPhotoUrl: string = '';

  @Builder
  placeholder() {
    Stack({ alignContent: Alignment.Center }) {
      // iOS AccountPicture 3-stop cyan-blue-purple linear gradient (#0891B2 -> #2E6BF0 -> #6E3DF0)
      Row()
        .width(this.sizeVp)
        .height(this.sizeVp)
        .borderRadius(this.sizeVp / 2)
        .linearGradient({
          direction: GradientDirection.RightBottom,
          colors: [
            ['#0891B2', 0.0],
            ['#2E6BF0', 0.5],
            ['#6E3DF0', 1.0],
          ],
        })

      if (this.world.status.hosted) {
        if (hostedAccountInitial(this.world).length > 0) {
          Text(hostedAccountInitial(this.world))
            .fontSize(Math.round(this.sizeVp * 0.4))
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.fixed_light_content'))
        } else {
          HermeshSymbol({
            name: 'person.fill',
            sizeVp: Math.round(this.sizeVp * 0.46),
            color: this.palette.fixedLight,
          })
        }
      } else {
        HermeshSymbol({
          name: 'server.rack',
          sizeVp: Math.round(this.sizeVp * 0.46),
          color: this.palette.fixedLight,
        })
      }
    }
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // Transparent pixels in a loaded photo must reveal the sidebar, not the initial.
      if (!this.world.status.hosted || !this.loadedPhotoUrl ||
        this.loadedPhotoUrl !== this.world.status.accountAvatarUrl) {
        this.placeholder()
      }
      if (this.world.status.hosted && this.world.status.accountAvatarUrl.startsWith('https://')) {
        Image(this.world.status.accountAvatarUrl)
          .width(this.sizeVp)
          .height(this.sizeVp)
          .objectFit(ImageFit.Cover)
          .onComplete((event) => {
            if (event?.loadingStatus === 1) {
              this.loadedPhotoUrl = this.world.status.accountAvatarUrl;
            }
          })
          .onError(() => {
            this.loadedPhotoUrl = '';
          })
      }
    }
    .width(this.sizeVp)
    .height(this.sizeVp)
    .borderRadius(this.sizeVp / 2)
    .clip(true)
    .outline({ width: 1, color: this.palette.border, radius: this.sizeVp / 2 + 1 })
  }
}

/** Environments, in the account menu: under it, the first one with a problem, and which. */
@Component
struct EnvironmentsMenuItem {
  @Prop palette: HermeshPalette = LIGHT_PALETTE;
  onOpen: () => void = () => {};

  private problemLine(): string {
    const eng = AppStore.instance.getEngine();
    const sick: EnvironmentCardDto | undefined =
      eng !== null
        ? eng.getEnvironmentCards().find((c: EnvironmentCardDto) => c.problem.length > 0)
        : undefined;
    return sick !== undefined ? `${sick.name} ${sick.problem}` : '';
  }

  build() {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Row({ space: 10 }) {
        Column({ space: 2 }) {
          Text(L('Environments'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.ink)
          if (this.problemLine().length > 0) {
            Text(this.problemLine())
              .fontSize(11.5)
              .fontColor(this.palette.indicatorOrange)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        HermeshSymbol({
          name: 'desktopcomputer',
          sizeVp: 17,
          color: this.palette.inkSecondary,
        })
      }
    }
    .buttonStyle(ButtonStyleMode.TEXTUAL)
    .backgroundColor(Color.Transparent)
    .width('100%')
    .padding({ left: 14, right: 14, top: 11, bottom: 11 })
    .onClick(() => {
      this.onOpen();
    })
  }
}

// ============================================================================
// 1. DrawerSidebarView
// ============================================================================

interface DrawerFlatItem {
  kind: 'secHeader' | 'secEmpty' | 'row' | 'secMore';
  id: string;
  sig: string;
  ver: number;
  section?: SessionSectionDto;
  row?: SessionTreeRowDto;
}

class DrawerFlatDataSource implements IDataSource {
  private items: Array<DrawerFlatItem> = [];
  private listeners: Array<DataChangeListener> = [];

  totalCount(): number {
    return this.items.length;
  }

  getData(index: number): DrawerFlatItem {
    return this.items[index];
  }

  registerDataChangeListener(listener: DataChangeListener): void {
    if (this.listeners.indexOf(listener) < 0) {
      this.listeners.push(listener);
    }
  }

  unregisterDataChangeListener(listener: DataChangeListener): void {
    const idx = this.listeners.indexOf(listener);
    if (idx >= 0) {
      this.listeners.splice(idx, 1);
    }
  }

  sync(nextRaw: Array<DrawerFlatItem>): void {
    const prevById: Map<string, DrawerFlatItem> = new Map<string, DrawerFlatItem>();
    for (let i = 0; i < this.items.length; i++) {
      prevById.set(this.items[i].id, this.items[i]);
    }
    let sameShape = nextRaw.length === this.items.length;
    const changedIndices: Array<number> = [];
    const next: Array<DrawerFlatItem> = [];
    for (let i = 0; i < nextRaw.length; i++) {
      const candidate = nextRaw[i];
      const prev = prevById.get(candidate.id);
      const ver = prev === undefined ? 0 : prev.sig === candidate.sig ? prev.ver : prev.ver + 1;
      const item: DrawerFlatItem = {
        kind: candidate.kind,
        id: candidate.id,
        sig: candidate.sig,
        ver,
        section: candidate.section,
        row: candidate.row,
      };
      next.push(item);
      if (sameShape) {
        if (this.items[i].id !== item.id) {
          sameShape = false;
        } else if (this.items[i].ver !== item.ver) {
          changedIndices.push(i);
        }
      }
    }
    this.items = next;
    if (sameShape) {
      for (let c = 0; c < changedIndices.length; c++) {
        const idx = changedIndices[c];
        for (let l = 0; l < this.listeners.length; l++) {
          this.listeners[l].onDataChange(idx);
        }
      }
    } else {
      for (let l = 0; l < this.listeners.length; l++) {
        this.listeners[l].onDataReloaded();
      }
    }
  }
}

@Component
export struct DrawerSidebarView {
  @Prop @Watch('onWorldOrPaletteChanged') world: WorldSnapshotDto = AppStore.instance.world;
  @Prop @Watch('onWorldOrPaletteChanged') palette: HermeshPalette = LIGHT_PALETTE;

  @State rootName: string = AppStore.instance.root;
  @State routeDepth: number = AppStore.instance.routeStack.length;
  @State selectedSessionId: string = AppStore.instance.selectedSessionId;
  @State wideLayout: boolean = AppStore.instance.wideLayout;
  @State sidebarExpanded: boolean = AppStore.instance.isSidebarExpanded();
  @State herUnreadCount: number = computeHerUnreadCount();

  // View Options persisted in AppStore prefs
  @State grouping: string = 'status';
  @State sortBase: string = 'default';
  @State newestFirst: boolean = true;
  @State showMetadata: boolean = false;
  @State nestSubtasks: boolean = true;
  @State showArchived: boolean = false;
  @State topInsetVp: number = AppStore.instance.topInsetVp;
  @State bottomOverlayHeight: number = 0;
  @State bottomInsetVp: number = AppStore.instance.workspaceBottomVp;
  @State viewMenuOpen: boolean = false;
  @State accountMenuOpen: boolean = false;

  @State collapsedSections: Array<string> = [];
  private sectionLimits: Record<string, number> = {};
  @State expandedParents: Array<string> = [];
  @State loadingOlder: boolean = false;

  // Long-press / context menu & confirmation dialogs for Drawer session rows
  @State actionMenuRow: SessionTreeRowDto | null = null;
  @State renameModalRow: SessionTreeRowDto | null = null;
  @State renameDraftTitle: string = '';
  @State archiveDialog: DrawerArchiveDialogState | null = null;
  @State @Watch('onWorldOrPaletteChanged') checkingArchiveId: string = '';
  @State deleteConfirmRow: SessionTreeRowDto | null = null;
  @State drawerSectionCount: number = 0;

  private unsubscribeStore: (() => void) | null = null;
  private cachedSections: Array<SessionSectionDto> = [];
  private cachedSectionsWorldRef: WorldSnapshotDto | null = null;
  private cachedSectionsStamp: string = '';
  private readonly drawerDataSource: DrawerFlatDataSource = new DrawerFlatDataSource();
  private gitRefreshRequested: boolean = false;

  aboutToAppear(): void {
    const legacyGroup: string = AppStore.instance.getPref('sessions.group', 'status');
    const unifiedGroup: string = AppStore.instance.getPref('sessions.grouping', legacyGroup);
    if (
      unifiedGroup === 'status' ||
      unifiedGroup === 'date' ||
      unifiedGroup === 'project' ||
      unifiedGroup === 'agent' ||
      unifiedGroup === 'machine'
    ) {
      this.grouping = unifiedGroup;
    }
    this.parseSavedSort(AppStore.instance.getPref('sessions.sort', 'default'));
    this.showMetadata = AppStore.instance.getBoolPref('sessions.drawerMetadata', false);
    this.nestSubtasks = AppStore.instance.getBoolPref('sessions.nest', true);
    this.showArchived = AppStore.instance.getBoolPref('sessions.showArchived', false);
    this.syncStoreState();
    this.refreshDrawerData();
    this.requestGitRefresh();
    this.unsubscribeStore = AppStore.instance.subscribe(() => {
      this.syncStoreState();
      this.refreshDrawerData();
      this.requestGitRefresh();
    });
  }

  private requestGitRefresh(): void {
    if (this.gitRefreshRequested || !this.world.loaded) return;
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    this.gitRefreshRequested = true;
    eng.refreshGitStatus().catch(() => {});
  }

  private onWorldOrPaletteChanged(): void {
    this.refreshDrawerData();
    this.requestGitRefresh();
  }

  aboutToDisappear(): void {
    AppStore.instance.getEngine()?.setVisibleSessions([]);
    if (this.unsubscribeStore !== null) {
      this.unsubscribeStore();
      this.unsubscribeStore = null;
    }
  }

  private drawerBgHex(): string {
    return this.palette.sidebar;
  }

  private openSearchSheet(): void {
    const searchSheet: AppSheetEntry = createSheetEntry('Search');
    AppStore.instance.openSheet(searchSheet);
  }

  private openUsageLimitsSheet(): void {
    this.accountMenuOpen = false;
    const sheet: AppSheetEntry = createSheetEntry('UsageLimits');
    AppStore.instance.openSheet(sheet);
  }

  private requestDeleteFromActionMenu(row: SessionTreeRowDto): void {
    const target: SessionTreeRowDto = row;
    this.actionMenuRow = null;
    this.deleteConfirmRow = target;
  }

  private parseSavedSort(raw: string): void {
    const clean: string = raw.trim().toLowerCase();
    const isAsc: boolean = clean.endsWith('_asc');
    const base: string = clean.replace(/_(asc|desc)$/, '');
    if (base === 'created' || base === 'updated' || base === 'default') {
      this.sortBase = base;
    } else {
      this.sortBase = 'default';
    }
    this.newestFirst = !isAsc;
  }

  private effectiveSortPrefValue(): string {
    return this.newestFirst ? this.sortBase : `${this.sortBase}_asc`;
  }

  private syncStoreState(): void {
    if (!AppStore.instance.isDemo) this.showArchived = AppStore.instance.getBoolPref('sessions.showArchived', false);
    const folds = AppStore.instance.sessionFolds('collapsed');
    for (const id of folds) this.sectionLimits[id] = SECTION_INITIAL_LIMIT;
    this.collapsedSections = folds;
    this.expandedParents = AppStore.instance.sessionFolds('parents');
    const s: AppStore = AppStore.instance;
    this.rootName = s.root;
    this.routeDepth = s.routeStack.length;
    this.selectedSessionId = s.selectedSessionId;
    this.wideLayout = s.wideLayout;
    this.sidebarExpanded = s.isSidebarExpanded();
    this.herUnreadCount = computeHerUnreadCount();
    this.topInsetVp = s.topInsetVp;
    this.bottomInsetVp = s.workspaceBottomVp;
    const latestGroup: string = s.getPref('sessions.grouping', this.grouping);
    if (
      (latestGroup === 'status' ||
        latestGroup === 'date' ||
        latestGroup === 'project' ||
        latestGroup === 'agent' ||
        latestGroup === 'machine') &&
      latestGroup !== this.grouping
    ) {
      this.grouping = latestGroup;
    }
    const latestSort: string = s.getPref('sessions.sort', this.effectiveSortPrefValue());
    const hasSortDirection: boolean =
      latestSort.trim().toLowerCase().endsWith('_asc') ||
      latestSort.trim().toLowerCase().endsWith('_desc');
    this.parseSavedSort(latestSort);
    if (!hasSortDirection) {
      this.newestFirst = s.getBoolPref('sessions.newestFirst', this.newestFirst);
    }
    this.nestSubtasks = s.getBoolPref('sessions.nest', this.nestSubtasks);
  }

  private setGroupingMode(mode: string): void {
    this.grouping = mode;
    this.sectionLimits = {};
    AppStore.instance.setPref('sessions.grouping', mode);
    this.refreshDrawerData();
  }

  private setSortBaseMode(mode: string): void {
    this.sortBase = mode;
    AppStore.instance.setPref('sessions.sort', this.effectiveSortPrefValue());
    AppStore.instance.setBoolPref('sessions.newestFirst', this.newestFirst);
    this.refreshDrawerData();
  }

  private setSortNewestFirst(newest: boolean): void {
    this.newestFirst = newest;
    AppStore.instance.setPref('sessions.sort', this.effectiveSortPrefValue());
    AppStore.instance.setBoolPref('sessions.newestFirst', this.newestFirst);
    this.refreshDrawerData();
  }

  private toggleDrawerMetadata(): void {
    const next: boolean = !this.showMetadata;
    this.showMetadata = next;
    AppStore.instance.setBoolPref('sessions.drawerMetadata', next);
    this.refreshDrawerData();
  }

  private toggleNestSubtasks(): void {
    const next: boolean = !this.nestSubtasks;
    this.nestSubtasks = next;
    AppStore.instance.setBoolPref('sessions.nest', next);
    this.refreshDrawerData();
  }

  private toggleShowArchived(): void {
    const next: boolean = !this.showArchived;
    this.showArchived = next;
    AppStore.instance.setBoolPref('sessions.showArchived', next);
    this.refreshDrawerData();
  }

  private sortLabel(id: string): string {
    if (id === 'created') return L('Created');
    if (id === 'updated') return L('Last Active');
    return this.grouping === 'status'
      ? L('Default (In Progress by Created)')
      : L('Default (by Last Active)');
  }

  // The engine's lists are not watched: reading the world has them drawn again with each change of it.
  private sessionSections(): Array<SessionSectionDto> {
    const eng = AppStore.instance.getEngine();
    if (eng === null) {
      this.cachedSections = [];
      this.cachedSectionsWorldRef = this.world;
      this.cachedSectionsStamp = '';
      return this.cachedSections;
    }
    const sortVal: string = this.effectiveSortPrefValue();
    const stamp: string =
      `${this.grouping}|${sortVal}|${this.newestFirst}|${this.nestSubtasks}|${this.showArchived}|` +
      `${JSON.stringify(this.sectionLimits)}|${this.expandedParents.join(',')}|${this.selectedSessionId}`;
    if (this.cachedSectionsWorldRef === this.world && this.cachedSectionsStamp === stamp) {
      return this.cachedSections;
    }
    const opts: SessionListOptionsDto = {
      sectionLimits: this.sectionLimits,
      sectionOrder: AppStore.instance.sessionOrders(),
      grouping: this.grouping,
      sort: sortVal,
      sortMode: sortVal,
      newestFirst: this.newestFirst,
      nest: this.nestSubtasks,
      showArchived: this.showArchived,
    };
    this.cachedSections = eng.getSessionSections(
      opts,
      [],
      this.expandedParents,
      this.selectedSessionId
    );
    this.cachedSectionsWorldRef = this.world;
    this.cachedSectionsStamp = stamp;
    return this.cachedSections;
  }

  private refreshDrawerData(): void {
    const secs = this.sessionSections();
    this.drawerSectionCount = secs.length;
    const flat: Array<DrawerFlatItem> = [];
    const darkFlag = this.palette.isDark ? '1' : '0';
    for (let s = 0; s < secs.length; s++) {
      const sec = secs[s];
      const open = this.isSectionOpen(sec.id);
      flat.push({
        kind: 'secHeader',
        id: `sec-hdr:${sec.id}`,
        sig:
          `${sec.title}|${open ? 1 : 0}|${sec.urgentMark}|${sec.canStartScoped ? 1 : 0}|` +
          `${this.isMachineSectionOnline(sec) ? 1 : 0}|${darkFlag}`,
        ver: 0,
        section: sec,
      });
      if (!open) continue;
      if (sec.rows.length === 0) {
        flat.push({
          kind: 'secEmpty',
          id: `sec-empty:${sec.id}`,
          sig: darkFlag,
          ver: 0,
          section: sec,
        });
      } else {
        for (let r = 0; r < sec.rows.length; r++) {
          const row = sec.rows[r];
          flat.push({
            kind: 'row',
            id: `row:${sec.id}:${row.sessionId}`,
            sig:
              `${row.title}|${row.subtitle}|${row.timeText}|${row.status}|${row.unread ? 1 : 0}|` +
              `${row.pinned ? 1 : 0}|${row.indentLevel}|${row.childCount}|${row.moreChildrenAfter ?? 0}|` +
              `${row.collapsedMark}|${row.gitMark}|${row.gitPrState}|${JSON.stringify(row.pullRequests)}|${row.cloud}|${row.pendingProposals}|` +
              `${row.isFailed ? 1 : 0}|${row.isActive ? 1 : 0}|${this.isMachineOffline(row.machineId) ? 1 : 0}|` +
              `${this.showMetadata ? 1 : 0}|${this.nestSubtasks ? 1 : 0}|` +
              `${this.isParentTreeShut(row.sessionId) ? 1 : 0}|` +
              `${this.selectedSessionId === row.sessionId ? 1 : 0}|` +
              `${this.checkingArchiveId === row.sessionId ? 1 : 0}|${darkFlag}`,
            ver: 0,
            section: sec,
            row,
          });
        }
      }
      if (sec.hiddenCount > 0) {
        flat.push({
          kind: 'secMore',
          id: `sec-more:${sec.id}`,
          sig: `${sec.hiddenCount}|${darkFlag}`,
          ver: 0,
          section: sec,
        });
      }
    }
    this.drawerDataSource.sync(flat);
    this.reportVisibleSessions();
  }

  private visibleStart: number = 0;
  private visibleEnd: number = -1;

  private reportVisibleSessions(): void {
    const ids: string[] = [];
    for (let i = this.visibleStart; i <= this.visibleEnd && i < this.drawerDataSource.totalCount(); i++) {
      const row = this.drawerDataSource.getData(i)?.row;
      if (row !== undefined) ids.push(row.sessionId);
    }
    AppStore.instance.getEngine()?.setVisibleSessions(ids);
  }

  /** What others share with the owner, where there is something: none or one of it, for ForEach to follow. */
  private sharedWithMe(): Array<SharingOverviewDto> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || !this.world.loaded) {
      return [];
    }
    const ov: SharingOverviewDto = eng.getSharingOverview();
    return ov.sharedWithMe.length === 0 && ov.pendingAccepted.length === 0 ? [] : [ov];
  }

  private isSectionOpen(sectionKey: string): boolean {
    return this.collapsedSections.indexOf(sectionKey) < 0;
  }

  private toggleSectionCollapsed(id: string): void {
    const folds = this.collapsedSections.includes(id)
      ? this.collapsedSections.filter((key: string) => key !== id)
      : this.collapsedSections.concat([id]);
    AppStore.instance.saveSessionFolds('collapsed', folds);
  }

  private expandSectionMore(sec: SessionSectionDto): void {
    this.sectionLimits[sec.id] = (this.sectionLimits[sec.id] ?? SECTION_INITIAL_LIMIT) + SECTION_EXPAND_STEP;
    this.refreshDrawerData();
    if (sec.hiddenCount <= SECTION_EXPAND_STEP && this.world.hasMoreSessions) this.handleLoadOlderSessions();
  }

  private isParentTreeShut(sessionId: string): boolean {
    return this.expandedParents.indexOf(`collapsed:${sessionId}`) >= 0;
  }

  private toggleParentTree(sessionId: string): void {
    const tag: string = `collapsed:${sessionId}`;
    const idx: number = this.expandedParents.indexOf(tag);
    if (idx >= 0) {
      const next: Array<string> = [];
      for (let i: number = 0; i < this.expandedParents.length; i++) {
        if (i !== idx) {
          next.push(this.expandedParents[i]);
        }
      }
      this.expandedParents = next;
    } else {
      const next: Array<string> = [];
      for (let i: number = 0; i < this.expandedParents.length; i++) {
        if (this.expandedParents[i] !== sessionId) {
          next.push(this.expandedParents[i]);
        }
      }
      next.push(tag);
      this.expandedParents = next;
    }
    AppStore.instance.saveSessionFolds('parents', this.expandedParents);
  }

  private expandParentChildren(sessionId: string): void {
    if (this.expandedParents.indexOf(sessionId) < 0) {
      this.expandedParents = this.expandedParents.concat([sessionId]);
      AppStore.instance.saveSessionFolds('parents', this.expandedParents);
    }
  }

  private async handleLoadOlderSessions(): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.loadingOlder) {
      return;
    }
    this.loadingOlder = true;
    try {
      await eng.loadOlderSessions();
    } catch {
      // Best-effort older page load
    } finally {
      this.loadingOlder = false;
    }
  }

  private openTreeRow(row: SessionTreeRowDto): void {
    AppStore.instance.openSessionById(row.sessionId, row.machineId, true);
  }

  private isMachineOffline(machineId: string): boolean {
    for (let i: number = 0; i < this.world.machines.length; i++) {
      if (this.world.machines[i].machineId === machineId) {
        return !this.world.machines[i].online && !this.world.machines[i].local;
      }
    }
    return true;
  }

  private urgentDotColor(mark: string): string {
    if (mark === 'waiting') return this.palette.indicatorOrange;
    if (mark === 'failed') return this.palette.danger;
    if (mark === 'unread') return this.palette.brandAccent;
    return this.palette.brandAccent;
  }

  private findMachineById(machineId: string): MachineDto | null {
    for (let i: number = 0; i < this.world.machines.length; i++) {
      if (this.world.machines[i].machineId === machineId) {
        return this.world.machines[i];
      }
    }
    return null;
  }

  private machinePlatformForSection(sec: SessionSectionDto): string {
    const m: MachineDto | null = this.findMachineById(sec.key);
    return m !== null && m.platform.length > 0 ? m.platform : 'macos';
  }

  private isMachineSectionOnline(sec: SessionSectionDto): boolean {
    const m: MachineDto | null = this.findMachineById(sec.key);
    return m !== null ? m.online || m.local : false;
  }

  // The row's one Git mark: the delivered-code mark iOS MenuSessionRow draws from Session.gitMark.
  private rowGitGlyphState(row: SessionTreeRowDto): string {
    return gitMarkGlyphState(row.gitMark);
  }

  private rowGitGlyphColor(row: SessionTreeRowDto): string {
    return gitMarkTone(row.gitMark, this.palette);
  }

  private sharedItemSubtitle(item: SharedWithMeItemDto): string {
    const parts: Array<string> = [];
    if (item.sharerName.trim().length > 0) {
      parts.push(item.sharerName.trim());
    }
    if (item.projectId.trim().length > 0) {
      parts.push(
        item.projectId === SCRATCH_PROJECT ? L('Temporary Workspace') : item.projectId.trim()
      );
    }
    if (!item.online) {
      parts.push(L('Offline'));
    }
    return parts.join(' · ');
  }

  private async toggleRowPin(row: SessionTreeRowDto): Promise<void> {
    this.actionMenuRow = null;
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    try {
      await eng.setSessionPinned(row.machineId, row.sessionId, !row.pinned);
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    }
  }

  private openRenameDialog(row: SessionTreeRowDto): void {
    this.actionMenuRow = null;
    this.renameDraftTitle = row.title;
    this.renameModalRow = row;
  }

  private async submitRenameRow(): Promise<void> {
    const target: SessionTreeRowDto | null = this.renameModalRow;
    const nextTitle: string = this.renameDraftTitle.trim();
    this.renameModalRow = null;
    if (target === null || nextTitle.length === 0 || nextTitle === target.title) {
      return;
    }
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    try {
      await eng.updateSessionConfig(target.machineId, target.sessionId, nextTitle);
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    }
  }

  private async handleArchiveRequest(row: SessionTreeRowDto): Promise<void> {
    this.actionMenuRow = null;
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;

    if (row.status === 'archived') {
      try {
        await eng.archiveSessionTree(row.machineId, row.sessionId, false, 0, []);
        AppStore.instance.showToast(L('Unarchived “%@”', row.title));
      } catch (err) {
        AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
      }
      return;
    }

    if (!row.isArchivable && row.isActive) {
      return;
    }

    this.checkingArchiveId = row.sessionId;
    try {
      const check: ArchiveCheckResultDto = await eng.checkSessionArchive(row.machineId, row.sessionId);
      this.checkingArchiveId = '';
      const childCount = Math.max(row.childCount, check.childCount);
      if (check.uncommittedFiles > 0 || check.localFiles.length > 0 || check.childCount > 0 || row.childCount > 0) {
        const dlg: DrawerArchiveDialogState = {
          row: row,
          check: check,
        };
        this.archiveDialog = dlg;
        return;
      }
      await this.executeArchive(row, [], childCount, false);
    } catch (err) {
      this.checkingArchiveId = '';
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    }
  }

  private async executeArchive(row: SessionTreeRowDto, deleteFiles: Array<string>, childCount: number = 0, keeps: boolean = false): Promise<void> {
    this.archiveDialog = null;
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    const title = row.title;
    const resolvedChildCount = Math.max(childCount, row.childCount);
    try {
      const applied = await eng.archiveSessionTree(row.machineId, row.sessionId, true, 6, deleteFiles);
      const targetMachineId: string = row.machineId;
      const targetSessionId: string = row.sessionId;
      const undo = () => {
        const liveEng = AppStore.instance.getEngine();
        if (liveEng !== null) {
          liveEng.archiveSessionTree(targetMachineId, targetSessionId, false, 0, []);
        }
      };
      AppStore.instance.showToast(archiveToastText(title, true, resolvedChildCount, keeps), undo);
      if (applied === 'workspace_kept') {
        AppStore.instance.showToast(archiveKeptToastText(title, resolvedChildCount), undo);
      }
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    }
  }

  private async confirmDeleteSession(row: SessionTreeRowDto): Promise<void> {
    this.deleteConfirmRow = null;
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    try {
      await eng.deleteSession(row.machineId, row.sessionId);
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    }
  }

  build() {
    Stack({ alignContent: Alignment.BottomStart }) {
      Column() {
        // Top row: Hermesh Mark + Wordmark + 44x44 Search button (+ 44x44 Collapse button on wide screens)
        Row({ space: 8 }) {
          Row({ space: 9.24 }) {
            Stack({ alignContent: Alignment.Center }) {
              HermeshMarkView({ sizeVp: 22 * 104 / 86, isDark: this.palette.isDark })
            }
            .width(22)
            .height(22)
            Image($rawfile('icons/brand_wordmark.svg'))
              .width(86.5)
              .height(15.44)
              .margin({ top: 4.25 })
              .fillColor(this.palette.ink)
              .objectFit(ImageFit.Contain)
          }
          .alignItems(VerticalAlign.Top)

          Blank()

          Button({ type: ButtonType.Circle, stateEffect: true }) {
            HermeshSymbol({
              name: 'magnifyingglass',
              sizeVp: 18,
              color: this.palette.ink,
            })
          }
          .padding(0)
          .width(44)
          .height(44)
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(this.palette.surfaceElevated)
          .border({ width: 0.5, color: this.palette.border })
          .accessibilityText(L('Search'))
          .onClick(() => {
            this.openSearchSheet();
          })

          if (this.wideLayout) {
            Button({ type: ButtonType.Circle, stateEffect: true }) {
              HermeshSymbol({
                name: 'sidebar.left',
                sizeVp: 18,
                color: this.palette.ink,
              })
            }
            .padding(0)
            .width(44)
            .height(44)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surfaceElevated)
            .border({ width: 0.5, color: this.palette.border })
            .onClick(() => {
              if (this.sidebarExpanded) {
                AppStore.instance.setMenuRail(true);
              } else {
                AppStore.instance.setDrawerOpen(false);
              }
            })
          }
        }
        .width('100%')
        .padding({ left: 24, right: 16, top: this.topInsetVp + 8, bottom: 14 })

        // Main virtualized scrollable navigation & sessions list
        List({ space: 0 }) {
          ListItem() {
            Column({ space: 2 }) {
              // Root rows: New (hidden in wide side-by-side mode where '+' lives on bottom-right footer), Her
              if (!this.sidebarExpanded) {
              Row() {
                Button({ type: ButtonType.Capsule, stateEffect: true }) {
                  Row({ space: 12 }) {
                    Row() {
                      HermeshSymbol({
                        name: 'plus',
                        sizeVp: 18,
                        color: this.palette.ink,
                      })
                    }
                    .width(28)
                    .justifyContent(FlexAlign.Center)

                    Text(L('New'))
                      .fontSize(16)
                      .fontWeight(FontWeight.Regular)
                      .fontColor(this.palette.ink)
                      .layoutWeight(1)
                  }
                  .width('100%')
                }
                .width('100%')
                .height(48)
                .padding({ left: 16, right: 16 })
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor(
                  this.rootName === 'NewSession' && this.routeDepth === 0
                    ? this.palette.surfaceElevated
                    : Color.Transparent
                )
                .accessibilitySelected(this.rootName === 'NewSession' && this.routeDepth === 0)
                .onClick(() => {
                  AppStore.instance.openRoot('NewSession');
                })
              }
              .width('100%')
              .padding({ left: 10, right: 10 })
            }

            // Her root row (HerSmallCatView + brandAccent unread badge)
            Row() {
              Button({ type: ButtonType.Capsule, stateEffect: true }) {
                Row({ space: 12 }) {
                  Row() {
                    HerSmallCatView({ sizeVp: 20, filled: true })
                  }
                  .width(28)
                  .justifyContent(FlexAlign.Center)

                  Text('Her')
                    .fontSize(16)
                    .fontWeight(FontWeight.Regular)
                    .fontColor(this.palette.ink)
                    .layoutWeight(1)

                  if (!hasAnyHerMachine(this.world)) {
                    Text(L('Not on'))
                      .fontSize(12.5)
                      .fontColor(this.palette.inkSecondary)
                  } else if (this.herUnreadCount > 0) {
                    Badge({
                      count: this.herUnreadCount,
                      maxCount: 99,
                      position: BadgePosition.Right,
                      style: {
                        color: this.palette.fixedLight,
                        fontSize: 11,
                        badgeSize: 18,
                        badgeColor: this.palette.brandAccent,
                      },
                    }) {
                      Row().width(1).height(18)
                    }
                    .margin({ right: 18 })
                  }
                }
                .width('100%')
              }
              .width('100%')
              .height(48)
              .padding({ left: 16, right: 16 })
              .buttonStyle(ButtonStyleMode.NORMAL)
              .backgroundColor(
                this.rootName === 'Her' && this.routeDepth === 0
                  ? this.palette.surfaceElevated
                  : Color.Transparent
              )
              .accessibilitySelected(this.rootName === 'Her' && this.routeDepth === 0)
              .onClick(() => {
                AppStore.instance.openRoot('Her');
              })
            }
            .width('100%')
            .padding({ left: 10, right: 10 })

            // Sessions heading + plain borderless/backgroundless View Options button in inkSecondary
            Row() {
              Text(L('Sessions'))
                .fontSize(12.5)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.inkSecondary)
                .layoutWeight(1)

              Button({ type: ButtonType.Circle, stateEffect: true }) {
                HermeshSymbol({
                  name: 'arrow.up.arrow.down',
                  sizeVp: 15,
                  color: this.viewMenuOpen ? this.palette.brandAccent : this.palette.inkSecondary,
                })
              }
              .buttonStyle(ButtonStyleMode.TEXTUAL)
              .backgroundColor(Color.Transparent)
              .padding(0)
              .width(44)
              .height(44)
              .accessibilityText(L('View Options'))
              .onClick(() => {
                this.viewMenuOpen = !this.viewMenuOpen;
                this.accountMenuOpen = false;
              })
              .bindPopup(this.viewMenuOpen, {
                builder: () => {
                  this.renderViewOptionsPanel();
                },
                placement: Placement.BottomRight,
                popupColor: this.palette.menu,
                backgroundBlurStyle: BlurStyle.NONE,
                enableArrow: false,
                mask: true,
                autoCancel: true,
                radius: 16,
                targetSpace: 6,
                shadow: this.palette.isDark
                  ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
                  : { radius: 22, color: 'rgba(0, 0, 0, 0.22)', offsetX: 0, offsetY: 6 },
                onStateChange: (e) => {
                  if (!e.isVisible && this.viewMenuOpen) {
                    this.viewMenuOpen = false;
                  }
                },
              })
            }
            .width('100%')
            .padding({ left: 26, right: 14, top: 4 })
            }
            .width('100%')
          }

          // Virtualized grouped & nested session rows
          LazyForEach(
            this.drawerDataSource,
            (item: DrawerFlatItem) => {
              ListItem() {
                if (item.kind === 'secHeader' && item.section !== undefined) {
                  Column({ space: 2 }) {
                    this.renderSessionSectionHeader(item.section)
                    if (item.section.grouping === 'machine' && this.isSectionOpen(item.section.id)) {
                      ForEach(
                        AppStore.instance.incomingMigrationsFor(item.section.key),
                        (job: SessionMigrationJobState) => {
                          this.renderIncomingMigrationRow(job)
                        },
                        (job: SessionMigrationJobState) => `dmig-${job.sourceSessionId}-${job.phase}-${job.progressPercent}`
                      )
                    }
                  }
                  .width('100%')
                } else if (item.kind === 'secEmpty') {
                  Text(item.section?.grouping === 'machine'
                    ? L('No tasks yet · Drop a task here to move it')
                    : L('None right now'))
                    .fontSize(13)
                    .fontColor(this.palette.inkTertiary)
                    .padding({ left: 26, right: 16, top: 6, bottom: 6 })
                    .width('100%')
                    .onDrop(() => {
                      if (item.section?.grouping === 'machine') this.dropRow(item.section, '');
                    })
                } else if (item.kind === 'row' && item.row !== undefined) {
                  Column({ space: 0 }) {
                    this.renderSessionTreeRow(item.section!, item.row)
                    if (item.row.moreChildrenAfter) {
                      this.renderShowMoreRow(item.row.moreChildrenAfter, true, () => {
                        this.expandParentChildren(item.row!.parentSessionId);
                      })
                    }
                  }
                  .width('100%')
                  .padding({ left: item.row.indentLevel > 0 ? 28 : 10, right: 10 })
                } else if (item.kind === 'secMore' && item.section !== undefined) {
                  this.renderShowMoreRow(item.section.hiddenCount, false, () => {
                    this.expandSectionMore(item.section!);
                  })
                }
              }
            },
            (item: DrawerFlatItem) => `${item.id}#${item.ver}`
          )

          ListItem() {
            Column({ space: 2 }) {
              // Shared with Me section
              ForEach(
                this.sharedWithMe(),
                (ov: SharingOverviewDto) => {
                  this.renderSharedWithMeSection(ov)
                },
                (ov: SharingOverviewDto) => JSON.stringify([ov.sharedWithMe, ov.pendingAccepted])
              )

              // Empty / Older sessions footer
              this.renderSessionsFooter()
            }
            .width('100%')
          }
        }
        .width('100%')
        .layoutWeight(1)
        .contentEndOffset(this.bottomOverlayHeight)
        .cachedCount(6)
        .onScrollIndex((first: number, last: number) => {
          // The first ListItem holds navigation above the lazy session rows.
          this.visibleStart = Math.max(0, first - 1);
          this.visibleEnd = last - 1;
          this.reportVisibleSessions();
        })
        .scrollBar(BarState.Off)
        .onScrollStart(() => AppStore.instance.dismissKeyboard())
        .onReachEnd(() => {
          if (this.world.hasMoreSessions && !this.cachedSections.some((sec: SessionSectionDto) => sec.hiddenCount > 0)) {
            this.handleLoadOlderSessions();
          }
        })
      }
      .width('100%')
      .height('100%')

      sidebarBottomFade(this.drawerBgHex(), this.bottomInsetVp)
      Column() {
        RemindersView({ palette: this.palette })

        Row() {
          Row() {
            AccountAvatarBadgeView({ world: this.world, sizeVp: 44, palette: this.palette })
          }
          .width(44)
          .height(44)
          .borderRadius(22)
          .focusable(true)
          .accessibilityRole(AccessibilityRoleType.BUTTON)
          .backgroundColor(Color.Transparent)
          .accessibilityText(L('Settings'))
          .onClick(() => {
            this.accountMenuOpen = !this.accountMenuOpen;
            this.viewMenuOpen = false;
          })
          .bindPopup(this.accountMenuOpen, {
            builder: () => {
              this.renderAccountPopupMenu();
            },
            placement: Placement.TopLeft,
            popupColor: this.palette.menu,
            backgroundBlurStyle: BlurStyle.NONE,
            enableArrow: false,
            mask: true,
            autoCancel: true,
            radius: 16,
            targetSpace: 8,
            shadow: this.palette.isDark
              ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
              : { radius: 20, color: 'rgba(0, 0, 0, 0.20)', offsetX: 0, offsetY: 6 },
            onStateChange: (e) => {
              if (!e.isVisible && this.accountMenuOpen) {
                this.accountMenuOpen = false;
              }
            },
          })

          Blank().hitTestBehavior(HitTestMode.None)

          if (this.sidebarExpanded) {
            Button({ type: ButtonType.Circle, stateEffect: true }) {
              HermeshSymbol({
                name: 'plus',
                sizeVp: 19,
                color:
                  this.rootName === 'NewSession' && this.routeDepth === 0
                    ? this.palette.brandAccent
                    : this.palette.ink,
                strokeWidth: 2.0,
              })
            }
            .padding(0)
            .width(44)
            .height(44)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surfaceElevated)
            .border({ width: 0.5, color: this.palette.border })
            .accessibilityText(L('New'))
            .onClick(() => {
              AppStore.instance.openRoot('NewSession');
            })
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 8, bottom: Math.max(10, this.bottomInsetVp) })
        .hitTestBehavior(HitTestMode.None)
      }
      .width('100%')
      .hitTestBehavior(HitTestMode.None)
      .onSizeChange((_old: SizeOptions, size: SizeOptions) => {
        this.bottomOverlayHeight = Number(size.height);
      })

      if (this.actionMenuRow !== null) {
        SessionActions({
          actionMenuRow: this.actionMenuRow, palette: this.palette,
          onClose: () => { this.actionMenuRow = null; },
          onAction: (id: string) => { this.handleRowActionSpecTap(id); },
        })
      }

      if (this.archiveDialog !== null) {
        ArchiveConfirmModal({
          title: this.archiveDialog.row.title, childCount: this.archiveDialog.row.childCount,
          check: this.archiveDialog.check, palette: this.palette,
          onClose: () => { this.archiveDialog = null; },
          onConfirm: (files: string[]) => {
            if (this.archiveDialog !== null) {
              const dlg = this.archiveDialog;
              this.executeArchive(
                dlg.row,
                files,
                Math.max(dlg.row.childCount, dlg.check.childCount),
                dlg.check.localFiles.length > 0 && files.length === 0
              );
            }
          },
        })
      }

      if (this.deleteConfirmRow !== null) {
        this.renderDrawerDeleteConfirmModal(this.deleteConfirmRow!)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.drawerBgHex())
    .bindSheet(this.renameModalRow !== null, this.renderDrawerRenameSheet(), {
      preferType: SheetType.CENTER,
      height: SheetSize.FIT_CONTENT,
      dragBar: false,
      showClose: false,
      backgroundColor: this.palette.surface,
      systemMaterial: hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THICK, false),
      onWillDismiss: (action: DismissSheetAction) => {
        this.renameModalRow = null;
        action.dismiss();
      },
    })
  }

  @Builder
  renderViewOptionsPanel() {
    Scroll() {
      Column({ space: 10 }) {
        Text(L('View Options'))
          .fontSize(12)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.inkSecondary)

        // Group options
        Text(L('Group'))
          .fontSize(11.5)
          .fontColor(this.palette.inkTertiary)
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(
            SESSION_GROUP_SPECS,
            (g: StringChoiceSpec) => {
              Button({ type: ButtonType.Capsule, stateEffect: true }) {
                Text(L(g.labelKey))
                  .fontSize(12)
                  .fontWeight(this.grouping === g.id ? FontWeight.Bold : FontWeight.Regular)
                  .fontColor(this.grouping === g.id ? this.palette.fixedLight : this.palette.ink)
              }
              .height(28)
              .buttonStyle(ButtonStyleMode.NORMAL)
              .backgroundColor(
                this.grouping === g.id ? this.palette.brandAccent : this.palette.surfaceElevated
              )
              .border({
                width: 0.5,
                color: this.grouping === g.id ? this.palette.brandAccent : this.palette.border,
              })
              .padding({ left: 10, right: 10 })
              .margin({ right: 6, bottom: 6 })
              .accessibilitySelected(this.grouping === g.id)
              .onClick(() => {
                this.setGroupingMode(g.id);
              })
            },
            (g: StringChoiceSpec) => `grp-${g.id}-${this.grouping}`
          )
        }

        // Sort By options
        Text(L('Sort By'))
          .fontSize(11.5)
          .fontColor(this.palette.inkTertiary)
        Column({ space: 2 }) {
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Row() {
              Text(this.sortLabel('default'))
                .fontSize(13)
                .fontColor(this.palette.ink)
                .layoutWeight(1)
              if (this.sortBase === 'default') {
                HermeshSymbol({
                  name: 'checkmark',
                  sizeVp: 14,
                  color: this.palette.brandAccent,
                  strokeWidth: 2.2,
                })
              }
            }
            .width('100%')
          }
          .borderRadius(0)
          .buttonStyle(ButtonStyleMode.TEXTUAL)
          .backgroundColor(Color.Transparent)
          .padding(0)
          .width('100%')
          .height(30)
          .accessibilitySelected(this.sortBase === 'default')
          .onClick(() => {
            this.setSortBaseMode('default');
          })

          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Row() {
              Text(this.sortLabel('created'))
                .fontSize(13)
                .fontColor(this.palette.ink)
                .layoutWeight(1)
              if (this.sortBase === 'created') {
                HermeshSymbol({
                  name: 'checkmark',
                  sizeVp: 14,
                  color: this.palette.brandAccent,
                  strokeWidth: 2.2,
                })
              }
            }
            .width('100%')
          }
          .borderRadius(0)
          .buttonStyle(ButtonStyleMode.TEXTUAL)
          .backgroundColor(Color.Transparent)
          .padding(0)
          .width('100%')
          .height(30)
          .accessibilitySelected(this.sortBase === 'created')
          .onClick(() => {
            this.setSortBaseMode('created');
          })

          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Row() {
              Text(this.sortLabel('updated'))
                .fontSize(13)
                .fontColor(this.palette.ink)
                .layoutWeight(1)
              if (this.sortBase === 'updated') {
                HermeshSymbol({
                  name: 'checkmark',
                  sizeVp: 14,
                  color: this.palette.brandAccent,
                  strokeWidth: 2.2,
                })
              }
            }
            .width('100%')
          }
          .borderRadius(0)
          .buttonStyle(ButtonStyleMode.TEXTUAL)
          .backgroundColor(Color.Transparent)
          .padding(0)
          .width('100%')
          .height(30)
          .accessibilitySelected(this.sortBase === 'updated')
          .onClick(() => {
            this.setSortBaseMode('updated');
          })
        }

        // Order options (Newest First / Oldest First via *_asc suffix)
        Text(L('Order'))
          .fontSize(11.5)
          .fontColor(this.palette.inkTertiary)
        Column({ space: 2 }) {
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Row() {
              Text(L('Newest First'))
                .fontSize(13)
                .fontColor(this.palette.ink)
                .layoutWeight(1)
              if (this.newestFirst) {
                HermeshSymbol({
                  name: 'checkmark',
                  sizeVp: 14,
                  color: this.palette.brandAccent,
                  strokeWidth: 2.2,
                })
              }
            }
            .width('100%')
          }
          .borderRadius(0)
          .buttonStyle(ButtonStyleMode.TEXTUAL)
          .backgroundColor(Color.Transparent)
          .padding(0)
          .width('100%')
          .height(30)
          .accessibilitySelected(this.newestFirst)
          .onClick(() => {
            this.setSortNewestFirst(true);
          })

          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Row() {
              Text(L('Oldest First'))
                .fontSize(13)
                .fontColor(this.palette.ink)
                .layoutWeight(1)
              if (!this.newestFirst) {
                HermeshSymbol({
                  name: 'checkmark',
                  sizeVp: 14,
                  color: this.palette.brandAccent,
                  strokeWidth: 2.2,
                })
              }
            }
            .width('100%')
          }
          .borderRadius(0)
          .buttonStyle(ButtonStyleMode.TEXTUAL)
          .backgroundColor(Color.Transparent)
          .padding(0)
          .width('100%')
          .height(30)
          .accessibilitySelected(!this.newestFirst)
          .onClick(() => {
            this.setSortNewestFirst(false);
          })

          if (AppStore.instance.hasCustomSessionOrder()) {
            Divider().strokeWidth(0.5).color(this.palette.border)

            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Row() {
                Text(L('Reset Custom Order'))
                  .fontSize(13)
                  .fontColor(this.palette.brandAccent)
                  .layoutWeight(1)
              }
              .width('100%')
            }
            .borderRadius(0)
            .buttonStyle(ButtonStyleMode.TEXTUAL)
            .backgroundColor(Color.Transparent)
            .padding(0)
            .width('100%')
            .height(30)
            .onClick(() => {
              AppStore.instance.resetCustomSessionOrder();
              this.refreshDrawerData();
            })
          }
        }

        Divider().strokeWidth(0.5).color(this.palette.border)

        // Show options (Metadata default false, Nest subtasks, Show Archived)
        Text(L('Show'))
          .fontSize(11.5)
          .fontColor(this.palette.inkTertiary)

        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Row() {
            Text(L('Metadata'))
              .fontSize(13)
              .fontColor(this.palette.ink)
              .layoutWeight(1)
            if (this.showMetadata) {
              HermeshSymbol({
                name: 'checkmark',
                sizeVp: 14,
                color: this.palette.brandAccent,
                strokeWidth: 2.2,
              })
            }
          }
          .width('100%')
        }
        .borderRadius(0)
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .backgroundColor(Color.Transparent)
        .padding(0)
        .width('100%')
        .height(30)
        .accessibilitySelected(this.showMetadata)
        .onClick(() => {
          this.toggleDrawerMetadata();
        })

        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Row() {
            Text(L('Nest subtasks'))
              .fontSize(13)
              .fontColor(this.palette.ink)
              .layoutWeight(1)
            if (this.nestSubtasks) {
              HermeshSymbol({
                name: 'checkmark',
                sizeVp: 14,
                color: this.palette.brandAccent,
                strokeWidth: 2.2,
              })
            }
          }
          .width('100%')
        }
        .borderRadius(0)
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .backgroundColor(Color.Transparent)
        .padding(0)
        .width('100%')
        .height(30)
        .accessibilitySelected(this.nestSubtasks)
        .onClick(() => {
          this.toggleNestSubtasks();
        })

        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Row() {
            Text(L('Show Archived'))
              .fontSize(13)
              .fontColor(this.palette.ink)
              .layoutWeight(1)
            if (this.showArchived) {
              HermeshSymbol({
                name: 'checkmark',
                sizeVp: 14,
                color: this.palette.brandAccent,
                strokeWidth: 2.2,
              })
            }
          }
          .width('100%')
        }
        .borderRadius(0)
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .backgroundColor(Color.Transparent)
        .padding(0)
        .width('100%')
        .height(30)
        .accessibilitySelected(this.showArchived)
        .onClick(() => {
          this.toggleShowArchived();
        })
      }
      .width('100%')
      .padding(14)
      .alignItems(HorizontalAlign.Start)
    }
    .width(276)
    .constraintSize({ maxHeight: 420 })
    .scrollBar(BarState.Off)
    .borderRadius(16)
    .border({ width: 0.5, color: this.palette.border })
  }

  private draggedSession: string = '';
  @State dragHoverKey: string = '';
  @State dragHoverBlocked: boolean = false;

  private updateDragHover(key: string, targetMachineId: string = ''): void {
    this.dragHoverKey = key;
    if (targetMachineId.length > 0 && this.draggedSession.length > 0) {
      const eng = AppStore.instance.getEngine();
      const pre = eng !== null ? eng.preflightSessionMigration(this.draggedSession, targetMachineId) : null;
      this.dragHoverBlocked = pre !== null && pre.level === 'blocked';
    } else {
      this.dragHoverBlocked = false;
    }
  }

  private clearDragHover(key: string): void {
    if (this.dragHoverKey === key) {
      this.dragHoverKey = '';
      this.dragHoverBlocked = false;
    }
  }

  private rowMigrationJob(sessionId: string): SessionMigrationJobState | null {
    const job = AppStore.instance.migrationJobFor(sessionId);
    if (job === null || job.phase === 'completed' || job.phase === 'cancelled') return null;
    return job;
  }

  private migrationSourceTitle(sessionId: string): string {
    const found = this.world.sessions.find((s: SessionCardDto) => s.sessionId === sessionId);
    return found !== undefined && found.title.length > 0 ? found.title : L('Session');
  }

  @Builder
  renderIncomingMigrationRow(job: SessionMigrationJobState) {
    Row({ space: 8 }) {
      LoadingProgress()
        .width(14)
        .height(14)
        .color(this.palette.brandAccent)
      Column({ space: 2 }) {
        Text(this.migrationSourceTitle(job.sourceSessionId))
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette.ink)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(
          job.progressPercent > 0
            ? `${L('Moving here…')} ${Math.round(job.progressPercent)}%`
            : L('Moving here…')
        )
          .fontSize(11.5)
          .fontColor(this.palette.brandAccent)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({ left: 26, right: 16, top: 8, bottom: 8 })
    .opacity(0.85)
  }

  private dropRow(sec: SessionSectionDto, target: string): void {
    AppStore.instance.dropSession(this.draggedSession, sec, target);
    this.draggedSession = '';
    this.dragHoverKey = '';
    this.dragHoverBlocked = false;
    this.cachedSectionsStamp = ''; this.refreshDrawerData();
  }

  private sectionMachine(sec: SessionSectionDto): MachineDto | undefined {
    return AppStore.instance.world.machines.find((m: MachineDto) =>
      sec.grouping === 'machine' && sec.key === m.machineId);
  }

  @Builder
  renderSessionSectionHeader(sec: SessionSectionDto) {
    // Collapsible header + scoped '+' button
    Row({ space: 6 }) {
        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Row({ space: 5 }) {
            if (sec.grouping === 'machine' && this.findMachineById(sec.key) !== null) {
              EnvironmentBadgeView({
                platform: this.machinePlatformForSection(sec),
                machineName: sec.title,
                online: this.isMachineSectionOnline(sec),
                sizeVp: 16,
                tiled: false,
                showDot: true,
                isDark: this.palette.isDark,
              })
            }

            Text(sec.title)
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.inkSecondary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })

            Row() {
              HermeshSymbol({
                name: 'chevron.down',
                sizeVp: 11,
                color: this.palette.inkTertiary,
                strokeWidth: 2.1,
              })
            }
            .rotate({ angle: this.isSectionOpen(sec.id) ? 0 : -90 })
            .animation({ duration: 180, curve: Curve.FastOutSlowIn })

            if (!this.isSectionOpen(sec.id) && sec.urgentMark.length > 0) {
              Blank()
              if (sec.urgentMark === 'running') {
                RunningWaveDotsView({
                  widthVp: 15,
                  heightVp: 11,
                  dotSizeVp: 3.2,
                  color: this.palette.brandAccent,
                })
              } else {
                Row()
                  .width(8)
                  .height(8)
                  .borderRadius(4)
                  .backgroundColor(this.urgentDotColor(sec.urgentMark))
              }
            }
          }
          .width('100%')
        }
        .borderRadius(8)
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .backgroundColor(Color.Transparent)
        .padding(0)
        .layoutWeight(1)
        .height(32)
        .onClick(() => {
          this.toggleSectionCollapsed(sec.id);
        })

        if (this.sectionMachine(sec)) {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.more')).fontSize(16).fontColor([this.palette.inkSecondary])
        }.width(32).height(32).buttonStyle(ButtonStyleMode.TEXTUAL).backgroundColor(Color.Transparent).accessibilityText(L('More'))
          .bindMenu(MachineMenuItems(this.sectionMachine(sec)!, true, false))
      }
      if (sec.canStartScoped) {
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            HermeshSymbol({
              name: 'plus',
              sizeVp: 13.5,
              color: this.palette.inkSecondary,
              strokeWidth: 2.0,
            })
          }
          .buttonStyle(ButtonStyleMode.TEXTUAL)
          .backgroundColor(Color.Transparent)
          .padding(0)
          .width(32)
          .height(32)
          .borderRadius(16)
          .accessibilityText(L('Add'))
          .onClick(() => {
            AppStore.instance.openRoot(
              'NewSession',
              sec.targetMachineId,
              sec.targetProjectId,
              sec.targetAgent,
              sec.targetAgent === 'her'
            );
          })
        }
      }
      .width('100%')
      .padding({ left: 26, right: 12, top: 8, bottom: 2 })
      .backgroundColor(
        this.dragHoverKey === `sec:${sec.id}`
          ? (this.dragHoverBlocked ? this.palette.warningSoft : this.palette.brandAccentSoft)
          : Color.Transparent
      )
      .borderRadius(12)
      .border({
        width: this.dragHoverKey === `sec:${sec.id}` ? 1.2 : 0,
        color: this.dragHoverBlocked ? this.palette.indicatorOrange : this.palette.brandAccent,
      })
      .onDragEnter(() => {
        if (this.draggedSession.length > 0 && (sec.grouping === 'machine' || sec.grouping === 'pinned')) {
          this.updateDragHover(`sec:${sec.id}`, sec.grouping === 'machine' ? sec.key : '');
        }
      })
      .onDragLeave(() => {
        this.clearDragHover(`sec:${sec.id}`);
      })
      .onDrop(() => {
        this.dropRow(sec, '');
      })
  }

  @Builder
  renderSessionTreeRow(sec: SessionSectionDto, row: SessionTreeRowDto) {
    // The border follows the measured row. A percentage-height child inside
    // the drawer Scroll would make the tree line participate in row sizing.
    Row() {
      // Main session pill (titles flush-left; parent subtask twist chevron on trailing right edge)
      Stack({ alignContent: this.showMetadata ? Alignment.TopEnd : Alignment.End }) {
        Column({ space: 2 }) {
          Row({ space: 8 }) {
            if (row.channelKind.length > 0 && rawfileIconForChannel(row.channelKind).length > 0 && !this.showMetadata) {
              Image($rawfile(rawfileIconForChannel(row.channelKind)))
                .width(row.indentLevel > 0 ? 17 : 19)
                .height(row.indentLevel > 0 ? 17 : 19)
                .objectFit(ImageFit.Contain)
            } else if (row.isHer && !this.showMetadata) {
              HerSmallCatView({ sizeVp: 20, filled: true })
            }

            if (row.status === 'running' || row.titleGenerating) {
              RunningTitleView({ title: row.title, titleSize: row.indentLevel > 0 ? 14 : 15, ink: this.palette.ink,
                accent: this.palette.brandAccent }).layoutWeight(1)
            } else {
              Text(row.title)
                .fontSize(row.indentLevel > 0 ? 14 : 15)
                .fontWeight(row.unread ? FontWeight.Medium : FontWeight.Regular)
                .fontColor(
                  row.status === 'archived' ? this.palette.inkSecondary : this.palette.ink
                )
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)
            }

            if (row.pullRequests.length > 1) {
              Text(`#${row.gitPrNumber > 0 ? row.gitPrNumber : row.pullRequests[0].number} +${row.pullRequests.length - 1}`)
                .fontFamily('monospace')
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.inkSecondary)
                .padding({ left: 5, right: 5, top: 1, bottom: 1 })
                .backgroundColor(this.palette.fill2)
                .borderRadius(999)
            }
            if (row.cloud) {
              HermeshSymbol({ name: 'cloud', sizeVp: 13.5, color: this.palette.inkTertiary })
            }
            if (row.pendingProposals > 0) {
              Text(`${row.pendingProposals}`)
                .fontSize(11)
                .fontWeight(FontWeight.Bold)
                .fontFeature('"tnum" 1')
                .fontColor(this.palette.indicatorOrange)
                .padding({ left: 6, right: 6, top: 1, bottom: 1 })
                .backgroundColor(this.palette.warningSoft)
                .borderRadius(999)
            }

            if (this.checkingArchiveId === row.sessionId) {
              LoadingProgress()
                .width(14)
                .height(14)
                .color(this.palette.inkSecondary)
            } else {
              this.renderRowStatusMark(row)
            }

            if (row.indentLevel === 0 && row.childCount > 0 && this.nestSubtasks) {
              // Reserve trailing width for the right-edge twist chevron button
              Blank().width(18)
            }
          }
          .width('100%')

          if (this.rowMigrationJob(row.sessionId) !== null) {
            Text(
              this.rowMigrationJob(row.sessionId)!.phase === 'failed'
                ? L('Move failed')
                : L('Moving to “%@”…', this.rowMigrationJob(row.sessionId)!.targetMachineName)
            )
              .fontSize(11.5)
              .fontColor(
                this.rowMigrationJob(row.sessionId)!.phase === 'failed'
                  ? this.palette.danger
                  : this.palette.brandAccent
              )
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
          } else if (this.showMetadata) {
            Row({ space: 6 }) {
              if (row.channelKind.length > 0 && rawfileIconForChannel(row.channelKind).length > 0) {
                Image($rawfile(rawfileIconForChannel(row.channelKind)))
                  .width(13.5)
                  .height(13.5)
                  .objectFit(ImageFit.Contain)
              } else if (row.isHer) {
                HerSmallCatView({ sizeVp: 20, filled: true })
              }

              Text(row.subtitle)
                .fontSize(11.5)
                .fontColor(row.isFailed ? this.palette.danger : this.palette.inkSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)

              Text(row.timeText)
                .fontSize(11)
                .fontFeature('"tnum" 1')
                .fontColor(this.palette.inkTertiary)
            }
            .width('100%')
          }
        }
        .width('100%')
        .constraintSize({ minHeight: row.indentLevel > 0 ? 38 : 44 })
        .justifyContent(FlexAlign.Center)
        .padding({
          left: row.indentLevel > 0 ? 12 : 16,
          right: 16,
          top: this.showMetadata ? 7 : 9,
          bottom: this.showMetadata ? 7 : 9,
        })
        .backgroundColor(
          this.selectedSessionId === row.sessionId ? this.palette.surfaceElevated : 'transparent'
        )
        .borderRadius(999)
        .onClick(() => {
          this.openTreeRow(row);
        })
        .bindContextMenu(
          SessionRowContextMenu(row, this.palette, (id: string) => {
            this.actionMenuRow = row;
            this.handleRowActionSpecTap(id);
          }),
          ResponseType.LongPress
        )
        .onMouse((event: MouseEvent) => {
          if (event.button === MouseButton.Right && event.action === MouseAction.Press) {
            this.actionMenuRow = row;
          }
        })

        // Trailing right-edge parent subtask twist chevron
        if (row.indentLevel === 0 && row.childCount > 0 && this.nestSubtasks) {
          Button({ type: ButtonType.Circle, stateEffect: true }) {
            Row() {
              HermeshSymbol({
                name: 'chevron.down',
                sizeVp: 11.5,
                color: this.palette.inkSecondary,
                strokeWidth: 2.1,
              })
            }
            .rotate({ angle: this.isParentTreeShut(row.sessionId) ? -90 : 0 })
            .animation({ duration: 180, curve: Curve.FastOutSlowIn })
          }
          .padding(0)
          .buttonStyle(ButtonStyleMode.TEXTUAL)
          .backgroundColor(Color.Transparent)
          .width(34)
          .height(this.showMetadata ? 38 : 44)
          .onClick(() => {
            this.toggleParentTree(row.sessionId);
          })
        }
      }
      .layoutWeight(1)
    }
    .width('100%')
    .opacity(this.rowMigrationJob(row.sessionId) !== null && this.rowMigrationJob(row.sessionId)!.phase !== 'failed' ? 0.58 : 1.0)
    .border({
      width: {
        left: row.indentLevel > 0 ? 1.5 : 0,
        top: this.dragHoverKey === `row:${sec.id}:${row.sessionId}` ? 2 : 0,
      },
      color: this.dragHoverKey === `row:${sec.id}:${row.sessionId}`
        ? this.palette.brandAccent
        : hexWithAlpha(this.palette.ink, 0.14),
    })
    .padding({ left: row.indentLevel > 0 ? 6.5 : 0 })
    .draggable(!row.indentLevel && row.status !== 'archived')
    .onDragStart((): DragItemInfo => {
      this.draggedSession = row.sessionId;
      return { extraInfo: row.sessionId };
    })
    .onDragEnd(() => {
      this.draggedSession = '';
      this.dragHoverKey = '';
      this.dragHoverBlocked = false;
    })
    .onDragEnter(() => {
      if (this.draggedSession.length > 0 && this.draggedSession !== row.sessionId) {
        this.updateDragHover(`row:${sec.id}:${row.sessionId}`);
      }
    })
    .onDragLeave(() => {
      this.clearDragHover(`row:${sec.id}:${row.sessionId}`);
    })
    .onDrop(() => {
      this.dropRow(sec, row.sessionId);
    })
  }

  @Builder
  renderRowStatusMark(row: SessionTreeRowDto) {
    if (row.collapsedMark.length > 0) {
      Row()
        .width(9)
        .height(9)
        .borderRadius(4.5)
        .backgroundColor(this.urgentDotColor(row.collapsedMark))
    } else if (row.status === 'waiting') {
      Row()
        .width(9)
        .height(9)
        .borderRadius(4.5)
        .backgroundColor(this.palette.indicatorOrange)
    } else if (row.status === 'failed' || row.isFailed) {
      Row()
        .width(9)
        .height(9)
        .borderRadius(4.5)
        .backgroundColor(this.palette.danger)
    } else if (row.status === 'unknown') {
      HermeshSymbol({
        name: this.isMachineOffline(row.machineId) ? 'wifi.slash' : 'wifi.exclamationmark',
        sizeVp: 15,
        color: this.isMachineOffline(row.machineId)
          ? this.palette.inkSecondary
          : this.palette.indicatorOrange,
      })
    } else if (row.status === 'running' || row.isActive) {
      RunningWaveDotsView({
        widthVp: row.indentLevel > 0 ? 14 : 16,
        heightVp: row.indentLevel > 0 ? 11 : 12,
        dotSizeVp: row.indentLevel > 0 ? 3.2 : 3.8,
        color: this.palette.brandAccent,
      })
    } else if (row.unread) {
      Row()
        .width(9)
        .height(9)
        .borderRadius(4.5)
        .backgroundColor(this.palette.brandAccent)
    } else if (row.gitMark.length > 0) {
      Row() {
        SharedGitDeliveryGlyphView({
          state: this.rowGitGlyphState(row),
          sizeVp: 15,
          color: this.rowGitGlyphColor(row),
          isDark: this.palette.isDark,
        })
      }
      .opacity(
        row.status === 'archived'
          ? 0.52
          : this.selectedSessionId === row.sessionId
            ? 0.88
            : 0.74
      )
    }
  }

  @Builder
  renderShowMoreRow(hiddenCount: number, isChild: boolean, onTap: () => void) {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Row() {
        Text(L('Show more (%lld)', hiddenCount))
          .fontSize(12.5)
          .fontFeature('"tnum" 1')
          .fontColor(this.palette.inkSecondary)
      }
      .width('100%')
    }
    .borderRadius(0)
    .buttonStyle(ButtonStyleMode.TEXTUAL)
    .backgroundColor(Color.Transparent)
    .width('100%')
    .constraintSize({ minHeight: isChild ? 34 : 36 })
    .border({ width: { left: isChild ? 1.5 : 0 }, color: hexWithAlpha(this.palette.ink, 0.14) })
    .padding({ left: isChild ? 18.5 : 26, right: isChild ? 16 : 26, top: 7, bottom: 7 })
    .onClick(() => {
      onTap();
    })
  }

  @Builder
  renderPersonAvatar(name: string, avatarUrl: string, sizeVp: number) {
    Stack({ alignContent: Alignment.Center }) {
      Row() {
        Text(personInitialText(name))
          .fontSize(Math.max(10, Math.round(sizeVp * 0.48)))
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.inkSecondary)
      }
      .width(sizeVp)
      .height(sizeVp)
      .borderRadius(sizeVp / 2)
      .backgroundColor(this.palette.surfaceElevated)
      .border({ width: 0.5, color: this.palette.border })
      .justifyContent(FlexAlign.Center)

      if (avatarUrl.startsWith('https://')) {
        Image(avatarUrl)
          .width(sizeVp)
          .height(sizeVp)
          .borderRadius(sizeVp / 2)
          .objectFit(ImageFit.Cover)
      }
    }
    .width(sizeVp)
    .height(sizeVp)
    .borderRadius(sizeVp / 2)
    .clip(true)
  }

  @Builder
  renderSharedWithMeSection(ov: SharingOverviewDto) {
    Column({ space: 4 }) {
      Text(L('Shared with Me'))
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.palette.inkSecondary)
        .padding({ left: 26, right: 16, top: 14, bottom: 2 })

      ForEach(
        ov.sharedWithMe,
        (item: SharedWithMeItemDto) => {
          Row() {
            Row({ space: 10 }) {
              this.renderPersonAvatar(item.sharerName, item.sharerAvatarUrl, 22)

              Column({ space: 1 }) {
                Text(item.title.length > 0 ? item.title : L('%@’s session', item.sharerName))
                  .fontSize(14.5)
                  .fontWeight(FontWeight.Regular)
                  .fontColor(this.palette.ink)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(this.sharedItemSubtitle(item))
                  .fontSize(11.5)
                  .fontColor(this.palette.inkSecondary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .constraintSize({ minHeight: 44 })
            .padding({ left: 16, right: 16, top: 7, bottom: 7 })
            .backgroundColor(
              this.selectedSessionId === item.sessionId ? this.palette.surfaceElevated : 'transparent'
            )
            .borderRadius(999)
            .onClick(() => {
              AppStore.instance.openSessionById(item.sessionId, item.machineId, true);
            })
          }
          .width('100%')
          .padding({ left: 10, right: 10 })
        },
        (item: SharedWithMeItemDto) =>
          `shared-${item.shareId}-${item.online}-${item.projectId}-${this.selectedSessionId === item.sessionId}`
      )

      ForEach(
        ov.pendingAccepted,
        (pend: PendingAcceptedShareDto) => {
          Row() {
            Row({ space: 10 }) {
              this.renderPersonAvatar(pend.sharerName, '', 22)

              Column({ space: 1 }) {
                Text(L('%@’s session', pend.sharerName))
                  .fontSize(14.5)
                  .fontColor(this.palette.inkSecondary)
                  .maxLines(1)
                Text(L('Waiting for %@ to confirm', pend.sharerName))
                  .fontSize(11.5)
                  .fontColor(this.palette.inkTertiary)
                  .maxLines(1)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .constraintSize({ minHeight: 44 })
            .padding({ left: 16, right: 16, top: 7, bottom: 7 })
          }
          .width('100%')
          .padding({ left: 10, right: 10 })
        },
        (pend: PendingAcceptedShareDto) => `pend-sh-${pend.offerId}`
      )
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  renderSessionsFooter() {
    Column({ space: 6 }) {
      if (this.world.hasMoreSessions) {
        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Text(this.loadingOlder ? L('Loading earlier sessions…') : L('Load earlier tasks'))
            .fontSize(12.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.loadingOlder ? this.palette.inkSecondary : this.palette.brandAccent)
        }
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .backgroundColor(Color.Transparent)
        .borderRadius(8)
        .padding({ left: 8, right: 8, top: 12, bottom: 8 })
        .onClick(() => {
          this.handleLoadOlderSessions();
        })
      } else if (this.drawerSectionCount === 0 && this.world.loaded) {
        Column({ space: 4 }) {
          Text(L('No sessions yet'))
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.inkSecondary)
          Text(L('Give Her something to do. The sessions she sends to agents show up here.'))
            .fontSize(12.5)
            .lineHeight(17)
            .fontColor(this.palette.inkTertiary)
            .textAlign(TextAlign.Center)
        }
        .padding({ left: 28, right: 28, top: 28 })
      } else if (this.drawerSectionCount > 0) {
        Row({ space: 4 }) {
          Text(L('No earlier sessions ·'))
            .fontSize(12)
            .fontColor(this.palette.inkSecondary)
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Text(this.showArchived ? L('Hide Archived') : L('Show Archived'))
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.brandAccent)
          }
          .buttonStyle(ButtonStyleMode.TEXTUAL)
          .backgroundColor(Color.Transparent)
          .borderRadius(6)
          .padding({ left: 4, right: 4, top: 2, bottom: 2 })
          .onClick(() => {
            this.toggleShowArchived();
          })
        }
        .padding({ top: 12, bottom: 8 })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  renderAccountPopupMenu() {
    Column({ space: 2 }) {
      Button({ type: ButtonType.Normal, stateEffect: true }) {
        Row({ space: 10 }) {
          Column({ space: 2 }) {
            Text(L('Usage and Limits'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.ink)
            if (lowestAgentLimitSubtitle().length > 0) {
              Text(lowestAgentLimitSubtitle())
                .fontSize(11.5)
                .fontFeature('"tnum" 1')
                .fontColor(this.palette.indicatorOrange)
            }
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          HermeshSymbol({
            name: 'chart.bar',
            sizeVp: 17,
            color: this.palette.inkSecondary,
          })
        }
        .width('100%')
      }
      .borderRadius(0)
      .buttonStyle(ButtonStyleMode.TEXTUAL)
      .backgroundColor(Color.Transparent)
      .width('100%')
      .padding({ left: 14, right: 14, top: 11, bottom: 11 })
      .onClick(() => {
        this.openUsageLimitsSheet();
      })

      Divider().strokeWidth(0.5).color(this.palette.border)

      EnvironmentsMenuItem({
        palette: this.palette,
        onOpen: () => {
          this.accountMenuOpen = false;
          AppStore.instance.openRoot('Machines');
        },
      })

      Row().width('100%').height(0.5).backgroundColor(this.palette.border)

      Button({ type: ButtonType.Normal, stateEffect: true }) {
        Row({ space: 10 }) {
          Column({ space: 2 }) {
            Text(L('Settings'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.ink)
            Text(accountSubtitleLine(this.world))
              .fontSize(11.5)
              .fontColor(this.palette.inkSecondary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          HermeshSymbol({
            name: 'gearshape',
            sizeVp: 17,
            color: this.palette.inkSecondary,
          })
        }
        .width('100%')
      }
      .borderRadius(0)
      .buttonStyle(ButtonStyleMode.TEXTUAL)
      .backgroundColor(Color.Transparent)
      .width('100%')
      .padding({ left: 14, right: 14, top: 11, bottom: 11 })
      .onClick(() => {
        this.accountMenuOpen = false;
        AppStore.instance.openAccountSettings();
      })
    }
    .width(236)
    .borderRadius(16)
    .border({ width: 0.5, color: this.palette.border })
    .clip(true)
  }

  private handleRowActionSpecTap(id: string): void {
    const row = this.actionMenuRow;
    if (!row) return;
    this.actionMenuRow = null;
    if (id === 'pin') this.toggleRowPin(row);
    else if (id === 'rename') this.openRenameDialog(row);
    else if (id === 'archive') this.handleArchiveRequest(row);
    else if (id === 'delete') this.requestDeleteFromActionMenu(row);
    else if (id === 'interrupt') {
      AppStore.instance.getEngine()?.interruptSession(row.machineId, row.sessionId)
        .catch((err: Error) => AppStore.instance.showToast(err.message));
    } else {
      const isMig = id === 'migrate' || id.startsWith('migrate:');
      const targetMachineId = id.startsWith('migrate:') ? id.slice('migrate:'.length) : '';
      const kind = isMig ? 'MigrateSession' : id === 'share' ? 'Publish' : 'Share';
      const entry = createSheetEntry(kind, row.sessionId, isMig ? targetMachineId : row.machineId);
      entry.sessionId = row.sessionId;
      AppStore.instance.drawerOpen = false;
      AppStore.instance.openSheet(entry);
    }
  }

  @Builder
  renderDrawerRenameSheet() {
    if (this.renameModalRow !== null) {
      Column({ space: 12 }) {
        Text(L('Rename Session'))
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.ink)
          .width('100%')

        TextInput({ text: this.renameDraftTitle, placeholder: L('Session title') })
          .defaultFocus(true)
          .width('100%')
          .height(40)
          .fontSize(14)
          .fontColor(this.palette.ink)
          .backgroundColor(this.palette.surfaceElevated)
          .borderRadius(10)
          .border({ width: 0.5, color: this.palette.border })
          .onChange((val: string) => {
            this.renameDraftTitle = val;
          })
          .onSubmit(() => {
            this.submitRenameRow();
          })

        Row({ space: 8 }) {
          Button(L('Cancel'))
            .layoutWeight(1)
            .height(38)
            .fontSize(13.5)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surfaceElevated)
            .fontColor(this.palette.inkSecondary)
            .borderRadius(10)
            .onClick(() => {
              this.renameModalRow = null;
            })

          Button(L('Rename'))
            .layoutWeight(1)
            .height(38)
            .fontSize(13.5)
            .fontWeight(FontWeight.Bold)
            .enabled(this.renameDraftTitle.trim().length > 0 && this.renameModalRow.sessionId.length > 0)
            .buttonStyle(ButtonStyleMode.EMPHASIZED)
            .backgroundColor(this.palette.brandAccent)
            .fontColor($r('app.color.fixed_light_content'))
            .borderRadius(10)
            .onClick(() => {
              this.submitRenameRow();
            })
        }
        .width('100%')
      }
      .width('100%')
      .constraintSize({ maxWidth: 340 })
      .padding(18)
    }
  }

  @Builder
  renderDrawerDeleteConfirmModal(row: SessionTreeRowDto) {
    NativeConfirmDialogHost({
      title: row.isChannelPlace
        ? L('Clear the conversation in “%@”?', row.title)
        : L('Delete “%@”?', row.title),
      message: sessionDeleteMessage(row),
      confirmLabel: row.isChannelPlace ? L('Clear Conversation') : L('Delete'),
      destructive: true,
      cancelLabel: L('Cancel'),
      palette: this.palette,
      onConfirm: () => {
        this.confirmDeleteSession(row);
      },
      onCancel: () => {
        this.deleteConfirmRow = null;
      },
    })
  }
}

// ============================================================================
// 2. CompactRailView (74vp vertical rail for 600..721vp or collapsed wide)
// ============================================================================

@Component
export struct CompactRailView {
  @Prop world: WorldSnapshotDto = AppStore.instance.world;
  @Prop palette: HermeshPalette = LIGHT_PALETTE;

  @State rootName: string = AppStore.instance.root;
  @State routeDepth: number = AppStore.instance.routeStack.length;
  @State selectedSessionId: string = AppStore.instance.selectedSessionId;
  @State herUnreadCount: number = computeHerUnreadCount();
  @State attentionCount: number = AppStore.instance.attentionCount();
  @State topInsetVp: number = AppStore.instance.topInsetVp;
  @State bottomInsetVp: number = AppStore.instance.workspaceBottomVp;
  @State accountMenuOpen: boolean = false;
  @State pickerAgentKey: string = '';

  private unsubscribeStore: (() => void) | null = null;

  aboutToAppear(): void {
    this.syncFromStore();
    this.unsubscribeStore = AppStore.instance.subscribe(() => {
      this.syncFromStore();
    });
  }

  aboutToDisappear(): void {
    if (this.unsubscribeStore !== null) {
      this.unsubscribeStore();
      this.unsubscribeStore = null;
    }
  }

  private railBgHex(): string {
    return this.palette.sidebar;
  }

  private popoverBgHex(): string {
    return this.palette.menu;
  }

  private openSearchSheet(): void {
    const sheet: AppSheetEntry = createSheetEntry('Search');
    AppStore.instance.openSheet(sheet);
  }

  private openUsageLimitsSheet(): void {
    this.accountMenuOpen = false;
    const sheet: AppSheetEntry = createSheetEntry('UsageLimits');
    AppStore.instance.openSheet(sheet);
  }

  private syncFromStore(): void {
    const s: AppStore = AppStore.instance;
    this.rootName = s.root;
    this.routeDepth = s.routeStack.length;
    this.selectedSessionId = s.selectedSessionId;
    this.herUnreadCount = computeHerUnreadCount();
    this.attentionCount = s.attentionCount();
    this.topInsetVp = s.topInsetVp;
    this.bottomInsetVp = s.workspaceBottomVp;
  }

  private handleExpandSidebar(): void {
    if (AppStore.instance.sidebarFits()) {
      AppStore.instance.setMenuRail(false);
    } else {
      AppStore.instance.setDrawerOpen(true);
    }
  }

  private railUrgencyRank(s: SessionCardDto): number {
    if (s.status === 'failed') return 1;
    if (s.status === 'waiting' || s.needsAttention) return 0;
    if (s.status === 'running') return 2;
    return 3;
  }

  private railSessionStatusSubtitle(s: SessionCardDto): string {
    if (s.status === 'waiting') return sessionsL('Waiting for you');
    if (s.status === 'failed') return L('Failed');
    if (s.status === 'running') return sessionsL('Running');
    if (s.status === 'paused') return sessionsL('Queue paused');
    if (s.status === 'idle') return sessionsL('Idle');
    if (s.status === 'archived') return sessionsL('Archived');
    return '';
  }

  private activeAgentGroups(): Array<ActiveAgentRailGroup> {
    const mapKeys: Array<string> = [];
    const byAgent: Map<string, Array<SessionCardDto>> = new Map<string, Array<SessionCardDto>>();
    for (let i: number = 0; i < this.world.sessions.length; i++) {
      const s: SessionCardDto = this.world.sessions[i];
      if (s.status === 'archived') continue;
      const activeOrAttn: boolean =
        s.status === 'running' || s.status === 'waiting' || s.status === 'failed' || s.needsAttention;
      if (!activeOrAttn) continue;
      const ag: string = s.isHer ? 'her' : s.agent;
      let bucket: Array<SessionCardDto> | undefined = byAgent.get(ag);
      if (bucket === undefined) {
        bucket = [];
        byAgent.set(ag, bucket);
        mapKeys.push(ag);
      }
      bucket.push(s);
    }

    const groups: Array<ActiveAgentRailGroup> = [];
    for (let i: number = 0; i < mapKeys.length; i++) {
      const ag: string = mapKeys[i];
      const list: Array<SessionCardDto> = (byAgent.get(ag) ?? []).slice().sort(
        (a: SessionCardDto, b: SessionCardDto) => {
          const rankDiff: number = this.railUrgencyRank(a) - this.railUrgencyRank(b);
          if (rankDiff !== 0) return rankDiff;
          return b.updatedAtSec - a.updatedAtSec;
        }
      );
      let hasWaiting: boolean = false;
      let hasFailed: boolean = false;
      let hasRunning: boolean = false;
      let isSelected: boolean = false;
      for (let j: number = 0; j < list.length; j++) {
        const rank: number = this.railUrgencyRank(list[j]);
        if (rank === 0) hasWaiting = true;
        else if (rank === 1) hasFailed = true;
        else if (rank === 2) hasRunning = true;
        if (list[j].sessionId === this.selectedSessionId) isSelected = true;
      }
      const g: ActiveAgentRailGroup = {
        agent: ag,
        title: ag === 'her' ? 'Her' : codingAgentTitle(ag),
        monogram: monogramForAgent(ag),
        hasWaiting: hasWaiting,
        hasFailed: hasFailed,
        hasRunning: hasRunning,
        isSelected: isSelected,
        sessions: list,
      };
      groups.push(g);
    }

    groups.sort((a: ActiveAgentRailGroup, b: ActiveAgentRailGroup) => {
      const rankA: number = this.railUrgencyRank(a.sessions[0]);
      const rankB: number = this.railUrgencyRank(b.sessions[0]);
      if (rankA !== rankB) return rankA - rankB;
      return b.sessions[0].updatedAtSec - a.sessions[0].updatedAtSec;
    });
    return groups;
  }

  private pickedAgentGroup(): ActiveAgentRailGroup | null {
    if (this.pickerAgentKey.length === 0) {
      return null;
    }
    const groups: Array<ActiveAgentRailGroup> = this.activeAgentGroups();
    for (let i: number = 0; i < groups.length; i++) {
      if (groups[i].agent === this.pickerAgentKey) {
        return groups[i];
      }
    }
    return null;
  }

  private agentGroupDotColor(g: ActiveAgentRailGroup): string {
    // Only show indicatorOrange dot for waiting or danger dot for failed (no green dot on running)
    if (g.hasWaiting) return this.palette.indicatorOrange;
    if (g.hasFailed) return this.palette.danger;
    return '';
  }

  private isAgentGroupOrbiting(g: ActiveAgentRailGroup): boolean {
    return !g.hasWaiting && !g.hasFailed && g.hasRunning;
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Scroll() {
        Column({ space: 6 }) {
          // Expand sidebar button (indicatorOrange dot while something in the sidebar waits)
          Row() {
            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Badge({
                value: '',
                position: BadgePosition.RightTop,
                style: {
                  badgeSize: this.attentionCount > 0 ? 9 : 0,
                  badgeColor: this.palette.indicatorOrange,
                },
              }) {
                HermeshSymbol({
                  name: 'sidebar.left',
                  sizeVp: 19,
                  color: this.palette.ink,
                })
              }
            }
            .padding(0)
            .width(48)
            .height(48)
            .borderRadius(14)
            .buttonStyle(ButtonStyleMode.TEXTUAL)
            .backgroundColor(Color.Transparent)
            .accessibilityText(L('Menu'))
            .onClick(() => {
              AppStore.instance.dismissKeyboard();
              this.handleExpandSidebar();
            })
          }
          .width(74)
          .height(48)
          .justifyContent(FlexAlign.Center)
          .margin({ bottom: 4 })

          // New Session place
          Stack({ alignContent: Alignment.Center }) {
            if (this.rootName === 'NewSession' && this.routeDepth === 0) {
              Row() {
                Row()
                  .width(3)
                  .height(20)
                  .borderRadius(1.5)
                  .backgroundColor(this.palette.brandAccent)
                Blank()
              }
              .width('100%')
            }
            Button({ type: ButtonType.Normal, stateEffect: true }) {
              HermeshSymbol({
                name: 'plus',
                sizeVp: 19,
                color: this.palette.ink,
              })
            }
            .padding(0)
            .width(48)
            .height(48)
            .borderRadius(14)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(
              this.rootName === 'NewSession' && this.routeDepth === 0
                ? this.palette.surfaceElevated
                : Color.Transparent
            )
            .accessibilityText(L('New'))
            .accessibilitySelected(this.rootName === 'NewSession' && this.routeDepth === 0)
            .onClick(() => {
              AppStore.instance.dismissKeyboard();
              AppStore.instance.openRoot('NewSession');
            })
          }
          .width(74)
          .height(48)

          // Her place (HerSmallCatView + brandAccent unread badge or hollow off dot)
          Stack({ alignContent: Alignment.Center }) {
            if (this.rootName === 'Her' && this.routeDepth === 0) {
              Row() {
                Row()
                  .width(3)
                  .height(20)
                  .borderRadius(1.5)
                  .backgroundColor(this.palette.brandAccent)
                Blank()
              }
              .width('100%')
            }
            Stack({ alignContent: Alignment.TopEnd }) {
              Badge({
                value: '',
                position: BadgePosition.RightTop,
                style: {
                  badgeSize: hasAnyHerMachine(this.world) && this.herUnreadCount > 0 ? 9 : 0,
                  badgeColor: this.palette.brandAccent,
                },
              }) {
                Button({ type: ButtonType.Normal, stateEffect: true }) {
                  HerSmallCatView({ sizeVp: 20, filled: true })
                }
                .padding(0)
                .width(48)
                .height(48)
                .borderRadius(14)
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor(
                  this.rootName === 'Her' && this.routeDepth === 0
                    ? this.palette.surfaceElevated
                    : Color.Transparent
                )
                .accessibilityText('Her')
                .accessibilitySelected(this.rootName === 'Her' && this.routeDepth === 0)
                .onClick(() => {
                  AppStore.instance.dismissKeyboard();
                  AppStore.instance.openRoot('Her');
                })
              }

              if (!hasAnyHerMachine(this.world)) {
                Row()
                  .width(9)
                  .height(9)
                  .borderRadius(4.5)
                  .border({ width: 1.5, color: this.palette.inkTertiary })
                  .margin({ top: 4, right: 4 })
                  .hitTestBehavior(HitTestMode.None)
              }
            }
            .width(48)
            .height(48)
          }
          .width(74)
          .height(48)

          // Search button
          Row() {
            Button({ type: ButtonType.Normal, stateEffect: true }) {
              HermeshSymbol({
                name: 'magnifyingglass',
                sizeVp: 18,
                color: this.palette.ink,
              })
            }
            .padding(0)
            .width(48)
            .height(48)
            .borderRadius(14)
            .buttonStyle(ButtonStyleMode.TEXTUAL)
            .backgroundColor(Color.Transparent)
            .accessibilityText(L('Search'))
            .onClick(() => {
              AppStore.instance.dismissKeyboard();
              this.openSearchSheet();
            })
          }
          .width(74)
          .height(48)
          .justifyContent(FlexAlign.Center)

          // Active coding agent tiles with full-bleed 24x24 AgentLogoView & tight 27x27 brandAccent ring
          if (this.activeAgentGroups().length > 0) {
            Divider()
              .width(28)
              .strokeWidth(1)
              .color(this.palette.border)
              .margin({ top: 4, bottom: 4 })

            ForEach(
              this.activeAgentGroups(),
              (g: ActiveAgentRailGroup) => {
                this.renderActiveAgentRailTile(g)
              },
              (g: ActiveAgentRailGroup) =>
                `rail-ag-${g.agent}-${g.sessions.length}-${g.hasWaiting}-${g.hasFailed}-${g.hasRunning}-${g.isSelected}-${this.pickerAgentKey === g.agent}`
            )
          }
        }
        .width('100%')
        .padding({ top: this.topInsetVp + 8, bottom: 44 + 6 + Math.max(10, this.bottomInsetVp) })
        .alignItems(HorizontalAlign.Center)
      }
      .width('100%')
      .height('100%')
      .align(Alignment.Top)
      .scrollBar(BarState.Off)

      sidebarBottomFade(this.railBgHex(), this.bottomInsetVp)
      Row() {
        AccountAvatarBadgeView({ world: this.world, sizeVp: 44, palette: this.palette })
      }
      .width(44)
      .height(44)
      .borderRadius(22)
      .focusable(true)
      .accessibilityRole(AccessibilityRoleType.BUTTON)
      .backgroundColor(Color.Transparent)
      .accessibilityText(L('Settings'))
      .margin({ top: 6, bottom: Math.max(10, this.bottomInsetVp) })
      .onClick(() => {
        AppStore.instance.dismissKeyboard();
        this.pickerAgentKey = '';
        this.accountMenuOpen = !this.accountMenuOpen;
      })
      .bindPopup(this.accountMenuOpen, {
        builder: () => {
          this.renderRailAccountPopover();
        },
        placement: Placement.RightBottom,
        popupColor: this.popoverBgHex(),
        backgroundBlurStyle: BlurStyle.NONE,
        enableArrow: false,
        mask: true,
        autoCancel: true,
        radius: 16,
        targetSpace: 8,
        shadow: this.palette.isDark
          ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
          : {
              radius: 20,
              color: 'rgba(0, 0, 0, 0.20)',
              offsetX: 0,
              offsetY: 6,
            },
        onStateChange: (e) => {
          if (!e.isVisible && this.accountMenuOpen) {
            this.accountMenuOpen = false;
          }
        },
      })
    }
    .width(74)
    .height('100%')
    .backgroundColor(this.railBgHex())
  }

  @Builder
  renderActiveAgentRailTile(g: ActiveAgentRailGroup) {
    Stack({ alignContent: Alignment.Center }) {
      if (g.isSelected) {
        Row() {
          Row()
            .width(3)
            .height(20)
            .borderRadius(1.5)
            .backgroundColor(this.palette.brandAccent)
          Blank()
        }
        .width('100%')
      }

      Badge({
        value: '',
        position: BadgePosition.RightTop,
        style: {
          badgeSize: this.agentGroupDotColor(g).length > 0 ? 9 : 0,
          badgeColor: this.agentGroupDotColor(g).length > 0 ? this.agentGroupDotColor(g) : this.palette.brandAccent,
        },
      }) {
        Button({ type: ButtonType.Normal, stateEffect: true }) {
          AgentLogoView({
            agentId: g.agent,
            sizeVp: 24,
            isDark: this.palette.isDark,
            running: this.isAgentGroupOrbiting(g),
          })
        }
        .padding(0)
        .width(48)
        .height(48)
        .borderRadius(14)
        .buttonStyle(ButtonStyleMode.NORMAL)
        .backgroundColor(g.isSelected ? this.palette.surfaceElevated : Color.Transparent)
        .accessibilitySelected(g.isSelected)
        .onClick(() => {
          AppStore.instance.dismissKeyboard();
          this.accountMenuOpen = false;
          if (g.sessions.length === 1) {
            this.pickerAgentKey = '';
            AppStore.instance.openSession(g.sessions[0]);
          } else {
            this.pickerAgentKey = this.pickerAgentKey === g.agent ? '' : g.agent;
          }
        })
      }
    }
    .width(74)
    .height(48)
    .bindPopup(this.pickerAgentKey === g.agent && g.sessions.length > 1, {
      builder: () => {
        this.renderAgentGroupPopover();
      },
      placement: Placement.RightTop,
      popupColor: this.popoverBgHex(),
      backgroundBlurStyle: BlurStyle.NONE,
      enableArrow: false,
      mask: true,
      autoCancel: true,
      radius: 16,
      targetSpace: 8,
      shadow: this.palette.isDark
        ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
        : {
            radius: 20,
            color: 'rgba(0, 0, 0, 0.20)',
            offsetX: 0,
            offsetY: 6,
          },
      onStateChange: (e) => {
        if (!e.isVisible && this.pickerAgentKey === g.agent) {
          this.pickerAgentKey = '';
        }
      },
    })
  }

  @Builder
  renderAgentGroupPopover() {
    if (this.pickedAgentGroup() !== null) {
      Column({ space: 4 }) {
        Text(this.pickedAgentGroup()!.title)
          .fontSize(12)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.inkSecondary)
          .padding({ left: 10, right: 10, top: 6, bottom: 2 })

        ForEach(
          this.pickedAgentGroup()!.sessions,
          (s: SessionCardDto) => {
            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Row({ space: 8 }) {
                Row()
                  .width(7)
                  .height(7)
                  .borderRadius(3.5)
                  .backgroundColor(
                    s.status === 'waiting'
                      ? this.palette.indicatorOrange
                      : s.status === 'failed'
                        ? this.palette.danger
                        : this.palette.brandAccent
                  )
                Column({ space: 1 }) {
                  Text(s.title)
                    .fontSize(13.5)
                    .fontColor(this.palette.ink)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  if (this.railSessionStatusSubtitle(s).length > 0) {
                    Text(this.railSessionStatusSubtitle(s))
                      .fontSize(11)
                      .fontColor(this.palette.inkSecondary)
                      .maxLines(1)
                  }
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
              }
              .width('100%')
            }
            .buttonStyle(ButtonStyleMode.TEXTUAL)
            .backgroundColor(Color.Transparent)
            .width('100%')
            .padding({ left: 10, right: 10, top: 8, bottom: 8 })
            .borderRadius(10)
            .onClick(() => {
              AppStore.instance.dismissKeyboard();
              this.pickerAgentKey = '';
              AppStore.instance.openSession(s);
            })
          },
          (s: SessionCardDto) =>
            `rail-pick-${s.sessionId}-${s.status}-${s.title}-${s.updatedAtSec}-${this.palette.isDark}`
        )
      }
      .width(224)
      .padding(6)
      .border({ width: 0.5, color: this.palette.border })
      .borderRadius(16)
    }
  }

  @Builder
  renderRailAccountPopover() {
    Column({ space: 2 }) {
      Button({ type: ButtonType.Normal, stateEffect: true }) {
        Row({ space: 10 }) {
          Column({ space: 2 }) {
            Text(L('Usage and Limits'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.ink)
            if (lowestAgentLimitSubtitle().length > 0) {
              Text(lowestAgentLimitSubtitle())
                .fontSize(11.5)
                .fontFeature('"tnum" 1')
                .fontColor(this.palette.indicatorOrange)
            }
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          HermeshSymbol({
            name: 'chart.bar',
            sizeVp: 17,
            color: this.palette.inkSecondary,
          })
        }
        .width('100%')
      }
      .borderRadius(0)
      .buttonStyle(ButtonStyleMode.TEXTUAL)
      .backgroundColor(Color.Transparent)
      .width('100%')
      .padding({ left: 14, right: 14, top: 11, bottom: 11 })
      .onClick(() => {
        AppStore.instance.dismissKeyboard();
        this.openUsageLimitsSheet();
      })

      Divider().strokeWidth(0.5).color(this.palette.border)

      EnvironmentsMenuItem({
        palette: this.palette,
        onOpen: () => {
          this.accountMenuOpen = false;
          AppStore.instance.openRoot('Machines');
        },
      })

      Row().width('100%').height(0.5).backgroundColor(this.palette.border)

      Button({ type: ButtonType.Normal, stateEffect: true }) {
        Row({ space: 10 }) {
          Column({ space: 2 }) {
            Text(L('Settings'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.ink)
            Text(accountSubtitleLine(this.world))
              .fontSize(11.5)
              .fontColor(this.palette.inkSecondary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          HermeshSymbol({
            name: 'gearshape',
            sizeVp: 17,
            color: this.palette.inkSecondary,
          })
        }
        .width('100%')
      }
      .borderRadius(0)
      .buttonStyle(ButtonStyleMode.TEXTUAL)
      .backgroundColor(Color.Transparent)
      .width('100%')
      .padding({ left: 14, right: 14, top: 11, bottom: 11 })
      .onClick(() => {
        AppStore.instance.dismissKeyboard();
        this.accountMenuOpen = false;
        AppStore.instance.openAccountSettings();
      })
    }
    .width(232)
    .border({ width: 0.5, color: this.palette.border })
    .borderRadius(16)
    .clip(true)
  }
}

// ============================================================================
// 3. UsageLimitsSheetView
// ============================================================================

@Component
export struct UsageLimitsSheetView {
  @Prop @Watch('onWorldChanged') world: WorldSnapshotDto = AppStore.instance.world;
  @Prop palette: HermeshPalette = LIGHT_PALETTE;

  @Prop wideLayout: boolean = false;
  @State refreshing: boolean = false;
  @State limitCards: Array<AgentLimitCardDto> = [];
  private workVersion: number = 0;
  private reloadTimer: number = -1;
  private dayTimer: number = -1;
  private day: string = '';

  @State activeTab: string = 'limits'; // 'limits' (default) | 'usage'
  @State usageRange: string = 'week'; // 'today' | 'week' | 'month'
  @State usageGroup: string = 'agent'; // 'total' | 'agent' (iOS default) | 'place'
  @State filterAgent: string = '';
  @State filterMachineId: string = '';
  @State filterProjectId: string = '';
  @State filterClient: string = '';

  @State rangeMenuOpen: boolean = false;
  @State filterMenuOpen: boolean = false;
  @State filterSubTab: string = 'agent'; // 'agent' | 'place' | 'client'

  @State usageView: UsageViewDto | null = null;
  @State loadingUsage: boolean = false;
  @State usageFailed: boolean = false;
  @State soloPartId: string = '';
  @State otherOpened: boolean = false;
  @State pickedBucketIdx: number = -1;
  @State hourAxisWidthVp: number = 300;
  @State chartWidthVp: number = 300;
  @State tokenCalloutWidth: number = 0;
  @State sessionCalloutWidth: number = 0;

  private usageReqToken: number = 0;

  aboutToAppear(): void {
    if (!AppStore.instance.isDemo) {
      const savedPeriod: string = AppStore.instance.getPref('workPeriod', 'week');
      if (savedPeriod === 'today' || savedPeriod === 'week' || savedPeriod === 'month') {
        this.usageRange = savedPeriod;
      }
    }
    this.workVersion = this.world.workVersion;
    this.limitCards = this.agentLimitCards();
    this.refreshLimitsNow();
    this.day = new Date().toDateString();
    this.dayTimer = setInterval(() => {
      if (this.activeTab === 'limits') this.limitCards = this.agentLimitCards();
      const today = new Date().toDateString();
      if (today !== this.day && this.activeTab === 'usage') this.reloadUsageData();
      this.day = today;
    }, 30000);
  }

  aboutToDisappear(): void {
    clearInterval(this.dayTimer);
    clearTimeout(this.reloadTimer);
    this.usageReqToken++;
  }

  onWorldChanged(): void {
    this.limitCards = this.agentLimitCards();
    if (this.world.workVersion === this.workVersion) return;
    this.workVersion = this.world.workVersion;
    this.scheduleUsageReload();
  }

  private scheduleUsageReload(): void {
    if (this.activeTab === 'usage' && !this.loadingUsage && this.reloadTimer < 0) {
      this.reloadTimer = setTimeout(() => {
        this.reloadTimer = -1;
        if (this.activeTab === 'usage') this.reloadUsageData();
      }, 1000);
    }
  }

  private async refreshLimitsNow(manual: boolean = false): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng !== null) {
      await AppStore.instance.agentLimits.refresh(manual);
      this.limitCards = this.agentLimitCards();
    }
  }

  private async refreshCurrent(): Promise<void> {
    try {
      if (this.activeTab === 'usage') await this.reloadUsageData();
      else await this.refreshLimitsNow(true);
    } finally {
      this.refreshing = false;
    }
  }

  private agentLimitCards(): Array<AgentLimitCardDto> {
    const eng = AppStore.instance.getEngine();
    if (eng === null) {
      return [];
    }
    return eng.getAgentLimits();
  }

  private switchTab(tab: string): void {
    if (this.activeTab === tab) {
      return;
    }
    this.activeTab = tab;
    if (tab !== 'usage') {
      this.usageReqToken++;
      this.loadingUsage = false;
    }
    if (tab === 'usage') {
      this.reloadUsageData();
    } else {
      this.refreshLimitsNow();
    }
  }

  private async reloadUsageData(): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null) {
      return;
    }
    clearTimeout(this.reloadTimer);
    this.reloadTimer = -1;
    const token: number = this.usageReqToken + 1;
    const version = this.workVersion;
    this.usageReqToken = token;
    this.loadingUsage = true;
    this.usageFailed = false;
    try {
      const data: UsageViewDto = await eng.queryUsageView(
        this.usageRange,
        this.usageGroup,
        this.filterAgent,
        this.filterMachineId,
        this.filterProjectId,
        this.filterClient,
        (cached: UsageViewDto | null) => {
          if (this.usageReqToken === token) {
            this.usageView = cached;
          }
        }
      );
      if (this.usageReqToken === token) {
        this.usageView = data;
      }
    } catch {
      if (this.usageReqToken === token) this.usageFailed = true;
    } finally {
      if (this.usageReqToken === token) {
        this.loadingUsage = false;
        if (version !== this.workVersion) this.scheduleUsageReload();
      }
    }
  }

  private setUsageGroup(grp: string): void {
    if (this.usageGroup === grp) {
      return;
    }
    this.usageGroup = grp;
    this.soloPartId = '';
    this.otherOpened = false;
    this.pickedBucketIdx = -1;
    this.reloadUsageData();
  }

  private setUsageRange(rng: string): void {
    this.usageRange = rng;
    if (!AppStore.instance.isDemo) {
      AppStore.instance.setPref('workPeriod', rng);
    }
    this.rangeMenuOpen = false;
    this.pickedBucketIdx = -1;
    this.reloadUsageData();
  }

  private rangeButtonTitle(): string {
    if (this.usageRange === 'today') return L('Today');
    if (this.usageRange === 'month') return L('30 Days');
    return L('7 Days');
  }

  private placeGroupLabel(): string {
    if (this.usageView !== null && this.usageView.byProject) {
      return L('Projects · bars');
    }
    return L('Machines · bars');
  }

  private activeFilterChips(): Array<ActiveFilterChipSpec> {
    const out: Array<ActiveFilterChipSpec> = [];
    if (this.filterAgent.length > 0) {
      const chip: ActiveFilterChipSpec = {
        id: 'agent',
        label: codingAgentTitle(this.filterAgent),
      };
      out.push(chip);
    }
    if (this.filterMachineId.length > 0) {
      let mName: string = this.filterMachineId.slice(0, 12);
      for (let i: number = 0; i < this.world.machines.length; i++) {
        if (this.world.machines[i].machineId === this.filterMachineId) {
          mName = this.world.machines[i].name;
          break;
        }
      }
      const label: string =
        this.filterProjectId.length > 0 ? `${mName}/${this.filterProjectId}` : mName;
      const chip: ActiveFilterChipSpec = {
        id: 'place',
        label: label,
      };
      out.push(chip);
    }
    if (this.filterClient.length > 0) {
      let cLabel: string = this.filterClient === 'owner' ? L('You') : this.filterClient;
      if (this.usageView !== null) {
        for (let i: number = 0; i < this.usageView.choices.clients.length; i++) {
          if (this.usageView.choices.clients[i].id === this.filterClient) {
            cLabel = this.usageView.choices.clients[i].label;
            break;
          }
        }
      }
      const chip: ActiveFilterChipSpec = {
        id: 'client',
        label: cLabel,
      };
      out.push(chip);
    }
    return out;
  }

  private clearActiveFilter(chipId: string): void {
    if (chipId === 'agent') {
      this.filterAgent = '';
    } else if (chipId === 'place') {
      this.filterMachineId = '';
      this.filterProjectId = '';
    } else if (chipId === 'client') {
      this.filterClient = '';
    }
    this.pickedBucketIdx = -1;
    this.reloadUsageData();
  }

  private toggleSoloPart(partId: string): void {
    this.soloPartId = this.soloPartId === partId ? '' : partId;
  }

  private toggleOtherParts(): void {
    this.otherOpened = !this.otherOpened;
  }

  private foldedPartsFor(isTokensCard: boolean): UsagePartDto[] {
    const measure = this.measureForCard(isTokensCard);
    return this.otherOpened ? measure.allParts : measure.parts;
  }

  private bucketIndexForChartX(x: number, measure: UsageMeasureDto): number {
    const count: number = measure.buckets.length;
    if (count <= 0 || this.chartWidthVp <= 0) return -1;
    const raw: number = Math.floor((x / this.chartWidthVp) * count);
    const idx: number = Math.max(0, Math.min(count - 1, raw));
    if (measure.buckets[idx].isFuture || idx > measure.nowBucketIndex) return -1;
    return idx;
  }

  private setPickedBucketForCard(isTokensCard: boolean, idx: number): void {
    if (idx < 0) return;
    this.pickedBucketIdx = idx;
  }

  private partHexColor(part: UsagePartDto): string {
    if (part.colorIndex < 0 && this.soloPartId.length > 0 && this.soloPartId === part.id) {
      return this.palette.brandAccent;
    }
    return this.palette.isDark ? part.darkHex : part.lightHex;
  }

  private maxBucketValueFor(measure: UsageMeasureDto): number {
    let maxVal: number = 1;
    for (let i: number = 0; i < measure.buckets.length; i++) {
      const b: UsageBucketDto = measure.buckets[i];
      if (b.isFuture) continue;
      const v: number = this.bucketTotalValueFor(measure, i);
      if (v > maxVal) {
        maxVal = v;
      }
    }
    return maxVal;
  }

  private bucketTotalValueFor(measure: UsageMeasureDto, bucketIdx: number): number {
    const parts = this.soloPartId ? measure.allParts : measure.parts;
    const isTokens: boolean = measure.kind === 'tokens';
    if (this.soloPartId.length > 0 && parts.length > 0) {
      for (let i: number = 0; i < parts.length; i++) {
        if (parts[i].id === this.soloPartId) {
          const arr: Array<number> = isTokens
            ? parts[i].bucketTokens
            : parts[i].bucketSessions;
          return bucketIdx < arr.length ? arr[bucketIdx] : 0;
        }
      }
    }
    const b: UsageBucketDto = measure.buckets[bucketIdx];
    return isTokens ? b.tokens : b.sessions;
  }

  private stackedSegmentsForBucket(
    measure: UsageMeasureDto,
    bucketIdx: number
  ): Array<StackedSegmentSpec> {
    const parts = this.soloPartId ? measure.allParts : measure.parts;
    const b: UsageBucketDto = measure.buckets[bucketIdx];
    if (b.isFuture || parts.length === 0) {
      return [];
    }
    const isTokens: boolean = measure.kind === 'tokens';
    const maxVal: number = this.maxBucketValueFor(measure);
    const activeParts: Array<UsagePartDto> = [];
    let sumVal: number = 0;
    for (let i: number = 0; i < parts.length; i++) {
      const pt: UsagePartDto = parts[i];
      if (this.soloPartId.length > 0 && pt.id !== this.soloPartId) {
        continue;
      }
      const arr: Array<number> = isTokens ? pt.bucketTokens : pt.bucketSessions;
      const val: number = bucketIdx < arr.length ? arr[bucketIdx] : 0;
      if (val > 0) {
        activeParts.push(pt);
        sumVal += val;
      }
    }
    if (sumVal <= 0 || activeParts.length === 0) {
      return [];
    }
    const gap: number = 1.5;
    const barHeight: number = Math.max(3, Math.min(72, (sumVal / maxVal) * 72));
    const activeSegments: number = activeParts.length;
    const availH: number = Math.max(0, barHeight - gap * (activeSegments - 1));
    if (availH <= 0) {
      const dominant: UsagePartDto = activeParts[0];
      const singleSeg: StackedSegmentSpec = {
        id: dominant.id.length > 0 ? dominant.id : 'dominant-0',
        colorHex: this.partHexColor(dominant),
        heightVp: barHeight,
      };
      return [singleSeg];
    }

    const rawHeights: Array<number> = [];
    let rawTotal: number = 0;
    const minSlice: number = Math.min(1.0, availH / activeSegments);
    for (let i: number = activeParts.length - 1; i >= 0; i--) {
      const pt: UsagePartDto = activeParts[i];
      const arr: Array<number> = isTokens ? pt.bucketTokens : pt.bucketSessions;
      const val: number = bucketIdx < arr.length ? arr[bucketIdx] : 0;
      const h: number = Math.max(minSlice, (val / sumVal) * availH);
      rawHeights.push(h);
      rawTotal += h;
    }

    const scale: number = rawTotal > 0 ? availH / rawTotal : 1;
    const segs: Array<StackedSegmentSpec> = [];
    // Stack from top to bottom (reverse so busiest is at foot, never exceeding 72vp)
    let hIdx: number = 0;
    for (let i: number = activeParts.length - 1; i >= 0; i--) {
      const pt: UsagePartDto = activeParts[i];
      const seg: StackedSegmentSpec = {
        id: pt.id.length > 0 ? pt.id : `other-${i}`,
        colorHex: this.partHexColor(pt),
        heightVp: rawHeights[hIdx] * scale,
      };
      segs.push(seg);
      hIdx += 1;
    }
    return segs;
  }

  private solidBarHeightVp(measure: UsageMeasureDto, bucketIdx: number): number {
    const b: UsageBucketDto = measure.buckets[bucketIdx];
    if (b.isFuture) {
      return 3;
    }
    const v: number = this.bucketTotalValueFor(measure, bucketIdx);
    if (v <= 0) {
      return 3;
    }
    const maxVal: number = this.maxBucketValueFor(measure);
    return Math.max(3, Math.min(72, (v / maxVal) * 72));
  }

  private calloutPrimaryLine(measure: UsageMeasureDto, bucketIdx: number): string {
    if (bucketIdx < 0 || bucketIdx >= measure.buckets.length) {
      return '';
    }
    const b: UsageBucketDto = measure.buckets[bucketIdx];
    if (this.soloPartId.length > 0 && measure.allParts.length > 0) {
      for (let i: number = 0; i < measure.allParts.length; i++) {
        if (measure.allParts[i].id === this.soloPartId) {
          const val: number = this.bucketTotalValueFor(measure, bucketIdx);
          return measure.kind === 'tokens'
            ? `${formatLocalizedTokensText(val)} token`
            : L('%lld sessions', val);
        }
      }
    }
    return measure.kind === 'tokens' ? `${b.tokensText} token` : L('%lld sessions', b.sessions);
  }

  private calloutSecondaryLine(measure: UsageMeasureDto, bucketIdx: number): string {
    if (bucketIdx < 0 || bucketIdx >= measure.buckets.length) {
      return '';
    }
    const when: string = measure.buckets[bucketIdx].label;
    if (this.soloPartId.length > 0) {
      for (let i: number = 0; i < measure.allParts.length; i++) {
        if (measure.allParts[i].id === this.soloPartId) {
          return `${measure.allParts[i].name} · ${when}`;
        }
      }
    }
    return when;
  }

  private calloutPartsFor(measure: UsageMeasureDto, bucketIdx: number): Array<UsagePartDto> {
    if (
      this.soloPartId.length > 0 ||
      bucketIdx < 0 ||
      bucketIdx >= measure.buckets.length ||
      measure.parts.length === 0
    ) {
      return [];
    }
    const isTokens: boolean = measure.kind === 'tokens';
    const out: Array<UsagePartDto> = [];
    for (let i: number = 0; i < measure.parts.length; i++) {
      const pt: UsagePartDto = measure.parts[i];
      const arr: Array<number> = isTokens ? pt.bucketTokens : pt.bucketSessions;
      if (bucketIdx < arr.length && arr[bucketIdx] > 0) {
        out.push(pt);
      }
    }
    return out;
  }

  private calloutPartValueLabel(
    measure: UsageMeasureDto,
    pt: UsagePartDto,
    bucketIdx: number
  ): string {
    if (measure.kind === 'tokens') {
      const v: number = bucketIdx < pt.bucketTokens.length ? pt.bucketTokens[bucketIdx] : 0;
      return formatLocalizedTokensText(v);
    }
    const s: number = bucketIdx < pt.bucketSessions.length ? pt.bucketSessions[bucketIdx] : 0;
    return `${s}`;
  }

  private calloutOffsetX(isTokensCard: boolean): number {
    const measure: UsageMeasureDto = this.measureForCard(isTokensCard);
    const idx: number = this.pickedBucketForCard(isTokensCard);
    const count: number = Math.max(1, measure.buckets.length);
    const barCenterX: number = (this.chartWidthVp * (Math.max(0, idx) + 0.5)) / count;
    const tooltipW: number = isTokensCard ? this.tokenCalloutWidth : this.sessionCalloutWidth;
    return Math.min(
      Math.max(0, barCenterX - tooltipW / 2),
      Math.max(0, this.chartWidthVp - tooltipW)
    );
  }

  private handleChartAreaChange(newArea: Area): void {
    const w: number = Number(newArea.width);
    if (w > 100 && Math.abs(w - this.chartWidthVp) > 1) {
      this.chartWidthVp = w;
    }
  }

  private handleHourAxisAreaChange(newArea: Area): void {
    const w: number = Number(newArea.width);
    if (w > 100 && Math.abs(w - this.hourAxisWidthVp) > 1) {
      this.hourAxisWidthVp = w;
    }
  }

  private dayAxisFirstLabel(isTokensCard: boolean): string {
    const buckets: Array<UsageBucketDto> = this.measureForCard(isTokensCard).buckets;
    if (buckets.length === 0) {
      return '';
    }
    return formatDayAxisMonthDay(0, buckets.length, buckets[0].label);
  }

  private dayAxisMidLabel(isTokensCard: boolean): string {
    const buckets: Array<UsageBucketDto> = this.measureForCard(isTokensCard).buckets;
    if (buckets.length === 0) {
      return '';
    }
    const midIdx: number = Math.floor(buckets.length / 2);
    return formatDayAxisMonthDay(midIdx, buckets.length, buckets[midIdx].label);
  }

  private currentHourNowX(measure: UsageMeasureDto): number {
    const rawHour: number =
      measure.nowBucketIndex >= 0 && measure.nowBucketIndex < 24
        ? measure.nowBucketIndex
        : new Date().getHours();
    const frac: number = (Math.max(0, Math.min(23, rawHour)) + 0.5) / 24.0;
    return this.hourAxisWidthVp * frac;
  }

  private hourTickOffsetX(mark: number): number {
    const rawX: number = (this.hourAxisWidthVp * mark) / 24.0;
    const clampedCenter: number = Math.min(
      Math.max(rawX, 16),
      Math.max(16, this.hourAxisWidthVp - 16)
    );
    return clampedCenter - 20;
  }

  private hourNowOffsetX(measure: UsageMeasureDto): number {
    const rawNow: number = this.currentHourNowX(measure);
    const clampedCenter: number = Math.min(
      Math.max(rawNow, 18),
      Math.max(18, this.hourAxisWidthVp - 18)
    );
    return clampedCenter - 22;
  }

  private shouldShowHourMark(mark: number, measure: UsageMeasureDto): boolean {
    const markX: number = (this.hourAxisWidthVp * mark) / 24.0;
    const nowX: number = this.currentHourNowX(measure);
    return Math.abs(markX - nowX) > 30;
  }

  private heatmapCellMatrix(view: UsageViewDto): Array<Array<number>> {
    const weeks: number = Math.max(1, view.weeksCount);
    const matrix: Array<Array<number>> = [];
    for (let r: number = 0; r < 7; r++) {
      const rowArr: Array<number> = [];
      for (let c: number = 0; c < weeks; c++) {
        rowArr.push(-1);
      }
      matrix.push(rowArr);
    }
    const cells: Array<UsageHeatmapCellDto> = view.heatmapCells;
    for (let i: number = 0; i < cells.length; i++) {
      const cell: UsageHeatmapCellDto = cells[i];
      if (cell.inFuture) continue;
      if (cell.row >= 0 && cell.row < 7 && cell.col >= 0 && cell.col < weeks) {
        matrix[cell.row][cell.col] = Math.max(0, Math.min(4, cell.level));
      }
    }
    return matrix;
  }

  private isFirstBarInGroup(bars: Array<AgentLimitBarDto>, index: number): boolean {
    const grp: string = bars[index].group;
    if (grp.length === 0) return false;
    for (let i: number = 0; i < index; i++) {
      if (bars[i].group === grp) return false;
    }
    return true;
  }

  private measureForCard(isTokensCard: boolean): UsageMeasureDto {
    if (isTokensCard) {
      return this.usageView!.tokensMeasure;
    }
    return this.usageView!.sessionsMeasure;
  }

  private pickedBucketForCard(isTokensCard: boolean): number {
    return this.pickedBucketIdx;
  }

  private togglePickedBucketForCard(isTokensCard: boolean, idx: number): void {
    this.pickedBucketIdx = this.pickedBucketIdx === idx ? -1 : idx;
  }

  private dismissPickedBucketForCard(isTokensCard: boolean): void {
    this.pickedBucketIdx = -1;
  }

  @Builder
  wideTitle(tab: string, label: string) {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Text(label)
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.activeTab === tab ? this.palette.ink : this.palette.inkTertiary)
    }
    .buttonStyle(ButtonStyleMode.TEXTUAL)
    .backgroundColor(Color.Transparent)
    .borderRadius(10)
    .padding({ left: 8, right: 8, top: 6, bottom: 6 })
    .accessibilitySelected(this.activeTab === tab)
    .onClick(() => { this.switchTab(tab); })
  }

  build() {
    Column() {
      // Sheet Top Bar: circular 30x30 'xmark' Close button + reactive Segmented [Limits | Usage] pill + 30x30 Refresh button
      Row({ space: 10 }) {
        Button({ type: ButtonType.Circle, stateEffect: true }) {
          HermeshSymbol({
            name: 'xmark',
            sizeVp: 13.5,
            color: this.palette.inkSecondary,
            strokeWidth: 2.1,
          })
        }
        .width(30)
        .height(30)
        .buttonStyle(ButtonStyleMode.NORMAL)
        .backgroundColor(this.palette.surfaceElevated)
        .accessibilityText(L('Close'))
        .onClick(() => {
          AppStore.instance.closeSheet();
        })

        if (this.wideLayout) {
          this.wideTitle('limits', L('Limits'))
          this.wideTitle('usage', L('Usage'))
          Blank()
        } else {
          Blank()

          // Native CapsuleSegmentButtonV2 [Limits | Usage]
          HermeshSegmentControl({
            labels: [L('Limits'), L('Usage')],
            selectedIndex: this.activeTab === 'usage' ? 1 : 0,
            palette: this.palette,
            compact: true,
            onSelect: (idx: number) => {
              this.switchTab(idx === 1 ? 'usage' : 'limits');
            },
          })
            .width(176)

          Blank()
        }

        Button({ type: ButtonType.Circle, stateEffect: true }) {
          HermeshSymbol({
            name: 'arrow.clockwise',
            sizeVp: 14,
            color: this.palette.inkSecondary,
            strokeWidth: 2.0,
          })
        }
        .width(30)
        .height(30)
        .buttonStyle(ButtonStyleMode.NORMAL)
        .backgroundColor(this.palette.surfaceElevated)
        .id('stats-refresh').accessibilityText(L('Refresh'))
        .onClick(() => {
          this.refreshCurrent();
        })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 6, bottom: 10 })

      Refresh({ refreshing: $$this.refreshing }) {
        Scroll() {
          Column({ space: 14 }) {
            if (this.activeTab === 'limits') {
              this.renderLimitsTab()
            } else {
              this.renderUsageTab()
            }
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 4, bottom: 36 })
        }
        .width('100%')
        .height('100%')
        .align(Alignment.Top)
      }
      .layoutWeight(1)
      .onRefreshing(() => { this.refreshCurrent(); })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.palette.bg)
  }

  @Builder
  renderLimitsTab() {
    Column({ space: 12 }) {
      ForEach(
        this.limitCards,
        (card: AgentLimitCardDto) => {
          this.renderAgentLimitCard(card)
        },
        (card: AgentLimitCardDto) =>
          `lim-card-${card.machineId}-${card.agent}-${card.observedAtSec}-${card.observedText}-${card.stale}-${card.lowestLeftPercent}-${JSON.stringify(card.bars)}-${this.palette.isDark}`
      )

      Text(
        L(
          'Each provider gives its own limits: each computer asks Claude Code, Codex and Antigravity when it checks its agents, and running a task updates them too. Hermesh only passes them on and doesn’t read your accounts.'
        )
      )
        .fontSize(12)
        .lineHeight(17)
        .fontColor(this.palette.inkSecondary)
        .padding({ left: 4, right: 4, top: 2 })
    }
    .width('100%')
  }

  @Builder
  renderAgentLimitCard(card: AgentLimitCardDto) {
    Column({ space: 14 }) {
      Row({ space: 10 }) {
        AgentLogoView({
          agentId: card.agent,
          sizeVp: 30,
          isDark: this.palette.isDark,
        })

        Column({ space: 2 }) {
          Text(card.agentTitle)
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.ink)
          if (card.reportedByLine.length > 0) {
            Text(card.reportedByLine)
              .fontSize(11.5)
              .fontFeature('"tnum" 1')
              .fontColor(this.palette.inkSecondary)
              .maxLines(4)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        if (card.plan.length > 0) {
          Text(card.plan)
            .fontSize(11.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.inkSecondary)
            .padding({ left: 9, right: 9, top: 4, bottom: 4 })
            .backgroundColor(this.palette.surfaceElevated)
            .borderRadius(999)
        }
      }
      .width('100%')

      if (card.bars.length === 0) {
        Text(card.emptyHint)
          .fontSize(13.5)
          .fontColor(this.palette.inkSecondary)
          .width('100%')
      } else {
        ForEach(
          card.bars,
          (bar: AgentLimitBarDto, idx: number) => {
            Column({ space: 6 }) {
              if (this.isFirstBarInGroup(card.bars, idx)) {
                Text(bar.group)
                  .fontSize(13)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.palette.ink)
                  .padding({ top: idx === 0 ? 0 : 4 })
              }

              Row({ space: 6 }) {
                Text(bar.windowLabel)
                  .fontSize(13.5)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.ink)
                  .layoutWeight(1)
                Text(L('Left'))
                  .fontSize(12)
                  .fontColor(this.palette.inkSecondary)
                Text(`${bar.leftPercent}%`)
                  .fontSize(17)
                  .fontWeight(FontWeight.Bold)
                  .fontFeature('"tnum" 1')
                  .fontColor(bar.low ? this.palette.indicatorOrange : this.palette.ink)
              }
              .width('100%')
              .alignItems(VerticalAlign.Bottom)

              // indicatorOrange <= 20% low-quota bar
              Progress({
                value: Math.max(0, Math.min(100, bar.leftPercent)),
                total: 100,
                type: ProgressType.Linear,
              })
                .width('100%')
                .height(6)
                .color(
                  bar.low ? this.palette.indicatorOrange : hexWithAlpha(this.palette.ink, 0.4)
                )
                .backgroundColor(this.palette.surfaceElevated)
                .style({ strokeWidth: 6 })

              Text(bar.resetLabel)
                .fontSize(12)
                .fontFeature('"tnum" 1')
                .fontColor(this.palette.inkSecondary)
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          },
          (bar: AgentLimitBarDto) => `lim-bar-${card.agent}-${bar.id}-${bar.leftPercent}-${bar.low}-${bar.resetLabel}`
        )
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor(this.palette.surface)
    .borderRadius(26)
  }

  @Builder
  renderUsageTab() {
    Column({ space: 14 }) {
      // Top Controls Row: Group (None / Agents / Machines·Projects) + Range (Today / 7 Days / 30 Days) + Filters
      Row({ space: 6 }) {
        // Native CapsuleSegmentButtonV2 group segmented control
        HermeshSegmentControl({
          labels: [L('None · bars'), L('Agents · bars'), this.placeGroupLabel()],
          selectedIndex: this.usageGroup === 'agent' ? 1 : this.usageGroup === 'place' ? 2 : 0,
          palette: this.palette,
          compact: true,
          onSelect: (idx: number) => {
            this.setUsageGroup(idx === 1 ? 'agent' : idx === 2 ? 'place' : 'total');
          },
        })
          .layoutWeight(1)

        // Range dropdown pill
        Button({ type: ButtonType.Capsule, stateEffect: true }) {
          Row({ space: 4 }) {
            Text(this.rangeButtonTitle())
              .fontSize(12.5)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.rangeMenuOpen ? this.palette.brandAccent : this.palette.ink)
            Row() {
              HermeshSymbol({
                name: 'chevron.down',
                sizeVp: 11,
                color: this.rangeMenuOpen ? this.palette.brandAccent : this.palette.inkSecondary,
                strokeWidth: 2.1,
              })
            }
            .rotate({ angle: this.rangeMenuOpen ? 180 : 0 })
            .animation({ duration: 180, curve: Curve.FastOutSlowIn })
          }
        }
        .height(32)
        .padding({ left: 10, right: 10 })
        .buttonStyle(ButtonStyleMode.NORMAL)
        .backgroundColor(
          this.rangeMenuOpen ? this.palette.brandAccentSoft : this.palette.surfaceElevated
        )
        .onClick(() => {
          this.rangeMenuOpen = !this.rangeMenuOpen;
          this.filterMenuOpen = false;
        })

        // Filter menu button styled in brandAccent when filters active
        Button({ type: ButtonType.Capsule, stateEffect: true }) {
          Row({ space: 4 }) {
            HermeshSymbol({
              name: 'line.3.horizontal.decrease',
              sizeVp: 14,
              color:
                this.activeFilterChips().length > 0 || this.filterMenuOpen
                  ? this.palette.brandAccent
                  : this.palette.ink,
              strokeWidth: 2.0,
            })
            if (this.activeFilterChips().length > 0) {
              Text(`${this.activeFilterChips().length}`)
                .fontSize(12.5)
                .fontWeight(FontWeight.Bold)
                .fontFeature('"tnum" 1')
                .fontColor(this.palette.brandAccent)
            }
          }
        }
        .height(32)
        .padding({ left: 10, right: 10 })
        .buttonStyle(ButtonStyleMode.NORMAL)
        .backgroundColor(
          this.activeFilterChips().length > 0 || this.filterMenuOpen
            ? this.palette.brandAccentSoft
            : this.palette.surfaceElevated
        )
        .accessibilityText(L('Filters'))
        .onClick(() => {
          this.filterMenuOpen = !this.filterMenuOpen;
          this.rangeMenuOpen = false;
        })
      }
      .width('100%')

      // Range picker panel
      if (this.rangeMenuOpen) {
        Row({ space: 8 }) {
          ForEach(
            USAGE_RANGE_SPECS,
            (r: StringChoiceSpec) => {
              Button({ type: ButtonType.Capsule, stateEffect: true }) {
                Text(L(r.labelKey))
                  .fontSize(12.5)
                  .fontWeight(this.usageRange === r.id ? FontWeight.Bold : FontWeight.Regular)
                  .fontColor(this.usageRange === r.id ? $r('app.color.fixed_light_content') : this.palette.ink)
              }
              .height(30)
              .buttonStyle(ButtonStyleMode.NORMAL)
              .backgroundColor(
                this.usageRange === r.id ? this.palette.brandAccent : this.palette.surface
              )
              .padding({ left: 12, right: 12 })
              .accessibilitySelected(this.usageRange === r.id)
              .onClick(() => {
                this.setUsageRange(r.id);
              })
            },
            (r: StringChoiceSpec) => `rng-${r.id}-${this.usageRange}`
          )
        }
        .width('100%')
      }

      // Filter menus panel (Agent Provider / Environment·Project / Sender)
      if (this.filterMenuOpen && this.usageView !== null) {
        this.renderUsageFilterPanel(this.usageView!)
      }

      // Active removable filter chips styled in brandAccent + brandAccentSoft
      if (this.activeFilterChips().length > 0) {
        Scroll() {
          Row({ space: 6 }) {
            ForEach(
              this.activeFilterChips(),
              (chip: ActiveFilterChipSpec) => {
                Button({ type: ButtonType.Capsule, stateEffect: true }) {
                  Row({ space: 6 }) {
                    Text(chip.label)
                      .fontSize(12.5)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.palette.brandAccent)
                    HermeshSymbol({
                      name: 'xmark',
                      sizeVp: 10.5,
                      color: this.palette.brandAccent,
                      strokeWidth: 2.3,
                    })
                  }
                }
                .height(32)
                .padding({ left: 11, right: 11 })
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor(this.palette.brandAccentSoft)
                .onClick(() => {
                  this.clearActiveFilter(chip.id);
                })
              },
              (chip: ActiveFilterChipSpec) => `act-flt-${chip.id}-${chip.label}`
            )
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%')
      }

      if (this.usageFailed) {
        Text(L('Something went wrong')).fontColor(this.palette.danger).fontSize(14)
      }
      if (this.usageView !== null) {
        // Sessions Measure Card (72vp stacked bar chart)
        this.renderMeasureSection(false)

        // Token Measure Card (72vp stacked bar chart)
        this.renderMeasureSection(true)

        // 18x7 Last 18 Weeks declarative rounded-square brandAccent heatmap
        this.renderWeeksHeatmapSection(this.usageView!)

        Text(this.usageView!.footerText)
          .fontSize(12)
          .lineHeight(17)
          .fontColor(this.palette.inkSecondary)
          .padding({ left: 4, right: 4 })
      } else if (this.loadingUsage) {
        this.renderMeasureSkeleton(false)
        this.renderMeasureSkeleton(true)
        this.renderWeeksSkeleton()
      }
    }
    .width('100%')
  }

  @Builder
  renderUsageFilterPanel(view: UsageViewDto) {
    Column({ space: 10 }) {
      Text(L('Filters'))
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.palette.inkSecondary)

      // Native CapsuleSegmentButtonV2 filter sub-tabs
      HermeshSegmentControl({
        labels: [L('Agent Provider'), L('Environment / Project'), L('Sender')],
        selectedIndex: this.filterSubTab === 'place' ? 1 : this.filterSubTab === 'client' ? 2 : 0,
        palette: this.palette,
        compact: true,
        onSelect: (idx: number) => {
          this.filterSubTab = idx === 1 ? 'place' : idx === 2 ? 'client' : 'agent';
        },
      })
        .width('100%')

      if (this.filterSubTab === 'agent') {
        this.renderFilterChoiceRow(L('All'), '', this.filterAgent.length === 0, () => {
          this.filterAgent = '';
          this.reloadUsageData();
        })
        ForEach(
          view.choices.agents,
          (a: UsageChoiceItemDto) => {
            this.renderFilterChoiceRow(a.label, a.subtitle, this.filterAgent === a.id, () => {
              this.filterAgent = a.id;
              this.reloadUsageData();
            })
          },
          (a: UsageChoiceItemDto) => `flt-ag-${a.id}-${this.filterAgent === a.id}`
        )
      } else if (this.filterSubTab === 'place') {
        this.renderFilterChoiceRow(L('All'), '', this.filterMachineId.length === 0, () => {
          this.filterMachineId = '';
          this.filterProjectId = '';
          this.reloadUsageData();
        })
        ForEach(
          view.choices.machines,
          (m: UsageMachineChoiceDto) => {
            Column({ space: 2 }) {
              this.renderFilterChoiceRow(
                `${m.label} · ${L('All Projects')}`,
                m.subtitle,
                this.filterMachineId === m.id && this.filterProjectId.length === 0,
                () => {
                  this.filterMachineId = m.id;
                  this.filterProjectId = '';
                  this.reloadUsageData();
                }
              )
              ForEach(
                m.projects,
                (p: UsageChoiceItemDto) => {
                  this.renderFilterChoiceRow(
                    `  ${m.label}/${p.label}`,
                    p.subtitle,
                    this.filterMachineId === m.id && this.filterProjectId === p.id,
                    () => {
                      this.filterMachineId = m.id;
                      this.filterProjectId = p.id;
                      this.reloadUsageData();
                    }
                  )
                },
                (p: UsageChoiceItemDto) =>
                  `flt-proj-${m.id}-${p.id}-${this.filterMachineId === m.id && this.filterProjectId === p.id}`
              )
            }
          },
          (m: UsageMachineChoiceDto) =>
            `flt-m-${m.id}-${this.filterMachineId}-${this.filterProjectId}`
        )
      } else {
        this.renderFilterChoiceRow(L('All'), '', this.filterClient.length === 0, () => {
          this.filterClient = '';
          this.reloadUsageData();
        })
        ForEach(
          view.choices.clients,
          (c: UsageChoiceItemDto) => {
            this.renderFilterChoiceRow(c.label, c.subtitle, this.filterClient === c.id, () => {
              this.filterClient = c.id;
              this.reloadUsageData();
            })
          },
          (c: UsageChoiceItemDto) => `flt-cl-${c.id}-${this.filterClient === c.id}`
        )
      }
    }
    .width('100%')
    .padding(14)
    .backgroundColor(this.palette.surface)
    .borderRadius(20)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  renderFilterChoiceRow(title: string, subtitle: string, checked: boolean, onTap: () => void) {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Row({ space: 8 }) {
        Column({ space: 1 }) {
          Text(title)
            .fontSize(13.5)
            .fontWeight(checked ? FontWeight.Bold : FontWeight.Regular)
            .fontColor(checked ? this.palette.brandAccent : this.palette.ink)
          if (subtitle.length > 0) {
            Text(subtitle)
              .fontSize(11.5)
              .fontFeature('"tnum" 1')
              .fontColor(this.palette.inkSecondary)
          }
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        if (checked) {
          HermeshSymbol({
            name: 'checkmark',
            sizeVp: 14,
            color: this.palette.brandAccent,
            strokeWidth: 2.2,
          })
        }
      }
      .width('100%')
    }
    .borderRadius(0)
    .buttonStyle(ButtonStyleMode.TEXTUAL)
    .backgroundColor(Color.Transparent)
    .width('100%')
    .padding({ top: 6, bottom: 6 })
    .accessibilitySelected(checked)
    .onClick(() => {
      onTap();
    })
  }

  @Builder
  renderMeasureSection(isTokensCard: boolean) {
    Column({ space: 8 }) {
      // Measure Heading + Delta vs previous period
      Row() {
        Text(this.measureForCard(isTokensCard).heading)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette.inkSecondary)
          .layoutWeight(1)

        if (this.measureForCard(isTokensCard).deltaText.length > 0) {
          Text(this.measureForCard(isTokensCard).deltaText)
            .fontSize(12.5)
            .fontFeature('"tnum" 1')
            .fontColor(this.palette.inkSecondary)
        }
      }
      .width('100%')
      .padding({ left: 4, right: 4 })

      // Measure Card (borderless 26vp surface card; clip(false) so floating tooltip never clips)
      Column({ space: 14 }) {
        // 48fp Bold Hero value + unit
        Row({ space: 8 }) {
          Text(this.measureForCard(isTokensCard).bigValue)
            .fontSize(48)
            .fontWeight(FontWeight.Bold)
            .fontFeature('"tnum" 1')
            .fontColor(this.palette.ink)
            .maxLines(1)
          Text(this.measureForCard(isTokensCard).unitLabel)
            .fontSize(15)
            .fontColor(this.palette.inkSecondary)
            .padding({ bottom: 8 })
        }
        .alignItems(VerticalAlign.Bottom)

        // Legend with tap-to-solo when grouped by Agent / Machine / Project
        if (this.measureForCard(isTokensCard).parts.length > 0) {
          Column({ space: 3 }) {
            ForEach(
              this.foldedPartsFor(isTokensCard),
              (pt: UsagePartDto) => {
                Column({ space: 2 }) {
                  Row({ space: 8 }) {
                    Row()
                      .width(9)
                      .height(9)
                      .borderRadius(2.5)
                      .backgroundColor(this.partHexColor(pt))

                    Text(pt.isOther ? L('%lld others', this.measureForCard(isTokensCard).foldedCount) : pt.name)
                      .fontSize(13.5)
                      .fontWeight(
                        !pt.isOther && this.soloPartId === pt.id ? FontWeight.Bold : FontWeight.Regular
                      )
                      .fontColor(this.palette.ink)
                      .layoutWeight(1)

                    Text(isTokensCard ? pt.tokensText : `${pt.sessions}`)
                      .fontSize(13.5)
                      .fontWeight(FontWeight.Bold)
                      .fontFeature('"tnum" 1')
                      .fontColor(this.palette.ink)

                    Text(
                      `${isTokensCard ? pt.tokensSharePercent : pt.sessionsSharePercent}%`
                    )
                      .fontSize(12)
                      .fontFeature('"tnum" 1')
                      .fontColor(this.palette.inkSecondary)
                      .width(38)
                      .textAlign(TextAlign.End)

                    if (pt.isOther) {
                      HermeshSymbol({
                        name: 'chevron.down',
                        sizeVp: 10.5,
                        color: this.palette.inkTertiary,
                        strokeWidth: 2.0,
                      })
                    }
                  }
                  .width('100%')
                  .padding({ left: 8, right: 8, top: 6, bottom: 6 })
                  .backgroundColor(
                    !pt.isOther && this.soloPartId === pt.id
                      ? this.palette.surfaceElevated
                      : 'transparent'
                  )
                  .borderRadius(10)
                  .opacity(this.soloPartId.length > 0 && this.soloPartId !== pt.id ? 0.4 : 1.0)
                  .onClick(() => {
                    if (pt.isOther) {
                      this.toggleOtherParts();
                    } else {
                      this.toggleSoloPart(pt.id);
                    }
                  })

                }
                .width('100%')
              },
              (pt: UsagePartDto) =>
                `leg-${isTokensCard ? 'tok' : 'ses'}-${pt.id}-${pt.tokens}-${pt.sessions}-${this.soloPartId}-${this.otherOpened}`
            )
            if (this.measureForCard(isTokensCard).foldedCount > 0 && this.otherOpened) {
              Button({ type: ButtonType.Normal, stateEffect: true }) {
                Row({ space: 4 }) {
                  Text(L('Show Less')).fontSize(13.5).fontColor(this.palette.brandAccent)
                  HermeshSymbol({ name: 'chevron.up', sizeVp: 11, color: this.palette.brandAccent })
                }
              }
              .buttonStyle(ButtonStyleMode.TEXTUAL)
              .backgroundColor(Color.Transparent)
              .borderRadius(8)
              .width('100%')
              .height(34)
              .onClick(() => this.toggleOtherParts())
            }
          }
          .width('100%')
        }

        // 72vp Stacked Bar Chart + Floating Overlay Tooltip (ZERO layout height jump!)
        Stack({ alignContent: Alignment.BottomStart }) {
          Row({ space: this.usageRange === 'month' ? 2 : this.usageRange === 'week' ? 8 : 3 }) {
            ForEach(
              this.measureForCard(isTokensCard).buckets,
              (b: UsageBucketDto) => {
                Column() {
                  Blank()
                  if (
                    !b.isFuture &&
                    this.measureForCard(isTokensCard).parts.length > 0 &&
                    this.stackedSegmentsForBucket(this.measureForCard(isTokensCard), b.index).length >
                      0
                  ) {
                    Column({ space: 1.5 }) {
                      ForEach(
                        this.stackedSegmentsForBucket(this.measureForCard(isTokensCard), b.index),
                        (seg: StackedSegmentSpec) => {
                          Row()
                            .width('100%')
                            .height(seg.heightVp)
                            .backgroundColor(seg.colorHex)
                        },
                        (seg: StackedSegmentSpec) =>
                          `seg-${isTokensCard ? 'tok' : 'ses'}-${b.index}-${seg.id}-${seg.heightVp}`
                      )
                    }
                    .width('100%')
                    .borderRadius(this.usageRange === 'week' ? 5 : 3)
                    .clip(true)
                  } else {
                    Row()
                      .width('100%')
                      .height(this.solidBarHeightVp(this.measureForCard(isTokensCard), b.index))
                      .borderRadius(this.usageRange === 'week' ? 5 : 3)
                      .backgroundColor(
                        b.isFuture
                          ? this.palette.borderSubtle
                          : b.isCurrent
                            ? this.palette.brandAccent
                            : hexWithAlpha(this.palette.ink, 0.32)
                      )
                  }
                }
                .layoutWeight(1)
                .height(72)
                .opacity(
                  this.pickedBucketForCard(isTokensCard) >= 0 &&
                    this.pickedBucketForCard(isTokensCard) !== b.index
                    ? 0.35
                    : 1.0
                )
                .onClick(() => {
                  if (!b.isFuture) {
                    this.togglePickedBucketForCard(isTokensCard, b.index);
                  }
                })
              },
              (b: UsageBucketDto) =>
                `bar-${isTokensCard ? 'tok' : 'ses'}-${b.index}-${b.tokens}-${b.sessions}-${this.soloPartId}-${this.pickedBucketForCard(isTokensCard)}`
            )
          }
          .width('100%')
          .height(72)

          // Floating overlay callout tooltip measures independently of the bars
          if (
            this.pickedBucketForCard(isTokensCard) >= 0 &&
            this.pickedBucketForCard(isTokensCard) <
              this.measureForCard(isTokensCard).buckets.length
          ) {
            Column({ space: 3 }) {
              Text(
                this.calloutPrimaryLine(
                  this.measureForCard(isTokensCard),
                  this.pickedBucketForCard(isTokensCard)
                )
              )
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontFeature('"tnum" 1')
                .fontColor(this.palette.ink)

              Text(
                this.calloutSecondaryLine(
                  this.measureForCard(isTokensCard),
                  this.pickedBucketForCard(isTokensCard)
                )
              )
                .fontSize(11.5)
                .fontFeature('"tnum" 1')
                .fontColor(this.palette.inkSecondary)

              if (
                this.calloutPartsFor(
                  this.measureForCard(isTokensCard),
                  this.pickedBucketForCard(isTokensCard)
                ).length > 0
              ) {
                Divider()
                  .strokeWidth(0.5)
                  .color(this.palette.separator)
                  .margin({ top: 3, bottom: 3 })

                ForEach(
                  this.calloutPartsFor(
                    this.measureForCard(isTokensCard),
                    this.pickedBucketForCard(isTokensCard)
                  ),
                  (pt: UsagePartDto) => {
                    Row({ space: 6 }) {
                      Row()
                        .width(8)
                        .height(8)
                        .borderRadius(2)
                        .backgroundColor(this.partHexColor(pt))
                      Text(pt.name)
                        .fontSize(12)
                        .fontColor(this.palette.ink)
                        .maxLines(2)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .flexShrink(1)
                      Text(
                        this.calloutPartValueLabel(
                          this.measureForCard(isTokensCard),
                          pt,
                          this.pickedBucketForCard(isTokensCard)
                        )
                      )
                        .fontSize(12)
                        .constraintSize({ maxWidth: this.chartWidthVp * 0.55 })
                        .wordBreak(WordBreak.BREAK_ALL)
                        .fontWeight(FontWeight.Bold)
                        .fontFeature('"tnum" 1')
                        .fontColor(this.palette.ink)
                    }
                    .constraintSize({ maxWidth: this.chartWidthVp - 22 })
                  },
                  (pt: UsagePartDto) =>
                    `call-pt-${isTokensCard ? 'tok' : 'ses'}-${pt.id}-${this.pickedBucketForCard(isTokensCard)}`
                )
              }
            }
            .constraintSize({ maxWidth: this.chartWidthVp })
            .onSizeChange((_old: SizeOptions, size: SizeOptions) => {
              if (isTokensCard) this.tokenCalloutWidth = Number(size.width);
              else this.sessionCalloutWidth = Number(size.width);
            })
            .padding({ left: 11, right: 11, top: 8, bottom: 8 })
            .backgroundColor(this.palette.popover)
            .borderRadius(13)
            .border({ width: 0.5, color: this.palette.border })
            .shadow(
              this.palette.isDark
                ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
                : { radius: 16, color: 'rgba(0, 0, 0, 0.20)', offsetX: 0, offsetY: 4 }
            )
            .alignItems(HorizontalAlign.Start)
            .position({ x: this.calloutOffsetX(isTokensCard), y: -8 })
            .translate({ y: '-100%' })
            .onClick(() => {
              this.dismissPickedBucketForCard(isTokensCard);
            })
          }
        }
        .width('100%')
        .clip(false)
        .zIndex(10)
        .onAreaChange((_oldArea: Area, newArea: Area) => {
          this.handleChartAreaChange(newArea);
        })
        .gesture(
          PanGesture({ fingers: 1, direction: PanDirection.Horizontal, distance: 1 })
            .onActionStart((event: GestureEvent) => {
              if (event.fingerList.length > 0) {
                const idx: number = this.bucketIndexForChartX(
                  event.fingerList[0].localX,
                  this.measureForCard(isTokensCard)
                );
                this.setPickedBucketForCard(isTokensCard, idx);
              }
            })
            .onActionUpdate((event: GestureEvent) => {
              if (event.fingerList.length > 0) {
                const idx: number = this.bucketIndexForChartX(
                  event.fingerList[0].localX,
                  this.measureForCard(isTokensCard)
                );
                this.setPickedBucketForCard(isTokensCard, idx);
              }
            })
        )

        // Axis labels under 72vp chart: dynamic 24h HourAxis or month+day DayAxis with brandAccent 'Now' / 'Today'
        if (this.usageRange === 'today') {
          Stack({ alignContent: Alignment.TopStart }) {
            ForEach(
              HOUR_AXIS_MARKS,
              (mark: number) => {
                if (this.shouldShowHourMark(mark, this.measureForCard(isTokensCard))) {
                  Text(mark === 0 || mark === 24 ? L('%lld h', mark) : `${mark}`)
                    .fontSize(11)
                    .fontFeature('"tnum" 1')
                    .fontColor(this.palette.inkTertiary)
                    .width(40)
                    .textAlign(TextAlign.Center)
                    .offset({ x: this.hourTickOffsetX(mark), y: 0 })
                }
              },
              (mark: number) =>
                `hr-mark-${isTokensCard ? 'tok' : 'ses'}-${mark}-${this.hourAxisWidthVp}-${this.measureForCard(isTokensCard).nowBucketIndex}`
            )

            Text(L('Now'))
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontFeature('"tnum" 1')
              .fontColor(this.palette.brandAccent)
              .width(44)
              .textAlign(TextAlign.Center)
              .offset({ x: this.hourNowOffsetX(this.measureForCard(isTokensCard)), y: 0 })
          }
          .width('100%')
          .height(14)
          .onAreaChange((_oldArea: Area, newArea: Area) => {
            this.handleHourAxisAreaChange(newArea);
          })
        } else if (this.measureForCard(isTokensCard).buckets.length > 0) {
          Row() {
            Text(this.dayAxisFirstLabel(isTokensCard))
              .fontSize(11)
              .fontFeature('"tnum" 1')
              .fontColor(this.palette.inkTertiary)
            Blank()
            Text(this.dayAxisMidLabel(isTokensCard))
              .fontSize(11)
              .fontFeature('"tnum" 1')
              .fontColor(this.palette.inkTertiary)
            Blank()
            Text(L('Today'))
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontFeature('"tnum" 1')
              .fontColor(this.palette.brandAccent)
          }
          .width('100%')
        }

        Divider().strokeWidth(0.5).color(this.palette.separator)

        // Facts row
        Row({ space: 8 }) {
          ForEach(
            this.measureForCard(isTokensCard).facts,
            (fact: UsageFactDto) => {
              Column({ space: 2 }) {
                Text(fact.label)
                  .fontSize(11.5)
                  .fontColor(this.palette.inkSecondary)
                Text(fact.value)
                  .fontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .fontFeature('"tnum" 1')
                  .fontColor(this.palette.ink)
                  .maxLines(1)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
            },
            (fact: UsageFactDto) =>
              `fact-${isTokensCard ? 'tok' : 'ses'}-${fact.label}-${fact.value}`
          )
        }
        .width('100%')
      }
      .width('100%')
      .padding({ left: 18, right: 18, top: 16, bottom: 14 })
      .backgroundColor(this.palette.surface)
      .borderRadius(26)
      .clip(false)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
  }

  @Builder
  renderWeeksHeatmapSection(view: UsageViewDto) {
    Column({ space: 8 }) {
      Row() {
        Text(L('Last 18 Weeks'))
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette.inkSecondary)
          .layoutWeight(1)

        Text(L('%lld active days · %lld-day streak', view.activeDays, view.streakDays))
          .fontSize(12.5)
          .fontFeature('"tnum" 1')
          .fontColor(this.palette.inkSecondary)
      }
      .width('100%')
      .padding({ left: 4, right: 4 })

      Column({ space: 3 }) {
        ForEach(
          this.heatmapCellMatrix(view),
          (rowLevels: Array<number>, rowIdx: number) => {
            Row({ space: 3 }) {
              ForEach(
                rowLevels,
                (lvl: number, colIdx: number) => {
                  Row()
                    .layoutWeight(1)
                    .aspectRatio(1)
                    .borderRadius(2.5)
                    .backgroundColor(
                      lvl < 0
                        ? Color.Transparent
                        : hexWithAlpha(this.palette.brandAccent, HEATMAP_LEVEL_ALPHAS[lvl])
                    )
                },
                (lvl: number, colIdx: number) => `hm-${rowIdx}-${colIdx}-${lvl}-${this.palette.brandAccent}`
              )
            }
            .width('100%')
          },
          (_rowLevels: Array<number>, rowIdx: number) => `hm-row-${rowIdx}-${view.weeksCount}-${this.palette.brandAccent}`
        )
      }
      .width('100%')
      .padding(14)
      .backgroundColor(this.palette.surface)
      .borderRadius(26)
    }
    .width('100%')
  }

  @Builder
  skeletonBlock(w: number, h: number, radius: number, bottom: number) {
    Row().width(w).height(h).borderRadius(radius)
      .backgroundColor(this.palette.fill)
      .margin({ bottom: bottom })
  }

  @Builder
  renderMeasureSkeleton(isTokensCard: boolean) {
    Column({ space: 8 }) {
      Row() {
        Text(isTokensCard ? 'Token' : L('Sessions'))
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette.inkSecondary)
          .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: 4, right: 4 })

      Column({ space: 14 }) {
        Row({ space: 8 }) {
          this.skeletonBlock(120, 40, 8, 0)
          this.skeletonBlock(64, 14, 5, 8)
        }
        .alignItems(VerticalAlign.Bottom)

        Row({ space: 8 }) {
          this.skeletonBlock(140, 20, 6, 0)
        }
        .width('100%')

        Row({ space: this.usageRange === 'month' ? 2 : this.usageRange === 'week' ? 8 : 3 }) {
          ForEach(
            [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
            (i: number) => {
              Column() {
                Blank()
                Row()
                  .width('100%')
                  .height(12 + ((i * 17) % 48))
                  .borderRadius(this.usageRange === 'week' ? 5 : 3)
                  .backgroundColor(this.palette.fill)
              }
              .layoutWeight(1)
              .height(72)
            },
            (i: number) => `skel-bar-${isTokensCard ? 'tok' : 'ses'}-${i}`
          )
        }
        .width('100%')
        .height(72)

        Row({ space: 8 }) {
          ForEach(
            [0, 1, 2],
            (i: number) => {
              Column({ space: 4 }) {
                this.skeletonBlock(48, 10, 4, 0)
                this.skeletonBlock(64, 14, 4, 0)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
            },
            (i: number) => `skel-fact-${isTokensCard ? 'tok' : 'ses'}-${i}`
          )
        }
        .width('100%')
      }
      .width('100%')
      .padding({ left: 18, right: 18, top: 16, bottom: 14 })
      .backgroundColor(this.palette.surface)
      .borderRadius(26)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
  }

  @Builder
  renderWeeksSkeleton() {
    Column({ space: 8 }) {
      Row() {
        Text(L('Last 18 Weeks'))
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette.inkSecondary)
          .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: 4, right: 4 })

      Column({ space: 3 }) {
        ForEach(
          [0, 1, 2, 3, 4, 5, 6],
          (row: number) => {
            Row({ space: 3 }) {
              ForEach(
                [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17],
                (col: number) => {
                  Row()
                    .layoutWeight(1)
                    .aspectRatio(1)
                    .borderRadius(2.5)
                    .backgroundColor(this.palette.fill)
                },
                (col: number) => `skel-cell-${row}-${col}`
              )
            }
            .width('100%')
          },
          (row: number) => `skel-row-${row}`
        )
      }
      .width('100%')
      .padding(14)
      .backgroundColor(this.palette.surface)
      .borderRadius(26)
    }
    .width('100%')
  }
}
