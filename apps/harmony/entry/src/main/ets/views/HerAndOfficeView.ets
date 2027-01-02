import { HerHeaderPetView } from './HerHeaderPetView';
import { AgentQuotaColumn, AgentQuotaIcon, CARD_QUOTA_HEIGHT, QUOTA_ITEM_WIDTH, QUOTA_LIST_INSET } from './AgentQuotaStrip';
import { ArchiveConfirmModal } from './SessionActions';
// Full Her 24x7 Personal Assistant Conversation Hub (`HerPane`):
//   - Declarative native `HerAvatarView` (Image/Shape/Path + radialGradient + animateTo/keyframeAnimateTo/AnimatorResult)
//   - `HerFirstRun` environment chooser (`enableHerOnMachine`, `Not Now` -> `herLater` + `NewSession`)
//   - Header with Menu button, 72vp `HerAvatar`, overlapping `HerCapsule` + `HerTaskList` overlay,
//     `Progress` button (orange/blue badge), and `⋯` More menu (`Remote Desktop`, `Manage Configuration`, `Her’s Settings`)
//   - `starting` / `offline` / `failed` gates + conversational `HerOnboardingCardView` (ChatGPT OAuth, 7 Token Plans, 7 API Key providers)
//   - Full 11-kind `HerConversationRowDto` stream (`user`, `waiting`, `sending`, `bot`, `attachment` with live `HerOffice`/`HerWorkbook` sheets,
//     `question`, `card` `HerSecureCardView` with `@Watch` background password re-masking, `session`, `work`, `routine`, `failure`)
//   - Multi-environment switcher pill, `HerApprovalPanel` (with `Open Remote Page` live browser takeover), and `HerComposer`
//     (quote/mark banner, staged photos/files, `+` popover, >5000-char `pasted-text.txt` auto-attachment + `Insert as Text`, `/skill:` pills).

import { AnimatorOptions, AnimatorResult, curves, FrameCallback, KeyboardAvoidMode, LengthMetrics, SymbolGlyphModifier, uiMaterial } from '@kit.ArkUI';
import { util } from '@kit.ArkTS';
import { fileIo } from '@kit.CoreFileKit';
import * as napi from 'libhermesh_napi.so';
import { GripHoldManager } from '../model/GripHoldManager';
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
  HerSmallCatView,
  LIGHT_PALETTE,
  MovingMarkView,
  NativeConfirmDialogHost,
  rawfileIconForConnector,
  SessionFileIconView,
  triggerHaptic,
} from '../design/Theme';
import {
  AgentQuotaDto,
  agoText,
  ArchiveCheckResultDto,
  archiveKeptToastText,
  archiveToastText,
  createEmptyWorldSnapshot,
  HerApprovalCardDto,
  HerApprovalDiffLineDto,
  HerAttachmentFileDto,
  HerConnectorItemDto,
  HerConsoleHttpResponseDto,
  HerConsoleLoopbackFetcher,
  HerConversationRowDto,
  HerDelegatedSessionCardDto,
  HerDelegatedTaskRowDto,
  HerInlineImageDto,
  herL,
  parseHerModelReference,
  HerMachineOptionDto,
  HermeshEngine,
  HerMainStateDto,
  HerPictureInputDto,
  HerProgressPostDto,
  HerProviderRowDto,
  HerReplyQuoteDto,
  HerRoutineEventDto,
  HerRoutineSourceDto,
  HerSecureCardDto,
  HerSecureCardFieldDto,
  HerSendMessageOptionsDto,
  base64Decode,
  HerSkillSegmentDto,
  HerSubscriptionStatusDto,
  HerTeamWorkCardDto,
  HerWorkGroupDto,
  herFilePreviewKind,
  herReadPercent,
  herReadingKey,
  L,
  MachineDto,
  MessageQuoteDto,
  SessionCardDto,
  WorldSnapshotDto,
} from '../gen/hermesh_sdk';
import {
  AppRouteEntry,
  AppSheetEntry,
  AppStore,
  ComposerDraftDto,
  createRouteEntry,
  createSheetEntry,
  PickedLocalFileDto,
} from '../model/AppModel';
import { CollapsibleBubbleText } from '../render/CollapsibleBubbleText';
import { MarkdownView } from '../render/MarkdownView';
import { ImageLightbox, LightboxItem } from '../render/ImageLightbox';
import { fastHighlightFallback, HighlightToken } from '../render/RenderEngines';
import { readBinaryFile, writeBinaryFileAtomic } from '../security/HuksSigner';

function herTimerClock(totalSeconds: number): string {
  const sec = Math.max(0, Math.floor(totalSeconds));
  const mins = Math.floor(sec / 60);
  const rem = sec % 60;
  const hrs = Math.floor(mins / 60);
  if (hrs > 0) {
    return `${hrs}:${String(mins % 60).padStart(2, '0')}:${String(rem).padStart(2, '0')}`;
  }
  return `${mins}:${String(rem).padStart(2, '0')}`;
}

class PaneConsoleLoopbackFetcher implements HerConsoleLoopbackFetcher {
  async request(
    url: string,
    method: string,
    body?: string,
    headers?: Record<string, string>
  ): Promise<HerConsoleHttpResponseDto> {
    let bodyBytes: Uint8Array | undefined = undefined;
    if (body !== undefined && body.length > 0) {
      const enc = new util.TextEncoder();
      bodyBytes = enc.encodeInto(body);
    }
    const emptyHeaders: Record<string, string> = {};
    const reqHeaders: Record<string, string> = headers !== undefined ? headers : emptyHeaders;
    return await AppStore.instance.fetchConsoleHttp(url, method, reqHeaders, bodyBytes);
  }

  async openExternalUrl(url: string): Promise<void> {
    await AppStore.instance.openExternalUrl(url);
  }
}

interface OnboardingProviderSpec {
  id: string;
  titleKey: string;
  noteKey: string;
  isPlan: boolean;
  useOpenCodeOAuth: boolean;
  defaultKeyUrl: string;
}

const ONBOARDING_PLAN_SPECS: Array<OnboardingProviderSpec> = [
  {
    id: 'bailian-token-plan',
    titleKey: 'Bailian Token Plan',
    noteKey: 'Alibaba Cloud · multi-model',
    isPlan: true,
    useOpenCodeOAuth: false,
    defaultKeyUrl: 'https://bailian.console.aliyun.com/cn-beijing/subscription/overview',
  },
  {
    id: 'tencent-token-plan',
    titleKey: 'Tencent Cloud Token Plan',
    noteKey: 'General and Hy share a key',
    isPlan: true,
    useOpenCodeOAuth: false,
    defaultKeyUrl: 'https://console.cloud.tencent.com/tokenhub',
  },
  {
    id: 'volcengine-agent-plan',
    titleKey: 'Volcengine Ark Agent Plan',
    noteKey: 'Agent Plan key only',
    isPlan: true,
    useOpenCodeOAuth: false,
    defaultKeyUrl: 'https://ark.volcengine.com/region:cn-beijing/openManagement',
  },
  {
    id: 'volcengine-coding-plan',
    titleKey: 'Volcengine Ark Coding Plan',
    noteKey: 'Coding Plan key only',
    isPlan: true,
    useOpenCodeOAuth: false,
    defaultKeyUrl: 'https://ark.volcengine.com/region:cn-beijing/openManagement',
  },
  {
    id: 'zai-coding-plan',
    titleKey: 'Z.ai GLM Coding Plan',
    noteKey: 'International account',
    isPlan: true,
    useOpenCodeOAuth: false,
    defaultKeyUrl: 'https://z.ai/manage-apikey/apikey-list',
  },
  {
    id: 'zhipu-coding-plan',
    titleKey: 'Zhipu GLM Coding Plan',
    noteKey: 'China account',
    isPlan: true,
    useOpenCodeOAuth: false,
    defaultKeyUrl: 'https://www.bigmodel.cn/glm-coding',
  },
  {
    id: 'opencode-go',
    titleKey: 'OpenCode Go',
    noteKey: 'OpenCode subscription · multi-model',
    isPlan: true,
    useOpenCodeOAuth: true,
    defaultKeyUrl: 'https://opencode.ai/console',
  },
];

const ONBOARDING_KEY_SPECS: Array<OnboardingProviderSpec> = [
  {
    id: 'deepseek',
    titleKey: 'DeepSeek',
    noteKey: 'API Key',
    isPlan: false,
    useOpenCodeOAuth: false,
    defaultKeyUrl: 'https://platform.deepseek.com/api_keys',
  },
  {
    id: 'openai',
    titleKey: 'OpenAI',
    noteKey: 'API Key',
    isPlan: false,
    useOpenCodeOAuth: false,
    defaultKeyUrl: 'https://platform.openai.com/api-keys',
  },
  {
    id: 'anthropic',
    titleKey: 'Anthropic',
    noteKey: 'API Key',
    isPlan: false,
    useOpenCodeOAuth: false,
    defaultKeyUrl: 'https://console.anthropic.com/settings/keys',
  },
  {
    id: 'gemini',
    titleKey: 'Gemini',
    noteKey: 'API Key',
    isPlan: false,
    useOpenCodeOAuth: false,
    defaultKeyUrl: 'https://aistudio.google.com/apikey',
  },
  { id: 'kimi', titleKey: 'Kimi', noteKey: 'API Key', isPlan: false, useOpenCodeOAuth: false, defaultKeyUrl: '' },
  { id: 'qwen', titleKey: 'Qwen', noteKey: 'API Key', isPlan: false, useOpenCodeOAuth: false, defaultKeyUrl: '' },
  { id: 'glm', titleKey: 'GLM', noteKey: 'API Key', isPlan: false, useOpenCodeOAuth: false, defaultKeyUrl: '' },
];

interface StagedComposerPhoto {
  id: string;
  name: string;
  base64Data: string;
  bytes: Uint8Array;
}

interface StagedComposerFile {
  id: string;
  name: string;
  localPath: string;
  isPasted: boolean;
  pastedLength: number;
}

interface PendingSendPayload {
  text: string;
  options: HerSendMessageOptionsDto;
  fromComposer: boolean;
  retryId: string;
  quickQuestion: boolean;
}

interface KeyframeStop {
  t: number;
  v: number;
}

function sampleCatCurve(u: number, stops: Array<KeyframeStop>): number {
  if (stops.length === 0) return 0;
  if (u <= stops[0].t) return stops[0].v;
  const last = stops[stops.length - 1];
  if (u >= last.t) return last.v;
  for (let i = 0; i < stops.length - 1; i++) {
    const s0 = stops[i];
    const s1 = stops[i + 1];
    if (u <= s1.t) {
      const span = Math.max(0.000001, s1.t - s0.t);
      const p = (u - s0.t) / span;
      return s0.v + ((s1.v - s0.v) * (1 - Math.cos(Math.PI * p))) / 2;
    }
  }
  return last.v;
}

function formatByteCount(bytes: number): string {
  if (bytes <= 0) return '0 B';
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  if (bytes < 1024 * 1024 * 1024) return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
  return `${(bytes / (1024 * 1024 * 1024)).toFixed(2)} GB`;
}

function extractSkillMentions(text: string): Array<string> {
  const out: Array<string> = [];
  const parts = text.split(/\s+/);
  for (let i = 0; i < parts.length; i++) {
    const token = parts[i];
    if (token.startsWith('/skill:') && token.length > 7) {
      const clean = token.replace(/[^A-Za-z0-9_:\-]/g, '');
      if (clean.length > 7 && !out.includes(clean)) {
        out.push(clean);
      }
    }
  }
  return out;
}

const PASTE_ATTACH_THRESHOLD: number = 5000;
const PASTE_TEXT_RESTORE_MAX: number = 40000;
const HER_GREET_DURATION_MS: number = 1260;

function transparentHexOf(hex: string): string {
  const clean = hex.startsWith('#') ? hex.slice(1) : hex;
  if (clean.length === 6) {
    return `#00${clean}`;
  }
  if (clean.length === 8) {
    return `#00${clean.slice(2)}`;
  }
  return '#00000000';
}

const CAT_DY_STOPS: Array<KeyframeStop> = [
  { t: 0.0, v: 0.0 },
  { t: 0.1, v: 0.0 },
  { t: 0.24, v: -3.7 },
  { t: 0.44, v: -2.5 },
  { t: 0.62, v: -3.2 },
  { t: 0.82, v: 0.0 },
  { t: 1.0, v: 0.0 },
];
const CAT_ROT_STOPS: Array<KeyframeStop> = [
  { t: 0.0, v: 0.0 },
  { t: 0.1, v: 0.0 },
  { t: 0.24, v: -4.2 },
  { t: 0.44, v: -2.8 },
  { t: 0.62, v: -4.0 },
  { t: 0.82, v: 0.8 },
  { t: 1.0, v: 0.0 },
];
const CAT_SX_STOPS: Array<KeyframeStop> = [
  { t: 0.0, v: 1.0 },
  { t: 0.1, v: 1.03 },
  { t: 0.24, v: 0.985 },
  { t: 0.62, v: 1.0 },
  { t: 0.82, v: 1.02 },
  { t: 1.0, v: 1.0 },
];
const CAT_SY_STOPS: Array<KeyframeStop> = [
  { t: 0.0, v: 1.0 },
  { t: 0.1, v: 0.96 },
  { t: 0.24, v: 1.02 },
  { t: 0.62, v: 1.0 },
  { t: 0.82, v: 0.98 },
  { t: 1.0, v: 1.0 },
];
const CAT_EAR_L_STOPS: Array<KeyframeStop> = [
  { t: 0.0, v: 0.0 },
  { t: 0.22, v: -5.0 },
  { t: 0.58, v: -3.0 },
  { t: 0.8, v: 0.0 },
  { t: 1.0, v: 0.0 },
];
const CAT_EAR_R_STOPS: Array<KeyframeStop> = [
  { t: 0.0, v: 0.0 },
  { t: 0.2, v: 7.0 },
  { t: 0.38, v: -3.0 },
  { t: 0.56, v: 6.0 },
  { t: 0.76, v: 0.0 },
  { t: 1.0, v: 0.0 },
];
const CAT_TUCK_STOPS: Array<KeyframeStop> = [
  { t: 0.0, v: 0.0 },
  { t: 0.12, v: -8.8 },
  { t: 0.84, v: -8.8 },
  { t: 1.0, v: 0.0 },
];
const CAT_BLUSH_STOPS: Array<KeyframeStop> = [
  { t: 0.0, v: 0.6 },
  { t: 0.22, v: 0.85 },
  { t: 0.74, v: 0.85 },
  { t: 1.0, v: 0.6 },
];
const CAT_ARC_SCALE_STOPS: Array<KeyframeStop> = [
  { t: 0.1, v: 0.35 },
  { t: 0.19, v: 1.0 },
  { t: 0.75, v: 1.0 },
  { t: 0.83, v: 0.35 },
];
const CAT_PRE_SMILE_STOPS: Array<KeyframeStop> = [
  { t: 0.0, v: 1.0 },
  { t: 0.09, v: 0.12 },
];
const CAT_POST_SMILE_STOPS: Array<KeyframeStop> = [
  { t: 0.84, v: 0.12 },
  { t: 0.94, v: 1.0 },
  { t: 1.0, v: 1.0 },
];
const CAT_PAW_ALPHA_STOPS: Array<KeyframeStop> = [
  { t: 0.0, v: 0.0 },
  { t: 0.09, v: 1.0 },
  { t: 0.85, v: 1.0 },
  { t: 0.93, v: 0.0 },
  { t: 1.0, v: 0.0 },
];
const CAT_PAW_DX_STOPS: Array<KeyframeStop> = [
  { t: 0.0, v: -6.8 },
  { t: 0.21, v: 0.0 },
  { t: 0.37, v: 1.45 },
  { t: 0.53, v: 0.0 },
  { t: 0.69, v: 1.25 },
  { t: 0.84, v: -2.1 },
  { t: 0.93, v: -6.8 },
  { t: 1.0, v: -6.8 },
];
const CAT_PAW_DY_STOPS: Array<KeyframeStop> = [
  { t: 0.0, v: 12.5 },
  { t: 0.21, v: 0.0 },
  { t: 0.37, v: 0.6 },
  { t: 0.53, v: 0.0 },
  { t: 0.69, v: 0.5 },
  { t: 0.84, v: 4.2 },
  { t: 0.93, v: 12.5 },
  { t: 1.0, v: 12.5 },
];
const CAT_PAW_ROT_STOPS: Array<KeyframeStop> = [
  { t: 0.0, v: 34.0 },
  { t: 0.21, v: -9.0 },
  { t: 0.37, v: 20.0 },
  { t: 0.53, v: -8.0 },
  { t: 0.69, v: 18.0 },
  { t: 0.84, v: 20.0 },
  { t: 0.93, v: 34.0 },
  { t: 1.0, v: 34.0 },
];
const CAT_PAW_SC_STOPS: Array<KeyframeStop> = [
  { t: 0.0, v: 0.72 },
  { t: 0.21, v: 1.0 },
  { t: 0.84, v: 0.92 },
  { t: 0.93, v: 0.72 },
  { t: 1.0, v: 0.72 },
];

// --- Native `waveform_path_ecg_square` Progress Icon (`HerEcgIconView`) ---

@Component
struct HerEcgIconView {
  @Prop sizeVp: number = 20;
  @Prop strokeHex: string = '#171717';

  build() {
    SymbolGlyph($r('sys.symbol.waveform_path_ecg_square'))
      .fontSize(this.sizeVp)
      .fontColor([this.strokeHex])
      .fontWeight(FontWeight.Medium)
  }
}

// --- Native Declarative Lavender Cat Avatar (`HerAvatarView`) ---

@Component
export struct HerAvatarView {
  @Prop sizeVp: number = 72;
  @Prop @Watch('onAvatarPropsChanged') busy: boolean = false;
  @Prop @Watch('onAvatarPropsChanged') asleep: boolean = false;
  @Prop @Watch('onAvatarPropsChanged') greet: boolean = false;

  @State private breathPhase: number = 0;
  @State private blinkScale: number = 1;
  @State private lookPhase: number = 0;
  @State private waveProgress: number = -1;

  private greetAnimator: AnimatorResult | null = null;
  private greetedOnce: boolean = false;
  private wasGreet: boolean = false;
  private lastBreathMode: string = '';
  private lastLookActive: boolean = false;
  private appeared: boolean = false;

  aboutToAppear(): void {
    this.wasGreet = this.greet;
    if (this.greet && !this.asleep) {
      this.greetedOnce = true;
    }
  }

  aboutToDisappear(): void {
    this.appeared = false;
    this.stopGreetAnimator();
  }

  private breathMode(): string {
    if (this.busy) return 'busy';
    if (this.asleep) return 'asleep';
    return 'idle';
  }

  private startIdleAnimations(): void {
    if (!this.appeared) return;
    const mode: string = this.breathMode();
    if (mode !== this.lastBreathMode) {
      this.lastBreathMode = mode;
      const halfPeriodMs: number = this.busy ? 400 : this.asleep ? 2500 : 1700;
      const ui: UIContext = this.getUIContext();
      ui.animateTo({ duration: 0 }, () => {
        this.breathPhase = 0;
      });
      ui.animateTo({
        duration: halfPeriodMs,
        iterations: -1,
        playMode: PlayMode.Alternate,
        curve: Curve.EaseInOut,
      }, () => {
        this.breathPhase = 1;
      });
    }

    const lookActive: boolean = this.busy && !this.asleep;
    if (lookActive !== this.lastLookActive) {
      this.lastLookActive = lookActive;
      const ui: UIContext = this.getUIContext();
      ui.animateTo({ duration: 0 }, () => {
        this.lookPhase = 0;
      });
      if (lookActive) {
        ui.animateTo({
          duration: 1200,
          iterations: -1,
          playMode: PlayMode.Alternate,
          curve: Curve.EaseInOut,
        }, () => {
          this.lookPhase = 1;
        });
      }
    }
  }

  private startBlinkLoop(): void {
    if (!this.appeared) return;
    this.blinkScale = 1;
    this.getUIContext().keyframeAnimateTo({ iterations: -1 }, [
      { duration: 2160, curve: Curve.Linear, event: () => { this.blinkScale = 1; } },
      { duration: 96, curve: Curve.EaseIn, event: () => { this.blinkScale = 0.1; } },
      { duration: 96, curve: Curve.EaseOut, event: () => { this.blinkScale = 1; } },
      { duration: 2448, curve: Curve.Linear, event: () => { this.blinkScale = 1; } },
    ]);
  }

  private stopGreetAnimator(): void {
    if (this.greetAnimator !== null) {
      try {
        this.greetAnimator.cancel();
      } catch {
        // Best-effort cleanup
      }
      this.greetAnimator = null;
    }
    this.waveProgress = -1;
  }

  private startGreetAnimator(): void {
    if (!this.appeared) return;
    this.stopGreetAnimator();
    const opts: AnimatorOptions = {
      duration: HER_GREET_DURATION_MS,
      easing: 'linear',
      delay: 0,
      fill: 'forwards',
      direction: 'normal',
      iterations: 1,
      begin: 0,
      end: 1,
    };
    try {
      const anim: AnimatorResult = this.getUIContext().createAnimator(opts);
      anim.onFrame = (progress: number) => {
        this.waveProgress = progress;
      };
      anim.onFinish = () => {
        this.waveProgress = -1;
        this.greetAnimator = null;
      };
      anim.onCancel = () => {
        this.waveProgress = -1;
      };
      this.greetAnimator = anim;
      this.waveProgress = 0;
      anim.play();
    } catch {
      this.waveProgress = -1;
    }
  }

  onAvatarPropsChanged(): void {
    if (!this.greet) {
      this.greetedOnce = false;
      this.stopGreetAnimator();
    } else if (this.asleep) {
      this.stopGreetAnimator();
    } else if (!this.wasGreet || !this.greetedOnce) {
      this.greetedOnce = true;
      this.startGreetAnimator();
    }
    this.wasGreet = this.greet;
    this.startIdleAnimations();
  }

  private scaleUnit(): number {
    return (this.sizeVp > 0 ? this.sizeVp : 72) / 104;
  }

  private bodyDy(): number {
    return this.waveProgress >= 0 ? sampleCatCurve(this.waveProgress, CAT_DY_STOPS) : 0;
  }

  private bodyRot(): number {
    return this.waveProgress >= 0 ? sampleCatCurve(this.waveProgress, CAT_ROT_STOPS) : 0;
  }

  private bodyScaleX(): number {
    if (this.waveProgress >= 0) return sampleCatCurve(this.waveProgress, CAT_SX_STOPS);
    return 1 + (this.busy ? 0.03 : 0.02) * this.breathPhase;
  }

  private bodyScaleY(): number {
    if (this.waveProgress >= 0) return sampleCatCurve(this.waveProgress, CAT_SY_STOPS);
    return 1 - (this.busy ? 0.04 : 0.025) * this.breathPhase;
  }

  private earLAngle(): number {
    return this.waveProgress >= 0 ? sampleCatCurve(this.waveProgress, CAT_EAR_L_STOPS) : 0;
  }

  private earRAngle(): number {
    return this.waveProgress >= 0 ? sampleCatCurve(this.waveProgress, CAT_EAR_R_STOPS) : 0;
  }

  private rightPawTuck(): number {
    return this.waveProgress >= 0 ? sampleCatCurve(this.waveProgress, CAT_TUCK_STOPS) : 0;
  }

  private blushAlpha(): number {
    return this.waveProgress >= 0 ? sampleCatCurve(this.waveProgress, CAT_BLUSH_STOPS) : 0.6;
  }

  private isGreetingSmile(): boolean {
    return this.waveProgress >= 0.1 && this.waveProgress < 0.84;
  }

  private eyeScaleY(): number {
    if (this.waveProgress >= 0) {
      if (this.isGreetingSmile()) {
        return sampleCatCurve(this.waveProgress, CAT_ARC_SCALE_STOPS);
      }
      return this.waveProgress < 0.1
        ? sampleCatCurve(this.waveProgress, CAT_PRE_SMILE_STOPS)
        : sampleCatCurve(this.waveProgress, CAT_POST_SMILE_STOPS);
    }
    return this.asleep ? 1 : this.blinkScale;
  }

  private eyeLookX(): number {
    if (this.waveProgress >= 0 || !this.busy || this.asleep) return 0;
    return -2.5 + 5.0 * this.lookPhase;
  }

  private eyeLookY(): number {
    return this.waveProgress < 0 && this.busy && !this.asleep ? -2.5 : 0;
  }

  private wavePawAlpha(): number {
    return this.waveProgress >= 0 ? sampleCatCurve(this.waveProgress, CAT_PAW_ALPHA_STOPS) : 0;
  }

  @Builder
  renderBlushCheek(cx: number, cy: number, k: number) {
    Row()
      .width(17.2 * k)
      .height(17.2 * k)
      .radialGradient({
        center: ['50%', '50%'],
        radius: 8.6 * k,
        colors: [
          ['rgba(255, 163, 190, 1.0)', 0.0],
          ['rgba(255, 163, 190, 0.52)', 0.55],
          ['rgba(255, 163, 190, 0.0)', 1.0],
        ],
      })
      .scale({ x: 1.0, y: 6.1 / 8.6 })
      .opacity(this.blushAlpha())
      .position({ x: (cx - 8 - 8.6) * k, y: (cy - 16 - 8.6) * k })
      .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  renderEye(ex: number, k: number) {
    Stack({ alignContent: Alignment.Center }) {
      Shape() {
        if (this.waveProgress >= 0 && this.isGreetingSmile()) {
          Path()
            .commands('M1.6 7.2Q6 1.4 10.4 7.2')
            .fill(Color.Transparent)
            .stroke('#3C2F3A')
            .strokeWidth(2.35)
            .strokeLineCap(LineCapStyle.Round)
        } else if (this.waveProgress < 0 && this.asleep) {
          Path()
            .commands('M1.6 5.4Q6 10.2 10.4 5.4')
            .fill(Color.Transparent)
            .stroke('#3C2F3A')
            .strokeWidth(2.1)
            .strokeLineCap(LineCapStyle.Round)
        } else {
          Ellipse()
            .width(8.2)
            .height(9.4)
            .position({ x: 1.9, y: 1.3 })
            .fill('#3C2F3A')
          Circle()
            .width(2.5)
            .height(2.5)
            .position({ x: 6.05, y: 3.15 })
            .fill('#FFFFFF')
        }
      }
      .viewPort({ x: 0, y: 0, width: 12, height: 12 })
      .width(12 * k)
      .height(12 * k)
    }
    .width(12 * k)
    .height(12 * k)
    .position({ x: (ex - 8 - 6) * k, y: (64 - 16 - 6) * k })
    .scale({ x: 1.0, y: this.eyeScaleY() })
    .translate({ x: this.eyeLookX() * k, y: this.eyeLookY() * k })
    .hitTestBehavior(HitTestMode.None)
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      // Soft feathered ground shadow (stays grounded while body breathes/waves)
      Row()
        .width(71 * this.scaleUnit())
        .height(71 * this.scaleUnit())
        .radialGradient({
          center: ['50%', '50%'],
          radius: 35.5 * this.scaleUnit(),
          colors: [
            ['rgba(75, 70, 96, 0.14)', 0.0],
            ['rgba(75, 70, 96, 0.08)', 0.55],
            ['rgba(75, 70, 96, 0.0)', 1.0],
          ],
        })
        .scale({ x: 1.0, y: 4.2 / 35.5 })
        .position({ x: (52 - 35.5) * this.scaleUnit(), y: (95 - 35.5) * this.scaleUnit() })
        .hitTestBehavior(HitTestMode.None)

      // Animated lavender cat body hierarchy
      Stack({ alignContent: Alignment.TopStart }) {
        // Left ear (Shape + Path, independently tilted during greeting)
        Shape() {
          Path()
            .commands('M22 37L18 9L42 21Z')
            .fill('#CBD3FB')
            .stroke('#CBD3FB')
            .strokeWidth(7.5)
            .strokeLineJoin(LineJoinStyle.Round)
          Path()
            .commands('M25 29L23.5 17L34.5 22.5Z')
            .fill('rgba(255, 163, 190, 0.55)')
            .stroke('rgba(255, 163, 190, 0.55)')
            .strokeWidth(2.6)
            .strokeLineJoin(LineJoinStyle.Round)
        }
        .viewPort({ x: 0, y: 0, width: 104, height: 104 })
        .width(this.sizeVp)
        .height(this.sizeVp)
        .rotate({
          angle: this.earLAngle(),
          centerX: 32 * this.scaleUnit(),
          centerY: 29 * this.scaleUnit(),
        })

        // Right ear (mirrored Shape + Path, independently tilted during greeting)
        Shape() {
          Path()
            .commands('M82 37L86 9L62 21Z')
            .fill('#CBD3FB')
            .stroke('#CBD3FB')
            .strokeWidth(7.5)
            .strokeLineJoin(LineJoinStyle.Round)
          Path()
            .commands('M79 29L80.5 17L69.5 22.5Z')
            .fill('rgba(255, 163, 190, 0.55)')
            .stroke('rgba(255, 163, 190, 0.55)')
            .strokeWidth(2.6)
            .strokeLineJoin(LineJoinStyle.Round)
        }
        .viewPort({ x: 0, y: 0, width: 104, height: 104 })
        .width(this.sizeVp)
        .height(this.sizeVp)
        .rotate({
          angle: this.earRAngle(),
          centerX: 72 * this.scaleUnit(),
          centerY: 29 * this.scaleUnit(),
        })

        // Resting left & right paws
        Row()
          .width(15 * this.scaleUnit())
          .height(15 * this.scaleUnit())
          .borderRadius(7.5 * this.scaleUnit())
          .linearGradient({
            direction: GradientDirection.RightBottom,
            colors: [['#D5DCFF', 0.0], ['#BBC4F6', 1.0]],
          })
          .position({ x: 0.5 * this.scaleUnit(), y: 62.5 * this.scaleUnit() })

        Row()
          .width(15 * this.scaleUnit())
          .height(15 * this.scaleUnit())
          .borderRadius(7.5 * this.scaleUnit())
          .linearGradient({
            direction: GradientDirection.LeftBottom,
            colors: [['#D1D8FC', 0.0], ['#B3BCF2', 1.0]],
          })
          .position({ x: 88.5 * this.scaleUnit(), y: 62.5 * this.scaleUnit() })
          .translate({ x: this.rightPawTuck() * this.scaleUnit() })

        // Brand vector coat, forehead sheen, face patch & mouth
        Image($r('app.media.her_cat_body'))
          .width(this.sizeVp)
          .height(this.sizeVp)
          .objectFit(ImageFit.Contain)
          .draggable(false)

        // Soft feathered blush cheeks
        this.renderBlushCheek(37.0, 73.0, this.scaleUnit())
        this.renderBlushCheek(83.0, 73.0, this.scaleUnit())

        // Eyes (open/blink/busy-look/smiling/asleep)
        this.renderEye(48.5, this.scaleUnit())
        this.renderEye(71.5, this.scaleUnit())

        // Raised waving right paw during greeting
        if (this.waveProgress >= 0 && this.wavePawAlpha() > 0.005) {
          Image($r('app.media.her_cat_wave_paw'))
            .width(this.sizeVp)
            .height(this.sizeVp)
            .objectFit(ImageFit.Contain)
            .draggable(false)
            .opacity(this.wavePawAlpha())
            .scale({
              x: sampleCatCurve(this.waveProgress, CAT_PAW_SC_STOPS),
              y: sampleCatCurve(this.waveProgress, CAT_PAW_SC_STOPS),
              centerX: 86 * this.scaleUnit(),
              centerY: 63 * this.scaleUnit(),
            })
            .rotate({
              angle: sampleCatCurve(this.waveProgress, CAT_PAW_ROT_STOPS),
              centerX: 86 * this.scaleUnit(),
              centerY: 63 * this.scaleUnit(),
            })
            .translate({
              x: sampleCatCurve(this.waveProgress, CAT_PAW_DX_STOPS) * this.scaleUnit(),
              y: sampleCatCurve(this.waveProgress, CAT_PAW_DY_STOPS) * this.scaleUnit(),
            })
        }
      }
      .width(this.sizeVp)
      .height(this.sizeVp)
      .scale({
        x: this.bodyScaleX(),
        y: this.bodyScaleY(),
        centerX: 52 * this.scaleUnit(),
        centerY: 94 * this.scaleUnit(),
      })
      .rotate({
        angle: this.bodyRot(),
        centerX: 52 * this.scaleUnit(),
        centerY: 94 * this.scaleUnit(),
      })
      .translate({ y: this.bodyDy() * this.scaleUnit() })
    }
    .width(this.sizeVp)
    .height(this.sizeVp)
    .onAppear(() => {
      this.appeared = true;
      this.startIdleAnimations();
      this.startBlinkLoop();
      if (this.greet && !this.asleep && this.greetedOnce && this.greetAnimator === null) {
        this.startGreetAnimator();
      }
    })
  }
}

// --- Secure Credential & MCP Authorization Card (`HerSecureCardView`) ---

@Component
struct HerSecureCardView {
  @Prop @Watch('onCardChanged') card: HerSecureCardDto = {
    cardId: '',
    kind: 'connect',
    askedByOwner: true,
    phase: 'form',
    endedOutcome: '',
    endedSummary: '',
    note: '',
    headerLabel: '',
    title: '',
    target: '',
    url: '',
    description: '',
    primaryButtonLabel: '',
    secondaryButtonLabel: '',
    connectorName: '',
    isCommand: false,
    isKeyRotate: false,
    reconnect: false,
    isChromeTakeover: false,
    isAppFill: false,
    isVerifyOnly: false,
    isHttps: true,
    fields: [],
  };
  @Prop machineName: string = '';
  @Prop @Watch('onConvOnlineChanged') convOnline: boolean = true;
  @Prop @Watch('onBackgroundEpochChanged') backgroundEpoch: number = 0;
  @Prop wideLayout: boolean = false;
  @Prop palette: HermeshPalette = LIGHT_PALETTE;

  @State fieldValues: Record<string, string> = {};
  @State revealedIds: Array<string> = [];
  @State submitting: boolean = false;
  private autoSignInLaunchedCardId: string = '';

  aboutToAppear(): void {
    this.handleCardPhaseTransition();
  }

  onCardChanged(): void {
    if (this.card.phase !== 'form') {
      this.wipeSecrets();
    }
    this.handleCardPhaseTransition();
  }

