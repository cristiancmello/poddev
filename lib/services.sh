#!/usr/bin/env bash

poddev_services_load() {
    local project_dir="$1"
    local rendered

    rendered="$(poddev_compose_render "$project_dir")" || return 1

    printf '%s\n' "$rendered" | poddev_yaml_extract_services
}

poddev_services_list() {
    local project_dir="${1:-$PWD}"
    local rows
    local name host_ip published target protocol
    local endpoint
    local -a service_order=()
    local -A endpoints=()
    local -A seen=()

    [[ -d "$project_dir" ]] || {
        echo "Diretório inexistente: $project_dir" >&2
        return 1
    }

    rows="$(poddev_services_load "$project_dir")" || return 1

    while IFS=$'\t' read -r name host_ip published target protocol; do
        [[ -n "$name" ]] || continue

        if [[ -z "${seen[$name]+x}" ]]; then
            service_order+=("$name")
            seen["$name"]=1
            endpoints["$name"]=""
        fi

        [[ -n "$published" ]] || continue

        endpoint="${host_ip}:${published}"

        if [[ -n "${endpoints[$name]}" ]]; then
            endpoints["$name"]+=", "
        fi

        endpoints["$name"]+="$endpoint"
    done <<< "$rows"

    echo
    echo "poddev — Services"
    echo "========================================"
    printf "%-20s %s\n" "SERVICE" "ENDPOINTS"

    for name in "${service_order[@]}"; do
        printf "%-20s %s\n" "$name" "${endpoints[$name]:--}"
    done

    echo
}

poddev_services_check() {
    local project_dir="${1:-$PWD}"
    local rows
    local name host_ip published target protocol
    local address failed=0
    local -a service_order=()
    local -A seen=()
    local -A service_failed=()
    local -A service_endpoints=()

    [[ -d "$project_dir" ]] || {
        echo "Diretório inexistente: $project_dir" >&2
        return 1
    }

    rows="$(poddev_services_load "$project_dir")" || return 1

    while IFS=$'\t' read -r name host_ip published target protocol; do
        [[ -n "$name" ]] || continue

        if [[ -z "${seen[$name]+x}" ]]; then
            service_order+=("$name")
            seen["$name"]=1
            service_failed["$name"]=0
            service_endpoints["$name"]=""
        fi

        [[ -n "$published" ]] || continue
        [[ "$protocol" == "tcp" ]] || continue

        case "$host_ip" in
            ""|"0.0.0.0")
                host_ip="127.0.0.1"
                ;;
            "::")
                host_ip="::1"
                ;;
        esac

        address="${host_ip}:${published}"

        if [[ -n "${service_endpoints[$name]}" ]]; then
            service_endpoints["$name"]+=", "
        fi

        service_endpoints["$name"]+="$address"

        if ! timeout 3 bash -c \
            'exec 3<>"/dev/tcp/$1/$2"' _ "$host_ip" "$published" \
            2>/dev/null; then
            service_failed["$name"]=1
            failed=1
        fi
    done <<< "$rows"

    echo
    echo "poddev — Services Check"
    echo "========================================"

    for name in "${service_order[@]}"; do
        if [[ -z "${service_endpoints[$name]}" ]]; then
            printf "  [SKIP]    %-20s Sem portas TCP publicadas\n" "$name"
        elif [[ "${service_failed[$name]}" == "0" ]]; then
            printf "  [OK]      %-20s %s\n" "$name" "${service_endpoints[$name]}"
        else
            printf "  [FALHOU]  %-20s %s\n" "$name" "${service_endpoints[$name]}"
        fi
    done

    echo "========================================"

    if [[ "$failed" -eq 0 ]]; then
        echo "Todos os endpoints TCP publicados estão acessíveis."
    else
        echo "Um ou mais endpoints TCP não estão acessíveis."
    fi

    echo
    return "$failed"
}