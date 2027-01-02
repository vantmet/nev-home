# nev-home

Infrastructure as Code for managing a local MikroTik RouterOS router and observability stack (Grafana, Prometheus, InfluxDB, Telegraf, Loki, Alloy).

Instead of running raw OpenTofu or Terraform directly, this repository uses **`nevctl`** — a dedicated Go command-and-control CLI that integrates with the Linux system keyring to dynamically hydrate configuration templates before invoking OpenTofu. Sensitive credentials are kept in the OS keyring and never committed to git.

---

## Prerequisites

- **OpenTofu** (recommended `>= 1.6`, verify with `tofu version`) or Terraform.
- **Go** (`>= 1.22`, verify with `go version`) to build the `nevctl` CLI.
- **Linux Keyring / Secret Service** (`gnome-keyring`, `libsecret`, or any DBus Secret Service provider) for secure credential storage.
- **Docker** or **Podman** for running the observability stack containers.
- **Network connectivity** to the RouterOS device (defaults to `https://nev-core-01.local`). Ensure DNS or `/etc/hosts` resolves the hostname.
- **RouterOS user**: A user (default `tfuser`) with sufficient privileges to manage interfaces, IP addresses, DHCP, certificates, and SNMP.

---

## Building `nevctl`

The `nevctl` source code lives in [`tools/nevctl`](tools/nevctl).

To compile the binary in the repository root:

```bash
cd tools/nevctl
go build -o ../../nevctl ./cmd/nevctl
cd ../..
```

*(Optional)* You can also install `nevctl` into your `$GOPATH/bin` or user PATH:

```bash
cd tools/nevctl
go install ./cmd/nevctl
```

---

## Initial Secret Setup

Rather than writing plaintext passwords into a `.tfvars` file, credentials are saved securely in the Linux system keyring under the service namespace `nev-home`.

Run `nevctl secret set` for each required secret. If you omit the value argument, you will be prompted securely for masked input:

```bash
# RouterOS credentials
./nevctl secret set tfuserpass

# SNMP credentials
./nevctl secret set snmp_authentication_password
./nevctl secret set snmp_encryption_password

# Grafana & Monitoring
./nevctl secret set graf_admin
./nevctl secret set influxdb_token

# Radarr API key
openssl rand -hex 32 | ./nevctl secret set radarr_api_key

# Radarr Forms login password
./nevctl secret set radarr_auth_password

# Home Assistant metrics token (shared by Alloy and Prometheus)
./nevctl secret set homeassistant_metrics_bearer
```

To view all configured secrets in the keyring for this service:

```bash
./nevctl secret list
```

To retrieve or delete a secret:

```bash
./nevctl secret get tfuserpass
./nevctl secret delete old_key
```

---

## Running OpenTofu via `nevctl`

`nevctl` wraps common OpenTofu commands with automated secret hydration and cleanup:

### 1. Initialize
```bash
./nevctl init
```

### 2. Review Planned Changes
```bash
./nevctl plan
```
You can pass standard OpenTofu flags:
```bash
./nevctl plan -out=tfplan
```

### 3. Apply Changes
```bash
./nevctl apply
```

### 4. Destroy Resources
```bash
./nevctl destroy
```

### 5. Arbitrary Pass-Through Commands
To execute any other OpenTofu command with hydrated secrets:
```bash
./nevctl tofu state list
./nevctl tofu show
```

---

## Arr Module

The [`modules/arr`](modules/arr) Terraform module owns the local media stack. It creates the shared `media_network` Docker network and deploys services that use `/mnt/storage/data` for media, with `/opt/media-configs` for persistent application configuration.

```mermaid
flowchart LR
    subgraph arr["Arr media stack"]
        radarr["Radarr<br/>radarr"]
        jellyfin["Jellyfin<br/>jellyfin"]
    end

    hostStorage["/mnt/storage/data"]
    hostConfig["/opt/media-configs"]

    radarr <-->|"media_network"| jellyfin
    hostStorage -->|"mount: /data"| radarr
    hostStorage -->|"mount: /data/media"| jellyfin
    hostConfig -->|"Radarr: /config"| radarr
    hostConfig -->|"Jellyfin: /config"| jellyfin
```

**Deployed components:**

