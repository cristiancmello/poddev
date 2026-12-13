#!/usr/bin/env bash

poddev_compose_find_file() {
    local project_dir="$1"
    local candidate

    for candidate in \
        compose.yaml \
        compose.yml \
        docker-compose.yaml \
        docker-compose.yml
    do
        if [[ -f "$project_dir/$candidate" ]]; then
            printf '%s\n' "$project_dir/$candidate"
            return 0
        fi
    done

    echo "Nenhum arquivo Compose encontrado em: $project_dir" >&2
    return 1
}

poddev_compose_render() {
    local project_dir="$1"
    local compose_file

    if ! compose_file="$(poddev_compose_find_file "$project_dir")"; then
        return 1
    fi

    (
        cd "$project_dir"
        podman compose -f "$compose_file" config
    )
}
