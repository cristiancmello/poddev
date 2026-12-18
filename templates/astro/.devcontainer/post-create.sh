#!/usr/bin/env bash
set -euo pipefail

# Garante que os diretórios persistentes existam e sejam do usuário atual
mkdir -p "$HOME/.local/share/pnpm/store" "$HOME/commandhistory"
# Volumes nomeados criados pelo Podman rootless podem vir com dono root
sudo chown -R "$(id -u):$(id -g)" "$HOME/.local/share/pnpm/store" "$HOME/commandhistory"

git lfs install --skip-repo >/dev/null 2>&1 || true

if [ -f package.json ]; then
    pnpm install
else
    echo "Sem package.json na raiz ainda. Rode 'pnpm install' quando criar o projeto."
fi

echo "Ambiente pronto: Node $(node --version) | pnpm $(pnpm --version)"
