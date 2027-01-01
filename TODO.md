# TODO

## Home Assistant metrics token

- [x] Use one `homeassistant_metrics_bearer` keyring secret for Alloy and Prometheus, rendered into consumer-specific files; Alloy uses `bearer_token_file` and Prometheus uses `credentials_file`, with no token in container environment or OpenTofu state.
- [x] Deploy and verify both Home Assistant scrapes, then delete the legacy `prometheus_ha_bearer` and `alloy_ha_bearer` keyring entries.
- [ ] Serve Home Assistant metrics over HTTPS with an ACME-issued certificate, then switch Alloy and Prometheus off plaintext HTTP.

## Nevctl

- [ ] Update `nevctl` to ensure it's the latest version when it runs

## Media stack

- [X] Resolve Radarr's authentication warning
- [ ] Define a reusable authentication policy for future *arr apps.
- [ ] Configure Radarr indexers and a download client once those services are selected and available.
- [ ] Migrate Jellyfin's application settings to declarative Tofu management, matching Radarr.
- [ ] Investigate collecting media-stack metrics for Grafana once the stack is in place.

## Docker

- [x] Add WUD to the stack for automatic updates.
