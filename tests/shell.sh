#!/usr/bin/env bash
# The zsh setup, rendered into a throwaway home: syntax, vocabulary, PATH
# order, key bindings, aliases and XDG_CONFIG_HOME.
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
home="$work/home"
mkdir -p "$home/.config/zsh"

render() { chezmoi --source "$root" execute-template <"$root/home/$1" >"$2"; }
render dot_zshrc.tmpl "$home/.zshrc"
render dot_zshenv "$home/.zshenv"
render dot_zprofile "$home/.zprofile"
render dot_config/zsh/path.zsh "$home/.config/zsh/path.zsh"
render dot_config/starship.toml.tmpl "$work/starship.toml"
render .chezmoitemplates/managed/starship.toml "$work/starship-managed.toml"

# zsh as the real user's shell would never see: a clean environment.
zsh_in_home() {
  env -i HOME="$home" ZDOTDIR="$home" TERM=xterm-256color \
    PATH=/usr/bin:/bin:/usr/sbin:/sbin zsh "$@" 2>/dev/null </dev/null
}

step 'zsh syntax'
for file in .zshrc .zshenv .zprofile .config/zsh/path.zsh; do
  status=0
  zsh -n "$home/$file" || status=$?
  check "zsh -n $file" 0 "$status"
done

step 'vocabulary'
hits="$(grep -n -i -E '\b(atuin|direnv|fnm|nvm|pyenv|mise|tmux|kitty|dnf)\b|\bapt(-get)?\b|KITTY_|wl-copy|xclip|/proc/' \
  "$home/.zshrc" "$home/.zshenv" "$home/.zprofile" "$home/.config/zsh/path.zsh" \
  "$work/starship.toml" "$work/starship-managed.toml" || true)"
check 'no tool this Mac does not use' '' "$hits"

step 'PATH order'
for mode in -ic -lic; do
  # shellcheck disable=SC2016 # zsh expands it
  entries="$(zsh_in_home "$mode" 'print -l $path')"
  position() { printf '%s\n' "$entries" | grep -n -x -F -- "$1" | head -1 | cut -d: -f1; }
  last="$(printf '%s\n' "$entries" | grep -c .)"
  local_bin="$(position "$home/.local/bin")"
  cargo="$(position "$home/.cargo/bin")"
  rustup="$(position /opt/homebrew/opt/rustup/bin)"
  brew="$(position /opt/homebrew/bin)"
  usr_bin="$(position /usr/bin)"
  llvm="$(position /opt/homebrew/opt/llvm/bin)"
  ordered=no
  if [[ -n $local_bin && -n $cargo && -n $rustup && -n $brew && -n $usr_bin && -n $llvm ]] &&
    ((local_bin < cargo && cargo < rustup && rustup < brew && brew < usr_bin && usr_bin < llvm)); then ordered=yes; fi
  check "zsh $mode: tools in order, llvm after /usr/bin" yes "$ordered"
  check "zsh $mode: llvm is last" "$last" "$llvm"
  check "zsh $mode: no duplicate entry" '' "$(printf '%s\n' "$entries" | sort | uniq -d)"
done

step 'machine-local PATH entries'
# shellcheck disable=SC2016 # written for zsh
printf 'path=(/opt/mybin $path)\n' >"$home/.zshenv.local"
for mode in -ic -lic; do
  # shellcheck disable=SC2016 # zsh expands it
  entries="$(zsh_in_home "$mode" 'print -l $path')"
  check "zsh $mode: .zshenv.local entry is first" /opt/mybin "$(printf '%s\n' "$entries" | head -1)"
  check "zsh $mode: llvm still last" /opt/homebrew/opt/llvm/bin "$(printf '%s\n' "$entries" | tail -1)"
  check "zsh $mode: managed front kept" "$home/.local/bin" "$(printf '%s\n' "$entries" | sed -n 2p)"
done
rm -f "$home/.zshenv.local"

step 'bindings and aliases'
check 'Ctrl-R is fzf history' 'fzf-history-widget' "$(zsh_in_home -ic 'bindkey "^R"' | awk '{print $2}')"
aliases="$(zsh_in_home -ic 'alias brewup brewi brews brewrm brewinfo' | cut -d= -f1 | sort | tr '\n' ' ')"
check 'brew aliases exist' 'brewi brewinfo brewrm brews brewup ' "$aliases"
check 'brewup updates then upgrades' "brewup='brew update && brew upgrade'" "$(zsh_in_home -ic 'alias brewup')"
# shellcheck disable=SC2016 # zsh expands it
plugins="$(zsh_in_home -ic 'print ${+functions[compdef]}${+functions[_zsh_autosuggest_start]}${+functions[_zsh_highlight]}')"
check 'compinit and the Homebrew plugins load' 111 "$plugins"
# shellcheck disable=SC2016 # zsh expands it
check 'XDG_CONFIG_HOME in zsh -c' "$home/.config" "$(zsh_in_home -c 'print -r -- $XDG_CONFIG_HOME')"
# Claude Code's git gate sees only commands that start with `git`: its shells
# (CLAUDECODE=1) get no shortcut that commits or pushes.
# shellcheck disable=SC2016 # zsh expands it
shortcuts='print ${+aliases[gc]}${+aliases[gcm]}${+aliases[gca]}${+aliases[gp]}${+functions[gwip]}'
check "the user's shell has the Git shortcuts that commit or push" 11111 "$(zsh_in_home -ic "$shortcuts")"
check 'Claude Code shells do not' 00000 \
  "$(env -i HOME="$home" ZDOTDIR="$home" TERM=xterm-256color CLAUDECODE=1 PATH=/usr/bin:/bin:/usr/sbin:/sbin \
    zsh -ic "$shortcuts" 2>/dev/null </dev/null)"

finish
