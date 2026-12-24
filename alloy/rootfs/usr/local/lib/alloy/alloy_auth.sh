#!/usr/bin/env bash

# Copyright (C) 2026 TheSpirit@Spiritscorp
#
# This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

# shellcheck shell=bash disable=SC2034

# ===========================================================================================================================================
# Grafana Alloy App - Authentication Helpers (Basic Auth, Bearer Token, Inline htpasswd)
# All secrets are referenced strictly via sys.env() so plaintext values never land on disk.
# ===========================================================================================================================================

_alloy_warn_plaintext_auth() {
    local service_name="$1"
    local reason="$2"
    log_warning "${service_name}: Authentication is configured over plaintext transport (${reason}). Restrict traffic to trusted networks or enable TLS."
}

# -------------------------------------------------------------------------------------------------------------------------------------------
# Endpoint auth renderer for prometheus.remote_write (Mimir) and loki.write (Loki).
# Mutually exclusive: basic_auth vs. bearer_token. Writes rendered snippet directly into AUTH_BLOCK.
# -------------------------------------------------------------------------------------------------------------------------------------------
_alloy_render_endpoint_auth() {
    local service_name="$1"
    local endpoint="$2"
    local user="$3"
    local pass="$4"
    local pass_env="$5"
    local bearer="$6"
    local bearer_env="$7"

    AUTH_BLOCK=""

    local has_basic="false"
    local has_bearer="false"
    [[ -n "${user}" || -n "${pass}" ]] && has_basic="true"
    [[ -n "${bearer}" ]] && has_bearer="true"

    if [[ "${has_basic}" == "true" && "${has_bearer}" == "true" ]]; then
        log_error "${service_name} auth error: cannot combine Basic auth (username/password) and Bearer token."
        exit 1
    fi

    if [[ "${has_bearer}" == "true" ]]; then
        if [[ "${endpoint}" == http://* ]]; then
            _alloy_warn_plaintext_auth "${service_name}" "http:// endpoint"
        fi
        log_info "${service_name}: Bearer token auth enabled (via ${bearer_env})."
        AUTH_BLOCK="    bearer_token = sys.env(\"${bearer_env}\")"
        return 0
    fi

    if [[ -n "${user}" && -n "${pass}" ]]; then
        if [[ "${endpoint}" == http://* ]]; then
            _alloy_warn_plaintext_auth "${service_name}" "http:// endpoint"
        fi
        log_info "${service_name}: Basic auth enabled for user '${user}'."
        AUTH_BLOCK="$(cat <<EOF
    basic_auth {
      username = "${user}"
      password = sys.env("${pass_env}")
    }
EOF
)"
    elif [[ "${has_basic}" == "true" ]]; then
        log_warning "${service_name}: Incomplete basic auth credentials (both username and password are required); skipping basic_auth."
    fi
}

# -------------------------------------------------------------------------------------------------------------------------------------------
# OpenTelemetry client auth renderer (Tempo exporter). Mutually exclusive: otelcol.auth.basic (client_auth) vs. otelcol.auth.bearer.
# Writes rendered snippets into OTEL_AUTH_COMPONENT and OTEL_AUTH_REF.
# -------------------------------------------------------------------------------------------------------------------------------------------
_alloy_render_otel_client_auth() {
    local service_name="$1"
    local user="$2"
    local pass="$3"
    local pass_env="$4"
    local bearer="$5"
    local bearer_env="$6"
    local component_label="$7"
    local is_plaintext="$8"

    OTEL_AUTH_COMPONENT=""
    OTEL_AUTH_REF=""

    local has_basic="false"
    local has_bearer="false"
    [[ -n "${user}" || -n "${pass}" ]] && has_basic="true"
    [[ -n "${bearer}" ]] && has_bearer="true"

    if [[ "${has_basic}" == "true" && "${has_bearer}" == "true" ]]; then
        log_error "${service_name} auth error: cannot combine Basic auth (username/password) and Bearer token."
        exit 1
    fi

    if [[ "${has_bearer}" == "true" ]]; then
        if [[ "${is_plaintext}" == "true" ]]; then
            _alloy_warn_plaintext_auth "${service_name}" "tempo_insecure=true or http://"
        fi
        log_info "${service_name}: Bearer token auth enabled (via ${bearer_env})."
        OTEL_AUTH_COMPONENT="$(cat <<EOF
otelcol.auth.bearer "${component_label}" {
  token = sys.env("${bearer_env}")
}
EOF
)"
        OTEL_AUTH_REF="    auth     = otelcol.auth.bearer.${component_label}.handler"
        return 0
    fi

    if [[ -n "${user}" && -n "${pass}" ]]; then
        if [[ "${is_plaintext}" == "true" ]]; then
            _alloy_warn_plaintext_auth "${service_name}" "tempo_insecure=true or http://"
        fi
        log_info "${service_name}: Basic auth enabled for user '${user}'."
        OTEL_AUTH_COMPONENT="$(cat <<EOF
otelcol.auth.basic "${component_label}" {
  client_auth {
    username = "${user}"
    password = sys.env("${pass_env}")
  }
}
EOF
)"
        OTEL_AUTH_REF="    auth     = otelcol.auth.basic.${component_label}.handler"
    elif [[ "${has_basic}" == "true" ]]; then
        log_warning "${service_name}: Incomplete basic auth credentials (both username and password are required); skipping otelcol.auth.basic."
    fi
}

# -------------------------------------------------------------------------------------------------------------------------------------------
# OpenTelemetry server auth renderer (Tempo OTLP receiver). Mutually exclusive: otelcol.auth.basic (inline htpasswd) vs. otelcol.auth.bearer.
# Both options can be combined with mTLS (client_ca_file). Writes rendered snippets into OTEL_RECEIVER_AUTH_COMPONENT and OTEL_RECEIVER_AUTH_REF.
# -------------------------------------------------------------------------------------------------------------------------------------------
_alloy_render_otel_receiver_auth() {
    local service_name="$1"
    local htpasswd_inline="$2"
    local htpasswd_env="$3"
    local bearer="$4"
    local bearer_env="$5"
    local component_label="$6"
    local has_tls="$7"

    OTEL_RECEIVER_AUTH_COMPONENT=""
    OTEL_RECEIVER_AUTH_REF=""

    if [[ -n "${htpasswd_inline}" && -n "${bearer}" ]]; then
        log_error "${service_name} auth error: cannot combine htpasswd and Bearer token."
        exit 1
    fi

    if [[ -n "${htpasswd_inline}" ]]; then
        if [[ "${has_tls}" != "true" ]]; then
            _alloy_warn_plaintext_auth "${service_name}" "receiver TLS inactive"
        fi
        log_info "${service_name}: Basic auth enabled (inline htpasswd via ${htpasswd_env})."
        OTEL_RECEIVER_AUTH_COMPONENT="$(cat <<EOF
otelcol.auth.basic "${component_label}" {
  htpasswd {
    inline = sys.env("${htpasswd_env}")
  }
}
EOF
)"$'\n'
        OTEL_RECEIVER_AUTH_REF=$'\n'"    auth     = otelcol.auth.basic.${component_label}.handler"
        return 0
    fi

    if [[ -n "${bearer}" ]]; then
        if [[ "${has_tls}" != "true" ]]; then
            _alloy_warn_plaintext_auth "${service_name}" "receiver TLS inactive"
        fi
        log_info "${service_name}: Bearer token auth enabled (via ${bearer_env})."
        OTEL_RECEIVER_AUTH_COMPONENT="$(cat <<EOF
otelcol.auth.bearer "${component_label}" {
  token = sys.env("${bearer_env}")
}
EOF
)"$'\n'
        OTEL_RECEIVER_AUTH_REF=$'\n'"    auth     = otelcol.auth.bearer.${component_label}.handler"
    fi
}
