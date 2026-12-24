#!/usr/bin/env bash

# Copyright (C) 2026 TheSpirit@Spiritscorp
#
# This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

# shellcheck shell=bash

# ===========================================================================================================================================
# Grafana Alloy App - Log Pipeline Module Deployment
# ===========================================================================================================================================

create_log_pipeline() {
    if [[ "${CONFIG_PATH}" != "${ALLOY_CONFIG_PATH}" ]]; then
        log_info "Skipping default log pipeline module deployment because custom configuration is active."
        return 0
    fi

    if [[ -z "${LOKI_ENDPOINT}" ]]; then
        log_info "Skipping log pipeline module deployment because Loki is disabled."
        return 0
    fi

    if [[ ! -d "${ALLOY_MODULES_SRC_DIR}" ]]; then
        log_error "Log pipeline module source directory '${ALLOY_MODULES_SRC_DIR}' does not exist."
        exit 1
    fi

    mkdir -p "${ALLOY_MODULES_DIR}"

    local src_file filename dest_file
    local found_modules="false"

    for src_file in "${ALLOY_MODULES_SRC_DIR}"/*.alloy; do
        [[ -e "${src_file}" ]] || continue
        found_modules="true"

        filename="$(basename "${src_file}")"
        dest_file="${ALLOY_MODULES_DIR}/${filename}"

        if [[ ! -f "${dest_file}" ]]; then
            cp "${src_file}" "${dest_file}"
            chmod 0640 "${dest_file}"
            log_info "Deployed default log pipeline module '${filename}' to '${dest_file}'."
        fi
    done

    if [[ "${found_modules}" != "true" ]]; then
        log_warning "No '.alloy' module files found in '${ALLOY_MODULES_SRC_DIR}'."
    fi
}
