#!/usr/bin/env bash
# Shared by every test: source it, call `step`, `check`, then `finish`.
# shellcheck disable=SC2034 # root is used by the sourcing tests
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
failures=0

step() { printf '\n== %s\n' "$*"; }

# check LABEL EXPECTED ACTUAL
check() {
  if [[ "$2" == "$3" ]]; then
    printf 'ok - %s\n' "$1"
  else
    printf 'FAIL - %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3"
    failures=$((failures + 1))
  fi
}

finish() {
  if ((failures)); then
    printf '\n%d check(s) failed\n' "$failures" >&2
    exit 1
  fi
}

# deploy DEST: apply the repository into a throwaway destination. HOME and
# XDG_CONFIG_HOME point into DEST so chezmoi reads and writes no real state;
# scripts and externals never run.
deploy() {
  local dest=$1
  HOME="$dest" XDG_CONFIG_HOME="$dest/.config" chezmoi --source "$root" --destination "$dest" \
    init --apply --exclude=scripts,externals --no-tty
}
