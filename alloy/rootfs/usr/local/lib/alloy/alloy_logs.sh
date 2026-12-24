#!/usr/bin/env bash

# Copyright (C) 2026 TheSpirit@Spiritscorp
#
# This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

# shellcheck shell=bash disable=SC2034

# ===========================================================================================================================================
# Grafana Alloy App - Systemd Journal Pipeline and Loki Writer Renderer
# ===========================================================================================================================================

_alloy_render_loki() {
    LOKI_PIPELINE_CONFIG=""
    LOKI_WRITER_CONFIG=""

    if [[ -z "${LOKI_ENDPOINT}" ]]; then
        log_info "Loki log pipeline disabled (no endpoint configured)."
        return 0
    fi

    log_info "Loki journal log pipeline and writer configured -> ${LOKI_ENDPOINT} (tenant=${TENANT_ID:-none})."

    LOKI_PIPELINE_CONFIG="$(cat <<EOF
// -------------------------------------------------------------------------------------
// Systemd Journal log collection and relabeling/filtering pipeline -> Grafana Loki
// -------------------------------------------------------------------------------------
import.file "journal_relabel" {filename = "${ALLOY_MODULES_DIR}/journal.alloy"}
import.file "drop_syslog"     {filename = "${ALLOY_MODULES_DIR}/drop_syslog.alloy"}
import.file "prepare_all"     {filename = "${ALLOY_MODULES_DIR}/prepare.alloy"}
import.file "regex"           {filename = "${ALLOY_MODULES_DIR}/regex.alloy"}
import.file "map_level"       {filename = "${ALLOY_MODULES_DIR}/map_level.alloy"}
import.file "format_level"    {filename = "${ALLOY_MODULES_DIR}/format.alloy"}

journal_relabel.journal_relabel_pipeline "journal_instance" {}
loki.source.journal "journal_scrape" {
  max_age       = "24h0m0s"
  labels        = { job = "journal", level = "unknown" }
  path          = "/var/log/journal"
  relabel_rules = journal_relabel.journal_relabel_pipeline.journal_instance.rules
  forward_to    = [drop_syslog.drop_syslog_pipeline.drop_syslog_stage.receiver]
}

drop_syslog.drop_syslog_pipeline "drop_syslog_stage" {
  forward_to = prepare_all.prepare_all_pipeline.prepare_all_relabel.receiver
}

prepare_all.prepare_all_pipeline "prepare_all_relabel" {
  forward_to = regex.regex_pipeline.regex_relabel.receiver
}

regex.regex_pipeline "regex_relabel" {
  forward_to = map_level.map_level_0_debug_pipeline.map_level_0_debug_relabel.receiver
}

map_level.map_level_0_debug_pipeline "map_level_0_debug_relabel" {
  forward_to = format_level.format_level_pipeline.format_level_relabel.receiver
}

format_level.format_level_pipeline "format_level_relabel" {
  forward_to = loki.write.log_service.receiver
}
EOF
)"

    _alloy_render_endpoint_auth "Loki" "${LOKI_ENDPOINT}" "${LOKI_USERNAME}" "${LOKI_PASSWORD}" "LOKI_PASSWORD" "${LOKI_BEARER_TOKEN}" "LOKI_BEARER_TOKEN"
    _alloy_render_tls_block "Loki" "tls_config" "${LOKI_ENDPOINT}" "${LOKI_CA_FILE}" "${LOKI_CERT_FILE}" "${LOKI_KEY_FILE}" "${LOKI_INSECURE_SKIP_VERIFY}"
    _alloy_render_tenant_block "attribute"
    
    LOKI_WRITER_CONFIG="$(cat <<EOF
// -------------------------------------------------------------------------------------
// Forward logs to Grafana Loki
// -------------------------------------------------------------------------------------
loki.write "log_service" {
  endpoint {
    url          = "${LOKI_ENDPOINT}"
    batch_size   = "5MiB"
    batch_wait   = "5s"
    enable_http2 = true
${AUTH_BLOCK}
${TLS_BLOCK}
${TENANT_BLOCK}
  }
  external_labels = { "instance" = "${INSTANCE_NAME}" }
}
EOF
)"
}
