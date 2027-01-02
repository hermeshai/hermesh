import { L, MachineDto } from '../gen/hermesh_sdk';
import { AppStore, createRouteEntry } from '../model/AppModel';

export function machineSupportsRemoteDesktop(m: MachineDto): boolean {
  return !m.local && (m.screenAvailable || m.screenWay.length > 0 || m.screenOff || m.screenError.length > 0);
}

export function launchRemoteDesktopForMachine(m: MachineDto): void {
  if (m.local || !m.online) return;
  if (m.screenOff) {
    AppStore.instance.showToast(
      L('Remote Desktop is turned off on “%@”. Turn it on in Environment Settings.', m.name)
    );
    return;
  }
  if (m.screenError === 'consent') {
    AppStore.instance.showToast(
      L(
        '“%@” is waiting for desktop permission at its screen (or run “hermeshd screen allow”).',
        m.name
      )
    );
    return;
  }
  AppStore.instance.openRemoteDesktopWithAuth(
    m.machineId,
    m.name,
    m.platform.toLowerCase().startsWith('linux')
  );
}

@Builder
export function MachineMenuItems(m: MachineDto, settings: boolean, diagnostics: boolean) {
  Menu() {
    if (m.online && machineSupportsRemoteDesktop(m)) {
      MenuItem({ content: L('Remote Desktop') })
        .onClick(() => { launchRemoteDesktopForMachine(m); })
    } else if (!m.local && !m.online) {
      MenuItem({ content: L('Remote Desktop'), labelInfo: L('Offline') }).enabled(false)
    }
    MenuItem({ content: L('New Session on %@', m.name) })
      .onClick(() => { AppStore.instance.openRoot('NewSession', m.machineId); })
    if (settings) {
      MenuItem({ content: L('Environment Settings') })
        .onClick(() => {
          AppStore.instance.drawerOpen = false;
          AppStore.instance.pushRoute(createRouteEntry('Machine', m.machineId, m.machineId));
        })
    }
    if (diagnostics) {
      MenuItem({ content: L('Connection Diagnostics') })
        .onClick(() => {
          AppStore.instance.pushMainRoute(createRouteEntry('NetworkDiagnostics', m.machineId, m.machineId));
        })
    }
  }
}
