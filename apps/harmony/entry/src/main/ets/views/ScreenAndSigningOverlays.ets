// Full-screen Computer Control overlay (XComponent + OH_VideoDecoder H.264 low-latency surface
// over SO_PEERCRED-verified abstract Unix socket `@hermesh-screen-*`, local ScreenViewport 1x..6x
// pinch-zoom & pan, Direct Touch vs Trackpad Mode with local cursor/ripple/hold-ring Canvas,
// 2-finger scroll wheel, ScreenEvent format/state/clipboard sync, edge-snapping collapsible
// ScreenBarHost, and sticky-modifier ScreenKeyBar), plus PairingApprovalSheetView,
// SigningModalOverlay, and 2-digit JoinMatchOverlay.

import { KeyboardAvoidMode, window } from '@kit.ArkUI';
import { deviceInfo, pasteboard } from '@kit.BasicServicesKit';
import * as napi from 'libhermesh_napi.so';
import {
  AgentLogoView,
  copyTextToClipboard,
  DARK_PALETTE,
  EnvironmentBadgeView,
  FolderBadgeIconView,
  HermeshMarkView,
  HermeshPalette,
  HermeshSymbol,
  LIGHT_PALETTE,
  MovingMarkView,
  triggerHaptic,
  TrustedShieldGlyphView,
} from '../design/Theme';
import {
  codingAgentTitle,
  createEmptyWorldSnapshot,
  decodeScreenEventToDto,
  defaultGrantScope,
  encodeScreenButton,
  encodeScreenClipboard,
  encodeScreenKey,
  encodeScreenMove,
  encodeScreenShowPointer,
  encodeScreenText,
  encodeScreenView,
  encodeScreenWheel,
  GrantScopeEditorDto,
  isGrantScopeComplete,
  JoinMatchResult,
  KeyMods,
  kitL,
  L,
  MachineDto,
  PairingDto,
  ProjectDto,
  ScreenEventDto,
  ScreenLinkTransitionDto,
  ScreenRectDto,
  ScreenTyping,
  screenLinkTransition,
  screenResumeAllowed,
  screenKeyBarInsertDelta,
  screenViewportFraction,
  SigningBatchDto,
  SigningCard,
  SigningCardRow,
  WorldSnapshotDto,
} from '../gen/hermesh_sdk';
import { ActiveScreenConfig, AppStore, createRouteEntry } from '../model/AppModel';

const FRAME_KIND_INPUT: number = 0x69; // 'i'
const FRAME_KIND_MOVE: number = 0x6d; // 'm'
const CLIPBOARD_MAX_BYTES: number = 60000;

const NAMED_KEY_RETURN: number = 1;
const NAMED_KEY_TAB: number = 2;
const NAMED_KEY_BACKSPACE: number = 4;
const NAMED_KEY_ESCAPE: number = 5;
const NAMED_KEY_LEFT: number = 6;
const NAMED_KEY_RIGHT: number = 7;
const NAMED_KEY_DOWN: number = 8;
const NAMED_KEY_UP: number = 9;

const PAIRING_AGENT_IDS: Array<string> = [
  'claude',
  'codex',
  'gemini',
  'antigravity',
  'cursor',
  'copilot',
  'opencode',
  'qwen',
  'qwenpaw',
  'goose',
  'omp',
  'auggie',
  'kimi',
  'kiro',
  'qoder',
  'qoder-cn',
  'deepseek',
  'codebuddy',
  'minimax',
  'grok',
];

const TTL_CHOICES: Array<number> = [7, 30, 90];

interface Pt {
  x: number;
  y: number;
}

interface ViewportRect {
  x: number;
  y: number;
  width: number;
  height: number;
}

interface FitResult {
  minScale: number;
  fx: number;
  fy: number;
}

interface ScreenLinkStatusJson {
  phase?: string;
  state?: string;
  path?: string;
  rtt_ms?: number;
  rttMs?: number;
  nearby?: boolean;
  error?: string;
  width?: number;
  height?: number;
}

interface RippleMark {
  id: number;
  x: number;
  y: number;
  t: number;
}

interface OneTouchState {
  active: boolean;
  startX: number;
  startY: number;
  lastX: number;
  lastY: number;
  beganMs: number;
  lastMs: number;
  moved: boolean;
  isLong: boolean;
  isDrag: boolean;
}

interface TwoTouchState {
  active: boolean;
  kind: string; // 'undecided' | 'pinch' | 'scroll'
  center0X: number;
  center0Y: number;
  distance0: number;
  centerX: number;
  centerY: number;
  distance: number;
  beganMs: number;
}

interface ThreeTouchState {
  active: boolean;
  prevX: number;
  prevY: number;
  count: number;
}

interface BarPlacement {
  edge: string; // 'TOP' | 'BOTTOM' | 'LEADING' | 'TRAILING'
  along: number; // 0..1
}

/**
 * 1:1 port of ScreenViewport (ScreenViewport.kt / ScreenViewport.swift):
 * fit placement inside unobstructed safe area, overscroll panning up to safe center,
 * finger-anchored 1x..6x pinch zoom, strict blank-area hit testing, and edge-follow for trackpad pointer.
 */
class ScreenViewport {
  contentWidth: number = 1920;
  contentHeight: number = 1200;
  boundsW: number = 0;
  boundsH: number = 0;
  safeRect: ViewportRect = { x: 0, y: 0, width: 0, height: 0 };
  scale: number = 1.0;
  tx: number = 0;
  ty: number = 0;
  minScale: number = 1.0;
  fitted: boolean = true;

  maxScale(): number {
    return Math.max(this.minScale * 6.0, 1.5);
  }

  isTransformed(): boolean {
    return !this.fitted;
  }

  pictureFrame(): ViewportRect {
    return {
      x: this.tx,
      y: this.ty,
      width: this.contentWidth * this.scale,
      height: this.contentHeight * this.scale,
    };
  }

  setContentSize(width: number, height: number): void {
    if ((width === this.contentWidth && height === this.contentHeight) || width <= 0 || height <= 0) {
      return;
    }
    this.contentWidth = width;
    this.contentHeight = height;
    this.fitted = true;
    if (this.boundsW > 0 && this.boundsH > 0) {
      this.layout(this.boundsW, this.boundsH, this.safeRect);
    }
  }

  layout(newBoundsW: number, newBoundsH: number, newSafe: ViewportRect): void {
    if (newBoundsW <= 0 || newBoundsH <= 0 || this.contentWidth <= 0 || this.contentHeight <= 0) {
      return;
    }
    const fullBounds: ViewportRect = { x: 0, y: 0, width: newBoundsW, height: newBoundsH };
    const effective: ViewportRect = newSafe.width > 0 && newSafe.height > 0 ? newSafe : fullBounds;
    const fit = this.fitPlacement(newBoundsW, newBoundsH, effective);
    if (fit === null) {
      return;
    }
    const oldSafe = this.safeRect;
    const oldScale = this.scale;
    this.boundsW = newBoundsW;
    this.boundsH = newBoundsH;
    this.safeRect = effective;
    this.minScale = fit.minScale;
    if (this.fitted) {
      this.scale = fit.minScale;
      this.tx = fit.fx;
      this.ty = fit.fy;
      return;
    }
    const safeChanged =
      oldSafe.x !== effective.x ||
      oldSafe.y !== effective.y ||
      oldSafe.width !== effective.width ||
      oldSafe.height !== effective.height;
    if (oldSafe.width > 0 && oldSafe.height > 0 && safeChanged && oldScale > 0) {
      const oldMidX = oldSafe.x + oldSafe.width / 2;
      const oldMidY = oldSafe.y + oldSafe.height / 2;
      const newMidX = effective.x + effective.width / 2;
      const newMidY = effective.y + effective.height / 2;
      const focusX = (oldMidX - this.tx) / oldScale;
      const focusY = (oldMidY - this.ty) / oldScale;
      this.scale = Math.min(this.maxScale(), Math.max(this.minScale, this.scale));
      this.tx = newMidX - focusX * this.scale;
      this.ty = newMidY - focusY * this.scale;
    }
    this.clamp();
  }

  resetFit(): void {
    this.fitted = true;
    const fit = this.fitPlacement(this.boundsW, this.boundsH, this.safeRect);
    if (fit === null) {
      return;
    }
    this.minScale = fit.minScale;
    this.scale = fit.minScale;
    this.tx = fit.fx;
    this.ty = fit.fy;
  }

  pan(dx: number, dy: number): void {
    if (this.safeRect.width <= 0 || this.safeRect.height <= 0) {
      return;
    }
    this.tx += dx;
    this.ty += dy;
    this.fitted = false;
    this.clamp();
  }

  pinch(oldCenter: Pt, newCenter: Pt, factor: number): void {
    if (
      this.safeRect.width <= 0 ||
      this.safeRect.height <= 0 ||
      this.scale <= 0 ||
      !Number.isFinite(factor) ||
      factor <= 0
    ) {
      return;
    }
    const s2 = Math.min(this.maxScale(), Math.max(this.minScale, this.scale * factor));
    const k = s2 / this.scale;
    this.tx = newCenter.x - (oldCenter.x - this.tx) * k;
    this.ty = newCenter.y - (oldCenter.y - this.ty) * k;
    this.scale = s2;
    this.fitted = false;
    this.clamp();
  }

  clamp(): void {
    if (
      this.safeRect.width <= 0 ||
      this.safeRect.height <= 0 ||
      this.contentWidth <= 0 ||
      this.contentHeight <= 0
    ) {
      return;
    }
    this.scale = Math.min(this.maxScale(), Math.max(this.minScale, this.scale));
    const cw = this.contentWidth * this.scale;
    const ch = this.contentHeight * this.scale;
    const cx = this.safeRect.x + this.safeRect.width / 2;
    const cy = this.safeRect.y + this.safeRect.height / 2;
    this.tx = Math.min(cx, Math.max(cx - cw, this.tx));
    this.ty = Math.min(cy, Math.max(cy - ch, this.ty));
  }

  onScreen(p: Pt): Pt {
    return {
      x: this.tx + p.x * this.scale,
      y: this.ty + p.y * this.scale,
    };
  }

  picturePoint(at: Pt): Pt | null {
    if (this.scale <= 0 || this.contentWidth <= 0 || this.contentHeight <= 0) {
      return null;
    }
    const x = (at.x - this.tx) / this.scale;
    const y = (at.y - this.ty) / this.scale;
    if (x < 0 || x > this.contentWidth || y < 0 || y > this.contentHeight) {
      return null;
    }
    return {
      x: Math.min(this.contentWidth - 1, Math.max(0, x)),
      y: Math.min(this.contentHeight - 1, Math.max(0, y)),
    };
  }

  clampedPicturePoint(at: Pt): Pt {
    if (this.scale <= 0 || this.contentWidth <= 0 || this.contentHeight <= 0) {
      return { x: 0, y: 0 };
    }
    return {
      x: Math.min(this.contentWidth - 1, Math.max(0, (at.x - this.tx) / this.scale)),
      y: Math.min(this.contentHeight - 1, Math.max(0, (at.y - this.ty) / this.scale)),
    };
  }

  visiblePointerTarget(): Pt {
    const mid: Pt = {
      x: this.safeRect.x + this.safeRect.width / 2,
      y: this.safeRect.y + this.safeRect.height / 2,
    };
    return this.clampedPicturePoint(mid);
  }

  follow(pointer: Pt, margin: number = 36): void {
    if (this.safeRect.width <= 0 || this.safeRect.height <= 0) {
      return;
    }
    const mx = Math.min(margin, this.safeRect.width / 3);
    const my = Math.min(margin, this.safeRect.height / 3);
    const p = this.onScreen(pointer);
    const cw = this.contentWidth * this.scale;
    const ch = this.contentHeight * this.scale;
    const minX = this.safeRect.x;
    const maxX = this.safeRect.x + this.safeRect.width;
    const minY = this.safeRect.y;
    const maxY = this.safeRect.y + this.safeRect.height;
    let moved = false;
    if (p.x < minX + mx && this.tx < minX) {
      this.tx = Math.min(minX, this.tx + (minX + mx - p.x));
      moved = true;
    } else if (p.x > maxX - mx && this.tx + cw > maxX) {
      this.tx = Math.max(maxX - cw, this.tx - (p.x - (maxX - mx)));
      moved = true;
    }
    if (p.y < minY + my && this.ty < minY) {
      this.ty = Math.min(minY, this.ty + (minY + my - p.y));
      moved = true;
    } else if (p.y > maxY - my && this.ty + ch > maxY) {
      this.ty = Math.max(maxY - ch, this.ty - (p.y - (maxY - my)));
      moved = true;
    }
    if (moved) {
      this.fitted = false;
      this.clamp();
    }
  }

  private fitPlacement(boundsW: number, boundsH: number, safe: ViewportRect): FitResult | null {
    if (safe.width <= 0 || safe.height <= 0 || this.contentWidth <= 0 || this.contentHeight <= 0) {
      return null;
    }
    const ms = Math.min(safe.width / this.contentWidth, safe.height / this.contentHeight);
    const cw = this.contentWidth * ms;
    const ch = this.contentHeight * ms;
    const safeMaxX = safe.x + safe.width;
    const safeMaxY = safe.y + safe.height;
    const fx = Math.min(safeMaxX - cw, Math.max(safe.x, boundsW / 2 - cw / 2));
    const fy = Math.min(safeMaxY - ch, Math.max(safe.y, boundsH / 2 - ch / 2));
    return { minScale: ms, fx: fx, fy: fy };
  }
}

async function readSystemClipboardText(): Promise<string> {
  try {
    const sysBoard = pasteboard.getSystemPasteboard();
    const data = await sysBoard.getData();
    return data.getPrimaryText() ?? '';
  } catch {
    return '';
  }
}

function utf8ByteLength(text: string): number {
  let bytes = 0;
  for (let i = 0; i < text.length; i++) {
    const code = text.charCodeAt(i);
    if (code <= 0x7f) {
      bytes += 1;
    } else if (code <= 0x7ff) {
      bytes += 2;
    } else if (code >= 0xd800 && code <= 0xdbff) {
      bytes += 4;
      i += 1;
    } else {
      bytes += 3;
    }
  }
  return bytes;
}

function extractUrlHost(rawUrl: string): string {
  const trimmed = rawUrl.trim();
  const schemeIdx = trimmed.indexOf('://');
  const afterScheme = schemeIdx >= 0 ? trimmed.slice(schemeIdx + 3) : trimmed;
  const slashIdx = afterScheme.indexOf('/');
  return slashIdx >= 0 ? afterScheme.slice(0, slashIdx) : afterScheme;
}

function cloneGrantScope(
  src: GrantScopeEditorDto,
  allProjects: boolean,
  projectKeys: Array<string>,
  allAgents: boolean,
  agents: Array<string>,
  ttlDays: number
): GrantScopeEditorDto {
  const next: GrantScopeEditorDto = {
    allProjects: allProjects,
    projectKeys: projectKeys,
    allAgents: allAgents,
    agents: agents,
    ttlDays: ttlDays,
    availableTtlDays: src.availableTtlDays.length > 0 ? src.availableTtlDays : TTL_CHOICES,
    isComplete: (allProjects || projectKeys.length > 0) && (allAgents || agents.length > 0),
  };
  next.isComplete = isGrantScopeComplete(next);
  return next;
}

const EMPTY_PAIRING_DTO: PairingDto = {
  code: '',
  verificationCode: '',
  kind: 'client',
  label: '',
  hostname: '',
  custodian: '',
  platform: '',
  confirmed: false,
};

function isAsciiTechnicalText(text: string): boolean {
  const trimmed: string = text.trim();
  if (trimmed.length === 0) {
    return false;
  }
  for (let i = 0; i < trimmed.length; i++) {
    if (trimmed.charCodeAt(i) > 0x7f) {
      return false;
    }
  }
  return true;
}

@Component
export struct ScreenControlOverlay {
  @Prop config: ActiveScreenConfig = { machineId: '', machineName: '' };
  @Prop palette: HermeshPalette = DARK_PALETTE;

  // Connection & remote desktop state
  @State linkPhase: string = 'connecting'; // 'connecting' | 'connected' | 'reconnecting' | 'failed'
  @State linkPath: string = ''; // 'direct' | 'relay'
  @State linkRttMs: number = 0;
  @State linkNearby: boolean = false;
  @State live: boolean = false;
  @State endedReason: string = '';
  @State machineError: string = '';
  @State machineDetail: string = '';
  @State canControl: boolean = true;
  @State relayHintDismissed: boolean = false;
  @State flashedText: string = '';

  // Viewport & mode state
  @State screenMode: string = 'direct'; // 'direct' | 'trackpad'
  @State panning: boolean = false;
  @State viewTransformed: boolean = false;
  @State surfaceWidthVp: number = 390;
  @State surfaceHeightVp: number = 760;
  @State picX: number = 0;
  @State picY: number = 120;
  @State picW: number = 390;
  @State picH: number = 244;

  // Floating edge-snapping bar state
  @State barFolded: boolean = false;
  @State barEdge: string = 'BOTTOM'; // 'TOP' | 'BOTTOM' | 'LEADING' | 'TRAILING'
  @State barAlong: number = 1.0;
  @State barWidthVp: number = 240;
  @State barHeightVp: number = 46;
  @State barDragging: boolean = false;
  @State barDragX: number = 0;
  @State barDragY: number = 0;

  // Keyboard & sticky modifiers state
  @State showKeyboardBar: boolean = false;
  @State showPasteMenu: boolean = false;
  @State terminalPaste: boolean = false;
  @State cmdOn: boolean = false;
  @State optOn: boolean = false;
  @State ctrlOn: boolean = false;
  @State shiftOn: boolean = false;
  @State textToSend: string = '';

  private sessionId: number = 0;
  private inputSeq: number = 1;
  private keySeq: number = 0;
  private typing: ScreenTyping | null = null;
  private echoTimer: number = -1;
  private viewport: ScreenViewport = new ScreenViewport();
  private cursorLoc: Pt = { x: 960, y: 600 };
  private holdRingPoint: Pt | null = null;
  private ripples: Array<RippleMark> = [];
  private nextRippleId: number = 1;
  private rippleTimer: number = -1;
  private flashTimer: number = -1;
  private longPressTimer: number = -1;
  private gestureLockedUntilAllUp: boolean = false;
  private lastTapMs: number = 0;
  private lastTapX: number = 0;
  private lastTapY: number = 0;
  private barDragStartX: number = 0;
  private barDragStartY: number = 0;

  private oneTouch: OneTouchState = {
    active: false,
    startX: 0,
    startY: 0,
    lastX: 0,
    lastY: 0,
    beganMs: 0,
    lastMs: 0,
    moved: false,
    isLong: false,
    isDrag: false,
  };

  private twoTouch: TwoTouchState = {
    active: false,
    kind: 'undecided',
    center0X: 0,
    center0Y: 0,
    distance0: 0,
    centerX: 0,
    centerY: 0,
    distance: 0,
    beganMs: 0,
  };

  private threeTouch: ThreeTouchState = {
    active: false,
    prevX: 0,
    prevY: 0,
    count: 0,
  };

  private prevInputText: string = '';
  private streamedText: string = '';
  private previousAvoidMode: KeyboardAvoidMode = KeyboardAvoidMode.OFFSET;
  private tellsView: boolean = false;
  private lookedView: ScreenRectDto | null = null;
  private viewTellTimer: number = -1;
  private keyBarFocusTimer: number = -1;

