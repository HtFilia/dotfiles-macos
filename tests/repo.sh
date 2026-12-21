#!/usr/bin/env bash
# Repository-wide checks: chezmoi config, workflow lint, secret scan,
# ShellCheck and shfmt on the repository scripts, ShellCheck on the rendered
# run scripts. Later tasks append their own steps.
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$root"

contains() { [[ $1 == *"$2"* ]] && echo yes || echo no; }

step 'chezmoi config template'
mac='{"chezmoi":{"os":"darwin","arch":"arm64"}}'
rendered="$(chezmoi --source "$root" execute-template --init --override-data "$mac" <home/.chezmoi.toml.tmpl)"
check 'diff tool is delta' yes "$(contains "$rendered" 'command = "delta"')"
check 'merge tool is nvim' yes "$(contains "$rendered" 'command = "nvim"')"
linux='{"chezmoi":{"os":"linux","arch":"amd64"}}'
status=0
errors="$(chezmoi --source "$root" execute-template --init --override-data "$linux" <home/.chezmoi.toml.tmpl 2>&1 >/dev/null)" || status=$?
check 'linux/amd64 is refused' yes "$([[ $status -ne 0 ]] && echo yes || echo no)"
check 'the refusal says why' yes "$(contains "$errors" 'this repository installs one Apple Silicon Mac')"

step 'deploy refuses an unsafe destination'
# Each attempt runs with a fake HOME, so a broken guard writes there, never
# into the real home.
fake="$(mktemp -d)"
mkdir "$fake/home" "$fake/empty"
ln -s "$fake/home" "$fake/home-link"
refuses() { (HOME="$fake/home" && deploy "$1") >/dev/null 2>&1 && echo no || echo yes; }
check 'deploy "" refuses' yes "$(refuses '')"
check 'deploy into a missing directory refuses' yes "$(refuses "$fake/missing")"
check 'deploy into the home directory refuses' yes "$(refuses "$fake/home")"
check 'deploy into a link to the home directory refuses' yes "$(refuses "$fake/home-link")"
check 'deploy into a parent of the home directory refuses' yes "$(refuses "$fake")"
check 'the refused deploys wrote nothing' '' "$(find "$fake" -mindepth 1 -not -name home -not -name home-link -not -name empty)$(find "$fake/home" "$fake/empty" -mindepth 1)"
# zsh has no BASH_SOURCE: sourced there, lib.sh once took the checkout's parent
# directory for the source and chezmoi ran git init in it.
status=0
(cd "$fake/empty" && HOME="$fake/home" zsh -fc "source '$root/tests/lib.sh'") >/dev/null 2>&1 || status=$?
check 'tests/lib.sh refuses to be sourced from zsh' 1 "$status"
check 'and creates nothing' '' "$(find "$fake/empty" "$fake/home" -mindepth 1)"
rm -rf "$fake"

step 'Workflow lint'
if compgen -G '.github/workflows/*' >/dev/null; then
  actionlint
else
  echo 'skip - no workflows yet'
fi

step 'Secret scan of the whole history'
gitleaks git --redact --no-banner

step 'Repository scripts'
# scripts/ appears with a later task.
dirs=()
for dir in tests scripts .githooks; do [[ -d $dir ]] && dirs+=("$dir"); done
files=()
while IFS= read -r file; do files+=("$file"); done < <(find "${dirs[@]}" -type f \( -name '*.sh' -o -path '.githooks/*' \))
for file in "${files[@]}"; do
  case "$(head -n1 "$file")" in
    '#!/bin/sh'*) shellcheck -x -P SCRIPTDIR --shell=sh "$file" ;;
    *) shellcheck -x -P SCRIPTDIR --shell=bash "$file" ;;
  esac
