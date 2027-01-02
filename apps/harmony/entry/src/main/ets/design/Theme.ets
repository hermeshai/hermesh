import {
  CapsuleSegmentButtonV2,
  ColorMetrics,
  LengthMetrics,
  promptAction,
  SegmentButtonV2ItemOptions,
  SegmentButtonV2Items,
  uiMaterial,
} from '@kit.ArkUI';
import { hdsEffect } from '@kit.UIDesignKit';
import { pasteboard } from '@kit.BasicServicesKit';
import { AppStore } from '../model/AppModel';

import { DARK_PALETTE, HermeshPalette, LIGHT_PALETTE, paletteForMode } from './Palette';
export { DARK_PALETTE, HermeshPalette, LIGHT_PALETTE, paletteForMode };

// HarmonyOS 7 (API 26) native immersive glass & optical light-sense helpers.
export function hermeshImmersiveMaterial(
  isDark: boolean,
  style: uiMaterial.ImmersiveStyle = uiMaterial.ImmersiveStyle.REGULAR,
  interactive: boolean = false,
  applyShadow: boolean = true
): uiMaterial.ImmersiveMaterial {
  return new uiMaterial.ImmersiveMaterial({
    style: style,
    materialColor: isDark ? '#38222430' : '#40FFFFFF',
    applyShadow: !isDark && applyShadow,
    interactive: !isDark && interactive,
    // API 26 uses its default light effect for undefined. Only null disables it.
    lightEffect: isDark ? null : (interactive ? { color: '#55FFFFFF' } : undefined),
  });
}

export function hermeshBarBlurOptions(isDark: boolean): BackgroundBlurStyleOptions {
  return {
    colorMode: isDark ? ThemeColorMode.DARK : ThemeColorMode.LIGHT,
    adaptiveColor: AdaptiveColor.DEFAULT,
    scale: 1.0,
  };
}

export function hexWithAlpha(hexColor: string, alpha: number): string {
  const clean: string = hexColor.startsWith('#') ? hexColor.slice(1) : hexColor;
  const rgb: string = clean.length === 8 ? clean.slice(2) : clean;
  if (rgb.length !== 6) {
    return hexColor;
  }
  const r: number = Number.parseInt(rgb.slice(0, 2), 16);
  const g: number = Number.parseInt(rgb.slice(2, 4), 16);
  const b: number = Number.parseInt(rgb.slice(4, 6), 16);
  const a: number = Math.max(0, Math.min(1, alpha));
  return `rgba(${r}, ${g}, ${b}, ${a.toFixed(3)})`;
}

export function hermeshPointLightEffect(isDark: boolean, bright: boolean = false): VisualEffect {
  const builder = new hdsEffect.HdsEffectBuilder();
  // Replace any previous light and press shadow when switching from light to dark.
  if (isDark) return builder.buildEffect();
  return builder.pointLight({
      sourceType: bright ? hdsEffect.PointLightSourceType.BRIGHT : hdsEffect.PointLightSourceType.SOFT,
      illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER_CONTENT,
      options: {
        color: '#403D5BFF',
        intensity: bright ? 1.1 : 0.72,
        height: 60,
        bloom: bright ? 0.42 : 0.24,
      },
    })
    .pressShadow(hdsEffect.PressShadowType.BLEND_GRADIENT)
    .buildEffect();
}

export { triggerHaptic } from './Haptic';

export function copyTextToClipboard(text: string): void {
  try {
    const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
    const sysBoard = pasteboard.getSystemPasteboard();
    sysBoard.setData(data).catch(() => {
      // Best-effort clipboard write
    });
  } catch {
    // Best-effort clipboard write
  }
}

const hostedAgentDomains: Map<string, string[]> = new Map<string, string[]>([
  ['Muse', ['meta.ai']],
  ['ChatGPT', ['chatgpt.com']],
  ['Claude', ['claude.ai']],
  ['Grok Bot', ['cursor.com', 'anysphere.cursor-mcp']],
  ['Cursor', ['cursor.com']]
]);

export function normalizeAgentKey(agentId: string): string {
  let name = agentId.trim();
  const open = name.lastIndexOf(' (');
  if (open > 0 && name.endsWith(')')) {
    const host = name.slice(open + 2, -1);
    const app = name.slice(0, open);
    const domains = hostedAgentDomains.get(app);
    if (!domains || !/^[a-z0-9-]+(\.[a-z0-9-]+)*$/.test(host) ||
      !domains.some((domain: string) => host === domain || host.endsWith('.' + domain))) {
      return name;
    }
    name = app;
  }
  return name.toLowerCase().replace(/[\s_]+/g, '-');
}

export function rawfileIconForAgent(agentId: string): string {
  const clean: string = normalizeAgentKey(agentId);
  if (clean === 'claude' || clean === 'claude-code' || clean === 'anthropic') return 'icons/logo_claude.png';
  if (clean === 'codex' || clean === 'openai' || clean === 'chatgpt') return 'icons/logo_codex.png';
  if (clean === 'antigravity') return 'icons/logo_antigravity.png';
  if (clean === 'gemini' || clean === 'google' || clean === 'gemini-cli') return 'icons/logo_gemini.png';
  if (clean === 'cursor' || clean === 'cursor-agent') return 'icons/logo_cursor.png';
  if (clean === 'copilot' || clean === 'github-copilot') return 'icons/logo_copilot.svg';
  if (clean === 'deepseek') return 'icons/logo_deepseek.png';
  if (clean === 'grok' || clean === 'xai') return 'icons/logo_grok.png';
  if (clean === 'grokbot' || clean === 'grok-bot') return 'icons/logo_grokbot.png';
  if (clean === 'kimi' || clean === 'moonshot' || clean === 'kimi-cli') return 'icons/logo_kimi.png';
  if (clean === 'kiro') return 'icons/logo_kiro.png';
  if (clean === 'minimax') return 'icons/logo_minimax.png';
  if (clean === 'muse') return 'icons/logo_muse.png';
  if (clean === 'omp') return 'icons/logo_omp.png';
  if (clean === 'openclaw') return 'icons/logo_openclaw.png';
  if (clean === 'opencode' || clean === 'opencode-go') return 'icons/logo_opencode.png';
  if (clean === 'qoder' || clean === 'qoder-cn') return 'icons/logo_qoder.png';
  if (clean === 'qwen' || clean === 'qwen-code' || clean === 'bailian' || clean === 'dashscope') return 'icons/logo_qwen.svg';
  if (clean === 'qwenpaw') return 'icons/logo_qwenpaw.png';
  if (clean === 'auggie' || clean === 'augment') return 'icons/logo_auggie.svg';
  if (clean === 'codebuddy') return 'icons/logo_codebuddy.png';
  if (clean === 'goose') return 'icons/logo_goose.svg';
  return '';
}

function hsvToHex(hDeg: number, s: number, v: number): string {
  const c: number = v * s;
  const hh: number = ((hDeg % 360) + 360) % 360 / 60;
  const x: number = c * (1 - Math.abs((hh % 2) - 1));
  const m: number = v - c;
  let r1: number = 0;
  let g1: number = 0;
  let b1: number = 0;
  if (hh < 1) {
    r1 = c; g1 = x; b1 = 0;
  } else if (hh < 2) {
    r1 = x; g1 = c; b1 = 0;
  } else if (hh < 3) {
    r1 = 0; g1 = c; b1 = x;
  } else if (hh < 4) {
    r1 = 0; g1 = x; b1 = c;
  } else if (hh < 5) {
    r1 = x; g1 = 0; b1 = c;
  } else {
    r1 = c; g1 = 0; b1 = x;
  }
  const r: number = Math.min(255, Math.max(0, Math.round((r1 + m) * 255)));
  const g: number = Math.min(255, Math.max(0, Math.round((g1 + m) * 255)));
  const b: number = Math.min(255, Math.max(0, Math.round((b1 + m) * 255)));
  const rh: string = r.toString(16).padStart(2, '0');
  const gh: string = g.toString(16).padStart(2, '0');
  const bh: string = b.toString(16).padStart(2, '0');
  return `#${rh}${gh}${bh}`;
}

