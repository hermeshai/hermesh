import { pushService, pushCommon } from '@kit.PushKit';
import { syncRelayNotices } from '../push/PushManager';
import { DEBUG } from '../../../../build/default/generated/profile/default/BuildProfile';
// HarmonyOS Stage UIAbility entrypoint for Hermesh (`io.hermesh.harmony`):
//   - Captures EL1 bundle native libs path BEFORE switching context.area to EL2
//   - Bootstraps ArkJS globals, 5-language localization tables, and C++ FreeType Latin Modern Math font
//   - Configures immersive edge-to-edge window, safe-area insets, and 600vp / 722vp foldable/tablet breakpoints
//   - Routes App Linking (`https://hermesh.io/{p,s,j}*`, `hermesh://`), notification tap & quick-reply, and E2E Want parameters

import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want, contextConstant } from '@kit.AbilityKit';
import { display, KeyboardAvoidMode, window } from '@kit.ArkUI';
import { AppStore, LaunchAutomationParams } from '../model/AppModel';
import { initializePalettes } from '../design/Palette';
import { bootstrapRuntime } from '../model/Bootstrap';
import { RenderBridgeManager } from '../render/RenderEngines';

export default class EntryAbility extends UIAbility {
  private bundleLibDir: string = '';
  private el2FilesDir: string = '';
  private tempDir: string = '';
  private mainWindow: window.Window | null = null;
  private windowDestroyed: boolean = false;
  private avoidAreaListener: ((_data: window.AvoidAreaOptions) => void) | null = null;
  private windowSizeListener: ((_size: window.Size) => void) | null = null;
  private keyboardHeightListener: ((_heightPx: number) => void) | null = null;
  private launchParams: LaunchAutomationParams = {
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

  override onCreate(want: Want, _launchParam: AbilityConstant.LaunchParam): void {
    // IMPORTANT: read bundleCodeDir BEFORE changing area to EL2 (EL2 mutates bundleCodeDir prefix).
    this.bundleLibDir = `${this.context.bundleCodeDir}/libs/arm64`;

    this.context.area = contextConstant.AreaMode.EL2;
    this.el2FilesDir = this.context.filesDir;
    this.tempDir = this.context.tempDir;
    try {
      pushService.receiveMessage('BACKGROUND', this, (payload: pushCommon.PushPayload) => {
        void syncRelayNotices(this.el2FilesDir, payload.data);
      });
    } catch {}
    try {
      pushService.receiveMessage('IM', this, (payload: pushCommon.PushPayload) => {
        void AppStore.instance.handleForegroundPushPayload(payload.data);
      });
    } catch {}
    try {
      pushService.receiveMessage('DEFAULT', this, (payload: pushCommon.PushPayload) => {
        void AppStore.instance.handleForegroundPushPayload(payload.data);
      });
    } catch {}

    initializePalettes(this.context.resourceManager);
    bootstrapRuntime(this.context.resourceManager, true);
    RenderBridgeManager.instance.configure(this.context.resourceManager, this.tempDir);

    const sysColor = this.context.config?.colorMode;
    AppStore.instance.setSystemColorMode(sysColor === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);

    this.launchParams = this.extractWantParams(want);
    AppStore.instance.boot(this.context, this.bundleLibDir, this.el2FilesDir, this.launchParams, this.tempDir);
  }

  override onNewWant(want: Want, _launchParam: AbilityConstant.LaunchParam): void {
    const p = this.extractWantParams(want);
    if (DEBUG && p.e2eAllowNoPin) {
      AppStore.instance.e2eAllowNoPin = true;
    }
    if (p.autoDemo) {
      AppStore.instance.enterDemoMode();
    } else if (DEBUG && p.e2eSetupRelay.length > 0) {
      const eng = AppStore.instance.getEngine();
      if (eng !== null) {
        eng.setupNewAccount(p.e2eSetupRelay, p.e2eSetupClaim);
      }
    } else if (DEBUG && p.e2eApproveMachine.length > 0) {
      const eng = AppStore.instance.getEngine();
      if (eng !== null) {
        eng.approvePairing(p.e2eApproveMachine, 'machine', 'Mac Host Live');
      }
    } else if (
      p.notifySessionId.length > 0 ||
      p.notifyHerMachineId.length > 0 ||
      p.notifyMachineId.length > 0 ||
      p.notifyPairingCode.length > 0 ||
      p.notifyShareOfferId.length > 0 ||
      p.notifyPublishSessionId.length > 0 ||
      p.notifyAnswerOption.length > 0 ||
      p.notifyReplyText.length > 0 ||
      p.notifyRawPayload.length > 0
    ) {
      void AppStore.instance.dispatchLaunchNotificationParams(p);
    } else if (p.deepLinkUri.length > 0) {
      AppStore.instance.handleDeepLinkUri(p.deepLinkUri);
    }
  }

  override onConfigurationUpdate(newConfig: Configuration): void {
    bootstrapRuntime(this.context.resourceManager, false);
    if (newConfig.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK) {
      AppStore.instance.setSystemColorMode(true);
    } else if (newConfig.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT) {
      AppStore.instance.setSystemColorMode(false);
    }
    AppStore.instance.notify();
  }

  override onWindowStageCreate(windowStage: window.WindowStage): void {
    this.windowDestroyed = false;
    windowStage.loadContent('pages/Index', (err) => {
      if (err && err.code) {
        AppStore.instance.bootError = err.message ?? 'Failed to load pages/Index';
        AppStore.instance.notify();
        return;
      }
      if (this.windowDestroyed) {
        return;
      }
      try {
        windowStage.getMainWindow().then((win: window.Window) => {
          if (this.windowDestroyed) {
            return;
          }
          this.unbindWindowListeners();
          this.mainWindow = win;
          try {
            AppStore.instance.attachWindow(win);
            try {
              win.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
            } catch {
              // Best-effort global RESIZE keyboard avoidance
            }
            const pxToVp = (px: number): number => {
              if (px <= 0) return 0;
              try {
                const uiCtx = win.getUIContext();
                if (uiCtx && typeof uiCtx.px2vp === 'function') {
                  return uiCtx.px2vp(px);
                }
              } catch {
                // Fallback to display density
              }
              const density = display.getDefaultDisplaySync().densityPixels || 3.0;
              return px / density;
            };
            const updateMetrics = (): void => {
              if (this.windowDestroyed || this.mainWindow !== win) {
                return;
              }
              try {
                const props = win.getWindowProperties();
                const widthVp = pxToVp(props.windowRect.width);
                const sysArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
                const navArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
                const kbArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_KEYBOARD);
                const topVp = Math.max(0, Math.round(pxToVp(sysArea.topRect.height)));
                const rawBotPx = navArea.bottomRect.height > 0 ? navArea.bottomRect.height : sysArea.bottomRect.height;
                const botVp = Math.max(0, Math.round(pxToVp(rawBotPx)));
                const kbVp = Math.max(0, Math.round(pxToVp(kbArea.bottomRect.height)));
                AppStore.instance.setLayoutMetrics(widthVp >= 600, topVp, botVp, widthVp);
                AppStore.instance.setKeyboardHeightVp(kbVp);
              } catch {
                AppStore.instance.setLayoutMetrics(false, 36, 20, 390);
              }
            };
            this.avoidAreaListener = (data: window.AvoidAreaOptions): void => {
              if (data && data.type === window.AvoidAreaType.TYPE_KEYBOARD && data.area && data.area.bottomRect) {
                AppStore.instance.setKeyboardHeightVp(Math.max(0, Math.round(pxToVp(data.area.bottomRect.height))));
                return;
              }
              updateMetrics();
            };
            this.windowSizeListener = (_size: window.Size): void => {
              updateMetrics();
            };
            this.keyboardHeightListener = (heightPx: number): void => {
              if (this.windowDestroyed || this.mainWindow !== win) {
                return;
              }
              AppStore.instance.setKeyboardHeightVp(Math.max(0, Math.round(pxToVp(heightPx))));
            };
            win.setWindowLayoutFullScreen(true).then(updateMetrics).catch(updateMetrics);
            win.on('avoidAreaChange', this.avoidAreaListener);
            win.on('windowSizeChange', this.windowSizeListener);
            win.on('keyboardHeightChange', this.keyboardHeightListener);
          } catch {
            // Fallback layout metrics remain active
          }
        }).catch(() => {});
      } catch {
        // Fallback layout metrics remain active
      }
    });
  }

