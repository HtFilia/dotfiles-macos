#!/usr/bin/env bash
# The palette generator writes four files, all valid, and --check notices drift.
set -euo pipefail
# shellcheck source=lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$root"

step 'Palette generator'
status=0
uv run scripts/palette.py >/dev/null 2>&1 || status=$?
check 'generator runs' 0 "$status"

header='Generated from palette/kiln-calm.toml; do not edit.'
rex='home/dot_config/rex/themes/Kiln Calm'
lua=home/dot_config/nvim/lua/palette.lua
delta=home/dot_config/git/delta-palette
line=home/dot_claude/statusline-palette.sh

for file in "$rex" "$lua" "$delta" "$line"; do
  if [[ -f $file ]]; then
    first="$(head -n1 "$file")"
    check "$file starts with the header" yes "$([[ $first == *"$header" ]] && echo yes || echo no)"
  else
    check "$file exists" yes no
  fi
done

check 'Rex theme has 16 palette lines' 16 "$(grep -c '^palette = ' "$rex" || true)"
for key in background foreground cursor-color cursor-text selection-background selection-foreground; do
  check "Rex theme sets $key" 1 "$(grep -c "^$key = #" "$rex" || true)"
done

keys="$(LUA_FILE="$lua" luajit -e 'local n = 0; for _ in pairs(dofile(os.getenv("LUA_FILE"))) do n = n + 1 end; print(n)' </dev/null 2>&1 || true)"
check 'palette.lua returns 16 keys' 16 "$keys"

check 'delta palette has [delta]' 1 "$(grep -c '^\[delta\]' "$delta" || true)"
check 'delta palette has 4 styles' 4 "$(grep -c -E '^ *(plus|minus)(-emph)?-style = syntax "#' "$delta" || true)"

status=0
bash -n "$line" || status=$?
check 'status line palette passes bash -n' 0 "$status"
status=0
shellcheck --shell=bash "$line" >/dev/null 2>&1 || status=$?
check 'status line palette passes shellcheck' 0 "$status"
names="$(grep -c -E "^(lavender|text|soft|muted|faint|empty|teal|green|sand|rose|red)='#[0-9A-F]{6}'$" "$line" || true)"
check 'status line palette has 11 colours' 11 "$names"

status=0
uv run scripts/palette.py --check >/dev/null 2>&1 || status=$?
check '--check passes on a fresh tree' 0 "$status"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cp palette/kiln-calm.toml "$tmp/"
sed -e 's/^color1 = "#EC775F"/color1 = "#EC775E"/' palette/kiln-calm.toml >"$tmp/kiln-calm.toml"
status=0
PALETTE_DIR="$tmp" uv run scripts/palette.py --check >/dev/null 2>&1 || status=$?
check '--check exits 1 when a colour changes' 1 "$status"

sed -e 's/^color1 = "#EC775F"/color1 = "red"/' palette/kiln-calm.toml >"$tmp/kiln-calm.toml"
out="$(PALETTE_DIR="$tmp" uv run scripts/palette.py 2>&1 || true)"
check 'a bad value is named' yes "$([[ $out == *color1* ]] && echo yes || echo no)"

finish
