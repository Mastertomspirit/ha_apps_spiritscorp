#!/usr/bin/env bash

# Copyright (C) 2026 TheSpirit@Spiritscorp
#
# This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

# shellcheck shell=bash

# Ensures dest_dir contains the exact set of .alloy templates from src_dir
# (ignoring the generated managed config file when both share the same folder).
verify_exact_module_set() {
    local src_dir="$1"
    local dest_dir="$2"
    local managed_config_path="$3"

    local managed_name
    managed_name="$(basename "${managed_config_path}")"

    if [[ ! -d "${dest_dir}" ]]; then
        printf "ERROR: Deployed modules directory does not exist: %s\n" "${dest_dir}" >&2
        return 1
    fi

    local -a src_modules=()
    shopt -s nullglob
    src_modules=("${src_dir}"/*.alloy)
    shopt -u nullglob

    if [[ "${#src_modules[@]}" -eq 0 ]]; then
        printf "ERROR: No .alloy templates found in '%s'.\n" "${src_dir}" >&2
        return 1
    fi

    declare -A expected_set=()
    local src_mod name
    for src_mod in "${src_modules[@]}"; do
        name="$(basename "${src_mod}")"
        expected_set["${name}"]=1
        if [[ ! -f "${dest_dir}/${name}" ]]; then
            printf "ERROR: Missing deployed module '%s' in '%s'.\n" "${name}" "${dest_dir}" >&2
            return 1
        fi
    done

    local -a dest_modules=()
    shopt -s nullglob
    dest_modules=("${dest_dir}"/*.alloy)
    shopt -u nullglob

    local dest_mod
    for dest_mod in "${dest_modules[@]}"; do
        name="$(basename "${dest_mod}")"
        if [[ "${name}" == "${managed_name}" ]]; then
            continue
        fi
        if [[ -z "${expected_set[${name}]+x}" ]]; then
            printf "ERROR: Unexpected extra module '%s' found in '%s'.\n" "${name}" "${dest_dir}" >&2
            return 1
        fi
    done
}

# Verifies initial copy, restart persistence, selective per-file restore,
# and full directory recreation across isolated simulated restarts.
assert_module_lifecycle() {
    local src_dir="$1"
    local dest_dir="$2"
    local managed_config_path="$3"
    local lib_dir="$4"
    local options_file="$5"
    local sandbox="$6"

    local -a src_modules=()
    shopt -s nullglob
    src_modules=("${src_dir}"/*.alloy)
    shopt -u nullglob

    if [[ "${#src_modules[@]}" -eq 0 ]]; then
        printf "ERROR: No .alloy module templates found in '%s'.\n" "${src_dir}" >&2
        return 1
    fi

    # 1. Initial deployment matches every template byte-for-byte.
    verify_exact_module_set "${src_dir}" "${dest_dir}" "${managed_config_path}"
    local src_mod name
    for src_mod in "${src_modules[@]}"; do
        name="$(basename "${src_mod}")"
        if ! cmp -s "${src_mod}" "${dest_dir}/${name}"; then
            printf "ERROR: Initial deployed module '%s' differs from template '%s'.\n" "${dest_dir}/${name}" "${src_mod}" >&2
            return 1
        fi
    done
    printf "[INFO] Verified initial deployment of %d module(s).\n" "${#src_modules[@]}"

    # 2. Manual edits across every module survive a restart untouched.
    local marker
    for src_mod in "${src_modules[@]}"; do
        name="$(basename "${src_mod}")"
        marker="// MANUAL_EDIT_MARKER_${name}"
        printf '\n%s\n' "${marker}" >> "${dest_dir}/${name}"
    done

    sandbox_run_restart "${lib_dir}" "${options_file}" "${sandbox}"
    verify_exact_module_set "${src_dir}" "${dest_dir}" "${managed_config_path}"

    for src_mod in "${src_modules[@]}"; do
        name="$(basename "${src_mod}")"
        marker="// MANUAL_EDIT_MARKER_${name}"
        if ! grep -Fqx "${marker}" "${dest_dir}/${name}"; then
            printf "ERROR: Existing module '%s' was overwritten on restart.\n" "${name}" >&2
            return 1
        fi
    done
    printf "[INFO] Verified restart persistence for all %d edited module(s).\n" "${#src_modules[@]}"

    # 3. Deleting one module restores only that file from templates and preserves all others.
    local target_src target_name other_src other_name other_marker
    for target_src in "${src_modules[@]}"; do
        target_name="$(basename "${target_src}")"
        rm -f "${dest_dir}/${target_name}"
        if [[ -e "${dest_dir}/${target_name}" ]]; then
            printf "ERROR: Failed to delete module '%s' before selective restore test.\n" "${target_name}" >&2
            return 1
        fi

        sandbox_run_restart "${lib_dir}" "${options_file}" "${sandbox}"
        verify_exact_module_set "${src_dir}" "${dest_dir}" "${managed_config_path}"

        if ! cmp -s "${target_src}" "${dest_dir}/${target_name}"; then
            printf "ERROR: Deleted module '%s' was not restored identically from template.\n" "${target_name}" >&2
            return 1
        fi

        for other_src in "${src_modules[@]}"; do
            other_name="$(basename "${other_src}")"
            if [[ "${other_name}" == "${target_name}" ]]; then
                continue
            fi
            other_marker="// MANUAL_EDIT_MARKER_${other_name}"
            if ! grep -Fqx "${other_marker}" "${dest_dir}/${other_name}"; then
                printf "ERROR: Restoring '%s' unexpectedly overwrote unrelated module '%s'.\n" "${target_name}" "${other_name}" >&2
                return 1
            fi
        done

        # Re-mark the restored module so the next iteration checks it as an untouched peer.
        printf '\n// MANUAL_EDIT_MARKER_%s\n' "${target_name}" >> "${dest_dir}/${target_name}"
    done
    printf "[INFO] Verified selective restore for all %d module(s).\n" "${#src_modules[@]}"

    # 4. Deleting the entire modules directory recreates the folder and fresh default templates.
    rm -rf "${dest_dir:?}"
    if [[ -e "${dest_dir}" ]]; then
        printf "ERROR: Failed to delete modules directory '%s'.\n" "${dest_dir}" >&2
        return 1
    fi

    sandbox_run_restart "${lib_dir}" "${options_file}" "${sandbox}"
    if [[ ! -f "${managed_config_path}" ]]; then
        printf "ERROR: Managed config '%s' was not recreated after folder removal.\n" "${managed_config_path}" >&2
        return 1
    fi
    verify_exact_module_set "${src_dir}" "${dest_dir}" "${managed_config_path}"

    for src_mod in "${src_modules[@]}"; do
        name="$(basename "${src_mod}")"
        if ! cmp -s "${src_mod}" "${dest_dir}/${name}"; then
            printf "ERROR: Module '%s' was not freshly restored after folder removal.\n" "${name}" >&2
            return 1
        fi
    done
    printf "[INFO] Verified full directory recreation and default template restore.\n"
}

# Executes a scenario in an isolated sandbox directory and subshell (with strict errexit
# re-enabled inside the subshell), then checks either pass output or expected failure output.
run_scenario() {
    local config_yaml="$1"
    local tls_dir="$2"
    local lib_dir="$3"
    local tmp_dir="$4"
    local scenario="$5"
    local expect="$6"
    local extra_arg="${7:-}"
    local expected_pattern="${8:-}"

    local sandbox="${tmp_dir}/${scenario}-${expect}"
    local options_file="${sandbox}/options.json"
    local log_file="${sandbox}/run.log"
    mkdir -p "${sandbox}"

    build_options_json "${config_yaml}" "${tls_dir}" "${scenario}" "${options_file}" "${extra_arg}"

    local rc=0
    set +e
    (
        set -Eeuo pipefail
        sandbox_exec_initial "${lib_dir}" "${options_file}" "${sandbox}" "${scenario}" "${extra_arg}"
    ) >"${log_file}" 2>&1
    rc=$?
    set -e

    # Lifecycle restarts run outside the initial subshell so readonly vars do not leak between runs.
    if [[ "${expect}" == "pass" && "${rc}" -eq 0 && "${scenario}" == "loki-only" ]]; then
        set +e
        (
            set -Eeuo pipefail
            assert_module_lifecycle \
                "${lib_dir}/modules" \
                "${sandbox}/config" \
                "${sandbox}/config/generated_config.alloy" \
                "${lib_dir}" \
                "${options_file}" \
                "${sandbox}"
        ) >>"${log_file}" 2>&1
        rc=$?
        set -e
    fi

    if [[ "${expect}" == "pass" ]]; then
        if [[ "${rc}" -eq 0 ]]; then
            printf "[PASS] Scenario '%s'\n" "${scenario}"
            return 0
        fi
        printf "[FAIL] Scenario '%s' failed (exit=%d)\n" "${scenario}" "${rc}" >&2
        sed 's/^/       /' "${log_file}" >&2
        return 1
    fi
    if [[ "${rc}" -eq 125 ]] || grep -q '^HARNESS_ERROR:' "${log_file}"; then
        printf "[FAIL] Negative scenario '%s' aborted due to test harness error (exit=%d):\n" "${scenario}" "${rc}" >&2
        sed 's/^/       /' "${log_file}" >&2
        return 1
    fi
    if [[ "${rc}" -eq 0 ]]; then
        printf "[FAIL] Negative scenario '%s' unexpectedly succeeded!\n" "${scenario}" >&2
        sed 's/^/       /' "${log_file}" >&2
        return 1
    fi
    if [[ ! -s "${log_file}" ]]; then
        printf "[FAIL] Negative scenario '%s' exited with %d without any error output.\n" "${scenario}" "${rc}" >&2
        return 1
    fi
    if grep -Eq '(command not found|unbound variable|readonly variable|bad substitution|ambiguous redirect|bash:.*syntax error)' "${log_file}"; then
        printf "[FAIL] Negative scenario '%s' failed due to a shell error (exit=%d):\n" "${scenario}" "${rc}" >&2
        sed 's/^/       /' "${log_file}" >&2
        return 1
    fi
    if [[ -z "${expected_pattern}" ]]; then
        printf "[FAIL] Negative scenario '%s' has no expected_pattern configured.\n" "${scenario}" >&2
        return 1
    fi
    if ! grep -Eq "${expected_pattern}" "${log_file}"; then
        printf "[FAIL] Negative scenario '%s' failed (exit=%d), but output did not match /%s/:\n" \
            "${scenario}" "${rc}" "${expected_pattern}" >&2
        sed 's/^/       /' "${log_file}" >&2
        return 1
    fi

    printf "[PASS] Negative scenario '%s' rejected as expected (exit=%d)\n" "${scenario}" "${rc}"
    return 0
}
