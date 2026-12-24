#!/usr/bin/env python3

# Copyright (C) 2026 TheSpirit@Spiritscorp
#
# This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

"""Synchronize hardcoded Shields.io app-version badges in app README files.

Reads each app's upstream core version from ``<app>/Dockerfile`` (``ARG``/``ENV <APP>_VERSION``)
and updates the matching static Shields.io badge in ``README.md`` and ``README_de.md``:

- App version badge:
  ``[![<App> App Version](https://img.shields.io/badge/<App>%20App%20Version-<ver>-orange?style=plastic&logo=grafana)]``

Formatting rules:
- ``alloy`` keeps a leading ``v`` (for example ``v1.23.0``).
- ``mimir`` omits the leading ``v`` (for example ``3.2.3``) to match the upstream release title format.

The script works regardless of whether it resides in the repository root or in a subdirectory such as ``scripts/``;
an explicit root can also be passed via ``--repo-root``. Existing line endings (LF or CRLF) are preserved.

Exit Codes:
    0: All targeted badges are up to date or were updated successfully.
    1: An error occurred, or ``--check`` detected at least one outdated badge.
"""

from __future__ import annotations

import argparse
import os
import pathlib
import re
import sys

KNOWN_APPS: tuple[str, ...] = ("alloy", "mimir")
APPS_WITHOUT_V_PREFIX: frozenset[str] = frozenset({""})


def resolve_repo_root(explicit_root: str | None = None) -> pathlib.Path:
    """Resolve the repository root directory.

    If ``explicit_root`` is provided, it is expanded, resolved, and validated. Otherwise, the function walks upward from
    the script's directory looking first for a directory containing at least one known app's ``Dockerfile``,
    then for a ``.git`` directory or file, and finally falls back to the script's own directory.

    Args:
        explicit_root: Optional repository root path supplied via CLI.

    Returns:
        Absolute path to the resolved repository root directory.

    Raises:
        FileNotFoundError: If ``explicit_root`` does not exist or is not a directory.
    """
    if explicit_root:
        candidate = pathlib.Path(explicit_root).expanduser().resolve()
        if not candidate.is_dir():
            raise FileNotFoundError(
                f"Specified repository root does not exist or is not a directory: {candidate}"
            )
        return candidate

    script_dir = pathlib.Path(__file__).resolve().parent
    search_dirs = (script_dir, *script_dir.parents)

    for candidate in search_dirs:
        if any((candidate / app / "Dockerfile").is_file() for app in KNOWN_APPS):
            return candidate

    for candidate in search_dirs:
        if (candidate / ".git").exists():
            return candidate

    return script_dir


def escape_shields(version: str, add_v_prefix: bool = True) -> str:
    """Normalize and escape a version string for Shields.io static badges.

    Either ensures or strips a leading ``v`` depending on ``add_v_prefix``, then escapes underscores (``__``)
    and hyphens (``--``) according to the Shields.io static badge specification.

    Args:
        version: Raw version string (for example ``1.23.0`` or ``v3.2.3``).
        add_v_prefix: If ``True``, prepend ``v`` when missing; if ``False``, strip a leading ``v`` when present.

    Returns:
        Normalized and Shields.io-escaped version string, or an empty string if ``version`` contains only whitespace.
    """
    normalized = version.strip()
    if not normalized:
        return ""
    if add_v_prefix and not normalized.startswith("v"):
        normalized = f"v{normalized}"
    elif not add_v_prefix:
        normalized = normalized.removeprefix("v")
    return normalized.replace("_", "__").replace("-", "--")


def read_dockerfile_version(dockerfile_path: pathlib.Path, app: str) -> str:
    """Extract the literal upstream core version from an app ``Dockerfile``.

    Searches for ``ARG`` or ``ENV`` declarations named ``<APP>_VERSION`` and
    skips entries that reference other shell or build variables (``$``).

    Args:
        dockerfile_path: Path to the app's ``Dockerfile``.
        app: App identifier (for example ``alloy`` or ``mimir``).

    Returns:
        The literal version value assigned to ``<APP>_VERSION``.

    Raises:
        OSError: If ``dockerfile_path`` cannot be read.
        ValueError: If no literal ``<APP>_VERSION`` declaration is found.
    """
    text = dockerfile_path.read_text(encoding="utf-8")
    var_name = f"{app.upper()}_VERSION"
    pattern = rf'^\s*(?:ARG|ENV)\s+{re.escape(var_name)}(?:=|\s+)["\']?([^"\'\s#]+)["\']?'
    for match in re.finditer(pattern, text, re.MULTILINE):
        value = match.group(1)
        if "$" not in value:
            return value
    raise ValueError( f"Could not find literal '{var_name}' in {dockerfile_path} " f"(pass --{app}-core to override)" )