  private marksSettings: RenderingContextSettings = new RenderingContextSettings(true);
  private marksCtx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.marksSettings);
  private storeUnsub: (() => void) | null = null;
  private pausedForBackground: boolean = false;
  private linkLost: boolean = false;

  aboutToAppear(): void {
    AppStore.instance.setKeepScreenOn(true);
    try {
      this.previousAvoidMode = this.getUIContext().getKeyboardAvoidMode();
      this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
    } catch {
      // Best-effort keyboard avoid mode update
    }
    this.applyWindowImmersiveState(true);
    const savedMode = AppStore.instance.getPref('screen-mode', 'direct');
    this.screenMode = savedMode === 'trackpad' ? 'trackpad' : 'direct';
    this.barFolded = AppStore.instance.getBoolPref('screen-bar-folded', false);
    this.terminalPaste = this.isLinuxTarget() && AppStore.instance.getBoolPref('screen-paste-terminal', false);
    this.loadBarPlacement(this.surfaceWidthVp > this.surfaceHeightVp);
    this.recomputeViewportLayout();
    this.storeUnsub = AppStore.instance.subscribe(() => {
      if (AppStore.instance.isBackgrounded && !this.pausedForBackground) {
        if (screenResumeAllowed(this.endedReason)) {
          this.pausedForBackground = true;
          this.stopSession();
        }
      } else if (
        !AppStore.instance.isBackgrounded &&
        !AppStore.instance.isBackgroundPaused &&
        this.pausedForBackground
      ) {
        this.pausedForBackground = false;
        if (screenResumeAllowed(this.endedReason)) {
          this.startStreamingSession();
        }
      }
    });
  }

  aboutToDisappear(): void {
    if (this.storeUnsub !== null) {
      this.storeUnsub();
      this.storeUnsub = null;
    }
    this.clearTimers();
    this.stopSession();
    this.applyWindowImmersiveState(false);
    try {
      this.getUIContext().setKeyboardAvoidMode(this.previousAvoidMode);
    } catch {
      // Best-effort restore
    }
    AppStore.instance.setKeepScreenOn(false);
  }

  private nextInputOrder(typing: boolean = false): number {
    if (!typing && this.typing) this.endTyping();
    const seq = this.inputSeq;
    this.inputSeq += 1;
    return seq;
  }

  private applyWindowImmersiveState(fullscreenLandscape: boolean): void {
    const ctx = AppStore.instance.getAbilityContext();
    if (ctx === null) {
      return;
    }
    try {
      window
        .getLastWindow(ctx)
        .then((win: window.Window) => {
          try {
            const orient =
              fullscreenLandscape || AppStore.instance.wideLayout
                ? window.Orientation.AUTO_ROTATION_RESTRICTED
                : window.Orientation.PORTRAIT;
            win.setPreferredOrientation(orient).catch(() => {});
          } catch {
            // Best-effort orientation change
          }
          try {
            if (fullscreenLandscape) {
              win.setWindowSystemBarEnable([]).catch(() => {});
            } else {
              win.setWindowSystemBarEnable(['status', 'navigation']).catch(() => {});
            }
          } catch {
            // Best-effort system bar visibility change
          }
        })
        .catch(() => {});
    } catch {
      // Best-effort window lookup
    }
  }

  private clearTimers(): void {
    if (this.longPressTimer >= 0) {
      clearTimeout(this.longPressTimer);
      this.longPressTimer = -1;
    }
    if (this.flashTimer >= 0) {
      clearTimeout(this.flashTimer);
      this.flashTimer = -1;
    }
    if (this.rippleTimer >= 0) {
      clearInterval(this.rippleTimer);
      this.rippleTimer = -1;
    }
    if (this.viewTellTimer >= 0) {
      clearTimeout(this.viewTellTimer);
      this.viewTellTimer = -1;
    }
    if (this.keyBarFocusTimer >= 0) {
      clearTimeout(this.keyBarFocusTimer);
      this.keyBarFocusTimer = -1;
    }
  }

  private isLinuxTarget(): boolean {
    return this.config.isLinux === true;
  }

  private barPrefKey(wide: boolean): string {
    return wide ? 'screen-bar-wide' : 'screen-bar-upright';
  }

  private loadBarPlacement(wide: boolean): void {
    const raw = AppStore.instance.getPref(this.barPrefKey(wide), '');
    if (raw.length > 0) {
      const parts = raw.split(':');
      if (parts.length === 2) {
        const edge = parts[0];
        const along = Number(parts[1]);
        if (
          (edge === 'TOP' || edge === 'BOTTOM' || edge === 'LEADING' || edge === 'TRAILING') &&
          Number.isFinite(along)
        ) {
          this.barEdge = edge;
          this.barAlong = Math.max(0, Math.min(1, along));
          return;
        }
      }
    }
    this.barEdge = wide ? 'TRAILING' : 'BOTTOM';
    this.barAlong = 1.0;
  }

  private saveBarPlacement(edge: string, along: number): void {
    const clamped = Math.max(0, Math.min(1, along));
    this.barEdge = edge;
    this.barAlong = clamped;
    const wide = this.surfaceWidthVp > this.surfaceHeightVp;
    AppStore.instance.setPref(this.barPrefKey(wide), `${edge}:${clamped.toFixed(4)}`);
  }

  private computeNearestBarPlacement(px: number, py: number): BarPlacement {
    const w = Math.max(1, this.surfaceWidthVp);
    const h = Math.max(1, this.surfaceHeightVp);
    let bestEdge = 'BOTTOM';
    let bestDist = Math.abs(h - py);
    const topDist = Math.abs(py);
    if (topDist < bestDist) {
      bestDist = topDist;
      bestEdge = 'TOP';
    }
    const leadDist = Math.abs(px);
    if (leadDist < bestDist) {
      bestDist = leadDist;
      bestEdge = 'LEADING';
    }
    const trailDist = Math.abs(w - px);
    if (trailDist < bestDist) {
      bestEdge = 'TRAILING';
    }
    const along =
      bestEdge === 'TOP' || bestEdge === 'BOTTOM'
        ? Math.max(0, Math.min(1, px / w))
        : Math.max(0, Math.min(1, py / h));
    return { edge: bestEdge, along: along };
  }

  private barSettledCenter(): Pt {
    const margin = 10;
    const topSafe = Math.max(margin, AppStore.instance.topInsetVp + 6);
    const bottomSafe = Math.max(margin, (this.showKeyboardBar ? 8 : AppStore.instance.bottomInsetVp) + 8);
    const bw = Math.max(44, this.barWidthVp);
    const bh = Math.max(44, this.barHeightVp);
    const pageW = Math.max(bw + margin * 2, this.surfaceWidthVp);
    const pageH = Math.max(bh + topSafe + bottomSafe, this.surfaceHeightVp);

    const spotX = (): number => {
      const lo = margin + bw / 2;
      const hi = pageW - margin - bw / 2;
      return hi < lo ? pageW / 2 : lo + (hi - lo) * this.barAlong;
    };
    const spotY = (): number => {
      const lo = topSafe + bh / 2;
      const hi = pageH - bottomSafe - bh / 2;
      return hi < lo ? pageH / 2 : lo + (hi - lo) * this.barAlong;
    };

    if (this.barEdge === 'TOP') {
      return { x: spotX(), y: topSafe + bh / 2 };
    }
    if (this.barEdge === 'LEADING') {
      return { x: margin + bw / 2, y: spotY() };
    }
    if (this.barEdge === 'TRAILING') {
      return { x: pageW - margin - bw / 2, y: spotY() };
    }
    return { x: spotX(), y: pageH - bottomSafe - bh / 2 };
  }

  private barLeftVp(): number {
    const dragPt: Pt = { x: this.barDragX, y: this.barDragY };
    const c: Pt = this.barDragging ? dragPt : this.barSettledCenter();
    return c.x - this.barWidthVp / 2;
  }

  private barTopVp(): number {
    const dragPt: Pt = { x: this.barDragX, y: this.barDragY };
    const c: Pt = this.barDragging ? dragPt : this.barSettledCenter();
    return c.y - this.barHeightVp / 2;
  }

  private isBarVertical(): boolean {
    return !this.barFolded && (this.barEdge === 'LEADING' || this.barEdge === 'TRAILING');
  }

  private recomputeViewportLayout(): void {
    const topInset = AppStore.instance.topInsetVp;
    const bottomInset = this.showKeyboardBar ? 0 : AppStore.instance.bottomInsetVp;
    const safeH = Math.max(80, this.surfaceHeightVp - topInset - bottomInset);
    const safe: ViewportRect = {
      x: 0,
      y: topInset,
      width: Math.max(80, this.surfaceWidthVp),
      height: safeH,
    };
    this.viewport.layout(this.surfaceWidthVp, this.surfaceHeightVp, safe);
    this.syncViewportState();
  }

  private syncViewportState(): void {
    const f = this.viewport.pictureFrame();
    this.picX = f.x;
    this.picY = f.y;
    this.picW = Math.max(1, f.width);
    this.picH = Math.max(1, f.height);
    this.viewTransformed = this.viewport.isTransformed();
    this.redrawMarks();
    this.tellView();
  }

  private resetViewportFit(): void {
    this.viewport.resetFit();
    this.panning = false;
    this.syncViewportState();
  }

  private switchScreenMode(nextMode: string): void {
    if (nextMode === this.screenMode) {
      return;
    }
    this.screenMode = nextMode;
    if (!AppStore.instance.isDemo) {
      AppStore.instance.setPref('screen-mode', nextMode);
    }
    const isDirect = nextMode === 'direct';
    if (isDirect) {
      this.panning = false;
    } else {
      const onScr = this.viewport.onScreen(this.cursorLoc);
      const sr = this.viewport.safeRect;
      const inSafe =
        onScr.x >= sr.x &&
        onScr.x <= sr.x + sr.width &&
        onScr.y >= sr.y &&
        onScr.y <= sr.y + sr.height;
      if (!inSafe) {
        this.cursorLoc = this.viewport.visiblePointerTarget();
      }
    }
    if (this.sessionId > 0) {
      napi.screenSendInput(
        this.sessionId,
        FRAME_KIND_INPUT,
        encodeScreenShowPointer(isDirect, this.nextInputOrder())
      );
    }
    this.redrawMarks();
  }

  private flashPill(message: string): void {
    this.flashedText = message;
    if (this.flashTimer >= 0) {
      clearTimeout(this.flashTimer);
    }
    this.flashTimer = setTimeout(() => {
      this.flashTimer = -1;
      this.flashedText = '';
    }, 2000);
  }

  private addTapRipple(pt: Pt): void {
    const mark: RippleMark = {
      id: this.nextRippleId++,
      x: pt.x,
      y: pt.y,
      t: 0,
    };
    this.ripples.push(mark);
    this.redrawMarks();
    if (this.rippleTimer < 0) {
      this.rippleTimer = setInterval(() => {
        const next: Array<RippleMark> = [];
        for (let i = 0; i < this.ripples.length; i++) {
          const item = this.ripples[i];
          const nt = item.t + 0.06;
          if (nt < 1.0) {
            next.push({ id: item.id, x: item.x, y: item.y, t: nt });
          }
        }
        this.ripples = next;
        this.redrawMarks();
        if (this.ripples.length === 0 && this.rippleTimer >= 0) {
          clearInterval(this.rippleTimer);
          this.rippleTimer = -1;
        }
      }, 20);
    }
  }

  private endTyping(): void {
    if (this.echoTimer >= 0) clearTimeout(this.echoTimer);
    this.echoTimer = -1;
    const visible = this.typing?.echo;
    this.typing?.clear();
    if (visible) this.redrawMarks();
  }

  private textFrame(text: string, trackTyping: boolean): Uint8Array {
    const number = ++this.keySeq;
    if (this.typing && trackTyping && this.canControl) {
      const before = this.typing.echo;
      this.typing.typed(number, text);
      if (this.echoTimer >= 0) clearTimeout(this.echoTimer);
      this.echoTimer = setTimeout(() => { this.endTyping(); }, 6000);
      if (this.showKeyboardBar && before !== this.typing.echo) {
        this.redrawMarks();
      }
    }
    return encodeScreenText(text, this.isLinuxTarget() && this.terminalPaste, this.nextInputOrder(trackTyping), number);
  }

  private drawTyping(ctx: CanvasRenderingContext2D): void {
    const echo = this.typing?.echo;
    if (!echo || !this.canControl || !this.showKeyboardBar) return;
    const p = this.viewport.onScreen({ x: echo.x, y: echo.y });
    const scale = this.viewport.scale;
    const height = echo.height * scale;
    ctx.save();
    try {
      ctx.font = (Math.min(echo.size, echo.height) * scale) + 'px ' + (echo.cell > 0 ? 'monospace' : 'sans-serif');
      ctx.textBaseline = 'middle';
      ctx.textAlign = 'right';
      const width = Math.min(echo.x * scale, ctx.measureText(echo.text).width);
      ctx.fillStyle = echo.background;
      ctx.fillRect(p.x - width, p.y, width, height);
      ctx.fillStyle = echo.ink;
      ctx.fillText(echo.text, p.x, p.y + height / 2, width);
      ctx.fillRect(p.x, p.y, Math.max(1, scale), height);
    } finally {
      ctx.restore();
    }
  }

  private redrawMarks(): void {
    const ctx = this.marksCtx;
    const w = this.surfaceWidthVp;
    const h = this.surfaceHeightVp;
    if (w <= 0 || h <= 0) {
      return;
    }
    try {
      ctx.clearRect(0, 0, w, h);

      this.drawTyping(ctx);

      // 420ms stationary hold / drag ring
      if (this.holdRingPoint !== null) {
        ctx.save();
        ctx.beginPath();
        ctx.arc(this.holdRingPoint.x, this.holdRingPoint.y, 30, 0, Math.PI * 2);
        ctx.fillStyle = 'rgba(0, 122, 255, 0.22)';
        ctx.fill();
        ctx.lineWidth = 2;
        ctx.strokeStyle = 'rgba(0, 122, 255, 0.90)';
        ctx.stroke();
        ctx.restore();
      }

      // Animated white tap ripples
      for (let i = 0; i < this.ripples.length; i++) {
        const r = this.ripples[i];
        const alpha = Math.max(0, (1 - r.t) * 0.9);
        const radius = 22 * (0.3 + 0.7 * r.t);
        ctx.save();
        ctx.beginPath();
        ctx.arc(r.x, r.y, radius, 0, Math.PI * 2);
        ctx.lineWidth = 2;
        ctx.strokeStyle = `rgba(255, 255, 255, ${alpha.toFixed(2)})`;
        ctx.stroke();
        ctx.restore();
      }

      // Local Trackpad Mode arrow cursor overlay
      if (this.screenMode === 'trackpad') {
        const p = this.viewport.onScreen(this.cursorLoc);
        ctx.save();
        ctx.translate(p.x, p.y);
        ctx.beginPath();
        ctx.moveTo(0, 0);
        ctx.lineTo(0, 16.5);
        ctx.lineTo(4.4, 12.6);
        ctx.lineTo(7.2, 19.0);
        ctx.lineTo(9.8, 17.9);
        ctx.lineTo(7.0, 11.5);
        ctx.lineTo(12.8, 11.5);
        ctx.closePath();
        ctx.fillStyle = '#000000';
        ctx.fill();
        ctx.lineWidth = 1.3;
        ctx.lineJoin = 'round';
        ctx.strokeStyle = '#FFFFFF';
        ctx.stroke();
        ctx.restore();
      }
    } catch {
      // Canvas not yet attached
    }
  }

  private resetViewTell(): void {
    if (this.viewTellTimer >= 0) {
      clearTimeout(this.viewTellTimer);
      this.viewTellTimer = -1;
    }
    this.tellsView = false;
    this.lookedView = null;
  }

  private tellView(): void {
    if (!this.tellsView) {
      return;
    }
    if (this.viewTellTimer >= 0) {
      clearTimeout(this.viewTellTimer);
      this.viewTellTimer = -1;
    }
    this.viewTellTimer = setTimeout(() => {
      this.viewTellTimer = -1;
      if (!this.tellsView) {
        return;
      }
      const frame = this.viewport.pictureFrame();
      const picture: ScreenRectDto = {
        x: frame.x,
        y: frame.y,
        width: frame.width,
        height: frame.height,
      };
      const bounds: ScreenRectDto = {
        x: 0,
        y: 0,
        width: this.surfaceWidthVp,
        height: this.surfaceHeightVp,
      };
      const part = screenViewportFraction(picture, bounds);
      if (part === null) {
        return;
      }
      const looked = this.lookedView;
      if (
        looked !== null &&
        looked.x === part.x &&
        looked.y === part.y &&
        looked.width === part.width &&
        looked.height === part.height
      ) {
        return;
      }
      this.lookedView = part;
      // Keep the flow typing echo alive: reporting what is looked at is not pointer input.
      const viewInput = encodeScreenView(part.x, part.y, part.width, part.height, this.nextInputOrder(true));
      if (this.sessionId > 0 && !AppStore.instance.isDemo) {
        napi.screenSendInput(this.sessionId, FRAME_KIND_INPUT, viewInput);
      }
    }, 100);
  }

  private stopSession(): void {
    this.endTyping();
    this.typing = null;
    this.keySeq = 0;
    this.resetViewTell();
    if (this.sessionId > 0) {
      napi.screenClose(this.sessionId);
      this.sessionId = 0;
    }
  }

  private startStreamingSession(allowFlow: boolean = true): void {
    this.stopSession();
    this.endedReason = '';
    this.machineError = '';
    this.machineDetail = '';
    if (AppStore.instance.isDemo) {
      this.viewport.setContentSize(960, 600);
      this.cursorLoc = { x: 480, y: 300 };
      this.live = true;
      this.canControl = true;
      this.linkPhase = 'connected';
      this.linkPath = 'direct';
      this.linkRttMs = 8;
      this.recomputeViewportLayout();
      return;
    }
    this.live = false;
    this.linkPhase = 'connecting';
    this.linkLost = false;
    const machine = AppStore.instance.world.machines.find((m: MachineDto) => m.machineId === this.config.machineId);
    const flow = allowFlow && AppStore.instance.getBoolPref('screen-slow-networks', false) &&
      (machine?.platform.toLowerCase().startsWith('darwin') ?? false);
    if (flow) this.typing = new ScreenTyping();
    const deviceLabel =
      deviceInfo.marketName && deviceInfo.marketName.length > 0
        ? deviceInfo.marketName
        : deviceInfo.productModel && deviceInfo.productModel.length > 0
          ? deviceInfo.productModel
          : 'HarmonyOS';
    const opened: number = napi.screenOpen(
      AppStore.instance.screenSocket,
      AppStore.instance.coreToken,
      this.config.machineId,
      deviceLabel,
      this.screenMode === 'direct',
      flow,
      (json: string) => {
        if (this.sessionId === opened) this.handleStatusJson(json);
      },
      (proto: ArrayBuffer, preview: boolean) => {
        if (this.sessionId !== opened) return;
        if (!preview) {
          this.handleScreenEvent(proto);
          return;
        }
        if (!this.tellsView) {
          this.tellsView = true;
          this.lookedView = null;
          this.tellView();
        }
        if (this.typing !== null) {
          const before = this.typing.echo;
          this.typing.take(proto, this.viewport.contentWidth, this.viewport.contentHeight);
          if (this.showKeyboardBar && this.canControl && before !== this.typing.echo) {
            this.redrawMarks();
          }
        }
      }
    );
    this.sessionId = opened;
  }

  private handleStatusJson(json: string): void {
    try {
      const st = JSON.parse(json) as ScreenLinkStatusJson;
      const phase = st.phase ?? st.state ?? 'connecting';
      if (phase === 'fallback') {
        this.startStreamingSession(false);
        return;
      }
      if (phase === 'first_frame') {
        this.live = true;
        return;
      }
      if (phase === 'failed') {
        const transition = screenLinkTransition(this.linkPhase, 'failed', this.live, this.linkLost);
        this.linkPhase = 'failed';
        this.linkLost = transition.lost;
        this.endedReason = st.error ?? '';
        this.showKeyboardBar = false;
        this.endTyping();
        if (transition.haptic === 'error') triggerHaptic('error');
        return;
      }
      const prevPhase = this.linkPhase;
      const transition = screenLinkTransition(prevPhase, phase, this.live, this.linkLost);
      this.linkLost = transition.lost;
      if (transition.haptic === 'warning') triggerHaptic('warning');
      else if (transition.haptic === 'success') triggerHaptic('success');
      this.linkPhase = phase;
      if (st.path !== undefined) {
        this.linkPath = st.path;
      }
      const rtt = st.rtt_ms ?? st.rttMs ?? 0;
      if (rtt > 0) {
        this.linkRttMs = rtt;
      }
      this.linkNearby = st.nearby === true;
      if (st.width !== undefined && st.height !== undefined && st.width > 0 && st.height > 0) {
        this.updateRemoteFormat(st.width, st.height);
      }
    } catch {
      // Ignore malformed status frame
    }
  }

  private handleScreenEvent(ab: ArrayBuffer): void {
    try {
      const ev: ScreenEventDto = decodeScreenEventToDto(ab);
      if (ev.kind === 'format') {
        if (ev.width > 0 && ev.height > 0) {
          this.updateRemoteFormat(ev.width, ev.height);
        }
      } else if (ev.kind === 'state') {
        this.machineError = ev.error === 'ended' ? '' : ev.error;
        this.machineDetail = ev.detail;
        this.canControl = ev.canControl;
        if (!ev.canControl || ev.error) this.endTyping();
      } else if (ev.kind === 'clipboard') {
        if (ev.clipboardText.length > 0) {
          copyTextToClipboard(ev.clipboardText);
          this.flashPill(L('Copied from %@', this.config.machineName));
        }
      }
    } catch {
      // Ignore malformed protobuf frame
    }
  }

  private updateRemoteFormat(width: number, height: number): void {
    const changed = width !== this.viewport.contentWidth || height !== this.viewport.contentHeight;
    this.viewport.setContentSize(width, height);
    if (changed) {
      this.endTyping();
      this.cursorLoc = { x: width / 2, y: height / 2 };
    }
    this.recomputeViewportLayout();
  }

  private sendFrame(kind: number, bytes: Uint8Array): void {
    if (this.sessionId > 0 && !AppStore.instance.isDemo && this.canControl) {
      napi.screenSendInput(this.sessionId, kind, bytes);
    }
  }

  private normX(px: number): number {
    return Math.max(0, Math.min(1, px / Math.max(1, this.viewport.contentWidth)));
  }

  private normY(py: number): number {
    return Math.max(0, Math.min(1, py / Math.max(1, this.viewport.contentHeight)));
  }

  private sendRemoteMove(remotePt: Pt): void {
    this.sendFrame(
      FRAME_KIND_MOVE,
      encodeScreenMove(this.normX(remotePt.x), this.normY(remotePt.y), this.nextInputOrder())
    );
  }

  private sendRemoteButton(remotePt: Pt, down: boolean, rightButton: boolean, clicks: number): void {
    const nx = this.normX(remotePt.x);
    const ny = this.normY(remotePt.y);
    if (down && this.screenMode === 'direct') {
      this.sendFrame(FRAME_KIND_MOVE, encodeScreenMove(nx, ny, this.nextInputOrder()));
    }
    this.sendFrame(
      FRAME_KIND_INPUT,
      encodeScreenButton(nx, ny, down, rightButton, clicks, this.nextInputOrder())
    );
  }

  private sendRemoteClick(remotePt: Pt, rightButton: boolean, clicks: number): void {
    this.sendRemoteButton(remotePt, true, rightButton, clicks);
    this.sendRemoteButton(remotePt, false, rightButton, clicks);
  }

  private sendRemoteWheel(remotePt: Pt, dx: number, dy: number): void {
    this.sendFrame(
      FRAME_KIND_INPUT,
      encodeScreenWheel(this.normX(remotePt.x), this.normY(remotePt.y), dx, dy, this.nextInputOrder())
    );
  }

  private actionTarget(surfacePt: Pt): Pt | null {
    if (!this.canControl) {
      return null;
    }
    if (this.screenMode === 'trackpad') {
      const at = this.viewport.onScreen(this.cursorLoc);
      if (
        this.panning ||
        at.x < 0 ||
        at.y < 0 ||
        at.x > this.surfaceWidthVp ||
        at.y > this.surfaceHeightVp
      ) {
        return null;
      }
      return this.cursorLoc;
    }
    return this.viewport.picturePoint(surfacePt);
  }

  private dragTarget(surfacePt: Pt): Pt {
    if (this.screenMode === 'trackpad') {
      return this.cursorLoc;
    }
    return this.viewport.clampedPicturePoint(surfacePt);
  }

  private cancelOneTouchIfActive(): void {
    if (this.longPressTimer >= 0) {
      clearTimeout(this.longPressTimer);
      this.longPressTimer = -1;
    }
    if (this.holdRingPoint !== null) {
      this.holdRingPoint = null;
      this.redrawMarks();
    }
    if (this.oneTouch.active && this.oneTouch.isDrag) {
      const endPt = this.dragTarget({ x: this.oneTouch.lastX, y: this.oneTouch.lastY });
      this.sendRemoteButton(endPt, false, false, 1);
    }
    this.oneTouch.active = false;
    this.oneTouch.isDrag = false;
    this.oneTouch.isLong = false;
  }

  private averageTouchCenter(touches: Array<TouchObject>): Pt {
    let sx = 0;
    let sy = 0;
    for (let i = 0; i < touches.length; i++) {
      sx += touches[i].x;
      sy += touches[i].y;
    }
    const n = Math.max(1, touches.length);
    return { x: sx / n, y: sy / n };
  }

  private handleSurfaceTouch(event: TouchEvent): void {
    const nowMs = Date.now();
    const touches = event.touches;

    if (event.type === TouchType.Down) {
      if (touches.length === 1) {
        this.cancelOneTouchIfActive();
        this.twoTouch.active = false;
        this.threeTouch.active = false;
        this.gestureLockedUntilAllUp = false;
        const t0 = touches[0];
        this.oneTouch = {
          active: true,
          startX: t0.x,
          startY: t0.y,
          lastX: t0.x,
          lastY: t0.y,
          beganMs: nowMs,
          lastMs: nowMs,
          moved: false,
          isLong: false,
          isDrag: false,
        };
        const target = this.actionTarget({ x: t0.x, y: t0.y });
        if (target !== null) {
          this.longPressTimer = setTimeout(() => {
            this.longPressTimer = -1;
            if (!this.oneTouch.active || this.oneTouch.moved) {
              return;
            }
            if (this.actionTarget({ x: this.oneTouch.startX, y: this.oneTouch.startY }) === null) {
              return;
            }
            this.oneTouch.isLong = true;
            const holdStart: Pt = { x: this.oneTouch.startX, y: this.oneTouch.startY };
            this.holdRingPoint =
              this.screenMode === 'trackpad'
                ? this.viewport.onScreen(this.cursorLoc)
                : holdStart;
            this.redrawMarks();
          }, 420);
        }
      } else if (touches.length === 2) {
        this.cancelOneTouchIfActive();
        this.threeTouch.active = false;
        this.gestureLockedUntilAllUp = false;
        const a = touches[0];
        const b = touches[1];
        const cx = (a.x + b.x) / 2;
        const cy = (a.y + b.y) / 2;
        const dist = Math.hypot(a.x - b.x, a.y - b.y);
        this.twoTouch = {
          active: true,
          kind: 'undecided',
          center0X: cx,
          center0Y: cy,
          distance0: dist,
          centerX: cx,
          centerY: cy,
          distance: dist,
          beganMs: nowMs,
        };
      } else if (touches.length >= 3) {
        this.cancelOneTouchIfActive();
        this.twoTouch.active = false;
        this.gestureLockedUntilAllUp = false;
        const avg = this.averageTouchCenter(touches);
        this.threeTouch = {
          active: true,
          prevX: avg.x,
          prevY: avg.y,
          count: touches.length,
        };
      }
      return;
    }

    if (event.type === TouchType.Move) {
      if (this.gestureLockedUntilAllUp) {
        return;
      }
      if (touches.length >= 3 && this.threeTouch.active) {
        const avg = this.averageTouchCenter(touches);
        if (touches.length === this.threeTouch.count) {
          this.viewport.pan(avg.x - this.threeTouch.prevX, avg.y - this.threeTouch.prevY);
          this.syncViewportState();
        }
        this.threeTouch.prevX = avg.x;
        this.threeTouch.prevY = avg.y;
        this.threeTouch.count = touches.length;
      } else if (touches.length === 1 && this.oneTouch.active) {
        const t0 = touches[0];
        if (!this.oneTouch.moved) {
          if (Math.hypot(t0.x - this.oneTouch.startX, t0.y - this.oneTouch.startY) < 10) {
            return;
          }
          this.oneTouch.moved = true;
          if (!this.oneTouch.isLong && this.longPressTimer >= 0) {
            clearTimeout(this.longPressTimer);
            this.longPressTimer = -1;
          }
          if (this.screenMode === 'trackpad' && !this.panning) {
            const onScr = this.viewport.onScreen(this.cursorLoc);
            const sr = this.viewport.safeRect;
            if (
              onScr.x < sr.x ||
              onScr.x > sr.x + sr.width ||
              onScr.y < sr.y ||
              onScr.y > sr.y + sr.height
            ) {
              this.cursorLoc = this.viewport.visiblePointerTarget();
            }
          }
        }
        const dx = t0.x - this.oneTouch.lastX;
        const dy = t0.y - this.oneTouch.lastY;
        const dtMs = Math.max(1, nowMs - this.oneTouch.lastMs);
        this.oneTouch.lastX = t0.x;
        this.oneTouch.lastY = t0.y;
        this.oneTouch.lastMs = nowMs;

        if (this.oneTouch.isLong && !this.oneTouch.isDrag) {
          const dragStart = this.actionTarget({ x: this.oneTouch.startX, y: this.oneTouch.startY });
          if (dragStart !== null) {
            this.oneTouch.isDrag = true;
            this.sendRemoteButton(dragStart, true, false, 1);
          }
        }

        if (this.screenMode === 'direct' || (this.panning && !this.oneTouch.isDrag)) {
          if (this.oneTouch.isDrag) {
            const nextRemote = this.viewport.clampedPicturePoint({ x: t0.x, y: t0.y });
            this.sendRemoteMove(nextRemote);
            this.holdRingPoint = { x: t0.x, y: t0.y };
            this.redrawMarks();
          } else {
            this.viewport.pan(dx, dy);
            this.syncViewportState();
          }
        } else {
          // Trackpad relative cursor motion with finger velocity acceleration
          const gain = 1.0 + Math.min(2.0, (Math.hypot(dx, dy) / dtMs) * 1.4);
          const sc = Math.max(0.0001, this.viewport.scale);
          this.cursorLoc = {
            x: Math.min(this.viewport.contentWidth - 1, Math.max(0, this.cursorLoc.x + (dx * gain) / sc)),
            y: Math.min(this.viewport.contentHeight - 1, Math.max(0, this.cursorLoc.y + (dy * gain) / sc)),
          };
          this.viewport.follow(this.cursorLoc, 36);
          if (this.oneTouch.isDrag) {
            this.holdRingPoint = this.viewport.onScreen(this.cursorLoc);
          }
          this.syncViewportState();
          this.sendRemoteMove(this.cursorLoc);
        }
      } else if (touches.length === 2 && this.twoTouch.active) {
        const a = touches[0];
        const b = touches[1];
        const cx = (a.x + b.x) / 2;
        const cy = (a.y + b.y) / 2;
        const dist = Math.hypot(a.x - b.x, a.y - b.y);

        if (this.twoTouch.kind === 'undecided') {
          if (Math.abs(dist - this.twoTouch.distance0) > 16) {
            this.twoTouch.kind = 'pinch';
          } else if (Math.hypot(cx - this.twoTouch.center0X, cy - this.twoTouch.center0Y) > 10) {
            this.twoTouch.kind = 'scroll';
          }
        }

        if (this.twoTouch.kind === 'pinch') {
          this.viewport.pinch(
            { x: this.twoTouch.centerX, y: this.twoTouch.centerY },
            { x: cx, y: cy },
            dist / Math.max(1, this.twoTouch.distance)
          );
          this.syncViewportState();
        } else if (this.twoTouch.kind === 'scroll') {
          const target = this.actionTarget({ x: this.twoTouch.center0X, y: this.twoTouch.center0Y });
          if (target !== null) {
            const sc = Math.max(0.0001, this.viewport.scale);
            const wheelDx = -(cx - this.twoTouch.centerX) / sc;
            const wheelDy = -(cy - this.twoTouch.centerY) / sc;
            this.sendRemoteWheel(target, wheelDx, wheelDy);
          }
        }

        this.twoTouch.centerX = cx;
        this.twoTouch.centerY = cy;
        this.twoTouch.distance = dist;
      }
      return;
    }

    if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
      const cancelled = event.type === TouchType.Cancel;
      // Compute remaining active touches after changedTouches lift
      const liftedIds: Array<number> = [];
      for (let i = 0; i < event.changedTouches.length; i++) {
        liftedIds.push(event.changedTouches[i].id);
      }
      const remaining: Array<TouchObject> = [];
      for (let i = 0; i < touches.length; i++) {
        let wasLifted = false;
        for (let j = 0; j < liftedIds.length; j++) {
          if (touches[i].id === liftedIds[j]) {
            wasLifted = true;
            break;
          }
        }
        if (!wasLifted) {
          remaining.push(touches[i]);
        }
      }

      if (this.oneTouch.active) {
        if (this.longPressTimer >= 0) {
          clearTimeout(this.longPressTimer);
          this.longPressTimer = -1;
        }
        this.holdRingPoint = null;
        if (this.oneTouch.isDrag) {
          const endPt = this.dragTarget({ x: this.oneTouch.lastX, y: this.oneTouch.lastY });
          this.sendRemoteButton(endPt, false, false, 1);
        } else if (this.oneTouch.isLong && !this.oneTouch.moved) {
          if (!cancelled) {
            const target = this.actionTarget({ x: this.oneTouch.startX, y: this.oneTouch.startY });
            if (target !== null) {
              const startPt: Pt = { x: this.oneTouch.startX, y: this.oneTouch.startY };
              const rippleAt: Pt =
                this.screenMode === 'trackpad'
                  ? this.viewport.onScreen(this.cursorLoc)
                  : startPt;
              this.addTapRipple(rippleAt);
              this.sendRemoteClick(target, true, 1);
            }
          }
        } else if (!this.oneTouch.moved && !cancelled) {
          const target = this.actionTarget({ x: this.oneTouch.startX, y: this.oneTouch.startY });
          if (target !== null) {
            const isDouble =
              nowMs - this.lastTapMs < 320 &&
              Math.hypot(this.oneTouch.startX - this.lastTapX, this.oneTouch.startY - this.lastTapY) < 28;
            if (isDouble) {
              this.lastTapMs = 0;
            } else {
              this.lastTapMs = nowMs;
              this.lastTapX = this.oneTouch.startX;
              this.lastTapY = this.oneTouch.startY;
            }
            const startPt: Pt = { x: this.oneTouch.startX, y: this.oneTouch.startY };
            const rippleAt: Pt =
              this.screenMode === 'trackpad'
                ? this.viewport.onScreen(this.cursorLoc)
                : startPt;
            this.addTapRipple(rippleAt);
            this.sendRemoteClick(target, false, isDouble ? 2 : 1);
          }
        }
        this.oneTouch.active = false;
        this.redrawMarks();
      } else if (this.twoTouch.active) {
        if (this.twoTouch.kind === 'undecided' && nowMs - this.twoTouch.beganMs < 350 && !cancelled) {
          const target = this.actionTarget({ x: this.twoTouch.center0X, y: this.twoTouch.center0Y });
          if (target !== null) {
            const centerPt: Pt = { x: this.twoTouch.center0X, y: this.twoTouch.center0Y };
            const rippleAt: Pt =
              this.screenMode === 'trackpad'
                ? this.viewport.onScreen(this.cursorLoc)
                : centerPt;
            this.addTapRipple(rippleAt);
            this.sendRemoteClick(target, true, 1);
          }
          this.twoTouch.active = false;
          this.gestureLockedUntilAllUp = remaining.length > 0;
        } else if (
          this.twoTouch.kind === 'pinch' &&
          (this.screenMode === 'direct' || this.panning) &&
          remaining.length === 1 &&
          !cancelled
        ) {
          const rem = remaining[0];
          this.twoTouch.active = false;
          this.oneTouch = {
            active: true,
            startX: rem.x,
            startY: rem.y,
            lastX: rem.x,
            lastY: rem.y,
            beganMs: nowMs,
            lastMs: nowMs,
            moved: true,
            isLong: false,
            isDrag: false,
          };
        } else {
          this.twoTouch.active = false;
          this.gestureLockedUntilAllUp = remaining.length > 0;
        }
      } else if (this.threeTouch.active) {
        if (remaining.length >= 3 && !cancelled) {
          const avg = this.averageTouchCenter(remaining);
          this.threeTouch = {
            active: true,
            prevX: avg.x,
            prevY: avg.y,
            count: remaining.length,
          };
        } else {
          this.threeTouch.active = false;
          this.gestureLockedUntilAllUp = remaining.length > 0;
        }
      }

      if (remaining.length === 0) {
        this.threeTouch.active = false;
        this.gestureLockedUntilAllUp = false;
      }
    }
  }

  private hasActiveModifiers(): boolean {
    return this.cmdOn || this.optOn || this.ctrlOn || this.shiftOn;
  }

  private takeStickyModifiers(): KeyMods {
    const mods: KeyMods = {
      command: this.cmdOn,
      option: this.optOn,
      control: this.ctrlOn,
      shift: this.shiftOn,
    };
    this.cmdOn = false;
    this.optOn = false;
    this.ctrlOn = false;
    this.shiftOn = false;
    return mods;
  }

  private pressNamedKey(namedKey: number): void {
    const mods = this.takeStickyModifiers();
    this.sendFrame(FRAME_KIND_INPUT, encodeScreenKey(namedKey, '', mods, this.nextInputOrder(), ++this.keySeq));
  }

  private sendSingleCharInput(ch: string): void {
    if (ch.length === 0) {
      return;
    }
    if (ch === '\n' || ch === '\r') {
      this.pressNamedKey(NAMED_KEY_RETURN);
      return;
    }
    if (this.hasActiveModifiers()) {
      const mods = this.takeStickyModifiers();
      this.sendFrame(FRAME_KIND_INPUT, encodeScreenKey(0, ch, mods, this.nextInputOrder(), ++this.keySeq));
    } else {
      this.sendFrame(FRAME_KIND_INPUT, this.textFrame(ch, true));
    }
  }

  private handleKeyBarWillInsert(info: InsertValue): boolean {
    if (this.hasActiveModifiers() && info.insertValue.length === 1) {
      this.sendSingleCharInput(info.insertValue);
      return false;
    }
    return true;
  }

  private handleKeyBarWillDelete(_info: DeleteValue): boolean {
    if (this.textToSend.length === 0) {
      this.pressNamedKey(NAMED_KEY_BACKSPACE);
      return false;
    }
    return true;
  }

  private clearKeyBarText(): void {
    this.textToSend = '';
    this.prevInputText = '';
    this.streamedText = '';
  }

  private sendCommittedKeyBarText(text: string): void {
    if (text.length === 0) {
      return;
    }
    if (this.hasActiveModifiers()) {
      const mods = this.takeStickyModifiers();
      this.sendFrame(
        FRAME_KIND_INPUT,
        encodeScreenKey(0, text.slice(0, 1), mods, this.nextInputOrder(), ++this.keySeq)
      );
      return;
    }
    if (text.length > 8 || text.indexOf('\n') >= 0 || text.indexOf('\r') >= 0) {
      if (utf8ByteLength(text) > CLIPBOARD_MAX_BYTES) {
        this.flashPill(L('Too much text to paste'));
        return;
      }
      this.sendFrame(
        FRAME_KIND_INPUT,
        encodeScreenClipboard(text, this.terminalPaste, this.nextInputOrder())
      );
      return;
    }
    this.sendFrame(FRAME_KIND_INPUT, this.textFrame(text, true));
  }

  private handleKeyBarTextChanged(nextVal: string, previewText?: PreviewText): void {
    this.textToSend = nextVal;
    if (previewText !== undefined && previewText.value.length > 0) {
      // Still composing with the IME; wait for the committed value.
      return;
    }
    const prev = this.prevInputText;
    if (nextVal === prev) {
      return;
    }
    const inserted = screenKeyBarInsertDelta(prev, nextVal);
    if (inserted.length > 0) {
      // Committed text of any length (including a Chinese word) goes out at once, then clears like iOS ScreenKeyField.
      this.sendCommittedKeyBarText(inserted);
      this.clearKeyBarText();
      return;
    }
    if (nextVal.length < prev.length && prev.startsWith(nextVal)) {
      const removedCount = prev.length - nextVal.length;
      for (let i = 0; i < removedCount; i++) {
        this.pressNamedKey(NAMED_KEY_BACKSPACE);
      }
      this.prevInputText = nextVal;
      this.streamedText = nextVal;
      return;
    }
    if (nextVal.length > 0) {
      this.sendCommittedKeyBarText(nextVal);
      this.clearKeyBarText();
      return;
    }
    this.prevInputText = nextVal;
  }

  private flushPendingKeyboardText(): void {
    const full = this.textToSend;
    const pending = full.startsWith(this.streamedText) ? full.slice(this.streamedText.length) : full;
    this.textToSend = '';
    this.prevInputText = '';
    this.streamedText = '';
    if (pending.length === 0) {
      return;
    }
    if (this.hasActiveModifiers()) {
      const mods = this.takeStickyModifiers();
      const ch = pending.slice(0, 1);
      this.sendFrame(FRAME_KIND_INPUT, encodeScreenKey(0, ch, mods, this.nextInputOrder(), ++this.keySeq));
    } else {
      this.sendFrame(FRAME_KIND_INPUT, this.textFrame(pending, true));
    }
  }

  private submitKeyboardText(): void {
    if (this.textToSend.length === 0) {
      return;
    }
    this.flushPendingKeyboardText();
  }

  private handleKeyBarSubmit(): void {
    if (this.textToSend.length > 0) {
      this.flushPendingKeyboardText();
    }
    this.pressNamedKey(NAMED_KEY_RETURN);
  }

  private async pasteFromDeviceClipboard(): Promise<void> {
    const clip = await readSystemClipboardText();
    if (clip.length === 0) {
      return;
    }
    if (utf8ByteLength(clip) > CLIPBOARD_MAX_BYTES) {
      this.flashPill(L('Too much text to paste'));
      return;
    }
    this.sendFrame(
      FRAME_KIND_INPUT,
      encodeScreenClipboard(clip, this.terminalPaste, this.nextInputOrder())
    );
  }

  private setTerminalPasteMode(isTerm: boolean): void {
    this.terminalPaste = isTerm;
    this.showPasteMenu = false;
    AppStore.instance.setBoolPref('screen-paste-terminal', isTerm);
  }

  private cancelKeyBarFocusTimer(): void {
    if (this.keyBarFocusTimer >= 0) {
      clearTimeout(this.keyBarFocusTimer);
      this.keyBarFocusTimer = -1;
    }
  }

  private requestKeyBarFocus(): void {
    if (!this.showKeyboardBar) {
      return;
    }
    const focusInput = (): void => {
      if (!this.showKeyboardBar) {
        return;
      }
      try {
        focusControl.requestFocus('screen-key-input');
      } catch {
        // Best-effort focus request while the key bar is being attached
      }
    };
    focusInput();
    this.cancelKeyBarFocusTimer();
    this.keyBarFocusTimer = setTimeout(() => {
      this.keyBarFocusTimer = -1;
      focusInput();
    }, 50);
  }

  private setFolded(next: boolean): void {
    this.barFolded = next;
    AppStore.instance.setBoolPref('screen-bar-folded', next);
  }

  private closeOverlay(): void {
    this.stopSession();
    this.applyWindowImmersiveState(false);
    AppStore.instance.closeScreenControl();
  }

  private isIconKey(keyId: string): boolean {
    return (
      keyId === 'left' ||
      keyId === 'down' ||
      keyId === 'up' ||
      keyId === 'right' ||
      keyId === 'backspace' ||
      keyId === 'return'
    );
  }

  private keyIconName(keyId: string): string {
    if (keyId === 'left') return 'arrow.left';
    if (keyId === 'down') return 'arrow.down';
    if (keyId === 'up') return 'arrow.up';
    if (keyId === 'right') return 'arrow.right';
    if (keyId === 'backspace') return 'delete.left';
    if (keyId === 'return') return 'return';
    return 'circle';
  }

  private keyLabelText(keyId: string): string {
    if (keyId === 'paste') return L('Paste');
    if (keyId === 'paste_style') return this.terminalPaste ? 'Ctrl+Shift+V' : 'Ctrl+V';
    if (keyId === 'esc') return 'esc';
    if (keyId === 'tab') return 'tab';
    if (keyId === 'ctrl') return this.isLinuxTarget() ? 'Ctrl' : '⌃';
    if (keyId === 'opt') return this.isLinuxTarget() ? 'Alt' : '⌥';
    if (keyId === 'cmd') return this.isLinuxTarget() ? 'Super' : '⌘';
    if (keyId === 'shift') return '⇧';
    return keyId;
  }

  private isKeyActive(keyId: string): boolean {
    if (keyId === 'paste_style') return this.showPasteMenu;
    if (keyId === 'ctrl') return this.ctrlOn;
    if (keyId === 'opt') return this.optOn;
    if (keyId === 'cmd') return this.cmdOn;
    if (keyId === 'shift') return this.shiftOn;
    return false;
  }

  private handleKeyButtonTap(keyId: string): void {
    if (keyId === 'paste_style') {
      this.showPasteMenu = !this.showPasteMenu;
    } else if (keyId === 'esc') {
      this.pressNamedKey(NAMED_KEY_ESCAPE);
    } else if (keyId === 'tab') {
      this.pressNamedKey(NAMED_KEY_TAB);
    } else if (keyId === 'ctrl') {
      this.ctrlOn = !this.ctrlOn;
    } else if (keyId === 'opt') {
      this.optOn = !this.optOn;
    } else if (keyId === 'cmd') {
      this.cmdOn = !this.cmdOn;
    } else if (keyId === 'shift') {
      this.shiftOn = !this.shiftOn;
    } else if (keyId === 'left') {
      this.pressNamedKey(NAMED_KEY_LEFT);
    } else if (keyId === 'down') {
      this.pressNamedKey(NAMED_KEY_DOWN);
    } else if (keyId === 'up') {
      this.pressNamedKey(NAMED_KEY_UP);
    } else if (keyId === 'right') {
      this.pressNamedKey(NAMED_KEY_RIGHT);
    } else if (keyId === 'backspace') {
      this.pressNamedKey(NAMED_KEY_BACKSPACE);
    } else if (keyId === 'return') {
      this.pressNamedKey(NAMED_KEY_RETURN);
    }
  }

  private centerNoticeIconName(): string {
    if (this.machineError === 'locked' || this.endedReason === 'the screen is locked') {
      return 'lock';
    }
    return 'display';
  }

  private qualityText(): string {
    if (this.linkPhase === 'connected') {
      const ms = Math.max(1, this.linkRttMs > 0 ? this.linkRttMs : 1);
      return this.linkPath === 'relay' ? L('Relayed · %lld ms', ms) : L('%lld ms', ms);
    }
    if (this.linkPhase === 'reconnecting') {
      return L('Reconnecting…');
    }
    return this.live ? '' : L('Connecting…');
  }

  private healthDotColor(): string {
    if (this.linkPhase !== 'connected' || !this.live) {
      return '#8E8E93';
    }
    if (this.linkPath === 'relay' || this.linkRttMs > 150) {
      return '#FF9F0A';
    }
    return '#30D158';
  }

  private shouldShowStateNotice(): boolean {
    if (this.machineError.length > 0 || this.endedReason.length > 0) {
      return true;
    }
    return !this.live;
  }

  private isConnectingOnlyNotice(): boolean {
    return this.machineError.length === 0 && this.endedReason.length === 0 && !this.live;
  }

  private stateNoticeTitle(): string {
    const name = this.config.machineName;
    if (this.machineError === 'locked' || this.endedReason === 'the screen is locked') {
      return L('%@ is locked', name);
    }
    if (this.endedReason.length > 0) {
      return L('The session ended');
    }
    if (this.machineError === 'screen_recording') {
      return L('%@ can’t show its screen yet', name);
    }
    if (this.machineError === 'consent') {
      return L('%@ is asking at its screen', name);
    }
    if (this.machineError === 'no_display') {
      return L('%@ has no desktop running', name);
    }
    if (this.machineError.length > 0) {
      return L('%@ can’t show its screen', name);
    }
    return L('Connecting to %@…', name);
  }

  private stateNoticeDetail(): string {
    const name = this.config.machineName;
    if (this.machineError === 'locked' || this.endedReason === 'the screen is locked') {
      return L('GNOME shares no locked screen. Unlock it at the computer, then connect again.');
    }
    if (this.endedReason.length > 0) {
      if (this.endedReason === 'the machine ended the session') {
        return L('Another device took over, or the session was stopped on %@.', name);
      }
      if (this.endedReason === 'the connection to the machine was lost') {
        return L('The connection to %@ was lost.', name);
      }
      return this.endedReason;
    }
    if (this.machineError === 'screen_recording') {
      return L(
        'On that Mac, open System Settings › Privacy & Security › Screen & System Audio Recording and turn on Hermesh. Then connect again.'
      );
    }
    if (this.machineError === 'consent') {
      return L('Someone at that computer allows it there, once. After that it connects without asking.');
    }
    if (this.machineError === 'no_display') {
      return L('Log in to its desktop, then connect again.');
    }
    return this.machineDetail.length > 0 ? this.machineDetail : this.machineError;
  }

  private watchOnlyText(): string {
    if (this.isLinuxTarget()) {
      return L(
        'You can watch, not control: %@ shares its screen without its keyboard and mouse.',
        this.config.machineName
      );
    }
    return L('You can watch, not control: on %@, turn on Accessibility for hermeshd.', this.config.machineName);
  }

  private showRelayedNearbyHint(): boolean {
    return (
      this.live &&
      this.endedReason.length === 0 &&
      this.linkPhase === 'connected' &&
      this.linkPath === 'relay' &&
      this.linkNearby &&
      !this.relayHintDismissed
    );
  }

  build() {
    Column() {
      // Main viewport Stack (hardware H.264 surface + Trackpad/Ripple Canvas + Notice/Pills + Floating Bar)
      Stack({ alignContent: Alignment.TopStart }) {
        // Fitted / Zoomed / Panned Remote Picture Frame
        Stack() {
          if (AppStore.instance.isDemo) {
            this.renderSyntheticDemoDesktop()
          } else {
            XComponent({
              id: 'hermesh_screen_surface',
              type: XComponentType.SURFACE,
              libraryname: 'hermesh_napi',
            })
              .width('100%')
              .height('100%')
              .onLoad(() => {
                this.startStreamingSession();
              })
          }
        }
        .width(this.picW)
        .height(this.picH)
        .position({ x: this.picX, y: this.picY })
        .backgroundColor('#0B0D14')

        // Full-screen Gesture & Trackpad Cursor / Tap Ripple / Long-Press Ring Overlay
        Canvas(this.marksCtx)
          .width('100%')
          .height('100%')
          .onReady(() => {
            if (AppStore.instance.isDemo && !this.live) {
              this.startStreamingSession();
            }
            this.redrawMarks();
          })
          .onTouch((event: TouchEvent) => {
            this.handleSurfaceTouch(event);
          })

        // Center Notice (Connecting, Locked, Screen Recording Permission, Consent, No Display, Session Ended)
        if (this.shouldShowStateNotice()) {
          Column() {
            this.renderCenterNotice()
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .hitTestBehavior(this.isConnectingOnlyNotice() ? HitTestMode.None : HitTestMode.Transparent)
        }

        // Top Frosted Dark Glass HUD Pills (Reconnecting, Watch-only, Clipboard flash, Nearby Relay hint)
        Column({ space: 8 }) {
          if (this.live && this.endedReason.length === 0 && this.linkPhase === 'reconnecting') {
            Row({ space: 8 }) {
              LoadingProgress()
                .width(14)
                .height(14)
                .color('#FFFFFF')
              Text(L('Reconnecting…'))
                .fontSize(12.5)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.fixed_light_content'))
            }
            .padding({ left: 15, right: 15, top: 8, bottom: 8 })
            .backgroundColor($r('app.color.screen_control_bg'))
            .backdropBlur(28)
            .border({ width: 0.5, color: '#29FFFFFF' })
            .borderRadius(22)
            .shadow({ radius: 20, color: '#55000000', offsetX: 0, offsetY: 6 })
          }

          if (this.live && this.endedReason.length === 0 && !this.canControl) {
            Row({ space: 8 }) {
              HermeshSymbol({
                name: 'display',
                sizeVp: 14,
                color: '#CCFFFFFF',
                strokeWidth: 1.85,
              })
              Text(this.watchOnlyText())
                .fontSize(12.5)
                .fontColor($r('app.color.fixed_light_content'))
                .textAlign(TextAlign.Center)
                .constraintSize({ maxWidth: 360 })
            }
            .padding({ left: 15, right: 15, top: 8, bottom: 8 })
            .backgroundColor($r('app.color.screen_control_bg'))
            .backdropBlur(28)
            .border({ width: 0.5, color: '#29FFFFFF' })
            .borderRadius(22)
            .shadow({ radius: 20, color: '#55000000', offsetX: 0, offsetY: 6 })
          }

          if (this.flashedText.length > 0) {
            Text(this.flashedText)
              .fontSize(12.5)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.fixed_light_content'))
              .textAlign(TextAlign.Center)
              .padding({ left: 15, right: 15, top: 8, bottom: 8 })
              .backgroundColor($r('app.color.screen_control_bg'))
              .backdropBlur(28)
              .border({ width: 0.5, color: '#29FFFFFF' })
              .borderRadius(22)
              .shadow({ radius: 20, color: '#55000000', offsetX: 0, offsetY: 6 })
          }

          if (this.showRelayedNearbyHint()) {
            Row({ space: 8 }) {
              Text(
                L(
                  'Relayed, though %@ looks to be on this network. To connect directly, allow Local Network for hermeshd on %@.',
                  this.config.machineName,
                  this.config.machineName
                )
              )
                .fontSize(12)
                .lineHeight(17)
                .fontColor($r('app.color.fixed_light_content'))
                .layoutWeight(1)

              Button({ type: ButtonType.Normal, stateEffect: true }) {
                HermeshSymbol({
                  name: 'xmark',
                  sizeVp: 13,
                  color: '#CCFFFFFF',
                  strokeWidth: 2.0,
                })
              }
              .padding(0)
              .width(30)
              .height(30)
              .borderRadius(15)
              .buttonStyle(ButtonStyleMode.NORMAL)
              .backgroundColor('#1FFFFFFF')
              .accessibilityText(L('Dismiss'))
              .onClick(() => {
                this.relayHintDismissed = true;
              })
            }
            .width('92%')
            .constraintSize({ maxWidth: 420 })
            .padding({ left: 15, right: 8, top: 10, bottom: 10 })
            .backgroundColor($r('app.color.screen_control_bg'))
            .backdropBlur(28)
            .border({ width: 0.5, color: '#29FFFFFF' })
            .borderRadius(22)
            .shadow({ radius: 20, color: '#55000000', offsetX: 0, offsetY: 6 })
          }
        }
        .width('100%')
        .padding({ top: AppStore.instance.topInsetVp + 8, left: 16, right: 16 })
        .alignItems(HorizontalAlign.Center)
        .hitTestBehavior(HitTestMode.Transparent)

        // Linux Paste As Dropdown Popover (above ScreenKeyBar)
        if (this.showKeyboardBar && this.showPasteMenu && this.isLinuxTarget()) {
          Column({ space: 4 }) {
            Text(L('Paste As'))
              .fontSize(11.5)
              .fontWeight(FontWeight.Medium)
              .fontColor('#CCFFFFFF')
              .padding({ left: 12, right: 12, top: 6, bottom: 2 })

            this.renderPasteMenuItem(false)
            this.renderPasteMenuItem(true)
          }
          .width(228)
          .padding(6)
          .backgroundColor($r('app.color.screen_control_bg'))
          .backdropBlur(28)
          .border({ width: 0.5, color: '#29FFFFFF' })
          .borderRadius(18)
          .shadow({ radius: 20, color: '#55000000', offsetX: 0, offsetY: 6 })
          .position({ x: 12, y: Math.max(40, this.surfaceHeightVp - 114) })
        }

        // Collapsible Edge-Snapping Floating ScreenBarHost (Ball or Bar)
        Column() {
          if (this.barFolded) {
            this.renderFloatingBall()
          } else if (this.isBarVertical()) {
            this.renderVerticalBar()
          } else {
            this.renderHorizontalBar()
          }
        }
        .position({ x: this.barLeftVp(), y: this.barTopVp() })
        .onAreaChange((_oldArea: Area, newArea: Area) => {
          const w = Number(newArea.width);
          const h = Number(newArea.height);
          if (w > 0 && h > 0) {
            this.barWidthVp = w;
            this.barHeightVp = h;
          }
        })
        .gesture(
          PanGesture({ distance: 12 })
            .onActionStart(() => {
              const c = this.barSettledCenter();
              this.barDragStartX = c.x;
              this.barDragStartY = c.y;
              this.barDragX = c.x;
              this.barDragY = c.y;
              this.barDragging = true;
            })
            .onActionUpdate((ev: GestureEvent) => {
              this.barDragX = this.barDragStartX + ev.offsetX;
              this.barDragY = this.barDragStartY + ev.offsetY;
            })
            .onActionEnd((ev: GestureEvent) => {
              const projX = Math.max(
                0,
                Math.min(this.surfaceWidthVp, this.barDragStartX + ev.offsetX + ev.velocityX * 0.16)
              );
              const projY = Math.max(
                0,
                Math.min(this.surfaceHeightVp, this.barDragStartY + ev.offsetY + ev.velocityY * 0.16)
              );
              const next = this.computeNearestBarPlacement(projX, projY);
              animateTo({ duration: 280, curve: Curve.FastOutSlowIn }, () => {
                this.saveBarPlacement(next.edge, next.along);
                this.barDragging = false;
              });
            })
            .onActionCancel(() => {
              animateTo({ duration: 280, curve: Curve.FastOutSlowIn }, () => {
                this.barDragging = false;
              });
            })
        )
      }
      .width('100%')
      .layoutWeight(1)
      .clip(true)
      .backgroundColor('#000000')
      .onAreaChange((_oldVal: Area, newVal: Area) => {
        const w = Number(newVal.width);
        const h = Number(newVal.height);
        if (w > 0 && h > 0 && (w !== this.surfaceWidthVp || h !== this.surfaceHeightVp)) {
          const prevWide = this.surfaceWidthVp > this.surfaceHeightVp;
          const nextWide = w > h;
          this.surfaceWidthVp = w;
          this.surfaceHeightVp = h;
          if (prevWide !== nextWide) {
            this.loadBarPlacement(nextWide);
          }
          this.recomputeViewportLayout();
        }
      })

      // Frosted Dark Glass ScreenKeyBar + Remote Text Input
      if (this.showKeyboardBar) {
        this.renderScreenKeyBar()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#000000')
  }

  @Builder
  renderSyntheticDemoDesktop() {
    Column() {
      // Simulated top menu bar
      Row({ space: 6 }) {
        HermeshMarkView({
          sizeVp: 13,
          isDark: true,
        })
        HermeshSymbol({
          name: 'display',
          sizeVp: 12,
          color: '#E5E7EB',
          strokeWidth: 1.8,
        })
        Text(this.config.machineName)
          .fontSize(11)
          .fontWeight(FontWeight.Bold)
          .fontColor('#E5E7EB')
        Blank()
        Text('960 · 600')
          .fontSize(10.5)
          .fontFeature('"tnum" 1')
          .fontColor('#9CA3AF')
      }
      .width('100%')
      .height('8%')
      .padding({ left: 12, right: 12 })
      .backgroundColor('#2D364C')

      // Desktop workspace
      Column({ space: 6 }) {
        Text(this.config.machineName)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.fixed_light_content'))
        Text(this.screenMode === 'trackpad' ? L('Trackpad Mode') : L('Direct Touch'))
          .fontSize(12)
          .fontColor('#CBD5E1')
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
      .backgroundColor('#1E293B')

      // Simulated dock bar
      Row() {
        Row()
          .width('16%')
          .height('65%')
          .borderRadius(6)
          .backgroundColor('#F5C738')
      }
      .width('100%')
      .height('10%')
      .justifyContent(FlexAlign.Center)
      .backgroundColor('#248F9E')
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  renderCenterNotice() {
    if (this.isConnectingOnlyNotice()) {
      Column({ space: 14 }) {
        MovingMarkView({
          sizeVp: 40,
          motion: 'pulse',
          isDark: true,
        })
        Text(L('Connecting to %@…', this.config.machineName))
          .fontSize(14)
          .fontColor('#CCFFFFFF')
      }
    } else {
      Column({ space: 14 }) {
        Stack({ alignContent: Alignment.Center }) {
          HermeshSymbol({
            name: this.centerNoticeIconName(),
            sizeVp: 21,
            color: this.palette.fixedLight,
            strokeWidth: 1.85,
          })
        }
        .width(44)
        .height(44)
        .borderRadius(22)
        .backgroundColor('#1FFFFFFF')
        .border({ width: 0.5, color: '#29FFFFFF' })

        Text(this.stateNoticeTitle())
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.fixed_light_content'))
          .textAlign(TextAlign.Center)

        if (this.stateNoticeDetail().length > 0) {
          Text(this.stateNoticeDetail())
            .fontSize(13.5)
            .lineHeight(19)
            .fontColor('#CCFFFFFF')
            .textAlign(TextAlign.Center)
        }

        Button({ type: ButtonType.Capsule }) {
          Row({ space: 7 }) {
            HermeshSymbol({
              name: 'arrow.clockwise',
              sizeVp: 14,
              color: this.palette.fixedLight,
              strokeWidth: 2.0,
            })
            Text(L('Reconnect'))
              .fontSize(13.5)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.fixed_light_content'))
          }
        }
        .height(38)
        .padding({ left: 18, right: 18 })
        .buttonStyle(ButtonStyleMode.EMPHASIZED)
        .backgroundColor(this.palette.brandAccent)
        .borderRadius(19)
        .onClick(() => {
          this.startStreamingSession();
        })
      }
      .width('86%')
      .constraintSize({ maxWidth: 420 })
      .padding(24)
      .backgroundColor($r('app.color.screen_control_bg'))
      .backdropBlur(28)
      .border({ width: 0.5, color: '#29FFFFFF' })
      .borderRadius(22)
      .shadow({ radius: 20, color: '#55000000', offsetX: 0, offsetY: 6 })
    }
  }

  @Builder
  renderFloatingBall() {
    Stack({ alignContent: Alignment.Center }) {
      HermeshSymbol({
        name: 'expand.diagonal',
        sizeVp: 16,
        color: this.palette.fixedLight,
        strokeWidth: 1.9,
      })

      Row()
        .width(8)
        .height(8)
        .borderRadius(4)
        .backgroundColor(this.healthDotColor())
        .border({ width: 1.2, color: '#141418' })
        .offset({ x: 11, y: -11 })
    }
    .width(44)
    .height(44)
    .backgroundColor($r('app.color.screen_control_bg'))
    .backdropBlur(28)
    .border({ width: 0.5, color: '#29FFFFFF' })
    .borderRadius(22)
    .shadow({ radius: 20, color: '#55000000', offsetX: 0, offsetY: 6 })
    .accessibilityText(L('Show Controls'))
    .onClick(() => {
      this.setFolded(false);
    })
  }

  @Builder
  renderHorizontalBar() {
    Row({ space: 2 }) {
      this.renderBarCollapseButton()
      this.renderBarQualityChip(false)
      this.renderBarModeButton()
      if (this.screenMode === 'trackpad') {
        this.renderBarPanButton()
      }
      if (this.viewTransformed) {
        this.renderBarFitButton()
      }
      this.renderBarKeyboardButton()
      this.renderBarCloseButton()
    }
    .padding(3)
    .backgroundColor($r('app.color.screen_control_bg'))
    .backdropBlur(28)
    .border({ width: 0.5, color: '#29FFFFFF' })
    .borderRadius(22)
    .shadow({ radius: 20, color: '#55000000', offsetX: 0, offsetY: 6 })
  }

  @Builder
  renderVerticalBar() {
    Column({ space: 2 }) {
      this.renderBarCollapseButton()
      this.renderBarQualityChip(true)
      this.renderBarModeButton()
      if (this.screenMode === 'trackpad') {
        this.renderBarPanButton()
      }
      if (this.viewTransformed) {
        this.renderBarFitButton()
      }
      this.renderBarKeyboardButton()
      this.renderBarCloseButton()
    }
    .padding(3)
    .backgroundColor($r('app.color.screen_control_bg'))
    .backdropBlur(28)
    .border({ width: 0.5, color: '#29FFFFFF' })
    .borderRadius(22)
    .shadow({ radius: 20, color: '#55000000', offsetX: 0, offsetY: 6 })
  }

  @Builder
  renderBarCollapseButton() {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      HermeshSymbol({
        name: 'collapse.diagonal',
        sizeVp: 16,
        color: '#CCFFFFFF',
        strokeWidth: 1.85,
      })
    }
    .buttonStyle(ButtonStyleMode.TEXTUAL)
    .backgroundColor(Color.Transparent)
    .padding(0)
    .width(38)
    .height(38)
    .borderRadius(19)
    .accessibilityText(L('Hide Controls'))
    .onClick(() => {
      this.setFolded(true);
    })
  }

  @Builder
  renderBarQualityChip(vertical: boolean) {
    if (vertical) {
      Row() {
        Row()
          .width(7)
          .height(7)
          .borderRadius(3.5)
          .backgroundColor(this.healthDotColor())
      }
      .width(38)
      .padding({ top: 6, bottom: 6 })
      .justifyContent(FlexAlign.Center)
      .onClick(() => {
        if (this.sessionId > 0) {
          napi.screenRequestKeyframe(this.sessionId);
        }
      })
    } else {
      Row({ space: 6 }) {
        Row()
          .width(7)
          .height(7)
          .borderRadius(3.5)
          .backgroundColor(this.healthDotColor())
        if (this.qualityText().length > 0 && !(this.screenMode === 'trackpad' && this.viewTransformed)) {
          Text(this.qualityText())
            .fontSize(11.5)
            .fontFeature('"tnum" 1')
            .fontColor('#CCFFFFFF')
            .maxLines(1)
        }
      }
      .height(38)
      .padding({ left: 6, right: 6 })
      .onClick(() => {
        if (this.sessionId > 0) {
          napi.screenRequestKeyframe(this.sessionId);
        }
      })
    }
  }

  @Builder
  renderBarModeButton() {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      HermeshSymbol({
        name: this.screenMode === 'trackpad' ? 'cursor.motion' : 'hand.tap',
        sizeVp: 17,
        color: this.palette.fixedLight,
        strokeWidth: 1.85,
      })
    }
    .buttonStyle(ButtonStyleMode.TEXTUAL)
    .backgroundColor(Color.Transparent)
    .padding(0)
    .width(38)
    .height(38)
    .borderRadius(19)
    .accessibilityText(this.screenMode === 'trackpad' ? L('Trackpad Mode') : L('Direct Touch'))
    .onClick(() => {
      this.switchScreenMode(this.screenMode === 'trackpad' ? 'direct' : 'trackpad');
    })
  }

  @Builder
  renderBarPanButton() {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      HermeshSymbol({
        name: 'hand.raised',
        sizeVp: 17,
        color: this.panning ? this.palette.fixedLight : '#CCFFFFFF',
        strokeWidth: 1.85,
      })
    }
    .padding(0)
    .width(38)
    .height(38)
    .borderRadius(19)
    .buttonStyle(ButtonStyleMode.NORMAL)
    .backgroundColor(this.panning ? '#3DFFFFFF' : 'transparent')
    .accessibilityText(L('Pan Screen'))
    .onClick(() => {
      this.panning = !this.panning;
    })
  }

  @Builder
  renderBarFitButton() {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      HermeshSymbol({
        name: 'viewfinder',
        sizeVp: 17,
        color: this.palette.fixedLight,
        strokeWidth: 1.85,
      })
    }
    .buttonStyle(ButtonStyleMode.TEXTUAL)
    .backgroundColor(Color.Transparent)
    .padding(0)
    .width(38)
    .height(38)
    .borderRadius(19)
    .accessibilityText(L('Fit Screen'))
    .onClick(() => {
      this.resetViewportFit();
    })
  }

  @Builder
  renderBarKeyboardButton() {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      HermeshSymbol({
        name: 'keyboard',
        sizeVp: 17,
        color: this.showKeyboardBar ? this.palette.fixedLight : '#CCFFFFFF',
        strokeWidth: 1.85,
      })
    }
    .padding(0)
    .width(38)
    .height(38)
    .borderRadius(19)
    .buttonStyle(ButtonStyleMode.NORMAL)
    .backgroundColor(this.showKeyboardBar ? '#3DFFFFFF' : 'transparent')
    .accessibilityText(L('Keyboard'))
    .onClick(() => {
      const next = !this.showKeyboardBar;
      this.showKeyboardBar = next;
      this.endTyping();
      this.showPasteMenu = false;
      this.cancelKeyBarFocusTimer();
      this.recomputeViewportLayout();
      if (next) {
        this.requestKeyBarFocus();
      }
    })
  }

  @Builder
  renderBarCloseButton() {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      HermeshSymbol({
        name: 'xmark',
        sizeVp: 16,
        color: '#CCFFFFFF',
        strokeWidth: 2.0,
      })
    }
    .buttonStyle(ButtonStyleMode.TEXTUAL)
    .backgroundColor(Color.Transparent)
    .padding(0)
    .width(38)
    .height(38)
    .borderRadius(19)
    .accessibilityText(L('Close'))
    .onClick(() => {
      this.closeOverlay();
    })
  }

  @Builder
  renderPasteMenuItem(isTerminalOption: boolean) {
    Row({ space: 8 }) {
      Stack({ alignContent: Alignment.Center }) {
        if (this.terminalPaste === isTerminalOption) {
          HermeshSymbol({
            name: 'checkmark',
            sizeVp: 14,
            color: this.palette.fixedLight,
            strokeWidth: 2.2,
          })
        }
      }
      .width(16)
      .height(16)

      Text(isTerminalOption ? L('Terminal (Ctrl+Shift+V)') : L('App (Ctrl+V)'))
        .fontSize(13)
        .fontColor($r('app.color.fixed_light_content'))
        .layoutWeight(1)
    }
    .width('100%')
    .padding({ left: 10, right: 10, top: 8, bottom: 8 })
    .borderRadius(11)
    .backgroundColor(this.terminalPaste === isTerminalOption ? '#24FFFFFF' : 'transparent')
    .onClick(() => {
      this.setTerminalPasteMode(isTerminalOption);
    })
  }

  @Builder
  renderScreenKeyBar() {
    Column({ space: 0 }) {
      // Text input box row for remote typing / IME composition
      Row({ space: 8 }) {
        TextInput({ text: this.textToSend, placeholder: this.config.machineName })
          .id('screen-key-input')
          .layoutWeight(1)
          .height(36)
          .fontSize(13.5)
          .fontColor($r('app.color.fixed_light_content'))
          .placeholderColor('#8E8E93')
          .backgroundColor('#1FFFFFFF')
          .border({ width: 0.5, color: '#29FFFFFF' })
          .borderRadius(18)
          .onWillInsert((info: InsertValue): boolean => {
            return this.handleKeyBarWillInsert(info);
          })
          .onWillDelete((info: DeleteValue): boolean => {
            return this.handleKeyBarWillDelete(info);
          })
          .onChange((v: string, previewText?: PreviewText) => {
            this.handleKeyBarTextChanged(v, previewText);
          })
          .onSubmit(() => {
            this.handleKeyBarSubmit();
          })

        Button(L('Send'))
          .height(34)
          .fontSize(12.5)
          .fontWeight(FontWeight.Medium)
          .padding({ left: 14, right: 14 })
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(this.textToSend.length > 0 ? this.palette.brandAccent : '#1FFFFFFF')
          .fontColor(this.textToSend.length > 0 ? this.palette.fixedLight : '#8E8E93')
          .borderRadius(17)
          .onClick(() => {
            this.submitKeyboardText();
          })
      }
      .width('100%')
      .padding({ left: 10, right: 10, top: 8, bottom: 5 })

      // Frosted dark glass key row: PasteButton (+ Linux Paste As), esc, tab, sticky modifiers, arrows, backspace, return, Hide Keyboard
      Scroll() {
        Row({ space: 6 }) {
          PasteButton({
            icon: PasteIconStyle.LINES,
            text: PasteDescription.PASTE,
            buttonType: ButtonType.Capsule,
          })
            .height(34)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .iconSize(14)
            .fontColor($r('app.color.fixed_light_content'))
            .iconColor('#FFFFFF')
            .backgroundColor('#2C2C32')
            .borderWidth(0.5)
            .borderColor('#484852')
            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
            .onClick((_event: ClickEvent, result: PasteButtonOnClickResult) => {
              if (result === PasteButtonOnClickResult.SUCCESS) {
                void this.pasteFromDeviceClipboard();
              }
            })

          if (this.isLinuxTarget()) {
            this.renderKeyButton('paste_style')
          }

          this.renderKeyButton('esc')
          this.renderKeyButton('tab')

          if (this.isLinuxTarget()) {
            this.renderKeyButton('ctrl')
            this.renderKeyButton('opt')
            this.renderKeyButton('cmd')
          } else {
            this.renderKeyButton('cmd')
            this.renderKeyButton('opt')
            this.renderKeyButton('ctrl')
          }

          this.renderKeyButton('shift')
          this.renderKeyButton('left')
          this.renderKeyButton('down')
          this.renderKeyButton('up')
          this.renderKeyButton('right')
          this.renderKeyButton('backspace')
          this.renderKeyButton('return')

          Button({ type: ButtonType.Normal, stateEffect: true }) {
            HermeshSymbol({
              name: 'keyboard.chevron.down',
              sizeVp: 17,
              color: this.palette.fixedLight,
              strokeWidth: 1.85,
            })
          }
          .padding(0)
          .width(40)
          .height(34)
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor('#1FFFFFFF')
          .border({ width: 0.5, color: '#29FFFFFF' })
          .borderRadius(10)
          .accessibilityText(L('Hide Keyboard'))
          .onClick(() => {
            this.showKeyboardBar = false;
            this.cancelKeyBarFocusTimer();
            this.endTyping();
            this.showPasteMenu = false;
            this.recomputeViewportLayout();
          })
        }
        .padding({ left: 10, right: 10, top: 4, bottom: Math.max(8, AppStore.instance.bottomInsetVp) })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')
    }
    .width('100%')
    .backgroundColor($r('app.color.screen_control_bg'))
    .backdropBlur(28)
    .border({ width: { top: 0.5 }, color: '#29FFFFFF' })
    .shadow({ radius: 20, color: '#55000000', offsetX: 0, offsetY: -6 })
  }

  @Builder
  renderKeyButton(keyId: string) {
    Row({ space: 4 }) {
      if (this.isIconKey(keyId)) {
        HermeshSymbol({
          name: this.keyIconName(keyId),
          sizeVp: 15,
          color: this.palette.fixedLight,
          strokeWidth: 1.9,
        })
      } else {
        Text(this.keyLabelText(keyId))
          .fontSize(13)
          .fontWeight(this.isKeyActive(keyId) ? FontWeight.Bold : FontWeight.Medium)
          .fontColor(this.isKeyActive(keyId) ? '#111113' : this.palette.fixedLight)
          .maxLines(1)
        if (keyId === 'paste_style') {
          HermeshSymbol({
            name: 'chevron.down',
            sizeVp: 11,
            color: this.isKeyActive(keyId) ? '#111113' : '#CCFFFFFF',
            strokeWidth: 2.0,
          })
        }
      }
    }
    .constraintSize({ minWidth: 40 })
    .height(34)
    .padding({ left: 11, right: 11 })
    .backgroundColor(this.isKeyActive(keyId) ? '#FFFFFF' : '#24FFFFFF')
    .border({ width: 0.5, color: this.isKeyActive(keyId) ? this.palette.fixedLight : '#29FFFFFF' })
    .borderRadius(10)
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      this.handleKeyButtonTap(keyId);
    })
  }
}

