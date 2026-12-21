#!/usr/bin/env bash
# shellcheck disable=SC2016 # the single-quoted snippets expand in zsh
# Each local override point changes behaviour while chezmoi and the source
# checkout stay clean. The file and merge checks deploy into a throwaway
# directory. The tool checks need the installed tools, so they run on the
# deployed machine; `--files` skips them.
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

files_only=0
[[ ${1:-} == --files ]] && files_only=1

dest="$(mktemp -d)"
trap 'rm -rf "$dest"' EXIT
deploy "$dest" >/dev/null

# run_zsh CODE: a zsh started with the deployed ~ as HOME, which reads the
# deployed ~/.zshenv.
run_zsh() { HOME="$dest" zsh -c "$1" 2>/dev/null; }
# write FILE CONTENT: create a local override file under the deployment.
write() {
  mkdir -p "$(dirname "$1")"
  printf '%s\n' "$2" >"$1"
}

step 'zsh: ~/.zshenv.local reaches non-interactive shells'
write "$dest/.zshenv.local" 'export OVERRIDES_TEST=from-zshenv-local'
check 'zsh: ~/.zshenv.local is read' from-zshenv-local "$(run_zsh 'print -r -- $OVERRIDES_TEST')"
rm "$dest/.zshenv.local"

step 'zsh: ~/.zshrc.settings selects other configs'
write "$dest/.zshrc.settings" 'export STARSHIP_CONFIG=/tmp/local-starship.toml RIPGREP_CONFIG_PATH=/tmp/local-rg'
check 'zsh: ~/.zshrc.settings selects another Starship config' /tmp/local-starship.toml \
  "$(HOME="$dest" zsh -ic 'print -r -- $STARSHIP_CONFIG' 2>/dev/null | tail -1)"
check 'zsh: ~/.zshrc.settings selects another ripgrep config' /tmp/local-rg \
  "$(HOME="$dest" zsh -ic 'print -r -- $RIPGREP_CONFIG_PATH' 2>/dev/null | tail -1)"
rm "$dest/.zshrc.settings"

step 'Git: ~/.gitconfig.local'
write "$dest/.gitconfig.local" $'[pull]\n\trebase = false'
check 'Git: ~/.gitconfig.local wins over the dotfiles' false \
  "$(cd / && HOME="$dest" XDG_CONFIG_HOME="$dest/.config" git config pull.rebase)"
rm "$dest/.gitconfig.local"

step 'Merged on apply'
write "$dest/.config/starship.local.toml" $'[character]\nsuccess_symbol = "[>](bold green)"'
write "$dest/.config/ripgrep/config.local" '--max-columns=150'
write "$dest/.config/tealdeer/config.local.toml" $'[display]\ncompact = true'
write "$dest/.config/navi/config.local.yaml" $'finder:\n  overrides: --height 50%'
write "$dest/.config/yazi/yazi.local.toml" $'[mgr]\nscrolloff = 3'
deploy "$dest" >/dev/null
check 'Starship: starship.local.toml is merged on apply' '[>](bold green)' \
  "$(sed -n 's/^ *success_symbol = "\(.*\)"$/\1/p' "$dest/.config/starship.toml")"
check 'ripgrep: ripgrep/config.local is appended on apply' --max-columns=150 "$(tail -1 "$dest/.config/ripgrep/config")"
check 'tealdeer: config.local.toml is merged on apply' true "$(sed -n 's/^ *compact = //p' "$dest/.config/tealdeer/config.toml")"
check 'navi: config.local.yaml is merged on apply' '--height 50%' "$(sed -n 's/^ *overrides: //p' "$dest/.config/navi/config.yaml")"
check 'yazi: yazi.local.toml is merged on apply' 3 "$(sed -n 's/^ *scrolloff = //p' "$dest/.config/yazi/yazi.toml")"
rm "$dest/.config/starship.local.toml" "$dest/.config/ripgrep/config.local" "$dest/.config/tealdeer/config.local.toml" \
  "$dest/.config/navi/config.local.yaml" "$dest/.config/yazi/yazi.local.toml"
deploy "$dest" >/dev/null
check 'ripgrep: without the local file the config is the managed one' 'no' \
  "$([[ $(tail -1 "$dest/.config/ripgrep/config") == --max-columns=150 ]] && echo yes || echo no)"

step 'LazyGit: config.local.yml'
write "$dest/.config/lazygit/config.local.yml" 'gui: { showFileTree: false }'
check 'LazyGit: config.local.yml is read after the managed config' \
  "$dest/.config/lazygit/config.yml,$dest/.config/lazygit/config.local.yml" "$(run_zsh 'print -r -- $LG_CONFIG_FILE')"
rm "$dest/.config/lazygit/config.local.yml"

step 'htop: htoprc is the machine'"'"'s own file'
printf 'delay=20\n' >>"$dest/.config/htop/htoprc"
deploy "$dest" >/dev/null
check 'htop: chezmoi keeps a locally modified htoprc' 1 "$(grep -c '^delay=20$' "$dest/.config/htop/htoprc")"

((files_only)) && {
  finish
  exit 0
}

step 'The tools read ~/.config'
check 'lazygit reads ~/.config/lazygit' "$dest/.config/lazygit" "$(run_zsh 'lazygit --print-config-dir')"
check 'navi reads ~/.config/navi' "$dest/.config/navi/config.yaml" "$(run_zsh 'navi info config-path')"
check 'navi finds the dotfiles cheats' yes "$([[ $(run_zsh 'navi info cheats-path') == *"$dest/.local/share/navi/cheats"* ]] && echo yes || echo no)"
check 'tealdeer reads ~/.config/tealdeer' yes "$([[ $(run_zsh 'tldr --show-paths') == *"$dest/.config/tealdeer/config.toml"* ]] && echo yes || echo no)"
# `yazi --debug` no longer exists: `ya env` lists the config paths, and it
# needs a terminal, which script(1) provides.
check 'yazi reads ~/.config/yazi' yes "$([[ $(HOME="$dest" zsh -c 'script -q /dev/null ya env' 2>&1) == *"$dest/.config/yazi/yazi.toml"* ]] && echo yes || echo no)"
check 'Starship reads the merged ~/.config/starship.toml' yes \
  "$([[ $(run_zsh 'STARSHIP_CONFIG=$HOME/.config/starship.toml starship print-config character') == *success_symbol* ]] && echo yes || echo no)"

finish
