// Lazily loaded bridge to @kit.MultimodalAwarenessKit so older devices (< API 20)
// or devices without the Motion kit never resolve this module at cold start.
import { motion } from '@kit.MultimodalAwarenessKit';

export interface GripMotionBridgeApi {
  start(onChange: (heldLeft: boolean) => void): boolean;
  stop(): void;
}

class MultimodalGripMotionBridge implements GripMotionBridgeApi {
  private callback: ((hand: motion.HoldingHandStatus) => void) | null = null;

  start(onChange: (heldLeft: boolean) => void): boolean {
    if (!canIUse('SystemCapability.MultimodalAwareness.Motion')) {
      return false;
    }
    try {
      const leftVal: number = motion.HoldingHandStatus.LEFT_HAND_HELD;
      const rightVal: number = motion.HoldingHandStatus.RIGHT_HAND_HELD;
      if (typeof leftVal !== 'number' || typeof rightVal !== 'number') {
        return false;
      }
      this.stop();
      const cb = (hand: motion.HoldingHandStatus): void => {
        try {
          if (hand === undefined || hand === null) {
            return;
          }
          if (hand === leftVal) {
            onChange(true);
          } else if (hand === rightVal) {
            onChange(false);
          }
        } catch {
          // Ignore malformed sensor callbacks
        }
      };
      motion.on('holdingHandChanged', cb);
      this.callback = cb;
      return true;
    } catch {
      this.callback = null;
      return false;
    }
  }

  stop(): void {
    const cb = this.callback;
    this.callback = null;
    if (cb === null) {
      return;
    }
    if (!canIUse('SystemCapability.MultimodalAwareness.Motion')) {
      return;
    }
    try {
      motion.off('holdingHandChanged', cb);
    } catch {
      // Motion service may already be unavailable
    }
  }
}

export function createGripMotionBridge(): GripMotionBridgeApi {
  return new MultimodalGripMotionBridge();
}