done
# Formatting follows .editorconfig (two spaces, indented case branches).
shfmt -d "${dirs[@]}"
# The Claude Code status line is a deployed script, linted like the others.
shellcheck -x -P SCRIPTDIR --shell=bash home/dot_claude/executable_statusline.sh
shfmt -d home/dot_claude/executable_statusline.sh
# Syntax only: py_compile would leave a __pycache__ that chezmoi deploys.
python3 -I -c 'import ast, sys; [ast.parse(open(f).read(), f) for f in sys.argv[1:]]' home/dot_claude/hooks/*.py
# The rendered settings merge script is POSIX sh.
chezmoi --source "$root" execute-template <home/dot_claude/modify_settings.json.tmpl | shellcheck --shell=sh -
echo 'ok - scripts pass ShellCheck and shfmt'

step 'Rendered run scripts'
mac_data='{"chezmoi":{"os":"darwin","arch":"arm64"}}'
for template in home/run_*.tmpl; do
  [[ -e $template ]] || continue
  script="$(chezmoi --source "$root" execute-template --override-data "$mac_data" <"$template")"
  [[ -n "${script//[[:space:]]/}" ]] || continue
  case "$(head -n1 <<<"$script")" in
    '#!/bin/sh'*) shellcheck --shell=sh - <<<"$script" ;;
    *) shellcheck --shell=bash - <<<"$script" ;;
  esac
  printf 'ok - %s\n' "$template"
done

step 'Brewfile'
bash tests/brewfile.sh

step 'zsh'
bash tests/shell.sh
bash tests/shell-functions.sh

step 'Palette'
uv run scripts/palette.py --check
echo 'ok - generated palette files are current'
bash tests/palette.sh
# Hand-written colours belong to the palette: every #RRGGBB in these files must
# be a value of palette/*.toml. Files that do not exist yet are skipped.
palette_hex="$(grep -ohE '#[0-9A-Fa-f]{6}' palette/*.toml | tr 'a-f' 'A-F' | sort -u)"
scan=()
for file in home/.chezmoitemplates/managed/* home/dot_zshrc.tmpl home/dot_config/git/config home/dot_claude/executable_statusline.sh; do
  [[ -f $file ]] && scan+=("$file")
done
stray=0
for file in "${scan[@]}"; do
  while IFS= read -r hex; do
    [[ -z $hex ]] && continue
    if ! grep -qxF -- "$(tr 'a-f' 'A-F' <<<"$hex")" <<<"$palette_hex"; then
      echo "FAIL - $file: $hex is not in the palette"
      stray=1
    fi
  done < <(grep -ohE '#[0-9A-Fa-f]{6}\b' "$file" || true)
done
[[ $stray -eq 0 ]] || exit 1
echo "ok - hand-written colours belong to the palette (${#scan[@]} files)"

step 'Neovim and language tooling'
bash tests/editor.sh --source
editor_data="$(chezmoi --source "$root" execute-template --override-data '{"chezmoi":{"os":"darwin","arch":"arm64"}}' <home/run_onchange_after_45-editor-tools.sh.tmpl)"
check 'the uv list pins pyrefly' yes "$(contains "$editor_data" 'pyrefly==1.4.1')"
check 'the uv list pins ruff' yes "$(contains "$editor_data" 'ruff==0.17.5')"
check 'rustup comes first on PATH' yes "$(contains "$editor_data" ':/opt/homebrew/opt/rustup/bin:/opt/homebrew/bin:')"
rust_script="$(chezmoi --source "$root" execute-template --override-data '{"chezmoi":{"os":"darwin","arch":"arm64"}}' <home/run_once_after_40-rust-toolchain.sh.tmpl)"
check 'the Rust script uses the keg-only rustup' yes "$(contains "$rust_script" '/opt/homebrew/opt/rustup/bin/rustup')"
# rustup installs stable on its own when asked for its toolchains without a
# default, so the default is set every time, not when stable is missing.
# shellcheck disable=SC2016 # the line as the script spells it
check 'the Rust script always makes stable the default' yes \
  "$(grep -qx '"$rustup" default stable' <<<"$rust_script" && echo yes || echo no)"
lock_sum="$(shasum -a 256 home/dot_config/nvim/lazy-lock.json | cut -d' ' -f1)"
check 'the editor tools run again when lazy-lock.json changes' yes "$(contains "$editor_data" "# lazy-lock $lock_sum")"
# lazy.nvim never installs a disabled plugin but keeps its lock entry, which
# just verify would then report as off its pin.
disabled="$(sed -nE 's/.*\{ *"[^"/]+\/([^"]+)", *enabled = false *\}.*/\1/p' home/dot_config/nvim/lua/plugins/*.lua)"
check 'the plugins the Neovim config disables are found' yes "$([[ -n $disabled ]] && echo yes || echo no)"
check 'lazy-lock.json pins no disabled plugin' '' \
  "$(for name in $disabled; do jq -e --arg name "$name" 'has($name)' home/dot_config/nvim/lazy-lock.json >/dev/null && echo "$name"; done)"
