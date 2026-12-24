#!/usr/bin/env bash

# Copyright (C) 2026 TheSpirit@Spiritscorp
#
# This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

# shellcheck shell=bash

# Entry point for the Grafana Alloy Home Assistant app CI validation suite.
# Usage: ./validate.sh [APP_DIR]
# Env:   ALLOY_BIN=/path/to/alloy (optional if 'alloy' is already on PATH)

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VALIDATE_TMP_DIR=""

# shellcheck source=alloy/tests/lib/check_schema.sh
source "${SCRIPT_DIR}/lib/check_schema.sh"
# shellcheck source=alloy/tests/lib/assertions.sh
source "${SCRIPT_DIR}/lib/assertions.sh"
# shellcheck source=alloy/tests/lib/sandbox.sh
source "${SCRIPT_DIR}/lib/sandbox.sh"
# shellcheck source=alloy/tests/lib/scenarios.sh
source "${SCRIPT_DIR}/lib/scenarios.sh"

cleanup_tmp() {
    if [[ -n "${VALIDATE_TMP_DIR}" && -d "${VALIDATE_TMP_DIR}" ]]; then
        rm -rf "${VALIDATE_TMP_DIR}"
    fi
}

resolve_app_dir() {
    local requested="${1:-}"
    if [[ -n "${requested}" ]]; then
        if [[ -d "${requested}" ]]; then
            (cd "${requested}" && pwd)
        fi
    elif [[ -f "${SCRIPT_DIR}/config.yaml" ]]; then
        printf '%s\n' "${SCRIPT_DIR}"
    elif [[ -f "${SCRIPT_DIR}/../config.yaml" ]]; then
        (cd "${SCRIPT_DIR}/.." && pwd)
    elif [[ -d "${SCRIPT_DIR}/alloy" ]]; then
        (cd "${SCRIPT_DIR}/alloy" && pwd)
    fi
}

require_tools() {
    local cmd
    for cmd in jq python3 openssl cmp; do
        if ! command -v "${cmd}" >/dev/null 2>&1; then
            printf "ERROR: Required tool '%s' is not installed.\n" "${cmd}" >&2
            exit 1
        fi
    done
}

resolve_alloy_binary() {
    local bin_dir="$1"
    if [[ -n "${ALLOY_BIN:-}" ]]; then
        if [[ ! -e "${ALLOY_BIN}" ]]; then
            printf "ERROR: ALLOY_BIN='%s' does not exist.\n" "${ALLOY_BIN}" >&2
            exit 1
        fi
        local resolved_bin
        resolved_bin="$(readlink -f "${ALLOY_BIN}")"
        if [[ ! -x "${resolved_bin}" ]]; then
            printf "ERROR: ALLOY_BIN='%s' (resolved: '%s') is not executable.\n" "${ALLOY_BIN}" "${resolved_bin}" >&2
            exit 1
        fi
        ln -sf "${resolved_bin}" "${bin_dir}/alloy"
        export PATH="${bin_dir}:${PATH}"
    fi

    if ! command -v alloy >/dev/null 2>&1; then
        printf "ERROR: 'alloy' binary not found on PATH. Install it or set ALLOY_BIN=/path/to/alloy.\n" >&2
        exit 1
    fi
}

