FROM mcr.microsoft.com/devcontainers/typescript-node:5-26-bookworm

USER root

# Ferramentas de linha de comando para conforto no terminal
# (bat/fd têm nomes diferentes nos pacotes do Debian; criamos os symlinks abaixo)
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        bat \
        ca-certificates \
        curl \
        fd-find \
        fzf \
        git-lfs \
        jq \
        ripgrep \
        tree \
        unzip \
        wget \
        zip \
        zsh \
        zsh-autosuggestions \
        zsh-syntax-highlighting \
    && rm -rf /var/lib/apt/lists/* \
    && ln -sf /usr/bin/batcat /usr/local/bin/bat \
    && ln -sf /usr/bin/fdfind /usr/local/bin/fd

# Ferramentas JavaScript globais (disponíveis para o usuário node e para qualquer outro)
RUN npm install --global pnpm@latest astro vitepress

# Configuração do zsh e diretórios persistentes (volumes)
# ~/.zshrc aponta para o zshrc versionado no workspace, então edições nele
# valem em novas sessões sem precisar rebuildar a imagem
RUN rm -f /home/node/.zshrc \
    && ln -s /workspace/.devcontainer/zshrc /home/node/.zshrc \
    && mkdir -p /home/node/commandhistory /home/node/.local/share/pnpm/store \
    && chown -h node:node /home/node/.zshrc \
    && chown -R node:node /home/node/commandhistory /home/node/.local/share/pnpm

USER node
