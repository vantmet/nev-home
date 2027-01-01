# Radarr downloader VPN compatibility

## Scope

Compare VPN options for a local qBittorrent container whose internet traffic must use a VPN and fail closed. Radarr and Prowlarr should remain outside the VPN route. This is a technical comparison for lawful use, not a provider selection or configuration.

## Findings

### Hotspot Shield through Dashlane

The current Gluetun provider documentation includes Proton VPN and Mullvad, but has no Hotspot Shield provider entry in its [documented provider list](https://github.com/qdm12/gluetun-wiki/tree/latest/setup/providers). This does not prove that Hotspot Shield cannot work with a generic client. However, the official Hotspot Shield and Dashlane support material available during this research did not establish that the existing subscription provides a manual Linux/Docker-compatible WireGuard or OpenVPN profile, credentials, or an equivalent supported integration.

**Conclusion:** Treat Hotspot Shield as unverified for this design. Do not assume its app subscription can be used by a headless Docker tunnel until first-party documentation confirms the manual protocol and credentials. Whether Dashlane's current entitlement includes any such capability also remains unverified.

### Proton VPN

- Proton documents downloadable standard WireGuard configurations for third-party clients, including routers, and allows the user to select a server when generating a profile ([WireGuard configuration guide](https://protonvpn.com/support/wireguard-configurations/)).
- Gluetun documents Proton VPN integration for WireGuard and OpenVPN, country/region/city selection, and Proton's port-forwarding options ([Gluetun Proton VPN guide](https://github.com/qdm12/gluetun-wiki/blob/latest/setup/providers/protonvpn.md)).
- Proton's official port-forwarding guide says it is available on paid plans, requires a P2P server, and can be used with qBittorrent. The forwarded port can change on reconnect, so the client must be kept in sync; Proton documents that the active port can be read from a file in its Linux app, but container automation for this design remains to be determined ([port-forwarding guide](https://protonvpn.com/support/port-forwarding/)).
- Proton's privacy policy states that it does not log VPN traffic, communication content, or VPN session data ([privacy policy](https://protonvpn.com/privacy-policy)). This is the provider's stated policy, not an independent verification in this research.

**Conclusion:** Proton VPN has the strongest verified fit for this particular Docker/qBittorrent design, especially if inbound BitTorrent port forwarding is a desired feature. It requires an eligible paid plan for port forwarding, and dynamic port synchronization adds operational work.

### Mullvad

- Gluetun documents Mullvad integration through WireGuard configuration, with country and city selection ([Gluetun Mullvad guide](https://github.com/qdm12/gluetun-wiki/blob/latest/setup/providers/mullvad.md)).
- Mullvad's live server page listed servers in 50 countries when checked ([server list](https://mullvad.net/en/servers)); that supports a non-home-country exit in principle, but a specific country's current availability and reliability must be checked at selection time.
- Mullvad's policy says it does not retain activity logs and explains the account/payment information it does process ([no-logging policy](https://mullvad.net/en/help/no-logging-data-policy/)). This is the provider's stated policy, not an independent verification in this research.
- No Mullvad-specific port-forwarding capability was verified for this design. Do not assume it offers the same inbound-peer feature as Proton.

**Conclusion:** Mullvad is a documented WireGuard/Gluetun alternative with broad country choice and a clear published logging policy. Its method-specific fit is less fully established here because no port-forwarding capability was verified.

## Routing design implications

Gluetun's firewall documentation says its default firewall acts as a kill switch: outbound traffic is restricted to the VPN interface and server endpoint, and traffic is blocked when the VPN connection goes down ([firewall FAQ](https://github.com/qdm12/gluetun-wiki/blob/latest/faq/firewall.md)). Gluetun also documents attaching another container to its network namespace with `network_mode: "service:gluetun"` ([container connection guide](https://github.com/qdm12/gluetun-wiki/blob/latest/setup/connect-a-container-to-gluetun.md)).

For downloader-only routing, qBittorrent alone should share Gluetun's network namespace. Radarr and Prowlarr should use their normal Docker networking. Any qBittorrent Web UI access or local-subnet exception should be narrowly scoped; Gluetun's firewall options document the available inbound-port and outbound-subnet exceptions ([firewall options](https://github.com/qdm12/gluetun-wiki/blob/latest/setup/options/firewall.md)). These exceptions must not create a general non-VPN internet route.

A VPN changes which network operator can observe traffic. WireGuard encrypts tunnel packets between peers ([protocol overview](https://www.wireguard.com/protocol/)), reducing what the ISP can see about traffic carried inside the tunnel, while the ISP can still observe the VPN endpoint and connection metadata. The VPN provider becomes the network operator receiving the tunneled traffic; provider logging policies and trust therefore matter. A VPN does not make traffic anonymous, and the provider's privacy statements should be treated as claims to evaluate rather than technical guarantees.

## Decision input for issue #26

1. **Proton VPN** is the best-evidenced choice if port forwarding for qBittorrent is valuable and an eligible paid plan is acceptable; dynamic port synchronization remains a design cost.
2. **Mullvad** is a viable documented WireGuard/Gluetun alternative if inbound port forwarding is not required or is otherwise resolved.
3. **Hotspot Shield through Dashlane** should remain conditional until first-party materials confirm a manual Docker-compatible configuration and its applicable account entitlement.

No account access, purchase, or configuration was performed. Provider terms, current plan eligibility, and specific exit-country availability should be rechecked before a later implementation.