  override onDestroy(): void {
    this.windowDestroyed = true;
    this.unbindWindowListeners();
    const win = this.mainWindow;
    this.mainWindow = null;
    AppStore.instance.detachWindow(win);
    AppStore.instance.shutdown();
  }

  override onMemoryLevel(level: AbilityConstant.MemoryLevel): void {
    AppStore.instance.onMemoryLevel(level);
  }

  override onWindowStageDestroy(): void {
    this.windowDestroyed = true;
    const win = this.mainWindow;
    this.unbindWindowListeners();
    this.mainWindow = null;
    AppStore.instance.detachWindow(win);
  }

  private unbindWindowListeners(): void {
    const win = this.mainWindow;
    if (win === null) {
      this.avoidAreaListener = null;
      this.windowSizeListener = null;
      this.keyboardHeightListener = null;
      return;
    }
    if (this.avoidAreaListener !== null) {
      try {
        win.off('avoidAreaChange', this.avoidAreaListener);
      } catch {
        // Window may already be destroyed
      }
      this.avoidAreaListener = null;
    }
    if (this.windowSizeListener !== null) {
      try {
        win.off('windowSizeChange', this.windowSizeListener);
      } catch {
        // Window may already be destroyed
      }
      this.windowSizeListener = null;
    }
    if (this.keyboardHeightListener !== null) {
      try {
        win.off('keyboardHeightChange', this.keyboardHeightListener);
      } catch {
        // Window may already be destroyed
      }
      this.keyboardHeightListener = null;
    }
  }