export function agentFallbackColorHex(agentId: string): string {
  const key: string = normalizeAgentKey(agentId);
  let hash: number = 5381;
  for (let i = 0; i < key.length; i++) {
    hash = ((hash << 5) + hash + key.charCodeAt(i)) & 0x7fffffff;
  }
  const hue: number = hash % 360;
  return hsvToHex(hue, 0.55, 0.78);
}

export function agentInitialText(agentId: string): string {
  const trimmed: string = agentId.trim();
  if (trimmed.length === 0) return 'A';
  for (let i = 0; i < trimmed.length; i++) {
    const ch: string = trimmed.charAt(i);
    if ((ch >= 'A' && ch <= 'Z') || (ch >= 'a' && ch <= 'z') || (ch >= '0' && ch <= '9') || trimmed.charCodeAt(i) > 127) {
      return ch.toUpperCase();
    }
  }
  return trimmed.charAt(0).toUpperCase();
}

export function rawfileIconForConnector(connectorId: string): string {
  const clean: string = connectorId.trim().toLowerCase().replace(/-/g, '_');
  const known: Array<string> = [
    'airtable', 'amplitude', 'apify', 'aws_knowledge', 'canva',
    'cloudflare_docs', 'context7', 'deepwiki', 'exa', 'fireflies',
    'github', 'gitmcp', 'granola', 'huggingface', 'jina',
    'linear', 'microsoft_learn', 'monday', 'neon', 'notion',
    'posthog', 'sentry', 'tavily', 'todoist', 'vercel',
  ];
  for (let i = 0; i < known.length; i++) {
    if (clean === known[i] || clean.includes(known[i])) {
      return `icons/connector_${known[i]}.png`;
    }
  }
  return '';
}

export function rawfileIconForChannel(kind: string): string {
  const clean: string = kind.trim().toLowerCase();
  if (clean === 'feishu' || clean === 'lark') return 'icons/channel_feishu.svg';
  if (clean === 'weixin' || clean === 'wechat') return 'icons/channel_weixin.svg';
  if (clean === 'telegram') return 'icons/channel_telegram.svg';
  return '';
}

// --- Signature 3-Beam Hermesh Mark (Components.swift:423-448) ---

@Component
struct MarkBeam {
  @Prop sizeVp: number;
  @Prop beam: number;
  @Prop motion: string;
  @Prop isDark: boolean;
  @Prop mono: boolean;
  @Prop monoHex: string;
  @State private phase: number = 0;

  private start(): void {
    if (this.motion === '') return;
    if (this.motion === 'seq') {
      this.getUIContext().keyframeAnimateTo({ iterations: -1, delay: this.beam * 400 }, [
        { duration: 360, curve: Curve.Linear, event: () => { this.phase = 1; } },
        { duration: 360, curve: Curve.Linear, event: () => { this.phase = 0; } },
        { duration: 480, event: () => { this.phase = 0; } },
      ]);
    } else if (this.motion === 'wait') {
      this.getUIContext().animateTo({ duration: 2400, iterations: -1, playMode: PlayMode.Alternate,
        curve: Curve.EaseInOut }, () => { this.phase = 1; });
    } else {
      this.getUIContext().animateTo({ duration: 1600, iterations: -1, curve: Curve.EaseInOut },
        () => { this.phase = 1; });
    }
  }

  private beamOpacity(): number {
    const base = this.mono ? 1 : this.isDark ? 0.6 : 0.72;
    if (this.motion === 'wait') return base * (0.6 + 0.4 * this.phase);
    if (this.motion === 'seq') return (0.28 + 0.72 * this.phase) * (this.mono ? 1 : base / 0.72);
    if (this.motion === 'pulse') return this.mono ? 0.28 : 0.26;
    return this.mono ? (this.beam === 1 ? 0.68 : 0.88) : this.isDark ? 0.66 : 0.78;
  }

  @Builder
  bar(length: number) {
    Row()
      .width(this.sizeVp * length / 104)
      .height(this.sizeVp * 12 / 104)
      .borderRadius(this.sizeVp * 6 / 104)
      .linearGradient({ direction: GradientDirection.Right, colors: [
        [this.mono ? this.monoHex : this.isDark ? '#22E1C9' : '#0891B2', 0],
        [this.mono ? this.monoHex : this.isDark ? '#3E7BFF' : '#2F6BF0', 0.5],
        [this.mono ? this.monoHex : this.isDark ? '#7B61FF' : '#6D3CF0', 1],
      ] })
  }

  build() {
    Stack() {
      Stack() {
        Stack() {
          this.bar(86)
        }.opacity(this.beamOpacity())
        if (this.motion === 'pulse') {
          Stack() {
            this.bar(31)
          }.translate({ x: this.sizeVp * 60 / 104 * (2 * this.phase - 1) })
        }
      }
      .borderRadius(this.sizeVp * 6 / 104)
      .clip(true)
      .translate({ y: this.sizeVp * (10 + (this.motion === 'wait' ? 9 * (1 - 0.65 * this.phase) : 0)) / 104 })
    }
    .width(this.sizeVp).height(this.sizeVp)
    .rotate({ angle: this.beam * 60 })
    .blendMode(this.mono || this.motion !== '' ? BlendMode.SRC_OVER : this.isDark ? BlendMode.PLUS : BlendMode.MULTIPLY)
    .onAppear(() => { this.start(); })
  }
}

@Component
export struct HermeshMarkView {
  @Prop sizeVp: number = 22;
  @Prop mono: boolean = false;
  @Prop monoHex: string = '#8E8E93';
  @Prop isDark: boolean = false;

  @Prop motion: string = '';

  build() {
    Stack() {
      ForEach([0, 1, 2], (beam: number) => {
        MarkBeam({ beam: beam, sizeVp: this.sizeVp, mono: this.mono, monoHex: this.monoHex,
          isDark: this.isDark, motion: this.motion })
      }, (beam: number) => this.motion + beam.toString())
    }
    .width(this.sizeVp).height(this.sizeVp)
    .blendMode(BlendMode.SRC_OVER, BlendApplyType.OFFSCREEN)
  }
}

// --- Animated 3-Beam Hermesh MovingMark (Loading.swift:22-134) ---

@Component
export struct MovingMarkView {
  @Prop sizeVp: number = 22;
  @Prop motion: string = 'pulse'; // 'pulse' | 'seq' | 'wait'
  @Prop isDark: boolean = false;
  @Prop mono: boolean = false;
  @Prop monoHex: string = '#8E8E93';

  @State private backgroundPaused: boolean = false;
  private storeUnsub: (() => void) | null = null;

  aboutToAppear(): void {
    this.backgroundPaused = AppStore.instance.isBackgrounded;
    this.storeUnsub = AppStore.instance.subscribe(() => {
      this.backgroundPaused = AppStore.instance.isBackgrounded;
    });
  }

  aboutToDisappear(): void {
    if (this.storeUnsub !== null) {
      this.storeUnsub();
      this.storeUnsub = null;
    }
  }

  build() {
    HermeshMarkView({ sizeVp: this.sizeVp, mono: this.mono, monoHex: this.monoHex, isDark: this.isDark,
      motion: this.backgroundPaused ? '' : this.motion === 'seq' || this.motion === 'wait' ? this.motion : 'pulse' })
  }
}

// --- Her Small Cat (monochrome outline OR full-color shaded lavender plush cat, DrawerView.swift & HerAvatar.swift) ---

@Component
export struct HerSmallCatView {
  @Prop sizeVp: number = 20;
  @Prop strokeHex: string = '#111113';
  @Prop filled: boolean = false;

  build() {
    if (this.filled) {
      Image($r('app.media.her_cat')).width(this.sizeVp).height(this.sizeVp)
    } else {
      Shape() {
        Path().commands('M5.2 7.2L4.3 3.4L7.9 5.4Q10 4.85 12.1 5.4L15.7 3.4L14.8 7.2Q16.35 9.1 16.6 12C16.6 15.1 14 16.8 10 16.8C6 16.8 3.4 15.1 3.4 12Q3.65 9.1 5.2 7.2Z')
          .fill(Color.Transparent).stroke(this.strokeHex).strokeWidth(1.65).strokeLineJoin(LineJoinStyle.Round)
        Path().commands('M6.75 11.3a1.05 1.05 0 1 0 2.1 0a1.05 1.05 0 1 0 -2.1 0ZM11.15 11.3a1.05 1.05 0 1 0 2.1 0a1.05 1.05 0 1 0 -2.1 0Z')
          .fill(this.strokeHex)
      }
      .viewPort({ x: 0, y: 0, width: 20, height: 20 })
      .width(this.sizeVp).height(this.sizeVp)
    }
  }
}

