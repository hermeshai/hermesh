// Pure session boundary helpers ported from iOS ConnectionCapsule.swift / Transcript.swift.

export interface SessionConnectionFactsDto {
  noNetwork: boolean;
  relayUp: boolean;
  relayDownFor: number;
  machineLocal: boolean;
  machineOnline: boolean;
  machineUnreachable: boolean;
  linkUp: boolean;
  linkDownFor: number;
}

/** What the inline connection line says while the page's connection is down; "" while it is up. */
export function connectionNoticeFor(facts: SessionConnectionFactsDto): string {
  if (facts.linkUp) return "";
  if (facts.noNetwork) return "no_network";
  if (!facts.machineLocal) {
    if (!facts.relayUp) {
      if (facts.relayDownFor >= 10) return "cant_reach_hermesh";
    } else if (!facts.machineOnline) {
      return "offline";
    } else if (facts.machineUnreachable || facts.linkDownFor >= 15) {
      return "not_responding";
    }
  }
  return facts.linkDownFor >= 1 ? "connecting" : "";
}

export function isRetryingConnectionNotice(notice: string): boolean {
  return notice === "connecting" || notice === "cant_reach_hermesh" || notice === "not_responding";
}

export const STEP_WAIT_TURN_GAP_SEC = 15;
export const STEP_WAIT_MIN_SEC = 30;

/** Current step's quiet-wait seconds when a multi-step turn has worked long enough to show it, else 0. */
export function shouldShowStepWait(
  turnSinceSec: number,
  quietSinceSec: number,
  nowSec: number,
): number {
  if (quietSinceSec <= 0) return 0;
  if (turnSinceSec > 0 && quietSinceSec - turnSinceSec < STEP_WAIT_TURN_GAP_SEC) return 0;
  const secs = Math.max(0, nowSec - quietSinceSec);
  return secs >= STEP_WAIT_MIN_SEC ? secs : 0;
}

/** Formats a step wait like iOS stepClockText: m:ss, or h:mm:ss past an hour. */
export function formatStepClock(totalSeconds: number): string {
  const s = Math.max(0, Math.floor(totalSeconds));
  const h = Math.floor(s / 3600);
  const m = Math.floor((s % 3600) / 60);
  const sec = s % 60;
  const secText = sec < 10 ? `0${sec}` : `${sec}`;
  if (h > 0) {
    const mText = m < 10 ? `0${m}` : `${m}`;
    return `${h}:${mText}:${secText}`;
  }
  return `${m}:${secText}`;
}
