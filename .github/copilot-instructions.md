# Repository Overview

This repository uses OpenTofu to manage a local MikroTik RouterOS router and Docker-based observability/media services.

- Run OpenTofu through `./nevctl`, not directly, so `nevctl.yaml` can hydrate keyring-backed templates and clean ephemeral secrets.
- The root configuration composes `modules/mikrotik`, `modules/grafana`, and `modules/arr`.
- `main.tf` owns the RouterOS provider and passes router credentials and SNMP values into the MikroTik module.
- `imports.tf` contains existing RouterOS resource import addresses. When changing an imported resource, preserve its Terraform address and import ID unless the migration is intentional.
- `terraform.tfvars.tmpl` is the only source for local secrets; `terraform.tfvars` is generated and ephemeral.

# Building and Running

From the repository root:

```bash
# Build the repository CLI
cd tools/nevctl
go build -o ../../nevctl ./cmd/nevctl
cd ../..

# Initialize, plan, apply, or destroy through the secret-hydrating wrapper
./nevctl init
./nevctl plan
./nevctl apply
./nevctl destroy

# Forward arbitrary OpenTofu commands
./nevctl tofu state list

# Render or clean generated configuration without running OpenTofu
./nevctl render
./nevctl clean --ephemeral-only
./nevctl clean
```

`nevctl` discovers `nevctl.yaml` in the current directory or a parent directory. `TOFU_BIN` overrides `tofu_binary`, and `-c`/`--config` or `-s`/`--service` can override config discovery and keyring namespace.

# Tests and Validation

Run all Go tests from `tools/nevctl`:

```bash
cd tools/nevctl
go test ./...
```

Run one test or one package:

```bash
cd tools/nevctl
go test ./src/template -run TestTemplateRender
go test ./src/keyring -run TestSystemKeyring
```

Format and validate OpenTofu from the repository root:

```bash
tofu fmt -recursive
tofu fmt -check -recursive
./nevctl init
./nevctl tofu validate
./nevctl plan
```

Use `./nevctl plan` for a real change review because it hydrates templates and the keyring.

# Architecture and Data Flow

The CLI is a small Cobra application with three implementation layers:

- `tools/nevctl/cmd/nevctl/main.go`: command definitions and argument forwarding.
- `tools/nevctl/src/config`: finds `nevctl.yaml`, resolves template paths relative to the config directory, and applies binary/keyring overrides.
- `tools/nevctl/src/keyring`: DBus/libsecret access for `nev-home` secrets.
- `tools/nevctl/src/template`: evaluates `*.tmpl` files and manages active destinations.
- `tools/nevctl/src/runner`: hydrates all templates, runs OpenTofu with signal forwarding, and removes ephemeral destinations after every exit.

Template mappings live in `nevctl.yaml`. Template sources use Go `text/template` functions:

- `{{ secret "key" }}` reads a keyring value.
- `{{ secret "key" | quote }}` or `squote` escapes a value.
- `{{ defaultVal "fallback" (secret "key") }}` supplies a fallback.
- `{{ env "NAME" }}` reads an environment variable.
- `{{ b64enc "value" }}` and `{{ b64dec "encoded" }}` encode data.

Rendering fails before writing when required secrets are missing. Persistent destinations remain on disk; only mappings marked `ephemeral: true` are cleaned after a wrapped OpenTofu run.

# Secrets and Generated Files

The keyring service is `nev-home`. Do not commit secrets or generated secrets-bearing files.

Manage secrets with:

```bash
./nevctl secret set <key>
./nevctl secret get <key>
./nevctl secret list
./nevctl secret delete <key>
```

Edit template sources under `*.tmpl`, not rendered files such as `terraform.tfvars`, `telegraf/telegraf.conf`, `alloy/config.alloy`, `prometheus/HA_Bearer.txt`, or Grafana provisioning and secret files. The `.gitignore` is also configured to exclude active rendered configuration and state files.

# Module Conventions

- RouterOS resources use the `terraform-routeros/routeros` provider and RouterOS-specific data types. Module variables that contain credentials must remain marked `sensitive`.
- Network resources are split by concern: `bridge.tf`, `vlan.tf`, `ip-addresses.tf`, `dhcp-server.tf`, `certificates.tf`, and `snmp.tf`.
- Docker services in `modules/grafana` share the `tig` Docker network; Telegraf writes to InfluxDB, Alloy forwards logs and metrics to Loki/Prometheus, and Grafana queries those data sources.
- Docker containers and volumes use explicit `networks_advanced`, `ports`, and `volumes` blocks; preserve existing names and mounted paths unless a migration updates all references.
- Static DHCP leases and bridge ports use `for_each` maps keyed by device or interface name. Update matching entries in `imports.tf` when a keyed resource is renamed or added.
- For new configuration templates, add a mapping to `nevctl.yaml` and mark `ephemeral: true` only for secrets that must be removed after an OpenTofu invocation.
