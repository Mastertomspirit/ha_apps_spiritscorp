#!/usr/bin/env bash

# Copyright (C) 2026 TheSpirit@Spiritscorp
#
# This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

# shellcheck shell=bash disable=SC2034

# ===========================================================================================================================================
# Grafana Alloy App - Common Functions and Defaults
# ===========================================================================================================================================

set -Eeuo pipefail

# -------------------------------------------------------------------------------------------------------------------------------------------
# Central defaults.
# Optional Home Assistant App settings remain hidden from default UI options unless explicitly configured.
# -------------------------------------------------------------------------------------------------------------------------------------------
readonly APP_VERSION="${BUILD_VERSION:-unknown}"
readonly ALLOY_CORE_VERSION="${ALLOY_VERSION:-unknown}"

readonly INSTANCE_HOSTNAME=constants.hostname
readonly DEFAULT_INSTANCE_NAME="homeassistant"
readonly DEFAULT_SCRAPE_INTERVAL="30s"
readonly DEFAULT_LOG_LEVEL="warn"
readonly DEFAULT_HA_METRICS_ENABLED="true"
readonly DEFAULT_UNIX_METRICS_ENABLED="true"
readonly DEFAULT_ENABLE_REPORTING="false"
readonly DEFAULT_LIVE_DEBUGGING="false"
readonly DEFAULT_INSECURE_SKIP_VERIFY="false"
readonly DEFAULT_TEMPO_INSECURE="false"
readonly DEFAULT_TENANT_ID=""
readonly DEFAULT_TEMPO_PROTOCOL="otlp"
readonly DEFAULT_CUSTOM_CONFIG="false"
readonly DEFAULT_CUSTOM_CONFIG_FILE="config.alloy"

readonly ALLOY_STORAGE_PATH="${ALLOY_STORAGE_PATH:-/data/alloy}"
readonly ALLOY_CONFIG_PATH="${ALLOY_CONFIG_PATH:-/config/alloy/generated_config.alloy}"
readonly ALLOY_MODULES_SRC_DIR="${ALLOY_MODULES_SRC_DIR:-/usr/local/lib/alloy/modules}"
readonly ALLOY_MODULES_DIR="${ALLOY_MODULES_DIR:-/config/alloy}"
readonly ALLOY_RUNTIME_DIR="${ALLOY_RUNTIME_DIR:-/run/alloy}"

readonly ALLOY_PORT="12345"
export ALLOY_INTERNAL_PORT="12346"

_alloy_auth_mode_label() {
    local user="${1:-}"
    local pass="${2:-}"
    local bearer="${3:-}"
    local htpasswd="${4:-}"

    if [[ -n "${htpasswd}" ]]; then
        printf 'htpasswd'
    elif [[ -n "${bearer}" ]]; then
        printf 'bearer'
    elif [[ -n "${user}" && -n "${pass}" ]]; then
        printf 'basic'
    elif [[ -n "${user}" || -n "${pass}" ]]; then
        printf 'basic (incomplete)'
    else
        printf 'none'
    fi
}

_alloy_receiver_tls_label() {
    if [[ -n "${TEMPO_RECEIVER_CA_FILE}" && -n "${TEMPO_RECEIVER_CERT_FILE}" && -n "${TEMPO_RECEIVER_KEY_FILE}" ]]; then
        printf 'mTLS'
    elif [[ -n "${TEMPO_RECEIVER_CERT_FILE}" && -n "${TEMPO_RECEIVER_KEY_FILE}" ]]; then
        printf 'TLS'
    else
        printf 'plaintext'
    fi
}