| Container | Host port | Shared storage | Role |
| --- | --- | --- | --- |
| Radarr (`radarr`) | `7878` | `/mnt/storage/data` at `/data` | Manages the movie library and exposes `/data/media/movies` as its root folder. |
| Jellyfin (`jellyfin`) | `8096` | `/mnt/storage/data/media` at `/data/media` | Provides playback for the shared media library and uses `/dev/dri` for hardware transcoding where available. |

Both containers use PUID `1000`, PGID `1000`, and timezone `Europe/London`. Radarr and Jellyfin share both the Docker network and the `/mnt/storage/data/media` library path, so downloads and resulting media remain on one filesystem and can use hardlink imports. Jellyfin does not directly depend on Radarr API state; it reads the resulting media files.

When a service is added to this module, update this section and the diagram with the container name, host port, network membership, persistent config path, storage mounts, and its interaction with the existing services. Also add any container name that WUD should monitor to the `WUD_WATCHER_LOCAL_INCLUDE` regex in [`modules/wud/wud.tf`](modules/wud/wud.tf).

### Radarr Configuration

Radarr mounts `/mnt/storage/data` at `/data`, with `/data/media/movies` as its movie root folder. The shared mount keeps downloads and movie files on one filesystem for hardlink imports.

The `radarr_api_key` keyring secret is used both by the Radarr provider and by the container's initial configuration. `nevctl` renders it to the ignored `radarr/api_key.txt` file with mode `0600`; the file is mounted read-only into Radarr.

Radarr's Forms login is managed declaratively with the existing username `nevynxxx` and the `radarr_auth_password` keyring secret. The password is also stored in local OpenTofu state; marking it sensitive redacts CLI output but does not encrypt state.

On `./nevctl apply`, `nevctl` first applies the configured Radarr container target and waits for its health check, then runs the requested apply. Templates are rendered once and kept available through both stages. This lets a normal apply create Radarr before its API-backed settings are managed. An initial `./nevctl plan` still requires Radarr to be running.

The normal apply adopts Radarr's built-in `Ultra-HD` quality profile and current media-management settings, enables hardlink imports, and registers `/data/media/movies`. Import the existing movie library through Radarr; individual movie records are intentionally not managed in Tofu.

---

## How It Works: Templating & Lifecycle

Template mappings and behavior are configured in [`nevctl.yaml`](nevctl.yaml):

```yaml
service: nev-home
tofu_binary: tofu
apply_bootstrap_targets:
  - module.arr.docker_container.radarr

templates:
  - source: terraform.tfvars.tmpl
    dest: terraform.tfvars
    ephemeral: true

  - source: telegraf/telegraf.conf.tmpl
    dest: telegraf/telegraf.conf
    ephemeral: false

  - source: alloy/config.alloy.tmpl
    dest: alloy/config.alloy
    ephemeral: false

  - source: alloy/HA_Bearer.txt.tmpl
    dest: alloy/HA_Bearer.txt
    ephemeral: false

  - source: prometheus/HA_Bearer.txt.tmpl
    dest: prometheus/HA_Bearer.txt
    ephemeral: false
```

### Execution Lifecycle:
1. **Hydrate:** Prior to running OpenTofu, `nevctl` reads the committed `*.tmpl` files, looks up required credentials in the system keyring, and writes active files with `0644` permissions by default. A template mapping can override the mode; for example, the Radarr API key is written with `0600` permissions.
   * If any secret required by a template is missing from the keyring, `nevctl` fails fast and lists all missing keys.
2. **Execute:** `nevctl` runs the configured apply bootstrap before the requested apply and forwards OS signals (`SIGINT`/`SIGTERM`) to the active OpenTofu process.
3. **Clean:** 
   * **Ephemeral files** (like `terraform.tfvars`) are wiped immediately from disk upon exit in a deferred handler—even if OpenTofu fails or is interrupted.
   * **Persistent files** (like `telegraf.conf` or bearer tokens mounted by Docker containers) remain on disk so running containers continue functioning across restarts.

### Home Assistant Metrics Token

Both monitoring clients use the `homeassistant_metrics_bearer` keyring secret. `nevctl` renders a consumer-specific token file under each client's existing configuration directory:

- **Alloy**: `alloy/config.alloy.tmpl` points `bearer_token_file` at `/etc/alloy/HA_Bearer.txt`; the token file is rendered from `alloy/HA_Bearer.txt.tmpl`.
- **Prometheus**: `prometheus/prometheus.yml` uses `credentials_file` at `/etc/prometheus/HA_Bearer.txt`; the token file is rendered from `prometheus/HA_Bearer.txt.tmpl`.

