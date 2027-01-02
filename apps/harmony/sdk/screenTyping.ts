// Screen flow messages use the Mac's microsecond clock for both caret and
// picture timestamps. Echo typed text locally as soon as the caret is known,
// and clear it once the matching picture tiles arrive.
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

interface ScreenLetter {
  text: string;
  x: number;
  width: number;
  number: number;
  seen: number | null;
  typed: number;
  since: number;
}

interface WaitingLetter {
  text: string;
  number: number;
  since: number;
}

interface ScreenCaretData {
  x: number;
  y: number;
  height: number;
  right: number;
  size: number;
  cell: number;
  background: string;
  ink: string;
}

function colour(value: unknown): string | null {
  if (!Array.isArray(value) || value.length !== 3 ||
      !value.every((c) => Number.isInteger(c) && c >= 0 && c <= 255)) return null;
  return `rgb(${value.join(",")})`;
}

function nowSeconds(): number {
  return Date.now() / 1000;
}

export class ScreenTyping {
  private letters: Array<ScreenLetter> = [];
  private caret: ScreenCaretData | null = null;
  private waiting: Array<WaitingLetter> = [];
  private ended: number = 0;
  private lastTyped: number = 0;
  private times = new Array<number>(24).fill(0);
  private width: number = 0;
  private height: number = 0;
  echo: ScreenEcho | null = null;

  clear(): void {
    this.ended = this.lastTyped;
    this.letters = [];
    this.caret = null;
    this.waiting = [];
    this.echo = null;
  }

  // Committed text of up to 8 characters. Keys, paste and pointer events end
  // the sequence, even when older reports are still in flight.
  typed(number: number, text: string): void {
    if (number > this.lastTyped) this.lastTyped = number;
    const chars = Array.from(text);
    let invalid = chars.length === 0 || chars.length > 8 || text === '\t' ||
      /[\u0000-\u001f\u007f-\u009f]/.test(text);
    if (!invalid) {
      for (const ch of chars) {
        const cp = ch.codePointAt(0) ?? 0;
        if (cp >= 0xd800 && cp <= 0xdfff) {
          invalid = true;
          break;
        }
      }
    }
    if (invalid) {
      this.endTyping(number);
      return;
    }
    if (this.caret === null) {
      this.waiting.push({ text, number, since: nowSeconds() });
      this.echo = null;
      return;
    }
    let x = this.caret.x;
    if (this.letters.length > 0) {
      const last = this.letters[this.letters.length - 1]!;
      x = last.x + last.width;
    }
    const w = this.widthOf(text, this.caret);
    if (x + w > this.caret.right) {
      this.endTyping(number);
      return;
    }
    this.letters.push({
      text,
      x,
      width: w,
      number,
      seen: null,
      typed: 0,
      since: nowSeconds(),
    });
    this.refreshEcho();
  }

  take(data: ArrayBuffer, width: number, height: number): void {
    const b = new DataView(data);
    if (b.byteLength < 13) return;
    if (width > 0 && height > 0) {
      this.width = width;
      this.height = height;
    }
    const kind = b.getUint8(0);
    const at = b.getUint32(1) * 0x100000000 + b.getUint32(5);
    if (!Number.isSafeInteger(at) || at <= 0) return;
    if (kind === 112 || kind === 114) { // p: new tiles, r: restored page
      const mask = b.getUint32(9);
      for (let i = 0; i < 24; ++i) {
        if ((mask & (1 << i)) !== 0) {
          this.times[i] = Math.max(this.times[i] ?? 0, at);
        }
      }
      if (kind === 114) {
        this.clear();
      } else {
        this.pruneSeen();
      }
      return;
    }
    if (kind !== 99 || data.byteLength > 4096) return;
    try {
      const c = JSON.parse(new TextDecoder().decode(new Uint8Array(data, 13))) as {
        number: number; ok: boolean; x: number; y: number; height: number; right?: number;
        size: number; cell: number; ink: unknown; behind: unknown; typed?: number;
      };
      if (!Number.isInteger(c.number) || c.number < 0) {
        this.clear();
        return;
      }
      if (c.number <= this.ended) return;
      const nowSec = nowSeconds();
      const ink = colour(c.ink);
      const background = colour(c.behind);
      const valid = c.ok === true && ink !== null && background !== null &&
        [c.x, c.y, c.height, c.cell, c.size].every(Number.isFinite) &&
        c.x > 0 && c.x <= this.width && c.y >= 0 &&
        c.height >= 4 && c.height <= 256 && c.y + c.height <= this.height &&
        c.cell >= 0 && c.cell <= c.height * 2 &&
        c.size >= 0 && c.size <= 256 && !!(c.size || c.cell);
      if (!valid) {
        const laterLetters = this.letters.filter((l) => l.number > c.number);
        const laterWaiting = this.waiting.filter((w) => w.number > c.number);
        this.endTyping(c.number);
        this.waiting = laterLetters
          .map((l) => ({ text: l.text, number: l.number, since: nowSec }))
          .concat(laterWaiting.map((w) => ({ text: w.text, number: w.number, since: nowSec })));
        return;
      }
      const prevCaret = this.caret;
      let lastAck: ScreenLetter | null = null;
      for (const l of this.letters) {
        if (l.number <= c.number) lastAck = l;
      }
      if (lastAck !== null &&
          (Math.abs(lastAck.x + lastAck.width - c.x) > 0.25 * c.height ||
           Math.abs((prevCaret !== null ? prevCaret.y : c.y) - c.y) > 2)) {
        this.letters = this.letters.filter((l) => l.number > c.number);
      }
      for (const l of this.letters) {
        if (l.number <= c.number && l.seen === null) {
          l.seen = at;
          l.typed = Number.isFinite(c.typed) ? (c.typed ?? 0) : 0;
          l.since = nowSec;
        }
      }
      const next: Array<WaitingLetter> = [];
      for (const l of this.letters) {
        if (l.number > c.number) {
          next.push({ text: l.text, number: l.number, since: l.since });
        }
      }
      for (const w of this.waiting) {
        if (w.number > c.number) {
          next.push({ text: w.text, number: w.number, since: nowSec });
        }
      }
      this.letters = this.letters.filter((l) => l.number <= c.number);
      this.waiting = [];
      const size = c.size > 0 ? c.size : c.cell / 0.602;
      this.caret = {
        x: c.x,
        y: c.y,
        height: c.height,
        right: c.right !== undefined && Number.isFinite(c.right) && c.right > 0 ? c.right : this.width,
        size,
        cell: c.cell,
        background,
        ink,
      };
      let x = c.x;
      for (const item of next) {
        const w = this.widthOf(item.text, this.caret);
        if (x + w > this.caret.right) {
          this.endTyping(item.number);
          return;
        }
        this.letters.push({
          text: item.text,
          x,
          width: w,
          number: item.number,
          seen: null,
          typed: 0,
          since: item.since,
        });
        x += w;
      }
      this.pruneSeen();
    } catch {
      this.clear();
    }
  }

