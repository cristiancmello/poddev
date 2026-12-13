
#!/usr/bin/env python3

import json
import sys


def main():
    data = json.load(sys.stdin)

    services = data.get("services", {})
    containers = data.get("containers", [])

    if not isinstance(services, dict):
        raise ValueError("A seção 'services' do Compose é inválida.")

    if not isinstance(containers, list):
        raise ValueError("A lista de containers é inválida.")

    running = {}

    for container in containers:
        labels = container.get("Labels") or {}
        service = labels.get("com.docker.compose.service")

        if service:
            running.setdefault(service, []).append(container)

    print()
    print("poddev — Infra Status")
    print("=" * 76)
    print(f"{'SERVICE':<20} {'STATE':<14} {'HEALTH':<16} PORTS")
    print("-" * 76)

    for service in sorted(services):
        containers_for_service = running.get(service, [])

        if not containers_for_service:
            print(f"{service:<20} {'STOPPED':<14} {'N/A':<16} -")
            continue

        for container in containers_for_service:
            state = container.get("State", "unknown").upper()
            status = container.get("Status", "").lower()

            if state != "RUNNING":
                health = "N/A"
            elif "unhealthy" in status:
                health = "UNHEALTHY"
            elif "healthy" in status:
                health = "HEALTHY"
            elif "health" in status:
                health = "STARTING"
            else:
                health = "N/A"

            ports = sorted({
                str(port["host_port"])
                for port in container.get("Ports", [])
                if port.get("host_port")
            })

            ports_text = ", ".join(ports) if ports else "-"

            print(
                f"{service:<20} {state:<14} "
                f"{health:<16} {ports_text}"
            )

    print("=" * 76)
    print()


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        print(f"Erro ao interpretar status: {error}", file=sys.stderr)
        sys.exit(1)
