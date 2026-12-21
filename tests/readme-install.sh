#!/usr/bin/env bash
# Print the README install commands, pointing chezmoi at another repository
# URL, so a test runs exactly what a reader would.
# Usage: tests/readme-install.sh macos URL [CHEZMOI-INIT-FLAGS...]
# An empty URL keeps chezmoi on an existing source directory.
set -euo pipefail
os="${1:?operating system: macos}"
url="${2?repository URL}"
shift 2
readme="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/README.md"
if [[ ! -f $readme ]]; then
  printf 'README.md: not found at %s\n' "$readme" >&2
  exit 1
fi
# The block may sit in a list item: as in Markdown, the opening fence's
# indentation is removed from each line of the block.
commands="$(awk -v marker="<!-- install:$os -->" '
  { line = $0; sub(/^ +/, "", line) }
  !found && line == marker { found = 1; next }
  found && !inside && line == "```sh" { indent = length($0) - length(line); inside = 1; next }
  inside && line == "```" { exit }
  inside {
    for (i = 0; i < indent && substr($0, 1, 1) == " "; i++) $0 = substr($0, 2)
    print
  }' "$readme")"
init='chezmoi init --apply HtFilia/dotfiles-macos'
if [[ "$(tail -n 1 <<<"$commands")" != "$init" ]]; then
  printf 'README.md: the %s install block must end with: %s\n' "$os" "$init" >&2
  exit 1
fi
replacement="chezmoi init --apply${*:+ $*}${url:+ $url}"
printf '%s\n' "${commands//"$init"/$replacement}"
