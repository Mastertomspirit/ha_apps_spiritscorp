#!/usr/bin/env bash

# Copyright (C) 2026 TheSpirit@Spiritscorp
#
# This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

# shellcheck shell=bash disable=SC2034

# ===========================================================================================================================================
# Grafana Alloy App - Metrics Collectors and Mimir Remote-Write Renderer
# ===========================================================================================================================================

_alloy_render_unix_scraper() {
    UNIX_SCRAPER_CONFIG=""

    if [[ -z "${MIMIR_ENDPOINT}" ]] || ! is_true "${UNIX_METRICS_ENABLED}"; then
        return 0
    fi

    log_info "Unix host metrics scraper enabled (interval=${SCRAPE_INTERVAL})."

    UNIX_SCRAPER_CONFIG="$(cat <<EOF
// -------------------------------------------------------------------------------------
// Unix / Host system metrics exporter (node_exporter) -> Grafana Mimir
// -------------------------------------------------------------------------------------
prometheus.exporter.unix "unix_host_metrics" {
  include_exporter_metrics = true
  disable_collectors       = ["ipvs", "btrfs", "infiniband", "xfs", "zfs"]
  enable_collectors        = ["meminfo", "ethtool", "network_route", "netstat", "powersupply", "processes", "tcpstat", "zoneinfo"]
  filesystem {
    fs_types_exclude     = "^(autofs|binfmt_misc|bpf|cgroup2?|configfs|debugfs|devpts|devtmpfs|tmpfs|fusectl|hugetlbfs|iso9660|mqueue|nsfs|overlay|proc|procfs|pstore|rpc_pipefs|securityfs|selinuxfs|squashfs|sysfs|tracefs)$"
    mount_points_exclude = "^/(dev|proc|run/credentials/.+|sys|var/lib/docker/.+)($|/)"
    mount_timeout        = "5s"
  }
  cpu { info = true }
  netclass { ignored_devices = "^(veth.*|cali.*|[a-f0-9]{15})$" }
  netdev { device_exclude    = "^(veth.*|cali.*|[a-f0-9]{15})$" }
}
discovery.relabel "host" {
  targets = prometheus.exporter.unix.unix_host_metrics.targets
  rule {
    target_label = "job"
    replacement  = "system_metrics"
  }
}
prometheus.scrape "unix_metrics" {
  targets         = discovery.relabel.host.output
  forward_to      = [prometheus.remote_write.metric_service.receiver]
  scrape_interval = "${SCRAPE_INTERVAL}"
}
EOF
)"
}

_alloy_render_ha_metrics() {
    HA_METRICS_CONFIG=""

    if [[ -z "${MIMIR_ENDPOINT}" ]] || ! is_true "${HA_METRICS_ENABLED}"; then
        return 0
    fi

    log_info "Home Assistant Core metrics scraper enabled (interval=${SCRAPE_INTERVAL})."

    HA_METRICS_CONFIG="$(cat <<EOF
// -------------------------------------------------------------------------------------
// Scrape Home Assistant Core /api/prometheus via Supervisor API -> Grafana Mimir
// -------------------------------------------------------------------------------------
prometheus.scrape "homeassistant" {
  forward_to      = [prometheus.remote_write.metric_service.receiver]
  scrape_interval = "${SCRAPE_INTERVAL}"
  metrics_path    = "/core/api/prometheus"
  scheme          = "http"
  bearer_token    = sys.env("SUPERVISOR_TOKEN")
  targets = [
    {
      "__address__" = "supervisor:80",
      "instance"    = "${INSTANCE_NAME}",
      "hostname"    = "${INSTANCE_HOSTNAME}",
      "component"   = "homeassistant-prometheus",
    },
  ]
}
EOF
)"
}

_alloy_render_mimir() {
    ALLOY_SELF_CONFIG=""
    MIMIR_WRITER_CONFIG=""

    if [[ -z "${MIMIR_ENDPOINT}" ]]; then
        log_info "Mimir metrics pipeline disabled (no endpoint configured)."
        return 0
    fi

    log_info "Mimir metrics writer configured -> ${MIMIR_ENDPOINT} (tenant=${TENANT_ID:-none})."

    ALLOY_SELF_CONFIG="$(cat <<EOF
// -------------------------------------------------------------------------------------
// Grafana Alloy internal self-metrics exporter -> Grafana Mimir
// -------------------------------------------------------------------------------------
prometheus.exporter.self "alloy_self" {}

prometheus.scrape "alloy_metrics" {
  targets         = prometheus.exporter.self.alloy_self.targets
  forward_to      = [prometheus.remote_write.metric_service.receiver]
  scrape_interval = "${SCRAPE_INTERVAL}"
  job_name        = "alloy_metrics"
}
EOF
)"

    _alloy_render_endpoint_auth "Mimir" "${MIMIR_ENDPOINT}" "${MIMIR_USERNAME}" "${MIMIR_PASSWORD}" "MIMIR_PASSWORD" "${MIMIR_BEARER_TOKEN}" "MIMIR_BEARER_TOKEN"
    _alloy_render_tls_block "Mimir" "tls_config" "${MIMIR_ENDPOINT}" "${MIMIR_CA_FILE}" "${MIMIR_CERT_FILE}" "${MIMIR_KEY_FILE}" "${MIMIR_INSECURE_SKIP_VERIFY}"
    _alloy_render_tenant_block

    MIMIR_WRITER_CONFIG="$(cat <<EOF
// -------------------------------------------------------------------------------------
// Forward Prometheus metrics to Grafana Mimir via Remote-Write
// -------------------------------------------------------------------------------------
prometheus.remote_write "metric_service" {
  endpoint {
    url          = "${MIMIR_ENDPOINT}"
    enable_http2 = true
${AUTH_BLOCK}
${TLS_BLOCK}
    write_relabel_config {
      target_label = "instance"
      replacement  = "${INSTANCE_NAME}"
    }
${TENANT_BLOCK}
  }
  wal {
    truncate_frequency = "2h"
    max_keepalive_time = "24h"
    min_keepalive_time = "120m"
  }
}
EOF
)"
}
