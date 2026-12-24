#!/usr/bin/env bash

# Copyright (C) 2026 TheSpirit@Spiritscorp
#
# This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

# shellcheck shell=bash

MOCK_OPTIONS_FILE="${MOCK_OPTIONS_FILE:-}"

# Minimal bashio mock backed by jq and MOCK_OPTIONS_FILE.
bashio::log.info()      { printf '[INFO] %s\n' "$*"; }
bashio::log.warning()   { printf '[WARN] %s\n' "$*"; }
bashio::log.error()     { printf '[ERROR] %s\n' "$*" >&2; }
bashio::host.hostname() { printf 'ci-test-host\n'; }
bashio::config.exists() {
    jq -e --arg k "$1" 'has($k) and .[$k] != null' "${MOCK_OPTIONS_FILE}" >/dev/null 2>&1
}
bashio::config.has_value() {
    jq -e --arg k "$1" 'has($k) and .[$k] != null and (.[$k] | tostring | length > 0)' "${MOCK_OPTIONS_FILE}" >/dev/null 2>&1
}
bashio::config.true() {
    jq -e --arg k "$1" 'has($k) and (.[$k] == true or .[$k] == "true")' "${MOCK_OPTIONS_FILE}" >/dev/null 2>&1
}
bashio::config.false() {
    jq -e --arg k "$1" 'has($k) and (.[$k] == false or .[$k] == "false")' "${MOCK_OPTIONS_FILE}" >/dev/null 2>&1
}
bashio::config() {
    jq -r --arg k "$1" 'if has($k) and .[$k] != null then .[$k] else empty end' "${MOCK_OPTIONS_FILE}"
}

# Creates a short-lived EC P-256 CA and client certificate pair for mTLS tests.
generate_test_certs() {
    local tls_dir="$1"
    local err_log="${tls_dir}/openssl.log"

    if ! openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes \
        -keyout "${tls_dir}/ca.key" -out "${tls_dir}/ca.crt" \
        -days 1 -subj "/CN=AlloyTestCA" >"${err_log}" 2>&1; then
        printf "ERROR: Failed to generate test CA certificate.\n" >&2
        cat "${err_log}" >&2
        return 1
    fi

    if ! openssl req -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes \
        -keyout "${tls_dir}/client.key" -out "${tls_dir}/client.csr" \
        -subj "/CN=alloy-test-client" >"${err_log}" 2>&1; then
        printf "ERROR: Failed to generate test client CSR.\n" >&2
        cat "${err_log}" >&2
        return 1
    fi

    if ! openssl x509 -req -in "${tls_dir}/client.csr" \
        -CA "${tls_dir}/ca.crt" -CAkey "${tls_dir}/ca.key" -CAcreateserial \
        -out "${tls_dir}/client.crt" -days 1 >"${err_log}" 2>&1; then
        printf "ERROR: Failed to sign test client certificate.\n" >&2
        cat "${err_log}" >&2
        return 1
    fi

    rm -f "${err_log}"
}