@Component
export struct PairingApprovalSheetView {
  @Prop pairingCode: string = '';
  @Prop @Watch('onWorldChanged') world: WorldSnapshotDto = createEmptyWorldSnapshot();
  @Prop palette: HermeshPalette = LIGHT_PALETTE;

  @State fetchedPairing: PairingDto | null = null;
  @State machineNameDraft: string = '';
  @State nameInitialized: boolean = false;
  @State scopeChoice: GrantScopeEditorDto = {
    allProjects: false,
    projectKeys: [],
    allAgents: true,
    agents: [],
    ttlDays: 30,
    availableTtlDays: [7, 30, 90],
    isComplete: false,
  };
  @State subPage: string = ''; // '' | 'projects' | 'agents'
  @State busy: boolean = false;
  @State errorText: string = '';
  @State approvedClientName: string = '';
  @State approvedClientId: string = '';
  @State joiningDigits: string = '';
  @State joiningMachineName: string = '';
  @State joiningMachineId: string = '';
  @State joiningLongWait: boolean = false;

  private keptAgentIds: Array<string> = [];
  private knownMachineIdsBeforeApproval: Array<string> = [];
  private knownGrantIdsBeforeApproval: Array<string> = [];
  private knownClientIdsBeforeApproval: Array<string> = [];
  private knownSessionIdsBeforeApproval: Array<string> = [];
  private autoOpenedFirstSession: boolean = false;
  private joiningLongTimer: number = -1;
  private guideCloseTimer: number = -1;
  private readonly backHandler: () => boolean = (): boolean => {
    if (this.subPage.length > 0) {
      this.subPage = '';
      return true;
    }
    return false;
  };

