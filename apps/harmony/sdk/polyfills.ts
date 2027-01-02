// Minimal Web-standard global polyfills for HarmonyOS ArkJS VM.
// @bufbuild/protobuf v2 requires globalThis.TextEncoder & globalThis.TextDecoder (with { fatal: true }),
// while @hermesh/her-client & @hermesh/core rely on globalThis.URL, AbortController, AbortSignal, and queueMicrotask.
// In Node.js / browsers these already exist natively and are untouched.

export interface ArkJsHostConstructors {
  TextEncoder?: unknown;
  TextDecoder?: unknown;
  URL?: unknown;
}

class PureUtf8TextEncoder {
  readonly encoding = "utf-8";

  encode(input: string = ""): Uint8Array {
    const bytes: number[] = [];
    for (let i = 0; i < input.length; i++) {
      let cp = input.charCodeAt(i);
      if (cp >= 0xd800 && cp <= 0xdbff && i + 1 < input.length) {
        const low = input.charCodeAt(i + 1);
        if (low >= 0xdc00 && low <= 0xdfff) {
          cp = ((cp - 0xd800) << 10) + (low - 0xdc00) + 0x10000;
          i++;
        } else {
          cp = 0xfffd;
        }
      } else if (cp >= 0xdc00 && cp <= 0xdfff) {
        cp = 0xfffd;
      }
      if (cp <= 0x7f) {
        bytes.push(cp);
      } else if (cp <= 0x7ff) {
        bytes.push(0xc0 | (cp >> 6), 0x80 | (cp & 0x3f));
      } else if (cp <= 0xffff) {
        bytes.push(0xe0 | (cp >> 12), 0x80 | ((cp >> 6) & 0x3f), 0x80 | (cp & 0x3f));
      } else {
        bytes.push(
          0xf0 | (cp >> 18),
          0x80 | ((cp >> 12) & 0x3f),
          0x80 | ((cp >> 6) & 0x3f),
          0x80 | (cp & 0x3f),
        );
      }
    }
    return new Uint8Array(bytes);
  }

  encodeInto(source: string, destination: Uint8Array): { read: number; written: number } {
    const encoded = this.encode(source);
    const written = Math.min(encoded.length, destination.length);
    destination.set(encoded.subarray(0, written));
    return { read: source.length, written };
  }
}

class PureUtf8TextDecoder {
  readonly encoding = "utf-8";
  readonly fatal: boolean;
  readonly ignoreBOM: boolean;

  constructor(_label: string = "utf-8", options?: { fatal?: boolean; ignoreBOM?: boolean }) {
    this.fatal = options?.fatal === true;
    this.ignoreBOM = options?.ignoreBOM === true;
  }

  decode(input?: ArrayBuffer | ArrayBufferView): string {
    if (!input) return "";
    const bytes =
      input instanceof Uint8Array
        ? input
        : ArrayBuffer.isView(input)
          ? new Uint8Array(input.buffer, input.byteOffset, input.byteLength)
          : new Uint8Array(input);
    let i = 0;
    if (!this.ignoreBOM && bytes.length >= 3 && bytes[0] === 0xef && bytes[1] === 0xbb && bytes[2] === 0xbf) {
      i = 3;
    }
    const fail = (): string => {
      if (this.fatal) {
        throw new TypeError("Invalid UTF-8 byte sequence");
      }
      return "\ufffd";
    };
    let out = "";
    while (i < bytes.length) {
      const b0 = bytes[i++];
      if (b0 < 0x80) {
        out += String.fromCharCode(b0);
        continue;
      }
      if (b0 >= 0xc2 && b0 <= 0xdf) {
        if (i >= bytes.length || (bytes[i] & 0xc0) !== 0x80) {
          out += fail();
          continue;
        }
        const b1 = bytes[i++];
        out += String.fromCharCode(((b0 & 0x1f) << 6) | (b1 & 0x3f));
        continue;
      }
      if (b0 >= 0xe0 && b0 <= 0xef) {
        if (i + 1 >= bytes.length) {
          out += fail();
          break;
        }
        const b1 = bytes[i];
        const b2 = bytes[i + 1];
        const badOverlong = b0 === 0xe0 && b1 < 0xa0;
        const badSurrogate = b0 === 0xed && b1 >= 0xa0;
        if ((b1 & 0xc0) !== 0x80 || (b2 & 0xc0) !== 0x80 || badOverlong || badSurrogate) {
          out += fail();
          continue;
        }
        i += 2;
        out += String.fromCharCode(((b0 & 0x0f) << 12) | ((b1 & 0x3f) << 6) | (b2 & 0x3f));
        continue;
      }
      if (b0 >= 0xf0 && b0 <= 0xf4) {
        if (i + 2 >= bytes.length) {
          out += fail();
          break;
        }
        const b1 = bytes[i];
        const b2 = bytes[i + 1];
        const b3 = bytes[i + 2];
        const badLow = b0 === 0xf0 && b1 < 0x90;
        const badHigh = b0 === 0xf4 && b1 >= 0x90;
        if ((b1 & 0xc0) !== 0x80 || (b2 & 0xc0) !== 0x80 || (b3 & 0xc0) !== 0x80 || badLow || badHigh) {
          out += fail();
          continue;
        }
        i += 3;
        const cp = (((b0 & 0x07) << 18) | ((b1 & 0x3f) << 12) | ((b2 & 0x3f) << 6) | (b3 & 0x3f)) - 0x10000;
        out += String.fromCharCode(0xd800 + (cp >> 10), 0xdc00 + (cp & 0x3ff));
        continue;
      }
      out += fail();
    }
    return out;
  }
}