  override onForeground(): void {
    AppStore.instance.onForeground();
  }

  override onBackground(): void {
    AppStore.instance.onBackground();
  }

  private extractWantParams(want: Want): LaunchAutomationParams {
    const p = want.parameters;
    const strParam = (key: string): string => {
      if (!p) return '';
      const v = p[key];
      return typeof v === 'string' ? v : '';
    };
    const boolParam = (key: string): boolean => {
      if (!p) return false;
      const v = p[key];
      return v === true || v === 'true' || v === '1' || v === 1;
    };
    const extractReplyText = (): string => {
      const direct = strParam('hermesh_reply_text');
      if (direct.length > 0) return direct;
      if (!p) return '';
      const userInputRaw = p['ohos.extra.param.key.notification_user_input'];
      if (typeof userInputRaw === 'string') return userInputRaw;
      if (userInputRaw && typeof userInputRaw === 'object') {
        const rec = userInputRaw as Record<string, Object>;
        const nested = rec['hermesh_reply_text'];
        if (typeof nested === 'string') return nested;
      }
      return '';
    };
    return {
      autoDemo: DEBUG && boolParam('demo'),
      e2eSetupRelay: DEBUG ? strParam('e2e_setup_relay') : '',
      e2eSetupClaim: DEBUG ? strParam('e2e_setup_claim') : '',
      e2eJoinRelay: DEBUG ? strParam('e2e_join_relay') : '',
      e2eJoinOwner: DEBUG ? strParam('e2e_join_owner') : '',
      e2eApproveMachine: DEBUG ? strParam('e2e_approve_machine') : '',
      e2eAllowNoPin: DEBUG && boolParam('e2e_allow_no_pin'),
      deepLinkUri: want.uri ?? '',
      notifySessionId: strParam('hermesh_session'),
      notifyHerMachineId: strParam('hermesh_her'),
      notifyBotId: strParam('hermesh_bot'),
      notifyMachineId: strParam('hermesh_machine'),
      notifyPairingCode: strParam('hermesh_pairing'),
      notifyShareOfferId: strParam('hermesh_share_offer'),
      notifyPublishSessionId: strParam('hermesh_publish'),
      notifyQuestionId: strParam('hermesh_question'),
      notifyItemId: strParam('hermesh_item'),
      notifyAnswerOption: strParam('hermesh_answer'),
      notifyReplyText: extractReplyText(),
      notifyRawPayload: strParam('hermesh_push_payload'),
    };
  }
}
