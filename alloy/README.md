[![App Release](https://img.shields.io/github/v/release/mastertomspirit/ha_apps_spiritscorp?filter=alloy-%2A&display_name=tag&style=plastic&logo=github&label=App&color=blue)](https://github.com/mastertomspirit/ha_apps_spiritscorp/releases?q=alloy-)
[![Alloy App Version](https://img.shields.io/badge/Alloy%20App%20Version-v1.23.0-orange?style=plastic&logo=grafana)](https://grafana.com/oss/alloy/)
[![Alloy Latest Release](https://img.shields.io/github/v/release/grafana/alloy?display_name=tag&style=plastic&logo=github&label=Alloy%20Latest%20Release&color=orange)](https://github.com/grafana/alloy/releases/latest)

[![Home Assistant App](https://img.shields.io/badge/Base%20Image-Debian%20Trixie-41BDF5?style=plastic&logo=homeassistant)](https://www.home-assistant.io/)
[![Home Assistant Ingress](https://img.shields.io/badge/Ingress-Ready-brightgreen.svg?style=plastic&logo=homeassistant)](https://www.home-assistant.io/)
[![CI Build Status](https://img.shields.io/github/actions/workflow/status/mastertomspirit/ha_apps_spiritscorp/ci.yaml?branch=main&style=plastic&logo=githubactions&label=Build)](https://github.com/mastertomspirit/ha_apps_spiritscorp/actions/workflows/ci.yaml)
[![License: GPL-3.0-or-later](https://img.shields.io/badge/License-GPL--3.0--or--later-purple.svg?style=plastic)](https://www.gnu.org/licenses/gpl-3.0)

<br>

[![README - Deutsch](https://img.shields.io/badge/README-Deutsch_🇩🇪-red?style=plastic)](https://github.com/Mastertomspirit/ha_apps_spiritscorp/blob/main/mimir/README_de.md)
<-----------------------------------> [![README - English](https://img.shields.io/badge/English_🇬🇧-README-grey?labelColor=blue&style=plastic)](https://github.com/Mastertomspirit/ha_apps_spiritscorp/blob/main/mimir/README.md)

[![Grafana Alloy Banner](logo.png)](https://grafana.com/oss/alloy/)

# Home Assistant App: Grafana Alloy

**Grafana Alloy** is an OpenTelemetry-compatible collector distribution for metrics, logs, and traces. This Home Assistant App packages pre-configured pipelines for Home Assistant and host telemetry in a compact multi-architecture container built on Debian Trixie.

Part of the **SpiritScorp Home Assistant Apps** repository: [ha_apps_spiritscorp](https://github.com/mastertomspirit/ha_apps_spiritscorp).

---

## 📖 Overview

**Grafana Alloy** collects telemetry from your Home Assistant instance and its underlying host system and forwards it securely to your own monitoring backends:

- **Metrics:** Gathers entity states and measurements from Home Assistant (including sensors, binary sensors, switches, lights, climate, energy, and other entity data), host-system metrics (CPU usage, memory, filesystem and disk I/O, network interfaces, active connections, processes, and power supply status), and the collector's own health, forwarding them continuously to Prometheus-compatible backends such as Grafana Mimir.
- **Logs:** Reads host system and container logs, processes them through editable pipeline modules (filtering, normalization, log-level mapping), and forwards them together with Alloy's internal logs to Loki-compatible backends.
- **Distributed Tracing:** Provides an optional OpenTelemetry receiver for gRPC (`4317/tcp`) and HTTP (`4318/tcp`), batches incoming traces, and forwards them to Tempo or OTLP-compatible endpoints.
- **Multi-Tenancy & Security:** Optional tenant routing across all outgoing backends, flexible per-service authentication (Basic Auth, Bearer token, or inline `htpasswd` for incoming traces), and independent TLS/mTLS settings.

---

## 🚀 Features

- **Integrated Web UI:** Access Grafana Alloy directly from the Home Assistant sidebar without exposing an extra port.
- **Editable Log Modules:** Preconfigured pipeline modules are deployed into the configuration directory on first start, can be tailored freely, and are preserved across app updates.
- **Custom Configuration & Pre-Start Validation:** Use either the managed configuration generated from app options or a fully user-maintained configuration file; every configuration is validated syntactically and structurally before startup.
- **Granular Auth & Encryption:** Outgoing backends accept Basic Auth or Bearer tokens (always injected via environment variables rather than written to disk). The OTLP receiver supports server TLS, mTLS, and optional inline `htpasswd` or Bearer token authentication.
- **Multi-Architecture:** Architecture-independent multi-arch image — a single image tag covering `amd64` and `aarch64` that automatically pulls the matching platform.
---

## 🏗️ Architecture Overview

```text
┌───────────────────────────┐                            ┌──────────────────────────────────┐
│    Home Assistant Core    │ ────── Metrics ───────────►│    Home Assistant App: Alloy     │
│        Host System        │ ── Metrics & System Logs ─►│                                  │
└───────────────────────────┘                            │  ┌────────────────────────────┐  │
                                                         │  │     Integrated Web UI      │  │
┌───────────────────────────┐                            │  │  (Home Assistant Sidebar)  │  │
│     Home Assistant UI     │ ────── Direct Access ─────►│  └─────────────┬──────────────┘  │
└───────────────────────────┘                            │                ▼                 │
                                                         │  ┌────────────────────────────┐  │
┌───────────────────────────┐                            │  │   Grafana Alloy Collector  │  │
│   External OTLP Clients   │ ── gRPC :4317 / HTTP :4318►│  │   Pipelines & Validation   │  │
└───────────────────────────┘                            │  └─────────────┬──────────────┘  │
                                                         └────────────────┼─────────────────┘
                                                                          │
                ┌─────────────────────────────────────────────────────────┼──────────────────────────────────┐
                ▼                                                         ▼                                  ▼
 ┌─────────────────────────────┐                           ┌─────────────────────────────┐    ┌─────────────────────────────┐
 │   Remote-Write Backend      │                           │     Loki Push Backend       │    │     OTLP Trace Backend      │
 │   (e.g., Grafana Mimir)     │                           │    (e.g., Grafana Loki)     │    │    (e.g., Grafana Tempo)    │
 └─────────────────────────────┘                           └─────────────────────────────┘    └─────────────────────────────┘
```

---

## ⚡ Quick Start

1. **Add the repository**:
   Navigate to *Settings &rarr; Apps &rarr; App Store &rarr; Repositories* in Home Assistant and add:
   ```text
   [https://github.com/mastertomspirit/ha_apps_spiritscorp](https://github.com/mastertomspirit/ha_apps_spiritscorp)
   ```
2. **Install the app**: Search for **Grafana Alloy** in the App Store and select *Install*.
3. **Configure at least one backend**: Open the *Configuration* tab and set `mimir_endpoint`, `loki_endpoint`, and/or `tempo_endpoint` along with optional credentials, `tenant_id`, and TLS certificate paths.
4. **Start & open the UI**: Start the app and open it from the Home Assistant sidebar.
5. **Full documentation**: All 41 options, authentication combinations, pipeline details, certificate examples, and paths are documented in **[Github DOCS.md](https://github.com/mastertomspirit/ha_apps_spiritscorp/alloy/DOCS.md)**.

---

## ⚠️ Disclaimer

This is an **unofficial, independent community project** and is not affiliated with, endorsed by, sponsored by, or officially supported by Grafana Labs, Home Assistant / Nabu Casa, or OpenTelemetry.

All product names, logos, and brands—including *Grafana*, *Grafana Alloy*, *Grafana Mimir*, *Grafana Loki*, *Grafana Tempo*, *Home Assistant*, and *OpenTelemetry*—are trademarks or registered trademarks of their respective owners. This app is provided "as is" without warranty or liability of any kind.

---

## 📄 License

This project is licensed under the **GNU General Public License v3.0 (GPL-3.0)**.
See [LICENSE](https://www.gnu.org/licenses/gpl-3.0) for details.
