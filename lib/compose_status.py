#!/usr/bin/env python3

import json
import sys


def parse_port_mapping(port):
    if isinstance(port, dict):
        target = port.get("target")
        published = port.get("published")
        host_ip = port.get("host_ip") or "0.0.0.0"
        protocol = port.get("protocol", "tcp")
    else:
        value = str(port)
        if "/" in value:
            value, protocol = value.rsplit("/", 1)
        else:
            protocol = "tcp"

        parts = value.split(":")
        if len(parts) >= 3:
            host_ip = ":".join(parts[:-2]) or "0.0.0.0"
            published, target = parts[-2:]
        elif len(parts) == 2:
            host_ip = "0.0.0.0"
            published, target = parts
        else:
            host_ip = "0.0.0.0"
            published = target = parts[0]

    return target, published, host_ip, protocol


def host_address(host_ip):
    if host_ip in (None, "", "0.0.0.0", "::"):
        return "localhost"

    if ":" in str(host_ip) and not str(host_ip).startswith("["):
        return f"[{host_ip}]"

    return str(host_ip)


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
    host_access = []

    for service in sorted(services):
        definition = services[service] or {}
        ports = (definition.get("ports") or []) + (definition.get("expose") or [])

        for port in ports:
            target, published, host_ip, protocol = parse_port_mapping(port)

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

            # Only published ports are reachable from the host.
            # 'expose' entries and ports without a published host port
            # belong to the internal container network only.
            if published:
                address = host_address(host_ip)
                host_endpoint = f"{address}:{published}"
                if protocol != "tcp":
                    host_endpoint += f"/{protocol}"

                host_access.append((name, host_endpoint))

    if connections:
        print()
        print("CONNECTIONS (poddev-infra network)")
        print("-" * 76)
        for name, endpoint in connections:
            print(f"{name:<22} {endpoint}")

    if host_access:
        print()
        print("HOST ACCESS")
        print("-" * 76)
        for name, endpoint in host_access:
            print(f"{name:<22} {endpoint}")

    print("=" * 76)
    print()


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        print(f"Error parsing service status: {error}", file=sys.stderr)
        sys.exit(1)