  private handleCardPhaseTransition(): void {
    const eng = AppStore.instance.getEngine();
    if (this.card.kind === 'connect' && this.card.connectorName.length > 0) {
      if (
        this.card.phase === 'signIn' &&
        this.convOnline &&
        this.autoSignInLaunchedCardId !== this.card.cardId
      ) {
        this.autoSignInLaunchedCardId = this.card.cardId;
        void this.reopenConnectSignIn();
      } else if (this.card.phase === 'ended' && eng !== null) {
        eng.her.cancelProviderOAuth(`mcp:${this.card.connectorName}`);
      }
    }
  }

  onConvOnlineChanged(): void {
    if (!this.convOnline) {
      this.wipeSecrets();
    } else {
      this.handleCardPhaseTransition();
    }
  }

  onBackgroundEpochChanged(): void {
    // Re-mask any revealed secret fields immediately when app enters background
    this.revealedIds = [];
  }

  aboutToDisappear(): void {
    this.wipeSecrets();
  }

  private wipeSecrets(): void {
    const empty: Record<string, string> = {};
    this.fieldValues = empty;
    this.revealedIds = [];
  }

  private fieldValue(id: string): string {
    const v = this.fieldValues[id];
    return v !== undefined ? v : '';
  }

  private setFieldValue(id: string, val: string): void {
    const next: Record<string, string> = {};
    const keys = Object.keys(this.fieldValues);
    for (let i = 0; i < keys.length; i++) {
      const k = keys[i];
      next[k] = this.fieldValues[k];
    }
    next[id] = val;
    this.fieldValues = next;
  }

  private isRevealed(id: string): boolean {
    return this.revealedIds.includes(id);
  }

  private toggleRevealed(id: string): void {
    if (this.revealedIds.includes(id)) {
      this.revealedIds = this.revealedIds.filter((x: string) => x !== id);
    } else {
      const next = this.revealedIds.slice();
      next.push(id);
      this.revealedIds = next;
    }
  }

  private isFormBusy(): boolean {
    return this.submitting || this.card.phase === 'busy';
  }

  private canSubmitForm(): boolean {
    if (this.isFormBusy() || !this.convOnline) return false;
    for (let i = 0; i < this.card.fields.length; i++) {
      const f = this.card.fields[i];
      const v = this.fieldValue(f.id);
      if (f.secret ? v.length === 0 : v.trim().length === 0) {
        return false;
      }
    }
    return true;
  }

  private async reopenConnectSignIn(): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.submitting || !this.convOnline) return;
    try {
      if (this.card.connectorName.length > 0) {
        await eng.her.startProviderOAuth(`mcp:${this.card.connectorName}`, new PaneConsoleLoopbackFetcher());
      } else if (this.card.url.length > 0) {
        await AppStore.instance.openExternalUrl(this.card.url);
      }
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    }
  }

  private async submitDecision(decision: string): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.submitting) return;
    if (decision !== 'decline' && (this.card.phase === 'busy' || !this.convOnline)) return;
    if (decision === 'decline' && this.card.kind === 'connect' && this.card.connectorName.length > 0) {
      eng.her.cancelProviderOAuth(`mcp:${this.card.connectorName}`);
    }
    const snapshot: Record<string, string> = {};
    for (let i = 0; i < this.card.fields.length; i++) {
      const f = this.card.fields[i];
      const raw = this.fieldValue(f.id);
      snapshot[f.id] = f.secret ? raw : raw.trim();
    }
    // Immediately wipe transient values & reveal state from UI memory before RPC
    this.wipeSecrets();
    this.submitting = true;
    try {
      await eng.her.answerSecureCard(this.card.cardId, decision, snapshot);
      triggerHaptic('success');
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.submitting = false;
    }
  }

  build() {
    if (this.card.phase === 'ended') {
      Row({ space: 8 }) {
        HermeshSymbol({
          name: this.card.endedOutcome === 'done' ? 'checkmark.circle.fill' : 'lock.fill',
          sizeVp: 15,
          color: this.card.endedOutcome === 'done' ? this.palette.success : this.palette.inkSecondary,
        })
        Text(this.card.endedSummary)
          .fontSize(13)
          .fontColor(this.palette.inkSecondary)
          .layoutWeight(1)
        if (this.card.kind === 'connect' && this.card.endedOutcome === 'done' && this.card.connectorName.length > 0) {
          Text(L('Manage'))
            .fontSize(12.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.brandAccent)
            .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            .backgroundColor(this.palette.surfaceElevated)
            .borderRadius(12)
            .onClick(() => {
              AppStore.instance.pushRoute(createRouteEntry('HerConnector', this.card.connectorName));
            })
        }
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 9, bottom: 9 })
      .backgroundColor(this.palette.surface)
      .borderRadius(14)
      .border({ width: 0.5, color: this.palette.border })
    } else {
      Column() {
        Column({ space: 11 }) {
          if (this.card.kind === 'site_login' && !this.card.isChromeTakeover) {
            // Direct site / app login header matching iOS HerSecureCard.siteLoginForm
            Row({ space: 10 }) {
              Row() {
                HermeshSymbol({
                  name: this.card.isAppFill
                    ? 'macwindow'
                    : this.card.isHttps
                      ? 'checkmark.shield'
                      : 'lock.fill',
                  sizeVp: 18,
                  color:
                    this.card.isHttps || this.card.isAppFill
                      ? this.palette.success
                      : this.palette.inkSecondary,
                })
              }
              .width(36)
              .height(36)
              .borderRadius(10)
              .backgroundColor(
                this.card.isHttps || this.card.isAppFill
                  ? this.palette.successSoft
                  : this.palette.surfaceElevated
              )
              .justifyContent(FlexAlign.Center)

              Column({ space: 2 }) {
                Row({ space: 6 }) {
                  Text(this.card.target)
                    .fontSize(15.5)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.palette.ink)
                    .maxLines(1)
                    .copyOption(CopyOptions.LocalDevice)
                  if (this.card.isHttps || this.card.isAppFill) {
                    Text(this.card.isAppFill ? L('App') : 'HTTPS')
                      .fontSize(10.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.palette.success)
                      .backgroundColor(this.palette.successSoft)
                      .borderRadius(8)
                      .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                  }
                }
                Text(this.card.headerLabel.length > 0 ? this.card.headerLabel : this.card.title)
                  .fontSize(12)
                  .fontColor(this.palette.inkSecondary)
                  .maxLines(1)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
          } else {
            // MCP Connect & Chrome Takeover header line
            Row({ space: 6 }) {
              HermeshSymbol({
                name: 'lock.fill',
                sizeVp: 13,
                color: this.palette.inkSecondary,
              })
              Text(this.card.headerLabel)
                .fontSize(12)
                .fontColor(this.palette.inkSecondary)
                .maxLines(1)
                .layoutWeight(1)
              if (this.card.isHttps || this.card.isAppFill) {
                Text(this.card.isAppFill ? L('App') : 'HTTPS')
                  .fontSize(10.5)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.palette.success)
                  .backgroundColor(this.palette.successSoft)
                  .borderRadius(8)
                  .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              }
            }
            .width('100%')

            // Title & target host / command
            Column({ space: 3 }) {
              Text(this.card.title)
                .fontSize(13)
                .fontColor(this.palette.inkSecondary)
              Text(this.card.target)
                .fontSize(15.5)
                .fontWeight(FontWeight.Bold)
                .fontFamily(this.card.isCommand ? 'monospace' : 'sans-serif')
                .fontColor(this.palette.ink)
                .copyOption(CopyOptions.LocalDevice)
              if (this.card.url.length > 0 && this.card.url !== this.card.target) {
                Text(this.card.url)
                  .fontSize(11.5)
                  .fontColor(this.palette.inkTertiary)
                  .maxLines(1)
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          if (!this.card.askedByOwner) {
            Row({ space: 6 }) {
              HermeshSymbol({
                name: 'exclamationmark.triangle.fill',
                sizeVp: 14,
                color: this.palette.warning,
              })
              Text(L('You didn’t request this'))
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.warning)
            }
            .width('100%')
            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
            .backgroundColor(this.palette.warningSoft)
            .borderRadius(10)
          }

          if (this.card.description.length > 0 && (this.card.kind !== 'site_login' || this.card.isChromeTakeover)) {
            Text(this.card.description)
              .fontSize(12.5)
              .lineHeight(18)
              .fontColor(this.palette.inkSecondary)
              .width('100%')
          }

          if (this.card.phase === 'signIn') {
            Row({ space: 8 }) {
              LoadingProgress()
                .width(18)
                .height(18)
                .color(this.palette.inkSecondary)
              Text(
                this.card.isChromeTakeover
                  ? herL('Sign in natively in Chrome. Model access is paused.')
                  : herL('Waiting for you to sign in and authorize in your browser…')
              )
                .fontSize(12.5)
                .fontColor(this.palette.inkSecondary)
                .layoutWeight(1)
            }
            .width('100%')

            if (!this.convOnline) {
              Text(
                this.card.isChromeTakeover
                  ? L('%@ is offline. Secrets are not queued offline.', this.machineName)
                  : L('%@ is offline. Credentials aren’t saved or queued offline.', this.machineName)
              )
                .fontSize(12)
                .fontColor(this.palette.inkSecondary)
                .width('100%')
            }

            Row({ space: 8 }) {
              Button(L('Cancel'))
                .layoutWeight(1)
                .height(38)
                .fontSize(13)
                .enabled(this.convOnline && !this.submitting)
                .opacity(this.convOnline && !this.submitting ? 1.0 : this.palette.disabledOpacity)
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor(this.palette.surfaceElevated)
                .fontColor(this.palette.ink)
                .borderRadius(12)
                .onClick(() => {
                  this.submitDecision('decline');
                })
              if (this.card.kind === 'connect') {
                Button(L('Open Sign-In Page Again'))
                  .layoutWeight(1)
                  .height(38)
                  .fontSize(12.5)
                  .enabled(this.convOnline && !this.submitting)
                  .opacity(this.convOnline && !this.submitting ? 1.0 : this.palette.disabledOpacity)
                  .buttonStyle(ButtonStyleMode.NORMAL)
                  .backgroundColor(this.palette.surfaceElevated)
                  .fontColor(this.palette.ink)
                  .borderRadius(12)
                  .onClick(() => {
                    this.reopenConnectSignIn();
                  })
              } else if (this.card.isChromeTakeover) {
                Button(herL('Bring Tab to Front'))
                  .layoutWeight(1)
                  .height(38)
                  .fontSize(12.5)
                  .enabled(this.convOnline && !this.submitting)
                  .opacity(this.convOnline && !this.submitting ? 1.0 : this.palette.disabledOpacity)
                  .buttonStyle(ButtonStyleMode.NORMAL)
                  .backgroundColor(this.palette.surfaceElevated)
                  .fontColor(this.palette.ink)
                  .borderRadius(12)
                  .onClick(() => {
                    this.submitDecision('takeover_start');
                  })
                Button(herL('I’m Signed In'))
                  .layoutWeight(1)
                  .height(38)
                  .fontSize(12.5)
                  .fontWeight(FontWeight.Medium)
                  .enabled(this.convOnline && !this.submitting)
                  .opacity(this.convOnline && !this.submitting ? 1.0 : this.palette.disabledOpacity)
                  .buttonStyle(ButtonStyleMode.EMPHASIZED)
                  .backgroundColor(this.palette.brandAccent)
                  .fontColor($r('app.color.fixed_light_content'))
                  .borderRadius(12)
                  .onClick(() => {
                    this.submitDecision('takeover_done');
                  })
              }
            }
            .width('100%')
          } else {
            // Transient credential fields with inline 28x28 eye/eye.slash button inside input row
            ForEach(
              this.card.fields,
              (f: HerSecureCardFieldDto) => {
                Row({ space: 4 }) {
                  TextInput({
                    text: this.fieldValue(f.id),
                    placeholder: f.label,
                  })
                    .type(
                      f.secret && !this.isRevealed(f.id)
                        ? InputType.Password
                        : InputType.Normal
                    )
                    .showPasswordIcon(false)
                    .layoutWeight(1)
                    .height(40)
                    .fontSize(14)
                    .fontColor(this.palette.ink)
                    .placeholderColor(this.palette.inkTertiary)
                    .backgroundColor('transparent')
                    .padding({ left: 0, right: 0 })
                    .enabled(!this.isFormBusy() && this.convOnline)
                    .onChange((v: string) => {
                      this.setFieldValue(f.id, v);
                    })

                  if (f.secret) {
                    Button({ type: ButtonType.Normal, stateEffect: true }) {
                      HermeshSymbol({
                        name: this.isRevealed(f.id) ? 'eye.slash' : 'eye',
                        sizeVp: 16,
                        color: this.palette.inkSecondary,
                      })
                    }
                    .buttonStyle(ButtonStyleMode.TEXTUAL)
                    .backgroundColor(Color.Transparent)
                    .padding(0)
                    .width(28)
                    .height(28)
                    .borderRadius(8)
                    .enabled(!this.isFormBusy() && this.convOnline)
                    .opacity(this.convOnline && !this.isFormBusy() ? 1.0 : this.palette.disabledOpacity)
                    .onClick(() => {
                      if (!this.convOnline || this.isFormBusy()) return;
                      this.toggleRevealed(f.id);
                    })
                  }
                }
                .width('100%')
                .height(42)
                .padding({ left: 12, right: f.secret ? 6 : 12 })
                .backgroundColor(this.palette.surfaceElevated)
                .borderRadius(12)
                .alignItems(VerticalAlign.Center)
              },
              (f: HerSecureCardFieldDto) =>
                `scf-${this.card.cardId}-${f.id}-${this.isRevealed(f.id) ? '1' : '0'}-${this.convOnline ? 'up' : 'dn'}`
            )

            if (!this.convOnline) {
              Text(
                this.card.isChromeTakeover
                  ? L('%@ is offline. Secrets are not queued offline.', this.machineName)
                  : L('%@ is offline. Credentials aren’t saved or queued offline.', this.machineName)
              )
                .fontSize(12)
                .fontColor(this.palette.inkSecondary)
                .width('100%')
            }

            if (this.card.note.length > 0) {
              Text(this.card.note)
                .fontSize(12)
                .fontColor(this.palette.danger)
                .width('100%')
            }

            Row({ space: 8 }) {
              Button(this.card.secondaryButtonLabel)
                .layoutWeight(1)
                .height(40)
                .fontSize(13)
                .enabled(this.convOnline && !this.isFormBusy())
                .opacity(this.convOnline && !this.isFormBusy() ? 1.0 : this.palette.disabledOpacity)
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor(this.palette.surfaceElevated)
                .fontColor(this.palette.ink)
                .borderRadius(12)
                .onClick(() => {
                  this.submitDecision('decline');
                })

              Row({ space: 5 }) {
                if (this.card.kind === 'site_login' && !this.card.isChromeTakeover) {
                  HermeshSymbol({
                    name: 'lock.fill',
                    sizeVp: 13,
                    color: this.palette.fixedLight,
                  })
                }
                Text(this.isFormBusy() ? L('Connecting…') : this.card.primaryButtonLabel)
                  .fontSize(13.5)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.fixed_light_content'))
                  .maxLines(1)
              }
              .layoutWeight(1)
              .height(40)
              .padding({ left: 10, right: 10 })
              .backgroundColor(this.palette.brandAccent)
              .borderRadius(12)
              .justifyContent(FlexAlign.Center)
              .enabled(this.canSubmitForm())
              .opacity(this.canSubmitForm() ? 1.0 : this.palette.disabledOpacity)
              .onClick(() => {
                if (!this.canSubmitForm()) return;
                if (this.card.kind === 'connect') {
                  this.submitDecision('approve');
                } else if (this.card.isChromeTakeover) {
                  this.submitDecision('takeover_start');
                } else {
                  this.submitDecision('fill');
                }
              })
            }
            .width('100%')
          }
        }
        .width('100%')
        .padding(14)
        .alignItems(HorizontalAlign.Start)

        if (this.card.kind === 'site_login' && !this.card.isChromeTakeover) {
          Divider()
            .color(this.palette.borderSubtle)
            .strokeWidth(0.5)

          Row({ space: 6 }) {
            HermeshSymbol({
              name: 'lock.fill',
              sizeVp: 12,
              color: this.palette.success,
            })
            Text(
              this.card.isAppFill
                ? L('Filled directly into app · never saved or seen by AI')
                : L('Filled directly · never saved or seen by AI')
            )
              .fontSize(11.5)
              .fontColor(this.palette.inkSecondary)
              .maxLines(2)
              .layoutWeight(1)
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 9, bottom: 9 })
          .backgroundColor(this.palette.surfaceElevated)
        }
      }
      .width('100%')
      .backgroundColor(this.palette.surface)
      .borderRadius(18)
      .clip(true)
      .border({ width: 0.5, color: this.palette.border })
      .alignItems(HorizontalAlign.Start)
    }
  }
}

// --- Conversational No-Model Onboarding (`HerOnboardingCardView`) ---

@Component
struct HerOnboardingCardView {
  @Prop botName: string = 'Her';
  @Prop machineName: string = '';
  @Prop palette: HermeshPalette = LIGHT_PALETTE;

  @State mode: string = 'ways'; // 'ways' | 'chatgpt' | 'plans' | 'providers' | 'key'
  @State triedAnotherWay: boolean = false;
  @State selectedProviderId: string = '';
  @State selectedProviderTitle: string = '';
  @State selectedIsPlan: boolean = false;
  @State selectedKeyUrl: string = '';
  @State liveKeyUrls: Record<string, string> = {};
  @State keyInput: string = '';
  @State busy: boolean = false;
  @State errorMessage: string = '';
  @State openCodeStatus: HerSubscriptionStatusDto | null = null;
  @State livePlanSpecs: Array<OnboardingProviderSpec> = [];
  @State liveKeySpecs: Array<OnboardingProviderSpec> = [];
  private openCodePollTimer: number = -1;
  private openCodePolling: boolean = false;
  private oauthGeneration: number = 0;

  aboutToAppear(): void {
    this.loadLiveProviderKeyUrls();
  }

  aboutToDisappear(): void {
    this.stopOpenCodePolling();
  }

  private stopOpenCodePolling(): void {
    if (this.openCodePollTimer >= 0) {
      clearInterval(this.openCodePollTimer);
      this.openCodePollTimer = -1;
    }
    this.openCodePolling = false;
  }

  private startOpenCodePolling(): void {
    if (this.openCodePollTimer >= 0) {
      return;
    }
    this.openCodePollTimer = setInterval(() => {
      void this.pollOpenCodeStatus();
    }, 2000);
  }

