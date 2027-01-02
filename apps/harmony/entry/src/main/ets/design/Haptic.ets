import { vibrator } from '@kit.SensorServiceKit';

export function triggerHaptic(
  kind: 'sent' | 'armed' | 'reply' | 'asks' | 'success' | 'warning' | 'error' | 'selection'
): void {
  const attr: vibrator.VibrateAttribute = {
    id: 0,
    usage: 'touch',
  };
  const fallbackTime = (): void => {
    try {
      const timeEffect: vibrator.VibrateTime = {
        type: 'time',
        duration:
          kind === 'selection'
            ? 7
            : kind === 'reply'
              ? 9
              : kind === 'sent' || kind === 'armed'
                ? 12
                : kind === 'asks'
                  ? 20
                  : kind === 'success'
                    ? 24
                    : kind === 'warning'
                      ? 42
                      : 60,
      };
      vibrator.startVibration(timeEffect, attr).catch(() => {
        // Haptics unavailable on emulator
      });
    } catch {
      // Haptics unavailable on emulator
    }
  };
  try {
    const preset: vibrator.VibratePreset = {
      type: 'preset',
      effectId:
        kind === 'reply' || kind === 'sent' || kind === 'armed' || kind === 'selection'
          ? 'haptic.effect.soft'
          : kind === 'success'
            ? 'haptic.effect.sharp'
            : 'haptic.effect.hard',
      count: kind === 'error' ? 2 : 1,
    };
    vibrator.startVibration(preset, attr).catch(() => {
      fallbackTime();
    });
  } catch {
    fallbackTime();
  }
}
