# Neovim

Neovim is the only editor the repository configures, and `$EDITOR`. It also
resolves merges: `git mergetool` and `chezmoi merge` open `nvim -d`.

## LazyVim

The single profile uses a pinned LazyVim distribution and the lazy.nvim
manager. `lazy-lock.json` records the plugin graph. On first start,
`init.lua` clones lazy.nvim and LazyVim at their pinned commits, then
lazy.nvim installs every other plugin at its locked commit. A drifted
lazy.nvim checkout is refused; review its local changes and restore the
pinned commit deliberately. Plugins come from GitHub. The first apply
fetches them over HTTPS and needs no key (see below); `:Lazy update` and any
later clone go over SSH, as Git sends GitHub there, so they need the
[GitHub key](SSH.md#github-key).

`chezmoi apply` restores the lock whenever it changes. lazy.nvim rewrites
`lazy-lock.json` from the checked-out commits each time it installs a missing
plugin, so the apply starts Neovim once to install what is missing, writes
the repository's lock back, then runs `:Lazy restore`. `just verify` fails
and names the plugins that are not at their locked commit.

`:Lazy restore` returns to the lock. `:Lazy update` changes the plugins and the
deployed `lazy-lock.json`; `chezmoi diff` then shows the new lock, and
`chezmoi re-add ~/.config/nvim/lazy-lock.json` brings it into the repository
after review.

The colours are Kiln Calm, drawn by `mini.base16` from `lua/palette.lua`,
which the palette generator writes ([appearance](VISUALS.md)).
Options for this Mac go in `lua/config/local.lua` and extra plugins in
`lua/plugins/local.lua` ([local overrides](LOCAL-OVERRIDES.md)).

## Language servers

Mason is disabled. `chezmoi apply` installs the servers with the tools the
Mac already has, at the versions pinned under `editor` in
[`editor.yaml`](../home/.chezmoidata/editor.yaml), and Neovim starts a
server only where its binary is on PATH:

| Language | Server | Installed by |
|---|---|---|
| Python | Pyrefly (types, navigation), Ruff (lint, format) | `uv tool install` |
| Shell | bash-language-server, with ShellCheck and shfmt | `npm` into `~/.local` |
| TypeScript, JavaScript | typescript-language-server with TypeScript 6 | `npm` into `~/.local` |
| Rust | rust-analyzer | `rustup component add` |
| C, C++ | clangd | Apple's Command Line Tools (Homebrew's `llvm` has one too, last on `PATH`) |

The script that installs them is `run_onchange_after_45-editor-tools`; it
runs again whenever the list or `lazy-lock.json` changes. To change a version, edit the list and
run `chezmoi apply`. Lua and Go servers (`lua-language-server`, `gopls`)
start too when you install them yourself. `<leader>cl` shows the servers
attached to a buffer.

The same script builds the Treesitter parsers listed there with Homebrew's
`tree-sitter-cli`, at the revisions the locked nvim-treesitter names.
Neovim bundles the C, Lua, Markdown and Vim parsers. The script fetches the
plugins and parsers over HTTPS, so it needs no GitHub key. A failed step
(no network, no compiler) does not stop the apply, and the editor stays
usable: a warning names the step that failed (`Lazy! restore` or the
parsers), the log under `$TMPDIR` that holds its output, and what to run in
Neovim once the cause is fixed. chezmoi counts the script as run, so the next
apply does not retry it. `just verify` fails for each parser that is
missing.

`tests/editor.sh --source`, part of `just check`, checks that Neovim reads
the generated palette. Run without `--source` on an installed Mac, it also
checks that each language server attaches to a file of its language.
