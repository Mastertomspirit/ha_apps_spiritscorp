#!/usr/bin/env bash

# Copyright (C) 2026 TheSpirit@Spiritscorp
#
# This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

# shellcheck shell=bash

assert_file_exists() {
    local file="$1"
    if [[ ! -f "${file}" ]]; then
        printf "ERROR: Expected file does not exist: '%s'.\n" "${file}" >&2
        return 1
    fi
}

assert_file_absent() {
    local file="$1"
    if [[ -e "${file}" ]]; then
        printf "ERROR: File should not exist: '%s'.\n" "${file}" >&2
        return 1
    fi
}

assert_present() {
    local file="$1"
    local pattern="$2"
    local description="$3"

    assert_file_exists "${file}" || return 1
    if ! grep -Eq -- "${pattern}" "${file}"; then
        printf "ERROR: Missing %s (pattern: /%s/) in '%s'.\n" "${description}" "${pattern}" "${file}" >&2
        return 1
    fi
}

assert_absent() {
    local file="$1"
    local pattern="$2"
    local description="$3"

    assert_file_exists "${file}" || return 1
    if grep -Eq -- "${pattern}" "${file}"; then
        printf "ERROR: Unexpected %s (matched: /%s/) in '%s'.\n" "${description}" "${pattern}" "${file}" >&2
        return 1
    fi
}

assert_count() {
    local file="$1"
    local pattern="$2"
    local expected="$3"
    local description="$4"

    assert_file_exists "${file}" || return 1

    local actual=0
    local rc=0
    actual="$(grep -Ec -- "${pattern}" "${file}")" || rc=$?
    if [[ "${rc}" -gt 1 ]]; then
        printf "ERROR: grep failed (exit=%d) while counting %s in '%s'.\n" "${rc}" "${description}" "${file}" >&2
        return 1
    fi
    if [[ "${actual}" -ne "${expected}" ]]; then
        printf "ERROR: Expected %d %s (pattern: /%s/), found %d in '%s'.\n" \
            "${expected}" "${description}" "${pattern}" "${actual}" "${file}" >&2
        return 1
    fi
}

assert_block_attr() {
    local file="$1"
    local block_name="$2"
    local attr_regex="$3"
    local description="$4"

    assert_file_exists "${file}" || return 1
    if ! BLOCK_NAME="${block_name}" ATTR_REGEX="${attr_regex}" awk '
        $0 ~ "^[[:space:]]*" ENVIRON["BLOCK_NAME"] "[[:space:]]*\\{" { in_block = 1; next }
        in_block && $0 ~ "^[[:space:]]*\\}" { in_block = 0 }
        in_block && $0 ~ ENVIRON["ATTR_REGEX"] { found = 1; exit }
        END { exit(found ? 0 : 1) }
    ' "${file}"; then
        printf "ERROR: Expected %s inside '%s' block in '%s'.\n" "${description}" "${block_name}" "${file}" >&2
        return 1
    fi
}