// --- Full-Bleed AgentLogoView (Components.swift:71-136) ---

@Component
export struct AgentLogoView {
  @Prop agentId: string = '';
  @Prop sizeVp: number = 24;
  @Prop isDark: boolean = false;
  @Prop running: boolean = false;
  @Prop elevatedShadow: boolean = false;
  private radiusVp(): number {
    return Math.max(4, Math.round(this.sizeVp * 0.26));
  }

  private isHer(): boolean {
    return normalizeAgentKey(this.agentId) === 'her';
  }

  private iconPath(): string {
    return rawfileIconForAgent(this.agentId);
  }

  @Builder
  renderLogoBody() {
    if (this.isHer()) {
      Stack({ alignContent: Alignment.Center }) {
        HerSmallCatView({
          sizeVp: this.sizeVp,
          filled: true,
        })
      }
      .width(this.sizeVp)
      .height(this.sizeVp)
    } else if (this.iconPath().length > 0) {
      Stack({ alignContent: Alignment.Center }) {
        Image($rawfile(this.iconPath()))
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Cover)
      }
      .width(this.sizeVp)
      .height(this.sizeVp)
      .backgroundColor('#FFFFFF')
      .borderRadius(this.radiusVp())
      .clip(true)
      .shadow(
        this.elevatedShadow && !this.isDark
          ? { radius: 8, color: '#18000000', offsetX: 0, offsetY: 3 }
          : { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
      )
    } else {
      Stack({ alignContent: Alignment.Center }) {
        Text(agentInitialText(this.agentId))
          .fontSize(Math.max(9, Math.round(this.sizeVp * 0.5)))
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
          .textAlign(TextAlign.Center)
      }
      .width(this.sizeVp)
      .height(this.sizeVp)
      .backgroundColor(agentFallbackColorHex(this.agentId))
      .borderRadius(this.radiusVp())
      .clip(true)
      .border({
        width: 0.5,
        color: this.isDark ? '#26FFFFFF' : '#14000000',
      })
      .shadow(
        this.elevatedShadow && !this.isDark
          ? { radius: 8, color: '#18000000', offsetX: 0, offsetY: 3 }
          : { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
      )
    }
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      this.renderLogoBody()
      if (this.running) {
        Progress({ value: 0, type: ProgressType.Ring })
          .style({ status: ProgressStatus.LOADING, strokeWidth: 1.35, shadow: false })
          .color($r('sys.color.ohos_id_color_emphasize'))
          .backgroundColor(Color.Transparent)
          .width(this.sizeVp + 4)
          .height(this.sizeVp + 4)
          .hitTestBehavior(HitTestMode.None)
          .accessibilityLevel('no')
      }
    }
    .width(this.sizeVp)
    .height(this.sizeVp)
    .clip(false)
  }
}

// --- EnvironmentBadgeView: Lit/Unlit MacBook, Mac Studio/mini, Desktop, Linux Rack, Windows (EnvironmentBadge.swift) ---

@Component
export struct EnvironmentBadgeView {
  @Prop visualKind: string = '';

  private overviewArt(): Resource {
    if (this.visualKind === 'linux_ubuntu') return $r('app.media.overview_linux_ubuntu');
    if (this.visualKind === 'linux_debian') return $r('app.media.overview_linux_debian');
    if (this.visualKind === 'linux_arch') return $r('app.media.overview_linux_arch');
    if (this.visualKind === 'linux_nixos') return $r('app.media.overview_linux_nixos');
    if (this.visualKind === 'windows') return $r('app.media.overview_windows');
    if (this.visualKind === 'macbook') return $r('app.media.overview_macbook');
    if (this.visualKind === 'mac_mini') return $r('app.media.overview_mac_mini');
    if (this.visualKind === 'mac_studio') return $r('app.media.overview_mac_studio');
    if (this.visualKind === 'mac_pro') return $r('app.media.overview_mac_pro');
    if (this.visualKind === 'imac') return $r('app.media.overview_imac');
    return $r('app.media.overview_linux');
  }

  @Prop platform: string = 'macos';
  @Prop machineName: string = '';
  @Prop online: boolean = true;
  @Prop connectionState: string = '';
  @Prop sizeVp: number = 34;
  @Prop tiled: boolean = true;
  @Prop showDot: boolean = true;
  @Prop isDark: boolean = false;

  private detectKind(): string {
    const plat: string = this.platform.trim().toLowerCase();
    const name: string = this.machineName.trim().toLowerCase();
    const combined: string = `${plat} ${name}`;
    if (name.includes('windows') || plat === 'windows' || plat === 'win32' || plat === 'win' || plat === 'win64') {
      return 'windows';
    }
    if (
      combined.includes('linux') ||
      combined.includes('ubuntu') ||
      combined.includes('debian') ||
      combined.includes('arch') ||
      combined.includes('nix') ||
      combined.includes('server') ||
      combined.includes('vps') ||
      combined.includes('cloud')
    ) {
      if (combined.includes('ubuntu')) return 'linux_ubuntu';
      if (combined.includes('debian')) return 'linux_debian';
      if (combined.includes('nixos') || combined.includes('nix')) return 'linux_nixos';
      if (combined.includes('archlinux') || combined.includes('arch')) return 'linux_arch';
      return 'linux';
    }
    if (name.includes('studio') || plat === 'macstudio') return 'mac_studio';
    if (name.includes('mini') || plat === 'macmini') return 'mac_mini';
    if (name.includes('mac pro') || name.includes('macpro') || name.includes('mac_pro') || plat === 'macpro') return 'mac_pro';
    if (name.includes('imac') || name.includes('desktop') || plat === 'desktop' || (name.includes('pro') && name.includes('desk'))) return 'desktop';
    return 'macbook';
  }

  private visualState(): string {
    if (this.connectionState.length > 0) return this.connectionState;
    return this.online ? 'online' : 'offline';
  }

  private isLitVisual(): boolean {
    const st: string = this.visualState();
    return st === 'online' || st === 'slow' || st === 'connecting' || st === 'paused';
  }

  private foreground(): string {
    if (this.isLitVisual()) return this.isDark ? '#E8ECF6' : '#273042';
    return this.isDark ? '#787882' : '#8E8E96';
  }

  private tileColor(top: boolean): string {
    if (!this.isLitVisual()) return this.isDark ? '#1D1D22' : '#F3F3F7';
    if (this.isDark) return top ? '#282A34' : '#1C1D24';
    return top ? '#FFFFFF' : '#EDF2FA';
  }

  // Match EnvironmentBadge.swift ubuntuArt, including the unlit disc and mark.
  private ubuntuDisc(start: boolean): string {
    if (!this.isLitVisual()) return this.isDark ? '#424242' : '#ADADAD';
    return start ? '#FF6633' : '#DE4714';
  }

  private distroColor(kind: string): string {
    if (!this.isLitVisual()) return this.isDark ? '#3D3D44' : '#C9C9D1';
    if (kind === 'linux_debian') return '#D70A53';
    if (kind === 'linux_arch') return '#1793D1';
    return '#5277C3';
  }

  private distroInk(kind: string): string {
    if (this.isLitVisual()) return '#FFFFFF';
    if (kind === 'linux_ubuntu') return this.isDark ? '#242424' : '#7A7A7A';
    if (!this.isDark) return '#F3F3F7';
    return kind === 'linux_arch' || kind === 'linux_nixos' ? '#A6A6AE' : '#8E8E96';
  }

