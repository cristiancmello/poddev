#!/usr/bin/env bash

poddev_infra_preflight() {
    local project_dir="$1"
    local compose_file

    compose_file="$(poddev_compose_find_file "$project_dir")" || return 1

    echo "Validating Compose file..."
    poddev_yaml_validate "$compose_file" || {
        echo "Infrastructure command aborted: invalid Compose file." >&2
        return 1
    }
}

poddev_infra_ls() {
    local project_dir="$1"
    local compose_file
    local services

    poddev_infra_preflight "$project_dir" || return 1
    compose_file="$(poddev_compose_find_file "$project_dir")" || return 1

    services="$(
        cd "$project_dir"
        podman compose -f "$compose_file" config --services
    )" || return 1

    if [[ -z "$services" ]]; then
        echo "No services found."
        return 0
    fi

    echo "Infrastructure services:"
    while IFS= read -r service; do
        [[ -n "$service" ]] && printf '  - %s\n' "$service"
    done <<< "$services"
}

poddev_infra_validate() {
    local project_dir="$1"
    local compose_file

    compose_file="$(poddev_compose_find_file "$project_dir")" || return 1

    echo "Validating Compose file: $compose_file"
    poddev_yaml_validate "$compose_file"
}

poddev_infra_up() {
    local project_dir="$1"
    local compose_file
    local service_count
    local network_name="poddev-infra"

    poddev_infra_preflight "$project_dir" || return 1
    compose_file="$(poddev_compose_find_file "$project_dir")" || return 1

    # The shared network belongs to poddev, not to the Compose service
    # lifecycle. Dev Containers need it even when no infra services are enabled.
    if podman network exists "$network_name"; then
        echo "Shared network already exists: $network_name"
    else
        echo "Creating shared network: $network_name"
        podman network create "$network_name" || return 1
    fi

    service_count="$(
        python3 - "$compose_file" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as stream:
    config = yaml.safe_load(stream) or {}

services = config.get("services") or {}
print(len(services))
PY
    )" || return 1

    if [[ "$service_count" == "0" ]]; then
        echo "No active services configured. Shared network is ready."
        return 0
    fi

    echo "Starting infrastructure services..."
    (
        cd "$project_dir"
        podman compose -f "$compose_file" up -d
    )
}

poddev_infra_down() {
    local project_dir="$1"
    local compose_file
    local containers

    poddev_infra_preflight "$project_dir" || return 1
    compose_file="$(poddev_compose_find_file "$project_dir")" || return 1

    containers="$(
        cd "$project_dir"
        podman compose -f "$compose_file" ps -q
    )" || return 1

    if [[ -z "$containers" ]]; then
        echo "Infrastructure is already stopped."
        return 0
    fi

    echo "Stopping infrastructure..."

    (
        cd "$project_dir"
        podman compose -f "$compose_file" stop
    )
}

poddev_infra_logs() {
    local project_dir="$1"
    local service="$2"
    local live="$3"
    local compose_file
    local services

    poddev_infra_preflight "$project_dir" || return 1
    compose_file="$(poddev_compose_find_file "$project_dir")" || return 1

    services="$(
        cd "$project_dir"
        podman compose -f "$compose_file" config --services
    )" || return 1

    if ! grep -Fxq -- "$service" <<< "$services"; then
        echo "Unknown service: $service" >&2
        echo "Available services:" >&2
        printf '%s\n' "$services" >&2
        return 1
    fi

    (
        cd "$project_dir"
        if [[ "$live" == true ]]; then
            podman compose -f "$compose_file" logs --tail 100 --follow "$service"
        else
            podman compose -f "$compose_file" logs --tail 100 "$service"
        fi
    )
}

poddev_infra_status() {
    local project_dir="$1"
    local compose_file
    local service_count
    local services
    local containers
    local payload

    poddev_infra_preflight "$project_dir" || return 1
    compose_file="$(poddev_compose_find_file "$project_dir")" || return 1

    # An empty services section is valid for poddev: the shared network can
    # be used by Dev Containers without running infrastructure containers.
    # Avoid invoking podman-compose here because some versions crash when
    # the Compose model has services: null.
    service_count="$(
        python3 - "$compose_file" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as stream:
    config = yaml.safe_load(stream) or {}

services = config.get("services") or {}
print(len(services))
PY
    )" || return 1

    if [[ "$service_count" == "0" ]]; then
        echo "No active infrastructure services configured."
        echo "The shared poddev-infra network is managed independently."
        return 0
    fi

    services="$(
        cd "$project_dir"
        podman compose -f "$compose_file" config |
            python3 -c '
import json
import sys
import yaml

config = yaml.safe_load(sys.stdin) or {}
print(json.dumps(config.get("services", {})))
'
    )" || return 1

    containers="$(
        cd "$project_dir"
        podman compose -f "$compose_file" ps -f json
    )" || return 1

    payload="$(
        SERVICES_JSON="$services" CONTAINERS_JSON="$containers" python3 -c '
import json
import os

print(json.dumps({
    "services": json.loads(os.environ["SERVICES_JSON"]),
    "containers": json.loads(os.environ["CONTAINERS_JSON"])
}))
'
    )" || return 1

    printf '%s\n' "$payload" |
        python3 "$PODDEV_ROOT/lib/compose_status.py"
}

poddev_infra_create() {
    local target_dir="$PODDEV_ROOT/infra"
    local template_file="$PODDEV_ROOT/templates/infra/compose.yml"

    if [[ ! -f "$template_file" ]]; then
        echo "Infrastructure template does not exist: $template_file" >&2
        return 1
    fi

    if [[ -e "$target_dir" ]]; then
        echo "Directory already exists: $target_dir" >&2
        return 1
    fi

    mkdir -p "$target_dir" || return 1

    if ! cp "$template_file" "$target_dir/compose.yml"; then
        rm -rf "$target_dir"
        echo "Failed to create infrastructure." >&2
        return 1
    fi

    echo "Infrastructure created successfully!"
    echo "Directory: $target_dir"
    echo "Compose file: $target_dir/compose.yml"
}


poddev_infra_shell() {
    local project_dir="$1"
    local service="$2"
    local compose_file
    local services

    poddev_infra_preflight "$project_dir" || return 1
    compose_file="$(poddev_compose_find_file "$project_dir")" || return 1

    services="$(
        cd "$project_dir"
        podman compose -f "$compose_file" config --services
    )" || return 1

    if ! grep -Fxq -- "$service" <<< "$services"; then
        echo "Unknown service: $service" >&2
        echo "Available services:" >&2
        if [[ -n "$services" ]]; then
            printf '%s\\n' "$services" >&2
        else
            echo "  (none)" >&2
        fi
        return 1
    fi

    echo "Opening shell in infrastructure service: $service"
    (
        cd "$project_dir"
        podman compose -f "$compose_file" exec -it "$service" sh
    )
}