# Builds a scenario-specific options.json from config.yaml defaults.
build_options_json() {
    local config_yaml="$1"
    local tls_dir="$2"
    local mode="$3"
    local out_file="$4"
    local extra_arg="${5:-}"

    python3 - "${config_yaml}" "${tls_dir}" "${mode}" "${out_file}" "${extra_arg}" <<'PY'
import json
import pathlib
import sys
import yaml

config_path, tls_dir, mode, out_file, extra_arg = sys.argv[1:6]
cfg = yaml.safe_load(pathlib.Path(config_path).read_text(encoding="utf-8"))
schema = cfg.get("schema") or {}
opts = dict(cfg.get("options") or {})

reset_suffixes = (
    "_endpoint", "_username", "_password", "_bearer_token", "_htpasswd",
    "_cafile", "_certfile", "_keyfile",
)
for key in schema:
    if key.endswith(reset_suffixes):
        opts[key] = ""
opts["tenant_id"] = ""
opts["tempo_insecure"] = False

def set_all(suffix: str, value):
    for key in schema:
        if key.endswith(suffix):
            opts[key] = value

HTPASSWD_SAMPLE = "SECRET_SENTINEL_HTPASSWD:{SHA}W6ph5Mm5Pz8GgiULbPgzG37mj9g="

if mode == "mimir-only":
    opts["mimir_endpoint"] = "https://mimir.example.internal/api/v1/push"
elif mode == "mimir-bearer":
    opts["mimir_endpoint"] = "https://mimir.example.internal/api/v1/push"
    opts["mimir_bearer_token"] = "SECRET_SENTINEL_MIMIR_BEARER"
elif mode == "mimir-auth-conflict":
    opts["mimir_endpoint"] = "https://mimir.example.internal/api/v1/push"
    opts["mimir_username"] = "ci-user"
    opts["mimir_password"] = "SECRET_SENTINEL_MIMIR_PASS"
    opts["mimir_bearer_token"] = "SECRET_SENTINEL_MIMIR_BEARER"
elif mode == "loki-only":
    opts["loki_endpoint"] = "https://loki.example.internal/loki/api/v1/push"
elif mode == "loki-bearer":
    opts["loki_endpoint"] = "https://loki.example.internal/loki/api/v1/push"
    opts["loki_bearer_token"] = "SECRET_SENTINEL_LOKI_BEARER"
elif mode == "loki-auth-conflict":
    opts["loki_endpoint"] = "https://loki.example.internal/loki/api/v1/push"
    opts["loki_username"] = "ci-user"
    opts["loki_password"] = "SECRET_SENTINEL_LOKI_PASS"
    opts["loki_bearer_token"] = "SECRET_SENTINEL_LOKI_BEARER"
elif mode == "tempo-otlp":
    opts["tempo_endpoint"] = "tempo.example.internal:4317"
    opts["tempo_protocol"] = "otlp"
    opts["tempo_username"] = "ci-tempo-user"
    opts["tempo_password"] = "SECRET_SENTINEL_TEMPO"
    opts["tempo_cafile"] = f"{tls_dir}/ca.crt"
    opts["tempo_certfile"] = f"{tls_dir}/client.crt"
    opts["tempo_keyfile"] = f"{tls_dir}/client.key"
elif mode == "tempo-otlp-bearer":
    opts["tempo_endpoint"] = "tempo.example.internal:4317"
    opts["tempo_protocol"] = "otlp"
    opts["tempo_bearer_token"] = "SECRET_SENTINEL_TEMPO_BEARER"
elif mode == "tempo-auth-conflict":
    opts["tempo_endpoint"] = "tempo.example.internal:4317"
    opts["tempo_protocol"] = "otlp"
    opts["tempo_username"] = "ci-tempo-user"
    opts["tempo_password"] = "SECRET_SENTINEL_TEMPO"
    opts["tempo_bearer_token"] = "SECRET_SENTINEL_TEMPO_BEARER"
elif mode == "tempo-https":
    opts["tempo_endpoint"] = "https://tempo.example.internal"
    opts["tempo_protocol"] = "https"
    opts["tempo_cafile"] = f"{tls_dir}/ca.crt"
    opts["tempo_certfile"] = f"{tls_dir}/client.crt"
    opts["tempo_keyfile"] = f"{tls_dir}/client.key"
elif mode == "tempo-http-insecure":
    opts["tempo_endpoint"] = "http://tempo.example.internal:4318"
    opts["tempo_protocol"] = "https"
    opts["tempo_insecure"] = False
    opts["tempo_insecure_skip_verify"] = False
elif mode == "tempo-otlp-insecure":
    opts["tempo_endpoint"] = "tempo.example.internal:4317"
    opts["tempo_protocol"] = "otlp"
    opts["tempo_insecure"] = True
    opts["tempo_insecure_skip_verify"] = False
elif mode == "tempo-otlp-insecure-auth-warn":
    opts["tempo_endpoint"] = "tempo.example.internal:4317"
    opts["tempo_protocol"] = "otlp"
    opts["tempo_insecure"] = True
    opts["tempo_username"] = "ci-tempo-user"
    opts["tempo_password"] = "SECRET_SENTINEL_TEMPO"
elif mode == "tempo-insecure-with-tls":
    opts["tempo_endpoint"] = "tempo.example.internal:4317"
    opts["tempo_protocol"] = "otlp"
    opts["tempo_insecure"] = True
    opts["tempo_cafile"] = f"{tls_dir}/ca.crt"
elif mode == "tempo-insecure-with-https":
    opts["tempo_endpoint"] = "https://tempo.example.internal"
    opts["tempo_protocol"] = "https"
    opts["tempo_insecure"] = True
elif mode == "tempo-receiver-mtls":
    opts["tempo_endpoint"] = "tempo.example.internal:4317"
    opts["tempo_protocol"] = "otlp"
    opts["tempo_receiver_certfile"] = f"{tls_dir}/client.crt"
    opts["tempo_receiver_keyfile"] = f"{tls_dir}/client.key"
    opts["tempo_receiver_cafile"] = f"{tls_dir}/ca.crt"
elif mode == "tempo-receiver-tls":
    opts["tempo_endpoint"] = "tempo.example.internal:4317"
    opts["tempo_protocol"] = "otlp"
    opts["tempo_receiver_certfile"] = f"{tls_dir}/client.crt"
    opts["tempo_receiver_keyfile"] = f"{tls_dir}/client.key"
elif mode == "tempo-receiver-tls-htpasswd":
    opts["tempo_endpoint"] = "tempo.example.internal:4317"
    opts["tempo_protocol"] = "otlp"
    opts["tempo_receiver_certfile"] = f"{tls_dir}/client.crt"
    opts["tempo_receiver_keyfile"] = f"{tls_dir}/client.key"
    opts["tempo_receiver_htpasswd"] = HTPASSWD_SAMPLE
elif mode == "tempo-receiver-tls-bearer":
    opts["tempo_endpoint"] = "tempo.example.internal:4317"
    opts["tempo_protocol"] = "otlp"
    opts["tempo_receiver_certfile"] = f"{tls_dir}/client.crt"
    opts["tempo_receiver_keyfile"] = f"{tls_dir}/client.key"
    opts["tempo_receiver_bearer_token"] = "SECRET_SENTINEL_RECV_BEARER"
elif mode == "tempo-receiver-mtls-htpasswd":
    opts["tempo_endpoint"] = "tempo.example.internal:4317"
    opts["tempo_protocol"] = "otlp"
    opts["tempo_receiver_cafile"] = f"{tls_dir}/ca.crt"
    opts["tempo_receiver_certfile"] = f"{tls_dir}/client.crt"
    opts["tempo_receiver_keyfile"] = f"{tls_dir}/client.key"
    opts["tempo_receiver_htpasswd"] = HTPASSWD_SAMPLE
elif mode == "tempo-receiver-mtls-bearer":
    opts["tempo_endpoint"] = "tempo.example.internal:4317"
    opts["tempo_protocol"] = "otlp"
    opts["tempo_receiver_cafile"] = f"{tls_dir}/ca.crt"
    opts["tempo_receiver_certfile"] = f"{tls_dir}/client.crt"
    opts["tempo_receiver_keyfile"] = f"{tls_dir}/client.key"
    opts["tempo_receiver_bearer_token"] = "SECRET_SENTINEL_RECV_BEARER"
elif mode == "tempo-receiver-auth-no-tls-warn":
    opts["tempo_endpoint"] = "tempo.example.internal:4317"
    opts["tempo_protocol"] = "otlp"
    opts["tempo_receiver_bearer_token"] = "SECRET_SENTINEL_RECV_BEARER"
elif mode == "tempo-receiver-auth-conflict":
    opts["tempo_endpoint"] = "tempo.example.internal:4317"
    opts["tempo_protocol"] = "otlp"
    opts["tempo_receiver_certfile"] = f"{tls_dir}/client.crt"
    opts["tempo_receiver_keyfile"] = f"{tls_dir}/client.key"
    opts["tempo_receiver_htpasswd"] = HTPASSWD_SAMPLE
    opts["tempo_receiver_bearer_token"] = "SECRET_SENTINEL_RECV_BEARER"
elif mode == "tempo-receiver-incomplete-tls":
    opts["tempo_endpoint"] = "tempo.example.internal:4317"
    opts["tempo_protocol"] = "otlp"
    opts["tempo_receiver_certfile"] = f"{tls_dir}/client.crt"
elif mode == "tempo-receiver-ca-without-cert":
    opts["tempo_endpoint"] = "tempo.example.internal:4317"
    opts["tempo_protocol"] = "otlp"
    opts["tempo_receiver_cafile"] = f"{tls_dir}/ca.crt"
elif mode == "tempo-receiver-missing-cert":
    opts["tempo_endpoint"] = "tempo.example.internal:4317"
    opts["tempo_protocol"] = "otlp"
    opts["tempo_receiver_certfile"] = f"{tls_dir}/does-not-exist.crt"
    opts["tempo_receiver_keyfile"] = f"{tls_dir}/client.key"
elif mode == "full-stack-mtls-auth":
    opts["mimir_endpoint"] = "https://mimir.example.internal/api/v1/push"
    opts["loki_endpoint"] = "https://loki.example.internal/loki/api/v1/push"
    opts["tempo_endpoint"] = "tempo.example.internal:4317"
    opts["tempo_protocol"] = "otlp"
    opts["tenant_id"] = "ci-tenant"
    opts["enable_reporting"] = True
    opts["live_debugging"] = True
    set_all("_username", "ci-user")
    for key in schema:
        if key.endswith("_password"):
            opts[key] = f"SECRET_SENTINEL_{key.upper()}"
    set_all("_cafile", f"{tls_dir}/ca.crt")
    set_all("_certfile", f"{tls_dir}/client.crt")
    set_all("_keyfile", f"{tls_dir}/client.key")
    set_all("_insecure_skip_verify", False)
elif mode == "full-stack-bearer-mtls":
    opts["mimir_endpoint"] = "https://mimir.example.internal/api/v1/push"
    opts["loki_endpoint"] = "https://loki.example.internal/loki/api/v1/push"
    opts["tempo_endpoint"] = "tempo.example.internal:4317"
    opts["tempo_protocol"] = "otlp"
    opts["tenant_id"] = "ci-tenant"
    opts["enable_reporting"] = True
    opts["live_debugging"] = True
    for key in schema:
        if key.endswith("_bearer_token"):
            opts[key] = f"SECRET_SENTINEL_{key.upper()}"
    set_all("_cafile", f"{tls_dir}/ca.crt")
    set_all("_certfile", f"{tls_dir}/client.crt")
    set_all("_keyfile", f"{tls_dir}/client.key")
    set_all("_insecure_skip_verify", False)
elif mode == "full-stack-insecure":
    opts["mimir_endpoint"] = "https://mimir.example.internal/api/v1/push"
    opts["loki_endpoint"] = "https://loki.example.internal/loki/api/v1/push"
    opts["tempo_endpoint"] = "https://tempo.example.internal"
    opts["tempo_protocol"] = "https"
    opts["tenant_id"] = "homeassistant"
    set_all("_insecure_skip_verify", True)
elif mode in ("custom-config", "missing-custom-config"):
    if not extra_arg:
        sys.exit(f"Scenario '{mode}' requires a custom config path argument.")
    opts["custom_config"] = True
    opts["custom_config_file"] = extra_arg
elif mode == "no-writers":
    opts["custom_config"] = False
elif mode == "incomplete-tls":
    opts["mimir_endpoint"] = "https://mimir.example.internal/api/v1/push"
    opts["mimir_certfile"] = f"{tls_dir}/client.crt"
    opts["mimir_keyfile"] = ""
elif mode == "missing-ca":
    opts["mimir_endpoint"] = "https://mimir.example.internal/api/v1/push"
    opts["mimir_cafile"] = f"{tls_dir}/does-not-exist.crt"
else:
    sys.exit(f"Unknown scenario mode: {mode}")

pathlib.Path(out_file).write_text(json.dumps(opts, indent=2), encoding="utf-8")
PY
}

