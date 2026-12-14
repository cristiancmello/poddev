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

# Apply opt-in ownership and mode metadata to Compose named volumes.
# Metadata is declared on top-level volumes, independently of service names.
poddev_infra_prepare_volumes() {
    local project_dir="$1"
    local compose_file="$2"
    local rendered volume_specs volume_name uid gid mode services mountpoint changed service
    local -a changed_services=()

    rendered="$(
        cd "$project_dir"
        podman compose -f "$compose_file" config
    )" || return 1

    volume_specs="$(printf '%s\n' "$rendered" | python3 -c '
import os
import sys
import yaml

config = yaml.safe_load(sys.stdin) or {}
project = config.get("name") or os.path.basename(os.path.realpath(sys.argv[1]))
volumes = config.get("volumes") or {}
services = config.get("services") or {}

for key, volume in volumes.items():
    volume = volume or {}
    labels = volume.get("labels") or {}
    uid = labels.get("poddev.volume.uid")
    gid = labels.get("poddev.volume.gid")
    mode = labels.get("poddev.volume.mode", "")
    if uid is None and gid is None and not mode:
        continue
    if uid is None or gid is None or not str(uid).isdigit() or not str(gid).isdigit():
        raise SystemExit(f"Volume {key}: poddev.volume.uid and poddev.volume.gid must both be numeric.")
    if mode and (len(str(mode)) not in (3, 4) or any(c not in "01234567" for c in str(mode))):
        raise SystemExit(f"Volume {key}: poddev.volume.mode must be an octal mode, e.g. 0700.")
    name = volume.get("name") or (key if volume.get("external") else f"{project}_{key}")
    consumers = []
    for service_name, service in services.items():
        for mount in service.get("volumes") or []:
            if isinstance(mount, dict) and mount.get("type", "volume") == "volume" and mount.get("source") == key:
                consumers.append(service_name)
                break
    print("\t".join((str(name), str(uid), str(gid), str(mode), ",".join(consumers))))
') "$project_dir" || return 1

    [[ -n "$volume_specs" ]] || return 0

    while IFS=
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
    ) || return 1

    poddev_infra_prepare_volumes "$project_dir" "$compose_file"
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
            printf '%s\n' "$services" >&2
        else
            echo "  (none)" >&2
        fi
        return 1
    fi

    echo "Opening shell in infrastructure service: $service"
    (
        cd "$project_dir"
        podman compose -f "$compose_file" exec "$service" sh
    )
}
\t' read -r volume_name uid gid mode services; do
        [[ -n "$volume_name" ]] || continue
        if ! podman volume exists "$volume_name"; then
            echo "Creating managed volume: $volume_name"
            podman volume create "$volume_name" >/dev/null || return 1
        fi

        mountpoint="$(podman volume inspect "$volume_name" --format '{{.Mountpoint}}')" || return 1
        [[ -n "$mountpoint" && -d "$mountpoint" ]] || {
            echo "Could not resolve volume mountpoint: $volume_name" >&2
            return 1
        }

        changed="$(podman unshare bash -c '
            set -Eeuo pipefail
            volume="$1"; uid="$2"; gid="$3"; mode="$4"
            changed=false
            if find "$volume" -xdev \( ! -uid "$uid" -o ! -gid "$gid" \) -print -quit | grep -q .; then
                chown -R "$uid:$gid" "$volume"
                changed=true
            fi
            if [[ -n "$mode" && "$(stat -c "%a" "$volume")" != "$((8#$mode))" ]]; then
                chmod "$mode" "$volume"
                changed=true
            fi
            [[ "$changed" == true ]] && printf "changed"
        ' bash "$mountpoint" "$uid" "$gid" "$mode")" || return 1

        if [[ "$changed" == "changed" ]]; then
            echo "Prepared volume $volume_name (UID:GID $uid:$gid${mode:+, mode $mode})."
            IFS=',' read -r -a consumers <<< "$services"
            for service in "${consumers[@]}"; do
                [[ -n "$service" ]] || continue
                if [[ ! " ${changed_services[*]} " =~ " $service " ]]; then
                    changed_services+=("$service")
                fi
            done
        fi
    done <<< "$volume_specs"

    if (("${#changed_services[@]}")); then
        echo "Restarting services affected by volume permission changes..."
        (
            cd "$project_dir"
            podman compose -f "$compose_file" restart "${changed_services[@]}"
        ) || return 1
    fi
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
            printf '%s\n' "$services" >&2
        else
            echo "  (none)" >&2
        fi
        return 1
    fi

    echo "Opening shell in infrastructure service: $service"
    (
        cd "$project_dir"
        podman compose -f "$compose_file" exec "$service" sh
    )
}
