#!/usr/bin/env bash

poddev_yaml_extract_services() {
    python3 "$PODDEV_ROOT/lib/compose_services.py"
}

poddev_yaml_validate() {
    local yaml_file="$1"

    python3 - "$yaml_file" <<'PY'
import re
import sys
import yaml

path = sys.argv[1]

try:
    with open(path, encoding="utf-8") as stream:
        content = stream.read()

    config = yaml.safe_load(content)
except yaml.YAMLError as error:
    mark = getattr(error, "problem_mark", None) or getattr(error, "context_mark", None)
    problem = getattr(error, "problem", None) or str(error).splitlines()[0]

    if mark is not None:
        print(
            f"{path}:{mark.line + 1}:{mark.column + 1}: YAML syntax error: {problem}",
            file=sys.stderr,
        )
    else:
        print(f"{path}: YAML syntax error: {problem}", file=sys.stderr)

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

# Detect only direct service keys under a top-level services section.
# This is heuristic; comments that match this shape may still be ordinary comments.
services_header = re.compile(r"^(?P<comment># ?)?services\\s*:\\s*(?:#.*)?$")
service_key = re.compile(r"^  # ([A-Za-z0-9_.-]+)\\s*:\\s*(?:#.*)?$")
commented_service_key = re.compile(r"^#   ([A-Za-z0-9_.-]+)\\s*:\\s*(?:#.*)?$")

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
            # A commented top-level key ends the services section.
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
