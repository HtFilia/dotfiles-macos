# Supply chain

Every package comes through a package manager that checks what it
downloads, at a version it or this repository chooses. The one command piped
from `curl` into a shell is Homebrew's own installer, run once by hand from
[brew.sh](https://brew.sh) before anything else.

## Package sources

| Source | What |
|---|---|
| Homebrew (`homebrew/core` formulae and `homebrew/cask` casks) | Everything the [`Brewfile`](../Brewfile) lists, Claude Code and the fonts included. Homebrew checks each download against the SHA256 in its formula or cask; versions follow Homebrew |
| superlogical.com/rex | Rex, downloaded by hand; it updates itself |
| rustup | The stable Rust toolchain and rust-analyzer, checked against rustup's release manifest |
| PyPI (through uv), npm | Neovim's language servers, at the versions pinned in [`editor.yaml`](../home/.chezmoidata/editor.yaml); each registry checks its own package hashes, and the repository pins versions, not hashes |
| GitHub | Neovim's plugins, cloned by Git: over HTTPS from the editor-tools script, over SSH from `:Lazy update`. The Treesitter parsers' sources, downloaded over HTTPS |
| Claude Code's plugin marketplaces | The official plugins the settings enable; the dotfiles' own marketplace is local, in `~/.local/share/claude-plugins` |

The repository downloads no binary itself and adds no Homebrew tap or other
package source. `chezmoi apply` runs `brew bundle --no-upgrade`, which
installs what is missing and never upgrades or removes anything.

## Pins

- Neovim's plugins: `init.lua` pins lazy.nvim and LazyVim to commits and
  refuses a different lazy.nvim checkout; `lazy-lock.json` pins every plugin
  commit, and with it the revision of each Treesitter parser. `mini.base16`,
  which draws the colours, is pinned in `lua/plugins/core.lua`.
- Neovim's language servers: `editor.yaml` pins the uv and npm versions; the
  editor-tools script installs them when the list changes, and
  `just outdated` lists the newer releases.
- CI's GitHub Actions are pinned by commit SHA; Dependabot proposes their
  updates.
- Claude Code's Playwright MCP server runs the exact `@playwright/mcp`
  release named in
  `~/.local/share/claude-plugins/playwright/.claude-plugin/plugin.json`,
  where the official plugin would run `@latest`.

## Secrets

`chezmoi apply` enables `.githooks` in its own checkout (and nowhere else),
so gitleaks scans the staged changes before every commit to this
repository. `tests/repo.sh`, run by `just check`, runs gitleaks over the
whole history. `.gitleaks.toml` extends gitleaks' default rules. Claude
Code's git gate (`~/.claude/hooks/git-gate.py`) also blocks a commit when
gitleaks finds a secret in the uncommitted changes of any repository.
