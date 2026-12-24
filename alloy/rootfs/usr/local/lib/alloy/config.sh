#!/usr/bin/env bash

# Copyright (C) 2026 TheSpirit@Spiritscorp
#
# This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

# shellcheck shell=bash disable=SC2034

# ===========================================================================================================================================
# Grafana Alloy App - Option Loading and River Configuration Assembly
# ===========================================================================================================================================
alloy_load_options() {
    log_info "Loading Home Assistant App configuration options..."

    bashio::config.has_value 'instance_name' && INSTANCE_NAME="$(bashio::config 'instance_name')" || INSTANCE_NAME="${DEFAULT_INSTANCE_NAME}"
    bashio::config.has_value 'scrape_interval' && SCRAPE_INTERVAL="$(bashio::config 'scrape_interval')" || SCRAPE_INTERVAL="${DEFAULT_SCRAPE_INTERVAL}"
    bashio::config.has_value 'log_level' && LOG_LEVEL="$(bashio::config 'log_level')" || LOG_LEVEL="${DEFAULT_LOG_LEVEL}"
    bashio::config.has_value 'tenant_id' && TENANT_ID="$(bashio::config 'tenant_id')" || TENANT_ID="${DEFAULT_TENANT_ID}"

    bashio::config.has_value 'ha_metrics_enabled' && HA_METRICS_ENABLED="$(bashio::config 'ha_metrics_enabled')" || HA_METRICS_ENABLED="${DEFAULT_HA_METRICS_ENABLED}"
    bashio::config.has_value 'unix_metrics_enabled' && UNIX_METRICS_ENABLED="$(bashio::config 'unix_metrics_enabled')" || UNIX_METRICS_ENABLED="${DEFAULT_UNIX_METRICS_ENABLED}"
    bashio::config.has_value 'enable_reporting' && ENABLE_REPORTING="$(bashio::config 'enable_reporting')" || ENABLE_REPORTING="${DEFAULT_ENABLE_REPORTING}"
    bashio::config.has_value 'live_debugging' && LIVE_DEBUGGING="$(bashio::config 'live_debugging')" || LIVE_DEBUGGING="${DEFAULT_LIVE_DEBUGGING}"

    bashio::config.has_value 'mimir_endpoint' && MIMIR_ENDPOINT="$(bashio::config 'mimir_endpoint')" || MIMIR_ENDPOINT=""
    bashio::config.has_value 'mimir_username' && MIMIR_USERNAME="$(bashio::config 'mimir_username')" || MIMIR_USERNAME=""
    bashio::config.has_value 'mimir_password' && MIMIR_PASSWORD="$(bashio::config 'mimir_password')" || MIMIR_PASSWORD=""
    bashio::config.has_value 'mimir_bearer_token' && MIMIR_BEARER_TOKEN="$(bashio::config 'mimir_bearer_token')" || MIMIR_BEARER_TOKEN=""
    bashio::config.has_value 'mimir_cafile' && MIMIR_CA_FILE="$(bashio::config 'mimir_cafile')" || MIMIR_CA_FILE=""
    bashio::config.has_value 'mimir_certfile' && MIMIR_CERT_FILE="$(bashio::config 'mimir_certfile')" || MIMIR_CERT_FILE=""
    bashio::config.has_value 'mimir_keyfile' && MIMIR_KEY_FILE="$(bashio::config 'mimir_keyfile')" || MIMIR_KEY_FILE=""
    bashio::config.has_value 'mimir_insecure_skip_verify' && MIMIR_INSECURE_SKIP_VERIFY="$(bashio::config 'mimir_insecure_skip_verify')" || MIMIR_INSECURE_SKIP_VERIFY="${DEFAULT_INSECURE_SKIP_VERIFY}"

    bashio::config.has_value 'loki_endpoint' && LOKI_ENDPOINT="$(bashio::config 'loki_endpoint')" || LOKI_ENDPOINT=""
    bashio::config.has_value 'loki_username' && LOKI_USERNAME="$(bashio::config 'loki_username')" || LOKI_USERNAME=""
    bashio::config.has_value 'loki_password' && LOKI_PASSWORD="$(bashio::config 'loki_password')" || LOKI_PASSWORD=""
    bashio::config.has_value 'loki_bearer_token' && LOKI_BEARER_TOKEN="$(bashio::config 'loki_bearer_token')" || LOKI_BEARER_TOKEN=""
    bashio::config.has_value 'loki_cafile' && LOKI_CA_FILE="$(bashio::config 'loki_cafile')" || LOKI_CA_FILE=""
    bashio::config.has_value 'loki_certfile' && LOKI_CERT_FILE="$(bashio::config 'loki_certfile')" || LOKI_CERT_FILE=""
    bashio::config.has_value 'loki_keyfile' && LOKI_KEY_FILE="$(bashio::config 'loki_keyfile')" || LOKI_KEY_FILE=""
    bashio::config.has_value 'loki_insecure_skip_verify' && LOKI_INSECURE_SKIP_VERIFY="$(bashio::config 'loki_insecure_skip_verify')" || LOKI_INSECURE_SKIP_VERIFY="${DEFAULT_INSECURE_SKIP_VERIFY}"

    bashio::config.has_value 'tempo_endpoint' && TEMPO_ENDPOINT="$(bashio::config 'tempo_endpoint')" || TEMPO_ENDPOINT=""
    bashio::config.has_value 'tempo_protocol' && TEMPO_PROTOCOL="$(bashio::config 'tempo_protocol')" || TEMPO_PROTOCOL="${DEFAULT_TEMPO_PROTOCOL}"
    bashio::config.has_value 'tempo_username' && TEMPO_USERNAME="$(bashio::config 'tempo_username')" || TEMPO_USERNAME=""
    bashio::config.has_value 'tempo_password' && TEMPO_PASSWORD="$(bashio::config 'tempo_password')" || TEMPO_PASSWORD=""
    bashio::config.has_value 'tempo_bearer_token' && TEMPO_BEARER_TOKEN="$(bashio::config 'tempo_bearer_token')" || TEMPO_BEARER_TOKEN=""
    bashio::config.has_value 'tempo_cafile' && TEMPO_CA_FILE="$(bashio::config 'tempo_cafile')" || TEMPO_CA_FILE=""
    bashio::config.has_value 'tempo_certfile' && TEMPO_CERT_FILE="$(bashio::config 'tempo_certfile')" || TEMPO_CERT_FILE=""
    bashio::config.has_value 'tempo_keyfile' && TEMPO_KEY_FILE="$(bashio::config 'tempo_keyfile')" || TEMPO_KEY_FILE=""
    bashio::config.has_value 'tempo_insecure' && TEMPO_INSECURE="$(bashio::config 'tempo_insecure')" || TEMPO_INSECURE="${DEFAULT_TEMPO_INSECURE:-false}"
    bashio::config.has_value 'tempo_insecure_skip_verify' && TEMPO_INSECURE_SKIP_VERIFY="$(bashio::config 'tempo_insecure_skip_verify')" || TEMPO_INSECURE_SKIP_VERIFY="${DEFAULT_INSECURE_SKIP_VERIFY}"
    bashio::config.has_value 'tempo_receiver_cafile' && TEMPO_RECEIVER_CA_FILE="$(bashio::config 'tempo_receiver_cafile')" || TEMPO_RECEIVER_CA_FILE=""
    bashio::config.has_value 'tempo_receiver_certfile' && TEMPO_RECEIVER_CERT_FILE="$(bashio::config 'tempo_receiver_certfile')" || TEMPO_RECEIVER_CERT_FILE=""
    bashio::config.has_value 'tempo_receiver_keyfile' && TEMPO_RECEIVER_KEY_FILE="$(bashio::config 'tempo_receiver_keyfile')" || TEMPO_RECEIVER_KEY_FILE=""
    bashio::config.has_value 'tempo_receiver_htpasswd' && TEMPO_RECEIVER_HTPASSWD="$(bashio::config 'tempo_receiver_htpasswd')" || TEMPO_RECEIVER_HTPASSWD=""
    bashio::config.has_value 'tempo_receiver_bearer_token' && TEMPO_RECEIVER_BEARER_TOKEN="$(bashio::config 'tempo_receiver_bearer_token')" || TEMPO_RECEIVER_BEARER_TOKEN=""

    bashio::config.has_value 'custom_config' && CUSTOM_CONFIG_ENABLED="$(bashio::config 'custom_config')" || CUSTOM_CONFIG_ENABLED="${DEFAULT_CUSTOM_CONFIG}"
    bashio::config.has_value 'custom_config_file' && CUSTOM_CONFIG_FILE="$(bashio::config 'custom_config_file')" || CUSTOM_CONFIG_FILE="${DEFAULT_CUSTOM_CONFIG_FILE}"

    # Export secrets into the process environment so Alloy reads them via sys.env() instead of disk.
    export MIMIR_PASSWORD MIMIR_BEARER_TOKEN \
        LOKI_PASSWORD LOKI_BEARER_TOKEN \
        TEMPO_PASSWORD TEMPO_BEARER_TOKEN \
        TEMPO_RECEIVER_HTPASSWD TEMPO_RECEIVER_BEARER_TOKEN
}