  // Preserve the distinct distribution and enclosure marks in their original 36 vp viewport.
  @Builder
  device(kind: string) {
    if (kind === 'desktop' || kind === 'macbook' || kind === 'linux') {
      SymbolGlyph(kind === 'desktop' ? $r('sys.symbol.desktop') :
        kind === 'linux' ? $r('sys.symbol.externaldrive_3') : $r('sys.symbol.pc'))
        .fontSize(this.sizeVp * 0.64)
        .fontColor([this.foreground()])
    } else if (kind === 'linux_ubuntu') {
      Stack({ alignContent: Alignment.Center }) {
        Row()
          .width(this.sizeVp * 0.6).height(this.sizeVp * 0.6)
          .borderRadius(this.sizeVp * 0.3)
          .linearGradient({
            direction: GradientDirection.RightBottom,
            colors: [[this.ubuntuDisc(true), 0], [this.ubuntuDisc(false), 1]],
          })
        Image($r('app.media.ubuntu_mark'))
          .width(this.sizeVp * 0.6).height(this.sizeVp * 0.6)
          .fillColor(this.distroInk(kind))
      }
      .width(this.sizeVp).height(this.sizeVp)
    } else if (kind.startsWith('linux_')) {
      Stack() {
        Circle().width(this.sizeVp * 0.6).height(this.sizeVp * 0.6).fill(this.distroColor(kind))
        Shape() {
          if (kind === 'linux_arch') {
            Path().commands('M18 9.6L26 26L20.8 23.4L18 26.8L15.2 23.4L10 26Z')
              .fill(this.distroInk(kind))
          } else {
            Path().commands(kind === 'linux_debian' ?
              'M12.3 15.09A6.4 6.4 0 1 1 12.3 20.91M21.04 18.99A3.2 3.2 0 1 1 18 14.8' :
              'M11.94 14.5L24.06 21.5M18 11V25M24.06 14.5L11.94 21.5')
              .fill(Color.Transparent).stroke(this.distroInk(kind)).strokeWidth(1.8).strokeLineCap(LineCapStyle.Round)
          }
        }
        .viewPort({ x: 0, y: 0, width: 36, height: 36 })
        .width(this.sizeVp).height(this.sizeVp)
      }
    } else {
      Shape() {
        if (kind === 'windows') {
          Rect().width(19).height(13.5).radius(2.2).position({ x: 8.5, y: 9 })
          Path().commands('M18 11.8V19.7M12.5 15.75H23.5').strokeWidth(1.2)
          Path().commands('M18 22.5V26.2M13.5 26.2H22.5')
        } else if (kind === 'mac_studio') {
          Rect().width(21.2).height(11.2).radius(3.2).position({ x: 7.4, y: 12.2 })
          Path().commands('M11 17.8H16.2')
        } else if (kind === 'mac_mini') {
          Rect().width(18.8).height(10.4).radius(2.4).position({ x: 8.6, y: 12.8 })
          Circle().width(3.2).height(3.2).position({ x: 16.4, y: 14.8 })
        } else {
          Rect().width(15.2).height(21.6).radius(3).position({ x: 10.4, y: 7.2 })
          ForEach([0, 1, 2, 3, 4, 5], (index: number) => {
            Circle().width(2.7).height(2.7).strokeWidth(1.05)
              .position({ x: 13.85 + (index % 2) * 5.6, y: 12.65 + Math.floor(index / 2) * 4.2 })
          })
        }
        if (kind !== 'windows') {
          Circle().width(2).height(2).strokeWidth(0).fill(this.isLitVisual() ? '#22C55E' : this.foreground())
            .position({ x: kind === 'mac_pro' ? 17 : kind === 'mac_mini' ? 23.2 : 22.8,
              y: kind === 'mac_pro' ? 9 : kind === 'mac_mini' ? 18.6 : 16.8 })
        }
      }
      .viewPort({ x: 0, y: 0, width: 36, height: 36 })
      .width(this.sizeVp).height(this.sizeVp)
      .fill(Color.Transparent).stroke(this.foreground()).strokeWidth(1.65).strokeLineCap(LineCapStyle.Round)
    }
  }

  private dotColor(state: string): string {
    if (state === 'online') return '#22C55E';
    if (state === 'slow' || state === 'paused') return '#F59E0B';
    if (state === 'unreachable') return '#DC2626';
    return 'transparent';
  }

  build() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      Stack() {
        if (this.tiled) {
          Row()
            .width(this.sizeVp * 34 / 36).height(this.sizeVp * 34 / 36)
            .linearGradient({ direction: GradientDirection.Bottom, colors: [[this.tileColor(true), 0], [this.tileColor(false), 1]] })
            .border({ width: this.sizeVp * 0.8 / 36, radius: this.sizeVp * 9.5 / 36,
              color: this.isDark ? (this.isLitVisual() ? '#3A3D4A' : '#2A2A32') : (this.isLitVisual() ? '#D5DCE8' : '#E3E3E9') })
        }
        // EnvironmentBadge.sm uses a 15pt art box inside the existing badge.
        if (this.visualKind.length > 0) {
          Image(this.overviewArt())
            .width(15).height(15)
            .objectFit(ImageFit.Contain)
            .grayscale(this.isLitVisual() ? 0 : 1)
            .opacity(this.isLitVisual() ? 1 : this.isDark ? 0.4 : 0.6)
        } else {
          this.device(this.detectKind())
        }
      }
      .width(this.sizeVp).height(this.sizeVp)
      .opacity(this.visualState() === 'connecting' || this.visualState() === 'paused' ? 0.9 : 1)
      if (this.showDot) {
        Stack() {
          if (this.visualState() === 'connecting') {
            LoadingProgress().color('#F59E0B').width('85%').height('85%')
          } else {
            Circle()
              .width('69%').height('69%')
              .fill(this.dotColor(this.visualState()))
              .stroke(this.isDark ? '#6E6E77' : '#9A9AA2')
              .strokeWidth(this.dotColor(this.visualState()) === 'transparent' ? this.sizeVp * 1.6 / 36 : 0)
          }
        }
        .width(this.sizeVp * 10.4 / 36)
        .height(this.sizeVp * 10.4 / 36)
        .backgroundColor(this.isDark ? '#17171A' : '#FFFFFF')
        .borderRadius(this.sizeVp)
        .margin({ right: this.sizeVp * (this.tiled ? 0.6 : 1.3) / 36, bottom: this.sizeVp * (this.tiled ? 0.6 : 1.3) / 36 })
        .hitTestBehavior(HitTestMode.None)
      }
    }
  }
}

// --- TrustedShieldGlyphView (checkmark.shield.fill) ---

@Component
export struct TrustedShieldGlyphView {
  @Prop sizeVp: number = 18;
  @Prop color: string = '#16794B';
  @Prop checkColor: string = '#FFFFFF';

  build() {
    SymbolGlyph($r('sys.symbol.checkmark_shield_fill'))
      .fontSize(this.sizeVp)
      .renderingStrategy(SymbolRenderingStrategy.MULTIPLE_COLOR)
      .fontColor([this.color, this.checkColor])
  }
}

// --- FolderBadgeIconView (FolderBrowser.swift:225-244) ---

@Component
export struct FolderBadgeIconView {
  @Prop sizeVp: number = 22;
  @Prop color: string = '#3D5BFF';
  @Prop badge: string = ''; // '' | 'git' | 'lock'
  @Prop cutoutHex: string = '#FFFFFF';

  private badgeContainerSize(): number {
    return Math.max(10, Math.round(this.sizeVp * 0.48));
  }

  private badgeGlyphSize(): number {
    return Math.max(7, Math.round(this.sizeVp * 0.36));
  }

  build() {
    if (this.badge.length === 0) {
      SymbolGlyph($r('sys.symbol.folder_fill'))
        .fontSize(this.sizeVp)
        .fontColor([this.color])
    } else {
      Stack({ alignContent: Alignment.BottomEnd }) {
        SymbolGlyph($r('sys.symbol.folder_fill'))
          .fontSize(this.sizeVp)
          .fontColor([this.color])
        Stack() {
          if (this.badge === 'lock') {
            SymbolGlyph($r('sys.symbol.lock_fill'))
              .fontSize(this.badgeGlyphSize())
              .fontColor([this.color])
          } else {
            SharedGitDeliveryGlyphView({
              state: 'branch',
              sizeVp: this.badgeGlyphSize(),
              color: this.color,
            })
          }
        }
        .width(this.badgeContainerSize())
        .height(this.badgeContainerSize())
        .borderRadius(this.badgeContainerSize() / 2)
        .backgroundColor(this.cutoutHex)
        .alignContent(Alignment.Center)
        .offset({ x: 2, y: 2 })
      }
      .width(this.sizeVp)
      .height(this.sizeVp)
    }
  }
}

