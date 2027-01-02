// Remote screen link state transitions shared with the Harmony screen overlay.

export interface ScreenLinkTransitionDto {
  haptic: string;
  lost: boolean;
}

/** Haptic and lost-connection bookkeeping for a ScreenLink phase change (iOS ScreenControlView). */
export function screenLinkTransition(
  prevPhase: string,
  phase: string,
  live: boolean,
  lost: boolean,
): ScreenLinkTransitionDto {
  if (phase === "failed") return { haptic: "error", lost: true };
  if (phase === "reconnecting") {
    const entering = prevPhase !== "reconnecting" && live;
    return { haptic: entering ? "warning" : "", lost: entering ? true : lost };
  }
  if (phase === "connected") {
    return { haptic: lost ? "success" : "", lost: false };
  }
  return { haptic: "", lost };
}

/** Whether returning from background should reopen the screen session. */
export function screenResumeAllowed(endedReason: string): boolean {
  return endedReason.length === 0;
}
