[![Documentation - Deutsch](https://img.shields.io/badge/Documentation-Deutsch_🇩🇪-red?style=plastic)](https://github.com/Mastertomspirit/ha_apps_spiritscorp/blob/main/alloy/DOCS_de.md)
<---------------------------------------------------------> [![Documentation - English](https://img.shields.io/badge/English_🇬🇧-Documentation-grey?labelColor=blue&style=plastic)](https://github.com/Mastertomspirit/ha_apps_spiritscorp/blob/main/alloy/DOCS.md)

<br>

# Grafana Alloy – Configuration & Operations Guide

This documentation covers all 41 configuration options, telemetry pipelines, authentication and TLS controls, and filesystem paths for the **Grafana Alloy** Home Assistant App. The app either generates a validated Alloy configuration for metrics (Prometheus Remote-Write), logs (`systemd-journald` → Loki push), and traces (OTLP → Tempo), or loads a user-maintained configuration file.

---

## ⚙️ Configuration Options

Configure these parameters in the app's **Configuration** tab. Optional settings are declared as nullable (`?`) in the schema so the default UI remains uncluttered until needed.

> **Note on defaults:** `ha_metrics_enabled` and `unix_metrics_enabled` are kept in default `options` as `true` so the Home Assistant UI reflects their active runtime default.

### General Settings

| Option | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `instance_name` | `str` | `homeassistant` | Value attached to the `instance` label (and HA Core `hostname` label) across metrics, logs, and remote writers. |
| `log_level` | `list` | `warn` | Internal log verbosity for Grafana Alloy (`debug`, `info`, `warn`, `error`). |
| `scrape_interval` | `match` | `30s` | Scrape interval for metric collection (e.g., `15s`, `30s`, `5m`). |
| `ha_metrics_enabled` | `bool` | `true` | Scrapes `/core/api/prometheus` via the Supervisor API whenever `mimir_endpoint` is set. |
| `unix_metrics_enabled` | `bool` | `true` | Enables the embedded `prometheus.exporter.unix` collector whenever `mimir_endpoint` is set. |
| `enable_reporting` | `bool?` | `false` | Enables anonymous usage statistics. When `false`, Alloy launches with `--disable-reporting`. |
| `live_debugging` | `bool?` | `false` | Enables the `livedebugging` endpoint in the Alloy Web UI. |
| `tenant_id` | `str?` | `""` | Optional multi-tenant identifier sent on outgoing writers as `X-Scope-OrgID` (metrics/traces) or `tenant_id` (logs). Empty = omitted. |

### Custom Configuration

| Option | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `custom_config` | `bool` | `false` | Disables managed config generation and loads a user-maintained configuration file instead. |
| `custom_config_file` | `str?` | `config.alloy` | File name relative to `/config/alloy/` or absolute path to the custom Alloy configuration file. |

### Metrics Backend (Prometheus Remote-Write / Mimir)

| Option | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `mimir_endpoint` | `url?` | `""` | Full Remote-Write URL (e.g., `https://mimir.example.com/api/v1/push`). Leave empty to disable the metrics pipeline. |
| `mimir_username` | `str?` | `""` | Optional username for HTTP Basic Auth. Mutually exclusive with `mimir_bearer_token`. |
| `mimir_password` | `password?` | `""` | Optional password for Basic Auth (masked in UI; read via `sys.env("MIMIR_PASSWORD")`). |
| `mimir_bearer_token` | `password?` | `""` | Optional Bearer token (read via `sys.env("MIMIR_BEARER_TOKEN")`). Mutually exclusive with Basic Auth. |
| `mimir_cafile` | `str?` | `""` | Path to a custom CA certificate for server verification (e.g., `/ssl/mimir-ca.pem`). |
| `mimir_certfile` | `str?` | `""` | Path to the mTLS client certificate (must be paired with `mimir_keyfile`). |
| `mimir_keyfile` | `str?` | `""` | Path to the mTLS client private key (must be paired with `mimir_certfile`). |
| `mimir_insecure_skip_verify` | `bool?` | `false` | Skips TLS server certificate verification for this backend (testing only). |

### Logs Backend (Loki Push)

| Option | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `loki_endpoint` | `url?` | `""` | Full Loki push URL (e.g., `https://loki.example.com/loki/api/v1/push`). Leave empty to disable the log pipeline. |
| `loki_username` | `str?` | `""` | Optional username for HTTP Basic Auth. Mutually exclusive with `loki_bearer_token`. |
| `loki_password` | `password?` | `""` | Optional password for Basic Auth (read via `sys.env("LOKI_PASSWORD")`). |
| `loki_bearer_token` | `password?` | `""` | Optional Bearer token (read via `sys.env("LOKI_BEARER_TOKEN")`). Mutually exclusive with Basic Auth. |
| `loki_cafile` | `str?` | `""` | Path to a custom CA certificate for server verification (e.g., `/ssl/loki-ca.pem`). |
| `loki_certfile` | `str?` | `""` | Path to the mTLS client certificate (must be paired with `loki_keyfile`). |
| `loki_keyfile` | `str?` | `""` | Path to the mTLS client private key (must be paired with `loki_certfile`). |
| `loki_insecure_skip_verify` | `bool?` | `false` | Skips TLS server certificate verification for this backend (testing only). |

### Traces Backend & Receiver (OpenTelemetry / Tempo)

| Option | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `tempo_endpoint` | `str?` | `""` | OTLP target (`tempo.example.com:4317` for `otlp` or `https://tempo.example.com` / `http://...` for `https`). Empty = disabled. |
| `tempo_protocol` | `list?` | `otlp` | Transport protocol: `otlp` (`otelcol.exporter.otlp`, gRPC) or `https` (`otelcol.exporter.otlphttp`, HTTP/HTTPS). |
| `tempo_username` | `str?` | `""` | Optional username for outgoing Basic Auth (`otelcol.auth.basic`). Mutually exclusive with `tempo_bearer_token`. |
| `tempo_password` | `password?` | `""` | Optional password for outgoing Basic Auth (read via `sys.env("TEMPO_PASSWORD")`). |
| `tempo_bearer_token` | `password?` | `""` | Optional Bearer token for outgoing requests (`otelcol.auth.bearer`, `sys.env("TEMPO_BEARER_TOKEN")`). |
| `tempo_cafile` | `str?` | `""` | Path to a custom CA certificate for outgoing Tempo server verification. |
| `tempo_certfile` | `str?` | `""` | Path to the mTLS client certificate for outgoing Tempo requests (paired with `tempo_keyfile`). |
| `tempo_keyfile` | `str?` | `""` | Path to the mTLS client private key for outgoing Tempo requests (paired with `tempo_certfile`). |
| `tempo_insecure` | `bool?` | `false` | Disables TLS for Tempo exporter (`insecure = true`, `insecure_skip_verify = true`). Auto-enabled for `http://`; incompatible with `https://` or exporter TLS files. |
| `tempo_insecure_skip_verify` | `bool?` | `false` | Skips TLS server certificate verification while keeping TLS enabled. |
| `tempo_receiver_certfile` | `str?` | `""` | Server TLS certificate for incoming OTLP (`:4317`/`:4318`). Empty = plaintext. |
| `tempo_receiver_keyfile` | `str?` | `""` | Server TLS private key for incoming OTLP. Required with `tempo_receiver_certfile`. |
| `tempo_receiver_cafile` | `str?` | `""` | Optional client CA for mTLS on incoming OTLP. Requires `tempo_receiver_certfile` and `tempo_receiver_keyfile`. |
| `tempo_receiver_htpasswd` | `password?` | `""` | Optional inline `htpasswd` entries (`user:hash`) for incoming OTLP Basic Auth (`sys.env("TEMPO_RECEIVER_HTPASSWD")`). Combinable with mTLS; mutually exclusive with Bearer token. |
| `tempo_receiver_bearer_token` | `password?` | `""` | Optional Bearer token for incoming OTLP (`sys.env("TEMPO_RECEIVER_BEARER_TOKEN")`). Combinable with mTLS; mutually exclusive with `htpasswd`. |

---

## 🧩 Example Configuration (YAML)

```yaml
instance_name: homeassistant
log_level: warn
scrape_interval: 30s
ha_metrics_enabled: true
unix_metrics_enabled: true
tenant_id: homeassistant

mimir_endpoint: https://mimir.example.com/api/v1/push
mimir_username: homeassistant
mimir_password: "secret"
mimir_cafile: /ssl/mimir-ca.pem
mimir_certfile: /ssl/mimir-client.pem
mimir_keyfile: /ssl/mimir-client.key

loki_endpoint: https://loki.example.com/loki/api/v1/push
loki_bearer_token: "loki-token"
loki_cafile: /ssl/loki-ca.pem

tempo_endpoint: tempo.example.com:4317
tempo_protocol: otlp
tempo_cafile: /ssl/tempo-ca.pem
tempo_receiver_certfile: /ssl/alloy-server.crt
tempo_receiver_keyfile: /ssl/alloy-server.key
tempo_receiver_cafile: /ssl/clients-ca.pem
tempo_receiver_bearer_token: "otlp-ingest-token"
``` 

*(At least one backend endpoint must be configured, or `custom_config: true` must be enabled; otherwise startup aborts with an explicit error.)*

---

## 🖥️ 1. Ingress Web UI & Network Ports

The Web UI is exposed exclusively through **Home Assistant Ingress** — port `12345` is not published externally:

- **Nginx Sidecar Proxy (`0.0.0.0:12345`)**: Accepts connections solely from the Home Assistant Supervisor (`allow 172.30.32.2; deny all;`), forwards WebSockets, and dynamically rewrites paths using `X-Ingress-Path`.
- **Internal Grafana Alloy Listener (`127.0.0.1:12346`)**: The Alloy HTTP server and readiness probe (`/usr/local/bin/alloy-healthcheck` checking `/-/ready`) stay strictly bound to loopback.
- **Optional OTLP Ports**: If external services push OpenTelemetry traces to this app, expose `4317/tcp` (OTLP gRPC) and `4318/tcp` (OTLP HTTP) in the app's network settings.

---

## 📊 2. Metrics Pipelines

When `mimir_endpoint` is set, the app configures `prometheus.remote_write.metric_service` with a persistent **WAL** under `/data/alloy` (`truncate_frequency = "2h"`, `min_keepalive_time = "120m"`, `max_keepalive_time = "24h"`) and `enable_http2 = true`:

1. **Alloy Self-Metrics**: `prometheus.exporter.self` tracks internal collector health (`job_name = "alloy_metrics"`).
2. **Home Assistant Core Metrics** (`ha_metrics_enabled: true`): Scrapes `http://supervisor:80/core/api/prometheus` using `SUPERVISOR_TOKEN` (requires `homeassistant_api: true`).
3. **Host Metrics** (`unix_metrics_enabled: true`): `prometheus.exporter.unix` gathers CPU, memory, network, filesystem, `diskstats` (backed by `udev: true`), processes, and power supply metrics. Selected collectors (`ipvs`, `btrfs`, `infiniband`, `xfs`, `zfs`) are disabled explicitly.

---

## 📜 3. Log Pipeline & Editable Modules

When `loki_endpoint` is set (with `journald: true`), `loki.source.journal` reads host journal entries and forwards them through the six modules to `loki.write.log_service` (`batch_size = "5MiB"`, `batch_wait = "5s"`, `enable_http2 = true`). Internal Alloy runtime logs are tagged `job = "alloy"` via `loki.process.addJob` and fed into the same pipeline starting at `regex.alloy`.

- **Editable Pipeline Modules (`/config/alloy/`)**: On initial startup, six `.alloy` files are deployed if not already present:
  `journal.alloy`, `drop_syslog.alloy`, `prepare.alloy`, `regex.alloy`, `map_level.alloy`, `format.alloy`
  Existing files are **never overwritten** on restarts or app updates. To restore defaults (with `loki_endpoint` configured and `custom_config: false`), delete individual `.alloy` files or the entire `/config/alloy/` directory (note: deleting the directory also removes any custom configuration files stored inside).
- **Using as a template (`custom_config: true`)**: Copy `/config/alloy/generated_config.alloy` (e.g., to `/config/alloy/config.alloy`), customize it freely, and set `custom_config: true` with `custom_config_file: config.alloy`.

---

## 🔍 4. Tracing Pipeline (OTLP Receiver & Tempo Exporter)

When `tempo_endpoint` is configured, `otelcol.receiver.otlp "tempo_receiver"` listens on `0.0.0.0:4317` (gRPC) and `0.0.0.0:4318` (HTTP), forwarding spans through `otelcol.processor.batch "tempo_batch"` to the exporter:

- **Exporter protocol**: `tempo_protocol: otlp` renders `otelcol.exporter.otlp` (gRPC); `tempo_protocol: https` renders `otelcol.exporter.otlphttp` (HTTP/HTTPS).
- **Exporter TLS & plaintext**: `tempo_insecure: true` (or any `http://` endpoint) sets both `insecure = true` and `insecure_skip_verify = true`. It cannot be combined with `https://` endpoints or exporter TLS certificate files. `tempo_insecure_skip_verify: true` keeps TLS enabled and only bypasses certificate verification.
- **Exporter auth**: Configure either Basic Auth (`tempo_username` + `tempo_password`) or Bearer token (`tempo_bearer_token`) — never both. Plaintext transport with auth is allowed for isolated networks and emits a warning.
- **Receiver TLS & mTLS**: Setting `tempo_receiver_certfile` and `tempo_receiver_keyfile` enables server TLS on both `:4317` and `:4318`. Adding `tempo_receiver_cafile` enables mTLS client verification (`client_ca_file`). Leaving all three empty runs the receiver in plaintext (warning logged).
- **Receiver auth**: Configure either inline `htpasswd` (`tempo_receiver_htpasswd`) or Bearer token (`tempo_receiver_bearer_token`) — never both. Either auth option can be combined in parallel with mTLS (`tempo_receiver_cafile`). Auth without receiver TLS logs a warning.

---

## 🔐 5. Multi-Tenancy, Credentials & Per-Service TLS / mTLS

- **Tenant Routing (Outgoing Only)**: `tenant_id` applies exclusively on Alloy's outgoing writers (`headers = { "X-Scope-OrgID" = "..." }` for Mimir and Tempo, `tenant_id = "..."` for Loki). No tenant header is required or enforced on the OTLP receiver. When `tenant_id` is empty, no tenant attribute/header is emitted.
- **Secrets Kept Off Disk**: Passwords, Bearer tokens, and inline `htpasswd` values are exported into the process environment at startup and referenced exclusively via `sys.env(...)` — no secret values are written into `generated_config.alloy` or read from disk per request.
- **Mutual Exclusivity & Warnings**:
  - Outgoing backends (Mimir, Loki, Tempo): Basic Auth and Bearer token are mutually exclusive (startup aborts if both are set).
  - Incoming OTLP receiver: `htpasswd` and Bearer token are mutually exclusive (startup aborts if both are set); both may be combined with mTLS.
  - Authentication over plaintext (`http://`, `tempo_insecure: true`, or receiver without TLS) logs a warning instead of aborting.
- **Independent Certificates per Backend**: Each outgoing writer accepts its own CA certificate (`*_cafile`), mTLS client certificate pair (`*_certfile` + `*_keyfile`), and `*_insecure_skip_verify` toggle. Every configured certificate/key file is checked to exist and be non-empty before startup.
- **Unified `server_name` Attribute**: All three outgoing writers render `server_name` extracted from the configured endpoint (`tls_config { ... }` for Mimir/Loki, `tls { ... }` for Tempo). Place certificates in `/ssl`.

---

## 📁 6. Storage Paths, Permissions & Validation

| Path / Flag | Access / Purpose |
| :--- | :--- |
| `/config/alloy/generated_config.alloy` | Auto-generated configuration file (via writable `app_config` mount). |
| `/config/alloy/*.alloy` | Editable log pipeline modules and optional custom configuration files. |
| `/data/alloy` | Persistent storage for Prometheus WAL and runtime state. |
| `/ssl` | Read-only certificate directory (`type: ssl`, `read_only: true`). |
| `homeassistant_api: true` | Required to scrape `/core/api/prometheus` via the Supervisor. |
| `journald: true` | Read-only access to host `systemd-journald` logs. |
| `udev: true` | Read-only `/run/udev` mount providing `diskstats` device metadata. |

**Pre-Start Validation:** The app runs `alloy validate` on every start. Managed configurations are normalized with `alloy fmt --write`, while custom configurations (`custom_config: true`) are validated without modification.

---

## ⚠️ Disclaimer

This is an **unofficial, independent community project** and is not affiliated with, endorsed by, sponsored by, or officially supported by Grafana Labs, Home Assistant / Nabu Casa, or OpenTelemetry.

All product names, logos, and brands — including *Grafana*, *Grafana Alloy*, *Grafana Mimir*, *Grafana Loki*, *Grafana Tempo*, *Home Assistant*, and *OpenTelemetry* — are trademarks or registered trademarks of their respective owners. This app is provided "as is" without warranty or liability of any kind.

---

## 📄 License

This project is licensed under the **GNU General Public License v3.0 (GPL-3.0)**.
See [LICENSE](../LICENSE) for details.
