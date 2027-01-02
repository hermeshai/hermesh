// Root Stage Page (`pages/Index`) for Hermesh on HarmonyOS NEXT:
//   - Hosts hidden offscreen ArkWeb workers for Shiki 242-language syntax highlighting
//     and Mermaid vector PDF diagram rasterization
//   - Implements 1:1 Android/iOS RootView + MainView + SideMenu/Rail/Sidebar + 53-Route NavStack
//     + AccountSheet + 25-SheetKind SheetHost + Demo Mode bar + hardware back stack handling
//   - Renders global Computer Control screen overlay, HUKS hardware-signing sheet,
//     2-digit MatchCard, problem alert, and 6-second Undo Toast.

import { appTheme } from '../design/Palette';
import { ColorMetrics, LengthMetrics, uiMaterial } from '@kit.ArkUI';
import { HdsSnackBar, SnackBarIconType, SnackBarOperationType } from '@kit.UIDesignKit';
import {
  triggerHaptic,
  DARK_PALETTE,
  hermeshImmersiveMaterial,
  HermeshSymbol,
  MovingMarkView,
  NativeConfirmDialogHost,
  paletteForMode,
} from '../design/Theme';
import {
  createEmptyWorldSnapshot,
  HerMainStateDto,
  JoinMatchResult,
  L,
  SessionCardDto,
  SigningBatchDto,
  WorldSnapshotDto,
  clampMenuWidth,
} from '../gen/hermesh_sdk';
import {
  ActiveScreenConfig,
  AppRouteEntry,
  AppSheetEntry,
  AppStore,
  createRouteEntry,
  UndoToastState,
} from '../model/AppModel';
import { RenderBridgeManager } from '../render/RenderEngines';
import {
  EnvironmentsGrantsRouteView,
  ManagementSheetDispatcherView,
} from '../views/EnvironmentsGrantsAccountView';
import { EnvironmentsPane } from '../views/EnvironmentsPane';
import { HerPane } from '../views/HerAndOfficeView';
import { HerOfficeSheetView, HerWorkbookSheetView } from '../views/HerOfficeAndWorkbookView';
import { HerRouteDispatcherView } from '../views/HerSubPagesView';
import {
  ImportSessionsSheetView,
  NewSessionView,
  SessionSearchSheetView,
} from '../views/NewSessionView';
import { OnboardingView, PostSetupGuideView } from '../views/OnboardingView';
import {
  JoinMatchOverlay,
  PairingApprovalSheetView,
  ScreenControlOverlay,
  SigningModalOverlay,
} from '../views/ScreenAndSigningOverlays';
import {
  SessionAttachmentRouteView,
  SessionDetailView,
  SessionFileRouteView,
  SessionFolderRouteView,
} from '../views/SessionDetailView';
import {
  AcceptShareSheetView,
  MigrateSessionSheetView,
  PublishSessionSheetView,
  SessionChangesSheetView,
  SessionInfoSheetView,
  SessionShareSheetView,
} from '../views/SessionMigrationAndShareSheets';
import {
  CompactRailView,
  DrawerSidebarView,
  UsageLimitsSheetView,
} from '../views/SidebarView';

function isHerRouteKind(kind: string): boolean {
  return (
    kind === 'HerSettings' ||
    kind === 'HerConnectors' ||
    kind === 'HerConnector' ||
    kind === 'HerConnectorTools' ||
    kind === 'HerConnectorGroup' ||
    kind === 'HerChannels' ||
    kind === 'HerChannelAdd' ||
    kind === 'HerChannelAccount' ||
    kind === 'HerChannelPlace' ||
    kind === 'Progress' ||
    kind === 'ProgressAgent' ||
    kind === 'Routines' ||
    kind === 'Routine' ||
    kind === 'RoutineRun' ||
    kind === 'HerFiles' ||
    kind === 'HerMemory' ||
    kind === 'HerModel' ||
    kind === 'HerModelChoice' ||
    kind === 'HerProvider' ||
    kind === 'HerEnvironment' ||
    kind === 'HerStorage' ||
    kind === 'HerConsole' ||
    kind === 'HerSkills' ||
    kind === 'HerSkill' ||
    kind === 'HerSearch' ||
    kind === 'HerBrowser'
  );
}

function isFullHeightSheet(kind: string): boolean {
  return (
    kind === 'UsageLimits' ||
    kind === 'Search' ||
    kind === 'ImportSessions' ||
    kind === 'SessionInfo' ||
    kind === 'HerOffice' ||
    kind === 'HerWorkbook' ||
    kind === 'AddProject' ||
    kind === 'AddGroup' ||
    kind === 'Scope' ||
    kind === 'Share' ||
    kind === 'Publish' ||
    kind === 'MigrateSession'
  );
}

function isResizableDetentSheet(kind: string): boolean {
  return kind === 'SessionChanges' || kind === 'ShareWho' || kind === 'AcceptShare';
}

function isSheetHostFillingHeight(kind: string): boolean {
  return isFullHeightSheet(kind) || isResizableDetentSheet(kind);
}

@Entry
@Component
struct Index {
  @State phase: string = AppStore.instance.phase;
  @State bootError: string = AppStore.instance.bootError;
  @State isDemo: boolean = AppStore.instance.isDemo;
  @State darkMode: boolean = AppStore.instance.darkMode;
  @State wideLayout: boolean = AppStore.instance.wideLayout;
  @State windowWidthVp: number = AppStore.instance.windowWidthVp;
  @State topInsetVp: number = AppStore.instance.topInsetVp;
  @Provide workspaceBottomVp: number = AppStore.instance.workspaceBottomVp;
  @State bottomInsetVp: number = AppStore.instance.bottomInsetVp;
  @State keyboardHeightVp: number = AppStore.instance.keyboardHeightVp;