  aboutToAppear(): void {
    AppStore.instance.setSheetBackHandler(this.backHandler);
    void AppStore.instance.retainPrivacyScreen('pairing');
    const def = defaultGrantScope();
    const allProj = AppStore.instance.guideState === 'on' || this.listedProjectsCount() === 0;
    this.scopeChoice = cloneGrantScope(def, allProj, def.projectKeys, true, def.agents, 30);
    this.ensurePairingLoaded();
  }

  aboutToDisappear(): void {
    AppStore.instance.releasePrivacyScreen('pairing');
    if (this.guideCloseTimer >= 0) clearTimeout(this.guideCloseTimer);
    if (this.joiningLongTimer >= 0) {
      clearTimeout(this.joiningLongTimer);
      this.joiningLongTimer = -1;
    }
    if (AppStore.instance.sheetBackHandler === this.backHandler) {
      AppStore.instance.setSheetBackHandler(null);
    }
  }

  onWorldChanged(): void {
    this.ensurePairingLoaded();
    if (this.joiningMachineName.length > 0 && this.joiningMachineId.length === 0) {
      for (let i = 0; i < this.world.machines.length; i++) {
        const m = this.world.machines[i];
        if ((AppStore.instance.guideState !== 'on' && this.knownMachineIdsBeforeApproval.indexOf(m.machineId) < 0) || m.name === this.joiningMachineName) {
          this.joiningMachineId = m.machineId;
          break;
        }
      }
    }
    this.closeGuideWhenJoined();
    if (this.approvedClientName.length > 0) {
      if (this.approvedClientId.length === 0) {
        this.approvedClientId = this.findApprovedClientId(this.world);
      }
      this.checkAutoOpenFirstTaskSession();
    }
  }

