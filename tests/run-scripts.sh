#!/usr/bin/env bash
# The install steps that warn instead of stopping chezmoi apply: Neovim's
# plugins and Treesitter parsers (run_onchange_after_45-editor-tools) and the
# Claude Code plugins (run_onchange_after_80-claude-plugins). Each script is
# rendered and run in a throwaway home whose ~/.local/bin, first on PATH, holds
# stand-ins for uv, npm, rustup, nvim and claude, so nothing is installed. A
# failed step must name itself and leave its output in a log under TMPDIR.
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
# macOS's TMPDIR ends with a slash.
export HOME="$work/home" TMPDIR="$work/tmp/" CALLS="$work/calls" LOCK_SEEN="$work/lock-seen" \
  PINS="$root/home/dot_config/nvim/lazy-lock.json"
bin="$HOME/.local/bin"
mkdir -p "$bin" "$TMPDIR"
render() { chezmoi --source "$root" execute-template <"$root/home/$1"; }
render run_onchange_after_45-editor-tools.sh.tmpl >"$work/editor-tools.sh"
render run_onchange_after_80-claude-plugins.sh.tmpl >"$work/claude-plugins.sh"

# Stand-ins. FAIL names the step that fails, with a message on stderr; nvim
# records the steps it ran in $CALLS.
for tool in uv npm rustup; do printf '#!/bin/sh\nexit 0\n' >"$bin/$tool"; done
# Its first, plain start rewrites lazy-lock.json, as lazy.nvim does after it
# installs a missing plugin; restore records whether it found the lock pinned
# again (the repository's lazy-lock.json, $PINS) in $LOCK_SEEN.
cat >"$bin/nvim" <<'EOF'
#!/bin/sh
case "$*" in
  *'Lazy! restore'*) step=restore ;;
  *nvim-treesitter*) step=parsers ;;
  *) step=start ;;
esac
echo "$step" >>"$CALLS"
lock="$HOME/.config/nvim/lazy-lock.json"
if [ "$step" = start ]; then
  mkdir -p "${lock%/*}" && echo '{ "rewritten": true }' >"$lock"
elif [ "$step" = restore ]; then
  if cmp -s "$lock" "$PINS"; then echo pinned; else echo unpinned; fi >"$LOCK_SEEN"
fi
if [ "$step" = "$FAIL" ]; then
  echo "error from the $step step" >&2
  exit 1
fi
EOF
# claude records its calls; FAIL makes install (and, unless INSTALLED is set,
# update) of that plugin fail, as for a plugin that cannot be installed.
cat >"$bin/claude" <<'EOF'
#!/bin/sh
echo "$*" >>"$CALLS"
if [ "$1" = plugin ] && [ "$3" = "$FAIL" ]; then
  if [ "$2" = install ] || { [ "$2" = update ] && [ -z "$INSTALLED" ]; }; then
    echo "error installing $3" >&2
    exit 1
  fi
fi
EOF
chmod +x "$bin"/*

# run SCRIPT FAIL: run a rendered script with step FAIL failing; prints its
# exit status. Its stderr goes to $work/stderr.
run() {
  local status=0
  : >"$CALLS"
  FAIL="$2" PATH="$bin:$PATH" bash "$work/$1" >/dev/null 2>"$work/stderr" || status=$?
  echo "$status"
}
# has PATTERN FILE: "yes" when FILE contains PATTERN.
has() { if grep -qF -- "$1" "$2" 2>/dev/null; then echo yes; else echo no; fi; }
# logged PATTERN: "yes" when the log the warning names contains PATTERN.
logged() {
  local log
  log="$(sed -nE 's/.*\(log: ([^)]+)\).*/\1/p' "$work/stderr" | head -n 1)"
  [[ -n $log ]] && has "$1" "$log" || echo no
}

step 'Neovim plugins and Treesitter parsers'
check 'a failed Lazy restore does not stop the apply' 0 "$(run editor-tools.sh restore)"
check 'the warning names Lazy restore' yes "$(has "Lazy! restore' failed" "$work/stderr")"
check 'its log holds the error' yes "$(logged 'error from the restore step')"
check 'no parser is built without the plugins' 'start restore' "$(tr '\n' ' ' <"$CALLS" | sed 's/ $//')"
check 'a failed parser build does not stop the apply' 0 "$(run editor-tools.sh parsers)"
check 'the warning names the Treesitter parsers' yes "$(has 'Treesitter parsers were not all built' "$work/stderr")"
check 'its log holds the error' yes "$(logged 'error from the parsers step')"
rm -rf "$TMPDIR" && mkdir -p "$TMPDIR"
check 'both steps succeed' '0||start restore parsers' \
  "$(run editor-tools.sh none)|$(cat "$work/stderr")|$(tr '\n' ' ' <"$CALLS" | sed 's/ $//')"
check 'and leave no log' '' "$(ls -A "$TMPDIR")"
check 'restore reads the pinned lock that the first start rewrote' pinned "$(cat "$LOCK_SEEN")"
check 'a failed first start does not stop the restore' '0||start restore parsers' \
  "$(run editor-tools.sh start)|$(cat "$work/stderr")|$(tr '\n' ' ' <"$CALLS" | sed 's/ $//')"
rm -rf "$TMPDIR" && mkdir -p "$TMPDIR"

step 'Claude Code plugins'
check 'a failed plugin install does not stop the apply' 0 "$(run claude-plugins.sh playwright@dotfiles)"
check 'the warning names the plugin' yes "$(has 'plugin playwright@dotfiles was not installed' "$work/stderr")"
check 'its log holds the error' yes "$(logged 'error installing playwright@dotfiles')"
check 'the other plugins raise no warning' 1 "$(grep -c . "$work/stderr")"
rm -rf "$TMPDIR" && mkdir -p "$TMPDIR"
check 'every plugin installs' '0|' "$(run claude-plugins.sh none)|$(cat "$work/stderr")"
check 'and leaves no log' '' "$(ls -A "$TMPDIR")"
check 'the official marketplace is added first' 'plugin marketplace add anthropics/claude-plugins-official' "$(head -n 1 "$CALLS")"
check 'then the dotfiles marketplace' "plugin marketplace add $HOME/.local/share/claude-plugins" "$(sed -n 2p "$CALLS")"
check 'an installed plugin whose install errors raises no warning' '0|' \
  "$(INSTALLED=1 run claude-plugins.sh playwright@dotfiles)|$(cat "$work/stderr")"
check 'and leaves no log' '' "$(ls -A "$TMPDIR")"

finish