class PureAbortSignal {
  aborted = false;
  reason: unknown = undefined;
  private readonly listeners = new Set<() => void>();

  addEventListener(type: string, listener: () => void): void {
    if (type !== "abort") return;
    if (this.aborted) {
      listener();
      return;
    }
    this.listeners.add(listener);
  }

  removeEventListener(type: string, listener: () => void): void {
    if (type === "abort") {
      this.listeners.delete(listener);
    }
  }

  throwIfAborted(): void {
    if (this.aborted) {
      throw this.reason ?? new Error("This operation was aborted");
    }
  }

  _trigger(reason?: unknown): void {
    if (this.aborted) return;
    this.aborted = true;
    this.reason = reason ?? new Error("This operation was aborted");
    for (const fn of this.listeners) {
      fn();
    }
    this.listeners.clear();
  }
}

class PureAbortController {
  readonly signal = new PureAbortSignal();

  abort(reason?: unknown): void {
    this.signal._trigger(reason);
  }
}

interface HostEncoderInstance {
  encode?: (input: string) => Uint8Array;
  encodeInto?: (input: string, dest?: Uint8Array) => Uint8Array | { read: number; written: number };
}

interface HostDecoderInstance {
  decode?: (input?: ArrayBufferView | ArrayBuffer, options?: { stream?: boolean }) => string;
  decodeToString?: (input: Uint8Array, options?: { stream?: boolean }) => string;
  decodeWithStream?: (input: Uint8Array, options?: { stream?: boolean }) => string;
}

type HostEncoderCtor = new (encoding?: string) => HostEncoderInstance;
type HostDecoderCtor = {
  new (encoding?: string, options?: { fatal?: boolean; ignoreBOM?: boolean }): HostDecoderInstance;
  create?: (encoding?: string, options?: { fatal?: boolean; ignoreBOM?: boolean }) => HostDecoderInstance;
};

function wrapHostTextEncoder(Ctor: HostEncoderCtor): typeof PureUtf8TextEncoder {
  return class NativeHostTextEncoder extends PureUtf8TextEncoder {
    private readonly native: HostEncoderInstance | null;

    constructor() {
      super();
      let inst: HostEncoderInstance | null = null;
      try {
        inst = new Ctor("utf-8");
      } catch {
        try {
          inst = new Ctor();
        } catch {
          inst = null;
        }
      }
      this.native = inst;
    }

    override encode(input: string = ""): Uint8Array {
      if (input.length === 0) return new Uint8Array(0);
      if (this.native) {
        if (typeof this.native.encode === "function") {
          return this.native.encode(input);
        }
        if (typeof this.native.encodeInto === "function") {
          const out = this.native.encodeInto(input);
          if (out instanceof Uint8Array) return out;
        }
      }
      return super.encode(input);
    }
  };
}

function wrapHostTextDecoder(Ctor: HostDecoderCtor): typeof PureUtf8TextDecoder {
  return class NativeHostTextDecoder extends PureUtf8TextDecoder {
    private readonly native: HostDecoderInstance | null;

    constructor(label: string = "utf-8", options?: { fatal?: boolean; ignoreBOM?: boolean }) {
      super(label, options);
      let inst: HostDecoderInstance | null = null;
      try {
        if (typeof Ctor.create === "function") {
          inst = Ctor.create(label, options);
        } else {
          inst = new Ctor(label, options);
        }
      } catch {
        inst = null;
      }
      this.native = inst;
    }

    override decode(input?: ArrayBufferView | ArrayBuffer, options?: { stream?: boolean }): string {
      if (!input) return "";
      const u8 =
        input instanceof Uint8Array
          ? input
          : input instanceof ArrayBuffer
            ? new Uint8Array(input)
            : new Uint8Array(input.buffer, input.byteOffset, input.byteLength);
      if (u8.byteLength === 0) return "";
      if (this.native) {
        if (typeof this.native.decode === "function") {
          return this.native.decode(u8, options);
        }
        if (typeof this.native.decodeToString === "function") {
          return this.native.decodeToString(u8, options);
        }
        if (typeof this.native.decodeWithStream === "function") {
          return this.native.decodeWithStream(u8, options);
        }
      }
      return super.decode(u8);
    }
  };
}

export function installArkJsPolyfills(host: ArkJsHostConstructors = {}): void {
  const g = globalThis as Record<string, unknown>;
  if (typeof host.TextEncoder === "function") {
    g.TextEncoder = wrapHostTextEncoder(host.TextEncoder as HostEncoderCtor);
  } else if (typeof g.TextEncoder !== "function") {
    g.TextEncoder = PureUtf8TextEncoder;
  }
  if (typeof host.TextDecoder === "function") {
    g.TextDecoder = wrapHostTextDecoder(host.TextDecoder as HostDecoderCtor);
  } else if (typeof g.TextDecoder !== "function") {
    g.TextDecoder = PureUtf8TextDecoder;
  }
  if (typeof g.URL !== "function" && typeof host.URL === "function") {
    g.URL = host.URL;
  }
  if (typeof g.AbortController !== "function") {
    g.AbortController = PureAbortController;
    g.AbortSignal = PureAbortSignal;
  }
  if (typeof g.queueMicrotask !== "function") {
    g.queueMicrotask = (cb: () => void) => {
      void Promise.resolve().then(cb);
    };
  }
}

// Auto-install pure fallbacks at module load so top-level @bufbuild/protobuf initialization works immediately.
installArkJsPolyfills();