// --- SharedGitDeliveryGlyphView (Octicon Git PR / Merged / Pushed / Unpushed / Branch) ---

@Component
export struct SharedGitDeliveryGlyphView {
  @Prop state: string = 'branch'; // 'merged' | 'pr_open' | 'pushed' | 'unpushed' | 'dirty' | 'branch'
  @Prop sizeVp: number = 15;
  @Prop color: string = '';
  @Prop isDark: boolean = false;

  private resolvedColor(): string {
    if (this.color.length > 0) return this.color;
    const p: HermeshPalette = this.isDark ? DARK_PALETTE : LIGHT_PALETTE;
    if (this.state === 'merged') return p.gitMerged;
    if (this.state === 'pr_open' || this.state === 'open' || this.state === 'pushed') return p.gitAdd;
    if (this.state === 'unpushed' || this.state === 'dirty' || this.state === 'ahead') return p.gitDirty;
    if (this.state === 'closed') return p.gitDel;
    return p.inkSecondary;
  }

  private commands(): string {
    if (this.state === 'merged') {
      return 'M2.5 3.6a1.7 1.7 0 1 0 3.4 0a1.7 1.7 0 1 0 -3.4 0ZM2.5 12.4a1.7 1.7 0 1 0 3.4 0a1.7 1.7 0 1 0 -3.4 0ZM10.1 8.8a1.7 1.7 0 1 0 3.4 0a1.7 1.7 0 1 0 -3.4 0ZM4.2 5.3L4.2 10.7M4.2 5.3Q4.5 8.8 10.1 8.8';
    } else if (this.state === 'pr_open' || this.state === 'open') {
      return 'M2.5 3.6a1.7 1.7 0 1 0 3.4 0a1.7 1.7 0 1 0 -3.4 0ZM2.5 12.4a1.7 1.7 0 1 0 3.4 0a1.7 1.7 0 1 0 -3.4 0ZM10.1 12.4a1.7 1.7 0 1 0 3.4 0a1.7 1.7 0 1 0 -3.4 0ZM4.2 5.3L4.2 10.7M11.8 10.7L11.8 5.6Q11.8 3.6 9.8 3.6L7.8 3.6M9.3 2.1L7.6 3.6L9.3 5.1';
    } else if (this.state === 'unpushed' || this.state === 'ahead' || this.state === 'dirty') {
      return 'M5.8 10.6a2.2 2.2 0 1 0 4.4 0a2.2 2.2 0 1 0 -4.4 0ZM8.0 8.4L8.0 2.6M5.4 5.1L8.0 2.5L10.6 5.1';
    }
    return 'M2.8 3.5a1.7 1.7 0 1 0 3.4 0a1.7 1.7 0 1 0 -3.4 0ZM2.8 12.5a1.7 1.7 0 1 0 3.4 0a1.7 1.7 0 1 0 -3.4 0ZM9.8 5.2a1.7 1.7 0 1 0 3.4 0a1.7 1.7 0 1 0 -3.4 0ZM4.5 5.2V10.8M11.5 6.9Q11.5 9.4 4.5 9.6';
  }

  build() {
    Shape() {
      Path().commands(this.commands())
        .fill(Color.Transparent).stroke(this.resolvedColor()).strokeWidth(1.45)
        .strokeLineCap(LineCapStyle.Round).strokeLineJoin(LineJoinStyle.Round)
    }
    .viewPort({ x: 0, y: 0, width: 16, height: 16 })
    .width(this.sizeVp).height(this.sizeVp)
  }
}

// --- SessionFileIconView: Extension-Aware Native SymbolGlyph File & Folder Icons ---

@Component
export struct SessionFileIconView {
  @Prop name: string = '';
  @Prop isDir: boolean = false;
  @Prop sizeVp: number = 18;
  @Prop isDark: boolean = false;

  private lowerName(): string {
    const clean: string = this.name.trim().toLowerCase();
    const slashIdx: number = clean.lastIndexOf('/');
    return slashIdx >= 0 ? clean.slice(slashIdx + 1) : clean;
  }

  private ext(): string {
    const base: string = this.lowerName();
    const dotIdx: number = base.lastIndexOf('.');
    return dotIdx >= 0 ? base.slice(dotIdx + 1) : '';
  }

  private resolvedSymbol(): Resource {
    if (this.isDir) {
      return $r('sys.symbol.folder');
    }
    const base: string = this.lowerName();
    const e: string = this.ext();
    const isImg: boolean = e === 'png' || e === 'jpg' || e === 'jpeg' || e === 'webp' || e === 'gif' || e === 'svg' || e === 'heic';
    if (isImg) return $r('sys.symbol.picture');
    if (e === 'pdf') return $r('sys.symbol.pdf_doc');
    const isCode: boolean = e === 'ts' || e === 'tsx' || e === 'ets' || e === 'js' || e === 'jsx' || e === 'mjs' || e === 'swift' || e === 'kt' || e === 'py' || e === 'go' || e === 'rs' || e === 'c' || e === 'cpp' || e === 'h' || e === 'java' || e === 'html' || e === 'css';
    if (isCode) return $r('sys.symbol.code_square');
    const isConfig: boolean = e === 'json' || e === 'json5' || e === 'yaml' || e === 'yml' || e === 'toml' || e === 'xml';
    const isShell: boolean = e === 'sh' || e === 'zsh' || e === 'bash' || base === 'makefile' || base === 'dockerfile';
    if (isConfig || isShell) return $r('sys.symbol.doc_plaintext');
    return $r('sys.symbol.doc_text');
  }

  private resolvedColor(): string {
    const base: string = this.lowerName();
    if (this.isDir) {
      const isTestDir: boolean = base === 'test' || base === 'tests' || base === '__tests__' || base === 'spec';
      return isTestDir
        ? (this.isDark ? '#56C8D8' : '#0F8A9E')
        : (this.isDark ? '#6EA8FE' : '#356EE0');
    }
    const e: string = this.ext();
    const isImg: boolean = e === 'png' || e === 'jpg' || e === 'jpeg' || e === 'webp' || e === 'gif' || e === 'svg' || e === 'heic';
    const isCode: boolean = e === 'ts' || e === 'tsx' || e === 'ets' || e === 'js' || e === 'jsx' || e === 'mjs' || e === 'swift' || e === 'kt' || e === 'py' || e === 'go' || e === 'rs' || e === 'c' || e === 'cpp' || e === 'h' || e === 'java' || e === 'html' || e === 'css';
    const isConfig: boolean = e === 'json' || e === 'json5' || e === 'yaml' || e === 'yml' || e === 'toml' || e === 'xml';
    const isMd: boolean = e === 'md' || e === 'mdx';
    const isShell: boolean = e === 'sh' || e === 'zsh' || e === 'bash' || base === 'makefile' || base === 'dockerfile';
    const isPdf: boolean = e === 'pdf';
    const isOffice: boolean = e === 'docx' || e === 'doc' || e === 'pptx' || e === 'xlsx' || e === 'xls' || e === 'csv';

    if (isImg) return this.isDark ? '#5EEAD4' : '#0D9488';
    if (isCode) return (e === 'swift' || e === 'rs' || e === 'html') ? (this.isDark ? '#FB923C' : '#D95D16') : (this.isDark ? '#78B8FF' : '#2E69C4');
    if (isConfig) return this.isDark ? '#C084FC' : '#7E3AF2';
    if (isMd) return this.isDark ? '#78B8FF' : '#2E69C4';
    if (isShell) return this.isDark ? '#4ADE80' : '#16794B';
    if (isPdf) return this.isDark ? '#F87171' : '#CF333D';
    if (isOffice) return e === 'xlsx' || e === 'xls' || e === 'csv' ? (this.isDark ? '#4ADE80' : '#16794B') : (this.isDark ? '#78B8FF' : '#2E69C4');
    return this.isDark ? '#98989F' : '#636366';
  }

