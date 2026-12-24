#!/usr/bin/env bash

# Copyright (C) 2026 TheSpirit@Spiritscorp
#
# This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

# shellcheck shell=bash

# Verifies consistency across config.yaml options/schema, translation YAML files,
# and bashio::config references in the app shell libraries.
check_schema_consistency() {
    local config_yaml="$1"
    local translations_dir="$2"
    local lib_dir="$3"

    python3 - "${config_yaml}" "${translations_dir}" "${lib_dir}" <<'PY'
import pathlib
import re
import sys
import yaml

config_path = pathlib.Path(sys.argv[1])
translations_dir = pathlib.Path(sys.argv[2])
lib_dir = pathlib.Path(sys.argv[3])

errors = []

cfg = yaml.safe_load(config_path.read_text(encoding="utf-8"))
if not isinstance(cfg, dict):
    sys.exit("[FAIL] config.yaml did not parse as a mapping.")

options = cfg.get("options")
if options is None:
    options = {}
if not isinstance(options, dict):
    sys.exit("[FAIL] config.yaml 'options' must be a mapping.")

schema = cfg.get("schema")
if not isinstance(schema, dict) or not schema:
    sys.exit("[FAIL] config.yaml is missing a non-empty 'schema' mapping.")

schema_keys = set(schema.keys())
option_keys = set(options.keys())

for key in sorted(option_keys - schema_keys):
    errors.append(f"options key '{key}' is missing from schema.")

for key in sorted(schema_keys - option_keys):
    schema_type = schema[key]
    is_optional = isinstance(schema_type, str) and schema_type.endswith("?")
    if not is_optional:
        errors.append(f"required schema key '{key}' ({schema_type}) has no default in options.")

trans_files = sorted(translations_dir.glob("*.yaml")) if translations_dir.is_dir() else []
if not trans_files:
    errors.append(f"No translation YAML files found in '{translations_dir}'.")

for tf in trans_files:
    data = yaml.safe_load(tf.read_text(encoding="utf-8")) or {}
    if not isinstance(data, dict):
        errors.append(f"{tf.name}: translation file did not parse as a mapping.")
        continue

    conf = data.get("configuration")
    if not isinstance(conf, dict):
        errors.append(f"{tf.name}: missing 'configuration' mapping.")
        continue

    conf_keys = set(conf.keys())
    for key in sorted(schema_keys - conf_keys):
        errors.append(f"{tf.name}: missing translation entry for schema key '{key}'.")
    for key in sorted(conf_keys - schema_keys):
        errors.append(f"{tf.name}: stale translation entry '{key}' not present in schema.")

    for key in sorted(schema_keys & conf_keys):
        entry = conf[key]
        if not isinstance(entry, dict):
            errors.append(f"{tf.name}: '{key}' must be a mapping with 'name' and 'description'.")
            continue
        for field in ("name", "description"):
            val = entry.get(field)
            if not isinstance(val, str) or not val.strip():
                errors.append(f"{tf.name}: '{key}.{field}' is missing or empty.")

ref_re = re.compile(r"\bbashio::config(?:\.(?:has_value|exists|true|false))?\s+['\"]([a-zA-Z0-9_]+)['\"]")
sh_files = sorted(lib_dir.rglob("*.sh"))
if not sh_files:
    errors.append(f"No shell scripts found under '{lib_dir}'.")

referenced_keys = {}
for sh_file in sh_files:
    for lineno, line in enumerate(sh_file.read_text(encoding="utf-8").splitlines(), start=1):
        if line.lstrip().startswith("#"):
            continue
        for match in ref_re.finditer(line):
            key = match.group(1)
            referenced_keys.setdefault(key, f"{sh_file.relative_to(lib_dir)}:{lineno}")

for key, loc in sorted(referenced_keys.items()):
    if key not in schema_keys:
        errors.append(f"Script {loc} reads bashio::config '{key}', which is missing from schema.")

if errors:
    for err in errors:
        print(f"[FAIL] {err}", file=sys.stderr)
    sys.exit(1)

print(
    f"[PASS] Schema ({len(schema_keys)} keys), {len(trans_files)} translation file(s), "
    f"and {len(referenced_keys)} bashio::config reference(s) are consistent."
)
PY
}
