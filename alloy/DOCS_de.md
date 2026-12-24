[![Documentation - Deutsch](https://img.shields.io/badge/Documentation-Deutsch_🇩🇪-blue?style=plastic)](https://github.com/Mastertomspirit/ha_apps_spiritscorp/blob/main/mimir/DOCS_de.md)
<---------------------------------------------------------> [![Documentation - English](https://img.shields.io/badge/English_🇬🇧-Documentation-grey?labelColor=red&style=plastic)](https://github.com/Mastertomspirit/ha_apps_spiritscorp/blob/main/mimir/DOCS.md)

<br>

# Grafana Alloy – Konfigurations- & Betriebshandbuch

Diese Dokumentation beschreibt alle 41 Konfigurationsoptionen, Telemetrie-Pipelines, Authentifizierungs- und TLS-Mechanismen sowie Dateipfade der **Grafana Alloy** Home Assistant App. Die App erzeugt entweder eine validierte Alloy-Konfiguration für Metriken (Prometheus Remote-Write), Logs (`systemd-journald` → Loki Push) und Traces (OTLP → Tempo) oder lädt eine vollständig eigene Konfigurationsdatei.

---

## ⚙️ Konfigurationsoptionen

Konfiguriere diese Parameter im Tab **Konfiguration** der App. Optionale Felder sind im Schema als nullable (`?`) definiert, damit die Standard-Oberfläche übersichtlich bleibt.

> **Hinweis zu Defaults:** `ha_metrics_enabled` und `unix_metrics_enabled` stehen bewusst als `true` in den Default-`options`, damit die Home-Assistant-Oberfläche den aktiven Laufzeitwert korrekt anzeigt.

### Allgemeine Einstellungen

| Option | Typ | Standard | Beschreibung |
| :--- | :--- | :--- | :--- |
| `instance_name` | `str` | `homeassistant` | Wert für das `instance`-Label (sowie das HA-Core-`hostname`-Label) über alle Metriken, Logs und Writer hinweg. |
| `log_level` | `list` | `warn` | Internes Loglevel von Grafana Alloy (`debug`, `info`, `warn`, `error`). |
| `scrape_interval` | `match` | `30s` | Scrape-Intervall für Metriken (z. B. `15s`, `30s`, `5m`). |
| `ha_metrics_enabled` | `bool` | `true` | Scrapt `/core/api/prometheus` über die Supervisor-API, sobald `mimir_endpoint` gesetzt ist. |
| `unix_metrics_enabled` | `bool` | `true` | Aktiviert den integrierten `prometheus.exporter.unix`-Collector, sobald `mimir_endpoint` gesetzt ist. |
| `enable_reporting` | `bool?` | `false` | Aktiviert anonyme Nutzungsstatistiken. Bei `false` startet Alloy mit `--disable-reporting`. |
| `live_debugging` | `bool?` | `false` | Aktiviert den `livedebugging`-Endpunkt in der Alloy-Weboberfläche. |
| `tenant_id` | `str?` | `""` | Optionale Multi-Tenant-ID für ausgehende Writer (`X-Scope-OrgID` für Metriken/Traces bzw. `tenant_id` für Logs). Leer = weggelassen. |

### Eigene Konfiguration

| Option | Typ | Standard | Beschreibung |
| :--- | :--- | :--- | :--- |
| `custom_config` | `bool` | `false` | Deaktiviert die automatische Generierung und lädt eine selbst gepflegte Konfigurationsdatei. |
| `custom_config_file` | `str?` | `config.alloy` | Dateiname relativ zu `/config/alloy/` oder absoluter Pfad zur eigenen Alloy-Konfigurationsdatei. |

### Metrik-Backend (Prometheus Remote-Write / Mimir)

| Option | Typ | Standard | Beschreibung |
| :--- | :--- | :--- | :--- |
| `mimir_endpoint` | `url?` | `""` | Vollständige Remote-Write-URL (z. B. `https://mimir.example.com/api/v1/push`). Leer = Metrik-Pipeline deaktiviert. |
| `mimir_username` | `str?` | `""` | Optionaler Benutzername für HTTP Basic Auth. Nicht kombinierbar mit `mimir_bearer_token`. |
| `mimir_password` | `password?` | `""` | Optionales Passwort für Basic Auth (in der UI maskiert; gelesen via `sys.env("MIMIR_PASSWORD")`). |
| `mimir_bearer_token` | `password?` | `""` | Optionales Bearer-Token (via `sys.env("MIMIR_BEARER_TOKEN")`). Nicht kombinierbar mit Basic Auth. |
| `mimir_cafile` | `str?` | `""` | Pfad zu einer eigenen CA-Datei zur Serverprüfung (z. B. `/ssl/mimir-ca.pem`). |
| `mimir_certfile` | `str?` | `""` | Pfad zum mTLS-Client-Zertifikat (nur zusammen mit `mimir_keyfile`). |
| `mimir_keyfile` | `str?` | `""` | Pfad zum privaten mTLS-Client-Key (nur zusammen mit `mimir_certfile`). |
| `mimir_insecure_skip_verify` | `bool?` | `false` | Überspringt die TLS-Serverzertifikatsprüfung (nur für Tests). |

### Log-Backend (Loki Push)

| Option | Typ | Standard | Beschreibung |
| :--- | :--- | :--- | :--- |
| `loki_endpoint` | `url?` | `""` | Vollständige Loki-Push-URL (z. B. `https://loki.example.com/loki/api/v1/push`). Leer = Log-Pipeline deaktiviert. |
| `loki_username` | `str?` | `""` | Optionaler Benutzername für HTTP Basic Auth. Nicht kombinierbar mit `loki_bearer_token`. |
| `loki_password` | `password?` | `""` | Optionales Passwort für Basic Auth (via `sys.env("LOKI_PASSWORD")`). |
| `loki_bearer_token` | `password?` | `""` | Optionales Bearer-Token (via `sys.env("LOKI_BEARER_TOKEN")`). Nicht kombinierbar mit Basic Auth. |
| `loki_cafile` | `str?` | `""` | Pfad zu einer eigenen CA-Datei zur Serverprüfung (z. B. `/ssl/loki-ca.pem`). |
| `loki_certfile` | `str?` | `""` | Pfad zum mTLS-Client-Zertifikat (nur zusammen mit `loki_keyfile`). |
| `loki_keyfile` | `str?` | `""` | Pfad zum privaten mTLS-Client-Key (nur zusammen mit `loki_certfile`). |
| `loki_insecure_skip_verify` | `bool?` | `false` | Überspringt die TLS-Serverzertifikatsprüfung (nur für Tests). |

### Trace-Backend & Receiver (OpenTelemetry / Tempo)

| Option | Typ | Standard | Beschreibung |
| :--- | :--- | :--- | :--- |
| `tempo_endpoint` | `str?` | `""` | OTLP-Ziel (`tempo.example.com:4317` für `otlp` bzw. `https://tempo.example.com` / `http://...` für `https`). Leer = deaktiviert. |
| `tempo_protocol` | `list?` | `otlp` | Transportprotokoll: `otlp` (`otelcol.exporter.otlp`, gRPC) oder `https` (`otelcol.exporter.otlphttp`, HTTP/HTTPS). |
| `tempo_username` | `str?` | `""` | Optionaler Benutzername für ausgehendes Basic Auth (`otelcol.auth.basic`). Nicht kombinierbar mit `tempo_bearer_token`. |
| `tempo_password` | `password?` | `""` | Optionales Passwort für ausgehendes Basic Auth (via `sys.env("TEMPO_PASSWORD")`). |
| `tempo_bearer_token` | `password?` | `""` | Optionales Bearer-Token für ausgehende Anfragen (`otelcol.auth.bearer`, `sys.env("TEMPO_BEARER_TOKEN")`). |
| `tempo_cafile` | `str?` | `""` | Pfad zur eigenen CA-Datei für die Tempo-Serverprüfung. |
| `tempo_certfile` | `str?` | `""` | Pfad zum mTLS-Client-Zertifikat für ausgehende Tempo-Verbindungen (mit `tempo_keyfile`). |
| `tempo_keyfile` | `str?` | `""` | Pfad zum privaten mTLS-Client-Key für ausgehende Tempo-Verbindungen (mit `tempo_certfile`). |
| `tempo_insecure` | `bool?` | `false` | Deaktiviert TLS am Tempo-Exporter (`insecure = true`, `insecure_skip_verify = true`). Bei `http://` automatisch aktiv; nicht mit `https://` oder Exporter-TLS-Dateien kombinierbar. |
| `tempo_insecure_skip_verify` | `bool?` | `false` | Überspringt die TLS-Serverzertifikatsprüfung bei aktiver Verschlüsselung. |
| `tempo_receiver_certfile` | `str?` | `""` | TLS-Server-Zertifikat für eingehendes OTLP (`:4317`/`:4318`). Leer = unverschlüsselt. |
| `tempo_receiver_keyfile` | `str?` | `""` | TLS-Server-Key für eingehendes OTLP. Pflicht mit `tempo_receiver_certfile`. |
| `tempo_receiver_cafile` | `str?` | `""` | Optionale Client-CA für mTLS am OTLP-Receiver. Erfordert `tempo_receiver_certfile` und `tempo_receiver_keyfile`. |
| `tempo_receiver_htpasswd` | `password?` | `""` | Optionaler Inline-`htpasswd`-Inhalt (`user:hash`) für eingehendes OTLP Basic Auth (`sys.env("TEMPO_RECEIVER_HTPASSWD")`). Mit mTLS kombinierbar, nicht mit Bearer-Token. |
| `tempo_receiver_bearer_token` | `password?` | `""` | Optionales Bearer-Token für eingehendes OTLP (`sys.env("TEMPO_RECEIVER_BEARER_TOKEN")`). Mit mTLS kombinierbar, nicht mit `htpasswd`. |

---

## 🧩 Beispielkonfiguration (YAML)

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

*(Mindestens ein Ziel-Endpunkt muss konfiguriert oder `custom_config: true` aktiviert sein; andernfalls bricht der Start mit einer eindeutigen Fehlermeldung ab.)*

---

## 🖥️ 1. Ingress-Weboberfläche & Netzwerk-Ports

Die Weboberfläche wird ausschließlich über **Home Assistant Ingress** bereitgestellt — Port `12345` ist nicht nach außen freigegeben:

- **Nginx-Sidecar-Proxy (`0.0.0.0:12345`)**: Akzeptiert Verbindungen ausschließlich vom Home-Assistant-Supervisor (`allow 172.30.32.2; deny all;`), leitet WebSockets weiter und schreibt Pfade dynamisch über `X-Ingress-Path` um.
- **Interner Grafana-Alloy-Listener (`127.0.0.1:12346`)**: Der Alloy-HTTP-Server und die Readiness-Probe (`/usr/local/bin/alloy-healthcheck` auf `/-/ready`) bleiben strikt an Loopback gebunden.
- **Optionale OTLP-Ports**: Wenn externe Dienste OpenTelemetry-Traces an diese App senden, gib `4317/tcp` (OTLP gRPC) und `4318/tcp` (OTLP HTTP) in den Netzwerkeinstellungen der App frei.

---

## 📊 2. Metrik-Pipelines

Bei gesetztem `mimir_endpoint` richtet die App `prometheus.remote_write.metric_service` mit persistentem **WAL** unter `/data/alloy` (`truncate_frequency = "2h"`, `min_keepalive_time = "120m"`, `max_keepalive_time = "24h"`) und `enable_http2 = true` ein:

1. **Alloy-Selbstmetriken**: `prometheus.exporter.self` überwacht den eigenen Collector (`job_name = "alloy_metrics"`).
2. **Home-Assistant-Core-Metriken** (`ha_metrics_enabled: true`): Scrapt `http://supervisor:80/core/api/prometheus` über `SUPERVISOR_TOKEN` (erfordert `homeassistant_api: true`).
3. **Host-Metriken** (`unix_metrics_enabled: true`): `prometheus.exporter.unix` sammelt CPU, RAM, Netzwerk, Dateisysteme, `diskstats` (gestützt auf `udev: true`), Prozesse und Stromversorgung. Die Collectors `ipvs`, `btrfs`, `infiniband`, `xfs` und `zfs` sind explizit deaktiviert.

---

## 📜 3. Log-Pipeline & editierbare Module

Bei gesetztem `loki_endpoint` (mit `journald: true`) liest `loki.source.journal` die Host-Journal-Einträge aus und leitet sie durch die sechs Module an `loki.write.log_service` (`batch_size = "5MiB"`, `batch_wait = "5s"`, `enable_http2 = true`) weiter. Interne Alloy-Laufzeitlogs werden über `loki.process.addJob` mit `job = "alloy"` versehen und ab `regex.alloy` in dieselbe Pipeline eingespeist.

- **Editierbare Pipeline-Module (`/config/alloy/`)**: Beim ersten Start werden sechs `.alloy`-Dateien angelegt, sofern sie noch nicht existieren:
  `journal.alloy`, `drop_syslog.alloy`, `prepare.alloy`, `regex.alloy`, `map_level.alloy`, `format.alloy`
  Vorhandene Dateien werden bei Neustarts oder App-Updates **niemals überschrieben**. Zum Zurücksetzen (bei gesetztem `loki_endpoint` und `custom_config: false`) einzelne `.alloy`-Dateien oder den gesamten Ordner `/config/alloy/` löschen (Achtung: dabei werden auch dort abgelegte Custom-Configs entfernt).
- **Als Vorlage nutzen (`custom_config: true`)**: `/config/alloy/generated_config.alloy` kopieren (z. B. nach `/config/alloy/config.alloy`), frei anpassen und `custom_config: true` mit `custom_config_file: config.alloy` aktivieren.

---

## 🔍 4. Tracing-Pipeline (OTLP-Receiver & Tempo-Exporter)

Bei gesetztem `tempo_endpoint` lauscht `otelcol.receiver.otlp "tempo_receiver"` auf `0.0.0.0:4317` (gRPC) und `0.0.0.0:4318` (HTTP) und leitet Spans über `otelcol.processor.batch "tempo_batch"` an den Exporter weiter:

- **Exporter-Protokoll**: `tempo_protocol: otlp` erzeugt `otelcol.exporter.otlp` (gRPC); `tempo_protocol: https` erzeugt `otelcol.exporter.otlphttp` (HTTP/HTTPS).
- **Exporter-TLS & Klartext**: `tempo_insecure: true` (oder jede `http://`-URL) setzt sowohl `insecure = true` als auch `insecure_skip_verify = true`. Nicht kombinierbar mit `https://`-Endpunkten oder Exporter-TLS-Zertifikatsdateien. `tempo_insecure_skip_verify: true` lässt TLS aktiv und überspringt nur die Zertifikatsprüfung.
- **Exporter-Authentifizierung**: Entweder Basic Auth (`tempo_username` + `tempo_password`) oder Bearer-Token (`tempo_bearer_token`) — niemals beides. Auth über Klartext ist in isolierten Netzen zulässig und gibt eine Warnung aus.
- **Receiver-TLS & mTLS**: `tempo_receiver_certfile` + `tempo_receiver_keyfile` aktivieren Server-TLS auf `:4317` und `:4318`. Mit `tempo_receiver_cafile` wird zusätzlich mTLS (`client_ca_file`) erzwungen. Bleiben alle drei Felder leer, läuft der Receiver unverschlüsselt (Warnung im Log).
- **Receiver-Authentifizierung**: Entweder Inline-`htpasswd` (`tempo_receiver_htpasswd`) oder Bearer-Token (`tempo_receiver_bearer_token`) — niemals beides. Beide Optionen sind parallel mit mTLS (`tempo_receiver_cafile`) kombinierbar. Auth ohne Receiver-TLS gibt eine Warnung aus.

---

## 🔐 5. Multi-Tenancy, Zugangsdaten & dienstspezifisches TLS / mTLS

- **Tenant-Routing (nur Ausgang)**: `tenant_id` gilt ausschließlich für ausgehende Writer (`headers = { "X-Scope-OrgID" = "..." }` für Mimir/Tempo, `tenant_id = "..."` für Loki). Am OTLP-Receiver wird kein Tenant verlangt oder gesetzt. Bei leerem `tenant_id` entfällt das Attribut/der Header komplett.
- **Secrets nicht auf der Festplatte**: Passwörter, Bearer-Tokens und Inline-`htpasswd`-Inhalte werden beim Start als Umgebungsvariablen exportiert und ausschließlich über `sys.env(...)` referenziert — es landen keine Klartext-Secrets in `generated_config.alloy` und es erfolgt kein Festplattenzugriff pro Anfrage.
- **Ausschlussregeln & Warnungen**:
  - Ausgehende Backends (Mimir, Loki, Tempo): Basic Auth und Bearer-Token schließen sich gegenseitig aus (Abbruch bei Doppelkonfiguration).
  - Eingehender OTLP-Receiver: `htpasswd` und Bearer-Token schließen sich gegenseitig aus (Abbruch bei Doppelkonfiguration); beide dürfen parallel mit mTLS genutzt werden.
  - Authentifizierung über Klartext (`http://`, `tempo_insecure: true` oder Receiver ohne TLS) loggt eine Warnung, bricht aber nicht ab.
- **Eigene Zertifikate je Backend**: Jeder ausgehende Writer akzeptiert eigene CA-Datei (`*_cafile`), Client-Zertifikatspaar (`*_certfile` + `*_keyfile`) und `*_insecure_skip_verify`. Alle konfigurierten Dateien werden vor dem Start auf Vorhandensein und Inhalt geprüft.
- **Einheitliches `server_name`-Attribut**: Alle drei ausgehenden Writer setzen `server_name` aus dem konfigurierten Endpunkt (`tls_config { ... }` bei Mimir/Loki, `tls { ... }` bei Tempo). Zertifikate unter `/ssl` ablegen.

---

## 📁 6. Speicherpfade, Berechtigungen & Validierung

| Pfad / Flag | Zugriff / Zweck |
| :--- | :--- |
| `/config/alloy/generated_config.alloy` | Automatisch generierte Konfigurationsdatei (beschreibbarer `app_config`-Mount). |
| `/config/alloy/*.alloy` | Editierbare Log-Pipeline-Module und optionale eigene Konfigurationsdateien. |
| `/data/alloy` | Persistenter Speicher für Prometheus-WAL und Laufzeitzustand. |
| `/ssl` | Schreibgeschütztes Zertifikatsverzeichnis (`type: ssl`, `read_only: true`). |
| `homeassistant_api: true` | Erforderlich für `/core/api/prometheus` über den Supervisor. |
| `journald: true` | Lesezugriff auf Host-`systemd-journald`-Logs. |
| `udev: true` | Schreibgeschützter `/run/udev`-Mount für `diskstats`-Gerätemetadaten. |

**Validierung vor dem Start:** Die App führt bei jedem Start `alloy validate` aus. Verwaltete Konfigurationen werden zusätzlich mit `alloy fmt --write` normalisiert; eigene Konfigurationen (`custom_config: true`) werden unverändert geprüft.

---

## ⚠️ Haftungsausschluss

Dies ist ein **inoffizielles, unabhängiges Community-Projekt** und steht in keiner Verbindung zu Grafana Labs, Home Assistant / Nabu Casa oder OpenTelemetry und wird von diesen weder unterstützt noch gesponsert.

Alle Produktnamen, Logos und Marken — einschließlich *Grafana*, *Grafana Alloy*, *Grafana Mimir*, *Grafana Loki*, *Grafana Tempo*, *Home Assistant* und *OpenTelemetry* — sind Marken oder eingetragene Marken ihrer jeweiligen Eigentümer. Die Nutzung erfolgt ohne Gewährleistung oder Haftung jeglicher Art.

---

## 📄 Lizenz

Dieses Projekt steht unter der **GNU General Public License v3.0 (GPL-3.0)**.
Details siehe [LICENSE](../LICENSE).