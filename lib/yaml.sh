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
    print("[ERROR]   Compose document must be a YAML mapping.", file=sys.stderr)
    sys.exit(1)

if "services" not in config:
    print(
        "[ERROR]   Invalid Compose structure: top-level 'services' is required.",
        file=sys.stderr,
    )
    sys.exit(1)

services = config["services"]
# YAML parses an empty "services:" section as None. Treat it as an empty
# mapping so network-only Compose projects remain valid for poddev.
if services is None:
    services = {}

if not isinstance(services, dict):
    print(
        "[ERROR]   Invalid Compose structure: top-level 'services' must be a mapping.",
        file=sys.stderr,
    )
    sys.exit(1)

invalid_services = [
    name for name, definition in services.items()
    if not isinstance(name, str) or not name.strip()
    or not isinstance(definition, dict)
]
if invalid_services:
    print(
        "[ERROR]   Invalid service definition(s): "
        + ", ".join(repr(name) for name in invalid_services)
        + ". Each service must be a mapping.",
        file=sys.stderr,
    )
    sys.exit(1)

print(f"[OK]      Compose structure is valid ({len(services)} service(s)).")
if not services:
    print("[INFO]    No active services; infrastructure resources can still be prepared.")

# Detect only direct service keys under a top-level services section.
# This is heuristic; comments that match this shape may still be ordinary comments.
import re

services_header = re.compile(r"^(?P<comment># ?)?services\s*:\s*(?:#.*)?$")
service_key = re.compile(r"^  # ([A-Za-z0-9_.-]+)\s*:\s*(?:#.*)?$")
commented_service_key = re.compile(r"^#   ([A-Za-z0-9_.-]+)\s*:\s*(?:#.*)?$")

in_services = False
commented_header = False
commented_services = []

for line in content.splitlines():
    header = services_header.match(line)
    if header:
        in_services = True
        commented_header = header.group("comment") is not None
        continue

    if in_services:
        if line and not line[0].isspace() and not line.startswith("#"):
            break
        if line.startswith("# ") and not commented_header:
            break

        match = (
            commented_service_key.match(line)
            if commented_header
            else service_key.match(line)
        )
        if match:
            name = match.group(1)
            if name not in commented_services:
                commented_services.append(name)

if commented_services:
    print("[INFO]    Possible commented services:")
    for name in commented_services:
        print(f"          - {name}")
PY
}
