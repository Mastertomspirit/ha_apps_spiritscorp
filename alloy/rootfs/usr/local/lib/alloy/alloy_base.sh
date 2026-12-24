#!/usr/bin/env bash

# Copyright (C) 2026 TheSpirit@Spiritscorp
#
# This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

# shellcheck shell=bash disable=SC2034

# ===========================================================================================================================================
# Grafana Alloy App - Shared Helpers and Base Runtime Blocks
# ===========================================================================================================================================

# -------------------------------------------------------------------------------------------------------------------------------------------
# Per-service client TLS validation and rendering ("tls_config" for Mimir/Loki, "tls" for Tempo)
# Writes rendered snippet directly into TLS_BLOCK to avoid subshell capture issues.
# -------------------------------------------------------------------------------------------------------------------------------------------
_alloy_render_tls_block() {
    local service_name="$1"
    local block_name="$2"
    local endpoint="$3"
    local ca_file="$4"
    local cert_file="$5"
    local key_file="$6"
    local insecure_skip_verify="$7"

    TLS_BLOCK=""

    local has_ca="false"
    local has_cert="false"
    local skip_verify="false"

    if is_true "${insecure_skip_verify}"; then
        skip_verify="true"
    fi

    if [[ -n "${ca_file}" ]]; then
        require_nonempty_file "${service_name} TLS error: configured cafile" "${ca_file}" || exit 1
        has_ca="true"
    fi

    if [[ -n "${cert_file}" || -n "${key_file}" ]]; then
        if [[ -z "${cert_file}" || -z "${key_file}" ]]; then
            log_error "${service_name} TLS error: incomplete client certificate pair (certfile='${cert_file}', keyfile='${key_file}')."
            exit 1
        fi
        require_nonempty_file "${service_name} TLS error: certfile" "${cert_file}" || exit 1
        require_nonempty_file "${service_name} TLS error: keyfile" "${key_file}" || exit 1
        has_cert="true"
    fi

    if [[ "${has_ca}" != "true" && "${has_cert}" != "true" && "${skip_verify}" != "true" ]]; then
        log_info "${service_name}: Client TLS inactive."
        return 0
    fi

    if [[ "${skip_verify}" == "true" ]]; then
        log_warning "${service_name}: TLS certificate verification is disabled (insecure_skip_verify=true)."
    fi

    # Strip optional scheme (http/https) and port/path so gRPC endpoints like host:4317 yield a clean SNI hostname.
    local server_name
    server_name="$(echo "${endpoint}" | sed -E 's|^(https?://)?([^/:]+).*|\2|')"

    if [[ "${has_ca}" == "true" && "${has_cert}" == "true" ]]; then
        log_info "${service_name}: Client TLS active (CA: ${ca_file}, Cert: ${cert_file})."
        TLS_BLOCK="$(cat <<EOF
    ${block_name} {
      ca_file              = "${ca_file}"
      cert_file            = "${cert_file}"
      key_file             = "${key_file}"
      server_name          = "${server_name}"
      insecure_skip_verify = ${skip_verify}
    }
EOF
)"
    elif [[ "${has_ca}" == "true" ]]; then
        log_info "${service_name}: Server CA verification active (CA: ${ca_file})."
        TLS_BLOCK="$(cat <<EOF
    ${block_name} {
      ca_file              = "${ca_file}"
      server_name          = "${server_name}"
      insecure_skip_verify = ${skip_verify}
    }
EOF
)"
    elif [[ "${has_cert}" == "true" ]]; then
        log_info "${service_name}: Client certificate active (Cert: ${cert_file})."
        TLS_BLOCK="$(cat <<EOF
    ${block_name} {
      cert_file            = "${cert_file}"
      key_file             = "${key_file}"
      server_name          = "${server_name}"
      insecure_skip_verify = ${skip_verify}
    }
EOF
)"
    else
        TLS_BLOCK="$(cat <<EOF
    ${block_name} {
      server_name          = "${server_name}"
      insecure_skip_verify = true
    }
EOF
)"
    fi
}

# -------------------------------------------------------------------------------------------------------------------------------------------
# Tenant header/attribute helper (for outgoing Mimir, Loki, and Tempo writers)
# Mode: "header" (default, X-Scope-OrgID) or "attribute" (Loki tenant_id).
# -------------------------------------------------------------------------------------------------------------------------------------------
_alloy_render_tenant_block() {
    local mode="${1:-header}"
    TENANT_BLOCK=""

    if [[ -n "${TENANT_ID}" ]]; then
        if [[ "${mode}" == "attribute" ]]; then
            TENANT_BLOCK="$(cat <<EOF
    tenant_id = "${TENANT_ID}"
EOF
)"
        else
            TENANT_BLOCK="$(cat <<EOF
    headers = { "X-Scope-OrgID" = "${TENANT_ID}" }
EOF
)"
        fi
    fi
}

# -------------------------------------------------------------------------------------------------------------------------------------------
# Base Runtime Blocks (Live Debugging & Internal Logging)
# Note: Usage reporting is controlled via --disable-reporting CLI flag in start.sh.
# -------------------------------------------------------------------------------------------------------------------------------------------
_alloy_render_logging() {
    local write_target="[]"
    local alloy_log_process=""

    if [[ -n "${LOKI_ENDPOINT}" ]]; then
        write_target="[loki.process.addJob.receiver]"
        alloy_log_process="$(cat <<'EOF'

loki.process "addJob" {
  forward_to = [regex.regex_pipeline.regex_relabel.receiver]

  stage.static_labels {
    values = { job = "alloy" }
  }
}
EOF
)"
        log_info "Alloy logging configured (level=${LOG_LEVEL}, tagging job='alloy' and forwarding to Loki)."
    else
        log_info "Alloy logging configured (level=${LOG_LEVEL}, write_to=[])."
    fi

    LOGGING_CONFIG="$(cat <<EOF
// -------------------------------------------------------------------------------------
// Live debugging endpoint configuration (toggleable via App options)
// -------------------------------------------------------------------------------------
livedebugging {
  enabled = ${LIVE_DEBUGGING}
}

// -------------------------------------------------------------------------------------
// Internal Grafana Alloy runtime logging
// -------------------------------------------------------------------------------------
logging {
  level    = "${LOG_LEVEL}"
  format   = "logfmt"
  write_to = ${write_target}
}
${alloy_log_process}
EOF
)"
}