  @State root: string = AppStore.instance.root;
  @State selectedSessionId: string = AppStore.instance.selectedSessionId;
  @State selectedMachineId: string = AppStore.instance.selectedMachineId;
  @State routeStack: Array<AppRouteEntry> = AppStore.instance.routeStack;
  @State activeSheet: AppSheetEntry | null = AppStore.instance.activeSheet;
  @State sheetHostOpen: boolean = false;
  @State accountSheetOpen: boolean = AppStore.instance.accountSheetOpen;
  @State accountRouteStack: Array<AppRouteEntry> = AppStore.instance.accountRouteStack;
  @State drawerOpen: boolean = AppStore.instance.drawerOpen;
  @State sidebarExpanded: boolean = AppStore.instance.isSidebarExpanded();
  @State menuWidth: number = AppStore.instance.menuWidth;
  private dragStartWidth: number = 0;
  @State guideState: string = AppStore.instance.guideState;

  @State world: WorldSnapshotDto = AppStore.instance.world ?? createEmptyWorldSnapshot();
  @State herState: HerMainStateDto = AppStore.instance.herState;
  @State backgroundEpoch: number = AppStore.instance.backgroundEpoch;
  @State signingBatch: SigningBatchDto | null = AppStore.instance.signingBatch;
  @State signingBusy: boolean = AppStore.instance.signingBusy;
  @State signingError: string = AppStore.instance.signingError;
  @State joinMatch: JoinMatchResult | null = AppStore.instance.joinMatchOverlay;
  @State activeScreen: ActiveScreenConfig | null = AppStore.instance.activeScreen;
  @State toast: UndoToastState | null = AppStore.instance.toast;
  @State problemAlert: string = AppStore.instance.problemAlert;
  @State drawerDragOffsetVp: number = 0;
  @State drawerMounted: boolean = AppStore.instance.drawerOpen;
  @State onboardingRevealOpacity: number = 0;
  @State onboardingRevealVisible: boolean = false;

  private unsubscribe: (() => void) | null = null;
  private dragStartX: number = 0;
  private dragStartY: number = 0;
  private drawerUnmountTimer: number = -1;
  private onboardingRevealTimer: number = -1;
  private prevPhase: string = AppStore.instance.phase;
  private prevWideLayout: boolean = AppStore.instance.wideLayout;
  private prevWindowWidthVp: number = AppStore.instance.windowWidthVp;
  private lastPresentedToast: UndoToastState | null = null;
  private activeSnackBar: HdsSnackBar | null = null;

  aboutToAppear(): void {
    this.syncFromStore();
    this.unsubscribe = AppStore.instance.subscribe(() => {
      this.syncFromStore();
    });
  }

  aboutToDisappear(): void {
    if (this.unsubscribe !== null) {
      this.unsubscribe();
      this.unsubscribe = null;
    }
    if (this.drawerUnmountTimer >= 0) {
      clearTimeout(this.drawerUnmountTimer);
      this.drawerUnmountTimer = -1;
    }
    if (this.onboardingRevealTimer >= 0) {
      clearTimeout(this.onboardingRevealTimer);
      this.onboardingRevealTimer = -1;
    }
    this.dismissActiveSnackBar();
  }

  private dismissActiveSnackBar(): void {
    if (this.activeSnackBar !== null) {
      try {
        this.activeSnackBar.dismiss();
      } catch {
      }
      this.activeSnackBar = null;
    }
  }

  private presentNativeToast(nextToast: UndoToastState | null): void {
    if (nextToast === this.lastPresentedToast) return;
    this.dismissActiveSnackBar();
    this.lastPresentedToast = nextToast;
    if (nextToast === null) return;
    const bottomOffsetVp: number = (this.keyboardHeightVp > 0 ? 12 : this.bottomInsetVp) + (this.isDemo && this.keyboardHeightVp === 0 ? 68 : 20);
    if (!nextToast.canUndo) {
      try {
        this.getUIContext().getPromptAction().showToast({
          message: nextToast.message,
          duration: 2400,
          bottom: bottomOffsetVp,
          systemMaterial: hermeshImmersiveMaterial(this.darkMode, uiMaterial.ImmersiveStyle.THICK, false),
        });
      } catch {
      }
      return;
    }
    try {
      const uiCtx = this.getUIContext();
      const bar = new HdsSnackBar(uiCtx);
      const toastRef: UndoToastState = nextToast;
      this.activeSnackBar = bar;
      bar.show(
        {
          icon: $r('sys.symbol.info_circle'),
          iconType: SnackBarIconType.SMALL,
        },
        {
          content: toastRef.message,
        },
        {
          operationType: SnackBarOperationType.TEXT_ONLY,
          content: L('Undo'),
          contentColor: ColorMetrics.resourceColor(paletteForMode(this.darkMode).accentText),
          onContentClick: () => {
            toastRef.onUndo();
            AppStore.instance.dismissToast();
          },
        },
        {
          duration: 5000,
          keyboardDownAvoidHeight: LengthMetrics.vp(bottomOffsetVp),
        }
      );
    } catch {
      try {
        this.getUIContext().getPromptAction().showToast({
          message: nextToast.message,
          duration: 2400,
          bottom: bottomOffsetVp,
        });
      } catch {
      }
    }
  }

  onBackPress(): boolean {
    return AppStore.instance.handleBackPress();
  }

