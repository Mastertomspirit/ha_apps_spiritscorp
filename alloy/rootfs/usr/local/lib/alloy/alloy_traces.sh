#!/usr/bin/env bash

# Copyright (C) 2026 TheSpirit@Spiritscorp
#
# This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

# shellcheck shell=bash disable=SC2034

# ===========================================================================================================================================
# Grafana Alloy App - Tempo Exporter Renderer
# ===========================================================================================================================================

_alloy_render_tempo() {
    TEMPO_PIPELINE_CONFIG=""
    TEMPO_WRITER_CONFIG=""

    if [[ -z "${TEMPO_ENDPOINT}" ]]; then
        log_info "Tempo tracing pipeline disabled (no endpoint configured)."
        return 0
    fi

    local exporter_component exporter_target
    if [[ "${TEMPO_PROTOCOL}" == "https" ]]; then
        exporter_component="otelcol.exporter.otlphttp"
        exporter_target="otelcol.exporter.otlphttp.tempo_service.input"
    else
        exporter_component="otelcol.exporter.otlp"
        exporter_target="otelcol.exporter.otlp.tempo_service.input"
    fi

    log_info "Tempo tracing pipeline configured -> ${TEMPO_ENDPOINT} (protocol=${TEMPO_PROTOCOL}, tenant=${TENANT_ID:-none})."

    # Evaluate exporter TLS first so auth checks know whether transport is plaintext.
    local is_plaintext="false"
    TLS_BLOCK=""
    if is_true "${TEMPO_INSECURE}" || [[ "${TEMPO_ENDPOINT}" == http://* ]]; then
        if [[ "${TEMPO_ENDPOINT}" == https://* ]]; then
            log_error "Tempo TLS error: tempo_insecure=true cannot be used with an https:// endpoint ('${TEMPO_ENDPOINT}')."
            exit 1
        fi
        if [[ -n "${TEMPO_CA_FILE}" || -n "${TEMPO_CERT_FILE}" || -n "${TEMPO_KEY_FILE}" ]]; then
            log_error "Tempo TLS error: plaintext transport (tempo_insecure=true or http://) cannot be combined with cafile, certfile, or keyfile."
            exit 1
        fi
        is_plaintext="true"
        if ! is_true "${TEMPO_INSECURE_SKIP_VERIFY}"; then
            log_info "Tempo: Setting insecure_skip_verify=true alongside insecure=true."
        fi
        log_warning "Tempo: TLS is disabled (insecure=true, insecure_skip_verify=true); traces will be sent unencrypted."
        TLS_BLOCK="$(cat <<'EOF'
    tls {
      insecure             = true
      insecure_skip_verify = true
    }
EOF
)"
    else
        _alloy_render_tls_block "Tempo" "tls" "${TEMPO_ENDPOINT}" "${TEMPO_CA_FILE}" "${TEMPO_CERT_FILE}" "${TEMPO_KEY_FILE}" "${TEMPO_INSECURE_SKIP_VERIFY}"
    fi

    _alloy_render_otel_client_auth "Tempo" "${TEMPO_USERNAME}" "${TEMPO_PASSWORD}" "TEMPO_PASSWORD" "${TEMPO_BEARER_TOKEN}" "TEMPO_BEARER_TOKEN" "tempo_auth" "${is_plaintext}"

    _alloy_render_tempo_receiver "${exporter_target}"
    _alloy_render_tenant_block

    TEMPO_WRITER_CONFIG="$(cat <<EOF
// -------------------------------------------------------------------------------------
// Forward traces to Grafana Tempo via ${exporter_component} (${TEMPO_PROTOCOL^^})
// -------------------------------------------------------------------------------------
${OTEL_AUTH_COMPONENT}

${exporter_component} "tempo_service" {
  client {
    endpoint = "${TEMPO_ENDPOINT}"
${OTEL_AUTH_REF}
${TLS_BLOCK}
${TENANT_BLOCK}
  }
}
EOF
)"
}
