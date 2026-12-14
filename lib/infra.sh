#!/usr/bin/env bash

poddev_infra_up() {
    local project_dir="$1"
    local compose_file

    compose_file="$(poddev_compose_find_file "$project_dir")" || return 1

    echo "Iniciando infraestrutura..."
    (
        cd "$project_dir"
        podman compose -f "$compose_file" up -d
    )
}

poddev_infra_down() {
    local project_dir="$1"
    local compose_file
    local containers

    compose_file="$(poddev_compose_find_file "$project_dir")" || return 1

    containers="$(
        cd "$project_dir"
        podman compose -f "$compose_file" ps -q
    )" || return 1

    if [[ -z "$containers" ]]; then
        echo "Infraestrutura já está parada."
        return 0
    fi

    echo "Parando infraestrutura..."

    (
        cd "$project_dir"
        podman compose -f "$compose_file" stop
    )
}

poddev_infra_status() {
    local project_dir="$1"
    local compose_file
    local services
    local containers
    local payload

    compose_file="$(poddev_compose_find_file "$project_dir")" || return 1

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

#!/usr/bin/env bash

poddev_infra_create() {
    local target_dir="$PODDEV_ROOT/infra"
    local template_file="$PODDEV_ROOT/templates/infra/compose.yml"

    if [[ ! -f "$template_file" ]]; then
        echo "Template de infraestrutura inexistente: $template_file" >&2
        return 1
    fi

    if [[ -e "$target_dir" ]]; then
        echo "O diretório já existe: $target_dir" >&2
        return 1
    fi

    mkdir -p "$target_dir" || return 1

    if ! cp "$template_file" "$target_dir/compose.yml"; then
        rm -rf "$target_dir"
        echo "Falha ao criar a infraestrutura compartilhada." >&2
        return 1
    fi

    echo "Infraestrutura compartilhada criada com sucesso!"
    echo "Diretório: $target_dir"
    echo "Compose: $target_dir/compose.yml"
}