sandbox_init_env() {
    local lib_dir="$1"
    local options_file="$2"
    local sandbox="$3"

    MOCK_OPTIONS_FILE="${options_file}"
    CONFIG_PATH=""
    export MOCK_OPTIONS_FILE
    export SUPERVISOR_TOKEN="ci-dummy-supervisor-token"
    export ALLOY_STORAGE_PATH="${sandbox}/storage"
    export ALLOY_CONFIG_PATH="${sandbox}/config/generated_config.alloy"
    export ALLOY_MODULES_SRC_DIR="${lib_dir}/modules"
    export ALLOY_MODULES_DIR="${sandbox}/config"
    export ALLOY_RUNTIME_DIR="${sandbox}/run"
    export BUILD_VERSION="ci-test"
    export ALLOY_VERSION="ci-test"
}

sandbox_load_libs() {
    local lib_dir="$1"
    local -a lib_files=(
        "common.sh"
        "alloy_base.sh"
        "alloy_auth.sh"
        "alloy_metrics.sh"
        "alloy_logs.sh"
        "alloy_otlp_receiver.sh"
        "alloy_traces.sh"
        "config.sh"
        "modules.sh"
        "start.sh"
    )

    local lib_file
    for lib_file in "${lib_files[@]}"; do
        if [[ ! -f "${lib_dir}/${lib_file}" ]]; then
            printf "HARNESS_ERROR: Required library file missing: %s/%s\n" "${lib_dir}" "${lib_file}" >&2
            exit 125
        fi
    done

    # shellcheck source=alloy/rootfs/usr/local/lib/alloy/common.sh
    source "${lib_dir}/common.sh"
    # shellcheck source=alloy/rootfs/usr/local/lib/alloy/alloy_base.sh
    source "${lib_dir}/alloy_base.sh"
    # shellcheck source=alloy/rootfs/usr/local/lib/alloy/alloy_auth.sh
    source "${lib_dir}/alloy_auth.sh"
    # shellcheck source=alloy/rootfs/usr/local/lib/alloy/alloy_metrics.sh
    source "${lib_dir}/alloy_metrics.sh"
    # shellcheck source=alloy/rootfs/usr/local/lib/alloy/alloy_logs.sh
    source "${lib_dir}/alloy_logs.sh"
    # shellcheck source=alloy/rootfs/usr/local/lib/alloy/alloy_otlp_receiver.sh
    source "${lib_dir}/alloy_otlp_receiver.sh"
    # shellcheck source=alloy/rootfs/usr/local/lib/alloy/alloy_traces.sh
    source "${lib_dir}/alloy_traces.sh"
    # shellcheck source=alloy/rootfs/usr/local/lib/alloy/config.sh
    source "${lib_dir}/config.sh"
    # shellcheck source=alloy/rootfs/usr/local/lib/alloy/modules.sh
    source "${lib_dir}/modules.sh"
    # shellcheck source=alloy/rootfs/usr/local/lib/alloy/start.sh
    source "${lib_dir}/start.sh"
}

# Runs one full app startup sequence inside the current subshell and checks scenario output.
sandbox_exec_initial() {
    local lib_dir="$1"
    local options_file="$2"
    local sandbox="$3"
    local scenario="$4"
    local extra_arg="${5:-}"

    sandbox_init_env "${lib_dir}" "${options_file}" "${sandbox}"
    sandbox_load_libs "${lib_dir}"

    alloy_load_options
    alloy_prepare_config
    create_log_pipeline
    alloy_validate_config

    assert_scenario_output "${scenario}" "${CONFIG_PATH}" "${ALLOY_CONFIG_PATH}" "${extra_arg}"
}

# Simulates a fresh container restart in its own subshell so readonly variables reset cleanly.
sandbox_run_restart() {
    local lib_dir="$1"
    local options_file="$2"
    local sandbox="$3"

    (
        set -Eeuo pipefail
        sandbox_init_env "${lib_dir}" "${options_file}" "${sandbox}"
        sandbox_load_libs "${lib_dir}"
        alloy_load_options
        alloy_prepare_config
        create_log_pipeline
        alloy_validate_config
    )
}
