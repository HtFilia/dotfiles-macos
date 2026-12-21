#!/usr/bin/env bash
# Shared by every test: source it from bash, call `step`, `check`, then
# `finish`.
# zsh has no BASH_SOURCE: root would become the parent of the current
# directory, and deploy would take it for the source.
if [[ -z "${BASH_SOURCE[0]:-}" ]]; then
  echo 'tests/lib.sh: source it from bash' >&2
  return 1
fi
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
# scripts and externals never run. DEST must be an existing directory that
# is neither the caller's $HOME nor one of its parents, and root must be this
# repository.
deploy() {
  local dest="${1:-}" resolved home
  if [[ -z $dest || ! -d $dest ]]; then
    printf 'deploy: not an existing directory: "%s"\n' "$dest" >&2
    return 1
  fi
  resolved="$(cd "$dest" && pwd -P)" || return 1
  home="$(cd "$HOME" 2>/dev/null && pwd -P)" || home="$HOME"
  if [[ $resolved == / || $home == "$resolved" || $home == "$resolved"/* ]]; then
    printf 'deploy: refusing %s, the home directory or a parent of it\n' "$dest" >&2
    return 1
  fi
  if [[ ! -f $root/.chezmoiroot ]]; then
    printf 'deploy: %s is not this repository\n' "$root" >&2
    return 1
  fi
  HOME="$dest" XDG_CONFIG_HOME="$dest/.config" chezmoi --source "$root" --destination "$dest" \
    init --apply --exclude=scripts,externals --no-tty
}