  private syncFromStore(): void {
    const s = AppStore.instance;
    const enteringReadyFromOnboarding = this.prevPhase === 'Onboarding' && s.phase === 'Ready';
    this.prevPhase = s.phase;

    const crossedWideBoundary =
      this.prevWideLayout !== s.wideLayout ||
      (this.prevWindowWidthVp < 722) !== (s.windowWidthVp < 722);
    this.prevWideLayout = s.wideLayout;
    this.prevWindowWidthVp = s.windowWidthVp;
    if (crossedWideBoundary && (s.drawerOpen || this.drawerDragOffsetVp !== 0)) {
      this.drawerDragOffsetVp = 0;
      this.drawerMounted = false;
      if (s.drawerOpen) {
        s.drawerOpen = false;
      }
    }

    if (s.drawerOpen) {
      if (this.drawerUnmountTimer >= 0) {
        clearTimeout(this.drawerUnmountTimer);
        this.drawerUnmountTimer = -1;
      }
      this.drawerMounted = true;
    } else if (this.drawerMounted && this.drawerDragOffsetVp === 0 && this.drawerUnmountTimer < 0) {
      this.drawerUnmountTimer = setTimeout(() => {
        this.drawerUnmountTimer = -1;
        if (!this.drawerOpen && this.drawerDragOffsetVp === 0) {
          this.drawerMounted = false;
        }
      }, 260);
    }

    if (enteringReadyFromOnboarding) {
      if (this.onboardingRevealTimer >= 0) {
        clearTimeout(this.onboardingRevealTimer);
      }
      this.onboardingRevealVisible = true;
      this.onboardingRevealOpacity = 1;
      setTimeout(() => {
        this.onboardingRevealOpacity = 0;
      }, 16);
      this.onboardingRevealTimer = setTimeout(() => {
        this.onboardingRevealTimer = -1;
        this.onboardingRevealVisible = false;
      }, 950);
    }

    this.phase = s.phase;
    this.bootError = s.bootError;
    this.isDemo = s.isDemo;
    this.darkMode = s.darkMode;
    this.wideLayout = s.wideLayout;
    this.windowWidthVp = s.windowWidthVp;
    this.topInsetVp = s.topInsetVp;
    this.bottomInsetVp = s.bottomInsetVp;
    this.workspaceBottomVp = s.workspaceBottomVp;
    this.keyboardHeightVp = s.keyboardHeightVp;
    this.root = s.root;
    this.selectedSessionId = s.selectedSessionId;
    this.selectedMachineId = s.selectedMachineId;
    this.routeStack = s.routeStack;
    // Keep the large UsageLimits sheet and its content stable until native dismissal finishes.
    this.sheetHostOpen = s.activeSheet !== null && s.phase === 'Ready';
    if (s.activeSheet !== null || this.activeSheet?.kind !== 'UsageLimits') {
      this.activeSheet = s.activeSheet;
    }
    this.accountSheetOpen = s.accountSheetOpen;
    this.accountRouteStack = s.accountRouteStack;
    this.drawerOpen = s.drawerOpen;
    this.sidebarExpanded = s.isSidebarExpanded();
    if (this.dragStartWidth === 0) this.menuWidth = s.menuWidth;
    this.guideState = s.guideState;
    this.world = s.world;
    this.herState = s.herState;
    this.backgroundEpoch = s.backgroundEpoch;
    this.signingBatch = s.signingBatch;
    this.signingBusy = s.signingBusy;
    if (!this.signingError && !this.problemAlert && (s.signingError || s.problemAlert)) triggerHaptic('error');
    this.signingError = s.signingError;
    this.joinMatch = s.joinMatchOverlay;
    this.activeScreen = s.activeScreen;
    this.toast = s.toast;
    this.presentNativeToast(s.toast);
    this.problemAlert = s.problemAlert;
  }

  private topMainRoute(): AppRouteEntry | null {
    if (this.routeStack.length === 0) return null;
    return this.routeStack[this.routeStack.length - 1];
  }

  // Beside the page on a wide screen: right swipe on the rail expands the menu, left swipe on the menu shrinks it.
  private setSidebarRailAnimated(rail: boolean): void {
    AppStore.instance.dismissKeyboard();
    animateTo({ duration: 280, curve: Curve.FastOutSlowIn }, () => {
      AppStore.instance.setMenuRail(rail);
      this.sidebarExpanded = AppStore.instance.isSidebarExpanded();
      this.menuWidth = AppStore.instance.menuWidth;
    });
  }

  private topAccountRoute(): AppRouteEntry | null {
    if (this.accountRouteStack.length === 0) return null;
    return this.accountRouteStack[this.accountRouteStack.length - 1];
  }

  private findSessionCard(sid: string): SessionCardDto | null {
    if (sid.length === 0) return null;
    for (let i: number = 0; i < this.world.sessions.length; i++) {
      if (this.world.sessions[i].sessionId === sid) {
        return this.world.sessions[i];
      }
    }
    return null;
  }

  private isHerSessionId(sid: string): boolean {
    if (AppStore.instance.isKnownHerSession(sid)) {
      return true;
    }
    const card = this.findSessionCard(sid);
    return card !== null && card.isHer;
  }

  private isSigningModalVisible(): boolean {
    return (
      this.signingBatch !== null &&
      !(
        this.signingBusy &&
        this.signingError.length === 0 &&
        (this.signingBatch.expected === true || AppStore.instance.e2eAllowNoPin)
      )
    );
  }

  private sheetHostDetents(): [SheetSize | Length, (SheetSize | Length)?] | undefined {
    if (this.activeSheet !== null && isResizableDetentSheet(this.activeSheet.kind)) {
      return [SheetSize.MEDIUM, SheetSize.LARGE];
    }
    return undefined;
  }

  private sheetHostHeight(): SheetSize {
    if (this.activeSheet?.kind === 'SessionChanges') return SheetSize.MEDIUM;
    if (this.activeSheet !== null && isFullHeightSheet(this.activeSheet.kind)) {
      return SheetSize.LARGE;
    }
    return SheetSize.FIT_CONTENT;
  }

  build() {
    WithTheme({
      theme: appTheme(this.darkMode),
      colorMode: this.darkMode ? ThemeColorMode.DARK : ThemeColorMode.LIGHT,
    }) {
      Stack() {
        this.renderShell()
      }
      .backgroundColor(paletteForMode(this.darkMode).bg)
      .width('100%')
      .height('100%')
    }
  }

