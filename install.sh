#!/usr/bin/env bash
# Installs the packages these configs use (Arch), then symlinks the configs
# from this repo into place.
#
# Usage:
#   ./install.sh            install missing packages and create the links
#   ./install.sh --dry-run  show what would happen, change nothing

set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Packages the configs use
PACKAGES=(
  ghostty
  neovim            # default editor
  starship          # prompt
  fzf fd            # Ctrl+R, Ctrl+T, Alt+C
  bash-completion
  zoxide eza bat
  man-db
  git
  nvm
)

# What to link: "path in repo|where it goes"
LINKS=(
  "ghostty/config|$HOME/.config/ghostty/config"
  "ghostty/themes|$HOME/.config/ghostty/themes"
  "bash/bashrc|$HOME/.bashrc"
  "bash/inputrc|$HOME/.inputrc"
  "starship/starship.toml|$HOME/.config/starship.toml"
)

DRY_RUN=0
[[ "${1:-}" == "--dry-run" ]] && DRY_RUN=1

run() {
  if (( DRY_RUN )); then echo "    [dry-run] $*"; else "$@"; fi
}

link() {
  local src="$DOTFILES/$1"
  local dest="$2"

  if [[ ! -e "$src" ]]; then
    echo "  skip    $1 (not in repo)"
    return
  fi

  # Already pointing at the repo, nothing to do
  if [[ -L "$dest" && "$(readlink -f "$dest")" == "$(readlink -f "$src")" ]]; then
    echo "  ok      $dest"
    return
  fi

  run mkdir -p "$(dirname "$dest")"

  # Something else is there (file, folder or old link): back it up
  if [[ -e "$dest" || -L "$dest" ]]; then
    local backup="$dest.bak.$(date +%Y%m%d-%H%M%S)"
    echo "  backup  $dest -> $backup"
    run mv "$dest" "$backup"
  fi

  run ln -s "$src" "$dest"
  echo "  linked  $dest -> $1"
}

install_packages() {
  if ! command -v pacman >/dev/null; then
    echo "  skip    no pacman here, install these yourself: ${PACKAGES[*]}"
    return
  fi

  # pacman -T prints the packages that aren't installed
  local missing
  mapfile -t missing < <(pacman -T "${PACKAGES[@]}" || true)

  if (( ${#missing[@]} == 0 )); then
    echo "  ok      all packages installed"
    return
  fi

  echo "  install ${missing[*]}"
  # Carry on with the links even if this fails
  run sudo pacman -S --needed "${missing[@]}" ||
    { echo "  FAILED  packages not installed, linking anyway" >&2; PKG_FAILED=1; }
}

PKG_FAILED=0

echo "Packages"
install_packages

echo "Links"
for entry in "${LINKS[@]}"; do
  link "${entry%%|*}" "${entry#*|}"
done

exit "$PKG_FAILED"
