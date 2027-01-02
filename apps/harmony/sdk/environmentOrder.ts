// Harmony port of HermeshSessions/EnvironmentOrder.swift and the unified
// environment connection state used by the Sessions Hub capsules.

export const ENVIRONMENT_TIER_ONLINE = 0;
export const ENVIRONMENT_TIER_SLOW = 1;
export const ENVIRONMENT_TIER_CONNECTING = 2;
export const ENVIRONMENT_TIER_PAUSED = 3;
export const ENVIRONMENT_TIER_UNREACHABLE = 4;
export const ENVIRONMENT_TIER_OFFLINE = 5;

export interface EnvironmentMachineStateInput {
  local: boolean;
  online: boolean;
  paused: boolean;
  syncing: boolean;
  unreachable: boolean;
  tunnelPhase: string;
  tunnelRttMs: number;
  runningSessions: number;
}

export interface EnvironmentConnectionContext {
  networkOffline: boolean;
  watched: boolean;
  relayConnected: boolean;
  relayReconnecting: boolean;
}

export interface EnvironmentConnectionDto {
  state: string; // online | slow | connecting | paused | unreachable | offline
  reconnecting: boolean;
  running: number;
}

/** Coarse availability tier for ordering environment capsules. */
export function environmentSortTierRank(state: string): number {
  switch (state) {
    case "online":
      return ENVIRONMENT_TIER_ONLINE;
    case "slow":
      return ENVIRONMENT_TIER_SLOW;
    case "connecting":
      return ENVIRONMENT_TIER_CONNECTING;
    case "paused":
      return ENVIRONMENT_TIER_PAUSED;
    case "unreachable":
      return ENVIRONMENT_TIER_UNREACHABLE;
    default:
      return ENVIRONMENT_TIER_OFFLINE;
  }
}

/**
 * Evaluates a machine's true connection state: local machines stay online,
 * a phone/relay outage reports offline/connecting instead of a stale green,
 * and a slow tunnel, paused machine or unreachable tunnel each keep their state.
 */
export function resolveEnvironmentConnectionState(
  machine: EnvironmentMachineStateInput,
  ctx: EnvironmentConnectionContext,
): EnvironmentConnectionDto {
  if (machine.local) {
    return { state: "online", reconnecting: false, running: machine.runningSessions };
  }
  if (ctx.networkOffline) {
    return { state: "offline", reconnecting: false, running: machine.runningSessions };
  }
  if (!ctx.watched || !ctx.relayConnected) {
    return { state: "connecting", reconnecting: ctx.relayReconnecting, running: machine.runningSessions };
  }
  if (!machine.online) {
    return { state: "offline", reconnecting: false, running: machine.runningSessions };
  }
  if (machine.unreachable || machine.tunnelPhase === "unreachable") {
    return { state: "unreachable", reconnecting: false, running: machine.runningSessions };
  }
  if (machine.syncing || machine.tunnelPhase === "dialing" || machine.tunnelPhase === "retrying") {
    return {
      state: "connecting",
      reconnecting: machine.tunnelPhase === "retrying",
      running: machine.runningSessions,
    };
  }
  if (machine.paused) {
    return { state: "paused", reconnecting: false, running: machine.runningSessions };
  }
  if (machine.tunnelPhase === "ready" && machine.tunnelRttMs >= 250) {
    return { state: "slow", reconnecting: false, running: machine.runningSessions };
  }
  return { state: "online", reconnecting: false, running: machine.runningSessions };
}

export interface EnvironmentOrderItemDto {
  id: string;
  name: string;
  tier: number;
  rttMs: number | null;
}

export interface EnvironmentOrderResultDto {
  orderedIds: string[];
  nextDeadlineMs: number | null;
  didReorder: boolean;
}

export interface EnvironmentOrderOptionsDto {
  slowEnterRttMs?: number;
  slowExitRttMs?: number;
  promoteDwellMs?: number;
  demoteDwellMs?: number;
  coalesceMinAgeMs?: number;
}

interface PendingChange {
  tier: number;
  sinceMs: number;
}

/**
 * Anti-jitter order stabilizer: coarse tiers with deterministic name/ID
 * tie-breaking, dual-threshold RTT hysteresis, asymmetric dwell with burst
 * coalescing, and outage/interaction freezes.
 */
export class EnvironmentOrderStabilizer {
  slowEnterRttMs: number;
  slowExitRttMs: number;
  promoteDwellMs: number;
  demoteDwellMs: number;
  coalesceMinAgeMs: number;

  private hasSettledConnected: boolean = false;
  private committedTiers: Map<string, number> = new Map<string, number>();
  private slowLatched: Set<string> = new Set<string>();
  private pending: Map<string, PendingChange> = new Map<string, PendingChange>();
  private lastOrderedIds: string[] = [];

  constructor(opts?: EnvironmentOrderOptionsDto) {
    this.slowEnterRttMs = opts?.slowEnterRttMs ?? 250;
    this.slowExitRttMs = opts?.slowExitRttMs ?? 180;
    this.promoteDwellMs = opts?.promoteDwellMs ?? 1000;
    this.demoteDwellMs = opts?.demoteDwellMs ?? 2500;
    this.coalesceMinAgeMs = opts?.coalesceMinAgeMs ?? 400;
  }

