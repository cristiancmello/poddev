#!/usr/bin/env bash

poddev_shared_infra_create() {
    local target_dir="$PODDEV_ROOT/shared-infra"
    local template_file="$PODDEV_ROOT/templates/shared-infra/compose.yml"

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
