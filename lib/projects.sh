
#!/usr/bin/env bash

poddev_project_create() {
    local project_name="$1"
    local template_name="$2"

    local project_dir="$PWD/$project_name"
    local template_dir="$PODDEV_ROOT/templates/$template_name"
    local template_file="$template_dir/devcontainer.json"

    if [[ ! "$project_name" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]]; then
        echo "Nome de projeto inválido: $project_name" >&2
        return 1
    fi

    if [[ ! -f "$template_file" ]]; then
        echo "Template inexistente: $template_name" >&2
        return 1
    fi

    if [[ -e "$project_dir" ]]; then
        echo "O diretório já existe: $project_dir" >&2
        return 1
    fi

    mkdir -p "$project_dir/.devcontainer" || return 1

    if ! cp "$template_file" "$project_dir/.devcontainer/devcontainer.json"; then
        rm -rf "$project_dir"
        echo "Falha ao criar o projeto." >&2
        return 1
    fi

    echo "Projeto criado com sucesso!"
    echo "Diretório: $project_dir"
    echo "Template: $template_name"
}
