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

try:
    with open(path, encoding="utf-8") as stream:
        yaml.safe_load(stream)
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
PY
}