# ---------------------------------------------------------------------
# Prints a Grafana-style startup banner without timestamps or log level prefixes.
# ---------------------------------------------------------------------
# Prints a Grafana-style startup banner without timestamps or log level prefixes.
print_startup_banner() {
    local green=$'\033[32m'
    local blue=$'\033[34m' # Tipp: '\033[94m' für besseren Kontrast auf dunklem Hintergrund
    local reset=$'\033[0m'
    if [[ -n "${NO_COLOR:-}" ]]; then
        green=""
        blue=""
        reset=""
    fi

    local arch mode_label mimir_line loki_line tempo_line
    arch="$(uname -m)"

    if [[ "${CONFIG_PATH}" != "${ALLOY_CONFIG_PATH}" ]]; then
        mode_label="custom (${CONFIG_PATH})"
    else
        mode_label="managed (${CONFIG_PATH})"
    fi

    if [[ -n "${MIMIR_ENDPOINT}" ]]; then
        mimir_line="enabled -> ${MIMIR_ENDPOINT} (auth=$(_alloy_auth_mode_label "${MIMIR_USERNAME}" "${MIMIR_PASSWORD}" "${MIMIR_BEARER_TOKEN}"))"
    else
        mimir_line="disabled"
    fi

    if [[ -n "${LOKI_ENDPOINT}" ]]; then
        loki_line="enabled -> ${LOKI_ENDPOINT} (auth=$(_alloy_auth_mode_label "${LOKI_USERNAME}" "${LOKI_PASSWORD}" "${LOKI_BEARER_TOKEN}"))"
    else
        loki_line="disabled"
    fi

    if [[ -n "${TEMPO_ENDPOINT}" ]]; then
        local exp_auth recv_auth recv_tls
        exp_auth="$(_alloy_auth_mode_label "${TEMPO_USERNAME}" "${TEMPO_PASSWORD}" "${TEMPO_BEARER_TOKEN}")"
        recv_auth="$(_alloy_auth_mode_label "" "" "${TEMPO_RECEIVER_BEARER_TOKEN}" "${TEMPO_RECEIVER_HTPASSWD}")"
        recv_tls="$(_alloy_receiver_tls_label)"
        tempo_line="enabled -> ${TEMPO_ENDPOINT} (protocol=${TEMPO_PROTOCOL}, exporter_auth=${exp_auth}, receiver=${recv_tls}/${recv_auth})"
    else
        tempo_line="disabled"
    fi

    printf '%s-----------------------------------------------------------%s\n' "${green}" "${reset}"
    printf '%s App: Grafana Alloy%s\n' "${blue}" "${reset}"
    printf '%s Telemetry collector for metrics, logs, and traces%s\n' "${blue}" "${reset}"
    printf '%s-----------------------------------------------------------%s\n' "${green}" "${reset}"
    printf '%s App version     : %s%s\n' "${blue}" "${BUILD_VERSION:-unknown}" "${reset}"
    printf '%s Alloy version   : %s%s\n' "${blue}" "${ALLOY_VERSION:-unknown}" "${reset}"
    printf '%s Architecture    : %s%s\n' "${blue}" "${arch}" "${reset}"
    printf '%s Config mode     : %s%s\n' "${blue}" "${mode_label}" "${reset}"
    printf '%s Instance        : %s%s\n' "${blue}" "${INSTANCE_NAME}" "${reset}"
    printf '%s Log level       : %s | Scrape interval: %s%s\n' "${blue}" "${LOG_LEVEL}" "${SCRAPE_INTERVAL}" "${reset}"
    printf '%s Tenant ID       : %s%s\n' "${blue}" "${TENANT_ID:-none}" "${reset}"
    printf '%s HA / Unix       : %s / %s%s\n' "${blue}" "${HA_METRICS_ENABLED}" "${UNIX_METRICS_ENABLED}" "${reset}"
    printf '%s Reporting / LDb : %s / %s%s\n' "${blue}" "${ENABLE_REPORTING}" "${LIVE_DEBUGGING}" "${reset}"
    if [[ "${CONFIG_PATH}" == "${ALLOY_CONFIG_PATH}" ]]; then
        printf '%s-----------------------------------------------------------%s\n' "${green}" "${reset}"
        printf '%s Mimir           : %s%s\n' "${blue}" "${mimir_line}" "${reset}"
        printf '%s Loki            : %s%s\n' "${blue}" "${loki_line}" "${reset}"
        printf '%s Tempo           : %s%s\n' "${blue}" "${tempo_line}" "${reset}"
    fi
    printf '%s-----------------------------------------------------------%s\n' "${green}" "${reset}"
}

# ---------------------------------------------------------------------
# Boolean normalization helper.
# ---------------------------------------------------------------------
is_true() {
    case "${1,,}" in
        true|1|yes|on) return 0 ;;
        *) return 1 ;;
    esac
}

# ---------------------------------------------------------------------
# Checks that a configured file exists and is non-empty.
# ---------------------------------------------------------------------
require_nonempty_file() {
    local label="$1"
    local file_path="$2"

    if [[ ! -s "${file_path}" ]]; then
        log_error "${label} '${file_path}' does not exist or is empty."
        return 1
    fi
}

# ---------------------------------------------------------------------
# Logging helpers with explicit timestamps.
# ---------------------------------------------------------------------
timestamp() {
    date '+%Y-%m-%dT%H:%M:%S%z'
}

log_info() {
    bashio::log.info "[$(timestamp)] $*"
}

log_warning() {
    bashio::log.warning "[$(timestamp)] $*"
}

log_error() {
    bashio::log.error "[$(timestamp)] $*"
}

# ---------------------------------------------------------------------
# App & Alloy core version information.
# ---------------------------------------------------------------------
log_info "Starting Grafana Alloy App ..."
log_info "App Version: ${APP_VERSION} | Alloy Version: ${ALLOY_CORE_VERSION}"
