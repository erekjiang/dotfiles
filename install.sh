#!/usr/bin/env bash
# Dotfiles installer for macOS (Intel and Apple silicon).
#
# Installs CLI tools from their official GitHub/nodejs.org releases into
# ~/.local (no sudo, no Homebrew), then symlinks configs from this repo.
#
#   ./install.sh          install missing tools + link configs
#   ./install.sh --link   only link configs
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN="$HOME/.local/bin"
LIB="$HOME/.local/lib"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export PATH="$BIN:$PATH"

case "$(uname -m)" in
  arm64)  RUST_ARCH=aarch64; GH_ARCH=arm64; NODE_ARCH=arm64 ;;
  x86_64) RUST_ARCH=x86_64;  GH_ARCH=amd64; NODE_ARCH=x64 ;;
  *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac

info() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m✓\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!\033[0m %s\n' "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }

# Latest release tag of a GitHub repo (parsed without jq/python).
# JSON is saved to a file first so an early-exiting grep can't SIGPIPE curl.
latest_tag() {
  curl -fsSL -o "$TMP/release.json" "https://api.github.com/repos/$1/releases/latest"
  grep -m1 -oE '"tag_name": *"[^"]+"' "$TMP/release.json" | sed -E 's/.*"([^"]+)"$/\1/'
}

# Download a URL into $TMP, keeping its file name; prints the local path
fetch() {
  local f="$TMP/${1##*/}"
  curl -fsSL -o "$f" "$1"
  echo "$f"
}

# Check a downloaded file against a SHA-256 list ("<hash>  <name>") on stdin
verify() {
  local name="${1##*/}"
  awk -v n="$name" '$2 == n || $2 == "*" n { print $1 "  " n }' \
    | (cd "$TMP" && shasum -a 256 -c - >/dev/null) \
    || { echo "Checksum mismatch for $name" >&2; exit 1; }
}

install_gh() {
  if have gh; then ok "gh already installed"; return; fi
  local tag ver name zip
  tag="$(latest_tag cli/cli)"; ver="${tag#v}"
  name="gh_${ver}_macOS_${GH_ARCH}"
  info "Installing gh $ver"
  zip="$(fetch "https://github.com/cli/cli/releases/download/$tag/$name.zip")"
  curl -fsSL "https://github.com/cli/cli/releases/download/$tag/gh_${ver}_checksums.txt" | verify "$zip"
  unzip -q "$zip" -d "$TMP"
  install -m 755 "$TMP/$name/bin/gh" "$BIN/gh"
  mkdir -p "$HOME/.local/share/man/man1"
  cp "$TMP/$name/share/man/man1/"* "$HOME/.local/share/man/man1/"
}

install_starship() {
  if have starship; then ok "starship already installed"; return; fi
  local tag url tgz
  tag="$(latest_tag starship/starship)"
  url="https://github.com/starship/starship/releases/download/$tag/starship-$RUST_ARCH-apple-darwin.tar.gz"
  info "Installing starship ${tag#v}"
  tgz="$(fetch "$url")"
  echo "$(curl -fsSL "$url.sha256" | awk '{print $1}')  ${tgz##*/}" | verify "$tgz"
  tar -xzf "$tgz" -C "$TMP"
  install -m 755 "$TMP/starship" "$BIN/starship"
}

install_codex() {
  if have codex; then ok "codex already installed"; return; fi
  local tag triple tgz
  tag="$(latest_tag openai/codex)"
  triple="$RUST_ARCH-apple-darwin"
  info "Installing codex ${tag#rust-v}"
  tgz="$(fetch "https://github.com/openai/codex/releases/download/$tag/codex-$triple.tar.gz")"
  tar -xzf "$tgz" -C "$TMP"
  install -m 755 "$TMP/codex-$triple" "$BIN/codex"
}

install_node() {
  if have node; then ok "node already installed"; return; fi
  local ver name tgz
  # First entry with an LTS codename is the newest LTS release
  curl -fsSL -o "$TMP/node-index.json" https://nodejs.org/dist/index.json
  ver="$(awk '!/"lts":false/ && match($0, /"version":"v[^"]+"/) {
    print substr($0, RSTART + 11, RLENGTH - 12); exit }' "$TMP/node-index.json")"
  name="node-$ver-darwin-$NODE_ARCH"
  info "Installing Node.js $ver (LTS)"
  tgz="$(fetch "https://nodejs.org/dist/$ver/$name.tar.gz")"
  curl -fsSL "https://nodejs.org/dist/$ver/SHASUMS256.txt" | verify "$tgz"
  mkdir -p "$LIB"
  rm -rf "${LIB:?}/$name"
  tar -xzf "$tgz" -C "$LIB"
  ln -sfn "$LIB/$name" "$LIB/node"
  for b in node npm npx corepack; do ln -sf "$LIB/node/bin/$b" "$BIN/$b"; done
  # Global npm packages go to ~/.local (bins land in ~/.local/bin, no sudo)
  "$BIN/npm" config set prefix "$HOME/.local"
}

install_font() {
  if ls "$HOME/Library/Fonts"/JetBrainsMono-Regular.* >/dev/null 2>&1; then
    ok "JetBrains Mono already installed"; return
  fi
  local tag zip
  tag="$(latest_tag JetBrains/JetBrainsMono)"
  info "Installing JetBrains Mono ${tag#v}"
  zip="$(fetch "https://github.com/JetBrains/JetBrainsMono/releases/download/$tag/JetBrainsMono-${tag#v}.zip")"
  unzip -q "$zip" -d "$TMP/jbmono"
  mkdir -p "$HOME/Library/Fonts"
  cp "$TMP/jbmono/fonts/ttf/"JetBrainsMono-*.ttf "$HOME/Library/Fonts/"
}

check_ghostty() {
  if [ -d /Applications/Ghostty.app ]; then
    ok "Ghostty already installed"
  elif have brew; then
    info "Installing Ghostty"; brew install --cask ghostty
  else
    warn "Ghostty not installed: download it from https://ghostty.org/download"
  fi
}

# Symlink a repo file into place, backing up any real file already there
link() {
  local src="$DOTFILES_DIR/$1" dest="$2"
  mkdir -p "$(dirname "$dest")"
  if [ -e "$dest" ] && [ ! -L "$dest" ]; then
    mv "$dest" "$dest.bak.$(date +%Y%m%d%H%M%S)"
    warn "Backed up existing ${dest/#$HOME/~}"
  fi
  ln -sfn "$src" "$dest"
  ok "Linked ${dest/#$HOME/~}"
}

link_configs() {
  info "Linking configs"
  link ghostty/config "$HOME/.config/ghostty/config"
  link "ghostty/themes/GitHub Light High Contrast" "$HOME/.config/ghostty/themes/GitHub Light High Contrast"
  link starship/starship.toml "$HOME/.config/starship.toml"
  link zsh/.zshrc "$HOME/.zshrc"
}

mkdir -p "$BIN"
if [ "${1:-}" != "--link" ]; then
  install_gh
  install_starship
  install_codex
  install_node
  install_font
  check_ghostty
fi
link_configs

cat <<'EOF'

Done. Remaining manual steps:
  - Open a new terminal tab (or run: exec zsh)
  - In Ghostty press cmd+shift+, to reload the config
  - System Settings > Privacy & Security > Accessibility: enable Ghostty
    (needed for the cmd+` quick terminal)
  - gh auth login   /   codex   (to sign in)
EOF
