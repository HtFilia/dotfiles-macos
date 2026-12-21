# dotfiles-macos

Shell, Git, SSH, Neovim, the Rex terminal and Claude Code for one Apple
Silicon Mac, managed with [chezmoi](https://www.chezmoi.io/). Homebrew
installs the packages listed in the [`Brewfile`](Brewfile); chezmoi deploys
the files as copies, never as links into the checkout, and runs the scripts
that install the rest. `chezmoi init` asks no questions, and stops on
anything other than macOS on Apple Silicon.

## Install

1. Install Homebrew with its official installer, from
   [brew.sh](https://brew.sh). The repository expects it in `/opt/homebrew`.

2. Install chezmoi and apply the dotfiles:

   <!-- install:macos -->
   ```sh
   brew install chezmoi
   chezmoi init --apply HtFilia/dotfiles-macos
   ```

   chezmoi clones this repository over HTTPS into `~/.local/share/chezmoi`,
   installs what the Brewfile lists and the Mac lacks
   (`brew bundle --no-upgrade`, which never upgrades or removes a package),
   deploys the files, then installs Rust's stable toolchain, the language
   servers and Treesitter parsers Neovim uses, and the Claude Code plugins.
   It also turns on the gitleaks pre-commit hook in its own checkout.

3. Install Rex, the terminal. It is not in Homebrew: download it from
   [superlogical.com/rex](https://superlogical.com/rex); it updates itself.
   `init.lua` cannot set the following, so set them once in Rex's settings:
   - Settings › Terminal › Keyboard: set "Option key → Left sends Alt" and
     turn on "Show key sequence hints".
   - Settings › Themes › Import Theme → `~/.config/rex/themes/Kiln Calm`,
     then select it as the Dark theme. In the file dialog, ⇧⌘G opens a typed
     path.
   - Settings › Interface › Appearance › Color scheme: Dark.

4. Create the GitHub key and register it:

   ```sh
   ssh-keygen -t ed25519 -f ~/.ssh/github
   gh auth login --git-protocol ssh   # or, when already logged in: gh auth refresh -s admin:public_key
   gh ssh-key add ~/.ssh/github.pub
   ssh -T git@github.com              # checks the key and records GitHub's host key
   ```

   The dotfiles make Git send all GitHub traffic over SSH with this key
   ([Git](docs/GIT.md)). The first apply fetches its public sources (Neovim's
   plugins and Treesitter parsers, the Claude Code plugins) over HTTPS and
   needs no key.

5. Set your Git identity, in `~/.gitconfig` (`git config --global
   user.name …`, `user.email …`) or in `~/.gitconfig.local`
   ([Git](docs/GIT.md#identity-and-authentication)).

## Daily use

| Command | Effect |
|---|---|
| `chezmoi diff` | Show what `apply` would change |
| `chezmoi apply` | Deploy the files, and run the install scripts whose lists changed |
| `chezmoi update` | Pull this repository, then apply |
| `chezmoi re-add FILE` | Copy a file another tool edited in place back into the source |
| `chezmoi edit FILE` | Edit the source of a deployed file |
| `chezmoi cd`, or `dotfiles` | Open a shell in the checkout |
| `brew upgrade`, `rustup update` | Upgrade packages and the Rust toolchain; nothing here upgrades them by itself |
| `just verify` | Check this Mac's tools and files (run from `chezmoi cd`; `just` lists the other recipes) |
| `just outdated` | List the pinned language servers that have a newer release |

Files are deployed as copies, so a tool that rewrites its own file changes
only the deployed copy. `chezmoi diff` then shows the change, and the next
`chezmoi apply` undoes it. To keep it, bring it back into the source and
commit it, for example after a tool edited Rex's config or `:Lazy update`
moved Neovim's plugins:

```sh
chezmoi re-add ~/.config/rex/init.lua
chezmoi re-add ~/.config/nvim/lazy-lock.json
```

Settings for this Mac alone go in [local overrides](docs/LOCAL-OVERRIDES.md),
which chezmoi never writes.

## Packages

To add a package, add a `brew "NAME"` or `cask "NAME"` line to the
[`Brewfile`](Brewfile), in the group it belongs to. The next `chezmoi apply`
runs `brew bundle --no-upgrade` again, which installs only what is missing.
Removing a line uninstalls nothing. Neovim's language servers are pinned in
[`home/.chezmoidata/editor.yaml`](home/.chezmoidata/editor.yaml)
([editors](docs/EDITORS.md)).

## Palette

Kiln Calm is the Mac's dark palette: muted syntax colours of equal weight,
with saturation kept for errors, warnings and the cursor. Its values live in
one file, [`palette/kiln-calm.toml`](palette/kiln-calm.toml), and
[`scripts/palette.py`](scripts/palette.py) generates from it Rex's theme,
Neovim's colours, delta's line backgrounds and the Claude Code status line's
colours. The other terminal tools name the sixteen terminal colours, so they
follow Rex's theme. To change the palette:

1. Edit `palette/<name>.toml`. The `palette/` directory holds exactly one
   palette; its `name` key names the Rex theme.
2. Run `uv run scripts/palette.py` to rewrite the generated files.
   `just check` fails while one of them is out of date.
3. Run `chezmoi apply`, then import `~/.config/rex/themes/<Name>` again in
   Rex (Settings › Themes › Import Theme) and select it as the Dark theme.

A new palette name, or a new file name, writes a new theme file and a new
header in each generated file: delete the old theme from
`home/dot_config/rex/themes/`, and update the names that `tests/palette.sh`
expects.

`uv run scripts/palette-preview.py OUT.html PALETTE.toml…` draws palettes
side by side (a prompt, Neovim, a delta diff and the status line) and checks
their contrast. See [appearance](docs/VISUALS.md).

## Repository map

| Path | Content |
|---|---|
| `home/` | chezmoi's source (named in `.chezmoiroot`): everything deployed into `~` |
| `home/.chezmoi.toml.tmpl` | chezmoi's config: no questions, delta for diffs, Neovim for merges; refuses any machine but an Apple Silicon Mac |
| `home/.chezmoidata/editor.yaml` | Pinned language servers and Treesitter parsers |
| `home/.chezmoitemplates/` | Managed text of the configs merged with a local file (`local-merge`, `managed/`); Claude Code's settings (`claude/`) |
| `home/run_*` | Install scripts: Brewfile, Rust toolchain, editor tools, this repository's Git hooks, Claude Code plugins |
| `home/dot_claude/` | Claude Code: settings merge, git gate hook, status line, rules, skills, tools reference |
| `home/dot_config/rex/` | Rex's `init.lua` and the generated theme |
| `Brewfile` | Homebrew formulae and casks (not deployed) |
| `palette/`, `scripts/` | The palette, its generator and its preview; `verify.sh` and `outdated.sh` |
| `justfile`, `.githooks/` | Repository tasks; the gitleaks pre-commit hook |
| `tests/` | `repo.sh`, run by `just check`, and the tests it calls; `install.sh` and `machine.sh`, run by CI |
| `.github/` | The CI workflow; Dependabot, for the GitHub Actions only |
| `docs/` | The guides below, and the design in `docs/superpowers/` |
| `CLAUDE.md`, `.claude/` | Rules and the change skill for Claude Code working in this repository |

## Guides

[Local overrides](docs/LOCAL-OVERRIDES.md) ·
[Shell](docs/SHELL.md) ·
[Tools and aliases](home/dot_claude/dotfiles-tools.md.tmpl) ·
[Git](docs/GIT.md) · [SSH](docs/SSH.md) · [Rex](docs/REX.md) ·
[Neovim](docs/EDITORS.md) · [Runtimes](docs/RUNTIMES.md) ·
[Keybindings](docs/KEYBINDINGS.md) · [Appearance](docs/VISUALS.md) ·
[Supply chain](docs/SUPPLY-CHAIN.md) ·
[Brief for the agent tool](docs/AGENT-TOOL-BRIEF.md)

## Check the repository

```sh
just check   # chezmoi config, ShellCheck, shfmt, gitleaks over the history, templates, palette, key bindings, unit tests
just fmt     # format the shell scripts
```

CI runs on every push and pull request, on GitHub's macOS runners (Apple
Silicon). One job runs `tests/repo.sh`. The other installs from scratch:
`tests/install.sh` runs [install](#install) step 2 on a clone of the tested
commit (the runner has Homebrew), then `tests/machine.sh` runs
`scripts/verify.sh`, which also fails for a missing Treesitter parser or
Claude Code plugin, applies again and expects no change, tries
`chezmoi update`, `chezmoi re-add` and the pre-commit hook, and checks the
shell, the tools reference, the local overrides and the language servers.
`tests/install.sh` (`just test`) changes the machine it runs on, so it
refuses to run outside CI.

MIT licensed.
