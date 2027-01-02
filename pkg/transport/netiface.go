package transport

import (
	"net"
	"strings"
)

// UsableInterface reports whether a network interface can carry peer or
// internet traffic. It excludes Apple peer-to-peer/internal radios,
// hypervisor/container bridges, carrier IPsec tunnels (ipsec*), secondary iOS
// cellular bearers (pdp_ip1..N, used for IMS/carrier control), and
// HarmonyOS/Android non-internet virtual/softbus/IMS/CLAT interfaces
// (p2p*, chba*, hml*, dummy*, rmnet_ims*, r_rmnet_ims*, v4-*, clat*).
// Real Wi-Fi (en*, wlan*, wifi_eth), wired (eth*), primary cellular (pdp_ip0,
// rmnet*, rmnet_data*, ccmni*), and VPN (tun*, utun*) interfaces stay allowed.
func UsableInterface(name string) bool {
	for _, prefix := range []string{
		"awdl", "llw", "anpi", "anri", "ap", "nan", "gif", "stf", "ipsec",
		"bridge", "vnic", "vmnet", "vboxnet", "vmenet", "virbr", "docker",
		"p2p", "chba", "hml", "dummy", "rmnet_ims", "r_rmnet_ims", "v4-", "clat",
	} {
		if strings.HasPrefix(name, prefix) {
			return false
		}
	}
	if strings.HasPrefix(name, "pdp_ip") && name != "pdp_ip0" {
		return false
	}
	return true
}

// UsableInterfaceIP reports whether an interface IP can be used for peer or
// ICE traffic. It excludes link-local addresses, RFC 2544 benchmark / Surge
// Fake-IP space (198.18.0.0/15), and IPv6 Unique Local Addresses (fc00::/7).
func UsableInterfaceIP(ip net.IP) bool {
	if len(ip) == 0 || ip.IsLinkLocalUnicast() || ip.IsLinkLocalMulticast() {
		return false
	}
	if v4 := ip.To4(); v4 != nil {
		if v4[0] == 198 && (v4[1] == 18 || v4[1] == 19) {
			return false
		}
		return true
	}
	return !ip.IsPrivate()
}