  @Builder
  renderShell() {
    Stack() {
      // Hidden offscreen ArkWeb workers for Shiki 242-lang & Mermaid vector PDF rendering
      Stack() {
        Web({ src: 'about:blank', controller: RenderBridgeManager.instance.shikiController })
          .width(10)
          .height(10)
          .opacity(0.01)
          .javaScriptAccess(true)
          .fileAccess(false)
          .onlineImageAccess(false)
          .onControllerAttached(() => {
            const proxy = RenderBridgeManager.instance.getGrammarProxy();
            if (proxy !== null) {
              try {
                RenderBridgeManager.instance.shikiController.registerJavaScriptProxy(
                  proxy,
                  'HermeshGrammars',
                  ['read']
                );
              } catch {
                // Ignore duplicate proxy registration
              }
            }
          })
          .onPageEnd(() => {
            const script = RenderBridgeManager.instance.getShikiScript();
            if (script.length > 0) {
              RenderBridgeManager.instance.shikiController
                .runJavaScript('globalThis.readLanguage = function(n){ return HermeshGrammars.read(n); };\n' + script)
                .then(() => {
                  RenderBridgeManager.instance.markShikiReady();
                })
                .catch(() => {});
            }
          })

        Web({ src: 'https://diagram.invalid/index.html', controller: RenderBridgeManager.instance.mermaidController })
          .width(800)
          .height(600)
          .opacity(0.01)
          .javaScriptAccess(true)
          .fileAccess(false)
          .onlineImageAccess(false)
          .onInterceptRequest((event) => {
            if (!event) {
              return null;
            }
            const reqUrl = event.request.getRequestUrl();
            if (reqUrl.startsWith('https://diagram.invalid/')) {
              const rel = reqUrl.replace('https://diagram.invalid/', '');
              if (rel === 'index.html' || rel === 'mermaid.min.js') {
                const ab = RenderBridgeManager.instance.getRawFileBuffer(`Diagram/${rel}`);
                if (ab !== null) {
                  const resp = new WebResourceResponse();
                  resp.setResponseData(ab);
                  resp.setResponseEncoding('utf-8');
                  resp.setResponseMimeType(rel.endsWith('.js') ? 'text/javascript' : 'text/html');
                  resp.setResponseCode(200);
                  resp.setReasonMessage('OK');
                  return resp;
                }
              }
            }
            const nf = new WebResourceResponse();
            nf.setResponseData('Not Found');
            nf.setResponseEncoding('utf-8');
            nf.setResponseMimeType('text/plain');
            nf.setResponseCode(404);
            nf.setReasonMessage('Not Found');
            return nf;
          })
          .onPageEnd(() => {
            RenderBridgeManager.instance.markMermaidReady();
          })
      }
      .width(1)
      .height(1)
      .clip(true)
      .hitTestBehavior(HitTestMode.None)

      // Foreground Phase Gate (Starting | Failed | Onboarding | PostSetupGuide | Ready MainView)
      if (this.phase === 'Starting') {
        this.renderBootLoading()
      } else if (this.phase === 'Failed') {
        this.renderBootFailure()
      } else if (this.phase === 'Onboarding') {
        OnboardingView({
          palette: DARK_PALETTE, darkMode: this.darkMode, topInsetVp: this.topInsetVp,
          bottomInsetVp: this.keyboardHeightVp > 0 ? 0 : this.bottomInsetVp,
        })
      } else if (this.guideState === 'on' && !this.isDemo) {
        Column() {
          PostSetupGuideView({
            world: this.world,
            palette: paletteForMode(this.darkMode),
          })
        }
        .width('100%')
        .height('100%')
        .padding({ top: this.topInsetVp, bottom: this.keyboardHeightVp > 0 ? 0 : this.bottomInsetVp })
        .backgroundColor(paletteForMode(this.darkMode).bg)
      } else {
        this.renderReadyMainView()
      }

      // Account Settings Modal Sheet (native bindSheet, below SheetHost so sheets opened from Settings sit on top)
      Column()
        .width(0)
        .height(0)
        .hitTestBehavior(HitTestMode.None)
        .bindSheet(
          this.accountSheetOpen && this.phase === 'Ready',
          this.renderAccountSettingsModal(),
          {
            height: SheetSize.LARGE,
            preferType: this.wideLayout ? SheetType.CENTER : SheetType.BOTTOM,
            dragBar: true,
            showClose: false,
            backgroundColor: paletteForMode(this.darkMode).bg,
            systemMaterial: hermeshImmersiveMaterial(this.darkMode, uiMaterial.ImmersiveStyle.THICK, false),
            onWillDismiss: (action: DismissSheetAction) => {
              if (AppStore.instance.eraseInProgress) {
                return;
              }
              if (action.reason === DismissReason.PRESS_BACK && this.accountRouteStack.length > 0) {
                AppStore.instance.popRoute();
                return;
              }
              AppStore.instance.closeAccountSettings();
              action.dismiss();
            },
          }
        )

      // Global SheetHost (all 25 SheetKind modals hosted by native bindSheet)
      Column()
        .width(0)
        .height(0)
        .hitTestBehavior(HitTestMode.None)
        .bindSheet(
          $$this.sheetHostOpen,
          this.renderSheetHostModal(),
          {
            height: this.sheetHostHeight(),
            onDisappear: () => {
              if (AppStore.instance.activeSheet === null) this.activeSheet = null;
            },
            detents: this.sheetHostDetents(),
            preferType: this.wideLayout ? SheetType.CENTER : SheetType.BOTTOM,
            dragBar: true,
            showClose: false,
            backgroundColor: paletteForMode(this.darkMode).bg,
            systemMaterial: hermeshImmersiveMaterial(this.darkMode, uiMaterial.ImmersiveStyle.THICK, false),
            onWillDismiss: (action: DismissSheetAction) => {
              if (
                action.reason === DismissReason.PRESS_BACK &&
                AppStore.instance.sheetBackHandler !== null &&
                AppStore.instance.sheetBackHandler()
              ) {
                return;
              }
              AppStore.instance.closeSheet();
              action.dismiss();
            },
          }
        )

      // Full-screen Computer Control overlay (native bindContentCover so it sits above sheets)
      Column()
        .width(0)
        .height(0)
        .hitTestBehavior(HitTestMode.None)
        .bindContentCover(this.activeScreen !== null, this.renderScreenControlCover(), {
          modalTransition: ModalTransition.NONE,
          onWillDismiss: (action: DismissContentCoverAction) => {
            AppStore.instance.closeScreenControl();
            action.dismiss();
          },
        })

      // HUKS Hardware Signing Modal (native bindContentCover so signing triggered from a sheet sits above it)
      Column()
        .width(0)
        .height(0)
        .hitTestBehavior(HitTestMode.None)
        .bindContentCover(this.isSigningModalVisible(), this.renderSigningCover(), {
          modalTransition: ModalTransition.NONE,
          backgroundColor: Color.Transparent,
          onWillDismiss: (action: DismissContentCoverAction) => {
            if (this.signingBusy) {
              return;
            }
            AppStore.instance.cancelCurrentSigningBatch();
            action.dismiss();
          },
        })

      // 2-digit Pairing JoinMatch Modal (native bindContentCover so pairing triggered from a sheet sits above it)
      Column()
        .width(0)
        .height(0)
        .hitTestBehavior(HitTestMode.None)
        .bindContentCover(this.joinMatch !== null, this.renderJoinMatchCover(), {
          modalTransition: ModalTransition.NONE,
          backgroundColor: Color.Transparent,
          onWillDismiss: (action: DismissContentCoverAction) => {
            AppStore.instance.dismissJoinMatchOverlay();
            action.dismiss();
          },
        })

      // Global Problem Alert (native system dialog)
      if (this.problemAlert.length > 0) {
        NativeConfirmDialogHost({
          title: L('Something went wrong'),
          message: this.problemAlert,
          confirmLabel: L('OK'),
          palette: paletteForMode(this.darkMode),
          onConfirm: () => {
            AppStore.instance.dismissProblem();
          },
          onCancel: () => {
            AppStore.instance.dismissProblem();
          },
        })
      }

      // Smooth 0.9s ink veil fade when transitioning from Onboarding into Ready workspace
      if (this.onboardingRevealVisible) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#09090B')
          .opacity(this.onboardingRevealOpacity)
          .animation({ duration: 900, curve: Curve.EaseOut })
          .hitTestBehavior(HitTestMode.None)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.phase === 'Onboarding' ? '#09090B' : paletteForMode(this.darkMode).bg)
  }

