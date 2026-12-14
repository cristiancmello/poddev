# poddev

**Um outro Podman Development Environments.**  
**Another take on Podman Development Environments.**

> Projeto de uso pessoal. Use por sua conta e risco. A proposta é manter algo pequeno e simples. O projeto foi desenvolvido com auxílio de IA e pode conter erros.  
> Personal-use project. Use at your own risk. The goal is to keep it small and simple. This project was developed with AI assistance and may contain errors.

Pequena CLI para criar e gerenciar ambientes de desenvolvimento isolados usando Podman no WSL2 Ubuntu.  
A small CLI for creating and managing isolated development environments with Podman on Ubuntu under WSL2.

O objetivo é simplificar o gerenciamento da infraestrutura compartilhada e dos ambientes de desenvolvimento, mantendo os projetos isolados e evitando dependências desnecessárias.  
Its goal is to simplify shared infrastructure and development environment management while keeping projects isolated and avoiding unnecessary dependencies.

## Sumário | Table of contents

1. [Premissas | Assumptions](#1-premissas--assumptions)
2. [Arquitetura | Architecture](#2-arquitetura--architecture)
3. [Instalação | Installation](#3-instalação--installation)
4. [Comandos | Commands](#4-comandos--commands)
5. [Organização | Layout](#5-organização--layout)
6. [Fluxo diário | Daily workflow](#6-fluxo-diário--daily-workflow)
7. [Conectividade | Connectivity](#7-conectividade--connectivity)
8. [Desenvolvimento | Development](#8-desenvolvimento--development)
9. [Roadmap](#9-roadmap)
10. [Licença | License](#10-licença--license)

---

## 1. Premissas | Assumptions

O ambiente foi projetado considerando:  
The environment was designed with the following setup in mind:

- Windows 11 com WSL2. / Windows 11 with WSL2.
- Ubuntu no WSL2. / Ubuntu on WSL2.
- Podman rootless. / Rootless Podman.
- Podman Compose (`podman-compose`). / Podman Compose (`podman-compose`).
- VS Code com extensão WSL. / VS Code with the WSL extension.
- VS Code Dev Containers.

O Podman é executado dentro do WSL2. Os comandos de gerenciamento são executados no terminal do Ubuntu.  
Podman runs inside WSL2. Management commands are run from the Ubuntu terminal.

## 2. Arquitetura | Architecture

O `poddev` usa uma CLI Bash modular e scripts Python auxiliares para interpretar arquivos Compose e formatar informações.  
`poddev` uses a modular Bash CLI and helper Python scripts to parse Compose files and format information.

Estrutura do repositório:  
Repository structure:

```text
poddev/
├── bin/
│   └── poddev
├── lib/
│   ├── environment.sh
│   ├── compose.sh
│   ├── yaml.sh
│   ├── services.sh
│   ├── infra.sh
│   ├── projects.sh
│   ├── compose_services.py
│   └── compose_status.py
├── templates/
│   ├── java/
│   │   └── devcontainer.json
│   ├── aws-dva-c03/
│   │   ├── devcontainer.json
│   │   └── Dockerfile
│   └── infra/
│       └── compose.yml
├── infra/
│   └── compose.yml
├── tests/
└── README.md
```

### Princípios | Principles

- Bash como interface principal. / Bash as the primary interface.
- Python para processamento de YAML e JSON. / Python for YAML and JSON processing.
- Compose como fonte única da verdade para serviços e portas. / Compose as the single source of truth for services and ports.
- Infraestrutura compartilhada e ambientes de desenvolvimento isolados. / Shared infrastructure and isolated development environments.
- Podman rootless, sem execução como root. / Rootless Podman, without running as root.
- Nenhum socket do Podman é disponibilizado dentro dos Dev Containers. / The Podman socket is not exposed inside Dev Containers.
- Templates reutilizáveis para padronizar ambientes. / Reusable templates to standardize environments.

## 3. Instalação | Installation

Adicione o diretório `bin` da instalação ao `PATH`. Por exemplo, se o repositório estiver em `~/workspace/poddev`, inclua no arquivo `~/.bashrc`:  
Add the installation's `bin` directory to your `PATH`. For example, if the repository is located at `~/workspace/poddev`, add this to `~/.bashrc`:

```bash
export PATH="$HOME/workspace/poddev/bin:$PATH"
```

Use o caminho correspondente à localização escolhida para clonar o repositório. Não é necessário utilizar `~/dev`.  
Use the path matching the location where you cloned the repository. You do not need to use `~/dev`.

Recarregue o shell e verifique a instalação:  
Reload your shell and verify the installation:

```bash
source ~/.bashrc
poddev version
poddev help
poddev doctor
```

## 4. Comandos | Commands

### Geral | General

| Comando | Descrição / Description |
|---|---|
| `poddev help` | Exibe a ajuda / Shows help |
| `poddev version` | Exibe a versão / Shows the version |
| `poddev doctor` | Verifica os pré-requisitos / Checks prerequisites |

### Infraestrutura | Infrastructure

Os comandos `infra` sempre operam sobre o diretório `infra/` dentro da instalação do `poddev`.  
The `infra` commands always operate on the `infra/` directory inside the `poddev` installation.

Antes de executar `ls`, `up`, `down`, `status` ou `logs`, o `poddev` valida a sintaxe YAML e a estrutura básica do Compose. O documento deve ser um mapeamento e `services` deve ser um mapeamento válido; ele pode estar vazio para permitir preparar apenas a rede compartilhada. O comando `validate` executa essa mesma validação sem alterar a infraestrutura.

Before running `ls`, `up`, `down`, `status`, or `logs`, `poddev` validates the YAML syntax and the basic Compose structure. The document must be a mapping, and `services` must be a valid mapping; it may be empty when you only want to prepare the shared network. The `validate` command performs the same checks without changing the infrastructure.

| Comando | Descrição / Description |
|---|---|
| `poddev infra create` | Cria a estrutura inicial / Creates the initial structure |
| `poddev infra up` | Garante a rede compartilhada e inicia os serviços configurados / Ensures the shared network and starts configured services |
| `poddev infra down` | Para os serviços / Stops the services |
| `poddev infra ls` | Lista os serviços definidos no Compose / Lists services defined in Compose |
| `poddev infra status` | Exibe o estado dos serviços / Shows service status |
| `poddev infra validate` | Valida a sintaxe YAML e inspeciona os serviços ativos / Validates YAML syntax and inspects active services |
| `poddev infra <service> sh` | Abre um shell interativo no serviço / Opens an interactive shell in the service |
| `poddev infra <service> logs` | Exibe os últimos 100 logs do serviço / Shows the last 100 service log lines |
| `poddev infra <service> logs --live` | Acompanha os logs em tempo real / Follows service logs in real time |

Para abrir um shell no serviço PostgreSQL, por exemplo, use `poddev infra postgres sh`. O container precisa estar em execução.

For example, to open a shell in the PostgreSQL service, run `poddev infra postgres sh`. The container must be running.

Para criar a estrutura inicial:  
To create the initial structure:

```bash
poddev infra create
```

O comando cria `infra/compose.yml` a partir de `templates/infra/compose.yml`. Ele não inicia containers. Diretórios existentes não são sobrescritos.  
The command creates `infra/compose.yml` from `templates/infra/compose.yml`. It does not start containers. Existing directories are not overwritten.

O template disponibiliza PostgreSQL, Redis e RabbitMQ na rede compartilhada `poddev-infra`, utilizada pelo template Java. Os dados são persistidos em volumes nomeados. A rede é externa ao Compose e gerenciada pelo `poddev`: `poddev infra up` a cria caso ainda não exista, mesmo quando não há serviços ativos no arquivo. Nesse cenário, o comando prepara somente a rede e não inicia containers. Quando há serviços configurados, o comando cria a rede (se necessário) e inicia os serviços.  
The template provides PostgreSQL, Redis, and RabbitMQ on the shared `poddev-infra` network used by the Java template. Data is persisted in named volumes. The network is external to Compose and managed by `poddev`: `poddev infra up` creates it if it does not exist, even when there are no active services in the file. In that case, the command prepares only the network and does not start containers. When services are configured, the command creates the network if needed and starts the services.

#### Preparação declarativa de volumes

A preparação de permissões é opcional e declarada por volume no Compose, sem acoplamento a nomes ou imagens de serviços:

#### Preparação declarativa de volumes | Declarative volume preparation

A preparação de permissões é opcional e declarada por volume no Compose, sem acoplamento a nomes ou imagens de serviços.  
Permission setup is optional and declared per volume in Compose, without coupling it to service names or images:

```yaml
volumes:
  app_data:
    labels:
      poddev.volume.uid: "100"
      poddev.volume.gid: "101"
      poddev.volume.mode: "0700"
```

O PodDev aplica essas propriedades somente aos volumes que declaram as labels. A propriedade UID/GID é obrigatória quando a preparação é habilitada; o modo é opcional. Se houver alteração, os serviços da infraestrutura são reiniciados para que possam utilizar as permissões corrigidas. Volumes sem essas labels permanecem intocados. A rotina não remove dados e usa o namespace de usuário do Podman rootless. Informe UID/GID e modo somente quando souber quais permissões a aplicação exige.

PodDev applies these properties only to volumes that declare the labels. UID/GID are required when permission setup is enabled; the mode is optional. If any changes are made, infrastructure services are restarted so they can use the corrected permissions. Volumes without these labels are left untouched. This routine does not delete data and uses the rootless Podman user namespace. Set UID/GID and mode only when you know which permissions the application requires.

#### pgAdmin

O template também inclui o pgAdmin para administrar o PostgreSQL pelo navegador. O pgAdmin funciona sem exigir um arquivo `infra/.env`. Por padrão, use:

#### pgAdmin

O template também inclui o pgAdmin para administrar o PostgreSQL pelo navegador. O pgAdmin funciona sem exigir um arquivo `infra/.env`. Por padrão, use:  
The template also includes pgAdmin for managing PostgreSQL through a web browser. pgAdmin works without requiring an `infra/.env` file. By default, use:

- E-mail: `admin@example.com`
- Senha: `poddev`

Inicie os serviços com `poddev infra up` e acesse [http://localhost:5050](http://localhost:5050). A interface é publicada somente em `127.0.0.1`. Para personalizar as credenciais, você pode definir opcionalmente `PGADMIN_DEFAULT_EMAIL` e `PGADMIN_DEFAULT_PASSWORD` no ambiente antes de iniciar o PodDev ou em um arquivo `infra/.env` local (não versionado). Se usar um arquivo, proteja-o com `chmod 600 infra/.env`.

Start the services with `poddev infra up` and open [http://localhost:5050](http://localhost:5050). The interface is published only on `127.0.0.1`. To customize the credentials, you can optionally set `PGADMIN_DEFAULT_EMAIL` and `PGADMIN_DEFAULT_PASSWORD` in the environment before starting PodDev, or in a local (untracked) `infra/.env` file. If you use a file, protect it with `chmod 600 infra/.env`.

Entre com o e-mail e a senha configurados. No primeiro acesso, registre um servidor PostgreSQL com:

Entre com o e-mail e a senha configurados. No primeiro acesso, registre um servidor PostgreSQL com:  
Sign in with the configured email and password. On the first visit, register a PostgreSQL server with:

| Campo | Valor |
|---|---|
| Name | `poddev-postgres` |
| Host name/address | `postgres` |
| Port | `5432` |
| Maintenance database | valor de `POSTGRES_DB` (padrão: `postgres`) |
| Username | valor de `POSTGRES_USER` (padrão: `postgres`) |
| Password | valor de `POSTGRES_PASSWORD` (padrão: `postgres`) |

O host é `postgres` porque o pgAdmin e o banco se comunicam pela rede interna `poddev-infra`; não use `localhost` nesse cadastro. A interface do pgAdmin é publicada somente em `127.0.0.1:5050`, ficando acessível localmente. O estado e as configurações do pgAdmin são persistidos no volume nomeado `pgadmin_data`.

The host is `postgres` because pgAdmin and the database communicate over the internal `poddev-infra` network; do not use `localhost` in this server registration. The pgAdmin interface is published only on `127.0.0.1:5050` and is therefore accessible locally. pgAdmin state and settings are persisted in the named volume `pgadmin_data`.

#### Exemplo de healthcheck | Healthcheck example

Você pode adicionar outros serviços ao Compose e definir um `healthcheck` para que o `poddev infra status` consiga exibir se estão saudáveis. Por exemplo, um Nginx:  
You can add other services to Compose and define a `healthcheck` so that `poddev infra status` can report whether they are healthy. For example, Nginx:

```yaml
services:
  nginx:
    image: docker.io/library/nginx:alpine
    ports:
      - "127.0.0.1:8080:80"
    healthcheck:
      test: ["CMD-SHELL", "wget -q -O /dev/null http://127.0.0.1/ || exit 1"]
      interval: 10s
      timeout: 5s
      retries: 3
      start_period: 5s
    networks:
      - poddev-infra
```

O teste faz uma requisição HTTP local ao próprio Nginx. Se ela falhar após as tentativas configuradas, o container será marcado como `UNHEALTHY`. O serviço também precisa estar conectado à rede `poddev-infra` para ser acessível pelos Dev Containers.  
The check makes a local HTTP request to Nginx itself. If it fails after the configured retries, the container is marked as `UNHEALTHY`. The service must also be connected to the `poddev-infra` network to be reachable from Dev Containers.

### Serviços | Services

Os comandos `services` consultam o Compose do diretório atual por padrão. Use `--project` para informar outro diretório.  
The `services` commands inspect the Compose file in the current directory by default. Use `--project` to specify another directory.

| Comando | Descrição / Description |
|---|---|
| `poddev services list` | Lista serviços e endpoints publicados / Lists services and published endpoints |
| `poddev services check` | Verifica a conectividade TCP / Checks TCP connectivity |

Exemplo:  
Example:

```bash
poddev services list --project ~/workspace/poddev/infra
poddev services check --project ~/workspace/poddev/infra
```

### Projetos | Projects

Crie um projeto a partir de um template:  
Create a project from a template:

```bash
poddev project create meu-projeto --template java
```

O diretório do projeto é criado dentro do diretório atual. Os templates geram `.devcontainer/devcontainer.json`.  
The project directory is created inside the current directory. Templates generate `.devcontainer/devcontainer.json`.

O template `java` instala Java 25, Maven e Gradle no Dev Container. Ambos ficam disponíveis no terminal (`mvn` e `gradle`). Para projetos que incluem Maven Wrapper (`./mvnw`) ou Gradle Wrapper (`./gradlew`), prefira os wrappers para respeitar a versão definida pelo próprio projeto.  
The `java` template installs Java 25, Maven, and Gradle in the Dev Container. Both are available in the terminal (`mvn` and `gradle`). For projects that include Maven Wrapper (`./mvnw`) or Gradle Wrapper (`./gradlew`), prefer the wrappers to honor the version defined by the project.

Verifique as ferramentas após abrir o Dev Container:  
Verify the tools after opening the Dev Container:

```bash
java -version
mvn --version
gradle --version
```


Para criar um ambiente de estudos para a certificação AWS Certified Developer – Associate (DVA-C03):  
To create a study environment for the AWS Certified Developer – Associate (DVA-C03) certification:

```bash
poddev project create aws-study --template aws-dva-c03
```

O template inclui Python 3.13, AWS CLI, boto3, Node.js LTS e extensões do AWS Toolkit para VS Code. Um Dockerfile derivado da imagem oficial restaura as permissões convencionais de `/tmp` (`1777`), necessárias para o helper do Dev Containers. Ele não instala Docker ou Podman no Dev Container, não compartilha o socket do Podman e não cria uma aplicação de exemplo. Configure as credenciais AWS de forma segura no ambiente conforme seu fluxo de trabalho; não grave chaves no template ou no repositório.  
The template includes Python 3.13, AWS CLI, boto3, Node.js LTS, and AWS Toolkit extensions for VS Code. A Dockerfile based on the official image restores the conventional `/tmp` permissions (`1777`) required by the Dev Containers helper. It does not install Docker or Podman in the Dev Container, expose the Podman socket, or create a sample application. Configure AWS credentials securely in the environment according to your workflow; do not store keys in the template or repository.

Templates disponíveis:  
Available templates:

| Template | Descrição / Description |
|---|---|
| `java` | Ambiente Java baseado em Dev Containers / Java environment based on Dev Containers |
| `aws-dva-c03` | Ambiente Python com AWS CLI, boto3 e Node.js para estudos da certificação AWS Certified Developer – Associate / Python environment with AWS CLI, boto3, and Node.js for AWS Certified Developer – Associate study |

## 5. Organização | Layout

Uma organização possível para os arquivos:  
One possible layout for the files:

```text
~/workspace/
├── poddev/
│   ├── bin/
│   ├── lib/
│   ├── templates/
│   └── infra/
│       └── compose.yml
└── projects/
    ├── meu-projeto/
    └── outro-projeto/
```

O caminho é ilustrativo; você pode clonar o repositório e manter os projetos onde preferir.  
The paths are examples; you can clone the repository and keep your projects wherever you prefer.

Cada projeto pode ter seu próprio Dev Container, ferramentas, dependências e configurações.  
Each project can have its own Dev Container, tools, dependencies, and configuration.

## 6. Fluxo diário | Daily workflow

Verifique os pré-requisitos e inicie a infraestrutura:  
Check prerequisites and start the infrastructure:

```bash
poddev doctor
poddev infra up
poddev infra status
```

Crie um projeto, entre no diretório e abra-o no VS Code:  
Create a project, enter its directory, and open it in VS Code:

```bash
mkdir -p ~/projects
cd ~/projects
poddev project create meu-projeto --template java
cd meu-projeto
code .
```

No VS Code, execute **Dev Containers: Reopen in Container**.  
In VS Code, run **Dev Containers: Reopen in Container**.

Ao terminar, pare a infraestrutura:  
When finished, stop the infrastructure:

```bash
poddev infra down
```

O comando utiliza `podman compose stop`, preservando containers, volumes, dados e redes.  
The command uses `podman compose stop`, preserving containers, volumes, data, and networks.

## 7. Conectividade | Connectivity

O template Java conecta o Dev Container à rede Podman compartilhada `poddev-infra`.  
The Java template connects the Dev Container to the shared Podman network `poddev-infra`.

Dentro de um Dev Container conectado a essa rede, use os nomes DNS dos serviços e suas portas internas.  
Inside a Dev Container connected to this network, use service DNS names and their internal ports.

| Serviço / Service | Host | Porta / Port |
|---|---:|---|
| PostgreSQL | `postgres` | 5432 |
| Redis | `redis` | 6379 |
| RabbitMQ | `rabbitmq` | 5672 |
| RabbitMQ Management | `rabbitmq` | 15672 |

Para que `poddev infra status` crie links para interfaces web publicadas em portas não convencionais, declare o esquema da aplicação em uma label do serviço. A chave usa a porta interna do container (target), não a porta publicada no host:

```yaml
services:
  meu-servico:
    ports:
      - "127.0.0.1:15672:15672"
    labels:
      poddev.host-access.15672: "http"
```

Use `https` quando a aplicação oferecer HTTPS. A detecção automática de portas web convencionais continua funcionando; labels explícitas têm precedência. Serviços e portas sem esquema conhecido continuam sendo exibidos como texto, sem gerar links incorretos.

To make `poddev infra status` create links for web interfaces published on nonstandard ports, declare the application scheme in a service label. The key uses the container's internal port (target), not the host-published port.

Use `https` when the application serves HTTPS. Automatic detection for conventional web ports remains available, and explicit labels take precedence. Services and ports without a known scheme remain plain text rather than receiving potentially incorrect links.

Exemplo de configuração:  
Configuration example:

```properties
DB_HOST=postgres
DB_PORT=5432

REDIS_HOST=redis
REDIS_PORT=6379

RABBITMQ_HOST=rabbitmq
RABBITMQ_PORT=5672
```

O Dev Container não precisa de acesso ao socket do Podman.  
The Dev Container does not need access to the Podman socket.

## 8. Desenvolvimento | Development

O projeto prioriza simplicidade, baixo consumo de recursos e ausência de dependências desnecessárias.  
The project prioritizes simplicity, low resource usage, and no unnecessary dependencies.

### Convenções | Conventions

- Cada módulo possui responsabilidades específicas. / Each module has specific responsibilities.
- A CLI principal centraliza o despacho dos comandos. / The main CLI dispatches commands.
- Funções usam o prefixo `poddev_`. / Functions use the `poddev_` prefix.
- Scripts Python auxiliares têm responsabilidades bem definidas. / Helper Python scripts have clearly defined responsibilities.
- Templates ficam organizados por tecnologia ou finalidade em `templates/`. / Templates are organized by technology or purpose under `templates/`.

### Validação | Validation

Verifique a sintaxe Bash:  
Check Bash syntax:

```bash
bash -n bin/poddev
bash -n lib/*.sh
```

Verifique os scripts Python e o JSON do template:  
Check Python scripts and the template JSON:

```bash
python3 -m py_compile lib/*.py
python3 -m json.tool templates/java/devcontainer.json
python3 -m json.tool templates/aws-dva-c03/devcontainer.json
```

Valide a sintaxe YAML da infraestrutura:  
Validate the infrastructure YAML syntax:

```bash
poddev infra validate
```

Além da sintaxe, a validação verifica se existe um mapeamento `services` válido e avisa quando não há serviços ativos. Também lista possíveis definições de serviços comentadas dentro da seção `services`. Essa identificação é heurística: comentários que se parecem com nomes de serviços podem aparecer na lista, sem serem necessariamente definições Compose válidas.

In addition to syntax, validation checks for a valid `services` mapping and warns when no active services are present. It also lists possible commented service definitions inside the `services` section. This detection is heuristic: comments that resemble service names may be listed even when they are not valid Compose definitions.

Valide também a configuração interpretada pelo Podman Compose:  
Also validate the configuration interpreted by Podman Compose:

```bash
podman compose -f infra/compose.yml config
```

Execute também os comandos relevantes após as alterações:  
Also run the relevant commands after making changes:

```bash
poddev doctor
poddev infra status
poddev services list --project infra
poddev services check --project infra
```

## 9. Roadmap

| Módulo | Responsabilidade / Responsibility | Estado / Status |
|---|---|---|
| `environment` | Validação do ambiente / Environment validation | Implementado / Implemented |
| `compose` | Integração com Podman Compose / Podman Compose integration | Implementado / Implemented |
| `services` | Descoberta e verificação de serviços / Service discovery and checks | Implementado / Implemented |
| `infra` | Gerenciamento da infraestrutura / Infrastructure management | Implementado / Implemented |
| `projects` | Criação de projetos por templates / Template-based project creation | Parcial / Partial |
| `network` | Gerenciamento de redes / Network management | Futuro / Planned |
| `maintenance` | Inspeção e manutenção de recursos / Resource inspection and maintenance | Futuro / Planned |

Próximas etapas incluem ampliar os templates, evoluir o gerenciamento de redes e definir a composição final da infraestrutura compartilhada.  
Next steps include expanding templates, improving network management, and defining the final shared infrastructure stack.

## 10. Licença | License

O repositório ainda não declara uma licença de software.  
This repository does not currently declare a software license.
