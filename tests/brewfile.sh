#!/usr/bin/env bash
# The Brewfile lists what the brief requires, and the run script finds brew
# without relying on PATH.
set -euo pipefail
# shellcheck source=lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$root"

step 'Brewfile'
status=0
listed="$(HOMEBREW_NO_AUTO_UPDATE=1 brew bundle list --all --file="$root/Brewfile" 2>&1)" || status=$?
check 'brew bundle list succeeds' 0 "$status"

has() { grep -qxF -- "$1" <<<"$listed" && echo yes || echo no; }
for name in \
  zsh zsh-autosuggestions zsh-syntax-highlighting fzf-tab chezmoi git bash gh \
  neovim starship lazygit fzf ripgrep fd bat eza zoxide git-delta difftastic jq yq just htop \
  uv rustup node go cmake ninja llvm luajit \
  shellcheck shfmt gitleaks actionlint \
  tealdeer navi yazi poppler ffmpeg chafa tree-sitter-cli procs gping hyperfine dust \
  btop fastfetch glow gum cbonsai lavat cava pipes-sh \
  claude-code font-fira-code-nerd-font font-jetbrains-mono font-jetbrains-mono-nerd-font; do
  check "lists $name" yes "$(has "$name")"
done
for name in tldr node@24 rust tmux kitty podman atuin direnv; do
  check "does not list $name" no "$(has "$name")"
done

step 'Brew run script'
script="$(chezmoi --source "$root" execute-template --override-data '{"chezmoi":{"os":"darwin","arch":"arm64"}}' <home/run_onchange_before_10-brew.sh.tmpl)"
status=0
shellcheck --shell=sh - <<<"$script" || status=$?
check 'rendered script passes ShellCheck' 0 "$status"
hash="$(shasum -a 256 Brewfile | cut -d' ' -f1)"
case "$script" in
  *"Brewfile sha256: $hash"*) found=yes ;;
  *) found=no ;;
esac
check 'script carries the Brewfile hash' yes "$found"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
printf '#!/bin/sh\necho "$*" >"%s/args"\n' "$tmp" >"$tmp/brew"
chmod +x "$tmp/brew"
printf '%s\n' "$script" >"$tmp/run.sh"
PATH=/usr/bin:/bin DOTFILES_BREW="$tmp/brew" /bin/sh "$tmp/run.sh" >/dev/null
args="$(cat "$tmp/args" 2>/dev/null || true)"
case "$args" in
  'bundle --no-upgrade --file='*) found=yes ;;
  *) found=no ;;
esac
check 'stub brew is called with bundle --no-upgrade --file=' yes "$found"

finish
