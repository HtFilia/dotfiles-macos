#!/usr/bin/env bash
# Neovim reads the generated palette from the source tree. With --source, only
# that check runs (just check). Without it, Neovim also attaches the language
# servers this machine installs to a file of each language; that half runs on an
# installed machine, after the plugins are present.
set -euo pipefail
# shellcheck source=lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

step 'Neovim palette'
status=0
nvim --headless -u NONE --cmd "set rtp+=$root/home/dot_config/nvim" \
  '+lua assert(#vim.tbl_keys(require("palette")) == 16)' +qa >/dev/null 2>&1 || status=$?
check 'the palette has sixteen colours' 0 "$status"
if [[ "${1:-}" == --source ]]; then
  finish
  exit 0
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# attached FILE: names of the language servers attached to FILE, sorted.
attached() {
  (cd "$work" && nvim --headless "$1" \
    '+lua vim.wait(20000, function() return #vim.lsp.get_clients({ bufnr = 0 }) >= tonumber(vim.env.EXPECTED) end, 200)' \
    '+lua local names = vim.tbl_map(function(c) return c.name end, vim.lsp.get_clients({ bufnr = 0 })); table.sort(names); io.write(table.concat(names, ","))' \
    +qa 2>&1)
}
# expect_servers FILE EXPECTED: the servers attached to FILE are EXPECTED.
expect_servers() {
  local file="$1" expected="$2" actual
  actual="$(EXPECTED="$(tr -cd ',' <<<"$expected," | wc -c)" attached "$file")"
  check "$file: $expected" "$expected" "$actual"
}

step 'Language servers'
printf 'count: int = 1\n' >"$work/sample.py"
printf '#!/usr/bin/env bash\necho hello\n' >"$work/sample.sh"
printf 'const count: number = 1;\n' >"$work/sample.ts"
mkdir -p "$work/src"
printf '[package]\nname = "sample"\nversion = "0.1.0"\nedition = "2021"\n' >"$work/Cargo.toml"
printf 'fn main() {}\n' >"$work/src/main.rs"
printf 'int main() { return 0; }\n' >"$work/sample.cpp"
expect_servers sample.py pyrefly,ruff
expect_servers sample.sh bashls
expect_servers sample.ts ts_ls
expect_servers src/main.rs rust_analyzer
expect_servers sample.cpp clangd

step 'Keys'
# ( and ) reach the mappings under [ and ] (AZERTY has no unshifted bracket).
# LazyVim loads config/keymaps.lua on VeryLazy, which a headless start never
# fires.
remapped="$(nvim --headless \
  '+lua vim.api.nvim_exec_autocmds("User", { pattern = "VeryLazy" })' \
  '+lua vim.keymap.set("n", "[z", function() io.write("prev,") end)' \
  '+lua vim.keymap.set("n", "]z", function() io.write("next") end)' \
  '+lua vim.api.nvim_feedkeys("(z)z", "mx", false)' +qa 2>&1)"
check '( and ) stand in for [ and ]' prev,next "$remapped"

finish
