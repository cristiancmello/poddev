#!/usr/bin/env python3

import csv
import sys

import yaml


def main():
    config = yaml.safe_load(sys.stdin) or {}
    services = config.get("services", {})

    if not isinstance(services, dict):
        raise ValueError("A seção 'services' do Compose é inválida.")

    writer = csv.writer(
        sys.stdout,
        delimiter="\t",
        lineterminator="\n",
    )

    for service_name, service in services.items():
        if not isinstance(service, dict):
            continue

        ports = service.get("ports") or []

        if not ports:
            writer.writerow([service_name, "", "", "", ""])
            continue

        for port in ports:
            if isinstance(port, dict):
                host_ip = port.get("host_ip") or "0.0.0.0"
                published = port.get("published", "")
                target = port.get("target", "")
                protocol = port.get("protocol", "tcp")
            else:
                # A configuração renderizada pelo Compose normalmente
                # utiliza o formato longo. Este trecho mantém suporte
                # básico ao formato curto.
                value = str(port)
                protocol = "tcp"

                if "/" in value:
                    value, protocol = value.rsplit("/", 1)

                parts = value.split(":")

                if len(parts) == 3:
                    host_ip, published, target = parts
                elif len(parts) == 2:
                    host_ip = "0.0.0.0"
                    published, target = parts
                else:
                    host_ip = "0.0.0.0"
                    published = ""
                    target = parts[0]

            writer.writerow([
                service_name,
                host_ip,
                published,
                target,
                protocol,
            ])


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        print(f"Erro ao interpretar Compose: {error}", file=sys.stderr)
        sys.exit(1)