check 'colorscheme is kiln-calm' yes "$(contains "$(cat home/dot_config/nvim/lua/plugins/core.lua)" 'vim.g.colors_name = "kiln-calm"')"

step 'Git and SSH'
bash tests/git-ssh.sh
# The deployed Git config sends github.com to SSH, and no GitHub key exists
# during the first apply: the scripts that fetch public sources leave it out.
for template in home/run_onchange_after_45-editor-tools.sh.tmpl home/run_onchange_after_80-claude-plugins.sh.tmpl; do
  script="$(chezmoi --source "$root" execute-template --override-data "$mac_data" <"$template")"
  check "${template#home/} fetches without the global Git config" yes \
    "$(grep -qx 'export GIT_CONFIG_GLOBAL=/dev/null' <<<"$script" && echo yes || echo no)"
done

step 'Install steps that warn, and the checks that catch them'
bash tests/run-scripts.sh
bash tests/verify-installs.sh

step 'Tool configs and local overrides'
bash tests/local-merge.sh
bash tests/overrides.sh --files

step 'Local override files cannot be committed'
for path in home/dot_zshrc.local home/dot_zshrc.settings home/dot_zshenv.local home/dot_gitconfig.local \
  home/private_dot_ssh/private_config.local \
  home/dot_config/nvim/lua/config/local.lua home/dot_config/nvim/lua/plugins/local.lua \
  home/dot_config/rex/local.lua \
  home/dot_config/starship.local.toml home/dot_config/ripgrep/config.local \
  home/dot_config/lazygit/config.local.yml home/dot_config/navi/config.local.yaml \
  home/dot_config/tealdeer/config.local.toml home/dot_config/yazi/yazi.local.toml \
  home/dot_config/yazi/theme.local.toml home/dot_config/yazi/keymap.local.toml \
  home/dot_claude/settings.machine.json; do
  git check-ignore -q "$path" || {
    printf 'not ignored: %s\n' "$path"
    exit 1
  }
done
echo 'ok - .gitignore covers every local override file'

step 'Every managed config has a machine-local override'
# Each deployed config, under ~/.config or directly in ~, needs a row in
# docs/LOCAL-OVERRIDES.md naming its path. ~/.local and ~/.claude hold data
# and generated references, not settings.
target_name() { sed -E 's/(^|\/)(create_|private_|executable_|modify_|empty_)+/\1/g; s/(^|\/)dot_/\1./g; s/\.tmpl$//' <<<"$1"; }
missing=()
for source in home/dot_config/* home/dot_* home/private_dot_* home/create_*dot_*; do
  [[ -e "$source" ]] || continue
  case "$source" in home/dot_config | home/dot_local | home/dot_claude) continue ;; esac
  target="$(target_name "${source#home/}")"
  [[ "$target" == .ssh ]] && target=.ssh/config
  # A single file under ~/.config matches its local file too (starship.toml,
  # starship.local.toml).
  [[ "$target" == .config/*.* ]] && target="${target%.*}"
  tilde='~'
  documented="$tilde/$target"
  grep -qF "$documented" docs/LOCAL-OVERRIDES.md || missing+=("$documented")
done
if ((${#missing[@]})); then
  printf 'no row in docs/LOCAL-OVERRIDES.md for: %s\n' "${missing[@]}"
  exit 1
fi
echo 'ok - docs/LOCAL-OVERRIDES.md covers every managed config'

step 'Configured key bindings are typable on AZERTY'
# The keys each configuration binds: no digit (F1…F12 excepted), none of
# [ ] { } | \ ~. Lines are printed as tool:key. Rex position names such as
# [Digit1] are the one allowed form. A file that does not exist yet is skipped.
bound_keys() {
  local f
  f=home/.chezmoitemplates/managed/yazi-keymap.toml
  if [[ -f $f ]]; then
    grep -oE 'on *= *("[^"]+"|\[[^]]*\])' "$f" | grep -oE '"[^"]+"' | sed 's/^/yazi:/'
  fi
  f=home/dot_config/lazygit/config.yml
  [[ -f $f ]] && sed -nE 's/^ +[A-Za-z0-9-]+: +(.+)$/lazygit:\1/p' "$f"
  f=home/dot_config/nvim/lua/config/keymaps.lua
  [[ -f $f ]] && sed -nE 's/^map\((\{[^}]*\}|"[^"]*"), *"([^"]+)".*/nvim:\2/p' "$f"
  f=home/dot_config/nvim/init.lua
  [[ -f $f ]] && sed -nE 's/^vim\.g\.map(local)?leader *= *"(.*)"$/nvim:\2/p' "$f"
  f=home/dot_zshrc.tmpl
  [[ -f $f ]] && { grep -oE -e "--bind '[^':]+" "$f" | sed "s/--bind '/fzf:/" || true; }
  f=home/dot_config/rex/init.lua
  [[ -f $f ]] && sed -nE 's/^ *(rex\.bind|p)\("([^"]+)", .*/rex:\2/p' "$f" |
    sed -E 's/\[[A-Z][A-Za-z]*[0-9]*\]//g'
  return 0
}
keys="$(bound_keys)"
untypable="$(sed -E 's/[Ff][0-9]+//g' <<<"$keys" | grep -nE ':.*[][{}|\\~0-9]' || true)"
if [[ -n "$untypable" ]]; then
  printf 'not typable on AZERTY:\n'
  while IFS=: read -r line _; do sed -n "${line}p" <<<"$keys"; done <<<"$untypable"
  exit 1
