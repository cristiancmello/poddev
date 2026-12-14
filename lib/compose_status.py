
#!/usr/bin/env python3

import json
import sys


def main():
    data = json.load(sys.stdin)

    services = data.get("services", {})
    containers = data.get("containers", [])

    if not isinstance(services, dict):
        raise ValueError("The Compose 'services' section is invalid.")

    if not isinstance(containers, list):
        raise ValueError("The container list is invalid.")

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

    known_service_names = {
        "postgres": "PostgreSQL",
        "redis": "Redis",
        "rabbitmq": "RabbitMQ",
    }

    connections = []

    for service in sorted(services):
        definition = services[service] or {}
        ports = (definition.get("ports") or []) + (definition.get("expose") or [])

        for port in ports:
            if isinstance(port, dict):
                target = port.get("target")
                protocol = port.get("protocol", "tcp")
            else:
                value, separator, protocol = str(port).partition("/")
                if not separator:
                    protocol = "tcp"

                # In short syntax, the final segment is the container port:
                # "8080:80" and "127.0.0.1:8080:80" both resolve to "80".
                target = value.rsplit(":", 2)[-1]

            if not target:
                continue

            if service == "rabbitmq" and str(target) == "15672":
                name = "RabbitMQ Management"
            else:
                name = known_service_names.get(
                    service,
                    service.replace("_", " ").replace("-", " "),
                )

            name = name.lower()
            endpoint = f"{service}:{target}"
            if protocol != "tcp":
                endpoint += f"/{protocol}"

            connections.append((name, endpoint))

    if connections:
        print()
        print("CONNECTIONS (poddev-infra network)")
        print("-" * 76)
        for name, endpoint in connections:
            print(f"{name:<22} {endpoint}")

    if "rabbitmq" in services:
        print()
        print("HOST ACCESS")
        print("-" * 76)
        print(f"{'RabbitMQ Management':<22} http://localhost:15672")

    print("=" * 76)
    print()


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        print(f"Error parsing service status: {error}", file=sys.stderr)
        sys.exit(1)
