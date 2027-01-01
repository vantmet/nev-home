# Radarr Download Method Research

Context: [Compare local BitTorrent and Usenet clients for Radarr](https://github.com/vantmet/nev-home/issues/22). Research captured 2027-01-01. This compares software and integration facts for authorized sources; it does not select a method or client.

## Findings

### Supported clients and indexer paths

- Radarr and Prowlarr both list qBittorrent and SABnzbd as supported download clients. Radarr also lists NZBGet, but qBittorrent and SABnzbd provide representative options for the two methods under consideration. ([Radarr supported clients](https://wiki.servarr.com/radarr/supported#download-clients), [Prowlarr supported clients](https://wiki.servarr.com/prowlarr/supported#download-clients))
- Prowlarr's Applications feature syncs indexers into Radarr according to indexer capabilities/categories. `Full Sync` lets Prowlarr overwrite the indexer settings it manages in Radarr. Prowlarr has a separate Download Clients section marked for “Prowlarr Searches”; the Radarr app integration does not remove the need to configure Radarr's own download client. ([Prowlarr quick start](https://wiki.servarr.com/prowlarr/quick-start-guide), [Prowlarr settings](https://wiki.servarr.com/prowlarr/settings#applications), [Prowlarr download clients](https://wiki.servarr.com/prowlarr/settings#download-clients))
- For Usenet, Radarr documents Newznab as a standard API used by many Usenet indexers and notes that API access requires an API key. For torrents, Radarr documents Torznab and notes that it is primarily supported through Prowlarr or Jackett. Prowlarr's quick start supports generic Newznab and Torznab entries and describes indexer-specific credentials such as API keys, RSS keys, cookies, or login details. ([Radarr supported indexers](https://wiki.servarr.com/radarr/supported#indexers), [Prowlarr quick start](https://wiki.servarr.com/prowlarr/quick-start-guide))
- Prowlarr supports torrent indexer seed-ratio and seed-time settings. These are source-specific policies to decide only after the authorized indexer and method are known. ([Prowlarr quick start](https://wiki.servarr.com/prowlarr/quick-start-guide))

### Storage and Docker layout

- Servarr's Docker guide recommends consistent paths across containers and a shared volume for downloads and the media library; keeping both on one filesystem makes hardlinks and instant moves possible. ([Servarr Docker guide](https://wiki.servarr.com/docker-guide#the-best-docker-setup))
- This repository already mounts `local.storage_root` at `/data` in Radarr and enables `copy_using_hardlinks`. A selected client should use the same host storage and `/data` container path to preserve the established import behavior. ([Radarr module](https://github.com/vantmet/nev-home/blob/main/modules/arr/radarr.tf), [Radarr README](https://github.com/vantmet/nev-home/blob/main/README.md#radarr-configuration))

### Declarative management evidence

- The repository pins `devopsarr/radarr` at version `2.6.0`. Its versioned provider documentation includes qBittorrent and SABnzbd download-client resources and Newznab and Torznab indexer resources. Credential fields such as qBittorrent password and SABnzbd API key are marked sensitive. ([repository provider pin](https://github.com/vantmet/nev-home/blob/main/main.tf), [qBittorrent resource, v2.6.0](https://github.com/devopsarr/terraform-provider-radarr/blob/v2.6.0/docs/resources/download_client_qbittorrent.md), [SABnzbd resource, v2.6.0](https://github.com/devopsarr/terraform-provider-radarr/blob/v2.6.0/docs/resources/download_client_sabnzbd.md), [Newznab resource, v2.6.0](https://github.com/devopsarr/terraform-provider-radarr/blob/v2.6.0/docs/resources/indexer_newznab.md), [Torznab resource, v2.6.0](https://github.com/devopsarr/terraform-provider-radarr/blob/v2.6.0/docs/resources/indexer_torznab.md))
- The Prowlarr provider documentation includes a Radarr application resource, a generic indexer resource with `usenet` and `torrent` protocol values, and qBittorrent/SABnzbd client resources. The current repository does not yet configure or pin a Prowlarr provider. Compatibility should be checked when that provider is selected. ([Radarr application resource](https://github.com/devopsarr/terraform-provider-prowlarr/blob/main/docs/resources/application_radarr.md), [generic indexer resource](https://github.com/devopsarr/terraform-provider-prowlarr/blob/main/docs/resources/indexer.md), [qBittorrent resource](https://github.com/devopsarr/terraform-provider-prowlarr/blob/main/docs/resources/download_client_qbittorrent.md), [SABnzbd resource](https://github.com/devopsarr/terraform-provider-prowlarr/blob/main/docs/resources/download_client_sabnzbd.md))

## Comparison for the pending decision

| Candidate | Directly documented integration | Distinct setup facts | Evidence-based simplicity conclusion |
|---|---|---|---|
| BitTorrent with qBittorrent | qBittorrent is supported by Radarr and Prowlarr; the Radarr provider has a qBittorrent resource. | Use a compatible authorized torrent indexer through Prowlarr; indexer seed-ratio/time policies may matter. | Feasible, but the reviewed docs do not establish a simplicity advantage over Usenet. |
| Usenet with SABnzbd | SABnzbd is supported by Radarr and Prowlarr; the Radarr provider has a SABnzbd resource. | Use a Newznab-compatible authorized indexer; API-key configuration is documented. | Feasible, but the reviewed docs do not establish a simplicity advantage over BitTorrent. |

Both representative paths have native Radarr integration, Prowlarr support, and documented OpenTofu provider resources. The existing `/data` layout works as a common storage contract for either. The deciding facts not established here are the user's available/authorized services and the method-specific VPN fit. In particular, this research did not verify VPN port-forwarding requirements or a fail-closed Docker topology; those belong to the separate VPN research and decision tickets.

## Sources

- [Radarr supported clients and indexers](https://wiki.servarr.com/radarr/supported)
- [Radarr settings](https://wiki.servarr.com/radarr/settings)
- [Prowlarr quick start](https://wiki.servarr.com/prowlarr/quick-start-guide)
- [Prowlarr settings](https://wiki.servarr.com/prowlarr/settings)
- [Servarr Docker guide](https://wiki.servarr.com/docker-guide)
- [Radarr provider resources at v2.6.0](https://github.com/devopsarr/terraform-provider-radarr/tree/v2.6.0/docs/resources)
- [Prowlarr provider resources](https://github.com/devopsarr/terraform-provider-prowlarr/tree/main/docs/resources)
