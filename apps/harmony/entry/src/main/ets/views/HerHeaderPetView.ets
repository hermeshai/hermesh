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

const HER_GREET_DURATION_SEC: number = 1.26;

interface ToeBeanSpec {
  tx: number;
  ty: number;
  rotDeg: number;
  rx: number;
  ry: number;
}

const WAVE_PAW_TOE_BEANS: Array<ToeBeanSpec> = [
  { tx: -3.3, ty: -2.0, rotDeg: -18.0, rx: 1.3, ry: 1.6 },
  { tx: 0.0, ty: -3.2, rotDeg: 0.0, rx: 1.35, ry: 1.7 },
  { tx: 3.3, ty: -2.0, rotDeg: 18.0, rx: 1.3, ry: 1.6 },
];


// --- Animated Vector Lavender Cat Avatar (`HerHeaderPetView`) ---

@Component
export struct HerHeaderPetView {
  @Prop sizeVp: number = 72;
  @Prop @Watch('onAvatarPropsChanged') busy: boolean = false;
  @Prop @Watch('onAvatarPropsChanged') asleep: boolean = false;
  @Prop @Watch('onAvatarPropsChanged') greet: boolean = false;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private animTimer: number = -1;
  private currentIntervalMs: number = -1;
  private startMs: number = 0;
  private greetStartMs: number = 0;
  private greetedOnce: boolean = false;
  private wasGreet: boolean = false;
  private canvasReady: boolean = false;

  aboutToAppear(): void {
    const now = Date.now();
    this.startMs = now;
    this.wasGreet = this.greet;
    if (this.greet && !this.asleep) {
      this.greetedOnce = true;
      this.greetStartMs = now;
    }
    this.syncTimerRate(now);
  }

  aboutToDisappear(): void {
    if (this.animTimer >= 0) {
      clearInterval(this.animTimer);
      this.animTimer = -1;
      this.currentIntervalMs = -1;
    }
  }

  onAvatarPropsChanged(): void {
    const now = Date.now();
    if (!this.greet) {
      this.greetedOnce = false;
      this.greetStartMs = 0;
    } else if (this.asleep) {
      this.greetStartMs = 0;
    } else if (!this.wasGreet || !this.greetedOnce) {
      this.greetedOnce = true;
      this.greetStartMs = now;
    }
    this.wasGreet = this.greet;
    this.syncTimerRate(now);
    if (this.canvasReady) {
      this.drawCatFrame();
    }
  }

  private desiredIntervalMs(nowMs: number): number {
    if (this.asleep) {
      return 110;
    }
    if (this.greetStartMs > 0 && (nowMs - this.greetStartMs) / 1000 < HER_GREET_DURATION_SEC) {
      return 33;
    }
    if (this.busy) {
      return 33;
    }
    const elapsedSec = Math.max(0, (nowMs - this.startMs) / 1000);
    const blinkPhase = (elapsedSec / 4.8) % 1.0;
    if (blinkPhase >= 0.38 && blinkPhase <= 0.54) {
      return 33;
    }
    return 66;
  }

  private syncTimerRate(nowMs: number): void {
    const nextMs = this.desiredIntervalMs(nowMs);
    if (this.animTimer >= 0 && this.currentIntervalMs === nextMs) {
      return;
    }
    if (this.animTimer >= 0) {
      clearInterval(this.animTimer);
    }
    this.currentIntervalMs = nextMs;
    this.animTimer = setInterval(() => {
      if (this.canvasReady) {
        this.drawCatFrame();
      }
    }, nextMs);
  }

  private drawOval(x: number, y: number, w: number, h: number): void {
    this.ctx.beginPath();
    this.ctx.ellipse(x + w / 2, y + h / 2, Math.max(0.5, w / 2), Math.max(0.5, h / 2), 0, 0, Math.PI * 2);
    this.ctx.fill();
  }