fi
echo "ok - $(wc -l <<<"$keys" | tr -d ' ') bound keys"

step 'Rex'
bash tests/rex.sh

step 'Claude Code'
bash tests/claude-merge.sh
bash tests/claude-hooks.sh
bash tests/claude-statusline.sh
for manifest in home/dot_local/share/claude-plugins/dot_claude-plugin/marketplace.json \
  home/dot_local/share/claude-plugins/*/dot_claude-plugin/plugin.json; do
  jq -e . "$manifest" >/dev/null
  printf 'ok - %s is valid JSON\n' "$manifest"
done
claude_home="$(mktemp -d)"
deploy "$claude_home" >/dev/null
check 'the status line is deployed with its palette' yes \
  "$([[ -x $claude_home/.claude/statusline.sh && -f $claude_home/.claude/statusline-palette.sh ]] && echo yes || echo no)"
check 'the deployed status line runs' 'Opus 5.5' \
  "$(HOME="$claude_home" bash "$claude_home/.claude/statusline.sh" <<<'{"model":{"display_name":"Opus 5.5"}}' | sed 's/\x1b\[[0-9;]*m//g' | head -n 1)"
check 'the git gate is deployed executable' yes "$([[ -x $claude_home/.claude/hooks/git-gate.py ]] && echo yes || echo no)"
check 'the dotfiles marketplace is deployed' yes "$([[ -f $claude_home/.local/share/claude-plugins/.claude-plugin/marketplace.json ]] && echo yes || echo no)"
rm -rf "$claude_home"

step 'Documentation'
check 'the README install block is brew, then chezmoi' $'brew install chezmoi\nchezmoi init --apply file:///src' \
  "$(tests/readme-install.sh macos file:///src)"
docs=(README.md CLAUDE.md docs/*.md .claude/skills/*/SKILL.md home/dot_claude/dotfiles-tools.md.tmpl)
# Relative links name files that exist.
broken=()
for doc in "${docs[@]}"; do
  while IFS= read -r target; do
    case "$target" in http://* | https://* | mailto:* | '#'*) continue ;; esac
    [[ -e "$(dirname "$doc")/${target%%#*}" ]] || broken+=("$doc: $target")
  done < <(grep -oE '\]\([^) ]+\)' "$doc" | sed -E 's/^\]\(//; s/\)$//')
done
check 'every relative link resolves' '' "${broken[*]-}"
# The guides describe this Mac, not the tools it does not use.
check 'the guides name no tool this Mac does not use' '' \
  "$(grep -n -i -E '\b(atuin|direnv|fnm|nvm|pyenv|mise|tmux|kitty|dnf)\b|\bapt(-get)?\b|KITTY_|wl-copy|xclip|/proc/' "${docs[@]}" || true)"

step 'The repository stands alone'
# It is public: nothing names the private repositories around it, such as the
# one that generates the palette files.
if git grep -nIi 'homelab' -- . ':!tests/repo.sh'; then
  exit 1
fi
echo 'ok - no reference to a private repository'

finish