_alloy_select_config() {
    CONFIG_PATH="${ALLOY_CONFIG_PATH}"

    if is_true "${CUSTOM_CONFIG_ENABLED}"; then
        local custom_path
        if [[ "${CUSTOM_CONFIG_FILE}" == /* ]]; then
            custom_path="${CUSTOM_CONFIG_FILE}"
        else
            custom_path="/homeassistant/${CUSTOM_CONFIG_FILE}"
        fi

        if [ ! -f "${custom_path}" ]; then
            log_error "Custom configuration was enabled, but '${custom_path}' does not exist."
            exit 1
        fi

        CONFIG_PATH="${custom_path}"
        log_info "CUSTOM CONFIGURATION ACTIVE: ${CONFIG_PATH}"
    fi

    readonly CONFIG_PATH
}

alloy_prepare_config() {
    _alloy_select_config

    mkdir -p "${ALLOY_STORAGE_PATH}" "${ALLOY_RUNTIME_DIR}" "$(dirname "${ALLOY_CONFIG_PATH}")"
    chmod -R 775 "${ALLOY_STORAGE_PATH}" || true

    if [[ "${CONFIG_PATH}" != "${ALLOY_CONFIG_PATH}" ]]; then
        return 0
    fi

    log_info "Rendering managed Grafana Alloy configuration at ${CONFIG_PATH}..."

    _alloy_render_logging
    _alloy_render_mimir
    _alloy_render_unix_scraper
    _alloy_render_ha_metrics
    _alloy_render_loki
    _alloy_render_tempo

    if [[ -z "${MIMIR_WRITER_CONFIG}" && -z "${LOKI_WRITER_CONFIG}" && -z "${TEMPO_WRITER_CONFIG}" ]]; then
        log_error "No custom configuration enabled and no remote writer (Mimir, Loki, or Tempo) configured. Aborting."
        exit 1
    fi

    cat > "${CONFIG_PATH}" <<EOF_ALLOY
// =====================================================================================
// Grafana Alloy Managed Configuration (Auto-generated from Home Assistant App options)
// =====================================================================================

${LOGGING_CONFIG}

${ALLOY_SELF_CONFIG}

${UNIX_SCRAPER_CONFIG}

${HA_METRICS_CONFIG}

${LOKI_PIPELINE_CONFIG}

${TEMPO_PIPELINE_CONFIG}

// =====================================================================================
// Writers (Remote Backend Endpoints)
// =====================================================================================

${MIMIR_WRITER_CONFIG}

${LOKI_WRITER_CONFIG}

${TEMPO_WRITER_CONFIG}
EOF_ALLOY

    chmod 0640 "${CONFIG_PATH}"
    log_info "Managed Grafana Alloy configuration successfully written to ${CONFIG_PATH}."
}
