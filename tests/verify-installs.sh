#!/usr/bin/env bash
# The install checks of scripts/verify.sh: every Treesitter parser and every
# enabled Claude Code plugin that the repository's data lists, and Neovim's
# plugins at the commits its lazy-lock.json pins. verify.sh runs against a
# throwaway home whose ~/.zprofile gives the login PATH: chezmoi, jq, a git
# stand-in that reads a plugin's commit from DIR/.head and, when a case needs
# it, a claude stand-in. Only the lines of these checks
# are compared; verify.sh's other checks fail there.
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
home="$work/home"
bin="$work/bin"
mkdir -p "$home" "$bin"
for tool in chezmoi jq; do ln -s "$(command -v "$tool")" "$bin/$tool"; done
# shellcheck disable=SC2016 # the stand-in expands its own arguments
printf '#!/bin/sh\n[ "$1 $3 $4" = "-C rev-parse HEAD" ] && cat "$2/.head"\n' >"$bin/git" && chmod +x "$bin/git"
printf 'path=(%s /usr/bin /bin /usr/sbin /sbin)\n' "$bin" >"$home/.zprofile"
: >"$home/.zshrc"

# The lists, read from the repository as the run scripts read them.
render() { HOME="$home" chezmoi --source "$root" execute-template "$1"; }
read -ra parsers <<<"$(render '{{ .editor.parsers | join " " }}')"
# shellcheck disable=SC2016 # a template, not a shell expansion
read -ra plugins <<<"$(render '{{ range $name, $on := (includeTemplate "claude/plugins.json" . | fromJson).enabledPlugins }}{{ if $on }}{{ $name }} {{ end }}{{ end }}')"
check 'the data lists parsers and plugins' yes "$( ((${#parsers[@]} > 5 && ${#plugins[@]} > 3)) && echo yes || echo no)"

# verify: run verify.sh in the throwaway home; its output goes to $work/out.
verify() { env -i HOME="$home" TERM=dumb PATH="$bin:/usr/bin:/bin" bash "$root/scripts/verify.sh" >"$work/out" 2>&1 || true; }
# lines PREFIX: verify.sh's output lines that start with PREFIX, joined by |.
lines() { grep -F -- "$1" "$work/out" | tr '\n' '|' || true; }
parser_dir="$home/.local/share/nvim/site/parser"
lazy_dir="$home/.local/share/nvim/lazy"
pins="$root/home/dot_config/nvim/lazy-lock.json"
plugin_file="$home/.claude/plugins/installed_plugins.json"

step 'Nothing installed, no claude'
verify
check 'every parser fails' "${#parsers[@]}" "$(grep -c '^FAIL - Treesitter parser .* installed$' "$work/out" || true)"
check 'the plugins are skipped, and say why' 'skip - Claude Code plugins: claude is not on PATH|' "$(lines 'Claude Code plugin')"
check 'Neovim plugins off their lock fail' 'FAIL - Neovim plugins at their locked commits|' "$(lines 'Neovim plugins at')"

step 'Every parser and plugin installed'
mkdir -p "$parser_dir" "$(dirname "$plugin_file")"
for lang in "${parsers[@]}"; do printf 'parser' >"$parser_dir/$lang.so"; done
printf '#!/bin/sh\nexit 0\n' >"$bin/claude" && chmod +x "$bin/claude"
jq -r 'to_entries[] | "\(.key)\t\(.value.commit)"' "$pins" | while IFS=$'\t' read -r name commit; do
  mkdir -p "$lazy_dir/$name" && echo "$commit" >"$lazy_dir/$name/.head"
done
jq -n --args '{version: 2, plugins: ($ARGS.positional | map({key: ., value: [{scope: "user"}]}) | from_entries)}' \
  "${plugins[@]}" >"$plugin_file"
verify
check 'every parser passes' "${#parsers[@]}" "$(grep -c '^ok - Treesitter parser .* installed$' "$work/out" || true)"
check 'every plugin passes' "${#plugins[@]}" "$(grep -c '^ok - Claude Code plugin .* installed$' "$work/out" || true)"
check 'nothing about them fails' '' "$(lines 'FAIL - Treesitter')$(lines 'FAIL - Claude Code plugin')"
check 'Neovim plugins at their lock pass' 'ok - Neovim plugins at their locked commits|' "$(lines 'Neovim plugins at')"

step 'One parser and one plugin missing'
rm "$parser_dir/${parsers[0]}.so"
jq --arg name "${plugins[0]}" 'del(.plugins[$name])' "$plugin_file" >"$work/plugins.json" && mv "$work/plugins.json" "$plugin_file"
verify
check 'the missing parser fails' "FAIL - Treesitter parser ${parsers[0]} installed|" "$(lines 'FAIL - Treesitter')"
check 'the missing plugin fails' "FAIL - Claude Code plugin ${plugins[0]} installed|" "$(lines 'FAIL - Claude Code plugin')"

step 'One Neovim plugin off its lock'
echo 83d90f339defdb109a6ede333865a66ffc7ef6aa >"$lazy_dir/LazyVim/.head"
verify
check 'it fails and is named' 'FAIL - Neovim plugins at their locked commits|info - not at their locked commit: LazyVim|' \
  "$(lines 'Neovim plugins at')$(lines 'locked commit:')"

step 'The lists cannot be read'
rm "$bin/chezmoi"
verify
check 'an unreadable list fails' 'FAIL - the Treesitter parser list renders|FAIL - the Claude Code plugin list renders|' \
  "$(lines 'list renders')"

finish
