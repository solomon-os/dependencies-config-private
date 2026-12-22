#!/usr/bin/env bash
# Set up the tools and dependencies this repo's Neovim and tmux configs need,
# on Ubuntu/Debian. Safe to re-run: each step skips what is already there.
#
#   bash ~/.config/dependencies-config-private/setup.sh
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMUX_VERSION="3.8a" # first release with the `theme` option used in .tmux.conf
NVM_VERSION="v0.42.0"
NVIM_VERSION="v0.13.0" # apt only has 0.11
SUDO=""
[ "$(id -u)" -ne 0 ] && SUDO="sudo"

log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }

mkdir -p "$HOME/.local/bin"
export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$HOME/go/bin:$HOME/.foundry/bin:$PATH"

# --- System packages ---------------------------------------------------------
log "apt packages"
$SUDO apt-get update
$SUDO apt-get install -y \
  zsh git curl wget unzip tar gzip build-essential pkg-config \
  ripgrep fd-find fzf btop \
  golang-go python3 python3-pip python3-venv \
  clang clangd clang-format cppcheck cmake ninja-build gdb protobuf-compiler \
  libevent-dev libncurses-dev bison # for building tmux

# Ubuntu ships fd as `fdfind`; fzf-lua looks for `fd`.
[ -e "$HOME/.local/bin/fd" ] || ln -s "$(command -v fdfind)" "$HOME/.local/bin/fd"

# --- zsh + oh-my-zsh (before nvm, which edits ~/.zshrc) -----------------------
if [ ! -d "$HOME/.oh-my-zsh" ]; then
  log "oh-my-zsh"
  curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh |
    KEEP_ZSHRC=yes sh -s -- --unattended
fi
for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
  dir="$HOME/.oh-my-zsh/custom/plugins/$plugin"
  [ -d "$dir" ] || git clone "https://github.com/zsh-users/$plugin" "$dir"
done
sed -i 's/^plugins=(git)$/plugins=(git zsh-autosuggestions zsh-syntax-highlighting)/' "$HOME/.zshrc"

if [ "$(getent passwd "$(id -un)" | cut -d: -f7)" != "$(command -v zsh)" ]; then
  log "default shell -> zsh"
  $SUDO chsh -s "$(command -v zsh)" "$(id -un)"
fi

# --- Docker (Ubuntu packages) ------------------------------------------------
if ! docker compose version >/dev/null 2>&1; then
  log "docker"
  $SUDO apt-get install -y docker.io docker-compose-v2 docker-buildx
fi
# Run docker without sudo (the docker group is root-equivalent).
$SUDO usermod -aG docker "$(id -un)"

# --- Neovim (official release -> /opt, linked into /usr/local/bin) ----------
if ! nvim --version 2>/dev/null | grep -q "NVIM $NVIM_VERSION"; then
  log "neovim $NVIM_VERSION"
  curl -fsSL "https://github.com/neovim/neovim/releases/download/$NVIM_VERSION/nvim-linux-x86_64.tar.gz" |
    $SUDO tar -xz -C /opt
  $SUDO ln -sfn /opt/nvim-linux-x86_64/bin/nvim /usr/local/bin/nvim
fi

# --- tmux (built from source: apt only has 3.6) ------------------------------
if ! tmux -V 2>/dev/null | grep -q "tmux $TMUX_VERSION"; then
  log "tmux $TMUX_VERSION -> /usr/local/bin"
  tmp="$(mktemp -d)"
  curl -fsSL "https://github.com/tmux/tmux/releases/download/$TMUX_VERSION/tmux-$TMUX_VERSION.tar.gz" |
    tar -xz -C "$tmp"
  (cd "$tmp/tmux-$TMUX_VERSION" && ./configure && make -j"$(nproc)" && $SUDO make install)
  rm -rf "$tmp"
fi

if [ ! -d "$HOME/.tmux/plugins/tpm" ]; then
  log "tmux plugin manager"
  git clone https://github.com/tmux-plugins/tpm "$HOME/.tmux/plugins/tpm"
fi

# --- Node via nvm (LTS) ------------------------------------------------------
export NVM_DIR="$HOME/.nvm"
if [ ! -s "$NVM_DIR/nvm.sh" ]; then
  log "nvm $NVM_VERSION"
  curl -fsSL "https://raw.githubusercontent.com/nvm-sh/nvm/$NVM_VERSION/install.sh" |
    PROFILE="$HOME/.zshrc" bash # also adds the nvm lines to ~/.zshrc
fi
set +eu # nvm's scripts aren't strict-mode safe
. "$NVM_DIR/nvm.sh"
nvm install --lts
nvm alias default 'lts/*'
set -eu

# --- Rust (rustaceanvim, clippy, rust-analyzer, protoc-gen-prost) ------------
if ! have rustup; then
  log "rustup"
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path
fi
rustup component add clippy rustfmt rust-analyzer

# --- Foundry (forge fmt for Solidity) ----------------------------------------
if ! have forge; then
  log "foundry"
  curl -fsSL https://foundry.paradigm.xyz | bash
  "$HOME/.foundry/bin/foundryup"
fi

# --- Global npm tools (into nvm's Node, no sudo needed) -----------------------
log "npm tools"
npm install -g \
  tree-sitter-cli mcp-hub@latest prisma @openai/codex opencode-ai

# --- Claude Code -------------------------------------------------------------
if [ ! -x "$HOME/.local/bin/claude" ]; then
  log "claude code"
  curl -fsSL https://claude.ai/install.sh | bash
fi

# --- Link configs ------------------------------------------------------------
link() { # link <repo path> <target>; never overwrites a real file
  local src="$REPO/$1" dst="$2"
  mkdir -p "$(dirname "$dst")"
  if [ -e "$dst" ] && [ ! -L "$dst" ]; then
    echo "skip: $dst exists and is not a symlink"
  else
    ln -sfn "$src" "$dst"
  fi
}
log "symlinks"
link nvim "$HOME/.config/nvim"
link tmux/.tmux.conf "$HOME/.tmux.conf"
link clangd "$HOME/.config/clangd"
link btop "$HOME/.config/btop"
link git/ignore "$HOME/.config/git/ignore"

# --- tmux plugins (needs the linked .tmux.conf) -------------------------------
log "tmux plugins"
"$HOME/.tmux/plugins/tpm/bin/install_plugins" ||
  echo "failed: restart tmux, then press C-Space I to install them"

# --- PATH for zsh ------------------------------------------------------------
if ! grep -q '# >>> dependencies-config PATH' "$HOME/.zshrc" 2>/dev/null; then
  log "PATH in ~/.zshrc"
  cat >>"$HOME/.zshrc" <<'EOF'

# >>> dependencies-config PATH
export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$HOME/go/bin:$HOME/.foundry/bin:$PATH"
# <<< dependencies-config PATH
EOF
fi

# --- Neovim plugins ----------------------------------------------------------
log "neovim plugins (lazy.nvim)"
nvim --headless "+Lazy! sync" +qa

log "done. Remaining manual steps:"
cat <<'EOF'
  1. Log out and back in, so zsh, PATH and the docker group take effect.
  2. In nvim, run :MasonInstallAll for the LSPs, formatters and debuggers.
  3. If tmux was already running, restart it (tmux kill-server closes all
     sessions).
  4. On the machine you connect from: install FiraCode Nerd Font and set it
     as your terminal font.
EOF
