// Port of HermeshSessions/RoleSwipe.swift: pure horizontal-swipe physics for the
// New Session Agent <-> Her role switcher. Progress 0 is Agent (left), 1 is Her (right).

/** Horizontal distance (vp) between the Agent and Her icons; dragging this far moves progress 0 -> 1 (1:1 tracking). */
export const ROLE_SWIPE_SPACING = 88;
/** Maximum asymptotic overscroll (in progress units) past 0 or 1. */
export const ROLE_SWIPE_OVERSCROLL_LIMIT = 0.28;
/** Projection window (s) turning release velocity into flick distance. */
export const ROLE_SWIPE_VELOCITY_HORIZON = 0.16;
/** Hysteresis margin around 0.5 so hovering near the midpoint does not chatter selection haptics. */
export const ROLE_SWIPE_HAPTIC_DEADBAND = 0.02;

/**
 * Maps an unclamped progress value into rubber-banded progress, staying exact in
 * [0, 1] and asymptotically approaching [-limit, 1 + limit] beyond the ends.
 */
export function roleSwipeRubberBand(raw: number, limit: number = ROLE_SWIPE_OVERSCROLL_LIMIT): number {
  if (!(limit > 0)) return Math.min(Math.max(raw, 0), 1);
  if (raw < 0) {
    const d = -raw;
    return -(d * limit) / (d + limit);
  }
  if (raw > 1) {
    const d = raw - 1;
    return 1 + (d * limit) / (d + limit);
  }
  return raw;
}

/** Raw (un-clamped) progress for a horizontal translation (vp; negative drags left toward Her). */
export function roleSwipeRawProgress(
  start: number,
  translationX: number,
  spacing: number = ROLE_SWIPE_SPACING,
): number {
  if (!(spacing > 0)) return start;
  return start - translationX / spacing;
}

/** Interactive progress during a drag, with 1:1 tracking in [0, 1] and soft rubber-banding past either end. */
export function roleSwipeDragProgress(
  start: number,
  translationX: number,
  spacing: number = ROLE_SWIPE_SPACING,
): number {
  return roleSwipeRubberBand(roleSwipeRawProgress(start, translationX, spacing));
}

/** Decides whether a released drag lands on Her (true -> 1) or Agent (false -> 0). */
export function roleSwipeLandsOnHer(
  start: number,
  translationX: number,
  velocityX: number,
  spacing: number = ROLE_SWIPE_SPACING,
): boolean {
  const raw = roleSwipeRawProgress(start, translationX, spacing);
  const projected = raw - (velocityX * ROLE_SWIPE_VELOCITY_HORIZON) / Math.max(spacing, 1);
  return projected >= 0.5;
}

/** Normalized initial spring velocity (fraction of remaining distance per second), clamped. */
export function roleSwipeInitialSpringVelocity(
  current: number,
  target: number,
  velocityX: number,
  spacing: number = ROLE_SWIPE_SPACING,
): number {
  const remaining = target - current;
  if (!(Math.abs(remaining) > 0.05) || !(spacing > 0)) return 0;
  const progressVelocity = -velocityX / spacing;
  return Math.min(Math.max(progressVelocity / remaining, -4), 6);
}

/** Whether the live preview detent flipped across the midpoint (with hysteresis) during a drag. */
export function roleSwipeHapticDetent(progress: number, currentIsHer: boolean): boolean {
  if (currentIsHer) {
    return progress <= 0.5 - ROLE_SWIPE_HAPTIC_DEADBAND ? false : true;
  }
  return progress >= 0.5 + ROLE_SWIPE_HAPTIC_DEADBAND ? true : false;
}
