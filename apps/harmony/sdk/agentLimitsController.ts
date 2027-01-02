import type { HermeshEngine, MachineDto } from "./index.ts";
import { quotaCards, quotaItem, type AgentQuotaDto } from "./linksAndStats.ts";

type Source = Pick<HermeshEngine, "getAgentLimits" | "refreshAgentLimits">;
type QuotaWorld = { machines: Pick<MachineDto, "online" | "local">[] };
type Listener = (items: AgentQuotaDto[]) => void;
const intervalMs = 120_000;

export class AgentLimitsController {
  private source: Source | null = null;
  private owner = "";
  private world?: QuotaWorld;
  private active = false;
  private listeners = new Set<Listener>();
  private items: AgentQuotaDto[] = [];
  private timer?: ReturnType<typeof setInterval>;
  private pending?: Promise<void>;
  private nextReset = Infinity;
  private lastAttempt = -Infinity;

  sync(source: Source | null, owner: string, active: boolean, world: QuotaWorld): void {
    const changed = source !== this.source || owner !== this.owner;
    if (changed) {
      this.source = source;
      this.owner = owner;
      this.nextReset = Infinity;
      this.lastAttempt = -Infinity;
      this.pending = undefined;
      this.publish([]);
    }
    if (!changed && this.active === active && this.world === world) return;
    this.world = world;
    this.active = active;
    this.update();
  }

  subscribe(fn: Listener): () => void {
    if (!this.listeners.size) this.update(true);
    this.listeners.add(fn);
    fn(this.items);
    return () => {
      this.listeners.delete(fn);
      if (!this.listeners.size) this.update();
    };
  }

  private update(entering = false): void {
    if (!this.source || !this.active || (!entering && !this.listeners.size)) {
      clearInterval(this.timer);
      this.timer = undefined;
      return;
    }
    this.timer ??= setInterval(() => this.read(), 30_000);
    this.read();
  }

  private read(): void {
    if (!this.source) return;
    const cards = quotaCards(this.source.getAgentLimits());
    const items = cards.map(quotaItem);
    this.publish(items);
    const now = Date.now();
    const reset = now >= this.nextReset;
    this.nextReset = Infinity;
    for (const card of cards) {
      for (const bar of card.bars) {
        if (bar.resetsAtSec > 0) this.nextReset = Math.min(this.nextReset, bar.resetsAtSec * 1000);
      }
    }
    // CheckAgents also discovers agents missing from the initial Watch snapshot.
    if (cards.length === 0 || reset || cards.some((c, i) =>
      items[i].left === null || now - c.observedAtSec * 1000 >= intervalMs)) {
      void this.refresh(false);
    }
  }

  // RPC completion only acknowledges the request. Watch supplies the actual observation.
  refresh(manual: boolean): Promise<void> {
    if (this.pending) return this.pending;
    const now = Date.now();
    if (!this.source || !this.world?.machines.some(m => m.online || m.local) ||
        (!manual && now - this.lastAttempt < intervalMs)) return Promise.resolve();
    this.lastAttempt = now;
    const request = this.source.refreshAgentLimits().catch(() => {
      // Keep the last Watch snapshot and retry after the cooldown.
    }).finally(() => {
      if (this.pending === request) this.pending = undefined;
    });
    this.pending = request;
    return request;
  }

  private publish(items: AgentQuotaDto[]): void {
    if (JSON.stringify(this.items) === JSON.stringify(items)) return;
    this.items = items;
    this.listeners.forEach(fn => fn(items));
  }
}