  static rttZone(rttMs: number | null | undefined, enter: number = 250, exit: number = 180): number {
    if (rttMs === null || rttMs === undefined) return 0;
    if (rttMs >= enter) return 2;
    if (rttMs > exit) return 1;
    return 0;
  }

  update(
    items: EnvironmentOrderItemDto[],
    nowMs: number,
    globalConnectivityDown: boolean = false,
    interactionLocked: boolean = false,
  ): EnvironmentOrderResultDto {
    const validIds = new Set(items.map((item) => item.id));
    for (const id of Array.from(this.committedTiers.keys())) {
      if (!validIds.has(id)) this.committedTiers.delete(id);
    }
    for (const id of Array.from(this.slowLatched)) {
      if (!validIds.has(id)) this.slowLatched.delete(id);
    }
    for (const id of Array.from(this.pending.keys())) {
      if (!validIds.has(id)) this.pending.delete(id);
    }

    if (globalConnectivityDown) {
      this.pending.clear();
      for (const item of items) {
        if (this.committedTiers.has(item.id)) continue;
        this.committedTiers.set(item.id, item.tier);
        if (item.tier === ENVIRONMENT_TIER_SLOW) this.slowLatched.add(item.id);
      }
      return this.finalize(items, null);
    }

    const isFirstConnectedSettle = !this.hasSettledConnected;
    if (items.length > 0) this.hasSettledConnected = true;

    for (const item of items) {
      const observed = this.observedTier(item);
      const committed = this.committedTiers.get(item.id);
      if (isFirstConnectedSettle || committed === undefined) {
        this.committedTiers.set(item.id, observed);
        this.pending.delete(item.id);
        continue;
      }
      if (observed === committed) {
        this.pending.delete(item.id);
      } else if (this.pending.get(item.id)?.tier !== observed) {
        this.pending.set(item.id, { tier: observed, sinceMs: nowMs });
      }
    }

    if (!interactionLocked) {
      let hasRipe = false;
      for (const [id, change] of this.pending) {
        const committed = this.committedTiers.get(id);
        if (committed === undefined) continue;
        if (nowMs - change.sinceMs >= this.dwell(committed, change.tier)) {
          hasRipe = true;
          break;
        }
      }
      if (hasRipe) {
        const committedIds: string[] = [];
        for (const [id, change] of this.pending) {
          const committed = this.committedTiers.get(id);
          if (committed === undefined) continue;
          const age = nowMs - change.sinceMs;
          if (age >= this.dwell(committed, change.tier) || age >= this.coalesceMinAgeMs) {
            this.committedTiers.set(id, change.tier);
            committedIds.push(id);
          }
        }
        for (const id of committedIds) this.pending.delete(id);
      }
    }

    let nextDeadlineMs: number | null = null;
    if (!interactionLocked) {
      for (const [id, change] of this.pending) {
        const committed = this.committedTiers.get(id);
        if (committed === undefined) continue;
        const deadline = change.sinceMs + this.dwell(committed, change.tier);
        if (nextDeadlineMs === null || deadline < nextDeadlineMs) nextDeadlineMs = deadline;
      }
    }
    return this.finalize(items, nextDeadlineMs);
  }

  private observedTier(item: EnvironmentOrderItemDto): number {
    if (item.tier !== ENVIRONMENT_TIER_ONLINE && item.tier !== ENVIRONMENT_TIER_SLOW) {
      this.slowLatched.delete(item.id);
      return item.tier;
    }
    let isSlow: boolean;
    if (item.tier === ENVIRONMENT_TIER_SLOW) {
      isSlow = true;
    } else if (item.rttMs !== null) {
      isSlow = this.slowLatched.has(item.id)
        ? item.rttMs > this.slowExitRttMs
        : item.rttMs >= this.slowEnterRttMs;
    } else {
      isSlow = false;
    }
    if (isSlow) {
      this.slowLatched.add(item.id);
      return ENVIRONMENT_TIER_SLOW;
    }
    this.slowLatched.delete(item.id);
    return ENVIRONMENT_TIER_ONLINE;
  }

  private dwell(from: number, to: number): number {
    return to < from ? this.promoteDwellMs : this.demoteDwellMs;
  }

  private finalize(items: EnvironmentOrderItemDto[], nextDeadlineMs: number | null): EnvironmentOrderResultDto {
    const sorted = items.slice().sort((a, b) => {
      const ta = this.committedTiers.get(a.id) ?? a.tier;
      const tb = this.committedTiers.get(b.id) ?? b.tier;
      if (ta !== tb) return ta - tb;
      const cmp = a.name.localeCompare(b.name);
      if (cmp !== 0) return cmp;
      return a.id < b.id ? -1 : a.id > b.id ? 1 : 0;
    });
    const orderedIds = sorted.map((item) => item.id);
    const didReorder =
      this.lastOrderedIds.length > 0 &&
      (orderedIds.length !== this.lastOrderedIds.length ||
        orderedIds.some((id, idx) => id !== this.lastOrderedIds[idx]));
    this.lastOrderedIds = orderedIds;
    return { orderedIds, nextDeadlineMs, didReorder };
  }
}