  private closeGuideWhenJoined(): void {
    if (AppStore.instance.guideState !== 'on' || this.guideCloseTimer >= 0 || !this.hasJoinedMachine()) return;
    this.guideCloseTimer = setTimeout(() => {
      if (AppStore.instance.activeSheet?.id === this.pairingCode) AppStore.instance.closeSheet();
    }, 1300);
  }

  private findApprovedClientId(snap: WorldSnapshotDto): string {
    for (let i = 0; i < snap.clients.length; i++) {
      const c = snap.clients[i];
      if (!c.revoked && this.knownGrantIdsBeforeApproval.indexOf(c.grantId) < 0) {
        return c.clientId;
      }
    }
    for (let i = 0; i < snap.clients.length; i++) {
      const c = snap.clients[i];
      if (!c.revoked && this.knownClientIdsBeforeApproval.indexOf(c.clientId) < 0) {
        return c.clientId;
      }
    }
    for (let i = snap.clients.length - 1; i >= 0; i--) {
      const c = snap.clients[i];
      if (!c.revoked && c.label === this.approvedClientName) {
        return c.clientId;
      }
    }
    return '';
  }

  private checkAutoOpenFirstTaskSession(): void {
    if (this.approvedClientId.length === 0 || this.autoOpenedFirstSession) {
      return;
    }
    for (let i = 0; i < this.world.sessions.length; i++) {
      const s = this.world.sessions[i];
      if (
        s.createdBy === this.approvedClientId &&
        this.knownSessionIdsBeforeApproval.indexOf(s.sessionId) < 0
      ) {
        this.autoOpenedFirstSession = true;
        AppStore.instance.closeSheet();
        AppStore.instance.openSessionById(s.sessionId, s.machineId, false);
        return;
      }
    }
  }

  private resolvePairing(): PairingDto | null {
    for (let i = 0; i < this.world.pairings.length; i++) {
      if (this.world.pairings[i].code === this.pairingCode) {
        return this.world.pairings[i];
      }
    }
    return this.fetchedPairing;
  }

  private ensurePairingLoaded(): void {
    const hit = this.resolvePairing();
    if (hit !== null) {
      if (!this.nameInitialized) {
        this.machineNameDraft = hit.label;
        this.nameInitialized = true;
      }
      return;
    }
    const eng = AppStore.instance.getEngine();
    if (eng !== null && this.pairingCode.trim().length > 0) {
      eng
        .lookupPairingCode(this.pairingCode.trim())
        .then((p: PairingDto) => {
          this.fetchedPairing = p;
          if (!this.nameInitialized) {
            this.machineNameDraft = p.label;
            this.nameInitialized = true;
          }
        })
        .catch(() => {});
    }
  }

  private pairingHeadline(p: PairingDto): string {
    if (p.kind === 'device') {
      return p.label;
    }
    if (p.kind === 'machine') {
      return L('A machine calling itself “%@” wants to join', p.label);
    }
    return L('“%@” wants to connect to your computer', p.label);
  }

  private pairingSubtitle(p: PairingDto): string {
    const plat = p.platform.length > 0 ? this.platformDisplay(p.platform) : '';
    if (p.kind === 'device') {
      const host = p.hostname.length > 0 && p.hostname !== p.label ? p.hostname : '';
      const parts: Array<string> = [];
      if (plat.length > 0) {
        parts.push(plat);
      }
      if (host.length > 0) {
        parts.push(host);
      }
      parts.push(L('Wants to become a trusted device'));
      return parts.join(' · ');
    }
    const whoParts: Array<string> = [];
    if (p.hostname.length > 0) {
      whoParts.push(p.hostname);
    }
    if (plat.length > 0) {
      whoParts.push(plat);
    }
    if (whoParts.length > 0) {
      return L('It says it is: %@', whoParts.join(' · '));
    }
    return p.confirmed ? '' : L('Compare the code with what it shows.');
  }

  private custodianHost(raw: string): string {
    const host = extractUrlHost(raw);
    return host.length > 0 ? host : raw;
  }

  private platformDisplay(plat: string): string {
    const low = plat.toLowerCase();
    if (low.startsWith('darwin') || low === 'macos') return 'Mac';
    if (low.startsWith('linux')) return 'Linux';
    if (low.startsWith('windows')) return 'Windows';
    if (low === 'ios') return 'iPhone';
    if (low === 'android') return 'Android';
    return plat;
  }

  private codeGroups(p: PairingDto): Array<string> {
    const raw = p.verificationCode.length > 0 ? p.verificationCode : p.code;
    const parts = raw.split('-');
    const out: Array<string> = [];
    for (let i = 0; i < parts.length; i++) {
      if (parts[i].trim().length > 0) {
        out.push(parts[i].trim());
      }
    }
    return out.length > 0 ? out : [raw];
  }

