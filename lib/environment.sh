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
        printf "  [FAILED]  %s" "$description"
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
        _check_result "WSL2" false "This environment does not appear to be WSL2"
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

    _check_result "Ubuntu" false "Ubuntu distribution not detected"
}

check_podman() {
    if ! command -v podman >/dev/null 2>&1; then
        _check_result "Podman" false "Command not found"
        return
    fi

    local version

    if version="$(podman version --format '{{.Server.Version}}' 2>/dev/null)"; then
        _check_result "Podman" true "Versão $version"
    else
        _check_result "Podman" false "Unable to access the engine"
    fi
}

check_rootless() {
    local rootless

    if ! rootless="$(podman info --format '{{.Host.Security.Rootless}}' 2>/dev/null)"; then
        _check_result "Podman rootless" false "Unable to inspect the configuration"
        return
    fi

    if [[ "$rootless" == "true" ]]; then
        _check_result "Podman rootless" true
    else
        _check_result "Podman rootless" false "Podman is running in privileged mode"
    fi
}

check_compose() {
    if podman compose config --help >/dev/null 2>&1; then
        _check_result "Podman Compose" true "Provider available"
    else
        _check_result "Podman Compose" false "Compose provider unavailable"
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
    printf "Checks: %d passed, %d failed.\n" \
        "$PODDEV_CHECKS_PASSED" \
        "$PODDEV_CHECKS_FAILED"

    echo

    if [[ "$PODDEV_CHECKS_FAILED" -gt 0 ]]; then
        echo "The environment does not meet all prerequisites."
        return 1
    fi

    echo "Environment is ready to use poddev!"
    return 0
}
