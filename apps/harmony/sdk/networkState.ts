// HarmonyOS network signature & lifecycle transition state machine (1:1 parity
// with iOS AppModel.swift networkSignature/networkChanged/flushNetworkChange).

export const HARMONY_BEARER_CELLULAR = 0;
export const HARMONY_BEARER_WIFI = 1;
export const HARMONY_BEARER_BLUETOOTH = 2;
export const HARMONY_BEARER_ETHERNET = 3;
export const HARMONY_BEARER_VPN = 4;

export const HARMONY_NET_CAP_INTERNET = 12;
export const HARMONY_NET_CAP_VALIDATED = 16;
export const HARMONY_NET_CAP_PORTAL = 17;

export type NetworkTransitionAction = "none" | "networkChanged" | "pathChanged";

export interface NetworkTransitionResult {
  networkKind: string;
  cellularOnly: boolean;
  action: NetworkTransitionAction;
  wakeHerRetries: boolean;
}

/**
 * Derives a canonical network signature ("wifi", "cell", "wifi+cell", "wired",
 * "wifi+other", etc.) from HarmonyOS NetCapabilities, or null when offline or
 * non-internet / unvalidated captive portal.
 */
export function networkSignatureFromCapabilities(
  bearerTypes?: readonly number[] | null,
  networkCap?: readonly number[] | null,
): string | null {
  if (!bearerTypes || bearerTypes.length === 0) {
    return null;
  }
  if (networkCap && networkCap.length > 0) {
    const hasValidated = networkCap.includes(HARMONY_NET_CAP_VALIDATED);
    const hasInternet = networkCap.includes(HARMONY_NET_CAP_INTERNET);
    const hasPortal = networkCap.includes(HARMONY_NET_CAP_PORTAL);
    if (!hasValidated && (!hasInternet || hasPortal)) {
      return null;
    }
  }

  let hasWifi = false;
  let hasCell = false;
  let hasWired = false;
  let hasOther = false;
  for (let i = 0; i < bearerTypes.length; i++) {
    const b = bearerTypes[i];
    if (b === HARMONY_BEARER_WIFI) {
      hasWifi = true;
    } else if (b === HARMONY_BEARER_CELLULAR) {
      hasCell = true;
    } else if (b === HARMONY_BEARER_ETHERNET) {
      hasWired = true;
    } else {
      hasOther = true;
    }
  }

  const parts: string[] = [];
  if (hasWifi) parts.push("wifi");
  if (hasCell) parts.push("cell");
  if (hasWired) parts.push("wired");
  if (hasOther) parts.push("other");
  return parts.length > 0 ? parts.join("+") : null;
}

/**
 * Matches iOS AppModel.swift:813-815 and Android AppModel.kt:729:
 * cellular-only is true only when cellular is present without Wi-Fi or wired.
 */
export function isCellularOnlySignature(sig: string | null): boolean {
  if (!sig) {
    return false;
  }
  const parts = sig.split("+");
  return parts.includes("cell") && !parts.includes("wifi") && !parts.includes("wired");
}

/**
 * Tracks network signature transitions across foreground/background states so:
 *  - Cold boot seeds cellularOnly & signature immediately without redundant reconnects
 *  - Offline boot sets networkPending so first connectivity wakes Go backoff
 *  - Background switches defer reconnect until foreground (networkPending)
 *  - Same-signature link property updates trigger pathChanged (idempotent if IPs unchanged)
 *  - Bearer switches (Wi-Fi <-> 5G) trigger networkChanged + Her retry wake
 */
export class NetworkMonitorTracker {
  networkKind: string = "";
  networkSeen: string | null = null;
  networkPending: boolean = false;

  seedInitial(sig: string | null): NetworkTransitionResult {
    this.networkKind = sig ?? "offline";
    if (sig !== null) {
      this.networkSeen = sig;
      this.networkPending = false;
    } else {
      this.networkPending = true;
    }
    return {
      networkKind: this.networkKind,
      cellularOnly: isCellularOnlySignature(sig),
      action: "none",
      wakeHerRetries: false,
    };
  }

  onSignature(
    sig: string | null,
    active: boolean,
    ready: boolean,
    isLinkPropsOrNewNetId: boolean = false,
  ): NetworkTransitionResult {
    this.networkKind = sig ?? "offline";
    const cellularOnly = isCellularOnlySignature(sig);
    if (sig === null) {
      if (this.networkSeen !== null) {
        this.networkPending = true;
      }
      return {
        networkKind: this.networkKind,
        cellularOnly,
        action: "none",
        wakeHerRetries: false,
      };
    }

    const before = this.networkSeen;
    if (before === null) {
      this.networkSeen = sig;
      if (this.networkPending) {
        if (!active || !ready) {
          return {
            networkKind: this.networkKind,
            cellularOnly,
            action: "none",
            wakeHerRetries: false,
          };
        }
        this.networkPending = false;
        return {
          networkKind: this.networkKind,
          cellularOnly,
          action: "networkChanged",
          wakeHerRetries: true,
        };
      }
      return {
        networkKind: this.networkKind,
        cellularOnly,
        action: "none",
        wakeHerRetries: false,
      };
    }

    const changed = before !== sig || this.networkPending;
    this.networkSeen = sig;
    if (!active || !ready) {
      if (changed) {
        this.networkPending = true;
      }
      return {
        networkKind: this.networkKind,
        cellularOnly,
        action: "none",
        wakeHerRetries: false,
      };
    }
    this.networkPending = false;
    if (changed) {
      return {
        networkKind: this.networkKind,
        cellularOnly,
        action: "networkChanged",
        wakeHerRetries: true,
      };
    }
    return {
      networkKind: this.networkKind,
      cellularOnly,
      action: isLinkPropsOrNewNetId ? "pathChanged" : "none",
      wakeHerRetries: false,
    };
  }

  onForegroundReconcile(currentSig: string | null, ready: boolean): NetworkTransitionResult {
    this.networkKind = currentSig ?? "offline";
    const cellularOnly = isCellularOnlySignature(currentSig);
    if (currentSig === null) {
      if (this.networkSeen !== null) {
        this.networkPending = true;
      }
      return {
        networkKind: this.networkKind,
        cellularOnly,
        action: "none",
        wakeHerRetries: false,
      };
    }
    const before = this.networkSeen;
    const changed = (before !== null && before !== currentSig) || this.networkPending;
    this.networkSeen = currentSig;
    if (!ready) {
      if (changed) {
        this.networkPending = true;
      }
      return {
        networkKind: this.networkKind,
        cellularOnly,
        action: "none",
        wakeHerRetries: false,
      };
    }
    if (changed) {
      this.networkPending = false;
      return {
        networkKind: this.networkKind,
        cellularOnly,
        action: "networkChanged",
        wakeHerRetries: true,
      };
    }
    return {
      networkKind: this.networkKind,
      cellularOnly,
      action: "none",
      wakeHerRetries: false,
    };
  }

  flushPending(active: boolean, ready: boolean): boolean {
    if (!active || !ready || !this.networkPending) {
      return false;
    }
    this.networkPending = false;
    return true;
  }
}