assert_no_modules_deployed() {
    local managed_config_path="$1"
    local config_dir managed_name
    config_dir="$(dirname "${managed_config_path}")"
    managed_name="$(basename "${managed_config_path}")"

    local -a stray_modules=()
    local mod name
    shopt -s nullglob
    for mod in "${config_dir}"/*.alloy; do
        name="$(basename "${mod}")"
        if [[ "${name}" != "${managed_name}" ]]; then
            stray_modules+=("${name}")
        fi
    done
    shopt -u nullglob

    if [[ "${#stray_modules[@]}" -gt 0 ]]; then
        printf "ERROR: Unexpected module file(s) deployed while Loki is disabled: %s\n" "${stray_modules[*]}" >&2
        return 1
    fi
}

assert_common_managed() {
    local config_path="$1"

    assert_file_exists "${config_path}" || return 1
    assert_absent "${config_path}" 'SECRET_SENTINEL_' "plaintext secret leak" || return 1
    assert_absent "${config_path}" '^[[:space:]]*server_name_override[[:space:]]*=' "deprecated attribute server_name_override" || return 1
    assert_present "${config_path}" '^[[:space:]]*logging[[:space:]]*\{' "logging block" || return 1
    assert_present "${config_path}" '^[[:space:]]*livedebugging[[:space:]]*\{' "livedebugging block" || return 1
}

assert_mimir_present() {
    local config_path="$1"
    assert_count "${config_path}" '^[[:space:]]*prometheus\.remote_write[[:space:]]+"' 1 "prometheus.remote_write block(s)" || return 1
    assert_count "${config_path}" '^[[:space:]]*prometheus\.exporter\.unix[[:space:]]+"' 1 "prometheus.exporter.unix block(s)" || return 1
    assert_present "${config_path}" '^[[:space:]]*prometheus\.scrape[[:space:]]+"' "prometheus.scrape block" || return 1
    assert_present "${config_path}" 'mimir\.example\.internal/api/v1/push' "Mimir endpoint URL" || return 1
    assert_absent "${config_path}" '^[[:space:]]*"hostname"[[:space:]]*=[[:space:]]*"ci-test-host"' "legacy host hostname label" || return 1
}

assert_mimir_absent() {
    local config_path="$1"
    assert_absent "${config_path}" '^[[:space:]]*prometheus\.remote_write[[:space:]]+"' "prometheus.remote_write block" || return 1
    assert_absent "${config_path}" '^[[:space:]]*prometheus\.exporter\.unix[[:space:]]+"' "prometheus.exporter.unix block" || return 1
    assert_absent "${config_path}" '^[[:space:]]*prometheus\.scrape[[:space:]]+"' "prometheus.scrape block" || return 1
    assert_absent "${config_path}" 'mimir\.example\.internal' "Mimir endpoint reference" || return 1
}

assert_loki_present() {
    local config_path="$1"
    assert_count "${config_path}" '^[[:space:]]*loki\.write[[:space:]]+"' 1 "loki.write block(s)" || return 1
    assert_count "${config_path}" '^[[:space:]]*loki\.source\.journal[[:space:]]+"' 1 "loki.source.journal block(s)" || return 1
    assert_present "${config_path}" 'loki\.example\.internal/loki/api/v1/push' "Loki endpoint URL" || return 1
    assert_absent "${config_path}" '^[[:space:]]*write_to[[:space:]]*=[[:space:]]*\[\]' "empty write_to = [] while Loki is enabled" || return 1
}

assert_loki_absent() {
    local config_path="$1"
    local managed_config_path="$2"
    assert_absent "${config_path}" '^[[:space:]]*loki\.write[[:space:]]+"' "loki.write block" || return 1
    assert_absent "${config_path}" '^[[:space:]]*loki\.source\.journal[[:space:]]+"' "loki.source.journal block" || return 1
    assert_absent "${config_path}" '^[[:space:]]*loki\.process[[:space:]]+"' "loki.process block" || return 1
    assert_absent "${config_path}" '^[[:space:]]*loki\.relabel[[:space:]]+"' "loki.relabel block" || return 1
    assert_absent "${config_path}" 'loki\.example\.internal' "Loki endpoint reference" || return 1
    assert_block_attr "${config_path}" "logging" '^[[:space:]]*write_to[[:space:]]*=[[:space:]]*\[\]' "write_to = [] while Loki is disabled" || return 1
    assert_no_modules_deployed "${managed_config_path}" || return 1
}

assert_tempo_pipeline_present() {
    local config_path="$1"
    assert_count "${config_path}" '^[[:space:]]*otelcol\.receiver\.otlp[[:space:]]+"tempo_receiver"' 1 "otelcol.receiver.otlp block(s)" || return 1
    assert_count "${config_path}" '^[[:space:]]*otelcol\.processor\.batch[[:space:]]+"tempo_batch"' 1 "otelcol.processor.batch block(s)" || return 1
    assert_present "${config_path}" 'traces[[:space:]]*=[[:space:]]*\[otelcol\.processor\.batch\.tempo_batch\.input\]' "receiver-to-batch trace wiring" || return 1
}

assert_tempo_otlp_present() {
    local config_path="$1"
    assert_tempo_pipeline_present "${config_path}" || return 1
    assert_count "${config_path}" '^[[:space:]]*otelcol\.exporter\.otlp[[:space:]]+"' 1 "otelcol.exporter.otlp block(s)" || return 1
    assert_absent "${config_path}" '^[[:space:]]*otelcol\.exporter\.otlphttp[[:space:]]+"' "otelcol.exporter.otlphttp block" || return 1
    assert_present "${config_path}" 'tempo\.example\.internal:4317' "Tempo OTLP endpoint" || return 1
}

assert_tempo_https_present() {
    local config_path="$1"
    local expected_url="$2"
    assert_tempo_pipeline_present "${config_path}" || return 1
    assert_count "${config_path}" '^[[:space:]]*otelcol\.exporter\.otlphttp[[:space:]]+"' 1 "otelcol.exporter.otlphttp block(s)" || return 1
    assert_absent "${config_path}" '^[[:space:]]*otelcol\.exporter\.otlp[[:space:]]+"' "otelcol.exporter.otlp block" || return 1
    assert_present "${config_path}" "${expected_url}" "Tempo HTTP(S) endpoint" || return 1
}

assert_tempo_absent() {
    local config_path="$1"
    assert_absent "${config_path}" '^[[:space:]]*otelcol\.(exporter|receiver|processor|auth)\.' "otelcol component block" || return 1
    assert_absent "${config_path}" 'tempo\.example\.internal' "Tempo endpoint reference" || return 1
}

assert_tls_absent() {
    local config_path="$1"
    assert_absent "${config_path}" '^[[:space:]]*ca_file[[:space:]]*=' "ca_file setting" || return 1
    assert_absent "${config_path}" '^[[:space:]]*client_ca_file[[:space:]]*=' "client_ca_file setting" || return 1
    assert_absent "${config_path}" '^[[:space:]]*cert_file[[:space:]]*=' "cert_file setting" || return 1
    assert_absent "${config_path}" '^[[:space:]]*key_file[[:space:]]*=' "key_file setting" || return 1
    assert_absent "${config_path}" '^[[:space:]]*insecure_skip_verify[[:space:]]*=[[:space:]]*true' "insecure_skip_verify = true" || return 1
}

# Excludes SUPERVISOR_TOKEN used by Home Assistant Core prometheus.scrape.
assert_auth_absent() {
    local config_path="$1"
    assert_absent "${config_path}" '^[[:space:]]*basic_auth[[:space:]]*\{' "basic_auth block" || return 1
    assert_absent "${config_path}" '^[[:space:]]*bearer_token[[:space:]]*=[[:space:]]*sys\.env\("(MIMIR|LOKI)_BEARER_TOKEN"\)' "writer bearer_token" || return 1
    assert_absent "${config_path}" '^[[:space:]]*otelcol\.auth\.(basic|bearer)[[:space:]]+"' "otelcol.auth component" || return 1
}

assert_no_tenant() {
    local config_path="$1"
    assert_absent "${config_path}" '^[[:space:]]*(headers[[:space:]]*=[[:space:]]*\{[[:space:]]*"X-Scope-OrgID"|"X-Scope-OrgID"|tenant_id)[[:space:]]*=' "tenant header or tenant_id" || return 1
}

assert_tenant_exact() {
    local config_path="$1"
    local expected="$2"
    local count="$3"
    local forbidden="$4"

    assert_count "${config_path}" "^[[:space:]]*(headers[[:space:]]*=[[:space:]]*\\{[[:space:]]*\"X-Scope-OrgID\"[[:space:]]*=[[:space:]]*\"${expected}\"|tenant_id[[:space:]]*=[[:space:]]*\"${expected}\")" "${count}" "tenant setting(s) for '${expected}'" || return 1
    assert_absent "${config_path}" "^[[:space:]]*(headers[[:space:]]*=[[:space:]]*\\{[[:space:]]*\"X-Scope-OrgID\"[[:space:]]*=[[:space:]]*\"${forbidden}\"|tenant_id[[:space:]]*=[[:space:]]*\"${forbidden}\")" "tenant setting for '${forbidden}'" || return 1
}

assert_scenario_output() {
    local scenario="$1"
    local config_path="$2"
    local managed_config_path="$3"
    local extra_arg="${4:-}"

    case "${scenario}" in
        mimir-only)
            assert_common_managed "${config_path}" || return 1
            assert_block_attr "${config_path}" "livedebugging" '^[[:space:]]*enabled[[:space:]]*=[[:space:]]*false' "enabled = false" || return 1
            assert_mimir_present "${config_path}" || return 1
            assert_loki_absent "${config_path}" "${managed_config_path}" || return 1
            assert_tempo_absent "${config_path}" || return 1
            assert_tls_absent "${config_path}" || return 1
            assert_auth_absent "${config_path}" || return 1
            assert_no_tenant "${config_path}" || return 1
            ;;
        mimir-bearer)
            assert_common_managed "${config_path}" || return 1
            assert_mimir_present "${config_path}" || return 1
            assert_loki_absent "${config_path}" "${managed_config_path}" || return 1
            assert_tempo_absent "${config_path}" || return 1
            assert_count "${config_path}" '^[[:space:]]*bearer_token[[:space:]]*=[[:space:]]*sys\.env\("MIMIR_BEARER_TOKEN"\)' 1 "Mimir bearer_token" || return 1
            assert_absent "${config_path}" '^[[:space:]]*basic_auth[[:space:]]*\{' "basic_auth block" || return 1
            assert_tls_absent "${config_path}" || return 1
            assert_no_tenant "${config_path}" || return 1
            ;;
        loki-only)
            assert_common_managed "${config_path}" || return 1
            assert_block_attr "${config_path}" "livedebugging" '^[[:space:]]*enabled[[:space:]]*=[[:space:]]*false' "enabled = false" || return 1
            assert_loki_present "${config_path}" || return 1
            assert_mimir_absent "${config_path}" || return 1
            assert_tempo_absent "${config_path}" || return 1
            assert_tls_absent "${config_path}" || return 1
            assert_auth_absent "${config_path}" || return 1
            assert_no_tenant "${config_path}" || return 1
            ;;
        loki-bearer)
            assert_common_managed "${config_path}" || return 1
            assert_loki_present "${config_path}" || return 1
            assert_mimir_absent "${config_path}" || return 1
            assert_tempo_absent "${config_path}" || return 1
            assert_count "${config_path}" '^[[:space:]]*bearer_token[[:space:]]*=[[:space:]]*sys\.env\("LOKI_BEARER_TOKEN"\)' 1 "Loki bearer_token" || return 1
            assert_absent "${config_path}" '^[[:space:]]*basic_auth[[:space:]]*\{' "basic_auth block" || return 1
            assert_tls_absent "${config_path}" || return 1
            assert_no_tenant "${config_path}" || return 1
            ;;
        tempo-otlp)
            assert_common_managed "${config_path}" || return 1
            assert_tempo_otlp_present "${config_path}" || return 1
            assert_mimir_absent "${config_path}" || return 1
            assert_loki_absent "${config_path}" "${managed_config_path}" || return 1
            assert_count "${config_path}" '^[[:space:]]*ca_file[[:space:]]*=' 1 "ca_file setting(s)" || return 1
            assert_count "${config_path}" '^[[:space:]]*cert_file[[:space:]]*=' 1 "cert_file setting(s)" || return 1
            assert_count "${config_path}" '^[[:space:]]*key_file[[:space:]]*=' 1 "key_file setting(s)" || return 1
            assert_absent "${config_path}" '^[[:space:]]*client_ca_file[[:space:]]*=' "receiver client_ca_file" || return 1
            assert_count "${config_path}" '^[[:space:]]*insecure_skip_verify[[:space:]]*=[[:space:]]*false' 1 "insecure_skip_verify = false" || return 1
            assert_absent "${config_path}" '^[[:space:]]*insecure[[:space:]]*=[[:space:]]*true' "plaintext insecure = true" || return 1
            assert_present "${config_path}" '^[[:space:]]*server_name[[:space:]]*=[[:space:]]*"tempo\.example\.internal"' "Tempo server_name" || return 1
            assert_count "${config_path}" '^[[:space:]]*otelcol\.auth\.basic[[:space:]]+"tempo_auth"' 1 "Tempo exporter basic auth" || return 1
            assert_absent "${config_path}" '^[[:space:]]*otelcol\.auth\.bearer[[:space:]]+"' "otelcol.auth.bearer" || return 1
            assert_present "${config_path}" 'sys\.env\("TEMPO_PASSWORD"\)' "TEMPO_PASSWORD env lookup" || return 1
            assert_no_tenant "${config_path}" || return 1
            ;;
        tempo-otlp-bearer)
            assert_common_managed "${config_path}" || return 1
            assert_tempo_otlp_present "${config_path}" || return 1
            assert_mimir_absent "${config_path}" || return 1
            assert_loki_absent "${config_path}" "${managed_config_path}" || return 1
            assert_count "${config_path}" '^[[:space:]]*otelcol\.auth\.bearer[[:space:]]+"tempo_auth"' 1 "Tempo exporter bearer auth" || return 1
            assert_count "${config_path}" '^[[:space:]]*token[[:space:]]*=[[:space:]]*sys\.env\("TEMPO_BEARER_TOKEN"\)' 1 "TEMPO_BEARER_TOKEN lookup" || return 1
            assert_count "${config_path}" '^[[:space:]]*auth[[:space:]]*=[[:space:]]*otelcol\.auth\.bearer\.tempo_auth\.handler' 1 "Tempo exporter bearer handler ref" || return 1
            assert_absent "${config_path}" '^[[:space:]]*otelcol\.auth\.basic[[:space:]]+"' "otelcol.auth.basic" || return 1
            assert_tls_absent "${config_path}" || return 1
            assert_no_tenant "${config_path}" || return 1
            ;;
        tempo-https)
            assert_common_managed "${config_path}" || return 1
            assert_tempo_https_present "${config_path}" 'https://tempo\.example\.internal' || return 1
            assert_mimir_absent "${config_path}" || return 1
            assert_loki_absent "${config_path}" "${managed_config_path}" || return 1
            assert_count "${config_path}" '^[[:space:]]*ca_file[[:space:]]*=' 1 "ca_file setting(s)" || return 1
            assert_count "${config_path}" '^[[:space:]]*cert_file[[:space:]]*=' 1 "cert_file setting(s)" || return 1
            assert_count "${config_path}" '^[[:space:]]*key_file[[:space:]]*=' 1 "key_file setting(s)" || return 1
            assert_absent "${config_path}" '^[[:space:]]*client_ca_file[[:space:]]*=' "receiver client_ca_file" || return 1
            assert_count "${config_path}" '^[[:space:]]*insecure_skip_verify[[:space:]]*=[[:space:]]*false' 1 "insecure_skip_verify = false" || return 1
            assert_absent "${config_path}" '^[[:space:]]*insecure[[:space:]]*=[[:space:]]*true' "plaintext insecure = true" || return 1
            assert_present "${config_path}" '^[[:space:]]*server_name[[:space:]]*=[[:space:]]*"tempo\.example\.internal"' "Tempo server_name" || return 1
            assert_auth_absent "${config_path}" || return 1
            assert_no_tenant "${config_path}" || return 1
            ;;
        tempo-http-insecure)
            assert_common_managed "${config_path}" || return 1
            assert_tempo_https_present "${config_path}" 'http://tempo\.example\.internal:4318' || return 1
            assert_mimir_absent "${config_path}" || return 1
            assert_loki_absent "${config_path}" "${managed_config_path}" || return 1
            assert_absent "${config_path}" '^[[:space:]]*(ca_file|client_ca_file|cert_file|key_file)[[:space:]]*=' "TLS file setting" || return 1
            assert_count "${config_path}" '^[[:space:]]*insecure[[:space:]]*=[[:space:]]*true' 1 "insecure = true" || return 1
            assert_count "${config_path}" '^[[:space:]]*insecure_skip_verify[[:space:]]*=[[:space:]]*true' 1 "insecure_skip_verify = true" || return 1
            assert_absent "${config_path}" '^[[:space:]]*insecure_skip_verify[[:space:]]*=[[:space:]]*false' "insecure_skip_verify = false" || return 1
            assert_auth_absent "${config_path}" || return 1
            assert_no_tenant "${config_path}" || return 1
            ;;
        tempo-otlp-insecure)
            assert_common_managed "${config_path}" || return 1
            assert_tempo_otlp_present "${config_path}" || return 1
            assert_mimir_absent "${config_path}" || return 1
            assert_loki_absent "${config_path}" "${managed_config_path}" || return 1
            assert_absent "${config_path}" '^[[:space:]]*(ca_file|client_ca_file|cert_file|key_file)[[:space:]]*=' "TLS file setting" || return 1
            assert_count "${config_path}" '^[[:space:]]*insecure[[:space:]]*=[[:space:]]*true' 1 "insecure = true" || return 1
            assert_count "${config_path}" '^[[:space:]]*insecure_skip_verify[[:space:]]*=[[:space:]]*true' 1 "insecure_skip_verify = true" || return 1
            assert_absent "${config_path}" '^[[:space:]]*insecure_skip_verify[[:space:]]*=[[:space:]]*false' "insecure_skip_verify = false" || return 1
            assert_auth_absent "${config_path}" || return 1
            assert_no_tenant "${config_path}" || return 1
            ;;
        tempo-otlp-insecure-auth-warn)
            assert_common_managed "${config_path}" || return 1
            assert_tempo_otlp_present "${config_path}" || return 1
            assert_mimir_absent "${config_path}" || return 1
            assert_loki_absent "${config_path}" "${managed_config_path}" || return 1
            assert_count "${config_path}" '^[[:space:]]*insecure[[:space:]]*=[[:space:]]*true' 1 "insecure = true" || return 1
            assert_count "${config_path}" '^[[:space:]]*insecure_skip_verify[[:space:]]*=[[:space:]]*true' 1 "insecure_skip_verify = true" || return 1
            assert_count "${config_path}" '^[[:space:]]*otelcol\.auth\.basic[[:space:]]+"tempo_auth"' 1 "Tempo exporter basic auth" || return 1
            assert_count "${config_path}" '^[[:space:]]*auth[[:space:]]*=[[:space:]]*otelcol\.auth\.basic\.tempo_auth\.handler' 1 "Tempo exporter auth handler ref" || return 1
            assert_no_tenant "${config_path}" || return 1
            ;;
        tempo-receiver-mtls|tempo-receiver-tls|tempo-receiver-tls-htpasswd|tempo-receiver-tls-bearer|tempo-receiver-mtls-htpasswd|tempo-receiver-mtls-bearer)
            assert_common_managed "${config_path}" || return 1
            assert_tempo_otlp_present "${config_path}" || return 1
            assert_mimir_absent "${config_path}" || return 1
            assert_loki_absent "${config_path}" "${managed_config_path}" || return 1
            assert_count "${config_path}" '^[[:space:]]*cert_file[[:space:]]*=' 2 "receiver cert_file(s) (grpc + http)" || return 1
            assert_count "${config_path}" '^[[:space:]]*key_file[[:space:]]*=' 2 "receiver key_file(s) (grpc + http)" || return 1
            assert_absent "${config_path}" '^[[:space:]]*ca_file[[:space:]]*=' "exporter ca_file" || return 1
            assert_absent "${config_path}" '^[[:space:]]*(insecure|insecure_skip_verify)[[:space:]]*=' "exporter insecure flag" || return 1
            assert_no_tenant "${config_path}" || return 1
            if [[ "${scenario}" == *"-mtls"* ]]; then
                assert_count "${config_path}" '^[[:space:]]*client_ca_file[[:space:]]*=' 2 "receiver client_ca_file(s) (grpc + http)" || return 1
            else
                assert_absent "${config_path}" '^[[:space:]]*client_ca_file[[:space:]]*=' "receiver client_ca_file" || return 1
            fi
            if [[ "${scenario}" == *"-htpasswd" ]]; then
                assert_count "${config_path}" '^[[:space:]]*otelcol\.auth\.basic[[:space:]]+"tempo_receiver_auth"' 1 "receiver basic auth block" || return 1
                assert_count "${config_path}" '^[[:space:]]*inline[[:space:]]*=[[:space:]]*sys\.env\("TEMPO_RECEIVER_HTPASSWD"\)' 1 "inline htpasswd env lookup" || return 1
                assert_count "${config_path}" '^[[:space:]]*auth[[:space:]]*=[[:space:]]*otelcol\.auth\.basic\.tempo_receiver_auth\.handler' 2 "receiver auth refs (grpc + http)" || return 1
                assert_absent "${config_path}" '^[[:space:]]*otelcol\.auth\.bearer[[:space:]]+"' "otelcol.auth.bearer" || return 1
            elif [[ "${scenario}" == *"-bearer" ]]; then
                assert_count "${config_path}" '^[[:space:]]*otelcol\.auth\.bearer[[:space:]]+"tempo_receiver_auth"' 1 "receiver bearer auth block" || return 1
                assert_count "${config_path}" '^[[:space:]]*token[[:space:]]*=[[:space:]]*sys\.env\("TEMPO_RECEIVER_BEARER_TOKEN"\)' 1 "receiver bearer env lookup" || return 1
                assert_count "${config_path}" '^[[:space:]]*auth[[:space:]]*=[[:space:]]*otelcol\.auth\.bearer\.tempo_receiver_auth\.handler' 2 "receiver auth refs (grpc + http)" || return 1
                assert_absent "${config_path}" '^[[:space:]]*otelcol\.auth\.basic[[:space:]]+"' "otelcol.auth.basic" || return 1
            else
                assert_auth_absent "${config_path}" || return 1
            fi
            ;;
        tempo-receiver-auth-no-tls-warn)
            assert_common_managed "${config_path}" || return 1
            assert_tempo_otlp_present "${config_path}" || return 1
            assert_mimir_absent "${config_path}" || return 1
            assert_loki_absent "${config_path}" "${managed_config_path}" || return 1
            assert_tls_absent "${config_path}" || return 1
            assert_count "${config_path}" '^[[:space:]]*otelcol\.auth\.bearer[[:space:]]+"tempo_receiver_auth"' 1 "receiver bearer auth block" || return 1
            assert_count "${config_path}" '^[[:space:]]*auth[[:space:]]*=[[:space:]]*otelcol\.auth\.bearer\.tempo_receiver_auth\.handler' 2 "receiver auth refs (grpc + http)" || return 1
            assert_no_tenant "${config_path}" || return 1
            ;;
        full-stack-mtls-auth)
            assert_common_managed "${config_path}" || return 1
            assert_block_attr "${config_path}" "livedebugging" '^[[:space:]]*enabled[[:space:]]*=[[:space:]]*true' "enabled = true" || return 1
            assert_mimir_present "${config_path}" || return 1
            assert_loki_present "${config_path}" || return 1
            assert_tempo_otlp_present "${config_path}" || return 1
            assert_count "${config_path}" '^[[:space:]]*ca_file[[:space:]]*=' 3 "exporter ca_file(s)" || return 1
            assert_count "${config_path}" '^[[:space:]]*client_ca_file[[:space:]]*=' 2 "receiver client_ca_file(s) (grpc + http)" || return 1
            assert_count "${config_path}" '^[[:space:]]*cert_file[[:space:]]*=' 5 "cert_file(s) (3 exporter + 2 receiver)" || return 1
            assert_count "${config_path}" '^[[:space:]]*key_file[[:space:]]*=' 5 "key_file(s) (3 exporter + 2 receiver)" || return 1
            assert_count "${config_path}" '^[[:space:]]*insecure_skip_verify[[:space:]]*=[[:space:]]*false' 3 "insecure_skip_verify = false" || return 1
            assert_absent "${config_path}" '^[[:space:]]*insecure[[:space:]]*=[[:space:]]*true' "plaintext insecure = true" || return 1
            assert_present "${config_path}" '^[[:space:]]*server_name[[:space:]]*=[[:space:]]*"mimir\.example\.internal"' "Mimir server_name" || return 1
            assert_present "${config_path}" '^[[:space:]]*server_name[[:space:]]*=[[:space:]]*"loki\.example\.internal"' "Loki server_name" || return 1
            assert_present "${config_path}" '^[[:space:]]*server_name[[:space:]]*=[[:space:]]*"tempo\.example\.internal"' "Tempo server_name" || return 1
            assert_count "${config_path}" '^[[:space:]]*basic_auth[[:space:]]*\{' 2 "basic_auth block(s) (Mimir + Loki)" || return 1
            assert_count "${config_path}" '^[[:space:]]*otelcol\.auth\.basic[[:space:]]+"tempo_auth"' 1 "Tempo exporter basic auth" || return 1
            assert_absent "${config_path}" '^[[:space:]]*otelcol\.auth\.bearer[[:space:]]+"' "otelcol.auth.bearer" || return 1
            assert_tenant_exact "${config_path}" "ci-tenant" 3 "homeassistant" || return 1
            ;;
        full-stack-bearer-mtls)
            assert_common_managed "${config_path}" || return 1
            assert_block_attr "${config_path}" "livedebugging" '^[[:space:]]*enabled[[:space:]]*=[[:space:]]*true' "enabled = true" || return 1
            assert_mimir_present "${config_path}" || return 1
            assert_loki_present "${config_path}" || return 1
            assert_tempo_otlp_present "${config_path}" || return 1
            assert_count "${config_path}" '^[[:space:]]*ca_file[[:space:]]*=' 3 "exporter ca_file(s)" || return 1
            assert_count "${config_path}" '^[[:space:]]*client_ca_file[[:space:]]*=' 2 "receiver client_ca_file(s) (grpc + http)" || return 1
            assert_count "${config_path}" '^[[:space:]]*cert_file[[:space:]]*=' 5 "cert_file(s) (3 exporter + 2 receiver)" || return 1
            assert_count "${config_path}" '^[[:space:]]*key_file[[:space:]]*=' 5 "key_file(s) (3 exporter + 2 receiver)" || return 1
            assert_count "${config_path}" '^[[:space:]]*insecure_skip_verify[[:space:]]*=[[:space:]]*false' 3 "insecure_skip_verify = false" || return 1
            assert_absent "${config_path}" '^[[:space:]]*insecure[[:space:]]*=[[:space:]]*true' "plaintext insecure = true" || return 1
            assert_count "${config_path}" '^[[:space:]]*bearer_token[[:space:]]*=[[:space:]]*sys\.env\("MIMIR_BEARER_TOKEN"\)' 1 "Mimir bearer_token" || return 1
            assert_count "${config_path}" '^[[:space:]]*bearer_token[[:space:]]*=[[:space:]]*sys\.env\("LOKI_BEARER_TOKEN"\)' 1 "Loki bearer_token" || return 1
            assert_count "${config_path}" '^[[:space:]]*otelcol\.auth\.bearer[[:space:]]+"tempo_auth"' 1 "Tempo exporter bearer auth" || return 1
            assert_count "${config_path}" '^[[:space:]]*otelcol\.auth\.bearer[[:space:]]+"tempo_receiver_auth"' 1 "Tempo receiver bearer auth" || return 1
            assert_count "${config_path}" '^[[:space:]]*auth[[:space:]]*=[[:space:]]*otelcol\.auth\.bearer\.tempo_auth\.handler' 1 "Tempo exporter bearer ref" || return 1
            assert_count "${config_path}" '^[[:space:]]*auth[[:space:]]*=[[:space:]]*otelcol\.auth\.bearer\.tempo_receiver_auth\.handler' 2 "Tempo receiver bearer refs" || return 1
            assert_absent "${config_path}" '^[[:space:]]*basic_auth[[:space:]]*\{' "basic_auth block" || return 1
            assert_absent "${config_path}" '^[[:space:]]*otelcol\.auth\.basic[[:space:]]+"' "otelcol.auth.basic" || return 1
            assert_tenant_exact "${config_path}" "ci-tenant" 3 "homeassistant" || return 1
            ;;
        full-stack-insecure)
            assert_common_managed "${config_path}" || return 1
            assert_mimir_present "${config_path}" || return 1
            assert_loki_present "${config_path}" || return 1
            assert_tempo_https_present "${config_path}" 'https://tempo\.example\.internal' || return 1
            assert_absent "${config_path}" '^[[:space:]]*(ca_file|client_ca_file|cert_file|key_file)[[:space:]]*=' "TLS file setting" || return 1
            assert_count "${config_path}" '^[[:space:]]*insecure_skip_verify[[:space:]]*=[[:space:]]*true' 3 "insecure_skip_verify = true" || return 1
            assert_absent "${config_path}" '^[[:space:]]*insecure_skip_verify[[:space:]]*=[[:space:]]*false' "insecure_skip_verify = false" || return 1
            assert_absent "${config_path}" '^[[:space:]]*insecure[[:space:]]*=[[:space:]]*true' "plaintext insecure = true" || return 1
            assert_present "${config_path}" '^[[:space:]]*server_name[[:space:]]*=[[:space:]]*"mimir\.example\.internal"' "Mimir server_name" || return 1
            assert_present "${config_path}" '^[[:space:]]*server_name[[:space:]]*=[[:space:]]*"loki\.example\.internal"' "Loki server_name" || return 1
            assert_present "${config_path}" '^[[:space:]]*server_name[[:space:]]*=[[:space:]]*"tempo\.example\.internal"' "Tempo server_name" || return 1
            assert_auth_absent "${config_path}" || return 1
            assert_tenant_exact "${config_path}" "homeassistant" 3 "ci-tenant" || return 1
            ;;
        custom-config)
            assert_file_absent "${managed_config_path}" || return 1
            if [[ "${config_path}" != "${extra_arg}" ]]; then
                printf "ERROR: Expected CONFIG_PATH='%s', got '%s'.\n" "${extra_arg}" "${config_path}" >&2
                return 1
            fi
            assert_file_exists "${config_path}" || return 1
            ;;
        *)
            printf "ERROR: No assertions defined for positive scenario '%s'.\n" "${scenario}" >&2
            return 1
            ;;
    esac
}
