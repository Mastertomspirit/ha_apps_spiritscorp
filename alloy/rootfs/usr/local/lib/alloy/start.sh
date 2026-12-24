#!/usr/bin/env bash

# Copyright (C) 2026 TheSpirit@Spiritscorp
#
# This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

# shellcheck shell=bash

# ===========================================================================================================================================
# Grafana Alloy App - Validation, Lifecycle Management and Startup
# ===========================================================================================================================================

ALLOY_PID=""
NGINX_PID=""


alloy_validate_config() {
    log_info "Validating Grafana Alloy configuration syntax (${CONFIG_PATH})..."

    if [[ ! -r "${CONFIG_PATH}" || ! -s "${CONFIG_PATH}" ]]; then
        log_error "Configuration validation failed: '${CONFIG_PATH}' is missing, empty, or unreadable."
        exit 1
    fi

    local validate_output
    if ! validate_output="$(alloy validate "${CONFIG_PATH}" 2>&1)"; then
        log_error "Alloy configuration validation (alloy validate) rejected '${CONFIG_PATH}':"
        log_error "${validate_output}"
        exit 1
    fi

    log_info "Grafana Alloy configuration validation succeeded."
}

cleanup() {
    trap - SIGTERM SIGINT SIGHUP EXIT

    log_info "Shutdown signal received (exit_code=${exit_code}). Cleaning up Grafana Alloy..."

    if [[ -n "${NGINX_PID}" ]] && kill -0 "${NGINX_PID}" 2>/dev/null; then
        log_info "Stopping Ingress Nginx proxy (PID=${NGINX_PID})..."
        kill -TERM "${NGINX_PID}" 2>/dev/null || true
        wait "${NGINX_PID}" 2>/dev/null || true
        log_info "Ingress Nginx proxy stopped cleanly."
    fi

    if [[ -n "${ALLOY_PID}" ]] && kill -0 "${ALLOY_PID}" 2>/dev/null; then
        log_info "Stopping Grafana Alloy process (PID=${ALLOY_PID})..."
        kill -TERM "${ALLOY_PID}" 2>/dev/null || true
        wait "${ALLOY_PID}" 2>/dev/null || true
        log_info "Grafana Alloy process stopped cleanly."
    fi

    if [[ -d "${ALLOY_RUNTIME_DIR}" ]]; then
        rm -rf "${ALLOY_RUNTIME_DIR:?}"/* 2>/dev/null || true
        log_info "Cleaned runtime directory ${ALLOY_RUNTIME_DIR}."
    fi
    
    exit "${exit_code}"
}

alloy_start() {
        trap 'cleanup' SIGTERM SIGINT SIGHUP EXIT

    local alloy_args=(
        "run"
        "--server.http.listen-addr=127.0.0.1:${ALLOY_INTERNAL_PORT}"
        "--storage.path=${ALLOY_STORAGE_PATH}"
    )

    if ! is_true "${ENABLE_REPORTING}"; then
        alloy_args+=("--disable-reporting")
        log_info "Anonymous usage reporting disabled (--disable-reporting)."
    else
        log_info "Anonymous usage reporting enabled."
    fi

    alloy_args+=("${CONFIG_PATH}")

    local START_TIME
    START_TIME="$(date +%s)"

    log_info "Starting Grafana Alloy server on 127.0.0.1:${ALLOY_INTERNAL_PORT} (storage=${ALLOY_STORAGE_PATH}, config=${CONFIG_PATH})..."

    alloy "${alloy_args[@]}" &
    ALLOY_PID=$!

    log_info "Grafana Alloy started (PID=${ALLOY_PID}). Waiting for process..."

    while kill -0 "${ALLOY_PID}" 2>/dev/null; do
        if /usr/local/bin/alloy-healthcheck; then
            local END_TIME
            END_TIME="$(date +%s)"
            log_info "Grafana Alloy is ready after $((END_TIME - START_TIME)) seconds."
            break
        fi
        sleep 1
    done

    local exit_code=0
    if ! kill -0 "${ALLOY_PID}" 2>/dev/null; then
        wait "${ALLOY_PID}" || exit_code=$?
        log_error "Grafana Alloy terminated during startup with exit code ${exit_code}."
        exit "${exit_code}"
    fi

    rm -f /run/nginx.pid
    log_info "Starting Ingress Nginx proxy on port ${ALLOY_PORT} -> 127.0.0.1:${ALLOY_INTERNAL_PORT}..."
    nginx -c /etc/nginx/alloy-ingress.conf &
    NGINX_PID=$!

    sleep 0.5
    if ! kill -0 "${NGINX_PID}" 2>/dev/null; then
        wait "${NGINX_PID}" || exit_code=$?
        log_error "Ingress Nginx proxy terminated during startup with exit code ${exit_code}."
        exit "${exit_code}"
    fi

    log_info "Grafana Alloy service running. Ingress proxy listening on port ${ALLOY_PORT}."
    wait -n "${ALLOY_PID}" "${NGINX_PID}" || exit_code=$?
    log_info "A service process terminated with exit code ${exit_code}."
    exit "${exit_code}"
}
