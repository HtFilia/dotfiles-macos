#!/usr/bin/env bash
# shellcheck disable=SC2016  # single-quoted snippets are expanded by the shell that runs them
# Read-only acceptance checks for this Mac. Exits nonzero when a required tool
# or file is missing.
set -uo pipefail
case "${1:-}" in
  -h | --help)
    printf 'Usage: %s\nChecks the tools and files that chezmoi manages on this Mac.\n' "$0"
    exit 0
    ;;
  '') ;;
  *)
    printf 'Unknown argument: %s\n' "$1" >&2
    exit 1
    ;;
esac
# The repository this script belongs to: its data lists the parsers and plugins.
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Rust must come from Homebrew's keg-only rustup, ahead of Homebrew's rust and
# of anything in ~/.cargo/bin: asked of a login, interactive zsh started with
# the caller's PATH, as a new terminal would be.
cargo_path="$(env -u CLAUDECODE zsh -lic 'command -v cargo' 2>/dev/null | tail -n 1)"

# The other commands are looked up on the PATH a login zsh builds from the
# deployed ~/.zshenv, ~/.zprofile and ~/.config/zsh/path.zsh.
login_path="$(zsh -lc 'print -r -- "$PATH"' 2>/dev/null)" || login_path=''
if [[ -z $login_path ]]; then
  printf 'A login zsh did not start; check ~/.zshenv and ~/.zprofile.\n' >&2
  exit 1
fi
PATH="$login_path"
export PATH
printf 'macOS %s on %s\n' "$(sw_vers -productVersion)" "$(uname -m)"