  private projectsSummaryText(): string {
    if (this.scopeChoice.allProjects) {
      return L('All projects');
    }
    if (this.scopeChoice.projectKeys.length === 0) {
      return L('Choose…');
    }
    const names: Array<string> = [];
    for (let i = 0; i < this.scopeChoice.projectKeys.length; i++) {
      const k = this.scopeChoice.projectKeys[i];
      const slash = k.indexOf('/');
      names.push(slash >= 0 ? k.slice(slash + 1) : k);
    }
    return names.join(', ');
  }

  private orderedSelectedAgents(): Array<string> {
    const out: Array<string> = [];
    for (let i = 0; i < PAIRING_AGENT_IDS.length; i++) {
      const id = PAIRING_AGENT_IDS[i];
      if (this.isAgentChecked(id)) {
        out.push(id);
      }
    }
    for (let i = 0; i < this.scopeChoice.agents.length; i++) {
      const id = this.scopeChoice.agents[i];
      if (out.indexOf(id) < 0) {
        out.push(id);
      }
    }
    return out;
  }

  private agentsSummaryText(): string {
    if (this.scopeChoice.allAgents) {
      return L('All coding agents');
    }
    const chosen = this.orderedSelectedAgents();
    if (chosen.length === 0) {
      return L('Choose…');
    }
    return L('%lld chosen', chosen.length);
  }

  private openAgentsSubPage(): void {
    this.keptAgentIds = this.scopeChoice.agents.slice();
    this.subPage = 'agents';
    const eng = AppStore.instance.getEngine();
    if (eng !== null && !AppStore.instance.isDemo) {
      eng.checkMachineAgents().catch(() => {});
    }
  }

  private isProjectChecked(key: string): boolean {
    for (let i = 0; i < this.scopeChoice.projectKeys.length; i++) {
      if (this.scopeChoice.projectKeys[i] === key) {
        return true;
      }
    }
    return false;
  }

  private toggleProjectKey(key: string): void {
    const next: Array<string> = [];
    let found = false;
    for (let i = 0; i < this.scopeChoice.projectKeys.length; i++) {
      const cur = this.scopeChoice.projectKeys[i];
      if (cur === key) {
        found = true;
      } else {
        next.push(cur);
      }
    }
    if (!found) {
      next.push(key);
    }
    this.scopeChoice = cloneGrantScope(
      this.scopeChoice,
      this.scopeChoice.allProjects,
      next,
      this.scopeChoice.allAgents,
      this.scopeChoice.agents,
      this.scopeChoice.ttlDays
    );
  }

  private isAgentChecked(agentId: string): boolean {
    for (let i = 0; i < this.scopeChoice.agents.length; i++) {
      if (this.scopeChoice.agents[i] === agentId) {
        return true;
      }
    }
    return false;
  }

  private toggleAgentId(agentId: string): void {
    const next: Array<string> = [];
    let found = false;
    for (let i = 0; i < this.scopeChoice.agents.length; i++) {
      const cur = this.scopeChoice.agents[i];
      if (cur === agentId) {
        found = true;
      } else {
        next.push(cur);
      }
    }
    if (!found) {
      next.push(agentId);
    }
    this.scopeChoice = cloneGrantScope(
      this.scopeChoice,
      this.scopeChoice.allProjects,
      this.scopeChoice.projectKeys,
      this.scopeChoice.allAgents,
      next,
      this.scopeChoice.ttlDays
    );
  }

  private availableAgentIds(): Array<string> {
    const ready: Array<string> = [];
    const eng = AppStore.instance.getEngine();
    for (let i = 0; i < this.world.machines.length; i++) {
      const m = this.world.machines[i];
      const detail = eng !== null ? eng.getMachineDetail(m.machineId) : null;
      if (detail !== null) {
        for (let j = 0; j < detail.providers.length; j++) {
          const prov = detail.providers[j];
          if (prov.available && !prov.disabled && ready.indexOf(prov.name) < 0) {
            ready.push(prov.name);
          }
        }
      } else {
        for (let j = 0; j < m.agents.length; j++) {
          const ag = m.agents[j];
          if (ag.available && ready.indexOf(ag.name) < 0) {
            ready.push(ag.name);
          }
        }
      }
    }
    const out: Array<string> = [];
    for (let i = 0; i < PAIRING_AGENT_IDS.length; i++) {
      const id = PAIRING_AGENT_IDS[i];
      if (ready.indexOf(id) >= 0 || this.isAgentChecked(id) || this.keptAgentIds.indexOf(id) >= 0) {
        out.push(id);
      }
    }
    return out;
  }

  private listedProjectsCount(): number {
    let n = 0;
    for (let i = 0; i < this.world.projects.length; i++) {
      if (!this.world.projects[i].unlisted) n += 1;
    }
    return n;
  }

  private projectsForMachine(machineId: string): Array<ProjectDto> {
    const out: Array<ProjectDto> = [];
    for (let i = 0; i < this.world.projects.length; i++) {
      if (this.world.projects[i].machineId === machineId && !this.world.projects[i].unlisted) {
        out.push(this.world.projects[i]);
      }
    }
    return out;
  }

  private canApprove(p: PairingDto): boolean {
    if (this.busy) {
      return false;
    }
    if (p.kind === 'machine') {
      const clean = this.machineNameDraft.trim();
      return clean.length > 0 && !clean.includes('/');
    }
    if (p.kind === 'client') {
      return this.scopeChoice.isComplete;
    }
    return true;
  }

  private async approveNow(p: PairingDto): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (eng === null || !this.canApprove(p)) {
      return;
    }
    this.fetchedPairing = p;
    this.busy = true;
    this.errorText = '';

    const beforeMachineIds: Array<string> = [];
    for (let i = 0; i < this.world.machines.length; i++) {
      beforeMachineIds.push(this.world.machines[i].machineId);
    }
    const beforeGrantIds: Array<string> = [];
    const beforeClientIds: Array<string> = [];
    for (let i = 0; i < this.world.clients.length; i++) {
      beforeGrantIds.push(this.world.clients[i].grantId);
      beforeClientIds.push(this.world.clients[i].clientId);
    }
    const beforeSessionIds: Array<string> = [];
    for (let i = 0; i < this.world.sessions.length; i++) {
      beforeSessionIds.push(this.world.sessions[i].sessionId);
    }

