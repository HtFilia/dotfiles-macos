#!/usr/bin/env bash
# The palette generator writes seven files, all valid, and --check notices drift.
set -euo pipefail
# shellcheck source=lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$root"

step 'Palette generator'
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
out="$tmp/out"
mkdir -p "$out"

# Generation goes to a scratch root: the tests never write the repository.
status=0
PALETTE_OUT="$out" uv run scripts/palette.py >/dev/null 2>&1 || status=$?
check 'generator runs' 0 "$status"

header='Generated from palette/kiln-calm.toml; do not edit.'
rex="$out/home/dot_config/rex/themes/Kiln Calm"
lua="$out/home/dot_config/nvim/lua/palette.lua"
delta="$out/home/dot_config/git/delta-palette"
line="$out/home/dot_claude/statusline-palette.sh"
btop="$out/home/dot_config/btop/themes/kiln-calm.theme"
fastfetch="$out/home/dot_config/fastfetch/kiln-calm.jsonc"
glow="$out/home/dot_config/glow/kiln-calm.json"

for file in "$rex" "$lua" "$delta" "$line" "$btop" "$fastfetch"; do
  if [[ -f $file ]]; then
    first="$(head -n1 "$file")"
    check "${file#"$out"/} starts with the header" yes "$([[ $first == *"$header" ]] && echo yes || echo no)"
  else
    check "${file#"$out"/} exists" yes no
  fi
done
if [[ -f $glow ]]; then
  comment="$(jq -r '._comment // empty' "$glow")"
  check "${glow#"$out"/} carries the header" yes "$([[ $comment == *"$header" ]] && echo yes || echo no)"
else
  check "${glow#"$out"/} exists" yes no
fi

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

check 'btop theme defines main_fg' 1 "$(grep -c '^theme\[main_fg\]="#' "$btop" || true)"
check 'btop theme leaves main_bg empty for terminal transparency' 1 "$(grep -c '^theme\[main_bg\]=""$' "$btop" || true)"
status=0
sed '1d' "$fastfetch" | jq -e '.modules | length > 0' >/dev/null 2>&1 || status=$?
check 'fastfetch config is valid JSON after header line' 0 "$status"
status=0
jq -e '.document.color and .code_block.chroma' "$glow" >/dev/null 2>&1 || status=$?
check 'glow style is valid JSON' 0 "$status"

status=0
uv run scripts/palette.py --check >/dev/null 2>&1 || status=$?
check '--check passes on the repository' 0 "$status"

mkdir "$tmp/src"
sed -e 's/^color1 = "#EC775F"/color1 = "#EC775E"/' palette/kiln-calm.toml >"$tmp/src/kiln-calm.toml"
status=0
PALETTE_DIR="$tmp/src" uv run scripts/palette.py --check >/dev/null 2>&1 || status=$?
check '--check exits 1 when a colour changes' 1 "$status"

sed -e 's/^color1 = "#EC775F"/color1 = "red"/' palette/kiln-calm.toml >"$tmp/src/kiln-calm.toml"
msg="$(PALETTE_DIR="$tmp/src" PALETTE_OUT="$tmp/bad" uv run scripts/palette.py 2>&1 || true)"
check 'a bad value is named' yes "$([[ $msg == *color1* ]] && echo yes || echo no)"

status=0
PALETTE_DIR="$tmp/src" uv run scripts/palette.py >/dev/null 2>&1 || status=$?
check 'PALETTE_DIR without PALETTE_OUT refuses to write' 1 "$status"

# The gate catches a hand-edited generated file.
check '--check passes on the scratch output' 0 "$(PALETTE_OUT="$out" uv run scripts/palette.py --check >/dev/null 2>&1 && echo 0 || echo 1)"
sed -e 's/#C3B2D8/#C3B2D9/' "$lua" >"$lua.new" && mv "$lua.new" "$lua"
status=0
PALETTE_OUT="$out" uv run scripts/palette.py --check >/dev/null 2>&1 || status=$?
check '--check exits 1 on a hand-edited generated file' 1 "$status"

finish
