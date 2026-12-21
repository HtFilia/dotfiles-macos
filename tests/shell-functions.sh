#!/usr/bin/env bash
# Behaviour of the zsh helper functions, taken from the rendered .zshrc.
# Nothing here reads or writes the real home directory.
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

step 'zsh helper functions'
chezmoi --source "$root" execute-template <"$root/home/dot_zshrc.tmpl" >"$work/zshrc"

# Print a function definition from the rendered .zshrc.
zsh_function() {
  awk -v name="$1()" 'index($0, name) == 1 { found = 1 } found { print } found && /^}$/ { exit }' "$work/zshrc"
}
repository() {
  rm -rf "$work/repo" && git init -q "$work/repo"
}

repository
for name in 'space name.txt' '-leading.txt' 'colon:name.txt'; do printf 'needle\n' >"$work/repo/$name"; done
(cd "$work/repo" && zsh -fc "$(zsh_function fga)"$'\nfzf() { cat; }\nfga')
staged="$(git -C "$work/repo" diff --cached --name-only | LC_ALL=C sort | tr '\n' '|')"
check 'fga stages names with spaces, dashes and colons' '-leading.txt|colon:name.txt|space name.txt|' "$staged"

repository
printf 'needle\n' >"$work/repo/file.txt"
(cd "$work/repo" && zsh -fc "$(zsh_function fga)"$'\nfzf() { return 130; }\nfga') || true
check 'cancelling fga stages nothing' '' "$(git -C "$work/repo" diff --cached --name-only)"

mkdir -p "$work/search"
printf 'needle\n' >"$work/search/space:name.txt"
printf '#!/bin/sh\nprintf "%%s\\n" "$@" >"%s/arguments"\n' "$work" >"$work/editor"
chmod +x "$work/editor"
(cd "$work/search" && EDITOR="$work/editor" zsh -fc "$(zsh_function frg)"$'\nfzf() { sed -n 1p; }\nfrg needle')
opened="$(tr '\n' '|' <"$work/arguments")"
check 'frg opens the file at the matching line' '+1|--|./space:name.txt|' "$opened"

finish
