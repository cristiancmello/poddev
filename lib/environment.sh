#!/usr/bin/env bash

# Environment module
# Responsável por validar os pré-requisitos do poddev.

PODDEV_CHECKS_PASSED=0
PODDEV_CHECKS_FAILED=0

_check_result() {
    local description="$1"
    local success="$2"
    local details="${3:-}"

    if [[ "$success" == "true" ]]; then
        printf "  [OK]      %s" "$description"
        PODDEV_CHECKS_PASSED=$((PODDEV_CHECKS_PASSED + 1))
    else
        printf "  [FALHOU]  %s" "$description"
        PODDEV_CHECKS_FAILED=$((PODDEV_CHECKS_FAILED + 1))
    fi

    if [[ -n "$details" ]]; then
        printf " — %s" "$details"
    fi

    printf "\n"
}

check_wsl2() {
    local kernel

    kernel="$(uname -r)"

    if [[ "$kernel" =~ [Mm]icrosoft.*[Ww][Ss][Ll]2 ]]; then
        _check_result "WSL2" true "$kernel"
    else
        _check_result "WSL2" false "Este ambiente não parece ser WSL2"
    fi
}

check_ubuntu() {
    if [[ -f /etc/os-release ]]; then
        # shellcheck disable=SC1091
        source /etc/os-release

        if [[ "${ID:-}" == "ubuntu" ]]; then
            _check_result "Ubuntu" true "${PRETTY_NAME:-Ubuntu}"
            return
        fi
    fi

    _check_result "Ubuntu" false "Distribuição Ubuntu não identificada"
}

check_podman() {
    if ! command -v podman >/dev/null 2>&1; then
        _check_result "Podman" false "Comando não encontrado"
        return
    fi

    local version

    if version="$(podman version --format '{{.Server.Version}}' 2>/dev/null)"; then
        _check_result "Podman" true "Versão $version"
    else
        _check_result "Podman" false "Não foi possível acessar o engine"
    fi
}

check_rootless() {
    local rootless

    if ! rootless="$(podman info --format '{{.Host.Security.Rootless}}' 2>/dev/null)"; then
        _check_result "Podman rootless" false "Não foi possível consultar a configuração"
        return
    fi

    if [[ "$rootless" == "true" ]]; then
        _check_result "Podman rootless" true
    else
        _check_result "Podman rootless" false "Podman está executando em modo privilegiado"
    fi
}

check_compose() {
    if podman compose config --help >/dev/null 2>&1; then
        _check_result "Podman Compose" true "Provider disponível"
    else
        _check_result "Podman Compose" false "Provider Compose indisponível"
    fi
}

poddev_environment_doctor() {
    PODDEV_CHECKS_PASSED=0
    PODDEV_CHECKS_FAILED=0

    echo
    echo "poddev — Environment Doctor"
    echo "========================================"

    check_wsl2
    check_ubuntu
    check_podman
    check_rootless
    check_compose

    echo "========================================"
    printf "Verificações: %d aprovadas, %d falharam.\n" \
        "$PODDEV_CHECKS_PASSED" \
        "$PODDEV_CHECKS_FAILED"

    echo

    if [[ "$PODDEV_CHECKS_FAILED" -gt 0 ]]; then
        echo "O ambiente não atende a todos os pré-requisitos."
        return 1
    fi

    echo "Ambiente pronto para utilizar o poddev!"
    return 0
}