  private drawSoftRadialEllipse(
    cx: number,
    cy: number,
    rx: number,
    ry: number,
    rotDeg: number,
    innerRgba: string,
    midRgba: string,
    outerRgba: string
  ): void {
    const safeRx = Math.max(0.5, rx);
    const safeRy = Math.max(0.5, ry);
    this.ctx.save();
    this.ctx.translate(cx, cy);
    if (Math.abs(rotDeg) > 0.01) {
      this.ctx.rotate((rotDeg * Math.PI) / 180);
    }
    this.ctx.scale(1.0, safeRy / safeRx);
    const grad = this.ctx.createRadialGradient(0, 0, 0.2, 0, 0, safeRx);
    grad.addColorStop(0.0, innerRgba);
    grad.addColorStop(0.55, midRgba);
    grad.addColorStop(1.0, outerRgba);
    this.ctx.fillStyle = grad;
    this.ctx.beginPath();
    this.ctx.arc(0, 0, safeRx, 0, Math.PI * 2);
    this.ctx.fill();
    this.ctx.restore();
  }

  private drawEar(rightSide: boolean, angleDeg: number): void {
    this.ctx.save();
    const effectiveAngleDeg: number = rightSide ? -angleDeg : angleDeg;
    if (rightSide) {
      this.ctx.translate(120, 0);
      this.ctx.scale(-1, 1);
    }
    if (Math.abs(effectiveAngleDeg) > 0.01) {
      this.ctx.translate(40, 45);
      this.ctx.rotate((effectiveAngleDeg * Math.PI) / 180);
      this.ctx.translate(-40, -45);
    }
    this.ctx.fillStyle = '#CBD3FB';
    this.ctx.strokeStyle = '#CBD3FB';
    this.ctx.lineWidth = 7.5;
    this.ctx.lineJoin = 'round';
    this.ctx.beginPath();
    this.ctx.moveTo(30, 53);
    this.ctx.lineTo(26, 25);
    this.ctx.lineTo(50, 37);
    this.ctx.closePath();
    this.ctx.fill();
    this.ctx.stroke();

    this.ctx.fillStyle = 'rgba(255, 163, 190, 0.55)';
    this.ctx.strokeStyle = 'rgba(255, 163, 190, 0.55)';
    this.ctx.lineWidth = 2.6;
    this.ctx.beginPath();
    this.ctx.moveTo(33, 45);
    this.ctx.lineTo(31.5, 33);
    this.ctx.lineTo(42.5, 38.5);
    this.ctx.closePath();
    this.ctx.fill();
    this.ctx.stroke();
    this.ctx.restore();
  }

  private drawOpenEye(): void {
    this.ctx.fillStyle = '#3C2F3A';
    this.drawOval(-4.1, -4.7, 8.2, 9.4);
    this.ctx.fillStyle = '#FFFFFF';
    this.drawOval(0.05, -2.85, 2.5, 2.5);
  }

