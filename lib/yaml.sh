#!/usr/bin/env bash

poddev_yaml_extract_services() {
    python3 "$PODDEV_ROOT/lib/compose_services.py"
}

poddev_yaml_validate() {
    local yaml_file="$1"

    python3 - "$yaml_file" <<'PY'
import sys
import yaml

path = sys.argv[1]


def show_location(label, mark, lines, *, detected_at=None):
    line_number = mark.line + 1
    column_number = mark.column + 1
    print(
        f"  {label}: {path}:{line_number}:{column_number}",
        file=sys.stderr,
    )

    if detected_at is not None:
        print(
            f"  Detected at: {path}:{detected_at.line + 1}:{detected_at.column + 1}",
            file=sys.stderr,
        )

    first = max(0, mark.line - 2)
    last = min(len(lines), mark.line + 3)
    width = len(str(last))

    for index in range(first, last):
        print(
            f"  {index + 1:>{width}} | {lines[index]}",
            file=sys.stderr,
        )
        if index == mark.line:
            print(
                f"  {'':>{width}} | {' ' * mark.column}^",
                file=sys.stderr,
            )


try:
    with open(path, encoding="utf-8") as stream:
        content = stream.read()

    lines = content.splitlines()
    config = yaml.safe_load(content)
except yaml.YAMLError as error:
    problem_mark = getattr(error, "problem_mark", None)
    context_mark = getattr(error, "context_mark", None)
    problem = getattr(error, "problem", None) or str(error).splitlines()[0]

    # For scanner/parser errors, context_mark often points to the malformed
    # token, while problem_mark points later to where parsing became impossible.
    location_mark = context_mark or problem_mark

    print("YAML syntax error:", file=sys.stderr)
    if location_mark is not None:
        detected_at = (
            problem_mark
            if context_mark is not None
            and problem_mark is not None
            and (context_mark.line, context_mark.column)
                != (problem_mark.line, problem_mark.column)
            else None
        )
        show_location(
            "Location",
            location_mark,
            lines if "lines" in locals() else [],
            detected_at=detected_at,
        )
    else:
        print(f"  File: {path}", file=sys.stderr)

    print(f"  Problem: {problem}", file=sys.stderr)
    sys.exit(1)
except (OSError, UnicodeError) as error:
    print(f"{path}: unable to read YAML file: {error}", file=sys.stderr)
    sys.exit(1)

print("[OK]      YAML syntax is valid.")

if not isinstance(config, dict):
    print("[WARNING] Compose document must be a YAML mapping.")
    sys.exit(0)

services = config.get("services")

if not isinstance(services, dict):
    print("[WARNING] Missing or invalid top-level 'services' mapping.")
elif not services:
    print("[WARNING] No active services found.")
PY
}