  build() {
    SymbolGlyph(this.resolvedSymbol())
      .fontSize(this.sizeVp)
      .fontColor([this.resolvedColor()])
      .fontWeight(FontWeight.Regular)
  }
}

@Component
export struct RunningTitleView {
  @Prop title: string;
  @Prop titleSize: number;
  @Prop ink: string;
  @Prop accent: string;
  @State shineX: string = '-100%';

  build() {
    Stack({ alignContent: Alignment.Start }) {
      Text(this.title).fontSize(this.titleSize).fontColor(this.ink).maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Row().width('100%').height(24)
        .linearGradient({ direction: GradientDirection.Right, colors: [[Color.Transparent, 0], [this.accent, 0.5], [Color.Transparent, 1]] })
        .translate({ x: this.shineX })
        .blendMode(BlendMode.SRC_ATOP)
        .onAppear(() => {
          this.getUIContext().animateTo({ duration: 1800, iterations: -1, curve: Curve.Linear }, () => {
            this.shineX = '100%';
          });
        })
    }.clip(true).blendMode(BlendMode.SRC_OVER, BlendApplyType.OFFSCREEN)
  }
}

// --- ActivityBarView: declarative sweeping activity bar (Overview running tile, 1.7s loop) ---

@Component
struct ActivitySweep {
  @Prop fillColor: string;
  @State private runX: string = '-38%';

  build() {
    Row()
      .width('38%').height(3)
      .borderRadius(1.5)
      .backgroundColor(this.fillColor)
      .margin({ left: this.runX })
      .onAppear(() => {
        this.getUIContext().animateTo({ duration: 1700, iterations: -1, curve: Curve.EaseInOut },
          () => { this.runX = '100%'; });
      })
  }
}

@Component
export struct ActivityBarView {
  @Prop paused: boolean = false;
  @Prop trackColor: string = '#F4F4F7';
  @Prop fillColor: string = '#5F6B85';

  build() {
    Row() {
      if (this.paused) {
        Row().width('38%').height(3).borderRadius(1.5).backgroundColor(this.fillColor).margin({ left: '50%' })
      } else {
        ActivitySweep({ fillColor: this.fillColor })
      }
    }
    .width('100%')
    .height(3)
    .borderRadius(1.5)
    .backgroundColor(this.trackColor)
    .clip(true)
  }
}

@Component
struct RunningDot {
  @Prop delayMs: number = 0;
  @Prop diameter: number = 3.8;
  @Prop amplitude: number = 2.4;
  @Prop color: string = '#FF9500';
  @State phase: number = -1;

  build() {
    Circle()
      .width(this.diameter)
      .height(this.diameter)
      .fill(this.color)
      .opacity(0.725 + 0.275 * this.phase)
      .translate({ y: this.amplitude * this.phase })
      .onAppear(() => {
        this.getUIContext().animateTo({
          duration: 600, delay: this.delayMs, iterations: -1, playMode: PlayMode.Alternate, curve: Curve.EaseInOut,
        }, () => { this.phase = 1; });
      })
  }
}

@Component
export struct RunningWaveDotsView {
  @Prop widthVp: number = 18;
  @Prop heightVp: number = 12;
  @Prop dotSizeVp: number = 3.8;
  @Prop color: string = '#FF9500';

  build() {
    Row() {
      ForEach([0, 1, 2], (index: number) => {
        RunningDot({
          delayMs: index * 400, color: this.color, diameter: this.dotSizeVp,
          amplitude: Math.min(2.4, (this.heightVp - this.dotSizeVp) * 0.45),
        })
      })
    }
    .width(this.widthVp)
    .height(this.heightVp)
    .justifyContent(FlexAlign.SpaceBetween)
  }
}

