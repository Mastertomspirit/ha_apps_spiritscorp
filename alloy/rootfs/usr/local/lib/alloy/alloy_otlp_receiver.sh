#!/usr/bin/env bash

# Copyright (C) 2026 TheSpirit@Spiritscorp
#
# This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

# shellcheck shell=bash disable=SC2034

# ===========================================================================================================================================
# Grafana Alloy App - OpenTelemetry (OTLP) Receiver and Batch Pipeline Renderer
# ===========================================================================================================================================

# ===========================================================================================================================================
# Validates and renders server-side TLS/mTLS for otelcol.receiver.otlp. Writes SERVER_TLS_BLOCK and SERVER_TLS_ACTIVE ("true"|"false").
# ===========================================================================================================================================
_alloy_render_server_tls_block() {
    local service_name="$1"
    local ca_file="$2"
    local cert_file="$3"
    local key_file="$4"

    SERVER_TLS_BLOCK=""
    SERVER_TLS_ACTIVE="false"

    if [[ -z "${ca_file}" && -z "${cert_file}" && -z "${key_file}" ]]; then
        log_warning "${service_name}: TLS inactive (plaintext OTLP on 0.0.0.0:4317/4318). Restrict access to trusted networks or place a TLS proxy in front."
        return 0
    fi

    if [[ -z "${cert_file}" || -z "${key_file}" ]]; then
        if [[ -n "${ca_file}" && -z "${cert_file}" && -z "${key_file}" ]]; then
            log_error "${service_name} TLS error: client CA ('tempo_receiver_cafile') requires both certfile and keyfile."
        else
            log_error "${service_name} TLS error: incomplete server certificate pair (certfile='${cert_file}', keyfile='${key_file}')."
        fi
        exit 1
    fi

    require_nonempty_file "${service_name} TLS error: certfile" "${cert_file}" || exit 1
    require_nonempty_file "${service_name} TLS error: keyfile" "${key_file}" || exit 1

    SERVER_TLS_ACTIVE="true"

    if [[ -n "${ca_file}" ]]; then
        require_nonempty_file "${service_name} TLS error: cafile" "${ca_file}" || exit 1
        log_info "${service_name}: mTLS active (Cert: ${cert_file}, Client CA: ${ca_file})."
        SERVER_TLS_BLOCK=$'\n'"$(cat <<EOF
    tls {
      cert_file      = "${cert_file}"
      key_file       = "${key_file}"
      client_ca_file = "${ca_file}"
    }
EOF
)"
    else
        log_info "${service_name}: Server TLS active (Cert: ${cert_file})."
        SERVER_TLS_BLOCK=$'\n'"$(cat <<EOF
    tls {
      cert_file = "${cert_file}"
      key_file  = "${key_file}"
    }
EOF
)"
    fi
}

# ===========================================================================================================================================
# Renders the OTLP receiver and batch processor pipeline into TEMPO_PIPELINE_CONFIG.
# Optional log/metric exporter targets are accepted so OTLP log/metric forwarding can be attached later.
# ===========================================================================================================================================
_alloy_render_tempo_receiver() {
    local trace_target="$1"
    local log_target="${2:-}"
    local metric_target="${3:-}"

    _alloy_render_server_tls_block "Tempo receiver" "${TEMPO_RECEIVER_CA_FILE}" "${TEMPO_RECEIVER_CERT_FILE}" "${TEMPO_RECEIVER_KEY_FILE}"

    _alloy_render_otel_receiver_auth "Tempo receiver" "${TEMPO_RECEIVER_HTPASSWD}" "TEMPO_RECEIVER_HTPASSWD" "${TEMPO_RECEIVER_BEARER_TOKEN}" "TEMPO_RECEIVER_BEARER_TOKEN" "tempo_receiver_auth" "${SERVER_TLS_ACTIVE}"

    local receiver_outputs="    traces = [otelcol.processor.batch.tempo_batch.input]"
    local batch_outputs="    traces = [${trace_target}]"

    # Extension points for future OTLP logs/metrics ingestion (currently unused).
    if [[ -n "${log_target}" ]]; then
        receiver_outputs+=$'\n'"    logs    = [otelcol.processor.batch.tempo_batch.input]"
        batch_outputs+=$'\n'"    logs    = [${log_target}]"
    fi
    if [[ -n "${metric_target}" ]]; then
        receiver_outputs+=$'\n'"    metrics = [otelcol.processor.batch.tempo_batch.input]"
        batch_outputs+=$'\n'"    metrics = [${metric_target}]"
    fi

    TEMPO_PIPELINE_CONFIG="$(cat <<EOF
// -------------------------------------------------------------------------------------
// OpenTelemetry (OTLP) trace receiver and batch processor -> Grafana Tempo
// -------------------------------------------------------------------------------------
${OTEL_RECEIVER_AUTH_COMPONENT}otelcol.receiver.otlp "tempo_receiver" {
  grpc {
    endpoint = "0.0.0.0:4317"${OTEL_RECEIVER_AUTH_REF}${SERVER_TLS_BLOCK}
  }
  http {
    endpoint = "0.0.0.0:4318"${OTEL_RECEIVER_AUTH_REF}${SERVER_TLS_BLOCK}
  }
  output {
${receiver_outputs}
  }
}

otelcol.processor.batch "tempo_batch" {
  output {
${batch_outputs}
  }
}
EOF
)"
}