  private endTyping(number: number): void {
    this.letters = [];
    this.caret = null;
    this.waiting = [];
    this.ended = number;
    this.echo = null;
  }

  private refreshEcho(): void {
    if (this.caret === null || this.letters.length === 0) {
      this.echo = null;
      return;
    }
    const c = this.caret;
    const last = this.letters[this.letters.length - 1]!;
    let text = '';
    for (const l of this.letters) text += l.text;
    this.echo = {
      text,
      x: last.x + last.width,
      y: c.y,
      height: c.height,
      size: c.size,
      cell: c.cell,
      background: c.background,
      ink: c.ink,
    };
  }

  private widthOf(text: string, c: ScreenCaretData): number {
    let width = 0;
    for (const ch of Array.from(text)) {
      const cp = ch.codePointAt(0) ?? 0;
      if (c.cell > 0) {
        width += (cp > 0x2e7f ? 2 : 1) * c.cell;
      } else {
        const size = c.size > 0 ? c.size : 8;
        width += (cp > 0x2e7f ? 1 : 0.6) * size;
      }
    }
    return width;
  }

  private partIndex(x: number, y: number): number {
    const w = this.width;
    const h = this.height;
    if (w <= 0 || h <= 0) return -1;
    const mid = Math.floor((w * 8) / 15) & ~15;
    for (let row = 0; row < 12; row++) {
      const top = row === 0 ? 0 : (Math.floor((row * h) / 12) & ~15);
      const bottom = row === 11 ? h : (Math.floor(((row + 1) * h) / 12) & ~15);
      if (y >= top && y < bottom) {
        return row * 2 + (x >= mid ? 1 : 0);
      }
    }
    return -1;
  }

  private pruneSeen(): void {
    if (this.caret === null || this.letters.length === 0) {
      this.echo = null;
      return;
    }
    const c = this.caret;
    const nowSec = nowSeconds();
    const kept: Array<ScreenLetter> = [];
    for (const l of this.letters) {
      let drop = false;
      if (l.seen !== null) {
        const tile = this.partIndex(l.x + l.width / 2, c.y + c.height / 2);
        const t = tile >= 0 ? (this.times[tile] ?? 0) : 0;
        // The app can have drawn it a moment before it said so.
        drop = t + 20000 >= l.seen || (t >= l.typed && nowSec - l.since > 1);
      }
      if (!drop) kept.push(l);
    }
    this.letters = kept;
    let expired = false;
    for (const l of this.letters) {
      if (l.seen === null && nowSec - l.since > 6) {
        expired = true;
        break;
      }
    }
    if (expired) {
      const last = this.letters[this.letters.length - 1]!;
      this.endTyping(last.number);
      return;
    }
    this.refreshEcho();
  }
}

export interface ScreenRectDto {
  x: number;
  y: number;
  width: number;
  height: number;
}

/**
 * The part of the picture that fits in `bounds`, as fractions of the picture:
 * what ScreenSurface reports to a flow machine as Screen.V1.View, mirroring iOS tellView().
 */
export function screenViewportFraction(picture: ScreenRectDto, bounds: ScreenRectDto): ScreenRectDto | null {
  if (picture.width <= 0 || picture.height <= 0 || bounds.width <= 0 || bounds.height <= 0) return null;
  const left = Math.max(picture.x, bounds.x);
  const top = Math.max(picture.y, bounds.y);
  const right = Math.min(picture.x + picture.width, bounds.x + bounds.width);
  const bottom = Math.min(picture.y + picture.height, bounds.y + bounds.height);
  if (right <= left || bottom <= top) return null;
  return {
    x: (left - picture.x) / picture.width,
    y: (top - picture.y) / picture.height,
    width: (right - left) / picture.width,
    height: (bottom - top) / picture.height,
  };
}

/**
 * Newly committed key-bar text: any non-empty append after the previous committed value,
 * not only the single-character increment the old streaming path accepted.
 */
export function screenKeyBarInsertDelta(previous: string, next: string): string {
  if (next.length > previous.length && next.startsWith(previous)) {
    return next.slice(previous.length);
  }
  return "";
}