// Maps Hermesh symbol names to native HarmonyOS `sys.symbol.*` resources (verified against OHOS SDK sysResource.js).
export function resolveSystemSymbol(rawName: string): Resource | null {
  const n: string = rawName.trim().toLowerCase();
  switch (n) {
    case 'faceid':
      return $r('sys.symbol.person_filled_viewfinder');
    case 'arrow.clockwise':
    case 'refresh':
      return $r('sys.symbol.arrow_clockwise');
    case 'arrow.counterclockwise':
      return $r('sys.symbol.arrow_counterclockwise');
    case 'arrow.uturn.backward':
    case 'undo':
      return $r('sys.symbol.undo');
    case 'arrow.left.arrow.right':
      return $r('sys.symbol.arrow_left_arrow_right');
    case 'arrow.up':
      return $r('sys.symbol.arrow_up');
    case 'arrow.down':
      return $r('sys.symbol.arrow_down');
    case 'arrow.left':
      return $r('sys.symbol.arrow_left');
    case 'arrow.right':
      return $r('sys.symbol.arrow_right');
    case 'arrow.up.right':
      return $r('sys.symbol.arrow_up_right');
    case 'arrow.up.right.square':
      return $r('sys.symbol.arrow_right_up_and_square');
    case 'arrow.down.right.and.arrow.up.left':
    case 'collapse.diagonal':
      return $r('sys.symbol.arrow_down_right_and_arrow_up_left');
    case 'arrow.up.left.and.arrow.down.right':
    case 'expand.diagonal':
      return $r('sys.symbol.arrow_up_left_and_arrow_down_right');
    case 'arrowshape.turn.up.left':
    case 'reply':
      return $r('sys.symbol.arrowshape_turn_up_left');
    case 'chevron.left':
      return $r('sys.symbol.chevron_left');
    case 'chevron.right':
      return $r('sys.symbol.chevron_right');
    case 'chevron.up':
      return $r('sys.symbol.chevron_up');
    case 'chevron.down':
      return $r('sys.symbol.chevron_down');
    case 'sidebar.left':
    case 'sidebar.right':
      return $r('sys.symbol.open_sidebar');
    case 'sidebar.menu':
    case 'menu':
      return $r('sys.symbol.line_3_horizontal');
    case 'ellipsis':
    case 'more':
      return $r('sys.symbol.more');
    case 'magnifyingglass':
    case 'search':
      return $r('sys.symbol.magnifyingglass');
    case 'xmark':
    case 'close':
      return $r('sys.symbol.xmark');
    case 'xmark.circle.fill':
      return $r('sys.symbol.xmark_circle_fill');
    case 'plus':
      return $r('sys.symbol.plus');
    case 'minus':
      return $r('sys.symbol.minus');
    case 'checkmark':
      return $r('sys.symbol.checkmark');
    case 'checkmark.circle':
      return $r('sys.symbol.checkmark_circle');
    case 'checkmark.circle.fill':
      return $r('sys.symbol.checkmark_circle_fill');
    case 'checkmark.shield':
      return $r('sys.symbol.checkmark_shield');
    case 'checkmark.square':
      return $r('sys.symbol.checkmark_square');
    case 'shield':
      return $r('sys.symbol.security_shield');
    case 'shield.check.fill':
      return $r('sys.symbol.checkmark_shield_fill');
    case 'trash':
      return $r('sys.symbol.trash');
    case 'archivebox':
      return $r('sys.symbol.archivebox');
    case 'pencil':
      return $r('sys.symbol.pencil_line');
    case 'compose':
    case 'square.and.pencil':
      return $r('sys.symbol.square_and_pencil');
    case 'doc.on.doc':
    case 'copy':
      return $r('sys.symbol.rectangle_on_rectangle');
    case 'doc':
      return $r('sys.symbol.doc');
    case 'doc.text':
      return $r('sys.symbol.doc_text');
    case 'folder':
      return $r('sys.symbol.folder');
    case 'folder.fill':
      return $r('sys.symbol.folder_fill');
    case 'gear':
    case 'gearshape':
    case 'settings':
      return $r('sys.symbol.gearshape');
    case 'bell':
      return $r('sys.symbol.bell');
    case 'bell.slash':
      return $r('sys.symbol.bell_slash');
    case 'pin':
      return $r('sys.symbol.pin');
    case 'pin.fill':
      return $r('sys.symbol.pin_fill');
    case 'pin.slash':
      return $r('sys.symbol.pin_slash');
    case 'link':
      return $r('sys.symbol.link');
    case 'lock':
      return $r('sys.symbol.lock');
    case 'lock.fill':
      return $r('sys.symbol.lock_fill');
    case 'key':
      return $r('sys.symbol.key');
    case 'key.fill':
      return $r('sys.symbol.key_fill');
    case 'eye':
      return $r('sys.symbol.eye');
    case 'eye.slash':
      return $r('sys.symbol.eye_slash');
    case 'paperclip':
      return $r('sys.symbol.paperclip');
    case 'photo':
    case 'image':
      return $r('sys.symbol.picture');
    case 'qrcode':
      return $r('sys.symbol.qrcode');
    case 'qrcode.viewfinder':
    case 'viewfinder':
      return $r('sys.symbol.barcode_viewfinder');
    case 'wifi':
      return $r('sys.symbol.wifi');
    case 'wifi.slash':
      return $r('sys.symbol.wifi_slash');
    case 'share':
    case 'square.and.arrow.up':
      return $r('sys.symbol.share');
    case 'tray':
      return $r('sys.symbol.inbox');
    case 'play.fill':
      return $r('sys.symbol.play_fill');
    case 'play.circle':
      return $r('sys.symbol.play_circle');
    case 'pause.circle.fill':
      return $r('sys.symbol.pause_circle_fill');
    case 'stop.circle':
      return $r('sys.symbol.stop_circle');
    case 'stop.fill':
      return $r('sys.symbol.square_fill');
    case 'square':
      return $r('sys.symbol.square');
    case 'person':
      return $r('sys.symbol.person');
    case 'person.fill':
      return $r('sys.symbol.person_fill');
    case 'person.2':
      return $r('sys.symbol.person_2');
    case 'person.2.fill':
      return $r('sys.symbol.person_2_fill');
    case 'person.badge.plus':
      return $r('sys.symbol.person_badge_plus');
    case 'person.crop.circle':
    case 'person.crop.circle.fill':
      return $r('sys.symbol.person_crop_circle_fill');
    case 'delete.left':
    case 'backspace':
      return $r('sys.symbol.delete_left');
    case 'return':
      return $r('sys.symbol.return_down_left');
    case 'brain':
      return $r('sys.symbol.AI_deep_thinking');
    case 'code':
      return $r('sys.symbol.code');
    case 'browser':
    case 'macwindow':
      return $r('sys.symbol.website');
    case 'keyboard':
      return $r('sys.symbol.keyboard');
    case 'display':
      return $r('sys.symbol.display');
    case 'desktopcomputer':
      return $r('sys.symbol.desktop');
    case 'laptopcomputer':
      return $r('sys.symbol.pc');
    case 'laptopcomputer.and.iphone':
      return $r('sys.symbol.pc_and_phone_fill');
    case 'iphone':
      return $r('sys.symbol.phone');
    case 'externaldrive':
      return $r('sys.symbol.externaldrive');
    case 'safari':
      return $r('sys.symbol.compass');
    case 'bubble.left':
    case 'chat':
    case 'text.bubble':
      return $r('sys.symbol.ellipsis_message');
    case 'line.3.horizontal.decrease':
    case 'filter':
      return $r('sys.symbol.funnel');
    case 'list.bullet.clipboard':
      return $r('sys.symbol.text_clipboard');
    case 'checklist':
      return $r('sys.symbol.list_checkmask');
    case 'gauge':
      return $r('sys.symbol.gauge_with_dots_needle_33percent');
    case 'layers':
    case 'square.stack.3d.up':
      return $r('sys.symbol.square_stack_3d');
    case 'highlighter':
      return $r('sys.symbol.highlighter_line');
    case 'hand.raised':
      return $r('sys.symbol.hand_raised_fingers_spread');
    case 'hand.tap':
    case 'touch':
      return $r('sys.symbol.hand_point_up_tap');
    case 'trackpad':
      return $r('sys.symbol.touchpad');
    case 'puzzle':
    case 'puzzlepiece':
    case 'puzzlepiece.extension':
      return $r('sys.symbol.puzzle');
    case 'connector':
    case 'powerplug':
      return $r('sys.symbol.powercord');
    case 'biometric':
      return $r('sys.symbol.touchid');
    case 'appearance':
    case 'circle.lefthalf.filled':
      return $r('sys.symbol.contrast');
    case 'clock':
      return $r('sys.symbol.clock');
    case 'waveform':
      return $r('sys.symbol.waveform');
    case 'chart.bar':
      return $r('sys.symbol.histogram');
    case 'wifi.exclamationmark':
      return $r('sys.symbol.wifi_badge_exclamationmark');
    case 'book':
      return $r('sys.symbol.book');
    case 'bookmark':
      return $r('sys.symbol.bookmark');
    case 'bolt':
      return $r('sys.symbol.bolt');
    case 'bolt.fill':
      return $r('sys.symbol.bolt_fill');
    case 'bolt.circle.fill':
      return $r('sys.symbol.bolt_circle_fill');
    case 'cloud':
      return $r('sys.symbol.cloud');
    case 'cloud.fill':
      return $r('sys.symbol.cloud_fill');
    case 'icloud.slash':
      return $r('sys.symbol.icloud_slash');
    case 'envelope':
    case 'mail':
      return $r('sys.symbol.envelope');
    case 'hash':
    case 'number':
      return $r('sys.symbol.hash');
    case 'info.circle':
      return $r('sys.symbol.info_circle');
    case 'info.circle.fill':
      return $r('sys.symbol.info_circle_fill');
    case 'questionmark.circle':
      return $r('sys.symbol.questionmark_circle');
    case 'exclamationmark.circle':
      return $r('sys.symbol.exclamationmark_circle');
    case 'exclamationmark.circle.fill':
      return $r('sys.symbol.exclamationmark_circle_fill');
    case 'exclamationmark.triangle':
      return $r('sys.symbol.exclamationmark_triangle');
    case 'exclamationmark.triangle.fill':
      return $r('sys.symbol.exclamationmark_triangle_fill');
    case 'clock.arrow.circlepath':
    case 'clock.badge.xmark':
      return $r('sys.symbol.arrow_counterclockwise_clock');
    case 'arrow.up.arrow.down':
      return $r('sys.symbol.sort');
    case 'globe':
      return $r('sys.symbol.worldclock');
    case 'tray.and.arrow.up':
      return $r('sys.symbol.upload');
    case 'sparkles':
      return $r('sys.symbol.wand_and_stars');
    case 'server.rack':
    case 'server':
      return $r('sys.symbol.externaldrive_3');
    case 'cursor.motion':
    case 'cursorarrow.motionlines':
      return $r('sys.symbol.mouse');
    case 'plusminus':
      return $r('sys.symbol.difference');
    default:
      return null;
  }
}

export interface NativeConfirmDialogOptions {
  title: string;
  message?: string;
  confirmLabel: string;
  cancelLabel?: string;
  destructive?: boolean;
  secondaryConfirmLabel?: string;
  secondaryDestructive?: boolean;
  onConfirm: () => void;
  onSecondaryConfirm?: () => void;
  onCancel?: () => void;
}

export function showNativeConfirmDialog(
  uiContext: UIContext,
  palette: HermeshPalette,
  opts: NativeConfirmDialogOptions
): void {
  const buttons: Array<promptAction.Button> = [];
  let cancelIdx: number = -1;
  if (opts.cancelLabel !== undefined && opts.cancelLabel.length > 0) {
    cancelIdx = buttons.length;
    buttons.push({
      text: opts.cancelLabel,
      color: palette.inkSecondary,
    });
  }
  const confirmIdx: number = buttons.length;
  buttons.push({
    text: opts.confirmLabel,
    color: opts.destructive === true ? palette.danger : palette.brandAccent,
  });
  let secondaryIdx: number = -1;
  if (opts.secondaryConfirmLabel !== undefined && opts.secondaryConfirmLabel.length > 0) {
    secondaryIdx = buttons.length;
    buttons.push({
      text: opts.secondaryConfirmLabel,
      color: opts.secondaryDestructive === true ? palette.danger : palette.brandAccent,
    });
  }
  try {
    uiContext.getPromptAction().showDialog({
      title: opts.title,
      message: opts.message ?? '',
      buttons: buttons,
      systemMaterial: hermeshImmersiveMaterial(palette.isDark, uiMaterial.ImmersiveStyle.THICK, false),
    }).then((res: promptAction.ShowDialogSuccessResponse) => {
      if (res.index === confirmIdx) {
        opts.onConfirm();
      } else if (secondaryIdx >= 0 && res.index === secondaryIdx && opts.onSecondaryConfirm !== undefined) {
        opts.onSecondaryConfirm();
      } else if (res.index === cancelIdx || opts.onCancel !== undefined) {
        if (opts.onCancel !== undefined) {
          opts.onCancel();
        }
      }
    }).catch(() => {
      if (opts.onCancel !== undefined) {
        opts.onCancel();
      }
    });
  } catch {
    if (opts.onCancel !== undefined) {
      opts.onCancel();
    }
  }
}