    try {
      const label = p.kind === 'machine' ? this.machineNameDraft.trim() : p.label;
      const approval = await eng.approvePairingWithScope(p.code, p.kind, label, p.kind === 'client' ? this.scopeChoice : undefined, p);
      triggerHaptic('success');
      const snap = eng.snapshot();
      const guide = AppStore.instance.guideState === 'on';
      if (guide && p.kind === 'client') {
        AppStore.instance.closeSheet();
        return;
      }
      if (p.kind === 'machine' || guide) {
        const match = AppStore.instance.joinMatchOverlay;
        this.joiningDigits = approval.matchCode || match?.digits || '';
        if (match && (this.joiningDigits.length === 0 || match.digits === this.joiningDigits)) {
          AppStore.instance.dismissJoinMatchOverlay();
        }
      }
      if (p.kind === 'client') {
        this.knownGrantIdsBeforeApproval = beforeGrantIds;
        this.knownClientIdsBeforeApproval = beforeClientIds;
        this.knownSessionIdsBeforeApproval = beforeSessionIds;
        this.approvedClientName = p.label;
        this.approvedClientId = this.findApprovedClientId(snap);
        if (this.approvedClientId.length === 0) {
          this.approvedClientId = this.findApprovedClientId(this.world);
        }
        this.checkAutoOpenFirstTaskSession();
      } else if (p.kind === 'machine' || guide) {
        this.knownMachineIdsBeforeApproval = beforeMachineIds;
        this.joiningMachineName = label;
        let resolvedMachineId = approval.machineId;
        for (let i = 0; !resolvedMachineId && !guide && i < snap.machines.length; i++) {
          if (beforeMachineIds.indexOf(snap.machines[i].machineId) < 0) {
            resolvedMachineId = snap.machines[i].machineId;
            break;
          }
        }
        if (resolvedMachineId.length === 0) {
          for (let i = 0; i < snap.machines.length; i++) {
            if (snap.machines[i].name === label) {
              resolvedMachineId = snap.machines[i].machineId;
              break;
            }
          }
        }
        this.joiningMachineId = resolvedMachineId;
        this.closeGuideWhenJoined();
        this.joiningLongWait = false;
        if (this.joiningLongTimer >= 0) {
          clearTimeout(this.joiningLongTimer);
        }
        this.joiningLongTimer = setTimeout(() => {
          this.joiningLongTimer = -1;
          this.joiningLongWait = true;
        }, 120000);
      } else {
        AppStore.instance.closeSheet();
      }
    } catch (err) {
      this.errorText = err instanceof Error ? err.message : String(err);
    } finally {
      this.busy = false;
    }
  }

  private declineNow(p: PairingDto): void {
    AppStore.instance.dismissPairingCode(this.pairingCode);
    if (p.code.length > 0 && p.code !== this.pairingCode) {
      AppStore.instance.dismissPairingCode(p.code);
    }
    AppStore.instance.showToast(
      p.confirmed ? L('Put off.') : L('Put off. Don’t approve unless the codes match.')
    );
    AppStore.instance.closeSheet();
  }

  private resolveJoinedMachine(): MachineDto | null {
    if (this.joiningMachineName.length === 0) {
      return null;
    }
    if (this.joiningMachineId.length > 0) {
      for (let i = 0; i < this.world.machines.length; i++) {
        const m = this.world.machines[i];
        if (m.machineId === this.joiningMachineId && m.online) {
          return m;
        }
      }
      return null;
    }
    for (let i = 0; i < this.world.machines.length; i++) {
      const m = this.world.machines[i];
      if (
        m.online &&
        ((AppStore.instance.guideState !== 'on' && this.knownMachineIdsBeforeApproval.indexOf(m.machineId) < 0) || m.name === this.joiningMachineName)
      ) {
        return m;
      }
    }
    return null;
  }

  private firstTaskPromptText(): string {
    const defaultAgent = L('a coding agent');
    let agentName = defaultAgent;
    const eng = AppStore.instance.getEngine();
    for (let i = 0; i < this.world.machines.length; i++) {
      const m = this.world.machines[i];
      const detail = eng !== null ? eng.getMachineDetail(m.machineId) : null;
      if (detail !== null) {
        for (let j = 0; j < detail.providers.length; j++) {
          const prov = detail.providers[j];
          if (prov.available && prov.loggedIn && !prov.disabled) {
            agentName = prov.title;
            break;
          }
        }
      } else {
        for (let j = 0; j < m.agents.length; j++) {
          if (m.agents[j].available && m.agents[j].loggedIn) {
            agentName = m.agents[j].title;
            break;
          }
        }
      }
      if (agentName !== defaultAgent) {
        break;
      }
    }
    const firstListed = this.world.projects.find((p: ProjectDto) => !p.unlisted);
    if (firstListed !== undefined) {
      return L(
        'Use Hermesh to have %@ say hello to me in the %@ project.',
        agentName,
        firstListed.projectId
      );
    }
    return L('Use Hermesh to have %@ say hello to me.', agentName);
  }

  private hasResolvedPairing(): boolean {
    return this.resolvePairing() !== null;
  }

  private mustPairing(): PairingDto {
    const resolved: PairingDto | null = this.resolvePairing();
    return resolved !== null ? resolved : EMPTY_PAIRING_DTO;
  }

  private hasJoinedMachine(): boolean {
    return this.resolveJoinedMachine() !== null;
  }

  private joinedMachinePlatform(): string {
    const joined: MachineDto | null = this.resolveJoinedMachine();
    return joined !== null ? joined.platform : 'macos';
  }

  private deviceSymbolName(platform: string): string {
    const low: string = platform.trim().toLowerCase();
    if (low === 'ios' || low === 'android' || low === 'harmony' || low === 'openharmony') {
      return 'iphone';
    }
    if (low.startsWith('darwin') || low === 'macos') {
      return 'laptopcomputer';
    }
    return 'desktopcomputer';
  }

  private isAgentDomainVerified(p: PairingDto): boolean {
    if (p.confirmed) {
      return true;
    }
    const host: string = this.custodianHost(p.custodian);
    return p.custodian.startsWith('https://') && host.includes('.');
  }

  private projectFolderBadgeKind(proj: ProjectDto): string {
    if (proj.isRepo || proj.useWorktree) {
      return 'git';
    }
    return '';
  }

  private selectTtlDays(days: number): void {
    this.scopeChoice = cloneGrantScope(
      this.scopeChoice,
      this.scopeChoice.allProjects,
      this.scopeChoice.projectKeys,
      this.scopeChoice.allAgents,
      this.scopeChoice.agents,
      days
    );
  }

  private setAllProjectsEnabled(isOn: boolean): void {
    this.scopeChoice = cloneGrantScope(
      this.scopeChoice,
      isOn,
      this.scopeChoice.projectKeys,
      this.scopeChoice.allAgents,
      this.scopeChoice.agents,
      this.scopeChoice.ttlDays
    );
  }

  private setAllAgentsEnabled(isOn: boolean): void {
    this.scopeChoice = cloneGrantScope(
      this.scopeChoice,
      this.scopeChoice.allProjects,
      this.scopeChoice.projectKeys,
      isOn,
      this.scopeChoice.agents,
      this.scopeChoice.ttlDays
    );
  }

  private openJoinedMachineNow(): void {
    const joined: MachineDto | null = this.resolveJoinedMachine();
    if (joined === null) {
      return;
    }
    const targetId: string = joined.machineId;
    AppStore.instance.closeSheet();
    AppStore.instance.pushRoute(createRouteEntry('Machine', targetId, targetId));
  }

  private removeUnjoinedMachineNow(): void {
    const eng = AppStore.instance.getEngine();
    if (eng !== null && this.joiningMachineId.length > 0) {
      eng.removeEnvironmentOrDevice(this.joiningMachineId, false).catch(() => {});
    }
    AppStore.instance.closeSheet();
  }

  private runDemoFirstTaskNow(): void {
    const eng = AppStore.instance.getEngine();
    const sid: string = eng !== null ? eng.runDemoTask() : '';
    AppStore.instance.closeSheet();
    if (sid.length > 0) {
      AppStore.instance.openSessionById(sid, 'demo-mac', false);
    }
  }

  private copyFirstTaskPromptNow(): void {
    copyTextToClipboard(this.firstTaskPromptText());
    AppStore.instance.showToast(L('Copied'));
  }

  build() {
    Column() {
      if (this.approvedClientName.length > 0) {
        this.renderConnectedFirstTask()
      } else if (this.joiningMachineName.length > 0) {
        this.renderMachineJoining()
      } else if (this.subPage === 'projects') {
        this.renderProjectsSubPage()
      } else if (this.subPage === 'agents') {
        this.renderAgentsSubPage()
      } else {
        this.renderMainCard()
      }
    }
    .width('100%')
  }

  @Builder
  renderTopChromeWithClose() {
    Column({ space: 0 }) {
      Row() {
        Blank()
        Button({ type: ButtonType.Normal, stateEffect: true }) {
          HermeshSymbol({
            name: 'xmark',
            sizeVp: 14,
            color: this.palette.inkSecondary,
            strokeWidth: 2.0,
          })
        }
        .padding(0)
        .width(30)
        .height(30)
        .borderRadius(15)
        .buttonStyle(ButtonStyleMode.NORMAL)
        .backgroundColor(this.palette.surfaceElevated)
        .border({ width: 0.5, color: this.palette.borderSubtle })
        .accessibilityText(L('Close'))
        .onClick(() => {
          AppStore.instance.closeSheet();
        })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 2, bottom: 4 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  renderPairingIdentityHero() {
    if (this.mustPairing().kind === 'machine') {
      EnvironmentBadgeView({
        platform: this.mustPairing().platform,
        machineName: this.machineNameDraft.length > 0 ? this.machineNameDraft : this.mustPairing().label,
        online: true,
        sizeVp: 60,
        tiled: true,
        showDot: false,
        isDark: this.palette.isDark,
      })
    } else if (this.mustPairing().kind === 'device') {
      Stack({ alignContent: Alignment.Center }) {
        HermeshSymbol({
          name: this.deviceSymbolName(this.mustPairing().platform),
          sizeVp: 30,
          color: this.palette.brandAccent,
          strokeWidth: 1.7,
        })
      }
      .width(60)
      .height(60)
      .borderRadius(18)
      .backgroundColor(this.palette.surface)
      .border({ width: 0.5, color: this.palette.border })
      .shadow({ radius: 10, color: this.palette.shadowCard, offsetX: 0, offsetY: 3 })
    } else {
      Stack({ alignContent: Alignment.BottomEnd }) {
        AgentLogoView({
          agentId: this.mustPairing().label,
          sizeVp: 58,
          isDark: this.palette.isDark,
          elevatedShadow: true,
        })

        if (this.isAgentDomainVerified(this.mustPairing())) {
          Stack({ alignContent: Alignment.Center }) {
            TrustedShieldGlyphView({
              sizeVp: 19,
              color: this.palette.success,
              checkColor: '#FFFFFF',
            })
          }
          .width(23)
          .height(23)
          .borderRadius(11.5)
          .backgroundColor(this.palette.bg)
          .offset({ x: 5, y: 5 })
        }
      }
    }
  }

  @Builder
  renderMainCard() {
    Column() {
      this.renderTopChromeWithClose()

      if (!this.hasResolvedPairing()) {
        Column({ space: 12 }) {
          Stack({ alignContent: Alignment.Center }) {
            HermeshSymbol({
              name: 'checkmark.circle',
              sizeVp: 26,
              color: this.palette.inkSecondary,
              strokeWidth: 1.75,
            })
          }
          .width(54)
          .height(54)
          .borderRadius(27)
          .backgroundColor(this.palette.surfaceElevated)

          Text(L('This request is gone'))
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.ink)

          Text(L('It may have been approved elsewhere, or it expired.'))
            .fontSize(13.5)
            .lineHeight(19)
            .fontColor(this.palette.inkSecondary)
            .textAlign(TextAlign.Center)

          Button(L('Cancel'))
            .width('100%')
            .height(46)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .margin({ top: 10 })
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surface)
            .fontColor(this.palette.ink)
            .border({ width: 0.5, color: this.palette.border })
            .borderRadius(23)
            .onClick(() => {
              AppStore.instance.closeSheet();
            })
        }
        .width('100%')
        .padding({ left: 24, right: 24, top: 20, bottom: 28 })
        .alignItems(HorizontalAlign.Center)
      } else {
        Scroll() {
          Column({ space: 16 }) {
            // Identity icon badge & headline
            this.renderPairingIdentityHero()

            Text(this.pairingHeadline(this.mustPairing()))
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.ink)
              .textAlign(TextAlign.Center)

            if (this.pairingSubtitle(this.mustPairing()).length > 0) {
              Row({ space: 5 }) {
                if (this.mustPairing().kind === 'client' && this.isAgentDomainVerified(this.mustPairing())) {
                  TrustedShieldGlyphView({
                    sizeVp: 14,
                    color: this.palette.success,
                    checkColor: '#FFFFFF',
                  })
                }
                Text(this.pairingSubtitle(this.mustPairing()))
                  .fontSize(13.5)
                  .fontColor(this.palette.inkSecondary)
                  .textAlign(TextAlign.Center)
              }
              .justifyContent(FlexAlign.Center)
            }

            // Verification code tiles or already-confirmed machine badge
            if (!this.mustPairing().confirmed) {
              Column({ space: 8 }) {
                Text(kitL('Verification'))
                  .fontSize(11.5)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.inkTertiary)

                Row({ space: 8 }) {
                  ForEach(
                    this.codeGroups(this.mustPairing()),
                    (grp: string) => {
                      Row() {
                        Text(grp)
                          .fontFamily('monospace')
                          .fontSize(21)
                          .fontWeight(FontWeight.Bold)
                          .letterSpacing(1.5)
                          .fontColor(this.palette.ink)
                      }
                      .padding({ left: 16, right: 16, top: 11, bottom: 11 })
                      .backgroundColor(this.palette.surface)
                      .border({ width: 0.5, color: this.palette.border })
                      .borderRadius(14)
                    },
                    (_grp: string, idx: number) => `pcode-${idx}`
                  )
                }

                Text(
                  this.mustPairing().kind === 'device'
                    ? L('The same as on “%@”?', this.mustPairing().label)
                    : L('Does it match what the other side shows?')
                )
                  .fontSize(12.5)
                  .fontColor(this.palette.inkSecondary)
                  .textAlign(TextAlign.Center)
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
            } else if (this.mustPairing().kind === 'machine') {
              Row({ space: 10 }) {
                TrustedShieldGlyphView({
                  sizeVp: 20,
                  color: this.palette.success,
                  checkColor: '#FFFFFF',
                })
                Column({ space: 2 }) {
                  Text(L('The pairing code matches this machine’s key'))
                    .fontSize(13.5)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.palette.ink)
                  Text(this.mustPairing().code)
                    .fontFamily('monospace')
                    .fontSize(12)
                    .fontColor(this.palette.inkSecondary)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
              }
              .width('100%')
              .padding(14)
              .backgroundColor(this.palette.surface)
              .border({ width: 0.5, color: this.palette.separator })
              .borderRadius(16)
            }

            // Kind-specific editors
            if (this.mustPairing().kind === 'machine') {
              Column({ space: 6 }) {
                Text(L('Name this machine'))
                  .fontSize(12.5)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.inkSecondary)
                TextInput({ text: this.machineNameDraft, placeholder: L('Machine name') })
                  .width('100%')
                  .height(44)
                  .fontSize(14.5)
                  .fontColor(this.palette.ink)
                  .backgroundColor(this.palette.surface)
                  .border({ width: 0.5, color: this.palette.border })
                  .borderRadius(14)
                  .onChange((v: string) => {
                    this.machineNameDraft = v;
                  })
                Text(
                  L(
                    'Agents find projects as “machine/project”. Once approved, add projects to it on its page and choose which grants may use them.'
                  )
                )
                  .fontSize(12)
                  .lineHeight(17)
                  .fontColor(this.palette.inkTertiary)
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            } else if (this.mustPairing().kind === 'device') {
              Text(
                L(
                  'Once approved, it approves machines, personal agents and new devices, as this iPhone does. Approve only if it is in your hands.'
                )
              )
                .fontSize(12.5)
                .lineHeight(18)
                .fontColor(this.palette.inkSecondary)
                .textAlign(TextAlign.Center)
            } else {
              // Personal agent GrantScopeEditorDto editor
              Column({ space: 0 }) {
                Row({ space: 10 }) {
                  FolderBadgeIconView({
                    sizeVp: 20,
                    color: this.palette.brandAccent,
                    badge: '',
                    cutoutHex: this.palette.surface,
                  })
                  Text(L('Projects'))
                    .fontSize(14.5)
                    .fontColor(this.palette.ink)
                  Blank()
                  Text(this.projectsSummaryText())
                    .fontSize(13.5)
                    .fontColor(
                      this.scopeChoice.allProjects || this.scopeChoice.projectKeys.length > 0
                        ? this.palette.inkSecondary
                        : this.palette.brandAccent
                    )
                    .maxLines(1)
                    .constraintSize({ maxWidth: 170 })
                  HermeshSymbol({
                    name: 'chevron.right',
                    sizeVp: 13,
                    color: this.palette.inkTertiary,
                    strokeWidth: 2.0,
                  })
                }
                .width('100%')
                .padding({ left: 14, right: 14, top: 13, bottom: 13 })
                .onClick(() => {
                  this.subPage = 'projects';
                })

                Divider()
                  .strokeWidth(0.5)
                  .color(this.palette.separator)

                Row({ space: 8 }) {
                  HermeshSymbol({
                    name: 'sparkles',
                    sizeVp: 18,
                    color: this.palette.brandAccent,
                    strokeWidth: 1.8,
                  })
                  Text(L('Coding agents'))
                    .fontSize(14.5)
                    .fontColor(this.palette.ink)
                  Blank()
                  if (!this.scopeChoice.allAgents && this.scopeChoice.agents.length > 0) {
                    Row({ space: 4 }) {
                      ForEach(
                        this.orderedSelectedAgents().slice(0, 4),
                        (agId: string) => {
                          AgentLogoView({
                            agentId: agId,
                            sizeVp: 18,
                            isDark: this.palette.isDark,
                          })
                        },
                        (agId: string) => `sel-ag-${agId}`
                      )
                    }
                  }
                  Text(this.agentsSummaryText())
                    .fontSize(13.5)
                    .fontColor(
                      this.scopeChoice.allAgents || this.scopeChoice.agents.length > 0
                        ? this.palette.inkSecondary
                        : this.palette.brandAccent
                    )
                    .maxLines(1)
                  HermeshSymbol({
                    name: 'chevron.right',
                    sizeVp: 13,
                    color: this.palette.inkTertiary,
                    strokeWidth: 2.0,
                  })
                }
                .width('100%')
                .padding({ left: 14, right: 14, top: 13, bottom: 13 })
                .onClick(() => {
                  this.openAgentsSubPage();
                })

                Divider()
                  .strokeWidth(0.5)
                  .color(this.palette.separator)

                Column({ space: 8 }) {
                  Row({ space: 8 }) {
                    HermeshSymbol({
                      name: 'clock',
                      sizeVp: 16,
                      color: this.palette.inkSecondary,
                      strokeWidth: 1.8,
                    })
                    Text(L('Valid for'))
                      .fontSize(13.5)
                      .fontColor(this.palette.ink)
                  }
                  Row({ space: 6 }) {
                    ForEach(
                      TTL_CHOICES,
                      (days: number) => {
                        Button(L('%lld days', days))
                          .layoutWeight(1)
                          .height(34)
                          .fontSize(12.5)
                          .fontWeight(FontWeight.Medium)
                          .buttonStyle(ButtonStyleMode.NORMAL)
                          .backgroundColor(
                            this.scopeChoice.ttlDays === days
                              ? this.palette.brandAccent
                              : this.palette.surfaceElevated
                          )
                          .fontColor(this.scopeChoice.ttlDays === days ? this.palette.fixedLight : this.palette.ink)
                          .borderRadius(10)
                          .onClick(() => {
                            this.selectTtlDays(days);
                          })
                      },
                      (days: number) => `ttl-${days}`
                    )
                  }
                  .width('100%')
                }
                .width('100%')
                .padding(14)
                .alignItems(HorizontalAlign.Start)
              }
              .width('100%')
              .backgroundColor(this.palette.surface)
              .border({ width: 0.5, color: this.palette.separator })
              .borderRadius(16)

              if (!this.scopeChoice.isComplete) {
                Text(L('Choose at least one project, or All Projects, and one coding agent.'))
                  .fontSize(12)
                  .fontColor(this.palette.warning)
                  .textAlign(TextAlign.Center)
              }

              Column({ space: 6 }) {
                Text(L('In these projects it can do anything you can.'))
                  .fontSize(12)
                  .fontColor(this.palette.inkSecondary)
                  .textAlign(TextAlign.Center)

                if (this.mustPairing().custodian.length > 0) {
                  Row({ space: 8 }) {
                    HermeshSymbol({
                      name: 'exclamationmark.triangle',
                      sizeVp: 15,
                      color: this.palette.warning,
                      strokeWidth: 1.9,
                    })
                    Text(
                      L(
                        '%@ keeps its key, can act for it, and sees the sessions it reaches.',
                        this.custodianHost(this.mustPairing().custodian)
                      )
                    )
                      .fontSize(12)
                      .lineHeight(17)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.palette.warning)
                      .layoutWeight(1)
                  }
                  .width('100%')
                  .padding({ left: 12, right: 12, top: 9, bottom: 9 })
                  .backgroundColor(this.palette.warningSoft)
                  .borderRadius(12)
                }
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
            }

            if (this.errorText.length > 0) {
              Text(this.errorText)
                .fontSize(12.5)
                .fontColor(this.palette.danger)
                .textAlign(TextAlign.Center)
            }

            // Primary Approve brandAccent capsule & Secondary Deny action
            Button({ type: ButtonType.Capsule }) {
              Row({ space: 8 }) {
                HermeshSymbol({
                  name: 'faceid',
                  sizeVp: 18,
                  color: this.canApprove(this.mustPairing()) ? this.palette.fixedLight : this.palette.inkTertiary,
                  strokeWidth: 1.9,
                })
                Text(L('Approve'))
                  .fontSize(15.5)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.canApprove(this.mustPairing()) ? this.palette.fixedLight : this.palette.inkTertiary)
              }
            }
            .width('100%')
            .height(48)
            .enabled(this.canApprove(this.mustPairing()))
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(
              this.canApprove(this.mustPairing()) ? this.palette.brandAccent : this.palette.surfaceElevated
            )
            .borderRadius(24)
            .onClick(() => {
              this.approveNow(this.mustPairing());
            })

            Text(L('Deny'))
              .fontSize(14.5)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.danger)
              .padding({ left: 16, right: 16, top: 6, bottom: 6 })
              .onClick(() => {
                this.declineNow(this.mustPairing());
              })
          }
          .width('100%')
          .padding({ left: 22, right: 22, top: 2, bottom: 20 })
          .alignItems(HorizontalAlign.Center)
        }
        .align(Alignment.Top)
        .constraintSize({ maxHeight: 560 })
      }
    }
    .width('100%')
  }

  @Builder
  renderProjectsSubPage() {
    Column({ space: 12 }) {
      Row() {
        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Row({ space: 4 }) {
            HermeshSymbol({
              name: 'chevron.left',
              sizeVp: 16,
              color: this.palette.brandAccent,
              strokeWidth: 2.1,
            })
            Text(L('Back'))
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.brandAccent)
          }
        }
        .borderRadius(0)
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .backgroundColor(Color.Transparent)
        .padding({ right: 12, top: 6, bottom: 6 })
        .onClick(() => {
          this.subPage = '';
        })

        Text(L('Projects'))
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.ink)
          .layoutWeight(1)

        Text(L('Done'))
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette.brandAccent)
          .padding({ left: 8, top: 6, bottom: 6 })
          .onClick(() => {
            this.subPage = '';
          })
      }
      .width('100%')
      .padding({ left: 18, right: 18, top: 2, bottom: 4 })

      Scroll() {
        Column({ space: 14 }) {
          Row({ space: 10 }) {
            FolderBadgeIconView({
              sizeVp: 22,
              color: this.palette.brandAccent,
              badge: '',
              cutoutHex: this.palette.surface,
            })
            Text(L('All projects (including ones added later)'))
              .fontSize(14.5)
              .fontColor(this.palette.ink)
              .layoutWeight(1)
            Toggle({ type: ToggleType.Switch, isOn: this.scopeChoice.allProjects })
              .selectedColor(this.palette.brandAccent)
              .onChange((isOn: boolean) => {
                this.setAllProjectsEnabled(isOn);
              })
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.palette.surface)
          .border({ width: 0.5, color: this.palette.separator })
          .borderRadius(16)

          if (!this.scopeChoice.allProjects) {
            if (this.listedProjectsCount() === 0) {
              Text(L('No projects yet. Add one on a machine’s page.'))
                .fontSize(13.5)
                .fontColor(this.palette.inkSecondary)
                .padding(8)
            } else {
              ForEach(
                this.world.machines,
                (m: MachineDto) => {
                  if (this.projectsForMachine(m.machineId).length > 0) {
                    Column({ space: 7 }) {
                      Row({ space: 7 }) {
                        EnvironmentBadgeView({
                          platform: m.platform,
                          machineName: m.name,
                          online: m.online,
                          sizeVp: 20,
                          tiled: false,
                          showDot: true,
                          isDark: this.palette.isDark,
                        })
                        Text(m.name)
                          .fontSize(12.5)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(this.palette.inkSecondary)
                      }
                      .padding({ left: 4 })

                      Column() {
                        ForEach(
                          this.projectsForMachine(m.machineId),
                          (proj: ProjectDto, pIdx: number) => {
                            Column({ space: 0 }) {
                              if (pIdx > 0) {
                                Divider()
                                  .strokeWidth(0.5)
                                  .color(this.palette.separator)
                              }

                              Button({ type: ButtonType.Normal, stateEffect: true }) {
                                Row({ space: 12 }) {
                                  FolderBadgeIconView({
                                    sizeVp: 24,
                                    color: this.palette.brandAccent,
                                    badge: this.projectFolderBadgeKind(proj),
                                    cutoutHex: this.palette.surface,
                                  })

                                  Column({ space: 2 }) {
                                    Text(proj.projectId)
                                      .fontSize(14.5)
                                      .fontWeight(FontWeight.Medium)
                                      .fontColor(this.palette.ink)
                                    if (proj.path.length > 0) {
                                      Text(proj.path)
                                        .fontFamily('monospace')
                                        .fontSize(11.5)
                                        .fontColor(this.palette.inkSecondary)
                                        .maxLines(1)
                                    }
                                  }
                                  .alignItems(HorizontalAlign.Start)
                                  .layoutWeight(1)

                                  if (this.isProjectChecked(`${proj.machineId}/${proj.projectId}`)) {
                                    HermeshSymbol({
                                      name: 'checkmark',
                                      sizeVp: 16,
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
                              .padding({ left: 14, right: 14, top: 11, bottom: 11 })
                              .accessibilitySelected(this.isProjectChecked(`${proj.machineId}/${proj.projectId}`))
                              .onClick(() => {
                                this.toggleProjectKey(`${proj.machineId}/${proj.projectId}`);
                              })
                            }
                            .width('100%')
                          },
                          (proj: ProjectDto) => `pp-${proj.machineId}-${proj.projectId}`
                        )
                      }
                      .width('100%')
                      .backgroundColor(this.palette.surface)
                      .border({ width: 0.5, color: this.palette.separator })
                      .borderRadius(16)
                    }
                    .width('100%')
                    .alignItems(HorizontalAlign.Start)
                  }
                },
                (m: MachineDto) => `pm-${m.machineId}`
              )
            }
          }
        }
        .width('100%')
        .padding({ left: 18, right: 18, bottom: 20 })
        .alignItems(HorizontalAlign.Start)
      }
      .align(Alignment.Top)
      .constraintSize({ maxHeight: 480 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  renderAgentsSubPage() {
    Column({ space: 12 }) {
      Row() {
        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Row({ space: 4 }) {
            HermeshSymbol({
              name: 'chevron.left',
              sizeVp: 16,
              color: this.palette.brandAccent,
              strokeWidth: 2.1,
            })
            Text(L('Back'))
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.brandAccent)
          }
        }
        .borderRadius(0)
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .backgroundColor(Color.Transparent)
        .padding({ right: 12, top: 6, bottom: 6 })
        .onClick(() => {
          this.subPage = '';
        })

        Text(L('Coding Agents'))
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.ink)
          .layoutWeight(1)

        Text(L('Done'))
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette.brandAccent)
          .padding({ left: 8, top: 6, bottom: 6 })
          .onClick(() => {
            this.subPage = '';
          })
      }
      .width('100%')
      .padding({ left: 18, right: 18, top: 2, bottom: 4 })

      Scroll() {
        Column({ space: 12 }) {
          Row({ space: 10 }) {
            HermeshSymbol({
              name: 'sparkles',
              sizeVp: 19,
              color: this.palette.brandAccent,
              strokeWidth: 1.85,
            })
            Text(L('All coding agents (including ones installed later)'))
              .fontSize(14.5)
              .fontColor(this.palette.ink)
              .layoutWeight(1)
            Toggle({ type: ToggleType.Switch, isOn: this.scopeChoice.allAgents })
              .selectedColor(this.palette.brandAccent)
              .onChange((isOn: boolean) => {
                this.setAllAgentsEnabled(isOn);
              })
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.palette.surface)
          .border({ width: 0.5, color: this.palette.separator })
          .borderRadius(16)

          if (!this.scopeChoice.allAgents) {
            if (this.availableAgentIds().length === 0) {
              Text(L('No coding agent found on your machines.'))
                .fontSize(13.5)
                .fontColor(this.palette.inkSecondary)
                .width('100%')
                .padding(14)
                .backgroundColor(this.palette.surface)
                .border({ width: 0.5, color: this.palette.separator })
                .borderRadius(16)
            } else {
              Column() {
                ForEach(
                  this.availableAgentIds(),
                  (agId: string, aIdx: number) => {
                    Column({ space: 0 }) {
                      if (aIdx > 0) {
                        Divider()
                          .strokeWidth(0.5)
                          .color(this.palette.separator)
                      }

                      Button({ type: ButtonType.Normal, stateEffect: true }) {
                        Row({ space: 12 }) {
                          AgentLogoView({
                            agentId: agId,
                            sizeVp: 26,
                            isDark: this.palette.isDark,
                          })
                          Text(codingAgentTitle(agId))
                            .fontSize(14.5)
                            .fontColor(this.palette.ink)
                            .layoutWeight(1)
                          if (this.isAgentChecked(agId)) {
                            HermeshSymbol({
                              name: 'checkmark',
                              sizeVp: 16,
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
                      .padding({ left: 14, right: 14, top: 11, bottom: 11 })
                      .accessibilitySelected(this.isAgentChecked(agId))
                      .onClick(() => {
                        this.toggleAgentId(agId);
                      })
                    }
                    .width('100%')
                  },
                  (agId: string) => `pa-${agId}`
                )
              }
              .width('100%')
              .backgroundColor(this.palette.surface)
              .border({ width: 0.5, color: this.palette.separator })
              .borderRadius(16)
            }
          }
        }
        .width('100%')
        .padding({ left: 18, right: 18, bottom: 20 })
      }
      .align(Alignment.Top)
      .constraintSize({ maxHeight: 480 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  renderMachineJoining() {
    Column({ space: 0 }) {
      this.renderTopChromeWithClose()

      Column({ space: 14 }) {
        if (this.hasJoinedMachine()) {
          Stack({ alignContent: Alignment.BottomEnd }) {
            EnvironmentBadgeView({
              platform: this.joinedMachinePlatform(),
              machineName: this.joiningMachineName,
              online: true,
              sizeVp: 60,
              tiled: true,
              showDot: false,
              isDark: this.palette.isDark,
            })

            Stack({ alignContent: Alignment.Center }) {
              TrustedShieldGlyphView({
                sizeVp: 19,
                color: this.palette.success,
                checkColor: '#FFFFFF',
              })
            }
            .width(23)
            .height(23)
            .borderRadius(11.5)
            .backgroundColor(this.palette.bg)
            .offset({ x: 5, y: 5 })
          }

          Text(L('“%@” joined', this.joiningMachineName))
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.ink)
            .textAlign(TextAlign.Center)

          if (AppStore.instance.guideState !== 'on') {
            Text(L('Add projects to it on its page.'))
              .fontSize(13.5)
              .fontColor(this.palette.inkSecondary)
              .textAlign(TextAlign.Center)

            Button(L('Open %@', this.joiningMachineName))
              .width('100%')
              .height(48)
              .fontSize(15.5)
              .fontWeight(FontWeight.Medium)
              .margin({ top: 10 })
              .buttonStyle(ButtonStyleMode.EMPHASIZED)
              .backgroundColor(this.palette.brandAccent)
              .fontColor($r('app.color.fixed_light_content'))
              .borderRadius(24)
              .onClick(() => {
                this.openJoinedMachineNow();
              })
          }
        } else {
          MovingMarkView({
            sizeVp: 56,
            motion: 'wait',
            isDark: this.palette.isDark,
          })
            .margin({ top: 8 })

          Row({ space: 8 }) {
            MovingMarkView({
              sizeVp: 16,
              motion: 'wait',
              isDark: this.palette.isDark,
            })
            Text(L('Waiting for “%@” to connect…', this.joiningMachineName))
              .fontSize(13.5)
              .fontColor(this.palette.inkSecondary)
          }
          .margin({ top: 8 })

          if (this.joiningDigits.length === 2) {
            Text(this.joiningDigits).fontSize(54).letterSpacing(14).fontWeight(FontWeight.Bold)
              .fontColor(this.palette.ink)
            Text(L('Type these digits on “%@”', this.joiningMachineName)).fontColor(this.palette.inkSecondary)
          }
          if (this.joiningLongWait && AppStore.instance.guideState !== 'on') {
            Text(L('It didn’t join? Remove it'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.danger)
              .padding({ left: 12, right: 12, top: 10, bottom: 10 })
              .onClick(() => {
                this.removeUnjoinedMachineNow();
              })
          }
        }
      }
      .width('100%')
      .padding({ left: 22, right: 22, top: 4, bottom: 26 })
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
  }

  @Builder
  renderConnectedFirstTask() {
    Column({ space: 0 }) {
      this.renderTopChromeWithClose()

      Column({ space: 14 }) {
        Stack({ alignContent: Alignment.BottomEnd }) {
          AgentLogoView({
            agentId: this.approvedClientName,
            sizeVp: 58,
            isDark: this.palette.isDark,
            elevatedShadow: true,
          })

          Stack({ alignContent: Alignment.Center }) {
            HermeshSymbol({
              name: 'checkmark',
              sizeVp: 12,
              color: this.palette.fixedLight,
              strokeWidth: 2.4,
            })
          }
          .width(23)
          .height(23)
          .borderRadius(11.5)
          .backgroundColor(this.palette.success)
          .border({ width: 2, color: this.palette.bg })
          .offset({ x: 5, y: 5 })
        }

        Text(L('“%@” is connected', this.approvedClientName))
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.ink)
          .textAlign(TextAlign.Center)

        Text(AppStore.instance.isDemo ? L('Start a simulated task to try it:') : L('Send it this to try it:'))
          .fontSize(13.5)
          .fontColor(this.palette.inkSecondary)

        Text(this.firstTaskPromptText())
          .fontSize(13.5)
          .lineHeight(20)
          .fontColor(this.palette.ink)
          .copyOption(CopyOptions.LocalDevice)
          .width('100%')
          .padding(14)
          .backgroundColor(this.palette.surface)
          .border({ width: 0.5, color: this.palette.separator })
          .borderRadius(16)

        Row({ space: 8 }) {
          MovingMarkView({
            sizeVp: 16,
            motion: 'wait',
            isDark: this.palette.isDark,
          })
          Text(L('As soon as it starts working, its session opens here.'))
            .fontSize(12)
            .fontColor(this.palette.inkSecondary)
            .textAlign(TextAlign.Center)
        }

        if (AppStore.instance.isDemo) {
          Button({ type: ButtonType.Capsule }) {
            Row({ space: 8 }) {
              HermeshSymbol({
                name: 'play.fill',
                sizeVp: 14,
                color: this.palette.fixedLight,
                strokeWidth: 1.9,
              })
              Text(L('Run Demo Task'))
                .fontSize(15.5)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.fixed_light_content'))
            }
          }
          .width('100%')
          .height(48)
          .buttonStyle(ButtonStyleMode.EMPHASIZED)
          .backgroundColor(this.palette.brandAccent)
          .borderRadius(24)
          .onClick(() => {
            this.runDemoFirstTaskNow();
          })
        } else {
          Row({ space: 10 }) {
            Button({ type: ButtonType.Capsule }) {
              Row({ space: 6 }) {
                HermeshSymbol({
                  name: 'doc.on.doc',
                  sizeVp: 16,
                  color: this.palette.fixedLight,
                  strokeWidth: 1.85,
                })
                Text(L('Copy'))
                  .fontSize(15.5)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.fixed_light_content'))
              }
            }
            .layoutWeight(1)
            .height(48)
            .buttonStyle(ButtonStyleMode.EMPHASIZED)
            .backgroundColor(this.palette.brandAccent)
            .borderRadius(24)
            .onClick(() => {
              this.copyFirstTaskPromptNow();
            })

            Button({ type: ButtonType.Capsule }) {
              Row({ space: 6 }) {
                HermeshSymbol({
                  name: 'square.and.arrow.up',
                  sizeVp: 16,
                  color: this.palette.brandAccent,
                  strokeWidth: 1.85,
                })
                Text(L('Send…'))
                  .fontSize(15.5)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.brandAccent)
              }
            }
            .layoutWeight(1)
            .height(48)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surface)
            .border({ width: 0.5, color: this.palette.border })
            .borderRadius(24)
            .onClick(() => {
              AppStore.instance.shareText(this.firstTaskPromptText());
            })
          }
          .width('100%')

          Button(L('Done'))
            .width('100%')
            .height(44)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surface)
            .fontColor(this.palette.ink)
            .border({ width: 0.5, color: this.palette.border })
            .borderRadius(22)
            .onClick(() => {
              AppStore.instance.closeSheet();
            })
        }
      }
      .width('100%')
      .padding({ left: 22, right: 22, top: 4, bottom: 22 })
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
  }
}

@Component
export struct SigningModalOverlay {
  @Prop batch: SigningBatchDto = {
    requestIds: [],
    reason: '',
    callerProgram: '',
    callerPath: '',
    firstSetup: false,
    reissue: false,
    cards: [],
    refusalError: '',
  };
  @Prop busy: boolean = false;
  @Prop errorText: string = '';
  @Prop palette: HermeshPalette = LIGHT_PALETTE;

  private splitSigningCodeGroups(code: string): Array<string> {
    const parts = code.split('-');
    const out: Array<string> = [];
    for (let i = 0; i < parts.length; i++) {
      const trimmed = parts[i].trim();
      if (trimmed.length > 0) {
        out.push(trimmed);
      }
    }
    return out.length > 0 ? out : [code];
  }

  private findIdSeparatorIndex(line: string): number {
    const asciiIdx: number = line.indexOf(': ');
    const fullWidthIdx: number = line.indexOf('：');
    if (asciiIdx > 0 && (fullWidthIdx < 0 || asciiIdx < fullWidthIdx)) {
      return asciiIdx;
    }
    if (fullWidthIdx > 0) {
      return fullWidthIdx;
    }
    return -1;
  }

  private hasIdLabelPair(line: string): boolean {
    return this.findIdSeparatorIndex(line) > 0;
  }

  private idLabelPart(line: string): string {
    const idx: number = this.findIdSeparatorIndex(line);
    if (idx <= 0) {
      return '';
    }
    return line.slice(0, idx + 1);
  }

  private idValuePart(line: string): string {
    const idx: number = this.findIdSeparatorIndex(line);
    if (idx <= 0) {
      return line;
    }
    return line.slice(idx + 1).trim();
  }

  private isIdValueAscii(line: string): boolean {
    return isAsciiTechnicalText(this.idValuePart(line));
  }

  private isWholeIdLineAscii(line: string): boolean {
    return isAsciiTechnicalText(line);
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.scrim'))
        .onClick(() => {
          if (!this.busy) {
            AppStore.instance.cancelCurrentSigningBatch();
          }
        })

      Column({ space: 14 }) {
        // HUKS / Biometric Hardware Approval Hero Badge & Headline
        Column({ space: 10 }) {
          Stack({ alignContent: Alignment.BottomEnd }) {
            Stack({ alignContent: Alignment.Center }) {
              HermeshSymbol({
                name: 'faceid',
                sizeVp: 26,
                color: this.palette.brandAccent,
                strokeWidth: 1.85,
              })
            }
            .width(52)
            .height(52)
            .borderRadius(16)
            .backgroundColor(this.palette.brandAccentSoft)
            .border({ width: 0.5, color: this.palette.borderSubtle })

            Stack({ alignContent: Alignment.Center }) {
              TrustedShieldGlyphView({
                sizeVp: 18,
                color: this.palette.success,
                checkColor: '#FFFFFF',
              })
            }
            .width(22)
            .height(22)
            .borderRadius(11)
            .backgroundColor(this.palette.bg)
            .offset({ x: 4, y: 4 })
          }

          Text(L('Needs Your Confirmation'))
            .fontSize(19)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.ink)
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)

        if (this.batch.refusalError.length > 0) {
          Column({ space: 8 }) {
            Row({ space: 8 }) {
              HermeshSymbol({
                name: 'exclamationmark.triangle',
                sizeVp: 16,
                color: this.palette.danger,
                strokeWidth: 1.95,
              })
              Text(kitL('Request Refused'))
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette.danger)
            }
            Text(this.batch.refusalError)
              .fontSize(13.5)
              .lineHeight(20)
              .fontColor(this.palette.ink)
          }
          .width('100%')
          .padding(16)
          .backgroundColor(this.palette.dangerSoft)
          .border({ width: 0.5, color: this.palette.separator })
          .borderRadius(18)
          .alignItems(HorizontalAlign.Start)

          Button(L('Dismiss'))
            .width('100%')
            .height(48)
            .fontSize(15.5)
            .fontWeight(FontWeight.Medium)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surface)
            .fontColor(this.palette.ink)
            .border({ width: 0.5, color: this.palette.border })
            .borderRadius(24)
            .onClick(() => {
              AppStore.instance.cancelCurrentSigningBatch();
            })
        } else {
          Scroll() {
            Column({ space: 12 }) {
              if (this.batch.firstSetup) {
                Row({ space: 12 }) {
                  HermeshMarkView({
                    sizeVp: 24,
                    isDark: this.palette.isDark,
                  })
                  Text(
                    kitL(
                      'Creates your owner key in this iPhone’s Secure Enclave. Without it, no one can use the services on your computers, and only you can approve, with Face ID.'
                    )
                  )
                    .fontSize(13.5)
                    .lineHeight(19)
                    .fontColor(this.palette.ink)
                    .layoutWeight(1)
                }
                .width('100%')
                .padding(16)
                .backgroundColor(this.palette.surface)
                .border({ width: 0.5, color: this.palette.separator })
                .borderRadius(18)
                .alignItems(VerticalAlign.Top)
              }

              if (this.batch.cards.length === 0) {
                Column({ space: 6 }) {
                  Text(kitL('Create your owner key'))
                    .fontSize(16.5)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.palette.ink)
                }
                .width('100%')
                .padding(16)
                .backgroundColor(this.palette.surface)
                .border({ width: 0.5, color: this.palette.separator })
                .borderRadius(18)
                .alignItems(HorizontalAlign.Start)
              }

              ForEach(
                this.batch.cards,
                (card: SigningCard, cIdx: number) => {
                  Column({ space: 10 }) {
                    Text(card.title)
                      .fontSize(16.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.palette.ink)

                    if (card.who.length > 0) {
                      Text(card.who)
                        .fontSize(13)
                        .fontColor(this.palette.inkSecondary)
                    }

                    if (card.code !== null && card.code.length > 0) {
                      Column({ space: 6 }) {
                        Row({ space: 8 }) {
                          ForEach(
                            this.splitSigningCodeGroups(card.code!),
                            (grp: string, gIdx: number) => {
                              Row() {
                                Text(grp)
                                  .fontFamily('monospace')
                                  .fontSize(20)
                                  .fontWeight(FontWeight.Bold)
                                  .letterSpacing(1.5)
                                  .fontColor(this.palette.ink)
                              }
                              .layoutWeight(1)
                              .padding({ left: 10, right: 10, top: 10, bottom: 10 })
                              .backgroundColor(this.palette.surfaceElevated)
                              .border({ width: 0.5, color: this.palette.borderSubtle })
                              .borderRadius(12)
                              .justifyContent(FlexAlign.Center)
                            },
                            (_grp: string, gIdx: number) => `scg-${cIdx}-${gIdx}`
                          )
                        }
                        .width('100%')
                        .justifyContent(FlexAlign.Center)

                        Text(L('Must match what the other side shows'))
                          .fontSize(12)
                          .fontColor(this.palette.inkSecondary)
                          .textAlign(TextAlign.Center)
                      }
                      .width('100%')
                      .alignItems(HorizontalAlign.Center)
                    }

                    ForEach(
                      card.rows,
                      (r: SigningCardRow, rIdx: number) => {
                        Row() {
                          Text(r.label)
                            .fontSize(13)
                            .fontColor(this.palette.inkSecondary)
                            .width(112)
                          Text(r.value)
                            .fontSize(13)
                            .fontWeight(FontWeight.Medium)
                            .fontColor(this.palette.ink)
                            .layoutWeight(1)
                        }
                        .width('100%')
                      },
                      (_r: SigningCardRow, rIdx: number) => `sr-${cIdx}-${rIdx}`
                    )

                    ForEach(
                      card.lines,
                      (ln: string, lIdx: number) => {
                        Text(ln)
                          .fontSize(13)
                          .lineHeight(18.5)
                          .fontColor(this.palette.ink)
                      },
                      (_ln: string, lIdx: number) => `sl-${cIdx}-${lIdx}`
                    )

                    if (card.why.length > 0) {
                      Text(card.why)
                        .fontSize(13)
                        .lineHeight(19)
                        .fontColor(this.palette.inkSecondary)
                    }

                    if (card.warning !== null && card.warning.length > 0) {
                      Row({ space: 8 }) {
                        HermeshSymbol({
                          name: 'exclamationmark.triangle',
                          sizeVp: 15,
                          color: this.palette.warning,
                          strokeWidth: 1.9,
                        })
                        Text(card.warning!)
                          .fontSize(12.5)
                          .lineHeight(18)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(this.palette.warning)
                          .layoutWeight(1)
                      }
                      .padding(11)
                      .width('100%')
                      .backgroundColor(this.palette.warningSoft)
                      .borderRadius(12)
                    }

                    if (card.ids.length > 0) {
                      Column({ space: 4 }) {
                        ForEach(
                          card.ids,
                          (idLine: string, idIdx: number) => {
                            if (this.hasIdLabelPair(idLine)) {
                              Row({ space: 4 }) {
                                Text(this.idLabelPart(idLine))
                                  .fontSize(11.5)
                                  .fontColor(this.palette.inkTertiary)
                                if (this.isIdValueAscii(idLine)) {
                                  Text(this.idValuePart(idLine))
                                    .fontFamily('monospace')
                                    .fontSize(11.5)
                                    .fontColor(this.palette.inkSecondary)
                                    .copyOption(CopyOptions.LocalDevice)
                                    .layoutWeight(1)
                                } else {
                                  Text(this.idValuePart(idLine))
                                    .fontSize(11.5)
                                    .fontColor(this.palette.inkSecondary)
                                    .copyOption(CopyOptions.LocalDevice)
                                    .layoutWeight(1)
                                }
                              }
                              .width('100%')
                            } else if (this.isWholeIdLineAscii(idLine)) {
                              Text(idLine)
                                .fontFamily('monospace')
                                .fontSize(11.5)
                                .fontColor(this.palette.inkTertiary)
                                .copyOption(CopyOptions.LocalDevice)
                            } else {
                              Text(idLine)
                                .fontSize(11.5)
                                .fontColor(this.palette.inkTertiary)
                                .copyOption(CopyOptions.LocalDevice)
                            }
                          },
                          (_idLine: string, idIdx: number) => `sid-${cIdx}-${idIdx}`
                        )
                      }
                      .width('100%')
                      .padding({ top: 2 })
                      .alignItems(HorizontalAlign.Start)
                    }
                  }
                  .width('100%')
                  .padding(16)
                  .backgroundColor(this.palette.surface)
                  .border({ width: 0.5, color: this.palette.separator })
                  .borderRadius(18)
                  .alignItems(HorizontalAlign.Start)
                },
                (_card: SigningCard, cIdx: number) => `sc-${cIdx}`
              )
            }
            .width('100%')
          }
          .align(Alignment.Top)
          .constraintSize({ maxHeight: 420 })
          .width('100%')

          if (this.errorText.length > 0) {
            Text(this.errorText)
              .fontSize(12.5)
              .fontColor(this.palette.danger)
              .textAlign(TextAlign.Center)
              .width('100%')
          }

          Row({ space: 10 }) {
            Button(L('Deny'))
              .layoutWeight(1)
              .height(48)
              .fontSize(15.5)
              .fontWeight(FontWeight.Medium)
              .enabled(!this.busy)
              .buttonStyle(ButtonStyleMode.NORMAL)
              .backgroundColor(this.palette.surface)
              .fontColor(this.palette.ink)
              .border({ width: 0.5, color: this.palette.border })
              .borderRadius(24)
              .onClick(() => {
                AppStore.instance.cancelCurrentSigningBatch();
              })

            Button({ type: ButtonType.Capsule }) {
              Row({ space: 8 }) {
                HermeshSymbol({
                  name: 'faceid',
                  sizeVp: 18,
                  color: this.palette.fixedLight,
                  strokeWidth: 1.9,
                })
                Text(this.busy ? kitL('Signing…') : L('Approve'))
                  .fontSize(15.5)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.fixed_light_content'))
              }
            }
            .layoutWeight(1.4)
            .height(48)
            .enabled(!this.busy)
            .opacity(this.busy ? 0.68 : 1.0)
            .buttonStyle(ButtonStyleMode.EMPHASIZED)
            .backgroundColor(this.palette.brandAccent)
            .borderRadius(24)
            .onClick(() => {
              AppStore.instance.approveCurrentSigningBatch();
            })
          }
          .width('100%')
        }
      }
      .width('100%')
      .constraintSize({ maxWidth: 640 })
      .padding({ left: 20, right: 20, top: 18, bottom: Math.max(20, AppStore.instance.bottomInsetVp + 12) })
      .backgroundColor(this.palette.bg)
      .border({ width: { top: 0.5, left: 0.5, right: 0.5 }, color: this.palette.border })
      .borderRadius({ topLeft: 32, topRight: 32 })
      .shadow({ radius: 32, color: '#38000000', offsetX: 0, offsetY: -6 })
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .height('100%')
  }
}

@Component
export struct JoinMatchOverlay {
  @Prop info: JoinMatchResult = { label: '', digits: '00', machine: false };
  @Prop palette: HermeshPalette = LIGHT_PALETTE;

  aboutToAppear(): void {
    void AppStore.instance.retainPrivacyScreen('joinMatch');
  }

  aboutToDisappear(): void {
    AppStore.instance.releasePrivacyScreen('joinMatch');
  }

  private firstDigit(): string {
    return this.info.digits.length > 0 ? this.info.digits.slice(0, 1) : '0';
  }

  private secondDigit(): string {
    return this.info.digits.length > 1 ? this.info.digits.slice(1, 2) : '0';
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.scrim'))
        .onClick(() => {
          AppStore.instance.dismissJoinMatchOverlay();
        })

      Column({ space: 0 }) {
        // Top-right 30x30 circular neutral dismiss button
        Row() {
          Blank()
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            HermeshSymbol({
              name: 'xmark',
              sizeVp: 14,
              color: this.palette.inkSecondary,
              strokeWidth: 2.0,
            })
          }
          .padding(0)
          .width(30)
          .height(30)
          .borderRadius(15)
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(this.palette.surfaceElevated)
          .border({ width: 0.5, color: this.palette.borderSubtle })
          .accessibilityText(L('Close'))
          .onClick(() => {
            AppStore.instance.dismissJoinMatchOverlay();
          })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14 })

        Column({ space: 20 }) {
          // Header icon: EnvironmentBadgeView for machines, laptopcomputer.and.iphone for trusted devices
          if (this.info.machine) {
            EnvironmentBadgeView({
              platform: 'macos',
              machineName: this.info.label,
              online: true,
              sizeVp: 58,
              tiled: true,
              showDot: false,
              isDark: this.palette.isDark,
            })
          } else {
            Stack({ alignContent: Alignment.Center }) {
              HermeshSymbol({
                name: 'laptopcomputer.and.iphone',
                sizeVp: 28,
                color: this.palette.brandAccent,
                strokeWidth: 1.75,
              })
            }
            .width(58)
            .height(58)
            .borderRadius(18)
            .backgroundColor(this.palette.surface)
            .border({ width: 0.5, color: this.palette.border })
            .shadow({ radius: 10, color: this.palette.shadowCard, offsetX: 0, offsetY: 3 })
          }

          Text(
            this.info.label.length > 0
              ? L('Type these digits on “%@”', this.info.label)
              : L('Type these digits on the new device')
          )
            .fontSize(21)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.ink)
            .textAlign(TextAlign.Center)

          // iOS geometric display DigitTiles: 80x96vp, borderRadius(22), surface fill + 1vp border + soft shadow, 54fp Bold tnum
          Row({ space: 14 }) {
            Row() {
              Text(this.firstDigit())
                .fontSize(54)
                .fontWeight(FontWeight.Bold)
                .fontFeature('"tnum" 1')
                .fontColor(this.palette.ink)
            }
            .width(80)
            .height(96)
            .backgroundColor(this.palette.surface)
            .border({ width: 1, color: this.palette.border })
            .borderRadius(22)
            .shadow({ radius: 14, color: this.palette.shadowCard, offsetX: 0, offsetY: 4 })
            .justifyContent(FlexAlign.Center)

            Row() {
              Text(this.secondDigit())
                .fontSize(54)
                .fontWeight(FontWeight.Bold)
                .fontFeature('"tnum" 1')
                .fontColor(this.palette.ink)
            }
            .width(80)
            .height(96)
            .backgroundColor(this.palette.surface)
            .border({ width: 1, color: this.palette.border })
            .borderRadius(22)
            .shadow({ radius: 14, color: this.palette.shadowCard, offsetX: 0, offsetY: 4 })
            .justifyContent(FlexAlign.Center)
          }

          Text(L('They prove the approval came from your own device.'))
            .fontSize(13.5)
            .lineHeight(19)
            .fontColor(this.palette.inkSecondary)
            .textAlign(TextAlign.Center)

          Row({ space: 10 }) {
            Button(L('Close'))
              .layoutWeight(1)
              .height(48)
              .fontSize(15.5)
              .fontWeight(FontWeight.Medium)
              .buttonStyle(ButtonStyleMode.NORMAL)
              .backgroundColor(this.palette.surface)
              .fontColor(this.palette.ink)
              .border({ width: 0.5, color: this.palette.border })
              .borderRadius(24)
              .onClick(() => {
                AppStore.instance.dismissJoinMatchOverlay();
              })

            Button(L('Done'))
              .layoutWeight(1.4)
              .height(48)
              .fontSize(15.5)
              .fontWeight(FontWeight.Medium)
              .buttonStyle(ButtonStyleMode.EMPHASIZED)
              .backgroundColor(this.palette.brandAccent)
              .fontColor($r('app.color.fixed_light_content'))
              .borderRadius(24)
              .onClick(() => {
                AppStore.instance.dismissJoinMatchOverlay();
              })
          }
          .width('100%')
          .margin({ top: 4 })
        }
        .width('100%')
        .padding({ left: 26, right: 26, top: 6, bottom: Math.max(24, AppStore.instance.bottomInsetVp + 14) })
        .alignItems(HorizontalAlign.Center)
      }
      .width('100%')
      .constraintSize({ maxWidth: 520 })
      .backgroundColor(this.palette.bg)
      .border({ width: { top: 0.5, left: 0.5, right: 0.5 }, color: this.palette.border })
      .borderRadius({ topLeft: 32, topRight: 32 })
      .shadow({ radius: 32, color: '#38000000', offsetX: 0, offsetY: -6 })
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .height('100%')
  }
}