def replace_badge( text: str, pattern: str, new_version: str, label: str, path: pathlib.Path, ) -> str:
    """Replace the version segment inside matching Shields.io badge markup.

    The regular expression must define two capture groups: the prefix before
    the version token (group 1) and the suffix after it (group 2).

    Args:
        text: Full Markdown contents of the README file.
        pattern: Regular expression matching the target badge with two groups.
        new_version: Shields.io-escaped version string to insert.
        label: Human-readable badge name used in error reporting.
        path: Source file path used in error reporting.

    Returns:
        Updated Markdown text with the replaced badge version(s).

    Raises:
        ValueError: If ``pattern`` matches no badge in ``text``.
    """
    updated, count = re.subn( pattern, lambda match: f"{match.group(1)}{new_version}{match.group(2)}", text, )
    if count == 0:
        raise ValueError(f"Badge '{label}' not found in {path}")
    return updated


def parse_args() -> argparse.Namespace:
    """Parse command-line arguments and environment variable overrides.

    Returns:
        Populated ``argparse.Namespace`` containing execution options.
    """
    parser = argparse.ArgumentParser( description="Synchronize Shields.io app-version badges in README.md and README_de.md." )
    parser.add_argument(
        "app",
        nargs="?",
        default="all",
        choices=("all", *KNOWN_APPS),
        help="Target app to update (default: all).",
    )
    parser.add_argument(
        "--repo-root",
        default=None,
        help="Explicit path to the repository root (auto-detected if omitted).",
    )
    parser.add_argument(
        "--check",
        action="store_true",
        help="Verify badges without writing files; exit 1 if any badge is outdated.",
    )
    parser.add_argument(
        "--alloy-core",
        default=os.environ.get("ALLOY_CORE", ""),
        help="Override Grafana Alloy core version (env: ALLOY_CORE).",
    )
    parser.add_argument(
        "--mimir-core",
        default=os.environ.get("MIMIR_CORE", ""),
        help="Override Grafana Mimir core version (env: MIMIR_CORE).",
    )
    return parser.parse_args()


def main() -> int:
    """Run the badge synchronization workflow across the selected apps.

    Returns:
        ``0`` when all badges are current or updated without errors; ``1`` if
        validation fails, an error occurs, or ``--check`` finds drift.
    """
    args = parse_args()

    try:
        repo_root = resolve_repo_root(args.repo_root)
    except FileNotFoundError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    apps = KNOWN_APPS if args.app == "all" else (args.app,)
    errors: list[str] = []
    outdated = False

    for app in apps:
        app_dir = repo_root / app
        if not app_dir.is_dir():
            errors.append( f"Directory missing: {app_dir} (pass --repo-root if running outside the repository)" )
            continue

        title = app.capitalize()
        core_override = getattr(args, f"{app}_core").strip()
        add_v_prefix = app not in APPS_WITHOUT_V_PREFIX

        try:
            core_ver = escape_shields( core_override or read_dockerfile_version(app_dir / "Dockerfile", app), add_v_prefix=add_v_prefix, )

            core_pattern = (
                rf"(\[!\[{re.escape(title)} App Version\]\(https://img\.shields\.io/badge/"
                rf"{re.escape(title)}(?:%20|_)App(?:%20|_)Version-)"
                r"[^?\s)]+?"
                r"(-orange\?style=plastic&logo=grafana\)\])"
            )

            readmes = [ path for path in (app_dir / "README.md", app_dir / "README_de.md") if path.is_file() ]
            if not readmes:
                raise ValueError(f"No README.md / README_de.md found in {app_dir}")

            for readme in readmes:
                with readme.open("r", encoding="utf-8", newline="") as file_handle:
                    original = file_handle.read()

                updated = replace_badge( original, core_pattern, core_ver, f"{title} App Version", readme )

                rel_path = readme.relative_to(repo_root)
                if updated != original:
                    outdated = True
                    if args.check:
                        print(f"[OUTDATED] {rel_path} -> {core_ver}")
                    else:
                        with readme.open("w", encoding="utf-8", newline="") as file_handle:
                            file_handle.write(updated)
                        print(f"[UPDATED]  {rel_path} ({core_ver})")
                else:
                    print(f"[OK]       {rel_path} already up to date ({core_ver})")
        except Exception as exc:
            errors.append(f"[{app}] {exc}")

    if errors:
        for err in errors:
            print(f"ERROR: {err}", file=sys.stderr)
        return 1
    if args.check and outdated:
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