@Component
export struct NativeConfirmDialogHost {
  @Prop title: string = '';
  @Prop message: string = '';
  @Prop confirmLabel: string = '';
  @Prop cancelLabel: string = '';
  @Prop destructive: boolean = false;
  @Prop secondaryConfirmLabel: string = '';
  @Prop secondaryDestructive: boolean = false;
  @Prop palette: HermeshPalette = LIGHT_PALETTE;
  onConfirm: () => void = () => {};
  onSecondaryConfirm: () => void = () => {};
  onCancel: () => void = () => {};
  private presented: boolean = false;

  aboutToAppear(): void {
    if (this.presented) return;
    this.presented = true;
    showNativeConfirmDialog(this.getUIContext(), this.palette, {
      title: this.title,
      message: this.message,
      confirmLabel: this.confirmLabel,
      cancelLabel: this.cancelLabel,
      destructive: this.destructive,
      secondaryConfirmLabel: this.secondaryConfirmLabel,
      secondaryDestructive: this.secondaryDestructive,
      onConfirm: this.onConfirm,
      onSecondaryConfirm: this.onSecondaryConfirm,
      onCancel: this.onCancel,
    });
  }

  build() {
    Column()
      .width(0)
      .height(0)
      .hitTestBehavior(HitTestMode.None)
  }
}

@Component
export struct HermeshSegmentControl {
  @Prop labels: Array<string> = [];
  @Prop selectedIndex: number = 0;
  @Prop palette: HermeshPalette = LIGHT_PALETTE;
  @Prop compact: boolean = false;
  onSelect: (index: number) => void = () => {};

  private buildItems(): SegmentButtonV2Items {
    const opts: Array<SegmentButtonV2ItemOptions> = [];
    for (let i: number = 0; i < this.labels.length; i++) {
      opts.push({ text: this.labels[i] });
    }
    return new SegmentButtonV2Items(opts);
  }

  private safeSelectedIndex(): number {
    if (this.labels.length === 0) return 0;
    return Math.max(0, Math.min(this.labels.length - 1, this.selectedIndex));
  }

  build() {
    if (this.labels.length >= 2) {
      CapsuleSegmentButtonV2({
        items: this.buildItems(),
        selectedIndex: this.safeSelectedIndex(),
        $selectedIndex: (idx: number) => {
          if (idx >= 0 && idx < this.labels.length) {
            this.onSelect(idx);
          }
        },
        itemFontSize: LengthMetrics.vp(this.compact ? 12 : 13),
        itemSelectedFontSize: LengthMetrics.vp(this.compact ? 12 : 13),
        itemFontWeight: FontWeight.Regular,
        itemSelectedFontWeight: FontWeight.Bold,
        itemFontColor: ColorMetrics.resourceColor(this.palette.inkSecondary),
        itemSelectedFontColor: ColorMetrics.resourceColor(this.palette.ink),
        itemSelectedBackgroundColor: ColorMetrics.resourceColor(this.palette.surface),
        buttonBackgroundColor: ColorMetrics.resourceColor(this.palette.surfaceElevated),
        buttonMinHeight: LengthMetrics.vp(this.compact ? 32 : 36),
        itemMinHeight: LengthMetrics.vp(this.compact ? 26 : 30),
        buttonPadding: LengthMetrics.vp(3),
      })
    } else if (this.labels.length === 1) {
      Row() {
        Text(this.labels[0])
          .fontSize(this.compact ? 12 : 13)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.ink)
          .maxLines(1)
      }
      .width('100%')
      .height(this.compact ? 32 : 36)
      .borderRadius(16)
      .backgroundColor(this.palette.surface)
      .justifyContent(FlexAlign.Center)
    }
  }
}

// --- Unified Crisp Vector Icon Component: HermeshSymbol (Native HarmonyOS SymbolGlyph + business vectors) ---

@Component
export struct HermeshSymbol {
  @Prop name: string = '';
  @Prop sizeVp: number = 18;
  @Prop color: string = '#111113';
  @Prop strokeWidth: number = 1.75;

  private hasCutout(): boolean {
    return ['xmark.circle.fill', 'checkmark.circle.fill', 'info.circle.fill', 'exclamationmark.circle.fill',
      'exclamationmark.triangle.fill', 'shield.check.fill'].includes(this.name.trim().toLowerCase());
  }

  build() {
    if (this.name === 'keyboard.chevron.down') {
      Column() {
        SymbolGlyph($r('sys.symbol.keyboard')).fontSize(this.sizeVp * 0.78).fontColor([this.color])
        SymbolGlyph($r('sys.symbol.chevron_down')).fontSize(this.sizeVp * 0.42).fontColor([this.color])
          .margin({ top: -this.sizeVp * 0.2 })
      }
      .width(this.sizeVp)
      .height(this.sizeVp)
    } else if (resolveSystemSymbol(this.name) !== null) {
      SymbolGlyph(resolveSystemSymbol(this.name)!)
        .fontSize(this.sizeVp)
        .renderingStrategy(this.hasCutout() ? SymbolRenderingStrategy.MULTIPLE_COLOR : SymbolRenderingStrategy.SINGLE)
        .fontColor(this.hasCutout() ? [this.color, '#FFFFFF'] : [this.color])
        .fontWeight(this.strokeWidth >= 1.75 ? FontWeight.Medium : FontWeight.Regular)
    } else if (this.name.trim().toLowerCase() === 'terminal') {
      Shape() {
        Path().commands('M6.2 4.8H17.8Q20.4 4.8 20.4 7.4V16.6Q20.4 19.2 17.8 19.2H6.2Q3.6 19.2 3.6 16.6V7.4Q3.6 4.8 6.2 4.8ZM7.2 9.2L10.2 12L7.2 14.8M12.2 14.8H16.4')
          .fill(Color.Transparent).stroke(this.color)
          .strokeWidth(this.strokeWidth * 24 / Math.max(15, Math.min(24, this.sizeVp)))
          .strokeLineCap(LineCapStyle.Round).strokeLineJoin(LineJoinStyle.Round)
      }
      .viewPort({ x: 0, y: 0, width: 24, height: 24 })
      .width(this.sizeVp).height(this.sizeVp)
    } else if (['git.branch', 'arrow.triangle.branch'].includes(this.name.trim().toLowerCase())) {
      Shape() {
        Path().commands('M4.8 5.6a2.2 2.2 0 1 0 4.4 0a2.2 2.2 0 1 0 -4.4 0ZM4.8 18.4a2.2 2.2 0 1 0 4.4 0a2.2 2.2 0 1 0 -4.4 0ZM14.8 8a2.2 2.2 0 1 0 4.4 0a2.2 2.2 0 1 0 -4.4 0ZM7 7.8V16.2M17 10.2Q17 14 7 14.2')
          .fill(Color.Transparent).stroke(this.color)
          .strokeWidth(this.strokeWidth * 24 / Math.max(15, Math.min(24, this.sizeVp)))
          .strokeLineCap(LineCapStyle.Round).strokeLineJoin(LineJoinStyle.Round)
      }
      .viewPort({ x: 0, y: 0, width: 24, height: 24 })
      .width(this.sizeVp).height(this.sizeVp)
    } else {
      SymbolGlyph($r('sys.symbol.circle')).fontSize(this.sizeVp * 0.6).fontColor([this.color])
        .width(this.sizeVp).height(this.sizeVp)
    }
  }
}