The files remain beneath the owner-only home directory and are mounted only into their intended containers through existing config mounts. Alloy's config mount is read-only. Prometheus's config mount remains read-write, but its `nobody` process can only read the host-owned token file. This avoids putting the token in container environment variables or OpenTofu state, and avoids adding Docker mounts that would replace Prometheus and risk its metrics volume.

Home Assistant currently serves this endpoint over HTTP, so the bearer token is unencrypted in transit on the local network. HTTPS with an ACME-issued certificate is a follow-up; see `TODO.md`.

### Manual Render & Clean Commands

You can manually manage rendered files at any time:

```bash
# Render all templates without executing OpenTofu
./nevctl render

# Remove only ephemeral files (e.g. terraform.tfvars)
./nevctl clean --ephemeral-only

# Remove all rendered configuration files from disk
./nevctl clean
```

---

## Grafana Stack

The Grafana-based observability stack deployed by the [`modules/grafana`](modules/grafana) Terraform module runs as Docker containers on the `tig` bridge network. The diagram below shows the deployed components and how they connect to each other:

```mermaid
flowchart LR
    subgraph stack["Observability stack"]
        grafana["Grafana<br/>grafana"]
        prometheus["Prometheus<br/>prometheus"]
        loki["Loki<br/>loki"]
        alloy["Alloy<br/>alloy"]
        telegraf["Telegraf<br/>telegraf"]
        influxdb["InfluxDB<br/>influxdb"]
        rsyslog["rsyslog<br/>rsyslog"]
    end

    router["MikroTik RouterOS<br/>nev-core-01"]
    homeassistant["Home Assistant<br/>192.168.1.21:8123"]

    grafana -->|"query datasource"| prometheus
    grafana -->|"query datasource"| loki
    grafana -->|"query datasource"| influxdb

    rsyslog -->|"syslog TCP/UDP"| alloy
    alloy -->|"log push"| loki
    alloy -->|"metrics remote write"| prometheus
    alloy -->|"scrape metrics"| prometheus
    prometheus -->|"scrape"| loki
    telegraf -->|"write to InfluxDB"| influxdb

    router -->|"SNMPv3"| telegraf
    router -->|"remote syslog"| rsyslog
    homeassistant -->|"scrape metrics"| alloy
```

**Deployed components:**

- **Grafana** (`grafana`, host port `3000`) — the UI layer; queries the Prometheus, Loki, and InfluxDB datasources.
- **Prometheus** (`prometheus`, host port `9090`) — scrapes Loki and Home Assistant, and receives metrics from Alloy via remote write.
- **Loki** (`loki`, host port `3100`) — receives log entries pushed by Alloy.
- **Alloy** (`alloy`, ports `12345`/`12346`/`12347`) — discovers Docker containers, collects logs for Loki and scrapes metrics for Prometheus.
- **Telegraf** (`telegraf`, host port `8125`) — SNMP collector that writes to InfluxDB.
- **InfluxDB** (`influxdb`, host port `8086`) — time-series database receiving from Telegraf.
- **rsyslog** (`rsyslog`, host port `10514`) — syslog receiver forwarding to Alloy.

Grafana keeps its instance state in the `grafana_config` volume mounted at `/var/lib/grafana`. Its Prometheus, Loki, and InfluxDB data sources are provisioned from `grafana/provisioning/datasources/datasources.yaml.tmpl`; `graf_admin` and `influxdb_token` are rendered from the `nevctl` keyring into ignored files.

---

## Troubleshooting

- **Keyring unlocked/headless session:** If using `nevctl` in a headless SSH or pure TTY session, ensure your keyring daemon is running and unlocked:
  ```bash
  export $(echo -n "" | gnome-keyring-daemon --start --unlock --components=secrets)
  ```
- **RouterOS Connectivity:** If OpenTofu fails to connect to the router, verify DNS and TLS reachability:
  ```bash
  curl -vk https://nev-core-01.local
  ```
- **Custom OpenTofu Binary:** If OpenTofu is located at an alternative path, set `tofu_binary` in `nevctl.yaml` or export the `TOFU_BIN` environment variable:
  ```bash
  export TOFU_BIN="/usr/local/bin/tofu"
  ```