failures=0
check() {
  local label="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    printf 'ok - %s\n' "$label"
  else
    printf 'FAIL - %s\n' "$label"
    failures=$((failures + 1))
  fi
}
available() { command -v "$1"; }
# under DIR PATH: PATH is inside DIR.
under() { [[ $2 == "$1"/* ]]; }

# The commands of the Brewfile's formulae and casks. Most share the formula's
# name; the others are neovim: nvim, ripgrep: rg, git-delta: delta,
# difftastic: difft, tealdeer: tldr, tree-sitter-cli: tree-sitter, poppler:
# pdftoppm (yazi's PDF previews), uv: uv and uvx, node: node and npm, yazi:
# yazi and ya, llvm: clang-format and clang-tidy (keg-only, last on PATH), and
# the claude-code cask: claude. rustup is in the second list. The font casks
# and the zsh plugins (zsh-autosuggestions, zsh-syntax-highlighting, fzf-tab)
# provide no command; zsh checks the plugins below.
commands=(zsh chezmoi git bash gh nvim starship lazygit fzf rg fd bat eza zoxide delta difft
  jq yq just htop uv uvx node npm go cmake ninja clang-format clang-tidy luajit
  shellcheck shfmt gitleaks actionlint tldr navi yazi ya pdftoppm ffmpeg tree-sitter
  procs gping hyperfine dust claude)
# The language servers and debuggers Neovim uses, and Rust's tools.
commands+=(pyrefly ruff bash-language-server typescript-language-server rust-analyzer clangd lldb rustup cargo)
for tool in "${commands[@]}"; do
  check "$tool available" available "$tool"
done
check "cargo is rustup's, in /opt/homebrew/opt/rustup/bin (${cargo_path:-not found})" \
  under /opt/homebrew/opt/rustup/bin "$cargo_path"
check "clangd and lldb are Apple's, in /usr/bin" \
  bash -c '[[ "$(command -v clangd)" == /usr/bin/clangd && "$(command -v lldb)" == /usr/bin/lldb ]]'
# macOS ships these too, in /bin and /usr/bin: the formulae must come first.
check "zsh, git, bash and jq are Homebrew's, in /opt/homebrew/bin" \
  bash -c 'for tool in zsh git bash jq; do [[ "$(command -v "$tool")" == "/opt/homebrew/bin/$tool" ]] || exit 1; done'

check 'managed files match the source state' chezmoi verify
# ssh -G prints the IdentityFile as written in the config, tilde included.
check 'SSH uses the GitHub key' bash -c 'ssh -G github.com 2>/dev/null | grep -qx "identityfile ~/.ssh/github"'
check 'zsh syntax' zsh -n "$HOME/.zshrc"
check 'zsh plugins load' zsh -ic '(( ${+functions[_zsh_autosuggest_start]} && ${+functions[_zsh_highlight]} ))'
check 'fzf-tab handles completion' env -u CLAUDECODE zsh -ic '[[ $fzf_default_completion == fzf-tab-complete ]]'
check 'navi widget on Ctrl+G' env -u CLAUDECODE zsh -ic '[[ "$(bindkey "^G")" == *_navi_widget ]]'
check 'git difftastic aliases' git config alias.dft
check 'interactive zsh replaces ls and cat' env -u CLAUDECODE zsh -ic '(( ${+aliases[ls]} && ${+aliases[cat]} ))'
check 'Claude Code shells keep the standard ls, cat and cd' env CLAUDECODE=1 zsh -ic '(( ! ${+aliases[ls]} && ! ${+aliases[cat]} && ! ${+aliases[cd]} ))'
check 'Claude Code tools reference deployed' test -f "$HOME/.claude/dotfiles-tools.md"
check 'Claude Code hooks and status line are executable' \
  bash -c 'test -x ~/.claude/hooks/git-gate.py && test -x ~/.claude/statusline.sh'
check 'completion directories are safe' zsh -fc 'autoload -Uz compaudit; [[ -z "$(compaudit 2>/dev/null)" ]]'
check 'Starship configuration' env TERM=xterm-256color STARSHIP_LOG=error starship prompt
check 'bat ansi theme' bash -c 'bat --list-themes | grep -qx ansi'
check 'Neovim meets the LazyVim minimum (0.11.2)' nvim --headless -u NONE '+lua if vim.fn.has("nvim-0.11.2") == 0 then vim.cmd("cquit 1") end' +qa
check 'Rust toolchain installed' cargo --version
check 'rust-analyzer component installed' rust-analyzer --version

# The Treesitter parsers and the Claude Code plugins that chezmoi apply
# installs. Their install steps only warn, so a missing one fails here. The
# lists come from the repository's data, rendered as the run scripts render
# them.
render() { chezmoi --source "$root" execute-template "$1" 2>/dev/null; }
parsers="$(render '{{ .editor.parsers | join " " }}')" || parsers=''
check 'the Treesitter parser list renders' test -n "$parsers"
# nvim-treesitter (main branch) builds each parser into
# stdpath("data")/site/parser/LANG.so.
parser_dir="${XDG_DATA_HOME:-$HOME/.local/share}/nvim/site/parser"
for lang in $parsers; do
  check "Treesitter parser $lang installed" test -s "$parser_dir/$lang.so"
done
# Neovim's plugins at the commits the repository's lazy-lock.json pins: lazy.nvim
# rewrites the deployed copy, so it proves nothing.
lazy_dir="${XDG_DATA_HOME:-$HOME/.local/share}/nvim/lazy"
pins="$(jq -r 'to_entries[] | "\(.key)\t\(.value.commit)"' "$root/home/dot_config/nvim/lazy-lock.json" 2>/dev/null)" || pins=''
drift=''
while IFS=$'\t' read -r name commit; do
  [[ -n $name && $(git -C "$lazy_dir/$name" rev-parse HEAD 2>/dev/null) != "$commit" ]] && drift+=" $name"
done <<<"$pins"
pinned() { [[ -n $pins && -z $drift ]]; }
check 'Neovim plugins at their locked commits' pinned
if [[ -n $drift ]]; then printf 'info - not at their locked commit:%s\n' "$drift"; fi
if available claude >/dev/null; then
  plugins="$(render '{{ range $name, $on := (includeTemplate "claude/plugins.json" . | fromJson).enabledPlugins }}{{ if $on }}{{ $name }} {{ end }}{{ end }}')" || plugins=''
  check 'the Claude Code plugin list renders' test -n "$plugins"
  installed="$HOME/.claude/plugins/installed_plugins.json"
  for plugin in $plugins; do
    check "Claude Code plugin $plugin installed" jq -e --arg name "$plugin" '.plugins | has($name)' "$installed"
  done
else
  printf 'skip - Claude Code plugins: claude is not on PATH\n'
fi

# Rex is downloaded by hand and puts rex on PATH in its own terminals only.
if available rex >/dev/null; then
  check 'rex config check passes' rex config check
  check 'Rex is in /Applications' test -d /Applications/Rex.app
  if [[ -d $HOME/.claude/skills/rex ]]; then
    printf 'info - Rex skill for Claude Code: ~/.claude/skills/rex\n'
  else
    printf 'info - no Rex skill for Claude Code in ~/.claude/skills/rex\n'
  fi
else
  printf 'skip - Rex checks: rex is not on PATH (run from a Rex terminal)\n'
fi

printf '%s verification failure(s).\n' "$failures"
((failures == 0))
