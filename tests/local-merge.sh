#!/usr/bin/env bash
# The configs merged at apply time (home/.chezmoitemplates/local-merge):
# unchanged without a local file, every managed value kept with one, and the
# local values winning. Needs chezmoi; uses a throwaway HOME.
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

home="$(mktemp -d)"
trap 'rm -rf "$home"' EXIT
touch "$home/chezmoi.toml"
data='{"chezmoi":{"os":"darwin","arch":"arm64"}}'
chezmoi_here() { HOME="$home" chezmoi --config "$home/chezmoi.toml" --source "$root" "$@"; }
# render SOURCE: the deployed content of a source file under home/.
render() { chezmoi_here execute-template --override-data "$data" <"$root/home/$1"; }
# as_json FORMAT FILE: the parsed values, keys sorted, comments ignored.
as_json() { chezmoi_here execute-template "{{ include \"$2\" | from$1 | toJson }}"; }
# local_file PATH CONTENT: write a local file under the throwaway HOME.
local_file() { mkdir -p "$(dirname "$home/$1")" && printf '%s\n' "$2" >"$home/$1"; }

step 'Merged configs'
# source | local file | format for parsing
merged=(
  'dot_config/starship.toml.tmpl|.config/starship.local.toml|Toml'
  'dot_config/yazi/yazi.toml.tmpl|.config/yazi/yazi.local.toml|Toml'
  'dot_config/yazi/theme.toml.tmpl|.config/yazi/theme.local.toml|Toml'
  'dot_config/yazi/keymap.toml.tmpl|.config/yazi/keymap.local.toml|Toml'
  'dot_config/tealdeer/config.toml.tmpl|.config/tealdeer/config.local.toml|Toml'
  'dot_config/navi/config.yaml.tmpl|.config/navi/config.local.yaml|Yaml'
)
for entry in "${merged[@]}"; do
  IFS='|' read -r source local format <<<"$entry"
  name="managed/$(sed -n 's/.*includeTemplate "managed\/\([^"]*\)".*/\1/p' "$root/home/$source")"
  check "$source: deployed unchanged without a local file" \
    "$(chezmoi_here execute-template --override-data "$data" "{{ includeTemplate \"$name\" . }}")" "$(render "$source")"
  render "$source" >"$home/before"
  # An empty local file must keep every value.
  local_file "$local" '# nothing'
  render "$source" >"$home/after"
  check "$source: a local file keeps every managed value" "$(as_json "$format" "$home/before")" "$(as_json "$format" "$home/after")"
  rm "$home/$local"
done

step 'Local values win'
local_file .config/starship.local.toml $'[character]\nsuccess_symbol = "[>](bold green)"'
render dot_config/starship.toml.tmpl >"$home/out"
check 'Starship: the local value wins, the rest of the table stays' '[>](bold green)|true' \
  "$(chezmoi_here execute-template "{{ \$c := include \"$home/out\" | fromToml }}{{ \$c.character.success_symbol }}|{{ hasKey \$c.character \"error_symbol\" }}")"

local_file .config/ripgrep/config.local '--no-hidden'
check 'ripgrep: local flags follow the managed ones' '--no-hidden' "$(render dot_config/ripgrep/config.tmpl | tail -1)"

local_file .config/yazi/keymap.local.toml $'[mgr]\nprepend_keymap = [ { on = "<A-x>", run = "quit" } ]'
render dot_config/yazi/keymap.toml.tmpl >"$home/out"
check 'yazi: local keys come first and the managed ones stay' "quit|$(($(grep -c 'on = ' "$root/home/.chezmoitemplates/managed/yazi-keymap.toml") + 1))" \
  "$(chezmoi_here execute-template "{{ \$k := (include \"$home/out\" | fromToml).mgr.prepend_keymap }}{{ (index \$k 0).run }}|{{ len \$k }}")"

local_file .config/tealdeer/config.local.toml $'[display]\ncompact = true'
render dot_config/tealdeer/config.toml.tmpl >"$home/out"
check 'tealdeer: the local value wins, the rest of the table stays' 'true|false' \
  "$(chezmoi_here execute-template "{{ \$c := include \"$home/out\" | fromToml }}{{ \$c.display.compact }}|{{ \$c.display.use_pager }}")"

local_file .config/navi/config.local.yaml $'finder:\n  overrides: --height 50%'
render dot_config/navi/config.yaml.tmpl >"$home/out"
check 'navi: the local value wins, the rest of the section stays' '--height 50%|fzf' \
  "$(chezmoi_here execute-template "{{ \$c := include \"$home/out\" | fromYaml }}{{ \$c.finder.overrides }}|{{ \$c.finder.command }}")"

finish