  private async pollOpenCodeStatus(): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.openCodePolling) {
      return;
    }
    this.openCodePolling = true;
    try {
      const st = await eng.her.loadOpenCodeStatus();
      this.openCodeStatus = st;
      if (!st.pending) {
        this.stopOpenCodePolling();
        if (st.ready) {
          this.errorMessage = '';
          this.mode = 'ways';
          AppStore.instance.showToast(herL('Signed in to OpenCode Go'));
        } else if (st.expired) {
          this.errorMessage = herL('The sign-in expired; sign in again');
          this.mode = 'plans';
        } else if (st.message.length > 0) {
          this.errorMessage = st.message;
          this.mode = 'plans';
        }
      }
    } catch (err) {
      this.stopOpenCodePolling();
      this.errorMessage = err instanceof Error ? err.message : String(err);
      this.mode = 'plans';
    } finally {
      this.openCodePolling = false;
    }
  }

  private async startOpenCodeSignIn(): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.busy) {
      return;
    }
    this.busy = true;
    this.errorMessage = '';
    try {
      const res = await eng.her.startProviderOAuth('opencode', new PaneConsoleLoopbackFetcher());
      if (res.state === 'pending') {
        const st: HerSubscriptionStatusDto = {
          kind: 'opencode',
          state: 'pending',
          ready: false,
          expired: false,
          pending: true,
          account: '',
          authorizeUrl: res.authorizeUrl,
          userCode: res.userCode,
          loginId: res.loginId,
          message: res.errorMessage,
        };
        this.openCodeStatus = st;
        this.mode = 'opencode';
        this.startOpenCodePolling();
      } else if (res.state === 'connected') {
        this.errorMessage = '';
        this.mode = 'ways';
        AppStore.instance.showToast(herL('Signed in to OpenCode Go'));
      } else if (res.errorMessage.length > 0) {
        this.errorMessage = res.errorMessage;
        this.mode = 'plans';
      }
    } catch (err) {
      this.errorMessage = err instanceof Error ? err.message : String(err);
      this.mode = 'plans';
    } finally {
      this.busy = false;
    }
  }

  private async cancelOpenCodeSignIn(): Promise<void> {
    const eng = AppStore.instance.getEngine();
    const loginId = this.openCodeStatus?.loginId ?? '';
    this.stopOpenCodePolling();
    if (eng === null) {
      return;
    }
    try {
      const st = await eng.her.cancelOpenCodeLogin(loginId);
      this.openCodeStatus = st;
      if (!st.pending) {
        this.errorMessage = '';
        this.mode = 'plans';
      }
    } catch (err) {
      this.errorMessage = err instanceof Error ? err.message : String(err);
      this.mode = 'plans';
    }
  }

  private specFromProviderRow(
    row: HerProviderRowDto,
    fallback: Array<OnboardingProviderSpec>,
    isPlan: boolean
  ): OnboardingProviderSpec {
    let known: OnboardingProviderSpec | null = null;
    for (let i = 0; i < fallback.length; i++) {
      if (fallback[i].id === row.id) {
        known = fallback[i];
        break;
      }
    }
    if (known !== null) {
      return {
        id: row.id,
        titleKey: known.titleKey,
        noteKey: known.noteKey,
        isPlan: known.isPlan,
        useOpenCodeOAuth: row.id === 'opencode-go' || known.useOpenCodeOAuth,
        defaultKeyUrl: row.keyUrl.length > 0 ? row.keyUrl : known.defaultKeyUrl,
      };
    }
    return {
      id: row.id,
      titleKey: row.name.length > 0 ? row.name : row.id,
      noteKey: isPlan ? 'Token Plan' : 'API Key',
      isPlan: isPlan,
      useOpenCodeOAuth: row.id === 'opencode-go',
      defaultKeyUrl: row.keyUrl,
    };
  }

  private buildProviderSpecs(rows: Array<HerProviderRowDto>, fallback: Array<OnboardingProviderSpec>, isPlan: boolean): Array<OnboardingProviderSpec> {
    const out: Array<OnboardingProviderSpec> = [];
    const seen: Array<string> = [];
    for (let i = 0; i < rows.length; i++) {
      const row = rows[i];
      if (row.id.length === 0 || seen.includes(row.id)) continue;
      seen.push(row.id);
      out.push(this.specFromProviderRow(row, fallback, isPlan));
    }
    return out;
  }

  private currentPlanSpecs(): Array<OnboardingProviderSpec> {
    return this.livePlanSpecs.length > 0 ? this.livePlanSpecs : ONBOARDING_PLAN_SPECS;
  }

  private currentKeySpecs(): Array<OnboardingProviderSpec> {
    return this.liveKeySpecs.length > 0 ? this.liveKeySpecs : ONBOARDING_KEY_SPECS;
  }

  private async loadLiveProviderKeyUrls(): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    try {
      const m = await eng.her.loadModelsAndProviders();
      const map: Record<string, string> = {};
      const allRows: Array<HerProviderRowDto> = m.availablePlans
        .concat(m.addedPlans)
        .concat(m.availableKeyProviders)
        .concat(m.configuredProviders);
      for (let i = 0; i < allRows.length; i++) {
        const row = allRows[i];
        if (row.keyUrl.length > 0) {
          map[row.id] = row.keyUrl;
        }
      }
      this.liveKeyUrls = map;
      const planRows = m.availablePlans.length > 0 ? m.availablePlans : m.addedPlans;
      const keyRows = m.availableKeyProviders.length > 0 ? m.availableKeyProviders : m.configuredProviders;
      this.livePlanSpecs = this.buildProviderSpecs(planRows, ONBOARDING_PLAN_SPECS, true);
      this.liveKeySpecs = this.buildProviderSpecs(keyRows, ONBOARDING_KEY_SPECS, false);
    } catch {
      // Fall back to static catalog key URLs and provider lists
    }
  }

  private resolvedKeyUrl(): string {
    const live = this.liveKeyUrls[this.selectedProviderId];
    if (live !== undefined && live.length > 0) {
      return live;
    }
    return this.selectedKeyUrl;
  }

  private chooseAnotherWay(): void {
    this.oauthGeneration += 1;
    const pendingLogin = this.openCodeStatus;
    this.stopOpenCodePolling();
    const eng = AppStore.instance.getEngine();
    if (eng !== null) {
      eng.her.cancelProviderOAuth('chatgpt');
      if (pendingLogin !== null && pendingLogin.pending && pendingLogin.loginId.length > 0) {
        eng.her.cancelOpenCodeLogin(pendingLogin.loginId).catch(() => {});
      }
    }
    this.openCodeStatus = null;
    this.busy = false;
    this.keyInput = '';
    this.errorMessage = '';
    this.triedAnotherWay = true;
    this.mode = 'ways';
  }

  private async startChatGptSignIn(): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.busy) return;
    const generation = ++this.oauthGeneration;
    this.mode = 'chatgpt';
    this.busy = true;
    this.errorMessage = '';
    try {
      const res = await eng.her.startProviderOAuth('chatgpt', new PaneConsoleLoopbackFetcher());
      if (generation !== this.oauthGeneration) return;
      if (res.state === 'connected') {
        this.mode = 'ways';
        AppStore.instance.showToast(herL('Connected to ChatGPT'));
      } else if (res.state === 'cancelled') {
        this.errorMessage = herL('Sign-in cancelled. You can try again, or pick another way.');
        this.mode = 'ways';
      } else if (res.state === 'failed') {
        this.errorMessage =
          res.errorMessage.length > 0
            ? res.errorMessage
            : herL('I couldn’t connect to ChatGPT this time. You can try again, or pick another way.');
        this.mode = 'ways';
      }
    } catch (err) {
      if (generation === this.oauthGeneration) {
        this.errorMessage = err instanceof Error ? err.message : String(err);
        this.mode = 'ways';
      }
    } finally {
      if (generation === this.oauthGeneration) {
        this.busy = false;
      }
    }
  }

  private async pickPlanOrProvider(spec: OnboardingProviderSpec): Promise<void> {
    this.errorMessage = '';
    if (spec.useOpenCodeOAuth) {
      await this.startOpenCodeSignIn();
      return;
    }
    this.selectedProviderId = spec.id;
    this.selectedProviderTitle = spec.isPlan ? herL(spec.titleKey) : spec.titleKey;
    this.selectedIsPlan = spec.isPlan;
    this.selectedKeyUrl = spec.defaultKeyUrl;
    this.keyInput = '';
    this.mode = 'key';
  }

  private async submitApiKey(): Promise<void> {
    const eng = AppStore.instance.getEngine();
    const rawKey = this.keyInput.trim();
    // Wipe API key from component state immediately upon submit
    this.keyInput = '';
    if (eng === null || rawKey.length === 0 || this.busy || this.selectedProviderId.length === 0) {
      return;
    }
    this.busy = true;
    this.errorMessage = '';
    try {
      const res = await eng.her.setOnboardingApiKey(this.selectedProviderId, rawKey);
      if (res.verified) {
        AppStore.instance.showToast(L('Connected to %@', this.selectedProviderTitle));
      } else if (this.selectedIsPlan) {
        AppStore.instance.showToast(L('Saved. A plan’s key can only be checked on the first reply.'));
      } else {
        AppStore.instance.showToast(
          L('Saved. I couldn’t check the key with %@ yet, so let’s carry on.', this.selectedProviderTitle)
        );
      }
    } catch (err) {
      this.errorMessage = err instanceof Error ? err.message : String(err);
    } finally {
      this.busy = false;
    }
  }

  @Builder
  renderOnboardingOwnerBubble(text: string) {
    Row() {
      Blank()
      Row() {
        Text(text)
          .fontSize(15)
          .lineHeight(21)
          .fontColor(this.palette.bubbleText)
      }
      .padding({ left: 14, right: 14, top: 9, bottom: 9 })
      .backgroundColor(this.palette.bubble)
      .borderRadius(18)
      .constraintSize({ maxWidth: '84%' })
    }
    .width('100%')
  }

  @Builder
  renderOnboardingHerBubble(text: string, showError: boolean) {
    Column({ space: 6 }) {
      Text(text)
        .fontSize(15)
        .lineHeight(22)
        .fontColor(this.palette.ink)

      if (showError && this.errorMessage.length > 0) {
        Text(this.errorMessage)
          .fontSize(12.5)
          .fontColor(this.palette.danger)
      }
    }
    .padding({ left: 14, right: 14, top: 10, bottom: 10 })
    .backgroundColor(this.palette.surface)
    .borderRadius(18)
    .border({ width: 0.5, color: this.palette.border })
    .constraintSize({ maxWidth: '92%' })
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    Column({ space: 10 }) {
      // Her's initial conversational greeting bubble
      this.renderOnboardingHerBubble(
        herL(
          'Hi, I’m %@. I work on %@. Before we start, I need a model to think and answer with. Pick a way to connect one.',
          this.botName,
          this.machineName
        ),
        this.mode === 'ways' && !this.triedAnotherWay
      )

      if (this.mode === 'ways') {
        if (this.triedAnotherWay) {
          this.renderOnboardingOwnerBubble(herL('Try Another Way'))
          this.renderOnboardingHerBubble(L('Sure. Which way instead?'), true)
        }

        Column() {
          this.renderChoiceRow(
            herL('Sign In with ChatGPT'),
            herL('Use your ChatGPT subscription; you sign in in your browser'),
            false,
            true,
            () => {
              this.startChatGptSignIn();
            }
          )
          if (this.currentPlanSpecs().length > 0) {
            this.renderChoiceRow(
              herL('Connect a Token Plan'),
              herL('A model plan you subscribe to, such as Bailian, Volcengine Ark or GLM'),
              false,
              true,
              () => {
                this.errorMessage = '';
                this.mode = 'plans';
              }
            )
          }
          this.renderChoiceRow(
            herL('Enter an API Key'),
            herL('A key from DeepSeek, OpenAI, Anthropic and others'),
            false,
            false,
            () => {
              this.errorMessage = '';
              this.mode = 'providers';
            }
          )
        }
        .width('100%')
        .backgroundColor(this.palette.surface)
        .borderRadius(18)
        .border({ width: 0.5, color: this.palette.border })

        if (!this.triedAnotherWay) {
          Text(herL('Keys and sign-ins stay on %@', this.machineName))
            .fontSize(12)
            .fontColor(this.palette.inkTertiary)
            .padding({ left: 4 })
        }
      } else if (this.mode === 'chatgpt') {
        this.renderOnboardingOwnerBubble(herL('Sign In with ChatGPT'))

        Column({ space: 10 }) {
          Row({ space: 8 }) {
            LoadingProgress()
              .width(18)
              .height(18)
              .color(this.palette.inkSecondary)
            Text(herL('I’ve opened ChatGPT’s sign-in page. Come back here once you’ve signed in.'))
              .fontSize(14.5)
              .lineHeight(21)
              .fontColor(this.palette.ink)
              .layoutWeight(1)
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.palette.surface)
          .borderRadius(18)
          .border({ width: 0.5, color: this.palette.border })

          Text(herL('Try Another Way'))
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.brandAccent)
            .padding({ left: 14, right: 14, top: 8, bottom: 8 })
            .backgroundColor(this.palette.surface)
            .borderRadius(17)
            .border({ width: 0.5, color: this.palette.border })
            .onClick(() => {
              this.chooseAnotherWay();
            })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      } else if (this.mode === 'opencode') {
        this.renderOnboardingOwnerBubble(L('OpenCode Go'))

        Column({ space: 10 }) {
          Row({ space: 8 }) {
            LoadingProgress()
              .width(18)
              .height(18)
              .color(this.palette.inkSecondary)
            Text(
              this.openCodeStatus !== null && this.openCodeStatus.userCode.length > 0
                ? herL('Confirm code %@ in the browser…', this.openCodeStatus.userCode)
                : herL('Waiting for the sign-in in the browser…')
            )
              .fontSize(14.5)
              .lineHeight(21)
              .fontColor(this.palette.ink)
              .layoutWeight(1)
          }
          .width('100%')

          if (this.openCodeStatus !== null && this.openCodeStatus.userCode.length > 0) {
            Text(this.openCodeStatus.userCode)
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontFamily('monospace')
              .fontColor(this.palette.ink)
              .copyOption(CopyOptions.LocalDevice)
              .width('100%')
              .textAlign(TextAlign.Center)
          }

          Row({ space: 8 }) {
            Button(L('Cancel'))
              .layoutWeight(1)
              .height(36)
              .fontSize(13)
              .buttonStyle(ButtonStyleMode.NORMAL)
              .backgroundColor(this.palette.surfaceElevated)
              .fontColor(this.palette.ink)
              .borderRadius(18)
              .onClick(() => {
                this.cancelOpenCodeSignIn();
              })
            Button(herL('Try Another Way'))
              .layoutWeight(1)
              .height(36)
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .buttonStyle(ButtonStyleMode.EMPHASIZED)
              .backgroundColor(this.palette.brandAccent)
              .fontColor($r('app.color.fixed_light_content'))
              .borderRadius(18)
              .onClick(() => {
                this.chooseAnotherWay();
              })
          }
          .width('100%')
        }
        .width('100%')
        .padding(14)
        .backgroundColor(this.palette.surface)
        .borderRadius(18)
        .border({ width: 0.5, color: this.palette.border })
      } else if (this.mode === 'plans') {
        this.renderOnboardingOwnerBubble(herL('Connect a Token Plan'))
        this.renderOnboardingHerBubble(herL('Which plan?'), true)

        Column({ space: 8 }) {
          Column() {
            ForEach(
              this.currentPlanSpecs(),
              (spec: OnboardingProviderSpec, idx: number) => {
                this.renderChoiceRow(
                  herL(spec.titleKey),
                  herL(spec.noteKey),
                  spec.id === this.selectedProviderId,
                  idx < this.currentPlanSpecs().length - 1,
                  () => {
                    this.pickPlanOrProvider(spec);
                  }
                )
              },
              (spec: OnboardingProviderSpec) =>
                `plan-${spec.id}-${spec.id === this.selectedProviderId ? 'sel' : ''}`
            )
          }
          .width('100%')
          .backgroundColor(this.palette.surface)
          .borderRadius(18)
          .border({ width: 0.5, color: this.palette.border })

          Text(herL('Try Another Way'))
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.brandAccent)
            .padding({ left: 4, top: 4, bottom: 4 })
            .onClick(() => {
              this.chooseAnotherWay();
            })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      } else if (this.mode === 'providers') {
        this.renderOnboardingOwnerBubble(herL('Enter an API Key'))
        this.renderOnboardingHerBubble(herL('Which provider?'), true)

        Column({ space: 8 }) {
          Column() {
            ForEach(
              this.currentKeySpecs(),
              (spec: OnboardingProviderSpec, idx: number) => {
                this.renderChoiceRow(
                  herL(spec.titleKey),
                  herL(spec.noteKey),
                  spec.id === this.selectedProviderId,
                  idx < this.currentKeySpecs().length - 1,
                  () => {
                    this.pickPlanOrProvider(spec);
                  }
                )
              },
              (spec: OnboardingProviderSpec) =>
                `prov-${spec.id}-${spec.id === this.selectedProviderId ? 'sel' : ''}`
            )
          }
          .width('100%')
          .backgroundColor(this.palette.surface)
          .borderRadius(18)
          .border({ width: 0.5, color: this.palette.border })

          Text(herL('Try Another Way'))
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.brandAccent)
            .padding({ left: 4, top: 4, bottom: 4 })
            .onClick(() => {
              this.chooseAnotherWay();
            })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      } else if (this.mode === 'key') {
        this.renderOnboardingOwnerBubble(
          this.selectedIsPlan ? herL('Connect a Token Plan') : herL('Enter an API Key')
        )
        this.renderOnboardingHerBubble(
          this.selectedIsPlan ? herL('Which plan?') : herL('Which provider?'),
          false
        )
        this.renderOnboardingOwnerBubble(this.selectedProviderTitle)
        this.renderOnboardingHerBubble(
          herL(
            'Paste your %@ API key below. It’s kept only in %@’s credential store: it won’t show in our conversation, and it’s never sent to the model.',
            this.selectedProviderTitle,
            this.machineName
          ),
          true
        )

        Column({ space: 10 }) {
          Row({ space: 8 }) {
            TextInput({
              text: this.keyInput,
              placeholder: L('API Key'),
            })
              .type(InputType.Password)
              .showPasswordIcon(false)
              .layoutWeight(1)
              .height(40)
              .fontSize(14)
              .fontColor(this.palette.ink)
              .placeholderColor(this.palette.inkTertiary)
              .backgroundColor(this.palette.surfaceElevated)
              .borderRadius(12)
              .enabled(!this.busy)
              .onChange((v: string) => {
                this.keyInput = v;
              })
              .onSubmit(() => {
                this.submitApiKey();
              })

            Button(this.busy ? herL('Checking…') : L('Save'))
              .height(40)
              .fontSize(13.5)
              .fontWeight(FontWeight.Medium)
              .enabled(!this.busy && this.keyInput.trim().length > 0)
              .opacity(!this.busy && this.keyInput.trim().length > 0 ? 1.0 : this.palette.disabledOpacity)
              .buttonStyle(ButtonStyleMode.EMPHASIZED)
              .backgroundColor(this.palette.brandAccent)
              .fontColor($r('app.color.fixed_light_content'))
              .borderRadius(12)
              .onClick(() => {
                this.submitApiKey();
              })
          }
          .width('100%')

          if (this.resolvedKeyUrl().length > 0) {
            Row({ space: 4 }) {
              Text(L('Get a key from %@', this.selectedProviderTitle))
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.brandAccent)
              HermeshSymbol({
                name: 'arrow.up.right',
                sizeVp: 13,
                color: this.palette.brandAccent,
                strokeWidth: 2.0,
              })
            }
            .padding({ top: 2, bottom: 2 })
            .onClick(() => {
              const url = this.resolvedKeyUrl();
              if (url.length > 0) {
                AppStore.instance.openExternalUrl(url);
              }
            })
          }

          Text(herL('Try Another Way'))
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.brandAccent)
            .padding({ top: 2, bottom: 2 })
            .onClick(() => {
              this.chooseAnotherWay();
            })
        }
        .width('100%')
        .padding(14)
        .backgroundColor(this.palette.surface)
        .borderRadius(18)
        .border({ width: 0.5, color: this.palette.border })
        .alignItems(HorizontalAlign.Start)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  renderChoiceRow(
    title: string,
    subtitle: string,
    isSelected: boolean,
    showDivider: boolean,
    onTap: () => void
  ) {
    Column() {
      Row({ space: 10 }) {
        Column({ space: 2 }) {
          Text(title)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.ink)
          if (subtitle.length > 0) {
            Text(subtitle)
              .fontSize(12.5)
              .fontColor(this.palette.inkSecondary)
          }
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        HermeshSymbol({
          name: isSelected ? 'checkmark' : 'chevron.right',
          sizeVp: 14,
          color: isSelected ? this.palette.brandAccent : this.palette.inkTertiary,
          strokeWidth: isSelected ? 2.1 : 1.75,
        })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .onClick(() => {
        onTap();
      })

      if (showDivider) {
        Divider()
          .color(this.palette.borderSubtle)
          .strokeWidth(0.5)
          .margin({ left: 16 })
      }
    }
    .width('100%')
  }
}

// Preserves Her's scrolled-up reading position across pushed subpage returns (matching iOS NavigationStack).
interface HerScrollAnchor {
  followEnd: boolean;
  yOffset: number;
  firstKey: string;
}

const HER_READ_END_TEN_THOUSANDTHS: number = 9800;
const herScrollAnchors: Map<string, HerScrollAnchor> = new Map();

// HerConversation.swift and ShimmerMaskView: the dots stay still while the alpha mask sweeps.
@Component
struct HerShimmerMask {
  @State sweepProgress: number = 0;
  @State widthVp: number = 0;

  private beam(): number {
    return Math.min(0.60, Math.max(0.32, 96 / this.widthVp));
  }

  build() {
    Stack() {
      if (this.widthVp > 0) {
        Row()
          .width(3 * this.widthVp)
          .height('100%')
          .linearGradient({ direction: GradientDirection.Right, colors: [
            ['#A8000000', 0.5 - this.beam() / 6], ['#CC000000', 0.5 - 0.26 * this.beam() / 3],
            ['#FF000000', 0.5],
            ['#CC000000', 0.5 + 0.26 * this.beam() / 3], ['#A8000000', 0.5 + this.beam() / 6],
          ] })
          .translate({ x: (this.sweepProgress * 2 - 1) * (0.56 + this.beam() / 2) * this.widthVp })
          .onAppear(() => {
            this.getUIContext().keyframeAnimateTo({ iterations: -1 }, [
              { duration: 1900, curve: curves.cubicBezierCurve(0.42, 0, 0.24, 1), event: () => { this.sweepProgress = 1; } },
              { duration: 600, event: () => { this.sweepProgress = 1; } },
            ]);
          })
      }
    }
    .width('100%')
    .height('100%')
    .clip(true)
    .onSizeChange((_old: SizeOptions, size: SizeOptions) => { this.widthVp = Number(size.width); })
    .blendMode(BlendMode.DST_IN, BlendApplyType.OFFSCREEN)
  }
}

interface HerListEntry {
  item: HerConversationRowDto;
  index: number;
  version: number;
}

interface HerCardQuota {
  key: string;
  item: AgentQuotaDto;
}

// Keep the virtual list independent of ArkUI tracking changes inside a nested DTO array.
class HerConversationSource implements IDataSource {
  private entries: HerListEntry[] = [];
  private listeners: Set<DataChangeListener> = new Set<DataChangeListener>();

  totalCount(): number {
    return this.entries.length;
  }

  getData(index: number): HerListEntry {
    return this.entries[index];
  }

  registerDataChangeListener(listener: DataChangeListener): void {
    this.listeners.add(listener);
  }

  unregisterDataChangeListener(listener: DataChangeListener): void {
    this.listeners.delete(listener);
  }

  private latestSessionByAgent: Map<string, number> = new Map<string, number>();

  latestQuota(items: AgentQuotaDto[]): HerCardQuota | null {
    let latest = -1;
    let match: AgentQuotaDto | null = null;
    for (const item of items) {
      const index = this.latestSessionByAgent.get(item.agent.trim().toLowerCase());
      if (index !== undefined && index > latest) {
        latest = index;
        match = item;
      }
    }
    if (match === null) return null;
    return { key: this.entries[latest].item.key, item: match };
  }

  sync(rows: HerConversationRowDto[]): void {
    // Index delegated cards during the existing list diff, never rescan history on quota updates.
    this.latestSessionByAgent.clear();
    const changed: number[] = [];
    let reload = rows.length !== this.entries.length;
    const next: HerListEntry[] = [];
    for (let i = 0; i < rows.length; i++) {
      const old = this.entries[i];
      const item = rows[i];
      if (item.kind === 'session' && item.delegatedSession !== null) {
        const agent = item.delegatedSession.agent.trim().toLowerCase();
        if (agent.length > 0) this.latestSessionByAgent.set(agent, i);
      }
      if (!old || old.item.key !== item.key) {
        reload = true;
        next.push({ item, index: i, version: 0 });
      } else if (old.item !== item && JSON.stringify(old.item) !== JSON.stringify(item)) {
        changed.push(i);
        next.push({ item, index: i, version: old.version + 1 });
      } else {
        next.push(old);
      }
    }
    this.entries = next;
    this.listeners.forEach((listener: DataChangeListener) => {
      if (reload) listener.onDataReloaded();
      else changed.forEach((index: number) => listener.onDataChange(index));
    });
  }
}

// --- Main Exported `HerPane` Component ---

@Component
export struct HerPane {
  @Prop @Watch('onConversationPropChanged') sessionId: string = '';
  @Prop machineId: string = '';
  @Prop showBackButton: boolean = false;
  @Prop @Watch('onWorldPropChanged') world: WorldSnapshotDto = createEmptyWorldSnapshot();
  @State @Watch('onHerStateChanged') herState: HerMainStateDto = AppStore.instance.herState;
  @Prop @Watch('onBackgroundEpochChanged') backgroundEpoch: number = 0;
  @Prop wideLayout: boolean = false;
  @Prop palette: HermeshPalette = LIGHT_PALETTE;

  @State turningOnMachineId: string = '';
  @State taskListOpen: boolean = false;
  @State renameModalOpen: boolean = false;
  @State renameDraftTitle: string = '';
  @State archiveModalOpen: boolean = false;
  @State archiveCheck: ArchiveCheckResultDto | null = null;
  @State archiveBusy: boolean = false;
  @State deleteConfirmOpen: boolean = false;
  @State envPickerOpen: boolean = false;
  @State addEnvSheetOpen: boolean = false;
  @State connectorsSheetOpen: boolean = false;
  @State connectorsLoading: boolean = false;
  @State quickConnectors: Array<HerConnectorItemDto> = [];
  @State aiConsentDialogOpen: boolean = false;
  @State pendingConsentPayload: PendingSendPayload | null = null;
  @State consentProviderLabel: string = '';
  @State consentModelLabel: string = '';

  @State composerText: string = '';
  @State suppressNextPasteCheck: boolean = false;
  @State stagedQuotes: Array<HerReplyQuoteDto> = [];
  @State stagedPhotos: Array<StagedComposerPhoto> = [];
  @State stagedFiles: Array<StagedComposerFile> = [];
  @State markSheetQuote: HerReplyQuoteDto | null = null;
  @State markNoteDraft: string = '';
  @State editingStagedQuoteIndex: number = -1;

  @State approvalScope: string = 'once';
  @State approvalSubmitting: boolean = false;

  @State capsuleJumpCursor: number = 0;
  @State capsuleJumpBanner: string = '';
  @State capsuleJumpTask: HerDelegatedTaskRowDto | null = null;
  @State highlightedRowKey: string = '';
  @State activeActionRowKey: string = '';
  @State readingPlaces: Record<string, number> = {};
  @State inlineGalleryOpen: boolean = false;
  @State inlineGalleryItems: Array<LightboxItem> = [];
  @State inlineGalleryStart: number = 0;

  private readonly previewScroll: Scroller = new Scroller();
  private previewHeight: number = 0;
  private previewViewport: number = 0;
  private previewPlace: number = 0;
  private previewMoved: boolean = false;
  private previewGeneration: number = 0;
  private previewBot: string = '';
  private previewMachine: string = '';
  @State readingFile: HerAttachmentFileDto | null = null;
  @State previewToolbarHidden: boolean = false;
  @State previewPlacePercent: number = 0;
  @State fullMessage: string = '';
  @State fullMessageRow: HerConversationRowDto | null = null;
  @State expandedMessages: string[] = [];
  @State channelBackgroundOpen: string[] = [];
  @State private agentIndex: number = 0;
  @State private listingAgents: boolean = false;
  private rotationTimer: number = -1;
  @State private slowStart: boolean = false;
  private startTimer: number = -1;
  @State nowEpochSec: number = Math.floor(Date.now() / 1000);
  @State answeringDelegatedKey: string = '';
  @State quickAnsweringKey: string = '';
  @State previewSheetOpen: boolean = false;
  @State previewTitle: string = '';
  @State previewMarkdown: string = '';
  @State previewCodeText: string = '';
  @State previewImageBase64: string = '';
  @State previewImageMime: string = 'image/png';
  @State previewLocalBytes: Uint8Array | null = null;
  @State offlineQueuedPrompt: string = '';
  @State followEnd: boolean = true;
  @State farFromEnd: boolean = false;
  private initialChatYOffset: number = 0;
  private offlineQueuedLoadedSid: string = '';

  private chatScroller: Scroller = new Scroller();
  @State private quotaItems: AgentQuotaDto[] = [];
  @State private cardQuota: HerCardQuota | null = null;
  private quotaUnsub: (() => void) | null = null;
  private chatSource: HerConversationSource = new HerConversationSource();
  private boundEngine: HermeshEngine | null = null;
  private herUnsub: (() => void) | null = null;
  private storeUnsub: (() => void) | null = null;
  private lastCapsuleTapMs: number = 0;
  private lastCapsuleSessionId: string = '';
  private capsuleJumpBannerTimer: number = -1;
  private activeDraftKey: string = 'her-main';
  private lastSavedDraftText: string = '';
  private firstChatIndex: number = 0;
  private chatViewportHeight: number = 0;
  private firstChatKey: string = '';
  private lastRowScrollSig: string = '';
  private scrollAwayVp: number = 0;
  private scrollScheduled: boolean = false;
  private delegatedClockTimer: number = -1;
  private revealTimer: number = -1;
  private revealRetryCount: number = 0;
  private readingPlacesAttemptStamp: string = '';
  private readingPlacesLoading: boolean = false;

  @State private heldLeft: boolean = GripHoldManager.instance.isHeldLeft();
  @State private topInsetVp: number = AppStore.instance.topInsetVp;
  @State private bottomInsetVp: number = AppStore.instance.workspaceBottomVp;
  @State private keyboardHeightVp: number = AppStore.instance.keyboardHeightVp;
  private alive: boolean = false;
  private gripUnsub: (() => void) | null = null;

  aboutToAppear(): void {
    this.previousHer = this.herState;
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
    try {
      this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
    } catch {
      // Best-effort keyboard avoid mode update
    }
    this.activeDraftKey = this.draftKey();
    this.delegatedClockTimer = setInterval(() => {
      if (!this.alive) return;
      let shouldTick = this.taskListOpen;
      for (let i = 0; i < this.herState.rows.length; i++) {
        const r = this.herState.rows[i];
        if (r.kind === 'session' && r.delegatedSession !== null && r.delegatedSession.status === 'running') {
          shouldTick = true;
          break;
        }
      }
      if (!shouldTick) {
        for (let i = 0; i < this.herState.capsuleTasks.length; i++) {
          if (this.herState.capsuleTasks[i].status === 'running') {
            shouldTick = true;
            break;
          }
        }
      }
      if (shouldTick) {
        this.nowEpochSec = Math.floor(Date.now() / 1000);
      }
    }, 1000);
    const savedAnchor = herScrollAnchors.get(this.activeDraftKey);
    if (savedAnchor !== undefined && !savedAnchor.followEnd && savedAnchor.firstKey.length > 0) {
      this.followEnd = false;
      this.initialChatYOffset = savedAnchor.yOffset;
      this.firstChatKey = savedAnchor.firstKey;
    } else {
      this.followEnd = true;
      this.initialChatYOffset = 0;
      herScrollAnchors.delete(this.activeDraftKey);
    }
    this.bindHerEngine();
    this.restoreStoredHerDraft(true);
    this.refreshReadingPlaces(false);
    this.quotaUnsub = AppStore.instance.agentLimits.subscribe((items: AgentQuotaDto[]) => {
      this.quotaItems = items;
      this.cardQuota = this.chatSource.latestQuota(items);
    });
    this.topInsetVp = AppStore.instance.topInsetVp;
    this.bottomInsetVp = AppStore.instance.workspaceBottomVp;
    this.keyboardHeightVp = AppStore.instance.keyboardHeightVp;
    this.storeUnsub = AppStore.instance.subscribe(() => {
      this.topInsetVp = AppStore.instance.topInsetVp;
      this.bottomInsetVp = AppStore.instance.workspaceBottomVp;
      this.keyboardHeightVp = AppStore.instance.keyboardHeightVp;
      this.bindHerEngine();
      this.restoreStoredHerDraft(false);
      this.consumePendingReveal();
    });
    setTimeout(() => {
      if (this.alive) this.consumePendingReveal();
    }, 350);
  }

  aboutToDisappear(): void {
    this.alive = false;
    if (this.quotaUnsub !== null) {
      this.quotaUnsub();
      this.quotaUnsub = null;
    }
    if (this.gripUnsub !== null) {
      this.gripUnsub();
      this.gripUnsub = null;
    }
    this.savePreviewReadingPlace();
    if (AppStore.instance.routeStack.length > 0) {
      herScrollAnchors.set(this.activeDraftKey, {
        followEnd: this.followEnd,
        yOffset: this.currentChatYOffset(),
        firstKey: this.firstChatKey,
      });
    } else {
      herScrollAnchors.delete(this.activeDraftKey);
    }
    this.persistCurrentHerDraft(this.activeDraftKey);
    if (this.revealTimer >= 0) {
      clearTimeout(this.revealTimer);
      this.revealTimer = -1;
    }
    if (this.delegatedClockTimer >= 0) {
      clearInterval(this.delegatedClockTimer);
      this.delegatedClockTimer = -1;
    }
    if (this.capsuleJumpBannerTimer >= 0) {
      clearTimeout(this.capsuleJumpBannerTimer);
      this.capsuleJumpBannerTimer = -1;
    }
    this.herUnsub?.();
    this.herUnsub = null;
    this.boundEngine = null;
    if (this.storeUnsub !== null) {
      this.storeUnsub();
      this.storeUnsub = null;
    }
  }

  private draftKey(): string {
    return this.sessionId.length > 0 ? `her-conv:${this.sessionId}` : 'her-main';
  }

  private boundSessionCard(): SessionCardDto | null {
    if (this.sessionId.length === 0) return null;
    for (let i: number = 0; i < this.world.sessions.length; i++) {
      if (this.world.sessions[i].sessionId === this.sessionId) {
        return this.world.sessions[i];
      }
    }
    return null;
  }

  // Cached world data can mount the pane before the live engine exists.
  private bindHerEngine(): void {
    const engine = AppStore.instance.getEngine();
    if (engine === this.boundEngine) return;
    this.herUnsub?.();
    this.herUnsub = null;
    this.boundEngine = engine;
    if (engine === null) return;
    this.syncBoundConversation();
    // subscribe delivers the current snapshot immediately, then every send and session/event.
    this.herUnsub = engine.her.subscribe((state: HerMainStateDto) => {
      this.herState = state;
      this.chatSource.sync(state.rows);
      const nextQuota = this.chatSource.latestQuota(this.quotaItems);
      if (nextQuota?.key !== this.cardQuota?.key || nextQuota?.item.agent !== this.cardQuota?.item.agent) {
        this.cardQuota = nextQuota;
      }
    });
  }

  private syncBoundConversation(): void {
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    if (this.sessionId.length === 0) {
      eng.her.setConversation('', false, '');
      return;
    }
    const card = this.boundSessionCard();
    const mid = card !== null && card.machineId.length > 0 ? card.machineId : this.machineId;
    const ref = card !== null ? card.providerSessionRef : '';
    eng.her.openConversation(mid, ref, ref.length === 0, this.sessionId);
    if (card !== null && card.offlineQueued && ref.length === 0 && this.offlineQueuedLoadedSid !== this.sessionId) {
      const targetSid = this.sessionId;
      this.offlineQueuedLoadedSid = targetSid;
      this.offlineQueuedPrompt = card.title;
      eng.cachedHerPrompt(mid, targetSid).then((prompt: string) => {
        if (this.offlineQueuedLoadedSid === targetSid && prompt.length > 0) {
          this.offlineQueuedPrompt = prompt;
        }
      }).catch(() => {});
    } else if (card === null || !card.offlineQueued || ref.length > 0) {
      if (this.offlineQueuedPrompt.length > 0) {
        this.offlineQueuedPrompt = '';
      }
      this.offlineQueuedLoadedSid = '';
    }
  }

  private onConversationPropChanged(): void {
    this.persistCurrentHerDraft(this.activeDraftKey);
    this.activeDraftKey = this.draftKey();
    this.taskListOpen = false;
    this.renameModalOpen = false;
    this.archiveModalOpen = false;
    this.archiveCheck = null;
    this.deleteConfirmOpen = false;
    this.composerText = '';
    this.stagedQuotes = [];
    this.stagedPhotos = [];
    this.stagedFiles = [];
    this.followEnd = true;
    this.resetScrollAway();
    this.initialChatYOffset = 0;
    herScrollAnchors.delete(this.activeDraftKey);
    this.fullMessage = '';
    this.fullMessageRow = null;
    this.expandedMessages = [];
    this.previewGeneration++;
    this.previewSheetOpen = false;
    this.previewToolbarHidden = false;
    this.previewPlacePercent = 0;
    this.readingFile = null;
    this.lastRowScrollSig = '';
    this.firstChatKey = '';
    this.syncBoundConversation();
    this.restoreStoredHerDraft(true);
    this.alignChatToEnd();
    this.scheduleScrollToEnd();
  }

  private onBackgroundEpochChanged(): void {
    if (this.previewSheetOpen) {
      this.savePreviewReadingPlace();
    }
    if (!this.followEnd) {
      herScrollAnchors.set(this.activeDraftKey, {
        followEnd: false,
        yOffset: this.currentChatYOffset(),
        firstKey: this.firstChatKey,
      });
    }
  }

  private onWorldPropChanged(): void {
    if (this.sessionId.length > 0) {
      this.syncBoundConversation();
    }
  }

  @Builder
  agentList() {
    Scroll() {
      Column() {
        Text(herL('%lld sub-agents at work', this.herState.busyAgentIds.length))
          .fontSize(12).padding(10).fontColor(this.palette.inkSecondary)
        ForEach(this.herState.busyAgentIds, (id: string, index: number) => {
          Text(this.herState.busyAgentNames[index] ?? id).padding(12).fontColor(this.palette.ink)
            .onClick(() => {
              this.listingAgents = false;
              AppStore.instance.pushRoute(createRouteEntry('ProgressAgent', id));
            })
        }, (id: string, index: number) => `${id}-${this.herState.busyAgentNames[index]}`)
        Divider()
        Text(herL('See All in Progress')).padding(12).fontColor(this.palette.accentText)
          .onClick(() => {
            this.listingAgents = false;
            AppStore.instance.pushRoute(createRouteEntry('Progress'));
          })
      }
    }.constraintSize({ maxHeight: 300, maxWidth: 280 })
  }

  private previousHer: HerMainStateDto | null = null;

  private playConversationFeedback(now: HerMainStateDto): void {
    const was = this.previousHer;
    this.previousHer = now;
    if (AppStore.instance.isBackgrounded || !was || was.machineId !== now.machineId || was.conversationId !== now.conversationId) return;
    if (now.pendingApproval && now.pendingApproval.callId !== was.pendingApproval?.callId) {
      triggerHaptic('asks');
      return;
    }
    const last = now.rows[now.rows.length - 1];
    const previous = was.rows[was.rows.length - 1];
    if (!last || !previous) return;
    if (last.deliveryError && !previous.deliveryError) {
      triggerHaptic('error');
      return;
    }
    if (last.key === previous.key) return;
    if (last.kind === 'failure') triggerHaptic('error');
    else if (last.kind === 'card' || (last.kind === 'question' && last.questionOpen)) triggerHaptic('asks');
    else if (now.rows[now.rows.length - 2]?.kind === 'user' &&
      ['bot', 'attachment', 'question', 'session', 'work'].includes(last.kind)) {
      triggerHaptic('reply');
    }
  }

  private onHerStateChanged(): void {
    if (this.previousHer?.pendingApproval?.callId !== this.herState.pendingApproval?.callId ||
      this.previousHer?.conversationId !== this.herState.conversationId ||
      this.previousHer?.machineId !== this.herState.machineId || this.previousHer?.botId !== this.herState.botId) {
      this.approvalScope = 'once';
    }
    const oldRows = this.previousHer?.rows;
    const newRows = this.herState.rows;
    if (!this.followEnd && oldRows?.length && newRows.length > oldRows.length &&
      oldRows[0].key !== newRows[0].key && this.firstChatKey.length > 0) {
      this.restoreChatAnchor(this.firstChatKey, this.currentChatYOffset());
    }
    this.playConversationFeedback(this.herState);
    if (this.herState.busyAgentIds.length < 2) this.listingAgents = false;
    this.refreshReadingPlaces(false);
    this.consumePendingReveal();
    const eng = AppStore.instance.getEngine();
    if (eng !== null) {
      const returned = eng.her.consumeReturnedInput();
      if (returned !== null) {
        if (returned.quotes.length > 0 && this.stagedQuotes.length === 0) {
          this.stagedQuotes = returned.quotes.slice();
        }
        if (returned.texts.length > 0) {
          const mergedParts = returned.texts.concat(this.composerText.length > 0 ? [this.composerText] : []);
          this.composerText = mergedParts.filter((s: string) => s.length > 0).join('\n\n');
        }
        this.persistCurrentHerDraft(this.activeDraftKey);
      }
    }
    const rows = this.herState.rows;
    const last = rows.length > 0 ? rows[rows.length - 1] : null;
    const sig = `${rows.length}|${last !== null ? last.key : ''}|${last !== null ? last.text.length : 0}|${this.herState.busyText}`;
    if (sig !== this.lastRowScrollSig) {
      this.lastRowScrollSig = sig;
      if (this.followEnd) {
        this.scheduleScrollToEnd();
      }
    }
  }

  private async refreshReadingPlaces(force: boolean): Promise<void> {
    if (AppStore.instance.isDemo) return;
    const eng = AppStore.instance.getEngine();
    const bot = this.herState.botId;
    if (eng === null || bot.length === 0) return;
    const stamp = `${bot}:${this.herState.botReadingLatest}`;
    if (!force && stamp === this.readingPlacesAttemptStamp) return;
    if (this.readingPlacesLoading) return;
    this.readingPlacesLoading = true;
    this.readingPlacesAttemptStamp = stamp;
    try {
      const places = await eng.her.loadReadingPlaces(bot);
      if (this.alive && this.herState.botId === bot) {
        this.readingPlaces = places;
      }
    } catch {
      // Reading places are optional; file rows fall back to their size.
    } finally {
      this.readingPlacesLoading = false;
    }
  }

  private fileReadingPercent(file: HerAttachmentFileDto): number {
    const key = herReadingKey(file.path, file.sha256);
    const at = this.readingPlaces[key];
    return at === undefined ? 0 : herReadPercent(at);
  }

  private updateReadingPlaceLocal(file: HerAttachmentFileDto, at: number): void {
    const key = herReadingKey(file.path, file.sha256);
    const next: Record<string, number> = {};
    const keys = Object.keys(this.readingPlaces);
    for (let i = 0; i < keys.length; i++) {
      next[keys[i]] = this.readingPlaces[keys[i]];
    }
    next[key] = at;
    this.readingPlaces = next;
  }

  private revealTargetKey(): string {
    const runId = AppStore.instance.herRevealRunId;
    const messageKey = AppStore.instance.herRevealMessageKey;
    if (runId.length > 0) {
      for (let i = 0; i < this.herState.rows.length; i++) {
        const r = this.herState.rows[i];
        if (r.routineSource !== null && r.routineSource.runId === runId) return r.key;
      }
      return '';
    }
    if (messageKey.length > 0) {
      for (let i = 0; i < this.herState.rows.length; i++) {
        if (this.herState.rows[i].key === messageKey) return messageKey;
      }
      return '';
    }
    return '';
  }

  private consumePendingReveal(): void {
    if (!this.alive) return;
    const runId = AppStore.instance.herRevealRunId;
    const messageKey = AppStore.instance.herRevealMessageKey;
    if (runId.length === 0 && messageKey.length === 0) {
      this.revealRetryCount = 0;
      return;
    }
    const target = this.revealTargetKey();
    if (target.length === 0) {
      if (this.herState.hasMoreHistory && !this.herState.loadingHistory && this.revealRetryCount < 10) {
        this.revealRetryCount += 1;
        const eng = AppStore.instance.getEngine();
        if (eng !== null) eng.her.loadEarlierHistory().catch(() => {});
        if (this.revealTimer >= 0) clearTimeout(this.revealTimer);
        this.revealTimer = setTimeout(() => {
          this.revealTimer = -1;
          this.consumePendingReveal();
        }, 400);
        return;
      }
      this.revealRetryCount = 0;
      AppStore.instance.consumeHerReveal();
      if (messageKey.length > 0) {
        AppStore.instance.showToast(L('The message this replies to isn’t here anymore'));
      }
      return;
    }
    this.revealRetryCount = 0;
    AppStore.instance.consumeHerReveal();
    this.followEnd = false;
    setTimeout(() => {
      if (this.alive) this.scrollToRowKey(target);
    }, 320);
  }

  private retryFailedHerRow(rowKey: string): void {
    this.startSendWithConsent({
      text: '',
      options: {},
      fromComposer: false,
      retryId: rowKey,
      quickQuestion: false,
    });
  }

  private editFailedHerRow(rowKey: string): void {
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    const edit = eng.her.editSending(rowKey);
    if (edit === null) return;
    this.composerText = edit.text;
    const opts = edit.options;
    const quotes = opts.quotes ?? [];
    this.stagedQuotes = quotes.slice();
    const files: Array<StagedComposerFile> = [];
    const paths = opts.localPaths ?? [];
    for (let i = 0; i < paths.length; i++) {
      const p = paths[i];
      const slash = p.lastIndexOf('/');
      files.push({
        id: `fi-edit-${Date.now()}-${i}`,
        name: slash >= 0 ? p.slice(slash + 1) : p,
        localPath: p,
        isPasted: false,
        pastedLength: 0,
      });
    }
    this.stagedFiles = files;
    const photos: Array<StagedComposerPhoto> = [];
    const helper = new util.Base64Helper();
    const pics = opts.pictures ?? [];
    for (let i = 0; i < pics.length; i++) {
      const pic = pics[i];
      photos.push({
        id: `ph-edit-${Date.now()}-${i}`,
        name: pic.name,
        base64Data: helper.encodeToStringSync(pic.data),
        bytes: pic.data,
      });
    }
    this.stagedPhotos = photos;
    this.followEnd = true;
  }

  private currentChatYOffset(): number {
    try {
      return this.chatScroller.getItemRect(this.firstChatIndex).y;
    } catch {
      return 0;
    }
  }

  private restoreChatAnchor(key: string, y: number): void {
    setTimeout(() => {
      if (!this.alive || this.followEnd) return;
      const index = this.herState.rows.findIndex((row: HerConversationRowDto) => row.key === key);
      if (index >= 0) {
        try {
          this.chatScroller.scrollToIndex(index + 1, false, ScrollAlign.START, { extraOffset: LengthMetrics.vp(-y) });
        } catch {
          // The list may have detached while restoring history.
        }
      }
    }, 0);
  }

  private alignChatToEnd(): void {
    if (!this.followEnd || this.chatViewportHeight <= 0) return;
    try {
      this.chatScroller.scrollToIndex(this.herState.rows.length + 1, false, ScrollAlign.END);
    } catch {
      // Scroller not yet attached
    }
  }

  private scheduleScrollToEnd(): void {
    if (this.scrollScheduled) return;
    this.scrollScheduled = true;
    // Wait for LazyForEach to lay out the new footer index before attempting to reveal it.
    const callback: FrameCallback = {
      onFrame: () => {},
      onIdle: () => {
        this.scrollScheduled = false;
        if (this.alive) this.alignChatToEnd();
      },
    };
    this.getUIContext().postFrameCallback(callback);
  }

  private resetScrollAway(): void {
    this.scrollAwayVp = 0;
    this.farFromEnd = false;
  }

  private persistCurrentHerDraft(targetKey: string = this.activeDraftKey): void {
    const quotes: Array<MessageQuoteDto> = [];
    for (let i = 0; i < this.stagedQuotes.length; i++) {
      const q = this.stagedQuotes[i];
      quotes.push({
        itemId: q.ref,
        own: q.own,
        text: q.text,
        partial: q.partial,
        note: q.note,
        mark: q.mark,
      });
    }
    this.lastSavedDraftText = this.composerText;
    AppStore.instance.saveComposerDraft(targetKey, {
      text: this.composerText,
      planMode: false,
      quotes: quotes,
      attachments: [],
    });
  }

  private openContinueOnBoundSession(): void {
    const card = this.boundSessionCard();
    if (card === null) return;
    const s = createSheetEntry('MigrateSession', card.sessionId, '');
    s.sessionId = card.sessionId;
    s.extra = '';
    AppStore.instance.openSheet(s);
  }

  private boundIsChannelPlace(): boolean {
    const card = this.boundSessionCard();
    return card !== null && card.isChannelPlace;
  }

  private async togglePinSession(): Promise<void> {
    const card = this.boundSessionCard();
    if (card === null) return;
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    try {
      await eng.setSessionPinned(card.machineId, card.sessionId, !card.pinned);
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    }
  }

  private async submitRenameSession(): Promise<void> {
    const card = this.boundSessionCard();
    const nextTitle = this.renameDraftTitle.trim();
    this.renameModalOpen = false;
    if (card === null || nextTitle.length === 0 || nextTitle === card.title) return;
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    try {
      await eng.updateSessionConfig(card.machineId, card.sessionId, nextTitle);
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    }
  }

  private async toggleArchiveSession(): Promise<void> {
    const card = this.boundSessionCard();
    if (card === null || this.archiveBusy) return;
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    const mid = card.machineId;
    const sid = card.sessionId;
    const title = card.title;
    if (card.status === 'archived') {
      this.archiveBusy = true;
      try {
        await eng.archiveSessionTree(mid, sid, false);
        AppStore.instance.showToast(archiveToastText(title, false, 0, false), () => {
          const e = AppStore.instance.getEngine();
          if (e !== null) {
            e.archiveSessionTree(mid, sid, true, 6, []).catch(() => {});
          }
        });
      } catch (err) {
        AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
      } finally {
        this.archiveBusy = false;
      }
      return;
    }
    this.archiveBusy = true;
    try {
      const chk = await eng.checkSessionArchive(mid, sid);
      const childCount = chk.childCount;
      if (chk.hasWarning || chk.uncommittedFiles > 0 || chk.localFiles.length > 0 || childCount > 0) {
        this.archiveCheck = chk;
        this.archiveModalOpen = true;
      } else {
        await this.commitArchiveBoundSession([], childCount, false);
      }
    } catch {
      await this.commitArchiveBoundSession([], 0, false);
    } finally {
      this.archiveBusy = false;
    }
  }

  private async commitArchiveBoundSession(
    deleteFiles: Array<string>,
    childCount: number,
    keeps: boolean
  ): Promise<void> {
    const card = this.boundSessionCard();
    const eng = AppStore.instance.getEngine();
    if (card === null || eng === null) return;
    const mid = card.machineId;
    const sid = card.sessionId;
    const title = card.title;
    try {
      const applied = await eng.archiveSessionTree(mid, sid, true, 6, deleteFiles);
      this.archiveModalOpen = false;
      this.archiveCheck = null;
      const undo = () => {
        const e = AppStore.instance.getEngine();
        if (e !== null) {
          e.archiveSessionTree(mid, sid, false).catch(() => {});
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

  private async confirmDeleteSession(): Promise<void> {
    const card = this.boundSessionCard();
    this.deleteConfirmOpen = false;
    if (card === null) return;
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    try {
      await eng.deleteSession(card.machineId, card.sessionId);
      AppStore.instance.closeSession();
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    }
  }

  private restoreStoredHerDraft(forceRestore: boolean): void {
    const key: string = this.draftKey();
    const saved: ComposerDraftDto = AppStore.instance.getComposerDraft(key);
    if (!forceRestore && saved.text === this.lastSavedDraftText && saved.quotes.length <= this.stagedQuotes.length) {
      return;
    }
    if (saved.text.length > 0 || saved.quotes.length > 0) {
      if (saved.text.length > 0 && saved.text !== this.composerText) {
        this.suppressNextPasteCheck = true;
        this.composerText = saved.text;
        this.lastSavedDraftText = saved.text;
      }
      if (saved.quotes.length > 0 && (forceRestore || saved.quotes.length > this.stagedQuotes.length)) {
        const nextQuotes: Array<HerReplyQuoteDto> = [];
        for (let i = 0; i < saved.quotes.length; i++) {
          const mq: MessageQuoteDto = saved.quotes[i];
          const hq: HerReplyQuoteDto = {
            ref: mq.itemId,
            own: mq.own,
            text: mq.text,
            partial: mq.partial,
            note: mq.note,
            mark: mq.mark,
          };
          nextQuotes.push(hq);
        }
        this.stagedQuotes = nextQuotes;
      }
    }
  }

  private shouldShowMenuButton(): boolean {
    return !AppStore.instance.isSidebarExpanded() && !AppStore.instance.isRailVisible();
  }

  private activeMachineDto(): MachineDto | null {
    for (let i = 0; i < this.world.machines.length; i++) {
      if (this.world.machines[i].machineId === this.herState.machineId) {
        return this.world.machines[i];
      }
    }
    return null;
  }

  private canOpenRemoteDesktop(): boolean {
    const m = this.activeMachineDto();
    if (m === null) return false;
    return !m.local && m.online && m.screenAvailable && !m.screenOff;
  }

  private isHerConvOnline(): boolean {
    if (this.herState.statusPhase === 'offline') return false;
    for (let i = 0; i < this.herState.availableMachines.length; i++) {
      const hm = this.herState.availableMachines[i];
      if (hm.machineId === this.herState.machineId) {
        if (!hm.online) return false;
        break;
      }
    }
    const m = this.activeMachineDto();
    if (m !== null) {
      if (!m.online) return false;
      if (!m.local && !AppStore.instance.isDemo && !this.world.status.relayConnected) return false;
    }
    return true;
  }

  private canManageHerConfiguration(): boolean {
    if (!this.isHerConvOnline()) return false;
    for (let i = 0; i < this.herState.availableMachines.length; i++) {
      const hm = this.herState.availableMachines[i];
      if (hm.machineId === this.herState.machineId) {
        if (!hm.herRunning) return false;
        break;
      }
    }
    const m = this.activeMachineDto();
    if (m !== null && !m.herRunning) return false;
    return true;
  }

  private workingCapsuleAgents(): Array<string> {
    const out: Array<string> = [];
    for (let i = 0; i < this.herState.capsuleTasks.length; i++) {
      const t = this.herState.capsuleTasks[i];
      if (t.status === 'running' && t.agent.length > 0 && !out.includes(t.agent)) {
        out.push(t.agent);
        if (out.length >= 3) return out;
      }
    }
    for (let i = 0; i < this.herState.busyAgentIds.length; i++) {
      const aid = this.herState.busyAgentIds[i];
      if (aid.length > 0 && !out.includes(aid)) {
        out.push(aid);
        if (out.length >= 3) return out;
      }
    }
    return out;
  }

  private openConnectorsQuickSheet(): void {
    this.connectorsSheetOpen = true;
    this.reloadQuickConnectors();
  }

  private async reloadQuickConnectors(): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    this.connectorsLoading = true;
    try {
      const view = await eng.her.loadConnectors();
      this.quickConnectors = view.connected;
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.connectorsLoading = false;
    }
  }

  private async toggleQuickConnector(item: HerConnectorItemDto, isOn: boolean): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || !this.isHerConvOnline() || !item.editable) return;
    const updated: Array<HerConnectorItemDto> = [];
    for (let i = 0; i < this.quickConnectors.length; i++) {
      const cur = this.quickConnectors[i];
      if (cur.name === item.name) {
        const copy: HerConnectorItemDto = {
          name: cur.name,
          title: cur.title,
          curatedId: cur.curatedId,
          editable: cur.editable,
          enabled: isOn,
          disabledBy: cur.disabledBy,
          isCommand: cur.isCommand,
          summary: cur.summary,
          about: cur.about,
          authKind: cur.authKind,
          signedIn: cur.signedIn,
          account: cur.account,
          statusLook: isOn ? cur.statusLook : 'off',
          statusLabel: isOn ? cur.statusLabel : L('Turned off'),
          needsOwnerAction: cur.needsOwnerAction,
          toolsCount: cur.toolsCount,
          errorMessage: cur.errorMessage,
          checkedAt: cur.checkedAt,
          iconDataUri: cur.iconDataUri,
        };
        updated.push(copy);
      } else {
        updated.push(cur);
      }
    }
    this.quickConnectors = updated;
    try {
      await eng.her.setConnectorEnabled(item.name, isOn, item.disabledBy);
      await this.reloadQuickConnectors();
      AppStore.instance.showToast(
        isOn
          ? L('%@ is on: Her can use it from her next step', item.title)
          : L('%@ is off: Her stops using it from her next step', item.title)
      );
    } catch (err) {
      await this.reloadQuickConnectors();
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    }
  }

  private herEnabledMachines(): Array<HerMachineOptionDto> {
    return this.herState.availableMachines.filter((m: HerMachineOptionDto) => m.herEnabled);
  }

  private unreadOtherMachine(): HerMachineOptionDto | null {
    let best: HerMachineOptionDto | null = null;
    for (let i = 0; i < this.herState.availableMachines.length; i++) {
      const m = this.herState.availableMachines[i];
      if (m.herEnabled && m.machineId !== this.herState.machineId && m.unreadCount > 0) {
        if (best === null || m.unreadCount > best.unreadCount) {
          best = m;
        }
      }
    }
    return best;
  }

  private progressDotKind(): string {
    if (this.herState.pendingApproval !== null) return 'orange';
    const eng = AppStore.instance.getEngine();
    if (eng !== null) {
      const posts: Array<HerProgressPostDto> = eng.her.getProgressPosts();
      let hasNow = false;
      for (let i = 0; i < posts.length; i++) {
        if (posts[i].bucket === 'needsYou') return 'orange';
        if (posts[i].bucket === 'now') hasNow = true;
      }
      if (hasNow) return 'blue';
    }
    if (this.herState.busyAgentIds.length > 0) return 'blue';
    return '';
  }

  private continueOnMenuKind(): string {
    const card = this.boundSessionCard();
    if (card === null || card.isChannelPlace) return 'hidden';
    const eng = AppStore.instance.getEngine();
    return eng !== null ? eng.continueOnMenuState(card.sessionId).kind : 'hidden';
  }

  private composerPlaceholder(): string {
    if (this.herState.statusPhase === 'noModel') {
      return herL('I can reply once a model is connected');
    }
    const card = this.boundSessionCard();
    let place: SessionCardDto | null = null;
    if (card !== null) {
      if (card.isChannelPlace) {
        place = card;
      } else if (card.providerSessionRef.length > 0) {
        for (let i = 0; i < this.world.sessions.length; i++) {
          const s = this.world.sessions[i];
          if (s.providerSessionRef === card.providerSessionRef && s.isChannelPlace) {
            place = s;
            break;
          }
        }
      }
    }
    if (place !== null && place.herPlaceName.length > 0) {
      return place.herPlaceKind === 'group'
        ? herL('Message “%@”', place.herPlaceName)
        : herL('Message %@', place.herPlaceName);
    }
    return herL('Message %@', this.herState.botName);
  }

  private hasCapsuleTaskDropdown(): boolean {
    return (
      this.herState.capsuleTasks.length > 0 &&
      (this.herState.capsuleKind === 'waiting' ||
        this.herState.capsuleKind === 'needYou' ||
        this.herState.capsuleKind === 'failed' ||
        this.herState.capsuleKind === 'working')
    );
  }

  private cycleCapsuleTask(): void {
    const tasks = this.herState.capsuleTasks.filter((t: HerDelegatedTaskRowDto) => t.status !== 'done');
    if (tasks.length === 0) return;
    const nowMs = Date.now();
    let idx = 0;
    if (nowMs - this.lastCapsuleTapMs < 5000 && this.lastCapsuleSessionId.length > 0) {
      let prevIdx = -1;
      for (let i = 0; i < tasks.length; i++) {
        if (tasks[i].sessionId === this.lastCapsuleSessionId) {
          prevIdx = i;
          break;
        }
      }
      idx = prevIdx >= 0 ? (prevIdx + 1) % tasks.length : this.capsuleJumpCursor % tasks.length;
    }
    this.capsuleJumpCursor = (idx + 1) % tasks.length;
    const picked = tasks[idx];
    this.lastCapsuleTapMs = nowMs;
    this.lastCapsuleSessionId = picked.sessionId;
    this.capsuleJumpTask = picked;
    this.capsuleJumpBanner = `${idx + 1} / ${tasks.length} · ${picked.title}`;
    this.scrollToSessionRow(picked.sessionId);
    if (this.capsuleJumpBannerTimer >= 0) {
      clearTimeout(this.capsuleJumpBannerTimer);
    }
    this.capsuleJumpBannerTimer = setTimeout(() => {
      this.capsuleJumpBannerTimer = -1;
      this.capsuleJumpBanner = '';
      this.capsuleJumpTask = null;
    }, 2200);
  }

  private taskGroup(t: HerDelegatedTaskRowDto): number {
    return t.status === 'waiting' || t.status === 'failed' ? 0 : t.status === 'running' ? 1 : 2;
  }

  private isTaskUnread(sessionId: string): boolean {
    return this.world.unreadSessionIds.includes(sessionId);
  }

  private scrollToSessionRow(sessionId: string): void {
    let targetIdx = -1;
    let targetKey = '';
    for (let i = 0; i < this.herState.rows.length; i++) {
      const r = this.herState.rows[i];
      if (r.kind === 'session' && r.delegatedSession !== null && r.delegatedSession.sessionId === sessionId) {
        targetIdx = i;
        targetKey = r.key;
        break;
      }
    }
    if (targetIdx < 0) return;
    if (this.herState.rows[targetIdx].kind === 'user' && !this.expandedMessages.includes(targetKey)) {
      this.expandedMessages = this.expandedMessages.concat([targetKey]);
    }
    this.highlightedRowKey = targetKey;
    try {
      this.followEnd = false;
      this.chatScroller.scrollToIndex(targetIdx + 1, true, ScrollAlign.CENTER);
    } catch {
      // Best-effort scroll when scroller layout is pending
    }
    setTimeout(() => {
      if (this.highlightedRowKey === targetKey) {
        this.highlightedRowKey = '';
      }
    }, 1800);
  }

  private async turnOnHer(machineId: string): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.turningOnMachineId.length > 0) return;
    this.turningOnMachineId = machineId;
    try {
      await eng.her.enableHerOnMachine(machineId);
      this.addEnvSheetOpen = false;
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.turningOnMachineId = '';
    }
  }

  private stageQuoteFromRow(refKey: string, own: boolean, fullText: string, snippet: string, mark: boolean): void {
    const clean = snippet.trim().length > 0 ? snippet.trim() : fullText.trim();
    this.activeActionRowKey = '';
    if (clean.length === 0) return;
    const partial = snippet.trim().length > 0 && snippet.trim() !== fullText.trim();
    const q: HerReplyQuoteDto = {
      ref: refKey,
      own: own,
      text: clean.length > 2000 ? `${clean.slice(0, 2000)}…` : clean,
      partial: partial,
      note: '',
      mark: mark,
    };
    if (mark) {
      this.editingStagedQuoteIndex = -1;
      this.markSheetQuote = q;
      this.markNoteDraft = '';
    } else {
      const next = this.stagedQuotes.slice();
      next.push(q);
      this.stagedQuotes = next;
    }
  }

  private commitMarkNote(): void {
    const q = this.markSheetQuote;
    if (q === null) return;
    const annotated: HerReplyQuoteDto = {
      ref: q.ref,
      own: q.own,
      text: q.text,
      partial: q.partial,
      note: this.markNoteDraft.trim(),
      mark: true,
    };
    const next = this.stagedQuotes.slice();
    if (this.editingStagedQuoteIndex >= 0 && this.editingStagedQuoteIndex < next.length) {
      next[this.editingStagedQuoteIndex] = annotated;
    } else {
      next.push(annotated);
    }
    this.stagedQuotes = next;
    this.editingStagedQuoteIndex = -1;
    this.markSheetQuote = null;
    this.markNoteDraft = '';
  }

  private handleComposerTextChange(nextText: string): void {
    const prev = this.composerText;
    if (this.suppressNextPasteCheck) {
      this.suppressNextPasteCheck = false;
      this.composerText = nextText;
      this.persistCurrentHerDraft();
      return;
    }
    const delta = nextText.length - prev.length;
    if (delta > PASTE_ATTACH_THRESHOLD) {
      // Long paste (> 5000 chars): extract pasted segment and attach as `pasted-text.txt`
      let prefixLen = 0;
      const minPrefix = Math.min(prev.length, nextText.length);
      while (prefixLen < minPrefix && prev.charCodeAt(prefixLen) === nextText.charCodeAt(prefixLen)) {
        prefixLen++;
      }
      let suffixLen = 0;
      while (
        suffixLen < prev.length - prefixLen &&
        suffixLen < nextText.length - prefixLen &&
        prev.charCodeAt(prev.length - 1 - suffixLen) === nextText.charCodeAt(nextText.length - 1 - suffixLen)
      ) {
        suffixLen++;
      }
      const pastedChunk = nextText.slice(prefixLen, nextText.length - suffixLen);
      const remaining = prev.slice(0, prefixLen) + prev.slice(prev.length - suffixLen);
      const savedPath = this.savePastedTextFile(pastedChunk);
      if (savedPath.length > 0) {
        const nextFiles = this.stagedFiles.slice();
        const item: StagedComposerFile = {
          id: `paste-${Date.now()}`,
          name: 'pasted-text.txt',
          localPath: savedPath,
          isPasted: true,
          pastedLength: pastedChunk.length,
        };
        nextFiles.push(item);
        this.stagedFiles = nextFiles;
        this.composerText = remaining;
        this.persistCurrentHerDraft();
        return;
      }
    }
    this.composerText = nextText;
    this.persistCurrentHerDraft();
  }

  private savePastedTextFile(content: string): string {
    try {
      const dir = `${AppStore.instance.tempDir}/her-pasted-${Date.now()}`;
      try {
        fileIo.mkdirSync(dir, true);
      } catch {
        // Directory already exists
      }
      const filePath = `${dir}/pasted-text.txt`;
      const enc = new util.TextEncoder();
      writeBinaryFileAtomic(filePath, enc.encodeInto(content));
      return filePath;
    } catch {
      return '';
    }
  }

  private insertPastedFileAsText(fileItem: StagedComposerFile): void {
    const raw = readBinaryFile(fileItem.localPath);
    if (raw === null) return;
    const dec = new util.TextDecoder('utf-8');
    const restored = dec.decodeToString(raw);
    const merged = this.composerText.length > 0 ? `${this.composerText}\n${restored}` : restored;
    this.suppressNextPasteCheck = true;
    this.composerText = merged;
    this.stagedFiles = this.stagedFiles.filter((f: StagedComposerFile) => f.id !== fileItem.id);
  }

  private async pickAndStagePhotos(): Promise<void> {
    const picked: Array<PickedLocalFileDto> = await AppStore.instance.pickPhotosFromLibrary(10);
    if (picked.length === 0) return;
    const helper = new util.Base64Helper();
    const next = this.stagedPhotos.slice();
    for (let i = 0; i < picked.length; i++) {
      const p = picked[i];
      const item: StagedComposerPhoto = {
        id: `ph-${Date.now()}-${i}`,
        name: p.name,
        base64Data: helper.encodeToStringSync(p.bytes),
        bytes: p.bytes,
      };
      next.push(item);
    }
    this.stagedPhotos = next;
  }

  private async pickAndStageFiles(): Promise<void> {
    const picked: Array<PickedLocalFileDto> = await AppStore.instance.pickDocumentsFromSystem(5);
    if (picked.length === 0) return;
    const next = this.stagedFiles.slice();
    for (let i = 0; i < picked.length; i++) {
      const p = picked[i];
      const item: StagedComposerFile = {
        id: `fi-${Date.now()}-${i}`,
        name: p.name,
        localPath: p.localPath,
        isPasted: false,
        pastedLength: 0,
      };
      next.push(item);
    }
    this.stagedFiles = next;
  }

  private canSendComposer(): boolean {
    if (this.herState.statusPhase === 'noModel') return false;
    return (
      this.composerText.trim().length > 0 ||
      this.stagedPhotos.length > 0 ||
      this.stagedFiles.length > 0 ||
      this.stagedQuotes.some((q: HerReplyQuoteDto) => q.mark)
    );
  }

  private buildComposerPayload(): PendingSendPayload {
    const localPaths: Array<string> = [];
    for (let i = 0; i < this.stagedFiles.length; i++) {
      localPaths.push(this.stagedFiles[i].localPath);
    }
    const pictures: Array<HerPictureInputDto> = [];
    for (let i = 0; i < this.stagedPhotos.length; i++) {
      const ph = this.stagedPhotos[i];
      const pic: HerPictureInputDto = {
        name: ph.name,
        data: ph.bytes,
      };
      pictures.push(pic);
    }
    const quotes: Array<HerReplyQuoteDto> = this.stagedQuotes.slice();
    const opts: HerSendMessageOptionsDto = {
      localPaths: localPaths,
      pictures: pictures,
      quotes: quotes,
    };
    return {
      text: this.composerText.trim(),
      options: opts,
      fromComposer: true,
      retryId: '',
      quickQuestion: false,
    };
  }

  private requestSendComposer(): void {
    if (!this.canSendComposer()) return;
    this.startSendWithConsent(this.buildComposerPayload());
  }

  private async loadConsentModelIdentity(): Promise<void> {
    const ref = parseHerModelReference(this.herState.currentModel);
    this.consentProviderLabel = ref.providerId;
    this.consentModelLabel = ref.modelSlug;
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    try {
      const settings = await eng.her.loadModelsAndProviders();
      const modelRef = settings.currentModel.length > 0 ? settings.currentModel : this.herState.currentModel;
      const parsed = parseHerModelReference(modelRef);
      let providerLabel = parsed.providerId;
      let modelLabel = parsed.modelSlug;
      const allRows: Array<HerProviderRowDto> = settings.availablePlans
        .concat(settings.addedPlans)
        .concat(settings.availableKeyProviders)
        .concat(settings.configuredProviders);
      for (let i = 0; i < allRows.length; i++) {
        if (allRows[i].id === parsed.providerId && allRows[i].name.length > 0) {
          providerLabel = allRows[i].name;
          break;
        }
      }
      for (let g = 0; g < settings.menuGroups.length; g++) {
        const grp = settings.menuGroups[g];
        for (let m = 0; m < grp.models.length; m++) {
          if (grp.models[m].id === modelRef) {
            modelLabel = grp.models[m].name.length > 0 ? grp.models[m].name : modelLabel;
            if (providerLabel.length === 0 && grp.providerName.length > 0) providerLabel = grp.providerName;
            break;
          }
        }
      }
      if (this.aiConsentDialogOpen) {
        this.consentProviderLabel = providerLabel;
        this.consentModelLabel = modelLabel;
      }
    } catch {
      // Keep the raw provider/model parts when model settings are unavailable.
    }
  }

  private startSendWithConsent(payload: PendingSendPayload): void {
    if (!AppStore.instance.isDemo && !AppStore.instance.getBoolPref('her-ai-consent', false)) {
      this.pendingConsentPayload = payload;
      this.aiConsentDialogOpen = true;
      void this.loadConsentModelIdentity();
      return;
    }
    this.dispatchPendingPayload(payload);
  }

  private dispatchPendingPayload(payload: PendingSendPayload): void {
    if (payload.fromComposer) {
      this.composerText = '';
      this.stagedPhotos = [];
      this.stagedFiles = [];
      this.stagedQuotes = [];
      this.lastSavedDraftText = '';
      AppStore.instance.clearComposerDraft(this.activeDraftKey);
      this.followEnd = true;
      this.resetScrollAway();
    }
    this.executeSendPayload(payload);
  }

  private async executeSendPayload(payload: PendingSendPayload): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    triggerHaptic('sent');
    try {
      if (payload.retryId.length > 0) {
        await eng.her.retrySending(payload.retryId);
      } else if (payload.quickQuestion) {
        await eng.her.answerQuickQuestion(payload.text);
      } else {
        await eng.her.sendMessage(payload.text, payload.options);
      }
      try {
        this.chatScroller.scrollEdge(Edge.Bottom);
      } catch {
        // Scroller may not be attached
      }
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      if (payload.quickQuestion) {
        this.quickAnsweringKey = '';
      }
    }
  }

  private consentDisclosureText(): string {
    if (this.consentProviderLabel.length > 0 || this.consentModelLabel.length > 0) {
      const provider = this.consentProviderLabel.length > 0 ? this.consentProviderLabel : 'AI';
      const model = this.consentModelLabel.length > 0 ? this.consentModelLabel : '—';
      return L(
        'Provider: %@\nModel: %@\n\nData: messages, chat history, images, attachment contents, memory, and tool results, which may include data from connected services.\n\nPurpose: generate replies and perform Her’s tasks, including scheduled tasks on your computer.\n\nNote: Her sends data through your computer to the AI model service configured there, including any custom provider or gateway.',
        provider,
        model
      );
    }
    return L(
      'Data: messages, chat history, images, attachment contents, memory, and tool results, which may include data from connected services.\n\nPurpose: generate replies and perform Her’s tasks, including scheduled tasks on your computer.\n\nNote: Her sends data through your computer to the AI model service configured there, including any custom provider or gateway.'
    );
  }

  private openInlineFileRef(rawPath: string): void {
    const clean: string = rawPath.trim();
    if (clean.length === 0) return;
    const slashIdx: number = clean.lastIndexOf('/');
    const baseName: string = slashIdx >= 0 ? clean.slice(slashIdx + 1) : clean;
    const fullPath: string = clean.includes('/') ? clean : `deliverables/${clean}`;
    const lower: string = baseName.toLowerCase();
    const isWb: boolean = lower.endsWith('.xlsx') || lower.endsWith('.xls') || lower.endsWith('.ods');
    const isDocx: boolean = lower.endsWith('.docx') || lower.endsWith('.doc');
    const isPptx: boolean = lower.endsWith('.pptx') || lower.endsWith('.ppt');
    const isOffice: boolean = isDocx || isPptx;
    const synthetic: HerAttachmentFileDto = {
      path: fullPath,
      name: baseName,
      sizeBytes: 0,
      isImage: false,
      width: 0,
      height: 0,
      snapshotPath: fullPath,
      sha256: '',
      verification: '',
      isLiveOfficeDoc: isOffice,
      isDocx: isDocx,
      isPptx: isPptx,
      isLiveWorkbook: isWb,
      officeSessionId: `demo-office-${baseName}`,
    };
    if (isWb) {
      this.openLiveWorkbookSheet(synthetic);
    } else if (isOffice) {
      this.openLiveOfficeSheet(synthetic);
    } else {
      this.downloadAndPreviewFile(synthetic);
    }
  }

  private openLiveOfficeSheet(file: HerAttachmentFileDto): void {
    const s: AppSheetEntry = createSheetEntry('HerOffice', file.path, this.herState.machineId);
    s.machineId = this.herState.machineId;
    s.sessionId = file.officeSessionId;
    s.extra = file.path;
    s.secondExtra = file.name;
    AppStore.instance.openSheet(s);
  }

  private openLiveWorkbookSheet(file: HerAttachmentFileDto): void {
    const s: AppSheetEntry = createSheetEntry('HerWorkbook', file.path, this.herState.machineId);
    s.machineId = this.herState.machineId;
    s.sessionId = file.officeSessionId;
    s.extra = file.path;
    s.secondExtra = file.name;
    AppStore.instance.openSheet(s);
  }

  private alignPreview(): void {
    const span = this.previewHeight - this.previewViewport;
    if (this.previewMoved || this.previewViewport <= 0 || span <= 0 || !this.previewSheetOpen) return;
    try {
      this.previewScroll.scrollTo({ xOffset: 0, yOffset: span * this.previewPlace / 10000, animation: false });
    } catch {
      // Preview scroller may not be attached
    }
  }

  private computePreviewPlace(): number {
    const span = this.previewHeight - this.previewViewport;
    if (this.previewViewport > 0 && span <= 0) return HER_READ_END_TEN_THOUSANDTHS;
    if (span <= 0) return this.previewPlace;
    try {
      const off = this.previewScroll.currentOffset();
      if (off === undefined || off === null || !Number.isFinite(off.yOffset)) {
        return this.previewPlace;
      }
      return Math.max(0, Math.min(10000, Math.round(off.yOffset * 10000 / span)));
    } catch {
      return this.previewPlace;
    }
  }

  private savePreviewReadingPlace(): number {
    const file = this.readingFile;
    const span = this.previewHeight - this.previewViewport;
    if (file && this.previewViewport > 0 && this.previewMachine === this.herState.machineId && this.previewBot === this.herState.botId) {
      let at = this.previewPlace;
      if (span <= 0) {
        at = HER_READ_END_TEN_THOUSANDTHS;
      } else if (this.previewMoved) {
        at = this.computePreviewPlace();
      } else {
        return this.previewPlace;
      }
      this.previewPlace = at;
      this.previewPlacePercent = at > 0 && at < HER_READ_END_TEN_THOUSANDTHS
        ? Math.max(1, Math.min(99, Math.round(at / 100)))
        : 0;
      this.updateReadingPlaceLocal(file, at);
      void AppStore.instance.getEngine()?.her.leavePlace(this.previewBot, file.path, file.sha256, at);
      return at;
    }
    return this.previewPlace;
  }

  private closePreview(putAway: boolean): void {
    const at = this.savePreviewReadingPlace();
    this.previewGeneration++;
    this.previewSheetOpen = false;
    this.previewToolbarHidden = false;
    if (!putAway || at >= HER_READ_END_TEN_THOUSANDTHS) {
      this.readingFile = null;
      this.previewPlacePercent = 0;
    } else if (at > 0) {
      this.previewPlacePercent = Math.max(1, Math.min(99, Math.round(at / 100)));
    }
  }

  private async downloadAndPreviewFile(file: HerAttachmentFileDto): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null) return;
    const previewKind = herFilePreviewKind(file.name, file.isImage);
    const generation = ++this.previewGeneration;
    this.previewPlace = 0;
    this.previewHeight = 0;
    this.previewViewport = 0;
    this.previewMoved = false;
    this.previewToolbarHidden = false;
    this.previewBot = this.herState.botId;
    this.previewMachine = this.herState.machineId;
    this.readingFile = file;
    if (!AppStore.instance.isDemo && !file.isImage && this.previewBot) {
      eng.her.readingPlace(this.previewBot, file.path, file.sha256).then((at: number) => {
        if (generation !== this.previewGeneration) return;
        this.previewPlace = at;
        this.previewPlacePercent = at > 0 && at < HER_READ_END_TEN_THOUSANDTHS
          ? Math.max(1, Math.min(99, Math.round(at / 100)))
          : 0;
        this.updateReadingPlaceLocal(file, at);
        this.alignPreview();
      }).catch(() => {});
    }
    this.previewTitle = file.name;
    this.previewMarkdown = L('Loading preview…');
    this.previewCodeText = '';
    this.previewImageBase64 = '';
    this.previewLocalBytes = null;
    this.previewSheetOpen = true;
    try {
      if (AppStore.instance.isDemo) {
        this.previewMarkdown = `# ${file.name}\n\n\`${file.path}\`\n\n${formatByteCount(file.sizeBytes)}`;
        return;
      }
      const localPath = await eng.downloadHerDeliverableToDir(
        this.herState.machineId,
        this.herState.botId,
        file.path,
        file.snapshotPath.length > 0 ? file.snapshotPath : '',
        AppStore.instance.tempDir,
        file.sha256,
        AppStore.instance.getHerFileCacheDir(),
        AppStore.instance.getHerFileCacheHost()
      );
      if (generation !== this.previewGeneration) return;
      const bytes = readBinaryFile(localPath);
      if (bytes === null) {
        this.previewMarkdown = L('Can’t Open This File');
        return;
      }
      this.previewLocalBytes = bytes;
      const lower = file.name.toLowerCase();
      if (previewKind === 'image') {
        const helper = new util.Base64Helper();
        this.previewImageMime = lower.endsWith('.png')
          ? 'image/png'
          : lower.endsWith('.webp')
            ? 'image/webp'
            : lower.endsWith('.gif')
              ? 'image/gif'
              : 'image/jpeg';
        this.previewImageBase64 = helper.encodeToStringSync(bytes);
        this.previewMarkdown = '';
        return;
      }
      if (previewKind === 'system' || previewKind === 'office' || previewKind === 'workbook') {
        // PDF, Office snapshots, archives and other binary files open in Preview Kit / the system viewer, never as UTF-8 text.
        const opened = await AppStore.instance.openLocalFileWithSystemPreview(localPath, file.name, '');
        this.previewMarkdown = opened
          ? `**${file.name}** (${formatByteCount(bytes.byteLength)})`
          : `**${file.name}** (${formatByteCount(bytes.byteLength)})`;
        return;
      }
      if (bytes.byteLength <= 1024 * 1024) {
        const dec = new util.TextDecoder('utf-8');
        const text = dec.decodeToString(bytes);
        if (previewKind === 'markdown') {
          this.previewMarkdown = text;
          this.previewCodeText = '';
        } else {
          // Code and safe text: line-numbered monospace, not a Markdown fence that breaks on ``` inside.
          this.previewCodeText = text;
          this.previewMarkdown = '';
        }
      } else {
        this.previewMarkdown = `**${file.name}** (${formatByteCount(bytes.byteLength)})`;
        this.previewCodeText = '';
      }
    } catch (err) {
      if (generation !== this.previewGeneration) return;
      this.previewMarkdown = err instanceof Error ? err.message : String(err);
    }
  }

  private async submitApprovalDecision(scope: string): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.approvalSubmitting || !this.isHerConvOnline()) return;
    this.approvalSubmitting = true;
    try {
      const approval = this.herState.pendingApproval;
      if (approval !== null) await eng.her.decideApproval(scope, approval.callId);
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.approvalSubmitting = false;
    }
  }

  private routineEventText(ev: HerRoutineEventDto): string {
    const timePart = ev.nextRun.length > 0 ? ev.nextRun : ev.when;
    if (ev.action === 'create') {
      return herL('Created the scheduled task “%@” · %@', ev.name, timePart);
    }
    if (ev.action === 'update') {
      return herL('Changed the scheduled task “%@” · %@', ev.name, timePart);
    }
    if (ev.action === 'pause') {
      return herL('Paused the scheduled task “%@”', ev.name);
    }
    if (ev.action === 'resume') {
      return herL('Resumed the scheduled task “%@” · %@', ev.name, timePart);
    }
    if (ev.action === 'delete') {
      return herL('Deleted the scheduled task “%@”', ev.name);
    }
    return ev.name;
  }

  private maxWorkBucket(card: HerTeamWorkCardDto): number {
    let top = 1;
    for (let i = 0; i < card.buckets.length; i++) {
      if (card.buckets[i] > top) {
        top = card.buckets[i];
      }
    }
    return top;
  }

  private machinePlatformForId(machineId: string): string {
    for (let i = 0; i < this.world.machines.length; i++) {
      if (this.world.machines[i].machineId === machineId) {
        return this.world.machines[i].platform;
      }
    }
    return 'macos';
  }

  private scrollToRowKey(targetKey: string): void {
    if (targetKey.length === 0) return;
    let targetIdx = -1;
    for (let i = 0; i < this.herState.rows.length; i++) {
      if (this.herState.rows[i].key === targetKey) {
        targetIdx = i;
        break;
      }
    }
    if (targetIdx < 0) return;
    if (this.herState.rows[targetIdx].kind === 'user' && !this.expandedMessages.includes(targetKey)) {
      this.expandedMessages = this.expandedMessages.concat([targetKey]);
    }
    this.highlightedRowKey = targetKey;
    try {
      this.followEnd = false;
      this.chatScroller.scrollToIndex(targetIdx + 1, true, ScrollAlign.CENTER);
    } catch {
      // Best-effort scroll when scroller layout is pending
    }
    setTimeout(() => {
      if (this.highlightedRowKey === targetKey) {
        this.highlightedRowKey = '';
      }
    }, 1800);
  }

  private openInlineImagePreview(img: HerInlineImageDto, title: string): void {
    this.previewGeneration++;
    this.readingFile = null;
    this.previewTitle = title;
    this.previewImageMime = img.mimeType.length > 0 ? img.mimeType : 'image/png';
    this.previewImageBase64 = img.base64Data;
    this.previewMarkdown = '';
    this.previewCodeText = '';
    this.previewLocalBytes = null;
    this.previewSheetOpen = true;
  }

  private openHerImages(images: Array<HerInlineImageDto>, startIndex: number): void {
    if (images.length === 0) return;
    const items: Array<LightboxItem> = [];
    for (let i = 0; i < images.length; i++) {
      const img = images[i];
      items.push({
        path: herL('Picture'),
        uri: `data:${img.mimeType.length > 0 ? img.mimeType : 'image/png'};base64,${img.base64Data}`,
        sha: '',
      });
    }
    this.inlineGalleryItems = items;
    this.inlineGalleryStart = Math.max(0, Math.min(startIndex, items.length - 1));
    this.inlineGalleryOpen = true;
  }

  @Builder
  renderPreviewCodeLines() {
    Column() {
      ForEach(
        fastHighlightFallback(this.previewCodeText, this.palette.isDark).lines,
        (tokens: Array<HighlightToken>, idx: number) => {
          Row({ space: 0 }) {
            Text(`${idx + 1}`)
              .width(44)
              .padding({ right: 8, top: 1, bottom: 1 })
              .textAlign(TextAlign.End)
              .fontFamily('monospace')
              .fontSize(12)
              .lineHeight(19)
              .fontColor(this.palette.inkTertiary)
            Divider()
              .vertical(true)
              .strokeWidth(0.5)
              .color(this.palette.borderSubtle)
              .alignSelf(ItemAlign.Stretch)
            Text() {
              if (tokens.length === 0) {
                Span(' ')
              } else {
                ForEach(tokens, (tok: HighlightToken) => {
                  Span(tok.text)
                    .fontColor(tok.color)
                })
              }
            }
              .padding({ left: 10, right: 14, top: 1, bottom: 1 })
              .fontFamily('monospace')
              .fontSize(12.5)
              .lineHeight(19)
              .copyOption(CopyOptions.LocalDevice)
              .layoutWeight(1)
          }
          .constraintSize({ minWidth: '100%' })
          .alignItems(VerticalAlign.Top)
        },
        (_tokens: Array<HighlightToken>, idx: number) => `pcl-${idx}-${this.palette.isDark}`
      )
    }
    .width('100%')
    .padding({ top: 8, bottom: 8 })
    .backgroundColor(this.palette.surfaceCode)
  }

  private async savePreviewImageToPhotos(): Promise<void> {
    const b64 = this.previewImageBase64;
    if (b64.length === 0) return;
    const mime = this.previewImageMime.toLowerCase();
    const ext = mime.includes('png')
      ? 'png'
      : mime.includes('webp')
        ? 'webp'
        : mime.includes('gif')
          ? 'gif'
          : 'jpg';
    const ok = await AppStore.instance.saveImageToPhotos(base64Decode(b64), ext);
    AppStore.instance.showToast(ok ? L('Saved to Photos') : L('Couldn’t save to Photos'));
  }

  private rowSide(kind: string): string {
    if (kind === 'user' || kind === 'waiting' || kind === 'sending') {
      return 'owner';
    }
    if (
      kind === 'bot' ||
      kind === 'attachment' ||
      kind === 'question' ||
      kind === 'card' ||
      kind === 'session' ||
      kind === 'work'
    ) {
      return 'her';
    }
    return 'neutral';
  }

  private rowTopMargin(index: number): number {
    if (index <= 0) return 0;
    const cur = this.herState.rows[index];
    const prev = this.herState.rows[index - 1];
    if (!cur || !prev || cur.timeText.length > 0) return 18;
    const curSide = this.rowSide(cur.kind);
    const prevSide = this.rowSide(prev.kind);
    return curSide !== 'neutral' && curSide === prevSide ? 6 : 18;
  }

  private typingTopMarginVp(): number {
    if (this.herState.rows.length === 0) return 0;
    const last = this.herState.rows[this.herState.rows.length - 1];
    return this.rowSide(last.kind) === 'her' ? 6 : 18;
  }

  private toggleBubbleActionBar(rowKey: string): void {
    this.activeActionRowKey = this.activeActionRowKey === rowKey ? '' : rowKey;
  }

  private approvalScopeCount(ap: HerApprovalCardDto): number {
    let count: number = 1;
    if (ap.canAlwaysAllow) count++;
    if (ap.canFullAccess && !AppStore.instance.isDemo) count++;
    return count;
  }

  private effectiveApprovalScope(ap: HerApprovalCardDto): string {
    if (this.approvalScope === 'always' && !ap.canAlwaysAllow) return 'once';
    if (this.approvalScope === 'fullAccess' && (!ap.canFullAccess || AppStore.instance.isDemo)) return 'once';
    return this.approvalScope;
  }

  private approvalPrimaryLabel(scope: string): string {
    if (scope === 'always') return herL('Always Allow');
    if (scope === 'fullAccess') return herL('Turn On Full Access & Allow');
    return herL('Allow Once');
  }

  private approvalScopeHint(ap: HerApprovalCardDto, scope: string): string {
    if (scope === 'always') return ap.alwaysAllowNote;
    if (scope === 'fullAccess') return herL('Her, sub-agents, and routines will act without asking.');
    return herL('Allow this once and ask again next time.');
  }

  build() {
    if (!this.world.loaded && !this.world.cached) {
      Column({ space: 12 }) {
        LoadingProgress()
          .width(28)
          .height(28)
          .color(this.palette.inkSecondary)
        Text(L('Reading your machines…'))
          .fontSize(13.5)
          .fontColor(this.palette.inkSecondary)
          .textAlign(TextAlign.Center)
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor(this.palette.bg)
    } else if (this.world.cached ? !this.world.machines.some((m: MachineDto) => m.herEnabled) :
      !this.herState.hasHerMachine || this.herState.statusPhase === 'firstRun') {
      this.renderFirstRun()
    } else {
      this.renderMainConversationStage()
    }
  }

  // --- First Run (`HerFirstRun`) ---

  @Builder
  renderFirstRun() {
    Stack({ alignContent: Alignment.TopStart }) {
      Scroll() {
        Column({ space: 14 }) {
          HerAvatarView({
            sizeVp: 112,
            busy: false,
            asleep: true,
            greet: false,
          })

          Text(L('Choose where Her runs'))
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.ink)
            .textAlign(TextAlign.Center)

          Text(
            L(
              'She runs on a computer of yours and leads the coding agents on all of them. Her conversations, files and model keys stay on that machine.'
            )
          )
            .fontSize(14)
            .lineHeight(20)
            .fontColor(this.palette.inkSecondary)
            .textAlign(TextAlign.Center)
            .margin({ bottom: 6 })

          this.renderMachineChoicesList()

          Text(L('Not Now'))
            .fontSize(14.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.inkSecondary)
            .padding({ left: 20, right: 20, top: 12, bottom: 12 })
            .onClick(() => {
              AppStore.instance.setBoolPref('herLater', true);
              AppStore.instance.openRoot('NewSession');
            })
        }
        .width('100%')
        .constraintSize({ maxWidth: 520 })
        .padding({ left: 20, right: 20, top: this.topInsetVp + 56, bottom: Math.max(28, this.bottomInsetVp + 16) })
        .alignItems(HorizontalAlign.Center)
      }
      .align(Alignment.Top)
      .width('100%')
      .height('100%')

      if (this.shouldShowMenuButton()) {
        Row() {
          this.renderMenuButton()
        }
        .padding({ left: 16, top: this.topInsetVp + 8 })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.palette.bg)
  }

  @Builder
  renderMachineChoicesList() {
    if (this.herState.availableMachines.length === 0) {
      Text(L('Her runs on one of your Macs or Linux servers. Add one in Machines first.'))
        .fontSize(13.5)
        .fontColor(this.palette.inkSecondary)
        .textAlign(TextAlign.Center)
        .padding(16)
    } else {
      Column({ space: 10 }) {
        ForEach(
          this.herState.availableMachines,
          (m: HerMachineOptionDto) => {
            Row({ space: 12 }) {
              EnvironmentBadgeView({
                platform: m.platform.length > 0 ? m.platform : this.machinePlatformForId(m.machineId),
                machineName: m.machineName,
                online: m.online,
                sizeVp: 36,
                isDark: this.palette.isDark,
              })

              Column({ space: 2 }) {
                Text(m.machineName)
                  .fontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.palette.ink)
                if (m.unavailableReason.length > 0) {
                  Text(m.unavailableReason)
                    .fontSize(12)
                    .fontColor(this.palette.inkSecondary)
                    .maxLines(2)
                } else {
                  Text(m.online ? L('Online') : L('Offline'))
                    .fontSize(12)
                    .fontColor(this.palette.inkSecondary)
                }
                if (m.herData) {
                  Text(L('Her’s data from before is still here'))
                    .fontSize(12)
                    .fontColor(this.palette.inkSecondary)
                }
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              if (this.turningOnMachineId === m.machineId) {
                LoadingProgress()
                  .width(22)
                  .height(22)
                  .color(this.palette.brandAccent)
              } else {
                Button(L('Turn On Her'))
                  .height(34)
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .enabled(m.canEnable && this.turningOnMachineId.length === 0)
                  .opacity(m.canEnable ? 1.0 : this.palette.disabledOpacity)
                  .buttonStyle(ButtonStyleMode.EMPHASIZED)
                  .backgroundColor(this.palette.brandAccent)
                  .fontColor($r('app.color.fixed_light_content'))
                  .borderRadius(17)
                  .onClick(() => {
                    this.turnOnHer(m.machineId);
                  })
              }
            }
            .width('100%')
            .padding(14)
            .backgroundColor(this.palette.surface)
            .borderRadius(18)
            .border({ width: 0.5, color: this.palette.border })
          },
          (m: HerMachineOptionDto) => `her-choice-${m.machineId}-${m.online ? 'up' : 'dn'}`
        )

        Text(
          L(
            'Her can use all your computers: start coding agents in any project, read their sessions and answer them. This doesn’t expire. Turn Her off to end it.'
          )
        )
          .fontSize(12)
          .lineHeight(17)
          .fontColor(this.palette.inkSecondary)
          .padding({ left: 4, right: 4, top: 2 })
      }
      .width('100%')
    }
  }

  // --- Main Her Stage ---

  @Builder
  renderMainConversationStage() {
    Row({ space: 0 }) {
      Stack({ alignContent: Alignment.Top }) {
      Column() {
        Stack({ alignContent: this.heldLeft ? Alignment.BottomStart : Alignment.BottomEnd }) {
          // Conversation Body or Status Gate
          if (this.sessionId.length > 0 && this.herState.awaitingConversation) {
            if (this.boundSessionCard()?.offlineQueued === true) {
              Column({ space: 14 }) {
                if (this.offlineQueuedPrompt.length > 0) {
                  Text(this.offlineQueuedPrompt)
                    .fontSize(15)
                    .lineHeight(22)
                    .fontColor(this.palette.ink)
                    .padding({ left: 16, right: 16, top: 12, bottom: 12 })
                    .backgroundColor(this.palette.surface)
                    .borderRadius(16)
                    .border({ width: 0.5, color: this.palette.border })
                    .width('100%')
                }
                Text(L('Waiting to start'))
                  .fontSize(13.5)
                  .fontColor(this.palette.inkSecondary)
                  .textAlign(TextAlign.Center)
                Button(L('Delete'))
                  .height(36)
                  .fontSize(13.5)
                  .fontWeight(FontWeight.Medium)
                  .padding({ left: 18, right: 18 })
                  .buttonStyle(ButtonStyleMode.NORMAL)
                  .backgroundColor(this.palette.surface)
                  .fontColor(this.palette.danger)
                  .borderRadius(18)
                  .border({ width: 0.5, color: this.palette.border })
                  .onClick(() => {
                    this.deleteConfirmOpen = true;
                  })
              }
              .width('100%')
              .height('100%')
              .padding({ left: 24, right: 24, top: this.topInsetVp + 120 })
              .justifyContent(FlexAlign.Center)
              .alignItems(HorizontalAlign.Center)
            } else {
              Column({ space: 12 }) {
                LoadingProgress()
                  .width(26)
                  .height(26)
                  .color(this.palette.inkSecondary)
                Text(L('Reading the conversation…'))
                  .fontSize(14)
                  .fontColor(this.palette.inkSecondary)
                  .textAlign(TextAlign.Center)
              }
              .width('100%')
              .height('100%')
              .padding({ left: 28, right: 28, top: this.topInsetVp + 104 })
              .justifyContent(FlexAlign.Center)
              .alignItems(HorizontalAlign.Center)
            }
            AgentQuotaColumn({ palette: this.palette, heldLeft: this.heldLeft, items: this.quotaItems })
          } else if (
            (this.herState.statusPhase === 'starting' ||
              this.herState.statusPhase === 'offline' ||
              this.herState.statusPhase === 'failed') &&
            this.herState.rows.length === 0
          ) {
            this.renderStatusGate()
            AgentQuotaColumn({ palette: this.palette, heldLeft: this.heldLeft, items: this.quotaItems })
          } else {
            this.renderConversationScroll()
            if (this.cardQuota === null) {
              AgentQuotaColumn({ palette: this.palette, heldLeft: this.heldLeft, aboveButton: this.farFromEnd,
                items: this.quotaItems })
            }
            if (this.farFromEnd) {
              Button({ type: ButtonType.Circle }) {
                SymbolGlyph($r('sys.symbol.arrow_down')).fontSize(22).fontColor([this.palette.ink])
              }
              .id('to-end')
              .accessibilityText(L('Scroll to bottom'))
              .width(44).height(44).margin({ left: 16, right: 16, bottom: 12 })
              .buttonStyle(ButtonStyleMode.NORMAL)
              .backgroundColor(this.palette.surface)
              .border({ width: 1, color: this.palette.border })
              .onClick(() => {
                this.followEnd = true;
                this.resetScrollAway();
                try {
                  this.chatScroller.scrollEdge(Edge.Bottom);
                } catch {
                  // Scroller may not be attached
                }
              })
            }
          }
        }.width('100%').layoutWeight(1)

        // Multi-Environment Switcher Pill (only on main Her tab when >1 Her-enabled machine and no pending approval)
        if (this.sessionId.length === 0 && this.herEnabledMachines().length > 1 && this.herState.pendingApproval === null) {
          this.renderEnvironmentSwitcherBar()
        }

        // Approval Panel vs Archived Banner vs Composer
        if (this.sessionId.length > 0 && this.herState.awaitingConversation) {
          // Do not render composer while awaiting providerSessionRef or queued offline
        } else if (this.herState.pendingApproval !== null) {
          this.renderApprovalPanel()
        } else if (this.boundSessionCard()?.status === 'archived') {
          Row({ space: 12 }) {
            Text(L('Archived'))
              .fontSize(13.5)
              .fontColor(this.palette.inkSecondary)
              .layoutWeight(1)
            Button(L('Unarchive'))
              .height(34)
              .fontSize(13)
              .buttonStyle(ButtonStyleMode.NORMAL)
              .backgroundColor(this.palette.surfaceElevated)
              .fontColor(this.palette.ink)
              .borderRadius(17)
              .onClick(() => {
                this.toggleArchiveSession();
              })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 10, bottom: this.keyboardHeightVp > 0 ? 12 : Math.max(12, this.bottomInsetVp) })
          .border({ width: { top: 0.5 }, color: this.palette.borderSubtle })
        } else {
          if (this.readingFile && !this.previewSheetOpen && this.previewBot === this.herState.botId && this.previewMachine === this.herState.machineId) {
            Row({ space: 6 }) {
              Button({ type: ButtonType.Capsule, stateEffect: true }) {
                Row({ space: 5 }) {
                  Text(this.readingFile.name)
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.palette.ink)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .constraintSize({ maxWidth: 200 })
                  if (this.previewPlacePercent > 0) {
                    Text('·')
                      .fontSize(12.5)
                      .fontColor(this.palette.inkSecondary)
                    Text(L('Read %lld%%', this.previewPlacePercent))
                      .fontSize(12.5)
                      .fontColor(this.palette.inkSecondary)
                      .maxLines(1)
                  }
                }
              }
              .id('her-put-away')
              .height(32)
              .padding({ left: 12, right: 12 })
              .buttonStyle(ButtonStyleMode.NORMAL)
              .backgroundColor(this.palette.surfaceElevated)
              .border({ width: 0.5, color: this.palette.borderSubtle })
              .onClick(() => {
                if (this.readingFile) void this.downloadAndPreviewFile(this.readingFile);
              })

              Button({ type: ButtonType.Circle, stateEffect: true }) {
                HermeshSymbol({
                  name: 'xmark',
                  sizeVp: 11,
                  color: this.palette.inkSecondary,
                  strokeWidth: 2.0,
                })
              }
              .padding(0)
              .id('her-put-away-close')
              .width(32)
              .height(32)
              .buttonStyle(ButtonStyleMode.NORMAL)
              .backgroundColor(this.palette.surfaceElevated)
              .border({ width: 0.5, color: this.palette.borderSubtle })
              .accessibilityText(L('Close'))
              .onClick(() => {
                this.readingFile = null;
                this.previewPlacePercent = 0;
              })

              Blank()
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 6, bottom: 4 })
          }
          this.renderComposer()
        }
      }
      .width('100%')
      .height('100%')

      // Floating Top Header: Menu Button | 72vp HerAvatar + Overlapping HerCapsule | Progress + More
      this.renderTopHeader()

      // First-Use AI Data Sharing Consent Alert (NativeConfirmDialogHost)
      if (this.aiConsentDialogOpen) {
        this.renderAiSharingConsentModal()
      }

      // Her message images: swipe between them, Save to Photos and Share…
      if (this.inlineGalleryOpen) {
        this.renderInlineImageGallery()
      }

      // Archive Her Conversation Confirm Modal
      if (this.archiveModalOpen && this.archiveCheck !== null) {
        ArchiveConfirmModal({
          title: this.boundSessionCard()?.title ?? '',
          childCount: this.archiveCheck.childCount,
          check: this.archiveCheck,
          palette: this.palette,
          onClose: () => {
            this.archiveModalOpen = false;
            this.archiveCheck = null;
          },
          onConfirm: (files: Array<string>) => {
            const chk: ArchiveCheckResultDto | null = this.archiveCheck;
            const keeps = chk !== null && chk.localFiles.length > 0 && files.length === 0;
            const childCount = chk !== null ? chk.childCount : 0;
            this.commitArchiveBoundSession(files, childCount, keeps);
          },
        })
      }

      // Delete Her Conversation Confirm Modal
      if (this.deleteConfirmOpen) {
        this.renderHerDeleteModal()
      }

      // Native bindSheet host for Connectors Quick-Toggle & Add Environment sheets
      Column()
        .width(0)
        .height(0)
        .hitTestBehavior(HitTestMode.None)
        .bindSheet(this.connectorsSheetOpen || this.addEnvSheetOpen, this.renderHerAuxBottomSheet(), {
          height: SheetSize.FIT_CONTENT,
          preferType: SheetType.BOTTOM,
          dragBar: true,
          showClose: false,
          backgroundColor: this.palette.bg,
          systemMaterial: hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THICK, false),
          onWillDismiss: (action: DismissSheetAction) => {
            this.connectorsSheetOpen = false;
            this.addEnvSheetOpen = false;
            action.dismiss();
          },
        })

      // Native bindSheet host for narrow-screen Deliverable File Preview (wide screens dock beside the conversation)
      Column()
        .width(0)
        .height(0)
        .hitTestBehavior(HitTestMode.None)
        .bindSheet(this.previewSheetOpen && !this.wideLayout, this.renderDeliverablePreviewSheet(), {
          height: SheetSize.LARGE,
          preferType: SheetType.BOTTOM,
          dragBar: true,
          showClose: false,
          backgroundColor: this.palette.surface,
          systemMaterial: hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THICK, false),
          onWillDismiss: (action: DismissSheetAction) => {
            this.closePreview(true);
            action.dismiss();
          },
        })
      }
      .layoutWeight(1)
      .height('100%')
      .bindSheet(this.renameModalOpen || this.markSheetQuote !== null, this.renderInputSheet(), {
        preferType: SheetType.CENTER,
        height: SheetSize.FIT_CONTENT,
        showClose: false,
        dragBar: false,
        backgroundColor: this.palette.surface,
        systemMaterial: hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THICK, false),
        onWillDismiss: (action: DismissSheetAction) => {
          this.renameModalOpen = false;
          this.editingStagedQuoteIndex = -1;
          this.markSheetQuote = null;
          action.dismiss();
        },
      })
      .backgroundColor(this.palette.bg)

      if (this.wideLayout && this.previewSheetOpen) {
        Divider()
          .vertical(true)
          .strokeWidth(0.5)
          .color(this.palette.border)
          .height('100%')
        Column() {
          this.renderDeliverablePreviewBody(true)
        }
        .id('her-reading-side-pane')
        .width('44%')
        .constraintSize({ minWidth: 340, maxWidth: 520 })
        .height('100%')
        .backgroundColor(this.palette.surface)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.palette.bg)
  }

  @Builder
  renderMenuButton() {
    Badge({
      value: '',
      position: BadgePosition.RightTop,
      style: {
        badgeSize: AppStore.instance.attentionCount() > 0 ? 8 : 0,
        badgeColor: this.palette.indicatorOrange,
      },
    }) {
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
      .backgroundColor(this.palette.surface)
      .border({ width: 0.5, color: this.palette.border })
      .systemMaterial(hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THIN, true))
      .visualEffect(hermeshPointLightEffect(this.palette.isDark, false))
      .accessibilityText(L('Sessions'))
      .onClick(() => {
        AppStore.instance.setDrawerOpen(true);
      })
    }
    .width(44)
    .height(44)
  }

  @Builder
  renderCapsuleBodyContent() {
    if (this.herState.capsuleKind === 'offline') {
      EnvironmentBadgeView({
        platform: this.machinePlatformForId(this.herState.machineId),
        machineName: this.herState.machineName,
        online: false,
        sizeVp: 18,
        tiled: false,
        showDot: false,
        isDark: this.palette.isDark,
      })
    } else if (this.herState.capsuleKind === 'waiting' || this.herState.capsuleKind === 'needYou') {
      Row()
        .width(8)
        .height(8)
        .borderRadius(4)
        .backgroundColor(this.palette.indicatorOrange)
    } else if (this.herState.capsuleKind === 'failed') {
      Row()
        .width(8)
        .height(8)
        .borderRadius(4)
        .backgroundColor(this.palette.danger)
    } else if (this.herState.capsuleKind === 'working') {
      if (this.workingCapsuleAgents().length > 0) {
        Row() {
          ForEach(
            this.workingCapsuleAgents(),
            (ag: string, idx: number) => {
              Row() {
                AgentLogoView({
                  agentId: ag,
                  sizeVp: 18,
                  isDark: this.palette.isDark,
                })
              }
              .margin({ left: idx > 0 ? -5 : 0 })
            },
            (ag: string, idx: number) => `cap-ag-${idx}-${ag}-${this.palette.isDark ? 'd' : 'l'}`
          )
        }
      } else {
        Row()
          .width(8)
          .height(8)
          .borderRadius(4)
          .backgroundColor(this.palette.brandAccent)
      }
    }

    if (this.herState.capsuleKind === 'status' || this.herState.capsuleKind === 'working') {
      Text(this.herState.capsuleText)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.herState.capsuleKind === 'status' ? this.palette.ink : this.palette.inkSecondary)
        .maxLines(1)
        .overlay(this.shimmerMask())
        .blendMode(BlendMode.SRC_OVER, BlendApplyType.OFFSCREEN)
    } else {
      Text(this.herState.capsuleText)
        .fontSize(13.5)
        .fontWeight(this.herState.capsuleKind === 'quiet' ? FontWeight.Bold : FontWeight.Medium)
        .fontColor(
          this.herState.capsuleKind === 'waiting' || this.herState.capsuleKind === 'needYou'
            ? this.palette.indicatorOrange
            : this.herState.capsuleKind === 'offline'
              ? this.palette.inkSecondary
              : this.palette.ink
        )
        .maxLines(1)
    }
  }

  @Builder
  renderTaskMark(t: HerDelegatedTaskRowDto, sizeVp: number) {
    if (t.status === 'waiting') {
      Row()
        .width(9)
        .height(9)
        .borderRadius(5)
        .backgroundColor(this.palette.indicatorOrange)
    } else if (t.status === 'failed') {
      Row()
        .width(9)
        .height(9)
        .borderRadius(5)
        .backgroundColor(this.palette.danger)
    } else if (t.status === 'running') {
      AgentLogoView({
        agentId: t.agent.length > 0 ? t.agent : t.agentTitle,
        sizeVp: sizeVp,
        isDark: this.palette.isDark,
      })
    } else {
      HermeshSymbol({
        name: 'checkmark.circle.fill',
        sizeVp: sizeVp,
        color: this.palette.success,
      })
    }
  }

  @Builder
  renderTopHeader() {
    Column() {
      Stack({ alignContent: Alignment.Top }) {
        // Left & Right Action Buttons
        Row() {
          if (this.showBackButton) {
            Button({ type: ButtonType.Circle, stateEffect: true }) {
              HermeshSymbol({
                name: 'chevron.left',
                sizeVp: 18,
                color: this.palette.ink,
              })
            }
            .padding(0)
            .width(44)
            .height(44)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surface)
            .border({ width: 0.5, color: this.palette.border })
            .systemMaterial(hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THIN, true))
            .visualEffect(hermeshPointLightEffect(this.palette.isDark, false))
            .accessibilityText(L('Back'))
            .onClick(() => {
              AppStore.instance.closeSession();
            })
          } else if (this.shouldShowMenuButton()) {
            this.renderMenuButton()
          }
          Blank()
          Row({ space: 8 }) {
            if (!(this.sessionId.length > 0 && this.herState.awaitingConversation)) {
              Badge({
                value: '',
                position: BadgePosition.RightTop,
                style: {
                  badgeSize: this.progressDotKind().length > 0 ? 8 : 0,
                  badgeColor:
                    this.progressDotKind() === 'orange'
                      ? this.palette.indicatorOrange
                      : this.palette.brandAccent,
                },
              }) {
                Button({ type: ButtonType.Circle, stateEffect: true }) {
                  HerEcgIconView({ sizeVp: 20, strokeHex: this.palette.ink })
                }
                .width(44)
                .height(44)
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor(this.palette.surface)
                .border({ width: 0.5, color: this.palette.border })
                .systemMaterial(hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THIN, true))
                .visualEffect(hermeshPointLightEffect(this.palette.isDark, false))
                .id('her-progress')
                .accessibilityText(herL('Progress'))
                .onClick(() => {
                  this.taskListOpen = false;
                  AppStore.instance.pushRoute(createRouteEntry('Progress'));
                })
              }
              .width(44)
              .height(44)
            }

            // More button (`44x44vp`) with native API 26 Menu
            Button({ type: ButtonType.Circle, stateEffect: true }) {
              HermeshSymbol({
                name: 'ellipsis',
                sizeVp: 18,
                color: this.palette.ink,
              })
            }
            .id(this.sessionId.length > 0 ? 'session-more' : 'her-more')
            .accessibilityText(L('More'))
            .width(44)
            .height(44)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surface)
            .border({ width: 0.5, color: this.palette.border })
            .systemMaterial(hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THIN, true))
            .visualEffect(hermeshPointLightEffect(this.palette.isDark, false))
            .bindMenu(this.renderMoreMenu())
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 8 })

        // Center 72vp HerAvatar + Overlapping HerCapsule
        Column() {
          Button({ type: ButtonType.Circle, stateEffect: true }) {
            HerHeaderPetView({
              sizeVp: 72,
              busy: this.herState.busyText.length > 0 || this.herState.busyAgentIds.length > 0,
              asleep: this.herState.statusPhase === 'offline',
              greet: true,
            })
          }
          .padding(0)
          .width(72)
          .height(72)
          .buttonStyle(ButtonStyleMode.TEXTUAL)
          .backgroundColor(Color.Transparent)
          .accessibilityText(L('Her’s Settings'))
          .onClick(() => {
            if (this.taskListOpen) {
              this.taskListOpen = false;
            } else {
              AppStore.instance.pushRoute(createRouteEntry('HerSettings'));
            }
          })

          // Overlapping HerCapsule: only task states (`hasCapsuleTaskDropdown()`) are interactive;
          // `quiet`, `offline`, and `status` (`Typing…`) are non-tappable matching HerCapsule.swift.
          if (this.hasCapsuleTaskDropdown()) {
            Row({ space: 4 }) {
              Button({ type: ButtonType.Capsule, stateEffect: true }) {
                Row({ space: 7 }) {
                  this.renderCapsuleBodyContent()
                }
              }
              .height(30)
              .padding({ left: 11, right: 10 })
              .buttonStyle(ButtonStyleMode.TEXTUAL)
              .backgroundColor(Color.Transparent)
              .onClick(() => {
                this.cycleCapsuleTask();
              })

              Button({ type: ButtonType.Capsule, stateEffect: true }) {
                HermeshSymbol({
                  name: this.taskListOpen ? 'chevron.up' : 'chevron.down',
                  sizeVp: 12,
                  color: this.palette.ink,
                  strokeWidth: 2.0,
                })
              }
              .padding(0)
              .width(34)
              .height(30)
              .buttonStyle(ButtonStyleMode.NORMAL)
              .backgroundColor(this.palette.surfaceElevated)
              .accessibilityText(herL('Tasks from This Conversation'))
              .onClick(() => {
                this.taskListOpen = !this.taskListOpen;
              })
            }
            .height(36)
            .padding({ left: 3, right: 3 })
            .backgroundColor(this.palette.surface)
            .borderRadius(18)
            .border({ width: 0.5, color: this.palette.border })
            .systemMaterial(hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THIN, true))
            .visualEffect(hermeshPointLightEffect(this.palette.isDark, false))
            .margin({ top: -16 })
            .bindPopup(this.taskListOpen, {
              builder: () => {
                this.renderTaskListPopup();
              },
              placement: Placement.Bottom,
              popupColor: this.palette.surface,
              backgroundBlurStyle: BlurStyle.NONE,
              enableArrow: false,
              mask: true,
              autoCancel: true,
              radius: 26,
              targetSpace: 8,
              shadow: this.palette.isDark
                ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
                : { radius: 22, color: 'rgba(0, 0, 0, 0.18)', offsetX: 0, offsetY: 8 },
              onStateChange: (e) => {
                if (!e.isVisible && this.taskListOpen) {
                  this.taskListOpen = false;
                }
              },
            })
          } else {
            Row({ space: 7 }) {
              this.renderCapsuleBodyContent()
            }
            .height(36)
            .padding({ left: 14, right: 14 })
            .backgroundColor(this.palette.surface)
            .borderRadius(18)
            .border({ width: 0.5, color: this.palette.border })
            .systemMaterial(hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THIN, false))
            .margin({ top: -16 })
          }

          if (this.capsuleJumpBanner.length > 0) {
            Row({ space: 6 }) {
              if (this.capsuleJumpTask !== null) {
                this.renderTaskMark(this.capsuleJumpTask, 15)
              }
              Text(this.capsuleJumpBanner)
                .fontSize(11.5)
                .fontColor(this.palette.inkSecondary)
                .maxLines(1)
            }
              .backgroundColor(this.palette.surface)
              .borderRadius(14)
              .border({ width: 0.5, color: this.palette.border })
              .shadow(
                this.palette.isDark
                  ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
                  : {
                      radius: 10,
                      color: this.palette.shadowCard,
                      offsetX: 0,
                      offsetY: 2,
                    }
              )
              .padding({ left: 12, right: 12, top: 5, bottom: 5 })
              .margin({ top: 6 })
          }
        }
        .padding({ top: 4 })
        .alignItems(HorizontalAlign.Center)
      }
      .width('100%')
    }
    .width('100%')
    .padding({ top: this.topInsetVp, bottom: 18 })
    .hitTestBehavior(HitTestMode.Transparent)
    .linearGradient({
      direction: GradientDirection.Bottom,
      colors: [
        [this.palette.bg, 0.0],
        [this.palette.bg, 0.58],
        [transparentHexOf(this.palette.bg), 1.0],
      ],
    })
  }

  // --- Status Gates (`starting` | `offline` | `failed`) ---

  @Builder
  renderStatusGate() {
    Column({ space: 14 }) {
      if (this.herState.statusPhase === 'starting') {
        MovingMarkView({
          sizeVp: 42,
          motion: 'pulse',
          isDark: this.palette.isDark,
        })
        Text(L('Her is starting on %@…', this.herState.machineName))
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette.ink)
          .textAlign(TextAlign.Center)
          .onAppear(() => {
            this.startTimer = setTimeout(() => { this.slowStart = true; }, 15000);
          })
          .onDisAppear(() => {
            clearTimeout(this.startTimer);
            this.slowStart = false;
          })
        if (this.slowStart) {
          Text(
            L(
              'This is taking longer than usual. You can keep waiting, look at Her’s settings, or run her on another machine.'
            )
          )
            .fontSize(13)
            .lineHeight(19)
            .fontColor(this.palette.inkSecondary)
            .textAlign(TextAlign.Center)
        }
      } else if (this.herState.statusPhase === 'offline') {
        HermeshSymbol({
          name: 'wifi.slash',
          sizeVp: 36,
          color: this.palette.inkSecondary,
        })
        Text(L('%@ is offline', this.herState.machineName))
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.ink)
          .textAlign(TextAlign.Center)
        Text(
          L('Her’s conversation is kept on that machine; it shows here once the machine is back.')
        )
          .fontSize(13.5)
          .lineHeight(20)
          .fontColor(this.palette.inkSecondary)
          .textAlign(TextAlign.Center)
        Text(this.herState.statusDetail).fontSize(13).fontColor(this.palette.inkSecondary)
        Button(L('Network Diagnostics'))
          .buttonStyle(ButtonStyleMode.EMPHASIZED)
          .backgroundColor(this.palette.brandAccent)
          .fontColor($r('app.color.fixed_light_content'))
          .onClick(() => {
            AppStore.instance.pushRoute(createRouteEntry('NetworkDiagnostics', '', this.herState.machineId));
          })
      } else {
        HermeshSymbol({
          name: 'exclamationmark.triangle',
          sizeVp: 36,
          color: this.palette.inkSecondary,
        })
        Text(L('Her couldn’t start on %@', this.herState.machineName))
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.ink)
          .textAlign(TextAlign.Center)
        if (this.herState.statusDetail.length > 0) {
          Text(this.herState.statusDetail)
            .fontSize(13.5)
            .lineHeight(20)
            .fontColor(this.palette.inkSecondary)
            .textAlign(TextAlign.Center)
            .copyOption(CopyOptions.LocalDevice)
        }
      }

      if (
        this.herState.statusPhase === 'failed' ||
        (this.herState.statusPhase === 'starting' && this.slowStart)
      ) {
        Column({ space: 10 }) {
          Button(L('Her’s Settings'))
            .height(38)
            .fontSize(13.5)
            .fontWeight(FontWeight.Medium)
            .padding({ left: 18, right: 18 })
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surface)
            .fontColor(this.palette.ink)
            .borderRadius(19)
            .border({ width: 0.5, color: this.palette.border })
            .onClick(() => {
              AppStore.instance.pushRoute(createRouteEntry('HerSettings'));
            })

          Button(L('Turn On Her on Another Machine…'))
            .height(38)
            .fontSize(13.5)
            .fontWeight(FontWeight.Medium)
            .padding({ left: 18, right: 18 })
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surface)
            .fontColor(this.palette.ink)
            .borderRadius(19)
            .border({ width: 0.5, color: this.palette.border })
            .onClick(() => {
              this.addEnvSheetOpen = true;
            })
        }
        .margin({ top: 4 })
        .alignItems(HorizontalAlign.Center)
      }
    }
    .width('100%')
    .height('100%')
    .padding({ left: 28, right: 28, top: this.topInsetVp + 116 })
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  // --- Conversation Stream ---

  @Builder
  typingWords() {
    Row({ space: 8 }) {
      Row({ space: 3 }) {
        ForEach([0, 1, 2], (_index: number) => {
          Row().width(5).height(5).borderRadius(2.5).backgroundColor(this.palette.ink)
        })
      }
      if (this.herState.busyAgentIds.length > 0) {
        Text(this.herState.busyAgentNames[this.agentIndex % this.herState.busyAgentIds.length] ?? this.herState.busyText)
          .fontSize(15)
          .fontColor(this.palette.ink)
          .maxLines(1)
      }
    }
    .overlay(this.shimmerMask())
    .blendMode(BlendMode.SRC_OVER, BlendApplyType.OFFSCREEN)
  }

  @Builder
  shimmerMask() {
    HerShimmerMask()
  }

  private ownerSelectionMenu(row: HerConversationRowDto, sourceText: string, includeMark: boolean): EditMenuOptions {
    const replyId = TextMenuItemId.of('her_owner_reply');
    const markId = TextMenuItemId.of('her_owner_mark');
    return {
      onCreateMenu: (items: TextMenuItem[]): TextMenuItem[] => {
        const extra: TextMenuItem[] = [{ id: replyId, content: L('Reply') }];
        if (includeMark) {
          extra.push({ id: markId, content: L('Mark') });
        }
        return [...extra, ...items];
      },
      onMenuItemClick: (item: TextMenuItem, range: TextRange): boolean => {
        if (!item.id.equals(replyId) && !item.id.equals(markId)) return false;
        const snippet = sourceText.slice(range.start ?? 0, range.end ?? sourceText.length).trim();
        if (snippet.length > 0) {
          this.stageQuoteFromRow(row.key, true, sourceText, snippet, item.id.equals(markId));
          if (this.fullMessage.length > 0) {
            this.fullMessage = '';
            this.fullMessageRow = null;
          }
        }
        return true;
      },
    };
  }

  private ownerMarkedWords(rowKey: string): Array<string> {
    const words: Array<string> = [];
    for (let i = 0; i < this.stagedQuotes.length; i++) {
      const q = this.stagedQuotes[i];
      if (q.mark && (q.ref === rowKey || q.text.length > 0)) {
        if (q.text.trim().length > 0) words.push(q.text.trim());
      }
    }
    return words;
  }

  private splitOwnerHighlights(text: string, rowKey: string): Array<HerSkillSegmentDto> {
    const needles = this.ownerMarkedWords(rowKey);
    if (needles.length === 0) return [];
    const out: Array<HerSkillSegmentDto> = [];
    let pos = 0;
    while (pos < text.length) {
      let bestIdx = -1;
      let bestLen = 0;
      for (let i = 0; i < needles.length; i++) {
        const n = needles[i];
        const idx = text.indexOf(n, pos);
        if (idx >= 0 && (bestIdx < 0 || idx < bestIdx || (idx === bestIdx && n.length > bestLen))) {
          bestIdx = idx;
          bestLen = n.length;
        }
      }
      if (bestIdx < 0 || bestLen <= 0) {
        out.push({ text: text.slice(pos), skill: '' });
        break;
      }
      if (bestIdx > pos) {
        out.push({ text: text.slice(pos, bestIdx), skill: '' });
      }
      out.push({ text: text.slice(bestIdx, bestIdx + bestLen), skill: 'mark' });
      pos = bestIdx + bestLen;
    }
    return out;
  }

  @Builder
  renderFullMessage() {
    Column() {
      Button(L('Done'))
        .buttonStyle(ButtonStyleMode.NORMAL)
        .backgroundColor(this.palette.surfaceElevated)
        .fontColor(this.palette.ink)
        .onClick(() => {
          this.fullMessage = '';
          this.fullMessageRow = null;
        })
      Scroll() {
        Text(this.fullMessage)
          .fontSize(15)
          .lineHeight(21)
          .fontColor(this.palette.ink)
          .wordBreak(WordBreak.BREAK_WORD)
          .copyOption(CopyOptions.LocalDevice)
          .editMenuOptions(
            this.fullMessageRow !== null
              ? this.ownerSelectionMenu(this.fullMessageRow, this.fullMessage, false)
              : undefined
          )
          .width('100%')
      }
      .layoutWeight(1)
    }
    .alignItems(HorizontalAlign.End)
    .padding(16)
    .height('100%')
    .backgroundColor(this.palette.bg)
  }

  @Builder
  renderConversationScroll() {
    List({ scroller: this.chatScroller, initialIndex: this.followEnd ? this.herState.rows.length + 1 : 0 }) {
      ListItem() {
        this.renderConversationHeader()
      }
      LazyForEach(this.chatSource, (entry: HerListEntry) => {
        ListItem() {
          this.renderConversationRow(entry)
        }
        .onSizeChange(() => {
          if (this.followEnd) this.scheduleScrollToEnd();
        })
      }, (entry: HerListEntry) => `${entry.index}:${entry.item.key}:${entry.version}`)
      ListItem() {
        this.renderConversationFooter()
      }
      .onSizeChange(() => {
        if (this.followEnd) this.scheduleScrollToEnd();
      })
    }
    .width('100%')
    .height('100%')
    .autoAdjustScrollBarMargin(true)
    .padding({
      left: this.cardQuota === null && this.quotaItems.length > 0 && this.heldLeft ? QUOTA_LIST_INSET : 16,
      right: this.cardQuota === null && this.quotaItems.length > 0 && !this.heldLeft ? QUOTA_LIST_INSET : 16,
    })
    .onVisibleAreaChange([0], (visible: boolean) => {
      AppStore.instance.getEngine()?.her.setConversationVisible(visible);
    })
    .onAppear(() => {
      if (this.followEnd) this.scheduleScrollToEnd();
      else this.restoreChatAnchor(this.firstChatKey, this.initialChatYOffset);
    })
    .onDisAppear(() => { AppStore.instance.getEngine()?.her.setConversationVisible(false); })
    .bindSheet(this.fullMessage.length > 0, this.renderFullMessage(), {
      height: SheetSize.LARGE,
      showClose: false,
      systemMaterial: hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THICK, false),
      onDisappear: () => {
        this.fullMessage = '';
        this.fullMessageRow = null;
      },
    })
    .onClick(() => { this.activeActionRowKey = ''; })
    .onSizeChange((_old: SizeOptions, size: SizeOptions) => {
      this.chatViewportHeight = Number(size.height);
      if (this.followEnd) this.scheduleScrollToEnd();
    })
    .onScrollIndex((first: number) => {
      this.firstChatIndex = Math.max(1, first);
      this.firstChatKey = this.herState.rows[this.firstChatIndex - 1]?.key ?? '';
    })
    .onWillScroll((dy: number, _state: ScrollState, source: ScrollSource) => {
      if (source === ScrollSource.SCROLLER || source === ScrollSource.SCROLLER_ANIMATION ||
        source === ScrollSource.EDGE_EFFECT) return;
      if (dy < 0) {
        this.scrollAwayVp = Math.min(6000, this.scrollAwayVp - dy);
        this.followEnd = false;
        if (this.firstChatIndex <= 2 && this.herState.hasMoreHistory && !this.herState.loadingHistory) {
          AppStore.instance.getEngine()?.her.loadEarlierHistory().catch(() => {});
        }
      } else if (dy > 0) {
        this.scrollAwayVp = Math.max(0, this.scrollAwayVp - dy);
      }
      this.farFromEnd = this.scrollAwayVp > 240;
    })
    .onReachEnd(() => {
      this.followEnd = true;
      this.resetScrollAway();
    })
  }

  @Builder
  renderConversationHeader() {
      Column() {
        // Explicit clearance for immersive status bar + floating HerAvatar/HerCapsule header so
        // the very first message is never occluded when scrolled to the top.
        Row()
          .width('100%')
          .height(this.topInsetVp + 128 + (this.capsuleJumpBanner.length > 0 ? 34 : 0))

        // Load earlier history trigger
        if (this.herState.hasMoreHistory) {
          Row() {
            if (this.herState.loadingHistory) {
              LoadingProgress()
                .width(20)
                .height(20)
                .color(this.palette.inkSecondary)
            } else {
              Button({ type: ButtonType.Capsule, stateEffect: true }) {
                Text(L('Earlier'))
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.brandAccent)
              }
              .height(30)
              .padding({ left: 14, right: 14 })
              .buttonStyle(ButtonStyleMode.NORMAL)
              .backgroundColor(this.palette.surface)
              .border({ width: 0.5, color: this.palette.border })
              .onClick(() => {
                const eng = AppStore.instance.getEngine();
                if (eng !== null) {
                  eng.her.loadEarlierHistory().catch(() => {});
                }
              })
            }
          }
          .width('100%')
          .margin({ bottom: 16 })
          .justifyContent(FlexAlign.Center)
        }

        // Empty state when ready and no rows yet (HermeshMarkView 56vp matching iOS HerEmpty)
        if (
          this.herState.rows.length === 0 &&
          !this.herState.onboardingNeeded &&
          this.herState.busyText.length === 0 &&
          this.herState.busyAgentIds.length === 0
        ) {
          Column({ space: 10 }) {
            HermeshMarkView({
              sizeVp: 56,
              isDark: this.palette.isDark,
            })
            Text(this.herState.botName)
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.ink)
            Text(
              herL(
                'Hi, I’m %@. I work on %@. Tell me what you need, several things at once if you like.',
                this.herState.botName,
                this.herState.machineName
              )
            )
              .fontSize(14)
              .lineHeight(20)
              .fontColor(this.palette.inkSecondary)
              .textAlign(TextAlign.Center)
          }
          .width('100%')
          .padding({ left: 32, right: 32, top: 48, bottom: 32 })
          .alignItems(HorizontalAlign.Center)
        }

      }
      .width('100%')
  }

  @Builder
  renderConnectionBubble() {
    Button({ type: ButtonType.Capsule, stateEffect: true }) {
      Row({ space: 8 }) {
        MovingMarkView({
          sizeVp: 15,
          motion: 'wait',
          isDark: this.palette.isDark,
        })
        Text(
          this.herState.reconnecting
            ? L('Can’t reach Hermesh · Retrying')
            : L('Connecting to %@…', this.herState.machineName)
        )
          .fontSize(14)
          .fontColor(this.palette.inkSecondary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
        HermeshSymbol({
          name: 'chevron.right',
          sizeVp: 12,
          color: this.palette.inkTertiary,
        })
      }
      .width('100%')
    }
    .width('100%')
    .height(40)
    .padding({ left: 15, right: 13 })
    .buttonStyle(ButtonStyleMode.NORMAL)
    .backgroundColor(this.palette.surface)
    .border({ width: 0.5, color: this.palette.border })
    .margin({ bottom: 10 })
    .onClick(() => {
      AppStore.instance.pushRoute(createRouteEntry('NetworkDiagnostics', '', this.herState.machineId));
    })
    .accessibilityText(L('Connection Diagnostics'))
  }

  @Builder
  renderConversationFooter() {
      Column() {
        // Inline connection bubble: once there is history, a dropped/reconnecting conversation link still
        // shows here (reconnect status + diagnostics entry) instead of hiding behind the full status gate.
        if (this.herState.rows.length > 0 && !this.herState.convUp && this.herState.statusPhase !== 'offline') {
          this.renderConnectionBubble()
        }

        // Conversational No-Model Onboarding
        if (this.herState.onboardingNeeded && this.herState.statusPhase === 'noModel') {
          Column() {
            HerOnboardingCardView({
              botName: this.herState.botName,
              machineName: this.herState.machineName,
              palette: this.palette,
            })
          }
          .width('100%')
          .margin({ top: this.herState.rows.length > 0 ? 18 : 0 })
        }

        // Typing / Busy Indicator Bubble (`HerTyping` parity: shimmering dots when Her types alone, agent label + chevron when sub-agents run)
        if (this.herState.busyText.length > 0 || this.herState.busyAgentIds.length > 0) {
          Row() {
            if (this.herState.busyAgentIds.length > 0) {
              Button({ type: ButtonType.Capsule, stateEffect: true }) {
                Row({ space: 8 }) {
                  this.typingWords()
                  if (this.herState.busyAgentIds.length > 1) {
                    Text(String(this.herState.busyAgentIds.length)).fontSize(12).fontColor(this.palette.inkSecondary)
                    SymbolGlyph($r('sys.symbol.chevron_up')).fontSize(12).fontColor([this.palette.inkSecondary])
                  } else {
                    SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(12).fontColor([this.palette.inkSecondary])
                  }
                }
              }
              .onAppear(() => {
                this.rotationTimer = setInterval(() => {
                  if (!this.listingAgents && this.herState.busyAgentIds.length > 1) this.agentIndex++;
                }, 2500);
              })
              .onDisAppear(() => {
                clearInterval(this.rotationTimer);
                this.listingAgents = false;
                this.agentIndex = 0;
              })
              .bindPopup(this.listingAgents, {
                builder: this.agentList,
                placement: Placement.Top,
                onStateChange: (state) => { this.listingAgents = state.isVisible; }
              })
              .height(44)
              .padding({ left: 15, right: 15 })
              .buttonStyle(ButtonStyleMode.NORMAL)
              .backgroundColor(this.palette.surface)
              .border({ width: 0.5, color: this.palette.border })
              .onClick(() => {
                if (this.herState.busyAgentIds.length === 1 && this.herState.busyAgentIds[0]?.length > 0) {
                  AppStore.instance.pushRoute(createRouteEntry('ProgressAgent', this.herState.busyAgentIds[0]));
                } else {
                  this.listingAgents = true;
                }
              })
            } else {
              Row() {
                this.typingWords()
              }
              .height(44)
              .padding({ left: 15, right: 15 })
              .backgroundColor(this.palette.surface)
              .borderRadius(22)
              .border({ width: 0.5, color: this.palette.border })
            }
            Blank()
          }
          .width('100%')
          .margin({ top: this.typingTopMarginVp() })
        }
      }
      .width('100%')
      .padding({ bottom: this.keyboardHeightVp > 0 ? 32 : 28 })
  }

  @Builder
  renderRoutineSourceHeader(src: HerRoutineSourceDto) {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Row({ space: 5 }) {
        HermeshSymbol({
          name: 'clock',
          sizeVp: 12,
          color: this.palette.inkSecondary,
        })
        Text(src.name)
          .fontSize(12)
          .fontColor(this.palette.inkSecondary)
          .maxLines(1)
        HermeshSymbol({
          name: 'chevron.right',
          sizeVp: 11,
          color: this.palette.inkTertiary,
        })
      }
    }
    .buttonStyle(ButtonStyleMode.TEXTUAL)
    .backgroundColor(Color.Transparent)
    .padding({ left: 2, right: 2, top: 2, bottom: 2 })
    .borderRadius(8)
    .onClick(() => {
      const r: AppRouteEntry = createRouteEntry('RoutineRun', src.routineId, this.herState.machineId);
      r.extra = src.runId;
      AppStore.instance.pushRoute(r);
    })
  }

  @Builder
  renderBubbleActionBar(entry: HerListEntry, own: boolean) {
    if (this.activeActionRowKey === entry.item.key && (entry.item.channel?.text ?? entry.item.text).trim().length > 0) {
      Row({ space: 2 }) {
        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Row({ space: 5 }) {
            HermeshSymbol({
              name: 'arrowshape.turn.up.left',
              sizeVp: 13,
              color: this.palette.inkSecondary,
            })
            Text(L('Reply'))
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.ink)
          }
        }
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .backgroundColor(Color.Transparent)
        .height(28)
        .padding({ left: 9, right: 9 })
        .borderRadius(14)
        .onClick(() => {
          this.stageQuoteFromRow(entry.item.key, own, (entry.item.channel?.text ?? entry.item.text), '', false);
        })

        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Row({ space: 5 }) {
            HermeshSymbol({
              name: 'highlighter',
              sizeVp: 13,
              color: this.palette.mark,
            })
            Text(L('Mark'))
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.ink)
          }
        }
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .backgroundColor(Color.Transparent)
        .height(28)
        .padding({ left: 9, right: 9 })
        .borderRadius(14)
        .onClick(() => {
          this.stageQuoteFromRow(entry.item.key, own, (entry.item.channel?.text ?? entry.item.text), '', true);
        })

        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Row({ space: 5 }) {
            HermeshSymbol({
              name: 'doc.on.doc',
              sizeVp: 13,
              color: this.palette.inkSecondary,
            })
            Text(L('Copy'))
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.ink)
          }
        }
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .backgroundColor(Color.Transparent)
        .height(28)
        .padding({ left: 9, right: 9 })
        .borderRadius(14)
        .onClick(() => {
          this.activeActionRowKey = '';
          copyTextToClipboard(entry.item.channel?.text ?? entry.item.text);
          AppStore.instance.showToast(L('Copied'));
        })
      }
      .padding({ left: 4, right: 4, top: 2, bottom: 2 })
      .backgroundColor(this.palette.surface)
      .borderRadius(16)
      .border({ width: 0.5, color: this.palette.border })
      .shadow(
        this.palette.isDark
          ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
          : {
              radius: 10,
              color: this.palette.shadowCard,
              offsetX: 0,
              offsetY: 3,
            }
      )
    }
  }

  @Builder
  renderConversationRow(entry: HerListEntry) {
    Column({ space: 4 }) {
      if (entry.item.timeText.length > 0) {
        Row() {
          Text(entry.item.timeText)
            .fontSize(11.5)
            .fontColor(this.palette.inkTertiary)
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .padding({ top: 4, bottom: 6 })
        .justifyContent(FlexAlign.Center)
      }

      if (entry.item.routineSource !== null) {
        ForEach([entry.item.routineSource], (card: HerRoutineSourceDto) => {
          this.renderRoutineSourceHeader(card)
        })
      }

      if (entry.item.kind === 'user' || entry.item.kind === 'waiting' || entry.item.kind === 'sending') {
        this.renderOwnerBubbleRow(entry)
      } else if (entry.item.kind === 'bot') {
        this.renderBotMarkdownRow(entry)
      } else if (entry.item.kind === 'attachment') {
        this.renderAttachmentRow(entry)
      } else if (entry.item.kind === 'question') {
        this.renderQuestionRow(entry)
      } else if (entry.item.kind === 'card') {
        Column({ space: 6 }) {
          if (entry.item.text.length > 0) {
            this.renderBotMarkdownRow(entry)
          }
          if (entry.item.secureCard !== null) {
            HerSecureCardView({
              card: entry.item.secureCard,
              machineName: this.herState.machineName,
              convOnline: this.isHerConvOnline(),
              backgroundEpoch: this.backgroundEpoch,
              palette: this.palette,
            })
          } else {
            Row({ space: 8 }) {
              HermeshSymbol({
                name: 'lock.fill',
                sizeVp: 14,
                color: this.palette.inkSecondary,
              })
              Text(L('Update Hermesh to answer this request'))
                .fontSize(13)
                .fontColor(this.palette.inkSecondary)
                .layoutWeight(1)
            }
            .width('100%')
            .padding({ left: 12, right: 12, top: 10, bottom: 10 })
            .backgroundColor(this.palette.surface)
            .borderRadius(14)
            .border({ width: 0.5, color: this.palette.border })
          }
        }
        .width('100%')
        .padding({ right: 20 })
      } else if (entry.item.kind === 'session' && entry.item.delegatedSession !== null) {
        ForEach([entry.item.delegatedSession], (card: HerDelegatedSessionCardDto) => {
          this.renderDelegatedSessionRow(card, entry.item.key)
        })
      } else if (entry.item.kind === 'work' && entry.item.workSummaryCard !== null) {
        ForEach([entry.item.workSummaryCard], (card: HerTeamWorkCardDto) => {
          this.renderTeamWorkRow(card)
        })
      } else if (entry.item.kind === 'routine' && entry.item.routineEvent !== null) {
        ForEach([entry.item.routineEvent], (card: HerRoutineEventDto) => {
          this.renderRoutineEventRow(card)
        })
      } else if (entry.item.kind === 'failure') {
        this.renderFailureRow(entry)
      }
    }
    .width('100%')
    .margin({ top: this.rowTopMargin(entry.index) })
    .padding(this.highlightedRowKey === entry.item.key && entry.item.kind !== 'session' ? 4 : 0)
    .backgroundColor(
      this.highlightedRowKey === entry.item.key && entry.item.kind !== 'session'
        ? '#33FBBF24'
        : 'transparent'
    )
    .borderRadius(16)
    .alignItems(
      entry.item.kind === 'user' || entry.item.kind === 'waiting' || entry.item.kind === 'sending'
        ? HorizontalAlign.End
        : HorizontalAlign.Start
    )
  }

  // Bound preview work even for large pastes and never split a surrogate pair.
  private messagePreview(text: string): string {
    if (text.length <= 3000) return '';
    let end = 0;
    for (let count = 0; count < 3000 && end < text.length; count++) {
      end += (text.codePointAt(end) ?? 0) > 0xffff ? 2 : 1;
    }
    return end < text.length ? text.slice(0, end) + '…' : '';
  }

  @Builder
  renderOwnerText(entry: HerListEntry, text: string, preview: string) {
    CollapsibleBubbleText({
      expanded: preview.length === 0 &&
        this.expandedMessages.includes(entry.item.key),
      showAll: preview.length > 0,
      fadeColor: this.palette.bubble,
      foreground: this.palette.bubbleText,
      accent: '#E6FFFFFF',
      menu: this.ownerSelectionMenu(entry.item, preview.length > 0 ? preview : text, true),
      onToggle: () => {
        if (preview.length > 0) {
          this.fullMessageRow = entry.item;
          this.fullMessage = text;
          return;
        }
        this.followEnd = false;
        this.expandedMessages = this.expandedMessages.includes(entry.item.key) ?
          this.expandedMessages.filter((key: string) => key !== entry.item.key) : this.expandedMessages.concat([entry.item.key]);
      },
    }) {
      if (preview.length > 0) {
        Span(preview)
      } else if (this.splitOwnerHighlights(text, entry.item.key).length > 0) {
        ForEach(this.splitOwnerHighlights(text, entry.item.key), (seg: HerSkillSegmentDto) => {
          Span(seg.text)
            .fontColor(seg.skill === 'mark' ? '#FEF08A' : this.palette.bubbleText)
            .decoration({
              type: seg.skill === 'mark' ? TextDecorationType.Underline : TextDecorationType.None,
              color: '#FACC15',
            })
        })
      } else if (entry.item.channel === null && entry.item.segments.length > 0) {
        ForEach(entry.item.segments, (seg: HerSkillSegmentDto) => {
          Span(seg.text)
            .fontColor(seg.skill.length > 0 ? '#FEF08A' : this.palette.bubbleText)
            .fontFamily(seg.skill.length > 0 ? 'monospace' : 'sans-serif')
            .fontWeight(seg.skill.length > 0 ? FontWeight.Bold : FontWeight.Regular)
        })
      } else {
        Span(text)
      }
    }
  }

  @Builder
  renderOwnerBubbleRow(entry: HerListEntry) {
    Column({ space: 6 }) {
      // Inline raster images sent by owner
      if (entry.item.images.length > 0) {
        Row({ space: 6 }) {
          ForEach(
            entry.item.images,
            (img: HerInlineImageDto, idx: number) => {
              Image(`data:${img.mimeType.length > 0 ? img.mimeType : 'image/jpeg'};base64,${img.base64Data}`)
                .width(76)
                .height(76)
                .borderRadius(12)
                .objectFit(ImageFit.Cover)
                .onClick(() => {
                  this.openHerImages(entry.item.images, idx);
                })
            },
            (_img: HerInlineImageDto, idx: number) => `${entry.item.key}-img-${idx}`
          )
        }
      }

      // Attached file chips sent by owner
      if (entry.item.files.length > 0) {
        Row({ space: 6 }) {
          ForEach(
            entry.item.files,
            (f: HerAttachmentFileDto, idx: number) => {
              Button({ type: ButtonType.Normal, stateEffect: true }) {
                Row({ space: 5 }) {
                  HermeshSymbol({
                    name: 'doc',
                    sizeVp: 13,
                    color: this.palette.inkSecondary,
                  })
                  Text(f.name)
                    .fontSize(12.5)
                    .fontColor(this.palette.ink)
                    .maxLines(1)
                }
              }
              .padding({ left: 10, right: 12, top: 6, bottom: 6 })
              .buttonStyle(ButtonStyleMode.NORMAL)
              .backgroundColor(this.palette.surfaceElevated)
              .borderRadius(14)
              .constraintSize({ maxWidth: 220 })
              .onClick(() => {
                this.downloadAndPreviewFile(f);
              })
            },
            (f: HerAttachmentFileDto, idx: number) => `${entry.item.key}-uf-${idx}-${f.name}`
          )
        }
      }

      // A message a channel (Feishu/Telegram/WeChat) brought: who asked and where above the bubble.
      if (entry.item.channel !== null) {
        Row({ space: 6 }) {
          Text(entry.item.channel.from)
            .fontSize(12)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.ink)
          Text(entry.item.channel.place)
            .fontSize(12)
            .fontColor(this.palette.inkSecondary)
            .maxLines(1)
        }
        .constraintSize({ maxWidth: '84%' })
        .justifyContent(FlexAlign.End)
      }

      // Signature brand-blue user bubble (`this.palette.bubble`) with `#29FFFFFF` translucent quoted blocks
      if (entry.item.text.length > 0 || entry.item.replies.length > 0 || entry.item.channel !== null) {
        Column({ space: 6 }) {
          ForEach(
            entry.item.replies,
            (q: HerReplyQuoteDto, qIdx: number) => {
              if (!q.mark && !q.partial) {
                Button({ type: ButtonType.Normal, stateEffect: true }) {
                  Row({ space: 6 }) {
                    HermeshSymbol({
                      name: 'arrowshape.turn.up.left',
                      sizeVp: 11.5,
                      color: '#E0E7FF',
                    })
                    Text(q.own ? L('You') : this.herState.botName)
                      .fontSize(12)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.palette.bubbleText)
                    Text(q.text)
                      .fontSize(12)
                      .fontColor('#D9FFFFFF')
                      .maxLines(1)
                      .layoutWeight(1)
                  }
                  .width('100%')
                }
                .width('100%')
                .padding({ left: 8, right: 8, top: 5, bottom: 5 })
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor('#29FFFFFF')
                .borderRadius(10)
                .onClick(() => {
                  if (q.ref.length > 0) {
                    this.scrollToRowKey(q.ref);
                  }
                })
              } else {
                Row({ space: 7 }) {
                  Column()
                    .width(2.5)
                    .height(30)
                    .borderRadius(1.5)
                    .backgroundColor(q.mark ? '#FBBF24' : '#FFFFFF')
                  Column({ space: 2 }) {
                    Text(q.own ? L('You') : this.herState.botName)
                      .fontSize(11)
                      .fontWeight(FontWeight.Bold)
                      .fontColor('#E0E7FF')
                    Text(q.text)
                      .fontSize(12)
                      .fontColor('#F3F6FF')
                      .maxLines(2)
                    if (q.note.length > 0) {
                      Text(q.note)
                        .fontSize(11.5)
                        .fontColor(this.palette.bubbleText)
                    }
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)
                }
                .width('100%')
                .padding({ left: 8, right: 8, top: 6, bottom: 6 })
                .backgroundColor('#29FFFFFF')
                .borderRadius(10)
                .onClick(() => {
                  if (q.ref.length > 0) {
                    this.scrollToRowKey(q.ref);
                  }
                })
              }
            },
            (_q: HerReplyQuoteDto, qIdx: number) => `${entry.item.key}-rq-${qIdx}`
          )

          if ((entry.item.channel?.text ?? entry.item.text).length > 0) {
            this.renderOwnerText(entry, entry.item.channel?.text ?? entry.item.text,
              this.messagePreview(entry.item.channel?.text ?? entry.item.text))
          }
        }
        .padding({ left: 14, right: 14, top: 9, bottom: 9 })
        .backgroundColor(this.palette.bubble)
        .borderRadius(18)
        .clip(true)
        .opacity(entry.item.kind === 'waiting' || entry.item.kind === 'sending' || entry.item.queued ? 0.64 : 1.0)
        .constraintSize({ maxWidth: '84%' })
        .alignItems(HorizontalAlign.Start)
        .onClick(() => {
          if ((entry.item.channel !== null ? entry.item.channel.text : entry.item.text).trim().length > 0) {
            this.toggleBubbleActionBar(entry.item.key);
          }
        })
        .gesture(
          GestureGroup(
            GestureMode.Exclusive,
            LongPressGesture().onAction(() => {
              if ((entry.item.channel !== null ? entry.item.channel.text : entry.item.text).trim().length > 0) {
                this.activeActionRowKey = entry.item.key;
              }
            }),
            PanGesture({ fingers: 1, direction: PanDirection.Left, distance: 40 })
              .onActionStart(() => { if ((entry.item.channel?.text ?? entry.item.text).trim().length > 0) triggerHaptic('armed'); })
              .onActionEnd((ev: GestureEvent) => {
                if (ev.offsetX < -30) {
                  const text = entry.item.channel !== null ? entry.item.channel.text : entry.item.text;
                  if (text.trim().length > 0) {
                    this.stageQuoteFromRow(entry.item.key, true, text, '', false);
                  }
                }
              })
          )
        )

        this.renderBubbleActionBar(entry, true)

        if (entry.item.channel !== null && entry.item.channel.background.length > 0) {
          Column({ space: 4 }) {
            Row({ space: 4 }) {
              Text(L('Earlier Messages in the Group'))
                .fontSize(12)
                .fontColor(this.palette.inkSecondary)
              HermeshSymbol({
                name: this.channelBackgroundOpen.includes(entry.item.key) ? 'chevron.up' : 'chevron.down',
                sizeVp: 11,
                color: this.palette.inkSecondary,
              })
            }
            .onClick(() => {
              this.channelBackgroundOpen = this.channelBackgroundOpen.includes(entry.item.key)
                ? this.channelBackgroundOpen.filter((key: string) => key !== entry.item.key)
                : this.channelBackgroundOpen.concat([entry.item.key]);
            })

            if (this.channelBackgroundOpen.includes(entry.item.key)) {
              Text(entry.item.channel.background)
                .fontSize(12.5)
                .lineHeight(18)
                .fontColor(this.palette.inkSecondary)
                .copyOption(CopyOptions.LocalDevice)
            }
          }
          .alignItems(HorizontalAlign.Start)
          .constraintSize({ maxWidth: 320 })
        }
      }

      // Outbox status line for `waiting` & `sending`
      if (entry.item.kind === 'waiting') {
        Row({ space: 8 }) {
          if (entry.item.deliveryError.length > 0 && entry.item.deliveryError !== 'offline') {
            HermeshSymbol({
              name: 'exclamationmark.triangle',
              sizeVp: 12,
              color: this.palette.inkTertiary,
            })
          }
          Text(
            entry.item.deliveryError.length === 0 || entry.item.deliveryError === 'offline'
              ? herL('Delivered when %@ is back', this.herState.machineName)
              : herL('Not delivered: %@', entry.item.deliveryError)
          )
            .fontSize(11.5)
            .fontColor(this.palette.inkTertiary)
            .maxLines(2)

          Text(L('Discard'))
            .fontSize(11.5)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.inkSecondary)
            .onClick(() => {
              const eng = AppStore.instance.getEngine();
              if (eng !== null) {
                eng.her.discardWaiting(entry.item.key);
              }
            })
        }
      } else if (entry.item.kind === 'sending') {
        Row({ space: 8 }) {
          if (entry.item.deliveryError.length > 0) {
            HermeshSymbol({
              name: 'exclamationmark.triangle',
              sizeVp: 12,
              color: this.palette.danger,
            })
            Text(herL('Not delivered: %@', entry.item.deliveryError))
              .fontSize(11.5)
              .fontColor(this.palette.danger)
              .maxLines(2)
            Text(L('Try Again'))
              .fontSize(11.5)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.inkSecondary)
              .onClick(() => {
                this.retryFailedHerRow(entry.item.key);
              })
            Text(L('Edit'))
              .fontSize(11.5)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.inkSecondary)
              .onClick(() => {
                this.editFailedHerRow(entry.item.key);
              })
            Text(L('Discard'))
              .fontSize(11.5)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.inkSecondary)
              .onClick(() => {
                const eng = AppStore.instance.getEngine();
                if (eng !== null) {
                  eng.her.discardWaiting(entry.item.key);
                }
              })
          } else {
            Text(L('Sending…'))
              .fontSize(11.5)
              .fontColor(this.palette.inkTertiary)
          }
        }
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.End)
  }

  @Builder
  renderBotMarkdownRow(entry: HerListEntry) {
    Column({ space: 5 }) {
      Column() {
        Column() {
          MarkdownView({
            markdown: entry.item.text,
            streaming: false,
            palette: this.palette,
            onOpenFileRef: (path: string, _line: number | null, _endLine?: number | null) => {
              this.openInlineFileRef(path);
            },
            onQuoteReply: (selectedText: string, annotate: boolean) => {
              this.stageQuoteFromRow(entry.item.key, false, entry.item.text, selectedText, annotate);
            },
          })
        }
        .constraintSize({ maxWidth: '100%' })
        .padding({ left: 14, right: 14, top: 10, bottom: 10 })
        .backgroundColor(this.palette.surface)
        .borderRadius(18)
        .clip(true)
        .border({ width: 0.5, color: this.palette.border })
        .alignItems(HorizontalAlign.Start)
        .onClick(() => {
          if (entry.item.text.trim().length > 0) {
            this.toggleBubbleActionBar(entry.item.key);
          }
        })
      }
      .width('100%')
      .padding({ right: 28 })
      .alignItems(HorizontalAlign.Start)
      .gesture(
        GestureGroup(
          GestureMode.Exclusive,
          LongPressGesture().onAction(() => {
            if (entry.item.text.trim().length > 0) {
              this.activeActionRowKey = entry.item.key;
            }
          }),
          PanGesture({ fingers: 1, direction: PanDirection.Left, distance: 40 })
            .onActionStart(() => { if (entry.item.text.trim().length > 0) triggerHaptic('armed'); })
            .onActionEnd((ev: GestureEvent) => {
              if (ev.offsetX < -30 && entry.item.text.trim().length > 0) {
                this.stageQuoteFromRow(entry.item.key, false, entry.item.text, '', false);
              }
            })
        )
      )

      this.renderBubbleActionBar(entry, false)
    }
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  renderAttachmentRow(entry: HerListEntry) {
    Column({ space: 8 }) {
      if (entry.item.text.length > 0) {
        this.renderBotMarkdownRow(entry)
      }

      if (entry.item.images.length > 0) {
        ForEach(
          entry.item.images,
          (img: HerInlineImageDto, idx: number) => {
            Image(`data:${img.mimeType.length > 0 ? img.mimeType : 'image/png'};base64,${img.base64Data}`)
              .width(248)
              .constraintSize({ maxHeight: 300 })
              .borderRadius(18)
              .objectFit(ImageFit.Contain)
              .border({ width: 0.5, color: this.palette.border })
              .onClick(() => {
                this.openHerImages(entry.item.images, idx);
              })
          },
          (_img: HerInlineImageDto, idx: number) => `${entry.item.key}-aimg-${idx}`
        )
      }

      if (entry.item.files.length > 0) {
        Column() {
          ForEach(
            entry.item.files,
            (file: HerAttachmentFileDto, idx: number) => {
              Column() {
                if (idx > 0) {
                  Divider()
                    .color(this.palette.borderSubtle)
                    .strokeWidth(0.5)
                    .margin({ left: 56 })
                }

                Row({ space: 10 }) {
                  Row() {
                    SessionFileIconView({
                      name: file.name,
                      isDir: false,
                      sizeVp: 20,
                      isDark: this.palette.isDark,
                    })
                  }
                  .width(34)
                  .height(40)
                  .borderRadius(8)
                  .backgroundColor(this.palette.surfaceElevated)
                  .justifyContent(FlexAlign.Center)

                  Column({ space: 2 }) {
                    Text(file.name)
                      .fontSize(14)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.palette.ink)
                      .maxLines(1)
                    Text(
                      this.fileReadingPercent(file) > 0
                        ? herL('%@ · Read %lld%%', formatByteCount(file.sizeBytes), this.fileReadingPercent(file))
                        : formatByteCount(file.sizeBytes)
                    )
                      .fontSize(12)
                      .fontColor(this.palette.inkSecondary)
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)
                }
                .width('100%')
                .padding({ left: 12, right: 12, top: 10, bottom: 10 })
                .onClick(() => {
                  this.downloadAndPreviewFile(file);
                })

                if (file.isLiveOfficeDoc) {
                  Button({ type: ButtonType.Normal, stateEffect: true }) {
                    Row({ space: 5 }) {
                      Text(herL('View current document'))
                        .fontSize(13)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.palette.brandAccent)
                    }
                    .width('100%')
                  }
                  .borderRadius(0)
                  .buttonStyle(ButtonStyleMode.TEXTUAL)
                  .backgroundColor(Color.Transparent)
                  .width('100%')
                  .padding({ left: 56, right: 12, top: 0, bottom: 10 })
                  .onClick(() => {
                    this.openLiveOfficeSheet(file);
                  })
                } else if (file.isLiveWorkbook) {
                  Button({ type: ButtonType.Normal, stateEffect: true }) {
                    Row({ space: 5 }) {
                      Text(herL('Open current workbook'))
                        .fontSize(13)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.palette.brandAccent)
                    }
                    .width('100%')
                  }
                  .borderRadius(0)
                  .buttonStyle(ButtonStyleMode.TEXTUAL)
                  .backgroundColor(Color.Transparent)
                  .width('100%')
                  .padding({ left: 56, right: 12, top: 0, bottom: 10 })
                  .onClick(() => {
                    this.openLiveWorkbookSheet(file);
                  })
                }
              }
              .width('100%')
            },
            (file: HerAttachmentFileDto, idx: number) => `${entry.item.key}-af-${idx}-${file.path}`
          )
        }
        .width('90%')
        .backgroundColor(this.palette.surface)
        .borderRadius(18)
        .border({ width: 0.5, color: this.palette.border })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  renderQuestionRow(entry: HerListEntry) {
    Column({ space: 5 }) {
      Column() {
        Column() {
          MarkdownView({
            markdown: entry.item.text,
            streaming: false,
            palette: this.palette,
            onQuoteReply: (selectedText: string, annotate: boolean) => {
              this.stageQuoteFromRow(entry.item.key, false, entry.item.text, selectedText, annotate);
            },
          })
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 10, bottom: 10 })
        .onClick(() => {
          if (entry.item.text.trim().length > 0) {
            this.toggleBubbleActionBar(entry.item.key);
          }
        })
        .gesture(
          GestureGroup(
            GestureMode.Exclusive,
            LongPressGesture().onAction(() => {
              if (entry.item.text.trim().length > 0) {
                this.activeActionRowKey = entry.item.key;
              }
            }),
            PanGesture({ fingers: 1, direction: PanDirection.Left, distance: 40 })
              .onActionStart(() => { if (entry.item.text.trim().length > 0) triggerHaptic('armed'); })
              .onActionEnd((ev: GestureEvent) => {
                if (ev.offsetX < -30 && entry.item.text.trim().length > 0) {
                  this.stageQuoteFromRow(entry.item.key, false, entry.item.text, '', false);
                }
              })
          )
        )

        if (entry.item.questionOpen && entry.item.questionOptions.length > 0) {
          ForEach(
            entry.item.questionOptions,
            (opt: string, oIdx: number) => {
              Column() {
                Divider()
                  .color(this.palette.borderSubtle)
                  .strokeWidth(0.5)
                Row({ space: 8 }) {
                  Text(opt)
                    .fontSize(14.5)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.palette.ink)
                    .layoutWeight(1)
                  HermeshSymbol({
                    name: 'chevron.right',
                    sizeVp: 14,
                    color: this.palette.inkTertiary,
                  })
                }
                .width('100%')
                .padding({ left: 14, right: 14, top: 11, bottom: 11 })
                .enabled(this.quickAnsweringKey.length === 0 && this.herState.convUp)
                .opacity(this.quickAnsweringKey.length === 0 && this.herState.convUp ? 1.0 : this.palette.disabledOpacity)
                .onClick(() => {
                  this.requestQuickQuestion(entry.item.key, opt);
                })
              }
              .width('100%')
            },
            (opt: string, oIdx: number) => `${entry.item.key}-qo-${oIdx}-${opt}`
          )
        }
      }
      .width('90%')
      .backgroundColor(this.palette.surface)
      .borderRadius(18)
      .border({ width: 0.5, color: this.palette.border })

      this.renderBubbleActionBar(entry, false)
    }
    .alignItems(HorizontalAlign.Start)
  }

  private async answerDelegatedQuick(ds: HerDelegatedSessionCardDto, option: string): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.answeringDelegatedKey.length > 0) {
      return;
    }
    this.answeringDelegatedKey = ds.sessionId;
    try {
      await eng.her.answerDelegatedQuestion(ds.sessionId, ds.questionId, ds.questionItemId, option);
    } catch (err) {
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.answeringDelegatedKey = '';
    }
  }

  private requestQuickQuestion(rowKey: string, opt: string): void {
    if (this.quickAnsweringKey.length > 0 || !this.herState.convUp) return;
    this.quickAnsweringKey = rowKey;
    const payload: PendingSendPayload = {
      text: opt,
      options: { localPaths: [], pictures: [], quotes: [] },
      fromComposer: false,
      retryId: '',
      quickQuestion: true,
    };
    // Route through the first-use AI sharing consent; a declined disclosure keeps the answer un-sent.
    this.startSendWithConsent(payload);
  }

  @Builder
  renderDelegatedHeader(ds: HerDelegatedSessionCardDto, rowKey: string) {
    Row({ space: 10 }) {
      if (this.cardQuota?.key === rowKey) {
        Row().width(QUOTA_ITEM_WIDTH).height(CARD_QUOTA_HEIGHT)
      } else {
        AgentLogoView({
          agentId: ds.agent.length > 0 ? ds.agent : ds.agentTitle,
          sizeVp: 32,
          isDark: this.palette.isDark,
        })
      }

      Column({ space: 2 }) {
        Text(ds.title)
          .fontSize(14.5)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.ink)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(`${ds.agentTitle} · ${ds.machine}`)
          .fontSize(12)
          .fontColor(this.palette.inkSecondary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (ds.status === 'running') {
          Row({ space: 6 }) {
            if (ds.currentTool.length > 0) {
              Text(ds.currentTool)
                .fontSize(11.5)
                .fontFamily('monospace')
                .fontColor(this.palette.inkSecondary)
                .layoutWeight(1)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            if (ds.turnStartedAtSec > 0) {
              Text(herTimerClock(this.nowEpochSec - ds.turnStartedAtSec))
                .maxLines(1)
                .fontSize(11.5)
                .fontFamily('monospace')
                .fontColor(this.palette.inkSecondary)
            }
          }
          .width('100%')
        } else if (ds.status === 'done' && ds.filesChanged > 0) {
          Row({ space: 6 }) {
            Text(herL('%lld files', ds.filesChanged))
              .fontSize(12)
              .fontColor(this.palette.inkSecondary)
            Text(`+${ds.insertions}`)
              .fontSize(12)
              .fontFamily('monospace')
              .fontColor(this.palette.success)
            Text(`-${ds.deletions}`)
              .fontSize(12)
              .fontFamily('monospace')
              .fontColor(this.palette.danger)
          }
        } else {
          Text(
            ds.status === 'waiting'
              ? L('Waiting for an answer')
              : ds.status === 'failed'
                ? L('Failed')
                : ds.status === 'running'
                  ? herL('In progress')
                  : L('Done')
          )
            .fontSize(12)
            .fontColor(
              ds.status === 'waiting'
                ? this.palette.indicatorOrange
                : ds.status === 'failed'
                  ? this.palette.danger
                  : ds.status === 'running'
                    ? this.palette.brandAccent
                    : this.palette.inkSecondary
            )
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      if (ds.status === 'waiting') {
        Row().width(9).height(9).borderRadius(5).backgroundColor(this.palette.indicatorOrange)
      } else if (ds.status === 'failed') {
        Row().width(9).height(9).borderRadius(5).backgroundColor(this.palette.danger)
      } else if (ds.status === 'done') {
        HermeshSymbol({
          name: 'checkmark.circle.fill',
          sizeVp: 17,
          color: this.palette.success,
        })
      }
    }
    .width('100%')
    .padding(12)
    .onClick(() => {
      AppStore.instance.openSessionById(ds.sessionId, ds.machineId);
    })
  }

  @Builder
  renderDelegatedSessionRow(ds: HerDelegatedSessionCardDto, rowKey: string) {
    Column({ space: 0 }) {
      // Sibling hit targets keep quota taps out of the session header's click handler.
      Stack({ alignContent: Alignment.Start }) {
        this.renderDelegatedHeader(ds, rowKey)
        if (this.cardQuota?.key === rowKey) {
          AgentQuotaIcon({
            palette: this.palette,
            card: true,
            item: this.cardQuota!.item,
          })
          .margin({ left: 12 })
        }
      }
      .width('100%')

      if (ds.status === 'waiting' && (ds.questionText.length > 0 || ds.quickOptions.length > 0)) {
        Column({ space: 8 }) {
          if (ds.questionText.length > 0) {
            Text(ds.questionText)
              .fontSize(13.5)
              .lineHeight(19)
              .fontColor(this.palette.ink)
              .maxLines(2)
              .width('100%')
          }
          if (ds.quickOptions.length > 0) {
            Row({ space: 8 }) {
              ForEach(
                ds.quickOptions,
                (opt: string) => {
                  Button(opt)
                    .layoutWeight(1)
                    .height(34)
                    .fontSize(12.5)
                    .fontWeight(FontWeight.Medium)
                    .enabled(this.answeringDelegatedKey !== ds.sessionId)
                    .buttonStyle(ButtonStyleMode.NORMAL)
                    .backgroundColor(this.palette.surfaceElevated)
                    .fontColor(this.palette.ink)
                    .borderRadius(17)
                    .onClick(() => {
                      this.answerDelegatedQuick(ds, opt);
                    })
                },
                (opt: string) => `${rowKey}-dq-${opt}`
              )
            }
            .width('100%')
          } else {
            Row({ space: 3 }) {
              Text(L('Open to Answer'))
                .fontSize(13.5)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.accentText)
              HermeshSymbol({
                name: 'chevron.right',
                sizeVp: 12,
                color: this.palette.accentText,
              })
            }
            .onClick(() => {
              AppStore.instance.openSessionById(ds.sessionId, ds.machineId);
            })
          }
        }
        .width('100%')
        .padding({ left: 52, right: 12, bottom: 12 })
        .alignItems(HorizontalAlign.Start)
      }
    }
    .width('90%')
    .backgroundColor(this.palette.surface)
    .borderRadius(18)
    .border({
      width: this.highlightedRowKey === rowKey ? 2 : 0.5,
      color: this.highlightedRowKey === rowKey ? this.palette.brandAccent : this.palette.border,
    })
  }

  @Builder
  renderTeamWorkRow(work: HerTeamWorkCardDto) {
    Column({ space: 10 }) {
      Row({ space: 6 }) {
        Text(`${work.sessions}`)
          .fontSize(30)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.ink)
        Text(work.days === 1 ? herL('sessions today') : herL('sessions in %lld days', work.days))
          .fontSize(14)
          .fontColor(this.palette.inkSecondary)
          .margin({ top: 8 })
        Blank()
        HermeshSymbol({
          name: 'chevron.right',
          sizeVp: 14,
          color: this.palette.inkTertiary,
        })
      }
      .width('100%')

      Text(herL('Done %@ · %lld turns · %@ tokens', `${work.done}`, work.turns, work.tokensLabel))
        .fontSize(12)
        .fontColor(this.palette.inkSecondary)

      if (work.buckets.length > 0) {
        Row({ space: 2 }) {
          ForEach(
            work.buckets,
            (val: number, bIdx: number) => {
              Column() {
                Blank()
                Row()
                  .width('100%')
                  .height(Math.max(3, Math.round((val / this.maxWorkBucket(work)) * 32)))
                  .borderRadius(2)
                  .backgroundColor(val > 0 ? this.palette.inkSecondary : this.palette.borderSubtle)
              }
              .layoutWeight(1)
              .height(32)
            },
            (_v: number, bIdx: number) => `wb-${bIdx}`
          )
        }
        .width('100%')
        .height(32)
      }

      if (work.topSenders.length > 0) {
        Row({ space: 12 }) {
          ForEach(
            work.topSenders,
            (g: HerWorkGroupDto, sIdx: number) => {
              Row({ space: 5 }) {
                HermeshSymbol({
                  name: 'person.crop.circle.fill',
                  sizeVp: 16,
                  color: this.palette.inkSecondary,
                })
                Text(`${g.title} ${g.sessions}`)
                  .fontSize(12)
                  .fontColor(this.palette.inkSecondary)
                  .maxLines(1)
              }
            },
            (g: HerWorkGroupDto, sIdx: number) => `ws-${sIdx}-${g.id}-${g.sessions}`
          )
        }
      }
      if (work.topAgents.length > 0) {
        Row({ space: 12 }) {
          ForEach(
            work.topAgents,
            (ag: HerWorkGroupDto, aIdx: number) => {
              Row({ space: 5 }) {
                AgentLogoView({
                  agentId: ag.id,
                  sizeVp: 16,
                  isDark: this.palette.isDark,
                })
                Text(`${ag.title} ${ag.sessions}`)
                  .fontSize(12)
                  .fontColor(this.palette.inkSecondary)
                  .maxLines(1)
              }
            },
            (ag: HerWorkGroupDto, aIdx: number) => `wa-${aIdx}-${ag.id}-${ag.sessions}`
          )
        }
      }
    }
    .width('90%')
    .padding(14)
    .backgroundColor(this.palette.surface)
    .borderRadius(18)
    .border({ width: 0.5, color: this.palette.border })
    .alignItems(HorizontalAlign.Start)
    .onClick(() => {
      AppStore.instance.openSheet(createSheetEntry('UsageLimits'));
    })
  }

  @Builder
  renderRoutineEventRow(ev: HerRoutineEventDto) {
    Row() {
      Row({ space: 6 }) {
        HermeshSymbol({
          name: 'clock',
          sizeVp: 13,
          color: this.palette.inkSecondary,
        })
        Text(this.routineEventText(ev))
          .fontSize(12.5)
          .fontColor(this.palette.inkSecondary)
          .maxLines(2)
        HermeshSymbol({
          name: 'chevron.right',
          sizeVp: 11,
          color: this.palette.inkTertiary,
        })
      }
      .padding({ left: 12, right: 12, top: 7, bottom: 7 })
      .backgroundColor(this.palette.surfaceElevated)
      .borderRadius(16)
      .onClick(() => {
        if (ev.action === 'delete') {
          AppStore.instance.pushRoute(createRouteEntry('Routines'));
        } else {
          AppStore.instance.pushRoute(createRouteEntry('Routine', ev.routineId));
        }
      })
    }
    .width('100%')
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  renderFailureRow(entry: HerListEntry) {
    Column({ space: 4 }) {
      Text(L('This task didn’t finish'))
        .fontSize(13.5)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.palette.danger)
      if (entry.item.failureMessage.length > 0) {
        Text(entry.item.failureMessage)
          .fontSize(12.5)
          .fontColor(this.palette.inkSecondary)
      }
    }
    .width('90%')
    .padding(12)
    .backgroundColor(this.palette.dangerSoft)
    .borderRadius(14)
    .alignItems(HorizontalAlign.Start)
  }

  // --- Multi-Environment Switcher Bar ---

  @Builder
  renderEnvironmentSwitcherBar() {
    Row({ space: 8 }) {
      Button({ type: ButtonType.Capsule, stateEffect: true }) {
        Row({ space: 6 }) {
          EnvironmentBadgeView({
            platform: this.machinePlatformForId(this.herState.machineId),
            machineName: this.herState.machineName,
            online: this.herState.statusPhase !== 'offline',
            sizeVp: 18,
            tiled: false,
            showDot: true,
            isDark: this.palette.isDark,
          })
          Text(this.herState.machineName)
            .fontSize(12.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.herState.statusPhase === 'offline' ? this.palette.inkSecondary : this.palette.ink)
            .maxLines(1)
          HermeshSymbol({
            name: 'chevron.down',
            sizeVp: 11,
            color: this.palette.inkTertiary,
            strokeWidth: 2.0,
          })
        }
      }
      .height(32)
      .padding({ left: 10, right: 10 })
      .buttonStyle(ButtonStyleMode.NORMAL)
      .backgroundColor(this.palette.surfaceElevated)
      .opacity(this.followEnd || this.envPickerOpen ? 1 : 0.4)
      .onClick(() => {
        this.envPickerOpen = !this.envPickerOpen;
      })
      .bindPopup(this.envPickerOpen, {
        builder: () => {
          this.renderEnvPickerPopup();
        },
        placement: Placement.TopLeft,
        popupColor: this.palette.surface,
        backgroundBlurStyle: BlurStyle.NONE,
        enableArrow: false,
        mask: true,
        autoCancel: true,
        radius: 18,
        targetSpace: 8,
        shadow: this.palette.isDark
          ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
          : { radius: 22, color: 'rgba(0, 0, 0, 0.20)', offsetX: 0, offsetY: 6 },
        onStateChange: (e) => {
          if (!e.isVisible && this.envPickerOpen) {
            this.envPickerOpen = false;
          }
        },
      })

      this.renderUnreadElsewhereChip()
      Blank()
    }
    .width('100%')
    .padding({ left: 16, right: 16, bottom: 8 })
  }

  @Builder
  renderUnreadElsewhereChip() {
    if (this.unreadOtherMachine() !== null) {
      Button({ type: ButtonType.Capsule, stateEffect: true }) {
        Row({ space: 6 }) {
          EnvironmentBadgeView({
            platform: this.machinePlatformForId(this.unreadOtherMachine()?.machineId ?? ''),
            machineName: this.unreadOtherMachine()?.machineName ?? '',
            online: this.unreadOtherMachine()?.online ?? true,
            sizeVp: 16,
            tiled: false,
            showDot: true,
            isDark: this.palette.isDark,
          })
          Text(
            L(
              '%lld unread on %@',
              this.unreadOtherMachine()?.unreadCount ?? 0,
              this.unreadOtherMachine()?.machineName ?? ''
            )
          )
            .fontSize(12)
            .fontColor(this.palette.inkSecondary)
            .maxLines(1)
        }
      }
      .height(30)
      .padding({ left: 10, right: 10 })
      .buttonStyle(ButtonStyleMode.NORMAL)
      .backgroundColor(this.palette.surfaceElevated)
      .onClick(() => {
        const other = this.unreadOtherMachine();
        const eng = AppStore.instance.getEngine();
        if (eng !== null && other !== null) {
          eng.her.selectMachine(other.machineId);
        }
      })
    }
  }

  // --- `HerApprovalPanel` ---

  @Builder
  renderApprovalPanel() {
    if (this.herState.pendingApproval !== null) {
      Column() {
        Column({ space: 10 }) {
          Row({ space: 8 }) {
            HermeshMarkView({
              sizeVp: 20,
              isDark: this.palette.isDark,
            })
            if (this.herState.pendingApproval.waiting > 1) {
              Text(herL('1 of %lld', this.herState.pendingApproval.waiting)).fontSize(12).fontColor(this.palette.inkSecondary)
            }
            Text(this.herState.pendingApproval.question)
              .fontSize(14.5)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.ink)
              .layoutWeight(1)
              .maxLines(2)
          }
          .width('100%')

          if (this.herState.pendingApproval.agentName.length > 0) {
            Text(herL('Sub-agent · %@', this.herState.pendingApproval.agentName))
              .fontSize(12)
              .fontColor(this.palette.inkSecondary)
              .width('100%')
          }

          if (this.herState.pendingApproval.reason.length > 0) {
            Text(this.herState.pendingApproval.reason)
              .fontSize(12.5)
              .lineHeight(18)
              .fontColor(this.palette.inkSecondary)
              .width('100%')
          }

          // Preview box (command / diff / content / args — never monospace for 'args' prose or more-lines summary)
          Scroll() {
            Column({ space: 3 }) {
              if (this.herState.pendingApproval.previewKind === 'diff') {
                ForEach(
                  this.herState.pendingApproval.diffLines,
                  (dl: HerApprovalDiffLineDto, dIdx: number) => {
                    Text(`${dl.sign} ${dl.text}`)
                      .fontSize(12)
                      .fontFamily('monospace')
                      .fontColor(
                        dl.sign === '+'
                          ? this.palette.diffAddFg
                          : dl.sign === '-'
                            ? this.palette.diffDelFg
                            : this.palette.ink
                      )
                  },
                  (_dl: HerApprovalDiffLineDto, dIdx: number) => `ap-dl-${dIdx}`
                )
              } else if (this.herState.pendingApproval.previewText.length > 0) {
                Text(this.herState.pendingApproval.previewText)
                  .fontSize(this.herState.pendingApproval.previewKind === 'args' ? 13 : 12)
                  .lineHeight(this.herState.pendingApproval.previewKind === 'args' ? 19 : 17)
                  .fontFamily(this.herState.pendingApproval.previewKind === 'args' ? 'sans-serif' : 'monospace')
                  .fontColor(this.palette.ink)
                  .copyOption(CopyOptions.LocalDevice)
              }
              if (this.herState.pendingApproval.moreLines > 0) {
                Text(L('%lld more lines', this.herState.pendingApproval.moreLines))
                  .fontSize(11.5)
                  .fontColor(this.palette.inkTertiary)
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
          .align(Alignment.Top)
          .width('100%')
          .constraintSize({ maxHeight: 136 })
          .padding({ left: 11, right: 11, top: 9, bottom: 9 })
          .backgroundColor(this.palette.surfaceCode)
          .borderRadius(14)
          .border({ width: 0.5, color: this.palette.border })

          // Native CapsuleSegmentButtonV2 scope selector — hidden when only `[Once]` is available
          if (this.approvalScopeCount(this.herState.pendingApproval) > 1) {
            HermeshSegmentControl({
              labels: this.herApprovalScopeLabels(this.herState.pendingApproval),
              selectedIndex: Math.max(
                0,
                this.herApprovalScopeIds(this.herState.pendingApproval).indexOf(
                  this.effectiveApprovalScope(this.herState.pendingApproval)
                )
              ),
              palette: this.palette,
              compact: true,
              onSelect: (idx: number) => {
                const ap = this.herState.pendingApproval;
                if (ap === null) return;
                const ids = this.herApprovalScopeIds(ap);
                if (idx >= 0 && idx < ids.length) {
                  this.approvalScope = ids[idx];
                }
              },
            })
              .width('100%')

            Text(
              this.approvalScopeHint(
                this.herState.pendingApproval,
                this.effectiveApprovalScope(this.herState.pendingApproval)
              )
            )
              .fontSize(11.5)
              .lineHeight(16)
              .fontColor(
                this.effectiveApprovalScope(this.herState.pendingApproval) === 'fullAccess'
                  ? this.palette.indicatorOrange
                  : this.palette.inkSecondary
              )
              .width('100%')
              .padding({ left: 2, right: 2 })
          }

          // Live Browser Takeover button when `canOpenLiveBrowser`
          if (this.herState.pendingApproval.canOpenLiveBrowser) {
            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Row({ space: 6 }) {
                HermeshSymbol({
                  name: 'globe',
                  sizeVp: 16,
                  color: this.palette.ink,
                })
                Text(herL('Open Remote Page'))
                  .fontSize(13.5)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.ink)
              }
              .justifyContent(FlexAlign.Center)
            }
            .width('100%')
            .height(40)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surfaceElevated)
            .borderRadius(14)
            .border({ width: 0.5, color: this.palette.border })
            .onClick(() => {
              const ap = this.herState.pendingApproval;
              if (ap === null) return;
              const r: AppRouteEntry = createRouteEntry('HerBrowser', ap.liveBrowserTab, this.herState.machineId);
              r.extra = 'live';
              r.path = ap.question;
              AppStore.instance.pushRoute(r);
            })
          }

          Button({ type: ButtonType.Capsule, stateEffect: true }) {
            Row({ space: 6 }) {
              if (this.effectiveApprovalScope(this.herState.pendingApproval) === 'fullAccess') {
                HermeshSymbol({
                  name: 'bolt.fill',
                  sizeVp: 15,
                  color: this.palette.fixedLight,
                })
              }
              Text(this.approvalPrimaryLabel(this.effectiveApprovalScope(this.herState.pendingApproval)))
                .fontSize(14.5)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.fixed_light_content'))
            }
            .justifyContent(FlexAlign.Center)
          }
          .width('100%')
          .height(44)
          .enabled(!this.approvalSubmitting && this.isHerConvOnline())
          .opacity(this.approvalSubmitting || !this.isHerConvOnline() ? 0.5 : 1.0)
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(
            this.effectiveApprovalScope(this.herState.pendingApproval) === 'fullAccess'
              ? this.palette.indicatorOrange
              : this.palette.brandAccent
          )
          .onClick(() => {
            const ap = this.herState.pendingApproval;
            if (ap !== null && !this.approvalSubmitting) {
              this.submitApprovalDecision(this.effectiveApprovalScope(ap));
            }
          })

          Button({ type: ButtonType.Capsule, stateEffect: true }) {
            Text(L('Deny'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.danger)
          }
          .width('100%')
          .height(34)
          .buttonStyle(ButtonStyleMode.TEXTUAL)
          .backgroundColor(Color.Transparent)
          .enabled(!this.approvalSubmitting && this.isHerConvOnline())
          .onClick(() => {
            this.submitApprovalDecision('deny');
          })
        }
        .width('100%')
        .padding(14)
        .backgroundColor(this.palette.surface)
        .borderRadius(26)
        .border({ width: 0.5, color: this.palette.border })
        .systemMaterial(hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.REGULAR, true))
      }
      .width('100%')
      .padding({ left: 10, right: 10, bottom: this.keyboardHeightVp > 0 ? 8 : Math.max(10, this.bottomInsetVp) })
    }
  }

  private herApprovalScopeIds(ap: HerApprovalCardDto): Array<string> {
    const ids: Array<string> = ['once'];
    if (ap.canAlwaysAllow) ids.push('always');
    if (ap.canFullAccess && !AppStore.instance.isDemo) ids.push('fullAccess');
    return ids;
  }

  private herApprovalScopeLabels(ap: HerApprovalCardDto): Array<string> {
    const labels: Array<string> = [L('Once')];
    if (ap.canAlwaysAllow) labels.push(L('Always'));
    if (ap.canFullAccess && !AppStore.instance.isDemo) labels.push(L('Full Access'));
    return labels;
  }

  // --- Unified Floating `HerComposer` Card ---

  @Builder
  renderComposer() {
    Column({ space: 6 }) {
      // Top banner above the composer while Her is (re)starting/failed but history is already shown.
      if (
        this.herState.rows.length > 0 &&
        (this.herState.statusPhase === 'starting' || this.herState.statusPhase === 'failed')
      ) {
        Row({ space: 8 }) {
          HermeshSymbol({
            name: 'clock',
            sizeVp: 13,
            color: this.palette.inkSecondary,
          })
          Text(
            this.herState.statusPhase === 'starting'
              ? L('Her is starting on %@…', this.herState.machineName)
              : L('Her couldn’t start on %@', this.herState.machineName)
          )
            .fontSize(13)
            .fontColor(this.palette.inkSecondary)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 6, bottom: 6 })
      }

      Column({ space: 6 }) {
        // Staged Quote / Mark Banner inside unified composer card
        if (this.stagedQuotes.length > 0) {
          Column({ space: 4 }) {
            ForEach(
              this.stagedQuotes,
              (q: HerReplyQuoteDto, qIdx: number) => {
                Row({ space: 8 }) {
                  Column()
                    .width(3)
                    .height(32)
                    .borderRadius(1.5)
                    .backgroundColor(q.mark ? this.palette.mark : this.palette.brandAccent)
                  Column({ space: 1 }) {
                    Row({ space: 4 }) {
                      HermeshSymbol({
                        name: q.mark ? 'highlighter' : 'arrowshape.turn.up.left',
                        sizeVp: 11.5,
                        color: q.mark ? this.palette.mark : this.palette.brandAccent,
                      })
                      Text(
                        q.mark
                          ? q.own
                            ? L('Your Words')
                            : L('%@’s Words', this.herState.botName)
                          : q.own
                            ? L('Replying to Your Message')
                            : L('Replying to %@', this.herState.botName)
                      )
                        .fontSize(11.5)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(q.mark ? this.palette.ink : this.palette.brandAccent)
                        .maxLines(1)
                    }
                    Text(q.note.length > 0 ? `${q.text} — ${q.note}` : q.text)
                      .fontSize(12.5)
                      .fontColor(this.palette.inkSecondary)
                      .maxLines(1)
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)
                  .onClick(() => {
                    if (q.mark) {
                      this.editingStagedQuoteIndex = qIdx;
                      this.markSheetQuote = q;
                      this.markNoteDraft = q.note;
                    }
                  })

                  Button({ type: ButtonType.Normal, stateEffect: true }) {
                    HermeshSymbol({
                      name: 'xmark.circle.fill',
                      sizeVp: 17,
                      color: this.palette.inkTertiary,
                    })
                  }
                  .buttonStyle(ButtonStyleMode.TEXTUAL)
                  .backgroundColor(Color.Transparent)
                  .padding(0)
                  .width(32)
                  .height(32)
                  .borderRadius(16)
                  .onClick(() => {
                    this.stagedQuotes = this.stagedQuotes.filter(
                      (_item: HerReplyQuoteDto, idx: number) => idx !== qIdx
                    );
                  })
                }
                .width('100%')
                .padding({ left: 10, right: 4, top: 5, bottom: 5 })
                .backgroundColor(this.palette.surfaceElevated)
                .borderRadius(14)
              },
              (_q: HerReplyQuoteDto, qIdx: number) => `sq-${qIdx}-${_q.note}`
            )
          }
          .width('100%')
          .padding({ left: 4, right: 4, top: 4 })
        }

        // Staged Photos & Files Chips (+ `Insert as Text` for >5000-char paste)
        if (this.stagedPhotos.length > 0 || this.stagedFiles.length > 0) {
          Scroll() {
            Row({ space: 8 }) {
              ForEach(
                this.stagedPhotos,
                (ph: StagedComposerPhoto) => {
                  Stack({ alignContent: Alignment.TopEnd }) {
                    Image(`data:image/jpeg;base64,${ph.base64Data}`)
                      .width(56)
                      .height(56)
                      .borderRadius(12)
                      .objectFit(ImageFit.Cover)
                    Button({ type: ButtonType.Circle, stateEffect: true }) {
                      HermeshSymbol({
                        name: 'xmark.circle.fill',
                        sizeVp: 18,
                        color: this.palette.fixedLight,
                      })
                    }
                    .padding(0)
                    .width(22)
                    .height(22)
                    .margin(3)
                    .buttonStyle(ButtonStyleMode.NORMAL)
                    .backgroundColor('#88000000')
                    .accessibilityText(L('Remove'))
                    .onClick(() => {
                      this.stagedPhotos = this.stagedPhotos.filter(
                        (x: StagedComposerPhoto) => x.id !== ph.id
                      );
                    })
                  }
                },
                (ph: StagedComposerPhoto) => ph.id
              )

              ForEach(
                this.stagedFiles,
                (fi: StagedComposerFile) => {
                  Row({ space: 6 }) {
                    Row({ space: 5 }) {
                      HermeshSymbol({
                        name: 'doc',
                        sizeVp: 14,
                        color: this.palette.inkSecondary,
                      })
                      Text(fi.name)
                        .fontSize(12.5)
                        .fontColor(this.palette.ink)
                        .maxLines(1)
                      Button({ type: ButtonType.Normal, stateEffect: true }) {
                        HermeshSymbol({
                          name: 'xmark.circle.fill',
                          sizeVp: 16,
                          color: this.palette.inkTertiary,
                        })
                      }
                      .buttonStyle(ButtonStyleMode.TEXTUAL)
                      .backgroundColor(Color.Transparent)
                      .padding(0)
                      .width(28)
                      .height(28)
                      .borderRadius(14)
                      .onClick(() => {
                        this.stagedFiles = this.stagedFiles.filter(
                          (x: StagedComposerFile) => x.id !== fi.id
                        );
                      })
                    }
                    .padding({ left: 10, right: 4, top: 3, bottom: 3 })
                    .backgroundColor(this.palette.surfaceElevated)
                    .borderRadius(16)
                    .constraintSize({ maxWidth: 220 })

                    if (fi.isPasted && fi.pastedLength <= PASTE_TEXT_RESTORE_MAX) {
                      Button({ type: ButtonType.Capsule, stateEffect: true }) {
                        Text(herL('Insert as Text'))
                          .fontSize(12.5)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(this.palette.brandAccent)
                      }
                      .height(28)
                      .padding({ left: 8, right: 8 })
                      .buttonStyle(ButtonStyleMode.TEXTUAL)
                      .backgroundColor(Color.Transparent)
                      .onClick(() => {
                        this.insertPastedFileAsText(fi);
                      })
                    }
                  }
                },
                (fi: StagedComposerFile) => fi.id
              )
            }
          }
          .scrollable(ScrollDirection.Horizontal)
          .scrollBar(BarState.Off)
          .width('100%')
          .padding({ left: 6, right: 6, top: 4 })
        }

        // `/skill:` Pill Preview Row
        if (extractSkillMentions(this.composerText).length > 0) {
          Row({ space: 6 }) {
            ForEach(
              extractSkillMentions(this.composerText),
              (sk: string) => {
                Text(sk)
                  .fontSize(11.5)
                  .fontFamily('monospace')
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.palette.brandAccent)
                  .backgroundColor(this.palette.brandAccentSoft)
                  .borderRadius(10)
                  .padding({ left: 8, right: 8, top: 3, bottom: 3 })
              },
              (sk: string) => `sk-pill-${sk}`
            )
          }
          .width('100%')
          .padding({ left: 6, right: 6, top: 2 })
        }

        // Input Row (`+` | Auto-Growing 1-6 Line TextArea | Send `↑`)
        Row({ space: 8 }) {
          Button({ type: ButtonType.Circle, stateEffect: true }) {
            HermeshSymbol({
              name: 'plus',
              sizeVp: 17,
              color: this.palette.ink,
              strokeWidth: 2.0,
            })
          }
          .padding(0)
          .width(36)
          .height(36)
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(this.palette.surfaceElevated)
          .enabled(this.herState.statusPhase !== 'noModel' && !AppStore.instance.isDemo)
          .opacity(this.herState.statusPhase === 'noModel' || AppStore.instance.isDemo ? 0.45 : 1.0)
          .accessibilityText(L('Add'))
          .bindMenu(this.renderAttachMenu())

          TextArea({
            text: this.composerText,
            placeholder: this.composerPlaceholder(),
          })
            .layoutWeight(1)
            .constraintSize({ minHeight: 36, maxHeight: 132 })
            .fontSize(15)
            .lineHeight(20)
            .fontColor(this.palette.ink)
            .placeholderColor(this.palette.inkTertiary)
            .backgroundColor('transparent')
            .padding({ left: 4, right: 4, top: 8, bottom: 8 })
            .enabled(this.herState.statusPhase !== 'noModel')
            .onChange((v: string) => {
              this.handleComposerTextChange(v);
            })

          Button({ type: ButtonType.Circle, stateEffect: true }) {
            HermeshSymbol({
              name: 'arrow.up',
              sizeVp: 16,
              color: this.canSendComposer() ? this.palette.fixedLight : this.palette.inkSecondary,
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
          .onClick(() => {
            this.requestSendComposer();
          })
        }
        .width('100%')
        .alignItems(VerticalAlign.Bottom)
      }
      .width('100%')
      .padding(6)
      .backgroundColor(this.palette.surface)
      .borderRadius(24)
      .border({ width: 0.5, color: this.palette.border })
      .systemMaterial(hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.REGULAR, true))
      .opacity(this.herState.statusPhase === 'noModel' ? 0.6 : 1.0)
    }
    .width('100%')
    .padding({ left: 12, right: 12, bottom: this.keyboardHeightVp > 0 ? 8 : Math.max(10, this.bottomInsetVp) })
  }

  // --- Native `+` Attachment Menu (`Photos`, `Files`, `Connectors`) ---

  @Builder
  renderAttachMenu() {
    Menu() {
      MenuItem({
        symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.picture')).fontColor([this.palette.ink]),
        content: L('Photos'),
      })
        .onClick(() => {
          this.pickAndStagePhotos();
        })

      MenuItem({
        symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.folder')).fontColor([this.palette.ink]),
        content: L('Files'),
      })
        .onClick(() => {
          this.pickAndStageFiles();
        })

      MenuItem({
        symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.powercord')).fontColor([this.palette.ink]),
        content: L('Connectors'),
      })
        .onClick(() => {
          this.openConnectorsQuickSheet();
        })

      MenuItem({
        symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.plus')).fontColor([this.palette.ink]),
        content: herL('Add a Custom Connector…'),
      })
        .onClick(() => {
          AppStore.instance.pushRoute(createRouteEntry('HerConnectors'));
        })
    }
  }

  // --- Native Popups, Menus & Sheets ---

  @Builder
  renderTaskListPopup() {
    Column({ space: 6 }) {
      Row({ space: 6 }) {
        Text(herL('Tasks from This Conversation'))
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.ink)
        Text(`${this.herState.capsuleTasks.length}`)
          .fontSize(13)
          .fontColor(this.palette.inkSecondary)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 14, bottom: 4 })

      Scroll() {
        Column() {
          ForEach(
            this.herState.capsuleTasks,
            (t: HerDelegatedTaskRowDto, idx: number) => {
              Column() {
                if (idx > 0 && this.taskGroup(this.herState.capsuleTasks[idx - 1]) !== this.taskGroup(t)) {
                  Divider()
                    .color(this.palette.borderSubtle)
                    .strokeWidth(0.5)
                    .margin({ left: 16, right: 16 })
                }
                Row({ space: 8 }) {
                  Button({ type: ButtonType.Normal, stateEffect: true }) {
                    Row({ space: 10 }) {
                      Row() {
                        this.renderTaskMark(t, 18)
                      }
                      .width(20)
                      .justifyContent(FlexAlign.Center)

                      Column({ space: 1 }) {
                        Text(t.title)
                          .fontSize(14)
                          .fontColor(this.palette.ink)
                          .maxLines(1)
                        Text(t.agentTitle)
                          .fontSize(11.5)
                          .fontColor(this.palette.inkSecondary)
                      }
                      .layoutWeight(1)
                      .alignItems(HorizontalAlign.Start)

                      if (t.status === 'waiting') {
                        Text(L('Waiting'))
                          .fontSize(12)
                          .fontColor(this.palette.indicatorOrange)
                      } else if (t.status === 'failed') {
                        Text(L('Failed'))
                          .fontSize(12)
                          .fontColor(this.palette.danger)
                      } else if (t.status === 'running') {
                        Text(
                          herTimerClock(
                            Math.max(
                              0,
                              this.nowEpochSec - (t.turnStartedAtSec > 0 ? t.turnStartedAtSec : t.createdAtSec)
                            )
                          )
                        )
                          .fontSize(12)
                          .fontFeature('"tnum" 1')
                          .fontColor(this.palette.inkSecondary)
                      } else {
                        Row({ space: 5 }) {
                          if (this.isTaskUnread(t.sessionId)) {
                            Row()
                              .width(7)
                              .height(7)
                              .borderRadius(3.5)
                              .backgroundColor(this.palette.brandAccent)
                          }
                          Text(
                            t.updatedAtSec > 0
                              ? agoText(new Date(t.updatedAtSec * 1000), new Date(this.nowEpochSec * 1000))
                              : t.timeText
                          )
                            .fontSize(12)
                            .fontColor(this.palette.inkSecondary)
                        }
                      }
                    }
                    .width('100%')
                  }
                  .layoutWeight(1)
                  .padding({ top: 9, bottom: 9 })
                  .borderRadius(10)
                  .buttonStyle(ButtonStyleMode.TEXTUAL)
                  .backgroundColor(Color.Transparent)
                  .onClick(() => {
                    this.taskListOpen = false;
                    this.scrollToSessionRow(t.sessionId);
                  })
                  .gesture(
                    LongPressGesture().onAction(() => {
                      this.taskListOpen = false;
                      AppStore.instance.openSessionById(t.sessionId, '');
                    })
                  )

                  // Secondary button to open the delegated task directly
                  Button({ type: ButtonType.Circle, stateEffect: true }) {
                    HermeshSymbol({
                      name: 'arrow.up.right.square',
                      sizeVp: 15,
                      color: this.palette.inkSecondary,
                    })
                  }
                  .padding(0)
                  .width(32)
                  .height(32)
                  .buttonStyle(ButtonStyleMode.NORMAL)
                  .backgroundColor(this.palette.surfaceElevated)
                  .onClick(() => {
                    this.taskListOpen = false;
                    AppStore.instance.openSessionById(t.sessionId, '');
                  })
                }
                .width('100%')
                .padding({ left: 16, right: 12 })
              }
              .width('100%')
            },
            (t: HerDelegatedTaskRowDto) =>
              `ct-${t.sessionId}-${t.status}-${t.updatedAtSec}-${this.isTaskUnread(t.sessionId)}-${this.palette.isDark ? 'd' : 'l'}`
          )
        }
        .width('100%')
      }
      .align(Alignment.Top)
      .constraintSize({ maxHeight: 320 })
    }
    .width(340)
    .constraintSize({ maxWidth: 420 })
    .padding({ bottom: 8 })
    .backgroundColor(this.palette.surface)
    .borderRadius(26)
    .border({ width: 0.5, color: this.palette.border })
  }

  @Builder
  renderMoreMenu() {
    Menu() {
      if (this.boundSessionCard() !== null) {
        if (this.boundSessionCard()?.status !== 'archived' && this.continueOnMenuKind() !== 'hidden') {
          MenuItem({
            symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.arrow_left_arrow_right')).fontColor([this.palette.ink]),
            content: L('Continue On'),
          })
            .onClick(() => {
              this.taskListOpen = false;
              this.openContinueOnBoundSession();
            })
        }

        MenuItem({
          symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.pencil_line')).fontColor([this.palette.ink]),
          content: L('Rename'),
        })
          .onClick(() => {
            this.taskListOpen = false;
            const card = this.boundSessionCard();
            this.renameDraftTitle = card !== null ? card.title : '';
            this.renameModalOpen = true;
          })

        MenuItem({
          symbolStartIcon: new SymbolGlyphModifier(
            this.boundSessionCard()?.pinned ? $r('sys.symbol.pin_slash') : $r('sys.symbol.pin')
          ).fontColor([this.palette.ink]),
          content: this.boundSessionCard()?.pinned ? L('Unpin') : L('Pin'),
        })
          .onClick(() => {
            this.taskListOpen = false;
            this.togglePinSession();
          })

        MenuItem({
          symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.archivebox')).fontColor([this.palette.ink]),
          content: this.boundSessionCard()?.status === 'archived' ? L('Unarchive') : L('Archive'),
        })
          .onClick(() => {
            this.taskListOpen = false;
            this.toggleArchiveSession();
          })

        MenuItem({
          symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.trash')).fontColor([this.palette.danger]),
          content: this.boundIsChannelPlace() ? L('Clear Conversation') : L('Delete'),
        })
          .contentFontColor(this.palette.danger)
          .onClick(() => {
            this.taskListOpen = false;
            this.deleteConfirmOpen = true;
          })
      }

      if (this.canOpenRemoteDesktop()) {
        MenuItem({
          symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.display')).fontColor([this.palette.ink]),
          content: L('Remote Desktop'),
        })
          .onClick(() => {
            this.taskListOpen = false;
            const m = this.activeMachineDto();
            if (m !== null) {
              AppStore.instance.openRemoteDesktopWithAuth(
                m.machineId,
                m.name,
                m.platform.toLowerCase().includes('linux')
              );
            }
          })
      }

      if (this.sessionId.length === 0) {
        MenuItem({
          symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.arrow_right_up_and_square')).fontColor([this.palette.ink]),
          content: L('Manage Configuration'),
        })
          .enabled(this.canManageHerConfiguration())
          .onClick(() => {
            if (!this.canManageHerConfiguration()) return;
            this.taskListOpen = false;
            AppStore.instance.pushRoute(createRouteEntry('HerConsole'));
          })
      }

      MenuItem({
        symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.gearshape')).fontColor([this.palette.ink]),
        content: L('Her’s Settings'),
      })
        .onClick(() => {
          this.taskListOpen = false;
          AppStore.instance.pushRoute(createRouteEntry('HerSettings'));
        })
    }
  }

  @Builder
  renderInputSheet() {
    Column() {
      if (this.renameModalOpen) {
        this.renderHerRenameModal()
      } else if (this.markSheetQuote !== null) {
        this.renderMarkNoteModal()
      }
    }
    .width('100%')
    .padding(20)
  }

  @Builder
  renderHerRenameModal() {
      Column({ space: 14 }) {
        Text(L('Rename Session'))
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.ink)
          .width('100%')

        TextInput({ text: this.renameDraftTitle })
          .fontSize(15)
          .fontColor(this.palette.ink)
          .backgroundColor(this.palette.surfaceElevated)
          .borderRadius(10)
          .padding({ left: 12, right: 12, top: 10, bottom: 10 })
          .onChange((val: string) => {
            this.renameDraftTitle = val;
          })

        Row({ space: 10 }) {
          Button(L('Cancel'))
            .layoutWeight(1)
            .height(40)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surfaceElevated)
            .fontColor(this.palette.ink)
            .borderRadius(12)
            .onClick(() => {
              this.renameModalOpen = false;
            })
          Button(L('Rename'))
            .layoutWeight(1)
            .height(40)
            .buttonStyle(ButtonStyleMode.EMPHASIZED)
            .backgroundColor(this.palette.brandAccent)
            .fontColor($r('app.color.fixed_light_content'))
            .borderRadius(12)
            .onClick(() => {
              this.submitRenameSession();
            })
        }
        .width('100%')
      }
      .width('100%')
  }

  @Builder
  renderHerDeleteModal() {
    NativeConfirmDialogHost({
      title: this.boundIsChannelPlace()
        ? L('Clear the conversation in “%@”?', this.boundSessionCard()?.title ?? '')
        : L('Delete Session'),
      message: this.boundIsChannelPlace() ? '' : (this.boundSessionCard()?.title ?? ''),
      confirmLabel: this.boundIsChannelPlace() ? L('Clear Conversation') : L('Delete'),
      destructive: true,
      cancelLabel: L('Cancel'),
      palette: this.palette,
      onConfirm: () => {
        this.confirmDeleteSession();
      },
      onCancel: () => {
        this.deleteConfirmOpen = false;
      },
    })
  }

  @Builder
  renderHerAuxBottomSheet() {
    Column() {
      if (this.connectorsSheetOpen) {
        this.renderConnectorsQuickSheetContent()
      } else if (this.addEnvSheetOpen) {
        this.renderAddEnvironmentSheetContent()
      }
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 10, bottom: Math.max(20, this.bottomInsetVp + 12) })
  }

  @Builder
  renderConnectorsQuickSheetContent() {
    Column({ space: 12 }) {
      Row() {
        Text(L('Connectors'))
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.ink)
        Blank()
        Button({ type: ButtonType.Capsule, stateEffect: true }) {
          Text(L('Done'))
            .fontSize(14.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.brandAccent)
        }
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .backgroundColor(Color.Transparent)
        .padding({ left: 8, right: 4, top: 4, bottom: 4 })
        .onClick(() => {
          this.connectorsSheetOpen = false;
        })
      }
      .width('100%')

      if (!this.isHerConvOnline()) {
        Text(
          L(
            '%@ is offline. This is how things were last; changes can be made once it is back.',
            this.herState.machineName
          )
        )
          .fontSize(12.5)
          .fontColor(this.palette.inkSecondary)
          .width('100%')
      }

      if (this.connectorsLoading && this.quickConnectors.length === 0) {
        Row() {
          LoadingProgress()
            .width(24)
            .height(24)
            .color(this.palette.inkSecondary)
        }
        .width('100%')
        .padding({ top: 20, bottom: 20 })
        .justifyContent(FlexAlign.Center)
      } else if (this.quickConnectors.length === 0) {
        Row() {
          Text(L('No connectors yet.'))
            .fontSize(14)
            .fontColor(this.palette.inkSecondary)
        }
        .width('100%')
        .padding(16)
        .backgroundColor(this.palette.surface)
        .borderRadius(16)
        .border({ width: 0.5, color: this.palette.border })
      } else {
        Scroll() {
          Column() {
            ForEach(
              this.quickConnectors,
              (c: HerConnectorItemDto, idx: number) => {
                Column() {
                  if (idx > 0) {
                    Divider()
                      .color(this.palette.borderSubtle)
                      .strokeWidth(0.5)
                      .margin({ left: 56 })
                  }

                  Row({ space: 12 }) {
                    if (rawfileIconForConnector(c.curatedId.length > 0 ? c.curatedId : c.name).length > 0) {
                      Row() {
                        Image($rawfile(rawfileIconForConnector(c.curatedId.length > 0 ? c.curatedId : c.name)))
                          .width(22)
                          .height(22)
                          .objectFit(ImageFit.Contain)
                      }
                      .width(30)
                      .height(30)
                      .backgroundColor($r('app.color.fixed_light_bg'))
                      .borderRadius(8)
                      .border({
                        width: 0.5,
                        color: this.palette.badgeBorder,
                      })
                      .justifyContent(FlexAlign.Center)
                    } else if (c.iconDataUri.length > 0) {
                      Row() {
                        Image(c.iconDataUri)
                          .width(22)
                          .height(22)
                          .objectFit(ImageFit.Contain)
                      }
                      .width(30)
                      .height(30)
                      .backgroundColor($r('app.color.fixed_light_bg'))
                      .borderRadius(8)
                      .border({
                        width: 0.5,
                        color: this.palette.badgeBorder,
                      })
                      .justifyContent(FlexAlign.Center)
                    } else if (c.isCommand) {
                      Row() {
                        HermeshSymbol({
                          name: 'terminal',
                          sizeVp: 16,
                          color: '#34D399',
                        })
                      }
                      .width(30)
                      .height(30)
                      .borderRadius(8)
                      .backgroundColor('#17171A')
                      .border({
                        width: 0.5,
                        color: this.palette.badgeBorder,
                      })
                      .justifyContent(FlexAlign.Center)
                    } else {
                      Row() {
                        Text(c.title.slice(0, 2).toUpperCase())
                          .fontSize(11.5)
                          .fontWeight(FontWeight.Bold)
                          .fontColor(this.palette.inkSecondary)
                      }
                      .width(30)
                      .height(30)
                      .borderRadius(8)
                      .backgroundColor(this.palette.surfaceElevated)
                      .justifyContent(FlexAlign.Center)
                    }

                    Column({ space: 2 }) {
                      Text(c.title)
                        .fontSize(14.5)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.palette.ink)
                        .maxLines(1)
                      Row({ space: 5 }) {
                        Row()
                          .width(7)
                          .height(7)
                          .borderRadius(4)
                          .backgroundColor(
                            c.needsOwnerAction
                              ? this.palette.indicatorOrange
                              : c.statusLook === 'ok'
                                ? this.palette.success
                                : c.statusLook === 'failed'
                                  ? this.palette.danger
                                  : this.palette.inkTertiary
                          )
                        Text(c.statusLabel)
                          .fontSize(12)
                          .fontColor(
                            c.needsOwnerAction
                              ? this.palette.indicatorOrange
                              : this.palette.inkSecondary
                          )
                          .maxLines(1)
                      }
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)

                    Toggle({ type: ToggleType.Switch, isOn: c.enabled })
                      .selectedColor(this.palette.brandAccent)
                      .enabled(this.isHerConvOnline() && c.editable)
                      .onChange((isOn: boolean) => {
                        if (isOn !== c.enabled) {
                          this.toggleQuickConnector(c, isOn);
                        }
                      })
                  }
                  .width('100%')
                  .padding({ left: 14, right: 14, top: 10, bottom: 10 })
                }
                .width('100%')
              },
              (c: HerConnectorItemDto) => `qc-${c.name}-${c.enabled}-${c.statusLook}`
            )
          }
          .width('100%')
        }
        .align(Alignment.Top)
        .constraintSize({ maxHeight: 300 })
        .backgroundColor(this.palette.surface)
        .borderRadius(18)
        .border({ width: 0.5, color: this.palette.border })

        Text(L('Her stops using a connector turned off from her next step.'))
          .fontSize(12)
          .fontColor(this.palette.inkSecondary)
          .width('100%')
          .padding({ left: 4, right: 4 })
      }

      Button({ type: ButtonType.Normal, stateEffect: true }) {
        Row({ space: 8 }) {
          Text(L('Manage Connectors'))
            .fontSize(14.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.brandAccent)
            .layoutWeight(1)
          HermeshSymbol({
            name: 'chevron.right',
            sizeVp: 14,
            color: this.palette.inkTertiary,
          })
        }
        .width('100%')
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 13, bottom: 13 })
      .buttonStyle(ButtonStyleMode.NORMAL)
      .backgroundColor(this.palette.surface)
      .borderRadius(16)
      .border({ width: 0.5, color: this.palette.border })
      .onClick(() => {
        this.connectorsSheetOpen = false;
        const r = createRouteEntry('HerConnectors');
        r.extra = 'add_custom';
        AppStore.instance.pushRoute(r);
      })

      Button({ type: ButtonType.Normal, stateEffect: true }) {
        Row({ space: 8 }) {
          Text(herL('Add a Custom Connector…'))
            .fontSize(14.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.brandAccent)
            .layoutWeight(1)
          HermeshSymbol({
            name: 'plus',
            sizeVp: 14,
            color: this.palette.inkTertiary,
          })
        }
        .width('100%')
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 13, bottom: 13 })
      .buttonStyle(ButtonStyleMode.NORMAL)
      .backgroundColor(this.palette.surface)
      .borderRadius(16)
      .border({ width: 0.5, color: this.palette.border })
      .onClick(() => {
        this.connectorsSheetOpen = false;
        const r = createRouteEntry('HerConnectors');
        r.extra = 'add_custom';
        AppStore.instance.pushRoute(r);
      })
    }
    .width('100%')
  }

  @Builder
  renderEnvPickerPopup() {
    Column() {
      ForEach(
        this.herEnabledMachines(),
        (m: HerMachineOptionDto) => {
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Row({ space: 10 }) {
              Badge({
                count: m.unreadCount,
                maxCount: 99,
                position: BadgePosition.RightTop,
                style: {
                  color: this.palette.fixedLight,
                  fontSize: 10.5,
                  badgeSize: 16,
                  badgeColor: this.palette.brandAccent,
                },
              }) {
                EnvironmentBadgeView({
                  platform: this.machinePlatformForId(m.machineId),
                  machineName: m.machineName,
                  online: m.online,
                  sizeVp: 20,
                  tiled: false,
                  showDot: true,
                  isDark: this.palette.isDark,
                })
              }
              Text(m.machineName)
                .fontSize(14.5)
                .fontWeight(m.machineId === this.herState.machineId ? FontWeight.Bold : FontWeight.Regular)
                .fontColor(this.palette.ink)
                .layoutWeight(1)
              if (m.machineId === this.herState.machineId) {
                HermeshSymbol({
                  name: 'checkmark',
                  sizeVp: 14,
                  color: this.palette.brandAccent,
                  strokeWidth: 2.1,
                })
              }
            }
            .width('100%')
          }
          .borderRadius(0)
          .buttonStyle(ButtonStyleMode.TEXTUAL)
          .backgroundColor(Color.Transparent)
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 12 })
          .accessibilitySelected(m.machineId === this.herState.machineId)
          .onClick(() => {
            this.envPickerOpen = false;
            const eng = AppStore.instance.getEngine();
            if (eng !== null) {
              eng.her.selectMachine(m.machineId);
            }
          })
        },
        (m: HerMachineOptionDto) => `ep-${m.machineId}-${m.online ? 'up' : 'dn'}`
      )

      Divider()
        .color(this.palette.borderSubtle)
        .strokeWidth(0.5)
        .margin({ top: 4, bottom: 4 })

      Button({ type: ButtonType.Normal, stateEffect: true }) {
        Row({ space: 10 }) {
          HermeshSymbol({
            name: 'plus',
            sizeVp: 15,
            color: this.palette.brandAccent,
            strokeWidth: 2.0,
          })
          Text(L('Add Environment…'))
            .fontSize(14.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.brandAccent)
            .layoutWeight(1)
        }
        .width('100%')
      }
      .borderRadius(0)
      .buttonStyle(ButtonStyleMode.TEXTUAL)
      .backgroundColor(Color.Transparent)
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .onClick(() => {
        this.envPickerOpen = false;
        this.addEnvSheetOpen = true;
      })
    }
    .width(260)
    .padding({ top: 6, bottom: 6 })
    .backgroundColor(this.palette.surface)
    .borderRadius(18)
    .border({ width: 0.5, color: this.palette.border })
  }

  @Builder
  renderAddEnvironmentSheetContent() {
    Column({ space: 14 }) {
      Row({ space: 8 }) {
        HerSmallCatView({
          sizeVp: 22,
          filled: true,
        })
        Text(L('Add an Environment'))
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.ink)
        Blank()
        Button({ type: ButtonType.Capsule, stateEffect: true }) {
          Text(L('Close'))
            .fontSize(14)
            .fontColor(this.palette.inkSecondary)
        }
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .backgroundColor(Color.Transparent)
        .padding({ left: 8, right: 4, top: 4, bottom: 4 })
        .onClick(() => {
          this.addEnvSheetOpen = false;
        })
      }
      .width('100%')

      Text(L('Her’s conversations, files and model keys stay on that machine.'))
        .fontSize(13.5)
        .fontColor(this.palette.inkSecondary)
        .width('100%')

      Scroll() {
        this.renderMachineChoicesList()
      }
      .align(Alignment.Top)
      .constraintSize({ maxHeight: 380 })
    }
    .width('100%')
  }

  @Builder
  renderAiSharingConsentModal() {
    NativeConfirmDialogHost({
      title: L('Share data with third-party AI?'),
      message: this.consentDisclosureText(),
      confirmLabel: L('Allow AI Sharing'),
      cancelLabel: L('Don’t Allow'),
      destructive: false,
      palette: this.palette,
      onConfirm: () => {
        AppStore.instance.setBoolPref('her-ai-consent', true);
        this.aiConsentDialogOpen = false;
        const pending = this.pendingConsentPayload;
        this.pendingConsentPayload = null;
        if (pending !== null) {
          this.dispatchPendingPayload(pending);
        }
      },
      onCancel: () => {
        this.aiConsentDialogOpen = false;
        this.pendingConsentPayload = null;
        this.quickAnsweringKey = '';
      },
    })
  }

  @Builder
  renderMarkNoteModal() {
    if (this.markSheetQuote !== null) {
        Column({ space: 12 }) {
          Text(L('Mark'))
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.ink)

          Row({ space: 9 }) {
            Column()
              .width(3)
              .height(42)
              .borderRadius(1.5)
              .backgroundColor(this.palette.mark)

            Column({ space: 2 }) {
              Text(
                this.markSheetQuote.own
                  ? L('Your Words')
                  : L('%@’s Words', this.herState.botName)
              )
                .fontSize(11.5)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette.inkSecondary)
              Text(this.markSheetQuote.text)
                .fontSize(13.5)
                .lineHeight(19)
                .fontColor(this.palette.ink)
                .maxLines(4)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
          .padding(10)
          .backgroundColor(this.palette.surfaceElevated)
          .borderRadius(12)
          .alignItems(VerticalAlign.Top)

          TextArea({
            text: this.markNoteDraft,
            placeholder: L('Ask, or Say Something (Optional)'),
          })
            .width('100%')
            .constraintSize({ minHeight: 84, maxHeight: 148 })
            .fontSize(14.5)
            .lineHeight(20)
            .fontColor(this.palette.ink)
            .placeholderColor(this.palette.inkTertiary)
            .backgroundColor(this.palette.surfaceElevated)
            .borderRadius(12)
            .padding(12)
            .onChange((v: string) => {
              this.markNoteDraft = v;
            })

          Row({ space: 10 }) {
            Button(L('Cancel'))
              .layoutWeight(1)
              .height(40)
              .fontSize(14)
              .buttonStyle(ButtonStyleMode.NORMAL)
              .backgroundColor(this.palette.surfaceElevated)
              .fontColor(this.palette.ink)
              .borderRadius(12)
              .onClick(() => {
                this.editingStagedQuoteIndex = -1;
                this.markSheetQuote = null;
              })

            Button(L('Done'))
              .layoutWeight(1)
              .height(40)
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .buttonStyle(ButtonStyleMode.EMPHASIZED)
              .backgroundColor(this.palette.brandAccent)
              .fontColor($r('app.color.fixed_light_content'))
              .borderRadius(12)
              .onClick(() => {
                this.commitMarkNote();
              })
          }
          .width('100%')
        }
        .width('100%')
    }
  }

  @Builder
  renderDeliverablePreviewSheet() {
    Column() {
      this.renderDeliverablePreviewBody(false)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.palette.surface)
  }

  @Builder
  renderDeliverablePreviewBody(isSidePane: boolean) {
    Column({ space: this.previewToolbarHidden ? 0 : 12 }) {
        if (!this.previewToolbarHidden) {
          Row({ space: 10 }) {
            Text(this.previewTitle)
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.ink)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)

            if (this.previewImageBase64.length > 0) {
              SaveButton({
                icon: SaveIconStyle.FULL_FILLED,
                text: SaveDescription.SAVE_IMAGE,
              })
                .height(30)
                .fontSize(12.5)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.brandAccent)
                .backgroundColor(this.palette.surfaceElevated)
                .borderRadius(15)
                .onClick((_event: ClickEvent, result: SaveButtonOnClickResult) => {
                  if (result === SaveButtonOnClickResult.SUCCESS) {
                    void this.savePreviewImageToPhotos();
                  }
                })
            }

            if (this.previewLocalBytes !== null) {
              Button({ type: ButtonType.Capsule, stateEffect: true }) {
                Text(L('Share'))
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.brandAccent)
              }
              .buttonStyle(ButtonStyleMode.TEXTUAL)
              .backgroundColor(Color.Transparent)
              .padding({ left: 6, right: 6, top: 4, bottom: 4 })
              .onClick(() => {
                const b = this.previewLocalBytes;
                if (b !== null) {
                  AppStore.instance.shareBytes(this.previewTitle, b);
                }
              })

              Button({ type: ButtonType.Capsule, stateEffect: true }) {
                Text(L('Save'))
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.brandAccent)
              }
              .buttonStyle(ButtonStyleMode.TEXTUAL)
              .backgroundColor(Color.Transparent)
              .padding({ left: 6, right: 6, top: 4, bottom: 4 })
              .onClick(() => {
                const b = this.previewLocalBytes;
                if (b !== null) {
                  AppStore.instance.saveBytesWithDocumentPicker(this.previewTitle, b);
                }
              })
            }

            if (this.readingFile) {
              Button({ type: ButtonType.Capsule, stateEffect: true }) {
                Text(L('Hide'))
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.brandAccent)
              }
              .buttonStyle(ButtonStyleMode.TEXTUAL)
              .backgroundColor(Color.Transparent)
              .padding({ left: 6, right: 6, top: 4, bottom: 4 })
              .onClick(() => {
                this.closePreview(true);
              })
            }
            Button({ type: ButtonType.Capsule, stateEffect: true }) {
              Text(L('Close'))
                .fontSize(14)
                .fontColor(this.palette.inkSecondary)
            }
            .buttonStyle(ButtonStyleMode.TEXTUAL)
            .backgroundColor(Color.Transparent)
            .padding({ left: 6, right: 6, top: 4, bottom: 4 })
            .onClick(() => {
              this.closePreview(false);
            })
          }
          .width('100%')
        }

        Scroll(this.previewScroll) {
          Column() {
            if (this.previewImageBase64.length > 0) {
              Image(`data:${this.previewImageMime};base64,${this.previewImageBase64}`)
                .width('100%')
                .objectFit(ImageFit.Contain)
            } else if (this.previewCodeText.length > 0) {
              this.renderPreviewCodeLines()
            } else {
              MarkdownView({
                markdown: this.previewMarkdown,
                streaming: false,
                palette: this.palette,
              })
            }
          }
          .width('100%')
          .onSizeChange((_old: SizeOptions, size: SizeOptions) => {
            this.previewHeight = Number(size.height);
            this.alignPreview();
          })
        }
        .onSizeChange((_old: SizeOptions, size: SizeOptions) => {
          this.previewViewport = Number(size.height);
          this.alignPreview();
        })
        .onWillScroll((_x: number, dy: number, _state: ScrollState, source: ScrollSource) => {
          if (source !== ScrollSource.SCROLLER && source !== ScrollSource.SCROLLER_ANIMATION &&
            source !== ScrollSource.EDGE_EFFECT) {
            this.previewMoved = true;
            try {
              const off = this.previewScroll.currentOffset();
              if (off === undefined || off === null || !Number.isFinite(off.yOffset)) {
                return;
              }
              const curY = off.yOffset;
              if (dy > 4 && curY > 60 && !this.previewToolbarHidden) {
                this.previewToolbarHidden = true;
              } else if ((dy < -4 || curY <= 0) && this.previewToolbarHidden) {
                this.previewToolbarHidden = false;
              }
            } catch {
              // Scroller not yet attached
            }
          }
        })
        .align(Alignment.Top)
        .layoutWeight(1)
        .width('100%')
      }
      .width('100%')
      .height('100%')
      .padding(isSidePane ? 16 : 18)
  }

  @Builder
  renderInlineImageGallery() {
    ImageLightbox({
      items: this.inlineGalleryItems,
      start: this.inlineGalleryStart,
      close: () => {
        this.inlineGalleryOpen = false;
      },
    })
  }
}
