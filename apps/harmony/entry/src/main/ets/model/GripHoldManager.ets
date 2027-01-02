// Single-point manager for Huawei smart-grip holding hand detection (API 20+).
// Shares one underlying motion.on('holdingHandChanged') subscription across all
// mounted session views (HerPane, SessionDetailView, etc.) and defers loading
// @kit.MultimodalAwarenessKit until deviceInfo.sdkApiVersion >= 20 and
// SystemCapability.MultimodalAwareness.Motion are both confirmed at runtime.
import { deviceInfo } from '@kit.BasicServicesKit';
import type { GripMotionBridgeApi } from './GripMotionBridge';

export class GripHoldManager {
  static readonly instance: GripHoldManager = new GripHoldManager();

  private heldLeft: boolean = false;
  private readonly listeners: Set<(heldLeft: boolean) => void> = new Set<(heldLeft: boolean) => void>();
  private subscribed: boolean = false;
  private loading: boolean = false;
  private generation: number = 0;
  private bridge: GripMotionBridgeApi | null = null;

  isHeldLeft(): boolean {
    return this.heldLeft;
  }

  subscribe(listener: (heldLeft: boolean) => void): () => void {
    this.listeners.add(listener);
    if (this.listeners.size === 1) {
      this.startListening();
    }
    let active = true;
    return () => {
      if (!active) {
        return;
      }
      active = false;
      this.listeners.delete(listener);
      if (this.listeners.size === 0) {
        this.stopListening();
      }
    };
  }

  private isSupported(): boolean {
    try {
      if (deviceInfo.sdkApiVersion < 20) {
        return false;
      }
      return canIUse('SystemCapability.MultimodalAwareness.Motion');
    } catch {
      return false;
    }
  }

  private startListening(): void {
    if (this.subscribed || this.loading || !this.isSupported()) {
      return;
    }
    if (this.bridge !== null) {
      this.attachBridge(this.bridge);
      return;
    }
    this.loading = true;
    const gen = ++this.generation;
    import('./GripMotionBridge').then((mod) => {
      this.loading = false;
      if (gen !== this.generation || this.listeners.size === 0) {
        return;
      }
      try {
        const created = mod.createGripMotionBridge();
        this.bridge = created;
        this.attachBridge(created);
      } catch {
        // Keep button on the right if bridge initialization fails
      }
    }).catch(() => {
      this.loading = false;
    });
  }

  private attachBridge(bridge: GripMotionBridgeApi): void {
    if (this.subscribed || this.listeners.size === 0) {
      return;
    }
    try {
      if (bridge.start((nextLeft: boolean) => {
        this.handleGripChanged(nextLeft);
      })) {
        this.subscribed = true;
      }
    } catch {
      this.subscribed = false;
    }
  }

  private handleGripChanged(nextLeft: boolean): void {
    try {
      if (this.listeners.size === 0 || nextLeft === this.heldLeft) {
        return;
      }
      this.heldLeft = nextLeft;
      const snapshot = Array.from(this.listeners);
      for (let i = 0; i < snapshot.length; i++) {
        try {
          snapshot[i](nextLeft);
        } catch {
          // Isolate listener errors
        }
      }
    } catch {
      // Never propagate sensor callback errors
    }
  }

  private stopListening(): void {
    this.generation += 1;
    this.loading = false;
    if (!this.subscribed) {
      return;
    }
    this.subscribed = false;
    try {
      if (this.bridge !== null) {
        this.bridge.stop();
      }
    } catch {
      // Motion service may already be unavailable
    }
  }
}
