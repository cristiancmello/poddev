# poddev

Um outro **Podman Development Environments**.

> Uso pessoal. Use por sua conta e risco. É para ser algo bem pequeno e simples. Fiz com auxílio do ChatGPT e por isso pode ter erros.

Pequena framework CLI para criação e gerenciamento de ambientes de desenvolvimento isolados utilizando Podman no WSL2 Ubuntu.

O objetivo é simplificar o gerenciamento da infraestrutura compartilhada e dos ambientes de desenvolvimento, mantendo os projetos isolados e evitando dependências desnecessárias.

## Sumário

1. [Premissas](#1-premissas)
2. [Arquitetura](#2-arquitetura)
3. [Instalação](#3-instalação)
4. [Comandos disponíveis](#4-comandos-disponíveis)
5. [Organização dos projetos](#5-organização-dos-projetos)
6. [Fluxo de trabalho diário](#6-fluxo-de-trabalho-diário)
7. [Conectividade entre o WSL2 e os Dev Containers](#7-conectividade-entre-o-wsl2-e-os-dev-containers)
8. [Encerrar o trabalho](#8-encerrar-o-trabalho)
9. [Segurança e persistência](#9-segurança-e-persistência)
10. [Desenvolvimento do poddev](#10-desenvolvimento-do-poddev)
11. [Roadmap](#11-roadmap)
12. [Licença](#12-licença)

---

## 1. Premissas

O ambiente de execução foi projetado considerando:

- Windows 11 com WSL2.
- Ubuntu no WSL2.
- Podman rootless.
- Podman Compose (`podman-compose`).
- VS Code com extensão WSL.
- VS Code Dev Containers.

O Podman é executado dentro do WSL2. Os comandos de gerenciamento da infraestrutura são executados no terminal do Ubuntu.

## 2. Arquitetura

O `poddev` utiliza uma CLI Bash modular, com scripts Python auxiliares para interpretar arquivos Compose e formatar informações.

Estrutura atual:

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
│   ├── shared_infra.sh
│   ├── compose_services.py
│   └── compose_status.py
├── templates/
│   ├── java/
│   │   └── devcontainer.json
│   └── shared-infra/
│       └── compose.yml
├── shared-infra/
│   └── compose.yml
├── tests/
└── README.md
```

### Princípios de arquitetura

- Bash como interface principal.
- Python como suporte para processamento de YAML e JSON.
- Compose como fonte única da verdade para descoberta de serviços e portas.
- Infraestrutura compartilhada entre projetos.
- Ambientes de desenvolvimento isolados.
- Podman rootless, sem necessidade de execução como root.
- Nenhum socket do Podman disponibilizado dentro dos Dev Containers.
- Templates reutilizáveis para padronizar a criação dos ambientes.
- Separação entre a infraestrutura compartilhada e os projetos de desenvolvimento.

## 3. Instalação

Adicione o diretório `bin` ao `PATH`.

No arquivo `~/.bashrc`, inclua o caminho do diretório `bin` da instalação do `poddev`. Por exemplo, se o repositório estiver em `~/workspace/poddev`:

```bash
export PATH="$HOME/workspace/poddev/bin:$PATH"
```

Use o caminho correspondente à localização escolhida para clonar o repositório. Não é necessário utilizar `~/dev`.

Recarregue o shell:

```bash
source ~/.bashrc
```

Verifique a instalação:

```bash
poddev version
poddev help
poddev doctor
```

## 4. Comandos disponíveis

### Geral

| Comando | Descrição |
|---|---|
| `poddev help` | Exibe a ajuda |
| `poddev version` | Exibe a versão |
| `poddev doctor` | Verifica os pré-requisitos |

### Serviços

| Comando | Descrição |
|---|---|
| `poddev services list` | Lista os serviços e endpoints publicados |
| `poddev services check` | Verifica a conectividade TCP dos endpoints |

### Infraestrutura

| Comando | Descrição |
|---|---|
| `poddev infra up` | Inicia a infraestrutura |
| `poddev infra down` | Para a infraestrutura |
| `poddev infra status` | Exibe o estado dos serviços |

### Shared Infrastructure

| Comando | Descrição |
|---|---|
| `poddev shared-infra create` | Cria a estrutura inicial da infraestrutura compartilhada |

O comando:

```bash
poddev shared-infra create
```

Cria o diretório fixo:

```text
~/dev/poddev/shared-infra/
└── compose.yml
```

O arquivo Compose é gerado a partir do template `templates/shared-infra/compose.yml`.

Atualmente, o template contém um serviço de exemplo:

```yaml
services:
  web:
    image: docker.io/library/nginx:alpine
    ports:
      - "127.0.0.1:8080:80"
```

O serviço Nginx é apenas um exemplo para validar a estrutura inicial.

**Importante:** o comando somente cria os arquivos. Ele não executa `podman compose up` nem inicia containers.

#### Validações

A criação da infraestrutura possui as seguintes proteções:

- O diretório de destino é fixo, dentro da instalação do `poddev`.
- O template precisa existir.
- Diretórios existentes não são sobrescritos.
- Se ocorrer uma falha durante a cópia do template, o diretório recém-criado é removido.

### Projetos

| Comando | Descrição |
|---|---|
| `poddev project create <nome> --template <template>` | Cria um projeto a partir de um template |

Exemplo:

```bash
poddev project create meu-projeto --template java
```

O comando cria a estrutura:

```text
meu-projeto/
└── .devcontainer/
    └── devcontainer.json
```

O diretório de destino é criado dentro do diretório atual.

#### Templates disponíveis

| Template | Descrição |
|---|---|
| `java` | Ambiente Java baseado em Dev Containers |

O template Java utiliza:

- Imagem `mcr.microsoft.com/devcontainers/java:25-bookworm`.
- Usuário `vscode`.
- Extensão Java Extension Pack para VS Code.
- Configuração otimizada para o Java Language Server.
- Rede compartilhada `dev-infra`.

#### Validações

A criação de projetos possui algumas proteções:

- Nomes devem começar com letra ou número e conter apenas letras, números, pontos, hífens ou underscores.
- O template informado deve existir.
- Diretórios existentes não são sobrescritos.
- Se ocorrer uma falha durante a cópia do template, o diretório recém-criado é removido.

### Diretório da infraestrutura

Os comandos `poddev infra up|down|status` sempre operam sobre o Compose localizado em:

```text
~/dev/poddev/shared-infra/
```

Não é necessário informar `--project` para gerenciar a infraestrutura compartilhada. Se o diretório ainda não existir, crie-o primeiro:

```bash
poddev shared-infra create
```

A opção `--project <diretório>` permanece disponível apenas nos comandos `services`, para consultar serviços de um Compose específico.

## 5. Organização dos projetos

A organização recomendada separa a ferramenta, a infraestrutura compartilhada e os projetos de desenvolvimento.

```text
~/dev/
└── poddev/
    ├── bin/
    ├── lib/
    ├── templates/
    └── shared-infra/
        └── compose.yml

~/dev-infra/
├── compose.yml
└── .env

~/projects/
├── hellojava/
├── project-api/
└── project-web/
```

### poddev

Contém a CLI, seus módulos e os templates utilizados na criação dos ambientes.

Também contém o diretório `shared-infra`, destinado à infraestrutura compartilhada.

### shared-infra

É a nova localização planejada para centralizar a infraestrutura utilizada pelos projetos de desenvolvimento.

Sua criação é feita por:

```bash
poddev shared-infra create
```

Atualmente, contém apenas um Compose de exemplo com Nginx. A composição definitiva dos serviços e a migração da infraestrutura existente ainda serão implementadas.

### dev-infra (legado atual)

Contém a infraestrutura compartilhada atualmente em utilização, como:

- PostgreSQL
- Redis
- RabbitMQ

Os serviços são definidos no Compose e podem ser utilizados por diferentes projetos.

O diretório `dev-infra` continua sendo utilizado pelos comandos operacionais documentados neste README até que a migração para `shared-infra` seja implementada e validada.

### projects

Contém os projetos de desenvolvimento. Cada projeto pode possuir seu próprio Dev Container, ferramentas, dependências e configurações.

Os projetos podem ser criados utilizando os templates disponíveis:

```bash
cd ~/projects

poddev project create meu-projeto --template java
```

Após a criação, o projeto contém a configuração `.devcontainer/devcontainer.json`, utilizada pelo VS Code Dev Containers.

A criação não gera automaticamente arquivos de código-fonte, configurações Git ou outros arquivos específicos da aplicação.

## 6. Fluxo de trabalho diário

O fluxo operacional atual é iniciar a infraestrutura existente no WSL2 e depois abrir o projeto no VS Code.

### 6.1. Iniciar o WSL2

Abra o terminal Ubuntu e acesse o diretório da infraestrutura:

```bash
cd ~/dev-infra
```

### 6.2. Verificar os pré-requisitos

```bash
poddev doctor
```

### 6.3. Iniciar a infraestrutura

```bash
poddev infra up
```

Esse comando inicia os serviços definidos no Compose.

### 6.4. Verificar o estado dos serviços

```bash
poddev infra status
```

Exemplo de saída:

```text
poddev — Infra Status
============================================================================
SERVICE              STATE          HEALTH           PORTS
----------------------------------------------------------------------------
postgres             RUNNING        HEALTHY          5432
rabbitmq             RUNNING        HEALTHY          15672, 5672
redis                RUNNING        HEALTHY          6379
============================================================================
```

### 6.5. Verificar a conectividade

```bash
poddev services check --project ~/dev/poddev/shared-infra
```

Esse comando verifica se os endpoints TCP publicados estão acessíveis pelo WSL2.

Para listar os serviços e suas portas:

```bash
poddev services list --project ~/dev/poddev/shared-infra
```

### 6.6. Criar um projeto

Para iniciar um novo projeto a partir de um template:

```bash
cd ~/projects

poddev project create meu-projeto --template java
```

### 6.7. Abrir o projeto no VS Code

Entre no diretório do projeto:

```bash
cd ~/projects/meu-projeto
```

Abra o VS Code:

```bash
code .
```

Utilize a opção **Dev Containers: Reopen in Container**.

O VS Code iniciará o ambiente de desenvolvimento isolado conforme a configuração `.devcontainer/devcontainer.json` do projeto.

## 7. Conectividade entre o WSL2 e os Dev Containers

A infraestrutura atual utiliza uma rede Podman compartilhada chamada `dev-infra`.

Os projetos conectados a essa rede conseguem acessar os serviços pelo DNS interno do Podman.

Existem duas formas de conexão, dependendo de onde a aplicação está sendo executada.

### Aplicação executada dentro do Dev Container

Utilize os nomes DNS dos serviços e suas portas internas:

| Serviço | Host | Porta |
|---|---|---:|
| PostgreSQL | `postgres` | 5432 |
| Redis | `redis` | 6379 |
| RabbitMQ | `rabbitmq` | 5672 |
| RabbitMQ Management | `rabbitmq` | 15672 |

Exemplo de configuração:

```properties
DB_HOST=postgres
DB_PORT=5432

REDIS_HOST=redis
REDIS_PORT=6379

RABBITMQ_HOST=rabbitmq
RABBITMQ_PORT=5672
```

O Dev Container deve estar conectado à rede `dev-infra`.

Exemplo de configuração:

```json
{
  "runArgs": ["--network=dev-infra"]
}
```

O template Java do `poddev` já inclui essa configuração.

O Dev Container não precisa ter acesso ao socket do Podman.

### Aplicação executada diretamente no WSL2

Quando a aplicação é executada no Ubuntu, utilize o endereço de loopback e as portas publicadas:

| Serviço | Host | Porta |
|---|---|---:|
| PostgreSQL | `127.0.0.1` | 5432 |
| Redis | `127.0.0.1` | 6379 |
| RabbitMQ | `127.0.0.1` | 5672 |
| RabbitMQ Management | `127.0.0.1` | 15672 |

## 8. Encerrar o trabalho

Ao finalizar o desenvolvimento, a infraestrutura atual pode ser parada:

```bash
poddev infra down
```

O comando utiliza `podman compose stop`, preservando:

- Containers.
- Volumes persistentes.
- Dados dos bancos.
- Rede compartilhada.

Para verificar:

```bash
poddev infra status --project ~/dev-infra
```

Containers existentes e parados aparecem com estado `EXITED`.

Na próxima sessão, basta executar novamente:

```bash
poddev infra up --project ~/dev-infra
```

Os dados persistentes serão reutilizados.

**Importante:** `infra down` não remove containers, volumes ou redes. Essa decisão evita a remoção acidental da rede compartilhada utilizada pelos Dev Containers.

## 9. Segurança e persistência

- A infraestrutura utiliza Podman rootless.
- Credenciais devem permanecer no arquivo `.env`.
- O `.env` não deve ser versionado.
- Recomenda-se utilizar permissões restritas:

```bash
chmod 600 ~/dev-infra/.env
```

- Volumes nomeados são utilizados para persistência dos dados.
- Não disponibilizar o socket do Podman dentro dos Dev Containers.
- Evitar comandos de remoção indiscriminada de containers, volumes e redes.

## 10. Desenvolvimento do poddev

O projeto utiliza Bash modular, priorizando simplicidade, baixo consumo de recursos e ausência de dependências desnecessárias.

### Convenções

- Cada módulo possui responsabilidades específicas.
- A CLI principal centraliza o despacho dos comandos.
- Funções devem utilizar o prefixo `poddev_`.
- Arquivos auxiliares Python devem possuir responsabilidade bem definida.
- A configuração Compose deve ser a fonte única da verdade.
- Novos módulos devem preservar a compatibilidade com a arquitetura existente.
- Templates devem permanecer organizados por tecnologia ou finalidade em `templates/`.

### Validação de alterações

Para verificar a sintaxe dos scripts Bash:

```bash
bash -n ~/dev/poddev/bin/poddev
bash -n ~/dev/poddev/lib/*.sh
```

Para verificar os scripts Python:

```bash
python3 -m py_compile ~/dev/poddev/lib/*.py
```

Para validar um template JSON:

```bash
python3 -m json.tool ~/dev/poddev/templates/java/devcontainer.json
```

Para validar o Compose da infraestrutura compartilhada:

```bash
podman compose -f ~/dev/poddev/shared-infra/compose.yml config
```

Depois das alterações, execute os comandos relevantes:

```bash
poddev doctor
poddev services list --project ~/dev/poddev/shared-infra
poddev services check --project ~/dev-infra
poddev infra status --project ~/dev-infra
```

Para validar a criação de projetos:

```bash
cd ~/projects

poddev project create teste-java --template java
```

Para validar a criação da infraestrutura compartilhada:

```bash
poddev shared-infra create
```

## 11. Roadmap

| Módulo | Responsabilidade | Estado |
|---|---|---|
| `environment` | Validação do ambiente de execução | Implementado |
| `compose` | Integração com Podman Compose | Implementado |
| `services` | Descoberta e verificação de serviços | Implementado |
| `infra` | Gerenciamento da infraestrutura atual | Implementado |
| `projects` | Criação de projetos a partir de templates | Parcialmente implementado |
| `shared-infra` | Criação da estrutura da infraestrutura compartilhada | Parcialmente implementado |
| `network` | Gerenciamento de redes | Futuro |
| `maintenance` | Inspeção e manutenção de recursos | Futuro |

O módulo `projects` possui atualmente a funcionalidade `project create`, com suporte ao template Java.

O módulo `shared-infra` possui atualmente a funcionalidade `shared-infra create`, que gera um Compose inicial com um serviço Nginx de exemplo.

Próximas etapas previstas para `shared-infra`:

- Definir os serviços que farão parte da infraestrutura compartilhada.
- Integrar o gerenciamento da nova localização aos comandos de infraestrutura.
- Planejar e executar a migração da infraestrutura atual.
- Atualizar os templates dos Dev Containers para utilizar a nova rede.

O desenvolvimento dos módulos futuros deverá respeitar a arquitetura atual e evitar duplicação de responsabilidades.

## 12. Licença

Nenhuma.