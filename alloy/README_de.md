[![App Release](https://img.shields.io/github/v/release/mastertomspirit/ha_apps_spiritscorp?filter=alloy-%2A&display_name=tag&style=plastic&logo=github&label=App&color=blue)](https://github.com/mastertomspirit/ha_apps_spiritscorp/releases?q=alloy-)
[![Alloy App Version](https://img.shields.io/badge/Alloy%20App%20Version-v1.23.0-orange?style=plastic&logo=grafana)](https://grafana.com/oss/alloy/)
[![Alloy Latest Release](https://img.shields.io/github/v/release/grafana/alloy?display_name=tag&style=plastic&logo=github&label=Alloy%20Latest%20Release&color=orange)](https://github.com/grafana/alloy/releases/latest)

[![Home Assistant App](https://img.shields.io/badge/Base%20Image-Debian%20Trixie-41BDF5?style=plastic&logo=homeassistant)](https://www.home-assistant.io/)
[![Home Assistant Ingress](https://img.shields.io/badge/Ingress-Ready-brightgreen.svg?style=plastic&logo=homeassistant)](https://www.home-assistant.io/)
[![CI Build Status](https://img.shields.io/github/actions/workflow/status/mastertomspirit/ha_apps_spiritscorp/ci.yaml?branch=main&style=plastic&logo=githubactions&label=Build)](https://github.com/mastertomspirit/ha_apps_spiritscorp/actions/workflows/ci.yaml)
[![License: GPL-3.0-or-later](https://img.shields.io/badge/License-GPL--3.0--or--later-purple.svg?style=plastic)](https://www.gnu.org/licenses/gpl-3.0)

<br>

[![README - Deutsch](https://img.shields.io/badge/README-Deutsch_🇩🇪-blue?style=plastic)](https://github.com/Mastertomspirit/ha_apps_spiritscorp/blob/main/alloy/README_de.md)
<-----------------------------------> [![README - English](https://img.shields.io/badge/English_🇬🇧-README-grey?labelColor=red&style=plastic)](https://github.com/Mastertomspirit/ha_apps_spiritscorp/blob/main/alloy/README.md)

[![Grafana Alloy Banner](logo.png)](https://grafana.com/oss/alloy/)

# Home Assistant App: Grafana Alloy

**Grafana Alloy** ist eine OpenTelemetry-kompatible Collector-Distribution für Metriken, Logs und Traces. Diese Home Assistant App bündelt vorkonfigurierte Pipelines für System- und Home-Assistant-Telemetrie in einem schlanken Multi-Architektur-Container auf Basis von Debian Trixie.

Bereitgestellt im Repository **SpiritScorp Home Assistant Apps**: [ha_apps_spiritscorp](https://github.com/mastertomspirit/ha_apps_spiritscorp).

---

## 📖 Überblick

**Grafana Alloy** bündelt Telemetriedaten deiner Home-Assistant-Instanz und des zugrunde liegenden Host-Systems und leitet sie verschlüsselt und flexibel konfigurierbar an deine eigenen Monitoring-Backends weiter:

- **Metriken:** Erfasst Zustände und Messwerte aus Home Assistant (u. a. Sensoren, Binärsensoren, Schalter, Lichter, Klima-, Energie- und weitere Entitätsdaten), Kennzahlen des Host-Systems (u. a. CPU-Auslastung, Arbeitsspeicher, Dateisystem- und Datenträger-I/O, Netzwerkschnittstellen, aktive Verbindungen, Prozesse und Energieversorgung) sowie den eigenen Betriebszustand des Collectors und überträgt sie kontinuierlich an Prometheus-kompatible Backends wie Grafana Mimir.
- **Logs:** Sammelt System- und Container-Protokolle des Hosts, bereitet sie über frei anpassbare Verarbeitungsmodule auf (Filtern, Normalisieren, Loglevel-Mapping) und übermittelt sie zusammen mit den eigenen Alloy-Laufzeitlogs an Loki-kompatible Backends.
- **Distributed Tracing:** Stellt einen optionalen OpenTelemetry-Empfänger für gRPC (`4317/tcp`) und HTTP (`4318/tcp`) bereit, bündelt eingehende Traces per Batch-Verarbeitung und leitet sie an Tempo- oder OTLP-kompatible Endpunkte weiter.
- **Mandantenfähigkeit & Sicherheit:** Optionale Trennung mehrerer Datenquellen über eine gemeinsame Tenant-ID, flexible Authentifizierung pro Dienst (Basic Auth, Bearer-Token oder Inline-`htpasswd` für eingehende Traces) sowie unabhängig konfigurierbare TLS-/mTLS-Einstellungen.

---

## 🚀 Funktionsumfang

- **Integrierte Weboberfläche:** Die Grafana-Alloy-Oberfläche ist direkt über die Seitenleiste von Home Assistant erreichbar — ohne separate Port-Freigabe nach außen.
- **Bearbeitbare Log-Module:** Vorkonfigurierte Pipeline-Module werden beim ersten Start im Konfigurationsverzeichnis abgelegt, lassen sich frei anpassen und bleiben bei App-Updates unverändert erhalten.
- **Eigene Konfiguration & Vorab-Prüfung:** Neben der verwalteten Generierung aus den App-Optionen lässt sich jederzeit eine vollständig eigene Alloy-Konfiguration nutzen; jede Konfiguration wird vor dem Start automatisch syntaktisch und strukturell validiert.
- **Feingranulare Authentifizierung & Verschlüsselung:** Ausgehende Backends unterstützen Basic Auth oder Bearer-Token (stets über Umgebungsvariablen, nicht im Klartext auf der Festplatte). Der OTLP-Receiver lässt sich per Server-TLS, mTLS sowie zusätzlich per Inline-`htpasswd` oder Bearer-Token absichern.
- **Multi-Architektur:** Architekturunabhängiges Multi-Arch-Image — ein gemeinsames Image-Tag für `amd64` und `aarch64`, bei dem die passende Plattform beim Pull automatisch ausgewählt wird.
---

## 🏗️ Architektur-Überblick

```text
┌───────────────────────────┐                            ┌──────────────────────────────────┐
│    Home Assistant Core    │ ────── Metriken ──────────►│    Home Assistant App: Alloy     │
│        Host-System        │ ── Metriken & Systemlogs ─►│                                  │
└───────────────────────────┘                            │  ┌────────────────────────────┐  │
                                                         │  │   Integrierte Weboberfläche│  │
┌───────────────────────────┐                            │  │   (Home-Assistant-Seiten-  │  │
│  Home Assistant Oberfläche│ ────── Direkter Zugriff ──►│  │    leiste)                 │  │
└───────────────────────────┘                            │  └─────────────┬──────────────┘  │
                                                         │                ▼                 │
┌───────────────────────────┐                            │  ┌────────────────────────────┐  │
│   Externe OTLP-Clients    │ ── gRPC :4317 / HTTP :4318►│  │   Grafana Alloy Collector  │  │
└───────────────────────────┘                            │  │   Pipelines & Validierung  │  │
                                                         │  └─────────────┬──────────────┘  │
                                                         └────────────────┼─────────────────┘
                                                                          │
                ┌─────────────────────────────────────────────────────────┼──────────────────────────────────┐
                ▼                                                         ▼                                  ▼
 ┌─────────────────────────────┐                           ┌─────────────────────────────┐    ┌─────────────────────────────┐
 │   Remote-Write-Backend      │                           │     Loki-Push-Backend       │    │     OTLP-Trace-Backend      │
 │   (z. B. Grafana Mimir)     │                           │    (z. B. Grafana Loki)     │    │    (z. B. Grafana Tempo)    │
 └─────────────────────────────┘                           └─────────────────────────────┘    └─────────────────────────────┘
```

---

## ⚡ Schnellstart

1. **Repository hinzufügen**:
   Füge unter *Einstellungen &rarr; Apps &rarr; App Store &rarr; Repositories* folgende URL hinzu:
   ```text
   [https://github.com/mastertomspirit/ha_apps_spiritscorp](https://github.com/mastertomspirit/ha_apps_spiritscorp)
   ```
2. **App installieren**: Suche im App Store nach **Grafana Alloy** und klicke auf *Installieren*.
3. **Mindestens einen Endpunkt konfigurieren**: Hinterlege im Tab *Konfiguration* `mimir_endpoint`, `loki_endpoint` und/oder `tempo_endpoint` samt optionaler Authentifizierung, `tenant_id` und TLS-Zertifikaten.
4. **App starten & Weboberfläche öffnen**: Starte die App und rufe die Oberfläche über den Seitenleisten-Eintrag in Home Assistant auf.
5. **Ausführliche Dokumentation**: Alle 41 Parameter, Authentifizierungs-Kombinationen, Pipeline-Details, Zertifikatsbeispiele und Pfade findest du in **[Github DOCS_de.md](https://github.com/mastertomspirit/ha_apps_spiritscorp/alloy/DOCS_de.md)**.

---

## ⚠️ Haftungsausschluss

Dies ist ein **inoffizielles, unabhängiges Community-Projekt** und steht in keiner Verbindung zu Grafana Labs, Home Assistant / Nabu Casa oder der OpenTelemetry-Community. Es wird von diesen Organisationen weder unterstützt, gesponsert noch offiziell gewartet.

Alle genannten Marken- und Produktnamen – insbesondere *Grafana*, *Grafana Alloy*, *Grafana Mimir*, *Grafana Loki*, *Grafana Tempo*, *Home Assistant* und *OpenTelemetry* – sind eingetragene Marken oder Eigentum ihrer jeweiligen Rechteinhaber. Die Bereitstellung erfolgt „wie besehen“ (as is) ohne jegliche Gewährleistung oder Haftungsübernahme.

---

## 📄 Lizenz

Dieses Projekt steht unter der **GNU General Public License v3.0 (GPL-3.0)**.
Weitere Details siehe [LICENSE](https://www.gnu.org/licenses/gpl-3.0).