main() {
    local app_dir
    app_dir="$(resolve_app_dir "${1:-}")"
    if [[ -z "${app_dir}" || ! -f "${app_dir}/config.yaml" ]]; then
        printf "ERROR: Could not locate app directory containing config.yaml. Pass it as first argument.\n" >&2
        exit 1
    fi

    local lib_dir="${app_dir}/rootfs/usr/local/lib/alloy"
    local config_yaml="${app_dir}/config.yaml"
    local translations_dir="${app_dir}/translations"
    local modules_src_dir="${lib_dir}/modules"

    if [[ ! -d "${lib_dir}" ]]; then
        printf "ERROR: Library directory not found: %s\n" "${lib_dir}" >&2
        exit 1
    fi
    if [[ ! -d "${modules_src_dir}" ]]; then
        printf "ERROR: Source modules directory not found: %s\n" "${modules_src_dir}" >&2
        exit 1
    fi

    VALIDATE_TMP_DIR="$(mktemp -d)"
    trap cleanup_tmp EXIT

    local tls_dir="${VALIDATE_TMP_DIR}/tls"
    local bin_dir="${VALIDATE_TMP_DIR}/bin"
    mkdir -p "${tls_dir}" "${bin_dir}"

    require_tools
    resolve_alloy_binary "${bin_dir}"

    local alloy_version_out
    alloy_version_out="$(alloy --version)"
    printf "App directory : %s\n" "${app_dir}"
    printf "Alloy version : %s\n\n" "${alloy_version_out%%$'\n'*}"

    local passes=0
    local failures=0

    printf "==> Checking config.yaml, translations, and bashio::config references...\n"
    if check_schema_consistency "${config_yaml}" "${translations_dir}" "${lib_dir}"; then
        passes=$((passes + 1))
    else
        failures=$((failures + 1))
    fi

    generate_test_certs "${tls_dir}"

    local valid_custom="${VALIDATE_TMP_DIR}/valid_custom.alloy"
    cat > "${valid_custom}" <<'EOF'
logging {
  level  = "info"
  format = "logfmt"
}
EOF

    local invalid_custom="${VALIDATE_TMP_DIR}/invalid_custom.alloy"
    cat > "${invalid_custom}" <<'EOF'
logging {
  level = "info"
  // missing closing brace
EOF

    printf "\n==> Running Alloy config rendering & validation scenarios...\n"

    # Columns: scenario|expected_outcome|extra_arg|expected_error_regex
    local -a scenarios=(
        "mimir-only|pass||"
        "mimir-bearer|pass||"
        "loki-only|pass||"
        "loki-bearer|pass||"
        "tempo-otlp|pass||"
        "tempo-otlp-bearer|pass||"
        "tempo-https|pass||"
        "tempo-http-insecure|pass||"
        "tempo-otlp-insecure|pass||"
        "tempo-otlp-insecure-auth-warn|pass||"
        "tempo-receiver-mtls|pass||"
        "tempo-receiver-tls|pass||"
        "tempo-receiver-tls-htpasswd|pass||"
        "tempo-receiver-tls-bearer|pass||"
        "tempo-receiver-mtls-htpasswd|pass||"
        "tempo-receiver-mtls-bearer|pass||"
        "tempo-receiver-auth-no-tls-warn|pass||"
        "full-stack-mtls-auth|pass||"
        "full-stack-bearer-mtls|pass||"
        "full-stack-insecure|pass||"
        "custom-config|pass|${valid_custom}|"
        "tempo-insecure-with-tls|fail||cannot be combined with cafile, certfile, or keyfile"
        "tempo-insecure-with-https|fail||tempo_insecure=true cannot be used with an https:// endpoint"
        "mimir-auth-conflict|fail||Mimir auth error: cannot combine Basic auth .* and Bearer token"
        "loki-auth-conflict|fail||Loki auth error: cannot combine Basic auth .* and Bearer token"
        "tempo-auth-conflict|fail||Tempo auth error: cannot combine Basic auth .* and Bearer token"
        "tempo-receiver-auth-conflict|fail||Tempo receiver auth error: cannot combine htpasswd and Bearer token"
        "tempo-receiver-incomplete-tls|fail||Tempo receiver TLS error: incomplete server certificate pair"
        "tempo-receiver-ca-without-cert|fail||Tempo receiver TLS error: .*requires both certfile and keyfile"
        "tempo-receiver-missing-cert|fail||Tempo receiver TLS error: certfile '.*does-not-exist\.crt' does not exist or is empty"
        "no-writers|fail||No custom configuration enabled and no remote writer"
        "incomplete-tls|fail||Mimir TLS error: incomplete client certificate pair"
        "missing-ca|fail||Mimir TLS error: configured cafile '.*does-not-exist\.crt' does not exist or is empty"
        "missing-custom-config|fail|${tls_dir}/missing.alloy|Custom configuration was enabled, but '.*missing\.alloy' does not exist"
        "custom-config|fail|${invalid_custom}|Alloy configuration validation \(alloy validate\) rejected '.*invalid_custom\.alloy'"
    )

    local entry scenario expect extra_arg expected_pattern rc
    for entry in "${scenarios[@]}"; do
        IFS='|' read -r scenario expect extra_arg expected_pattern <<< "${entry}"
        rc=0
        set +e
        (
            set -Eeuo pipefail
            run_scenario "${config_yaml}" "${tls_dir}" "${lib_dir}" "${VALIDATE_TMP_DIR}" \
                "${scenario}" "${expect}" "${extra_arg}" "${expected_pattern}"
        )
        rc=$?
        set -e
        if [[ "${rc}" -eq 0 ]]; then
            passes=$((passes + 1))
        else
            failures=$((failures + 1))
        fi
    done

    printf "\nSummary: %d passed, %d failed.\n" "${passes}" "${failures}"
    [[ "${failures}" -eq 0 ]]
}

main "$@"