  @Builder
  renderBootLoading() {
    Stack({ alignContent: Alignment.Center }) {
      // With nothing cached yet the first frame is plain ink, so nothing flashes before onboarding.
      if (this.world.loaded) {
        MovingMarkView({ sizeVp: 72, isDark: true })
      }
    }
      .width('100%')
      .height('100%')
      .backgroundColor('#09090B')
  }

  @Builder
  renderBootFailure() {
    Column({ space: 14 }) {
      HermeshSymbol({
        name: 'exclamationmark.triangle',
        sizeVp: 46,
        color: paletteForMode(this.darkMode).inkSecondary,
      })
      Text(L('Hermesh couldn’t start'))
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor(paletteForMode(this.darkMode).ink)
        .textAlign(TextAlign.Center)
      Text(this.bootError)
        .fontSize(14.5)
        .lineHeight(21)
        .fontColor(paletteForMode(this.darkMode).inkSecondary)
        .textAlign(TextAlign.Center)
      Button(L('Demo Workspace'))
        .height(44)
        .padding({ left: 22, right: 22 })
        .buttonStyle(ButtonStyleMode.EMPHASIZED)
        .backgroundColor(paletteForMode(this.darkMode).brandAccent)
        .fontColor('#FFFFFF')
        .fontWeight(FontWeight.Medium)
        .borderRadius(22)
        .margin({ top: 4 })
        .onClick(() => {
          AppStore.instance.enterDemoMode();
        })
    }
    .width('100%')
    .height('100%')
    .padding(28)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  renderReadyMainView() {
    Column() {
      // Adaptive Shell: Expanded Sidebar (>= 722vp) | Compact Rail (600..721vp) | Slide-Aside Drawer (< 600vp)
      Stack() {
        if (this.wideLayout) {
          Stack({ alignContent: Alignment.TopStart }) {
            Row() {
              Column() {
                if (this.sidebarExpanded) {
                  DrawerSidebarView({
                    world: this.world,
                    palette: paletteForMode(this.darkMode),
                  })
                } else {
                  CompactRailView({
                    world: this.world,
                    palette: paletteForMode(this.darkMode),
                  })
                }
              }
              .width(this.sidebarExpanded ? this.menuWidth : 74)
              .height('100%')
              .border({ width: { right: 0.5 }, color: paletteForMode(this.darkMode).border })
              .animation({ duration: 240, curve: Curve.FastOutSlowIn })
              .gesture(
                PanGesture({ fingers: 1, direction: PanDirection.Horizontal, distance: 16 })
                  .tag('sidebar-rail-swipe')
                  .onActionEnd((event: GestureEvent) => {
                    if (
                      this.sidebarExpanded &&
                      (event.offsetX < -40 || event.velocityX < -350)
                    ) {
                      this.setSidebarRailAnimated(true);
                    } else if (
                      !this.sidebarExpanded &&
                      (event.offsetX > 40 || event.velocityX > 350)
                    ) {
                      this.setSidebarRailAnimated(false);
                    }
                  })
              )

              Column() {
                this.renderMainNavigationContent()
              }
              .layoutWeight(1)
              .height('100%')
            }
            .width('100%')
            .height('100%')

            if (this.sidebarExpanded) {
              Column()
                .width(22)
                .height('100%')
                .position({ x: this.menuWidth - 16, y: 0 })
                .gesture(
                  PanGesture({ direction: PanDirection.Horizontal })
                    .onActionStart(() => {
                      this.dragStartWidth = this.menuWidth;
                    })
                    .onActionUpdate((event: GestureEvent) => {
                      this.menuWidth = clampMenuWidth(this.dragStartWidth + event.offsetX,
                        this.windowWidthVp, AppStore.instance.panelBeside);
                    })
                    .onActionEnd(() => {
                      this.dragStartWidth = 0;
                      AppStore.instance.saveMenuWidth(this.menuWidth);
                    })
                    .onActionCancel(() => {
                      this.dragStartWidth = 0;
                      this.menuWidth = AppStore.instance.menuWidth;
                    })
                )
            } else if (this.drawerOpen) {
              Row() {
                Column() {
                  DrawerSidebarView({
                    world: this.world,
                    palette: paletteForMode(this.darkMode),
                  })
                }
                .width(this.menuWidth)
                .height('100%')
                .backgroundColor(paletteForMode(this.darkMode).sidebar)
                .border({ width: { right: 0.5 }, color: paletteForMode(this.darkMode).border })

                Column()
                  .layoutWeight(1)
                  .height('100%')
                  .backgroundColor('#38000000')
                  .onClick(() => {
                    AppStore.instance.setDrawerOpen(false);
                  })
              }
              .width('100%')
              .height('100%')
            }
          }
          .width('100%')
          .height('100%')
        } else {
          // Compact Phone (< 600vp): 322vp Slide-Aside Card Drawer with parallax & interactive PanGesture matching iOS MainView.swift
          Stack({ alignContent: Alignment.TopStart }) {
            if (this.drawerOpen || this.drawerMounted || this.drawerDragOffsetVp > 0) {
              Column() {
                DrawerSidebarView({
                  world: this.world,
                  palette: paletteForMode(this.darkMode),
                })
              }
              .width(322)
              .height('100%')
              .backgroundColor(paletteForMode(this.darkMode).sidebar)
              .opacity(
                0.4 + 0.6 * Math.min(1, Math.max(0, ((this.drawerOpen ? 322 : 0) + this.drawerDragOffsetVp) / 322))
              )
              .translate({
                x: -0.25 * (322 - Math.min(322, Math.max(0, (this.drawerOpen ? 322 : 0) + this.drawerDragOffsetVp))),
              })
              .animation({ duration: this.drawerDragOffsetVp !== 0 ? 0 : 240, curve: Curve.FastOutSlowIn })
            }

            Stack() {
              Column() {
                this.renderMainNavigationContent()
              }
              .width('100%')
              .height('100%')
              .backgroundColor(paletteForMode(this.darkMode).bg)

              if (this.drawerOpen || this.drawerDragOffsetVp > 8) {
                Column()
                  .width('100%')
                  .height('100%')
                  .backgroundColor(paletteForMode(this.darkMode).drawerMask)
                  .opacity(
                    Math.min(1, Math.max(0, ((this.drawerOpen ? 322 : 0) + this.drawerDragOffsetVp) / 322))
                  )
                  .onClick(() => {
                    this.drawerDragOffsetVp = 0;
                    AppStore.instance.setDrawerOpen(false);
                  })
              }
            }
            .width('100%')
            .height('100%')
            .translate({
              x: Math.min(322, Math.max(0, (this.drawerOpen ? 322 : 0) + this.drawerDragOffsetVp)),
            })
            .borderRadius(this.drawerOpen || this.drawerDragOffsetVp > 8 ? 44 : 0)
            .clip(true)
            .shadow(
              this.drawerOpen || this.drawerDragOffsetVp > 8
                ? { radius: 28, color: '#2A000000', offsetX: -8, offsetY: 0 }
                : { radius: 0, color: '#00000000', offsetX: 0, offsetY: 0 }
            )
            .border(
              this.drawerOpen || this.drawerDragOffsetVp > 8
                ? { width: 0.5, color: paletteForMode(this.darkMode).border }
                : { width: 0 }
            )
            .animation({ duration: (this.drawerDragOffsetVp !== 0 || this.keyboardHeightVp > 0) ? 0 : 240, curve: Curve.FastOutSlowIn })
            .gesture(
              PanGesture({ fingers: 1, direction: PanDirection.Horizontal, distance: 16 }).tag('drawer')
                .onActionStart(() => {
                  if (!this.routeStack.length && !AppStore.instance.yieldsDrawer()) AppStore.instance.dismissKeyboard();
                })
                .onActionUpdate((event: GestureEvent) => {
                  if (this.routeStack.length > 0 || AppStore.instance.yieldsDrawer()) return;
                  if (!this.drawerOpen && event.offsetX > 0) {
                    this.drawerDragOffsetVp = Math.min(322, event.offsetX);
                  } else if (this.drawerOpen && event.offsetX < 0) {
                    this.drawerDragOffsetVp = Math.max(-322, event.offsetX);
                  }
                })
                .onActionEnd((event: GestureEvent) => {
                  if (this.routeStack.length > 0 || AppStore.instance.yieldsDrawer()) {
                    this.drawerDragOffsetVp = 0;
                    return;
                  }
                  const currentX = (this.drawerOpen ? 322 : 0) + this.drawerDragOffsetVp;
                  const vel = event.velocityX;
                  this.drawerDragOffsetVp = 0;
                  if (!this.drawerOpen && (currentX > 110 || vel > 450)) {
                    AppStore.instance.setDrawerOpen(true);
                  } else if (this.drawerOpen && (currentX < 230 || vel < -380)) {
                    AppStore.instance.setDrawerOpen(false);
                  }
                })
                .onActionCancel(() => {
                  this.drawerDragOffsetVp = 0;
                })
            )
            .onGestureJudgeBegin((info: GestureInfo) => {
              if (info.tag === 'drawer' && (this.routeStack.length > 0 || AppStore.instance.yieldsDrawer())) {
                return GestureJudgeResult.REJECT;
              }
              return GestureJudgeResult.CONTINUE;
            })
          }
          .width('100%')
          .height('100%')
        }
      }
      .width('100%')
      .layoutWeight(1)

      // Persistent Demo Mode Bottom Bar (hidden while IME is open so it never wedges between composer and keyboard)
      if (this.isDemo && this.keyboardHeightVp === 0) {
        this.renderDemoBottomBar()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(paletteForMode(this.darkMode).bg)
  }

  private isFullBleedRouteKind(kind: string): boolean {
    return kind === 'Session';
  }

  @Builder
  renderMainNavigationContent() {
    if (this.routeStack.length > 0) {
      ForEach(
        [this.routeStack[this.routeStack.length - 1]],
        (topRoute: AppRouteEntry) => {
          if (this.isFullBleedRouteKind(topRoute.kind)) {
            this.renderPushedRouteEntry(topRoute)
          } else {
            Column() {
              this.renderPushedRouteEntry(topRoute)
            }
            .width('100%')
            .height('100%')
            .safeAreaPadding({ top: this.topInsetVp, bottom: this.workspaceBottomVp })
            .backgroundColor(paletteForMode(this.darkMode).bg)
          }
        },
        (r: AppRouteEntry) =>
          `main-rt-${this.routeStack.length}-${r.kind}-${r.kind === 'Session' ? (this.isHerSessionId(r.sessionId.length > 0 ? r.sessionId : r.id) ? 'her' : 'code') : 'x'}-${r.id}-${r.sessionId}-${r.machineId}-${r.path}-${r.extra}`
      )
    } else if (this.selectedSessionId.length > 0 && this.root !== 'Her') {
      ForEach(
        [this.selectedSessionId],
        (sid: string) => {
          if (this.isHerSessionId(sid)) {
            HerPane({
              sessionId: sid,
              machineId: this.selectedMachineId,
              showBackButton: this.root !== 'Session',
              world: this.world,
              backgroundEpoch: this.backgroundEpoch,
              wideLayout: this.wideLayout,
              palette: paletteForMode(this.darkMode),
            })
          } else {
            SessionDetailView({
              machineId: this.selectedMachineId,
              sessionId: sid,
              showBackButton: this.root !== 'Session',
              backgroundEpoch: this.backgroundEpoch,
              palette: paletteForMode(this.darkMode),
            })
          }
        },
        (sid: string) =>
          `root-sess-${this.isHerSessionId(sid) ? 'her' : 'code'}-${sid}-${this.selectedMachineId}-${this.darkMode}`
      )
    } else if (this.root === 'Her') {
      HerPane({
        sessionId: '',
        machineId: '',
        showBackButton: false,
        world: this.world,
        backgroundEpoch: this.backgroundEpoch,
        wideLayout: this.wideLayout,
        palette: paletteForMode(this.darkMode),
      })
    } else if (this.root === 'NewSession') {
      NewSessionView({
        world: this.world,
        palette: paletteForMode(this.darkMode),
      })
    } else if (this.root === 'Grants') {
      Column() {
        EnvironmentsGrantsRouteView({
          routeKind: 'Grants',
          route: createRouteEntry('Grants'),
          world: this.world,
          isDemo: this.isDemo,
          darkMode: this.darkMode,
          palette: paletteForMode(this.darkMode),
        })
      }
      .width('100%')
      .height('100%')
      .safeAreaPadding({ top: this.topInsetVp, bottom: this.workspaceBottomVp })
      .backgroundColor(paletteForMode(this.darkMode).bg)
    } else {
      Column() {
        EnvironmentsPane({
          world: this.world,
          palette: paletteForMode(this.darkMode),
        })
      }
      .width('100%')
      .height('100%')
      .safeAreaPadding({ top: this.topInsetVp, bottom: this.workspaceBottomVp })
      .backgroundColor(paletteForMode(this.darkMode).bg)
    }
  }

  @Builder
  renderPushedRouteEntry(route: AppRouteEntry) {
    if (route.kind === 'Session') {
      if (this.isHerSessionId(route.sessionId.length > 0 ? route.sessionId : route.id)) {
        HerPane({
          sessionId: route.sessionId.length > 0 ? route.sessionId : route.id,
          machineId: route.machineId,
          showBackButton: true,
          world: this.world,
          backgroundEpoch: this.backgroundEpoch,
          wideLayout: this.wideLayout,
          palette: paletteForMode(this.darkMode),
        })
      } else {
        SessionDetailView({
          machineId: route.machineId,
          sessionId: route.sessionId.length > 0 ? route.sessionId : route.id,
          showBackButton: true,
          backgroundEpoch: this.backgroundEpoch,
          palette: paletteForMode(this.darkMode),
        })
      }
    } else if (route.kind === 'SessionFile') {
      SessionFileRouteView({
        route: route,
        palette: paletteForMode(this.darkMode),
      })
    } else if (route.kind === 'SessionFolder') {
      SessionFolderRouteView({
        route: route,
        palette: paletteForMode(this.darkMode),
      })
    } else if (route.kind === 'SessionAttachment') {
      SessionAttachmentRouteView({
        route: route,
        palette: paletteForMode(this.darkMode),
      })
    } else if (isHerRouteKind(route.kind)) {
      HerRouteDispatcherView({
        route: route,
        world: this.world,
        herState: this.herState,
        palette: paletteForMode(this.darkMode),
      })
    } else {
      EnvironmentsGrantsRouteView({
        routeKind: route.kind,
        route: route,
        world: this.world,
        isDemo: this.isDemo,
        darkMode: this.darkMode,
        palette: paletteForMode(this.darkMode),
      })
    }
  }

  @Builder
  renderScreenControlCover() {
    if (this.activeScreen !== null) {
      ScreenControlOverlay({
        config: this.activeScreen,
        palette: paletteForMode(this.darkMode),
      })
    }
  }

  @Builder
  renderSigningCover() {
    if (this.isSigningModalVisible() && this.signingBatch !== null) {
      SigningModalOverlay({
        batch: this.signingBatch,
        busy: this.signingBusy,
        errorText: this.signingError,
        palette: paletteForMode(this.darkMode),
      })
    }
  }

  @Builder
  renderJoinMatchCover() {
    if (this.joinMatch !== null) {
      JoinMatchOverlay({
        info: this.joinMatch,
        palette: paletteForMode(this.darkMode),
      })
    }
  }

  @Builder
  renderAccountSettingsModal() {
    Column() {
      Column() {
        if (this.accountRouteStack.length > 0) {
          ForEach(
            [this.accountRouteStack[this.accountRouteStack.length - 1]],
            (topAccRoute: AppRouteEntry) => {
              this.renderPushedRouteEntry(topAccRoute)
            },
            (r: AppRouteEntry) =>
              `acc-rt-${this.accountRouteStack.length}-${r.kind}-${r.id}-${r.sessionId}-${r.machineId}-${r.path}-${r.extra}`
          )
        } else {
          EnvironmentsGrantsRouteView({
            routeKind: 'AccountSettingsRoot',
            route: createRouteEntry('AccountSettingsRoot'),
            world: this.world,
            isDemo: this.isDemo,
            darkMode: this.darkMode,
            palette: paletteForMode(this.darkMode),
          })
        }
      }
      .width('100%')
      .layoutWeight(1)

      if (this.isDemo) {
        this.renderSheetDemoCaption()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(paletteForMode(this.darkMode).bg)
  }

  @Builder
  renderSheetHostModal() {
    if (this.activeSheet !== null) {
      ForEach(
        [this.activeSheet!],
        (sheet: AppSheetEntry) => {
          this.renderSheetHostEntry(sheet)
        },
        (s: AppSheetEntry) =>
          `sh-${s.kind}-${s.id}-${s.sessionId}-${s.machineId}-${s.turn}-${s.extra}-${s.secondExtra}-${this.darkMode}`
      )
    }
  }

  @Builder
  renderSheetHostEntry(sheet: AppSheetEntry) {
    Column() {
      Column() {
        if (sheet.kind === 'UsageLimits') {
          UsageLimitsSheetView({
            wideLayout: this.wideLayout,
            world: this.world,
            palette: paletteForMode(this.darkMode),
          })
        } else if (sheet.kind === 'Search') {
          SessionSearchSheetView({
            world: this.world,
            palette: paletteForMode(this.darkMode),
          })
        } else if (sheet.kind === 'ImportSessions') {
          ImportSessionsSheetView({
            world: this.world,
            machineId: sheet.machineId,
            palette: paletteForMode(this.darkMode),
          })
        } else if (sheet.kind === 'Pairing') {
          PairingApprovalSheetView({
            pairingCode: sheet.id,
            world: this.world,
            palette: paletteForMode(this.darkMode),
          })
        } else if (sheet.kind === 'SessionInfo') {
          SessionInfoSheetView({
            sessionId: sheet.sessionId.length > 0 ? sheet.sessionId : sheet.id,
            machineId: sheet.machineId,
            palette: paletteForMode(this.darkMode),
          })
        } else if (sheet.kind === 'SessionChanges') {
          SessionChangesSheetView({
            sessionId: sheet.sessionId.length > 0 ? sheet.sessionId : sheet.id,
            machineId: sheet.machineId,
            turnOrdinal: sheet.turn,
            palette: paletteForMode(this.darkMode),
          })
        } else if (sheet.kind === 'MigrateSession') {
          MigrateSessionSheetView({
            sessionId: sheet.sessionId.length > 0 ? sheet.sessionId : sheet.id,
            targetMachineId: sheet.machineId,
            palette: paletteForMode(this.darkMode),
          })
        } else if (sheet.kind === 'Share' || sheet.kind === 'ShareWho') {
          SessionShareSheetView({
            sessionId: sheet.sessionId.length > 0 ? sheet.sessionId : sheet.id,
            machineId: sheet.machineId,
            whoOnly: sheet.kind === 'ShareWho',
            palette: paletteForMode(this.darkMode),
          })
        } else if (sheet.kind === 'AcceptShare') {
          AcceptShareSheetView({
            inviteLink: sheet.extra.length > 0 ? sheet.extra : sheet.id,
            palette: paletteForMode(this.darkMode),
          })
        } else if (sheet.kind === 'Publish') {
          PublishSessionSheetView({
            sessionId: sheet.sessionId.length > 0 ? sheet.sessionId : sheet.id,
            palette: paletteForMode(this.darkMode),
          })
        } else if (sheet.kind === 'HerOffice') {
          HerOfficeSheetView({
            machineId: sheet.machineId,
            sessionId: sheet.sessionId,
            filePath: sheet.extra,
            fileName: sheet.secondExtra,
            palette: paletteForMode(this.darkMode),
          })
        } else if (sheet.kind === 'HerWorkbook') {
          HerWorkbookSheetView({
            machineId: sheet.machineId,
            sessionId: sheet.sessionId,
            filePath: sheet.extra,
            fileName: sheet.secondExtra,
            palette: paletteForMode(this.darkMode),
          })
        } else {
          ManagementSheetDispatcherView({
            sheet: sheet,
            world: this.world,
            palette: paletteForMode(this.darkMode),
          })
        }
      }
      .width('100%')
      .layoutWeight(isSheetHostFillingHeight(sheet.kind) ? 1 : 0)

      if (this.isDemo) {
        this.renderSheetDemoCaption()
      }
    }
    .width('100%')
    .height(isSheetHostFillingHeight(sheet.kind) ? '100%' : 'auto')
    .backgroundColor(paletteForMode(this.darkMode).bg)
  }

  @Builder
  renderSheetDemoCaption() {
    Row() {
      Text(L('Demo Mode · All changes are simulated'))
        .fontSize(12)
        .fontColor(paletteForMode(this.darkMode).inkSecondary)
        .textAlign(TextAlign.Center)
        .width('100%')
    }
    .width('100%')
    .padding({ top: 8, bottom: 8, left: 16, right: 16 })
    .backgroundColor(paletteForMode(this.darkMode).demoBar)
    .border({ width: { top: 0.5 }, color: paletteForMode(this.darkMode).borderSubtle })
  }

  @Builder
  renderDemoBottomBar() {
    Row({ space: 10 }) {
      Column({ space: 2 }) {
        Text(L('Demo Mode'))
          .fontSize(14.5)
          .fontWeight(FontWeight.Medium)
          .fontColor(paletteForMode(this.darkMode).ink)
        Text(L('Simulated data · No real tasks run'))
          .fontSize(11.5)
          .fontColor(paletteForMode(this.darkMode).inkSecondary)
          .maxLines(1)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Button(L('Exit Demo'), { type: ButtonType.Normal, stateEffect: true })
        .fontSize(14.5)
        .fontWeight(FontWeight.Medium)
        .fontColor(paletteForMode(this.darkMode).accentText)
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .backgroundColor(Color.Transparent)
        .borderRadius(8)
        .padding({ left: 10, right: 10, top: 8, bottom: 8 })
        .onClick(() => {
          AppStore.instance.exitDemoMode(false);
        })

      Button(L('Connect My Computer'), { type: ButtonType.Capsule, stateEffect: true })
        .fontSize(13.5)
        .fontWeight(FontWeight.Medium)
        .fontColor('#FFFFFF')
        .height(34)
        .padding({ left: 14, right: 14 })
        .buttonStyle(ButtonStyleMode.EMPHASIZED)
        .backgroundColor(paletteForMode(this.darkMode).brandAccent)
        .onClick(() => {
          AppStore.instance.exitDemoMode(true);
        })
    }
    .width('100%')
    .padding({ left: 18, right: 18, top: 10, bottom: Math.max(10, this.bottomInsetVp) })
    .backgroundColor(paletteForMode(this.darkMode).demoOverlay)
    .systemMaterial(hermeshImmersiveMaterial(this.darkMode, uiMaterial.ImmersiveStyle.THICK, false, false))
    .border({ width: { top: 0.5 }, color: paletteForMode(this.darkMode).border })
  }
}
