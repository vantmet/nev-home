# TODO

## HA Bearer token templates

- [x] Replace the Alloy HA bearer token handling (rendered from the `alloy_ha_bearer` keyring secret via `alloy/config.alloy.tmpl` -> `alloy/config.alloy`); no container env var needed.

- [ ] Replace the Prometheus HA bearer token handling similarly (`prometheus/HA_Bearer.txt.tmpl` -> environment variable).

## Nevctl

- [ ] Update `nevctl` to ensure it's the latest version when it runs

## Media stack

- [X] Resolve Radarr's authentication warning
- [ ] Define a reusable authentication policy for future *arr apps.
- [ ] Configure Radarr indexers and a download client once those services are selected and available.
- [ ] Migrate Jellyfin's application settings to declarative Tofu management, matching Radarr.

## Docker

- [x] Add WUD to the stack for automatic updates.
