#!/usr/bin/env bash
# Rex config: init.lua loads under a stub of the Rex API, a broken local.lua
# never stops it, and the Claude workspace is gone.
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$root"

init=home/dot_config/rex/init.lua
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/home/.config/rex"

# load: run init.lua against the stub; sets $out, $status and $log.
load() {
  log="$tmp/log"
  : >"$log"
  status=0
  out="$(REX_STUB_HOME="$tmp/home" REX_STUB_LOG="$log" luajit -e 'dofile("tests/rex-stub.lua")' "$init" 2>&1)" || status=$?
}
count() { grep -c "^$1"$'\t' "$log" || true; }

step 'Rex init.lua'
load
check 'loads with exit 0 when local.lua is missing' 0 "$status"
check 'prints nothing when local.lua is missing' '' "$out"
binds="$(count bind)"
check 'binds keys' yes "$([[ $binds -gt 0 ]] && echo yes || echo no)"

echo 'error("boom")' >"$tmp/home/.config/rex/local.lua"
load
check 'a failing local.lua still exits 0' 0 "$status"
check 'a failing local.lua is reported' yes "$([[ $out == *'rex: local.lua:'* ]] && echo yes || echo no)"
check 'a failing local.lua leaves the binds alone' "$binds" "$(count bind)"

echo 'rex.bind("ctrl+a>shift+y", "client.tab.new")' >"$tmp/home/.config/rex/local.lua"
load
check 'a working local.lua adds its binds' "$((binds + 1))" "$(count bind)"
check 'a working local.lua prints nothing' '' "$out"
rm "$tmp/home/.config/rex/local.lua"

load
bound="$(awk -F'\t' '$1 == "bind" { print $2 }' "$log")"
for gone in 'ctrl+a>shift+c' 'ctrl+a>shift+t'; do
  check "no key $gone" no "$(grep -qxF -- "$gone" <<<"$bound" && echo yes || echo no)"
done
check 'Claude never resumes with its permission checks off' yes \
  "$(grep -qxF $'set\tresume.trust.claude.flags.--dangerously-skip-permissions\tdrop' "$log" && echo yes || echo no)"
check 'no Claude workspace action' 0 "$(grep -c $'^action\tclaude_workspace$' "$log" || true)"
check 'no Rex Tour action' 0 "$(grep -c $'^action\trex_tour$' "$log" || true)"
for act in open_btop open_yazi open_glow open_bonsai open_lavat open_cava open_pipes; do
  check "action $act is registered" 1 "$(grep -c "^action"$'\t'"$act$" "$log" || true)"
done

# rex config check only loads the file it is given; the live config is untouched.
# Rex is not installed by Homebrew, so without it the check is skipped.
if command -v rex >/dev/null 2>&1; then
  status=0
  report="$(rex config check "$root/$init" 2>&1)" || status=$?
  check 'rex config check exits 0 (exit 1 means an error)' 0 "$status"
  check 'rex config check finds the file' yes "$([[ $report == *'exists: yes'* ]] && echo yes || echo no)"
  check 'rex config check counts the same binds as the stub' "bindings: $binds" "$(grep -m1 '^bindings:' <<<"$report" || true)"
else
  echo 'skip  rex config check (rex not installed)'
fi

finish