  private drawCatFrame(): void {
    const nowMs = Date.now();
    const side = this.sizeVp > 0 ? this.sizeVp : 72;
    const elapsedSec = Math.max(0, (nowMs - this.startMs) / 1000);
    let wave: number = -1;
    if (this.greet && !this.asleep && this.greetStartMs > 0) {
      const greetElapsedSec = (nowMs - this.greetStartMs) / 1000;
      if (greetElapsedSec >= 0 && greetElapsedSec < HER_GREET_DURATION_SEC) {
        wave = greetElapsedSec / HER_GREET_DURATION_SEC;
      } else if (greetElapsedSec >= HER_GREET_DURATION_SEC) {
        this.greetStartMs = 0;
      }
    }
    this.syncTimerRate(nowMs);

    this.ctx.clearRect(0, 0, side, side);
    this.ctx.save();
    const k = side / 104;
    this.ctx.scale(k, k);
    this.ctx.translate(-8, -16);

    // Soft feathered ground shadow
    this.drawSoftRadialEllipse(
      60.0,
      111.0,
      35.5,
      4.2,
      0,
      'rgba(75, 70, 96, 0.14)',
      'rgba(75, 70, 96, 0.08)',
      'rgba(75, 70, 96, 0.0)'
    );

    // Breathing / greeting body transform with squash-and-stretch (`sx`, `sy`)
    if (wave >= 0) {
      const dyStops: Array<KeyframeStop> = [
        { t: 0.0, v: 0.0 },
        { t: 0.1, v: 0.0 },
        { t: 0.24, v: -3.7 },
        { t: 0.44, v: -2.5 },
        { t: 0.62, v: -3.2 },
        { t: 0.82, v: 0.0 },
        { t: 1.0, v: 0.0 },
      ];
      const rotStops: Array<KeyframeStop> = [
        { t: 0.0, v: 0.0 },
        { t: 0.1, v: 0.0 },
        { t: 0.24, v: -4.2 },
        { t: 0.44, v: -2.8 },
        { t: 0.62, v: -4.0 },
        { t: 0.82, v: 0.8 },
        { t: 1.0, v: 0.0 },
      ];
      const sxStops: Array<KeyframeStop> = [
        { t: 0.0, v: 1.0 },
        { t: 0.1, v: 1.03 },
        { t: 0.24, v: 0.985 },
        { t: 0.62, v: 1.0 },
        { t: 0.82, v: 1.02 },
        { t: 1.0, v: 1.0 },
      ];
      const syStops: Array<KeyframeStop> = [
        { t: 0.0, v: 1.0 },
        { t: 0.1, v: 0.96 },
        { t: 0.24, v: 1.02 },
        { t: 0.62, v: 1.0 },
        { t: 0.82, v: 0.98 },
        { t: 1.0, v: 1.0 },
      ];
      const dy = sampleCatCurve(wave, dyStops);
      const rot = sampleCatCurve(wave, rotStops);
      const sx = sampleCatCurve(wave, sxStops);
      const sy = sampleCatCurve(wave, syStops);
      this.ctx.translate(60, 110 + dy);
      this.ctx.rotate((rot * Math.PI) / 180);
      this.ctx.scale(sx, sy);
      this.ctx.translate(-60, -110);
    } else {
      const period = this.busy ? 0.8 : this.asleep ? 5.0 : 3.4;
      const breath = (1 - Math.cos((2 * Math.PI * elapsedSec) / period)) / 2;
      const sx = 1 + (this.busy ? 0.03 : 0.02) * breath;
      const sy = 1 - (this.busy ? 0.04 : 0.025) * breath;
      this.ctx.translate(60, 110);
      this.ctx.scale(sx, sy);
      this.ctx.translate(-60, -110);
    }

    // Ears
    let earL = 0;
    let earR = 0;
    if (wave >= 0) {
      const earLStops: Array<KeyframeStop> = [
        { t: 0.0, v: 0.0 },
        { t: 0.22, v: -5.0 },
        { t: 0.58, v: -3.0 },
        { t: 0.8, v: 0.0 },
        { t: 1.0, v: 0.0 },
      ];
      const earRStops: Array<KeyframeStop> = [
        { t: 0.0, v: 0.0 },
        { t: 0.2, v: 7.0 },
        { t: 0.38, v: -3.0 },
        { t: 0.56, v: 6.0 },
        { t: 0.76, v: 0.0 },
        { t: 1.0, v: 0.0 },
      ];
      earL = sampleCatCurve(wave, earLStops);
      earR = sampleCatCurve(wave, earRStops);
    }
    this.drawEar(false, earL);
    this.drawEar(true, earR);

    // Coat radial gradient
    const coatGrad = this.ctx.createRadialGradient(44, 50, 4, 44, 50, 72);
    coatGrad.addColorStop(0.0, '#F1F3FF');
    coatGrad.addColorStop(0.55, '#D7DDFF');
    coatGrad.addColorStop(1.0, '#B3BCF2');
    this.ctx.fillStyle = coatGrad;

    // Paws
    this.drawOval(8.5, 78.5, 15, 15);
    let tuck = 0;
    if (wave >= 0) {
      const tuckStops: Array<KeyframeStop> = [
        { t: 0.0, v: 0.0 },
        { t: 0.12, v: -8.8 },
        { t: 0.84, v: -8.8 },
        { t: 1.0, v: 0.0 },
      ];
      tuck = sampleCatCurve(wave, tuckStops);
    }
    this.drawOval(96.5 + tuck, 78.5, 15, 15);

    // Cat body
    this.ctx.beginPath();
    this.ctx.moveTo(60, 30);
    this.ctx.bezierCurveTo(84, 30, 100, 48, 103, 72);
    this.ctx.bezierCurveTo(106, 96, 92, 110, 60, 110);
    this.ctx.bezierCurveTo(28, 110, 14, 96, 17, 72);
    this.ctx.bezierCurveTo(20, 48, 36, 30, 60, 30);
    this.ctx.closePath();
    this.ctx.fill();

    // Soft radial forehead sheen (feathered to 0 alpha without harsh edges)
    this.drawSoftRadialEllipse(
      37.0,
      47.0,
      8.0,
      4.3,
      -30.0,
      'rgba(255, 255, 255, 0.54)',
      'rgba(255, 255, 255, 0.26)',
      'rgba(255, 255, 255, 0.0)'
    );

    // Face patch
    this.ctx.fillStyle = '#FAFBFF';
    this.ctx.beginPath();
    this.ctx.moveTo(46, 47);
    this.ctx.lineTo(74, 47);
    this.ctx.bezierCurveTo(86, 47, 92, 55, 92, 65.5);
    this.ctx.bezierCurveTo(92, 80, 82, 88, 60, 88);
    this.ctx.bezierCurveTo(38, 88, 28, 80, 28, 65.5);
    this.ctx.bezierCurveTo(28, 55, 34, 47, 46, 47);
    this.ctx.closePath();
    this.ctx.fill();

    // Soft radial blush cheeks (feathered smoothly without hard oval edges)
    let blushAlpha: number = 0.6;
    if (wave >= 0) {
      const blushStops: Array<KeyframeStop> = [
        { t: 0.0, v: 0.6 },
        { t: 0.22, v: 0.85 },
        { t: 0.74, v: 0.85 },
        { t: 1.0, v: 0.6 },
      ];
      blushAlpha = sampleCatCurve(wave, blushStops);
    }
    const blushInner = `rgba(255, 163, 190, ${blushAlpha.toFixed(3)})`;
    const blushMid = `rgba(255, 163, 190, ${(blushAlpha * 0.52).toFixed(3)})`;
    const blushOuter = 'rgba(255, 163, 190, 0.0)';
    this.drawSoftRadialEllipse(37.0, 73.0, 8.6, 6.1, 0, blushInner, blushMid, blushOuter);
    this.drawSoftRadialEllipse(83.0, 73.0, 8.6, 6.1, 0, blushInner, blushMid, blushOuter);

    // Mouth
    this.ctx.strokeStyle = '#3C2F3A';
    this.ctx.lineWidth = 2.1;
    this.ctx.lineCap = 'round';
    this.ctx.lineJoin = 'round';
    this.ctx.beginPath();
    this.ctx.moveTo(55.2, 71.2);
    this.ctx.quadraticCurveTo(57.6, 74.5, 60, 71.2);
    this.ctx.quadraticCurveTo(62.4, 74.5, 64.8, 71.2);
    this.ctx.stroke();

    // Eyes
    const eyeXs: Array<number> = [48.5, 71.5];
    if (wave >= 0) {
      const smiling = wave >= 0.1 && wave < 0.84;
      const arcScaleStops: Array<KeyframeStop> = [
        { t: 0.1, v: 0.35 },
        { t: 0.19, v: 1.0 },
        { t: 0.75, v: 1.0 },
        { t: 0.83, v: 0.35 },
      ];
      const preSmileStops: Array<KeyframeStop> = [
        { t: 0.0, v: 1.0 },
        { t: 0.09, v: 0.12 },
      ];
      const postSmileStops: Array<KeyframeStop> = [
        { t: 0.84, v: 0.12 },
        { t: 0.94, v: 1.0 },
        { t: 1.0, v: 1.0 },
      ];
      const arcScale = sampleCatCurve(wave, arcScaleStops);
      const openScale = wave < 0.1 ? sampleCatCurve(wave, preSmileStops) : sampleCatCurve(wave, postSmileStops);
      for (let i = 0; i < eyeXs.length; i++) {
        const ex = eyeXs[i];
        this.ctx.save();
        this.ctx.translate(ex, 64);
        if (smiling) {
          this.ctx.scale(1, arcScale);
          this.ctx.strokeStyle = '#3C2F3A';
          this.ctx.lineWidth = 2.35;
          this.ctx.lineCap = 'round';
          this.ctx.beginPath();
          this.ctx.moveTo(-4.4, 1.2);
          this.ctx.quadraticCurveTo(0, -4.6, 4.4, 1.2);
          this.ctx.stroke();
        } else {
          this.ctx.scale(1, openScale);
          this.drawOpenEye();
        }
        this.ctx.restore();
      }
    } else {
      const blinkPhase = (elapsedSec / 4.8) % 1.0;
      const blinkDist = Math.abs(blinkPhase - 0.47);
      const eyeOpen = blinkDist < 0.02 ? 0.1 + (0.9 * blinkDist) / 0.02 : 1.0;
      const lookX = this.busy && !this.asleep ? -2.5 * Math.cos((2 * Math.PI * elapsedSec) / 2.4) : 0;
      const lookY = this.busy && !this.asleep ? -2.5 : 0;
      for (let i = 0; i < eyeXs.length; i++) {
        const ex = eyeXs[i];
        if (this.asleep) {
          this.ctx.strokeStyle = '#3C2F3A';
          this.ctx.lineWidth = 2.1;
          this.ctx.lineCap = 'round';
          this.ctx.beginPath();
          this.ctx.moveTo(ex - 4.4, 63.4);
          this.ctx.quadraticCurveTo(ex, 68.2, ex + 4.4, 63.4);
          this.ctx.stroke();
        } else {
          this.ctx.save();
          this.ctx.translate(ex + lookX, 64 + lookY);
          this.ctx.scale(1, eyeOpen);
          this.drawOpenEye();
          this.ctx.restore();
        }
      }
    }

    // Raised waving right paw during greeting: smooth alpha, dx/dy/sc, pawCoat gradient, palm pad + 3 rotated toe beans
    if (wave >= 0) {
      const alphaStops: Array<KeyframeStop> = [
        { t: 0.0, v: 0.0 },
        { t: 0.09, v: 1.0 },
        { t: 0.85, v: 1.0 },
        { t: 0.93, v: 0.0 },
        { t: 1.0, v: 0.0 },
      ];
      const pawAlpha = sampleCatCurve(wave, alphaStops);
      if (pawAlpha > 0.005) {
        const pawDxStops: Array<KeyframeStop> = [
          { t: 0.0, v: -6.8 },
          { t: 0.21, v: 0.0 },
          { t: 0.37, v: 1.45 },
          { t: 0.53, v: 0.0 },
          { t: 0.69, v: 1.25 },
          { t: 0.84, v: -2.1 },
          { t: 0.93, v: -6.8 },
          { t: 1.0, v: -6.8 },
        ];
        const pawDyStops: Array<KeyframeStop> = [
          { t: 0.0, v: 12.5 },
          { t: 0.21, v: 0.0 },
          { t: 0.37, v: 0.6 },
          { t: 0.53, v: 0.0 },
          { t: 0.69, v: 0.5 },
          { t: 0.84, v: 4.2 },
          { t: 0.93, v: 12.5 },
          { t: 1.0, v: 12.5 },
        ];
        const pawRotStops: Array<KeyframeStop> = [
          { t: 0.0, v: 34.0 },
          { t: 0.21, v: -9.0 },
          { t: 0.37, v: 20.0 },
          { t: 0.53, v: -8.0 },
          { t: 0.69, v: 18.0 },
          { t: 0.84, v: 20.0 },
          { t: 0.93, v: 34.0 },
          { t: 1.0, v: 34.0 },
        ];
        const pawScStops: Array<KeyframeStop> = [
          { t: 0.0, v: 0.72 },
          { t: 0.21, v: 1.0 },
          { t: 0.84, v: 0.92 },
          { t: 0.93, v: 0.72 },
          { t: 1.0, v: 0.72 },
        ];
        const pawDx = sampleCatCurve(wave, pawDxStops);
        const pawDy = sampleCatCurve(wave, pawDyStops);
        const pawRot = sampleCatCurve(wave, pawRotStops);
        const pawSc = sampleCatCurve(wave, pawScStops);

        this.ctx.save();
        this.ctx.globalAlpha = pawAlpha;
        this.ctx.translate(94 + pawDx, 79 + pawDy);
        this.ctx.rotate((pawRot * Math.PI) / 180);
        this.ctx.scale(pawSc, pawSc);
        this.ctx.translate(-94, -79);

        // Soft subtle shadow behind raised arm
        this.drawSoftRadialEllipse(
          97.5,
          59.5,
          4.8,
          7.4,
          24.0,
          'rgba(75, 70, 96, 0.10)',
          'rgba(75, 70, 96, 0.05)',
          'rgba(75, 70, 96, 0.0)'
        );

        // Linear gradient `pawCoat` matching iOS HerCat.pawCoat + feathered lower shoulder seam into coat
        const pawCoat = this.ctx.createLinearGradient(106, 50, 91.5, 83.5);
        pawCoat.addColorStop(0.0, 'rgba(236, 239, 255, 1.0)');
        pawCoat.addColorStop(0.52, 'rgba(212, 220, 255, 1.0)');
        pawCoat.addColorStop(0.74, 'rgba(199, 207, 248, 0.94)');
        pawCoat.addColorStop(0.88, 'rgba(195, 203, 246, 0.42)');
        pawCoat.addColorStop(1.0, 'rgba(195, 203, 246, 0.0)');
        this.ctx.fillStyle = pawCoat;
        this.ctx.beginPath();
        this.ctx.moveTo(88.5, 77.5);
        this.ctx.bezierCurveTo(90, 69, 94.5, 59, 97.4, 54.4);
        this.ctx.bezierCurveTo(100.4, 49.4, 108, 48.8, 111.8, 53.6);
        this.ctx.bezierCurveTo(115.4, 58.2, 113.3, 65.6, 108.6, 72.6);
        this.ctx.bezierCurveTo(105.2, 77.6, 101.4, 82.5, 96.4, 83.5);
        this.ctx.bezierCurveTo(91.4, 84.5, 87.5, 82.4, 88.5, 77.5);
        this.ctx.closePath();
        this.ctx.fill();

        // Pink palm pad + 3 rotated toe beans matching iOS HerCat.draw
        this.ctx.save();
        this.ctx.translate(104.8, 59.4);
        this.ctx.rotate((22 * Math.PI) / 180);
        this.ctx.fillStyle = 'rgba(255, 163, 190, 0.82)';
        this.drawOval(-3.4, -0.2, 6.8, 5.0);
        for (let b = 0; b < WAVE_PAW_TOE_BEANS.length; b++) {
          const bean = WAVE_PAW_TOE_BEANS[b];
          this.ctx.save();
          this.ctx.translate(bean.tx, bean.ty);
          if (Math.abs(bean.rotDeg) > 0.01) {
            this.ctx.rotate((bean.rotDeg * Math.PI) / 180);
          }
          this.drawOval(-bean.rx, -bean.ry, bean.rx * 2, bean.ry * 2);
          this.ctx.restore();
        }
        this.ctx.restore();

        this.ctx.restore();
      }
    }

    this.ctx.restore();
  }

  build() {
    Canvas(this.ctx)
      .width(this.sizeVp)
      .height(this.sizeVp)
      .onReady(() => {
        this.canvasReady = true;
        this.drawCatFrame();
      })
  }
}
