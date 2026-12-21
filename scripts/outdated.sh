#!/usr/bin/env bash
# List the editor tools pinned in home/.chezmoidata/editor.yaml next to each
# project's latest release. Read-only; needs npm, curl, jq and yq. To upgrade
# one, change its pin and run chezmoi apply (docs/EDITORS.md).
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
stale=0
# report NAME PINNED LATEST
report() {
  if [[ "$3" == "$2" ]]; then
    printf 'ok       %-28s %s\n' "$1" "$2"
  else
    printf 'OUTDATED %-28s %s -> %s\n' "$1" "$2" "$3"
    stale=$((stale + 1))
  fi
}
pins="$root/home/.chezmoidata/editor.yaml"
while IFS='=' read -r name pinned _; do
  report "$name (PyPI)" "$pinned" "$(curl -fsS "https://pypi.org/pypi/$name/json" 2>/dev/null | jq -r .info.version || echo '?')"
done < <(yq -r '.editor.uv[]' "$pins" | sed 's/==/=/')
while IFS='@' read -r name pinned; do
  # TypeScript stays on the last 6.x: see the comment in editor.yaml.
  [[ "$name" == typescript ]] && range='typescript@6' || range="$name"
  report "$name (npm)" "$pinned" "$(npm view "$range" version --json 2>/dev/null | jq -r 'if type == "array" then .[-1] else . end' || echo '?')"
done < <(yq -r '.editor.npm[]' "$pins")
printf '%s pinned release(s) behind.\n' "$stale"
