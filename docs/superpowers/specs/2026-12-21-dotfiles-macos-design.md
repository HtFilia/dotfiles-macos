# dotfiles-macos: design

Date: 2026-12-21. Status: approved by the author on 2026-12-21.

Items marked **(call)** were decided by Claude during the design
conversation, not by the author; the author can overturn any of them.

## Intent

A new public repository, `HtFilia/dotfiles-macos`, that installs the
author's environment on **one personal Mac** (Apple Silicon, macOS 27). It is
derived from `HtFilia/dotfiles` (chezmoi; Fedora workstation, Debian
workstation, Debian server) but stands alone.

Why a separate repository: in `HtFilia/dotfiles`, every platform difference
is a branch (`osid`, `profile`, `context`, `gaming`), and the install is
hard to follow because of them. A single-platform repository reads straight
through. The accepted cost: files both repositories need (Claude Code setup,
Neovim, Git, Starship, zsh aliases) are copied once, then the two
repositories diverge. Nobody keeps them in sync.

Why now: on this Mac, `~/.zshrc`, `~/.gitconfig` and
`~/.config/starship.toml` are dangling symlinks into a deleted checkout
(`~/Documents/apps/dotfiles`), so zsh starts with no configuration. Rex's
`~/.config/rex/init.lua`, hand-written on 2026-12-21, is not versioned
anywhere.

## Goals

- One machine and no questions at `chezmoi init`. Installing takes Homebrew
  plus one chezmoi command, plus Rex, which is downloaded from its site.
- **Rex** is the terminal. Its `init.lua` lives in the repository.
- **Claude Code** is part of the base: managed settings (merged three
  ways), the `git-gate` hook, the status line, rules, skills and plugins.
- The house rules of `HtFilia/dotfiles` carry over:
  - The repository is public: no secrets, host names or employer details.
  - Every key binding is typable on a French AZERTY keyboard without the
    digit row and without `[ ] { } | \ ~`.
  - Content is in English, with Conventional Commits.
  - A gitleaks pre-commit hook runs in this repository only.
  - Merge to `main` once CI is green, then `chezmoi diff` and `chezmoi apply`.
- CI installs from scratch on a GitHub-hosted macOS runner, applies again
  and expects no change.

## Non-goals

- **macOS system preferences** (`defaults write`: Dock, Finder, key repeat,
  trackpad, screenshots…). The author ruled these out explicitly.
- Any other platform or machine; no `profile`/`context`/`gaming` answers.
- Keeping this repository in step with `HtFilia/dotfiles`.
- A light theme, or any switching between themes: the Mac stays dark.
- Dusk and Alpenglow: the Mac gets its own new palette (see "Palette").
- Version managers that pick a language version per project, except uv for
  Python (see "Languages").
- **The agent tool.** The author wants a CLI to run several Claude Code
  agents in parallel, on related and on separate tasks, and to show,
  orchestrate and manage them in Rex, including creating and launching
  workflows. It is a separate project. It will be designed in a fresh Claude
  Code session, after this repository exists. This repository leaves it only
  a brief (see "Brief for the agent tool").
- What `HtFilia/dotfiles` has for Linux, KDE or its terminals: Kitty, tmux,
  Plasma colours and session look, Plymouth, the systemd update timer,
  Podman and its Docker hint, GameMode, fontconfig, XDG user dirs,
  `notify-send` notifications, VS Code (not installed on this Mac), the
  fastfetch greeting (Kitty-only) and the Debian baseline.

## Anti-goals (a failure even if it works)

- Platform branches creeping back. A template exists to merge a machine-local
  override or to read chezmoi data, never to test the OS.
- Uninstalling or changing anything the Mac already has outside the managed
  files: no `brew bundle cleanup`, no removal of atuin, direnv, nvm, pyenv,
  fnm, mise and the like. The shell no longer starts them (the author uses
  none of them), but they stay installed.
- Deploying by symlinks into the checkout (what broke).
- Keeping the current "Claude workspace" Rex action (one Claude, one shell).
  The author does not like it, and the agent tool will replace it.

## Constraints

- Hardware and OS: arm64, macOS 27, Homebrew in `/opt/homebrew`. The login
  shell is `/bin/zsh`; Homebrew's zsh is also installed.
- **Rex is not in Homebrew.** It is downloaded from
  superlogical.com/rex and updates itself (Sparkle). Rex sets
  `TERM=xterm-256color`, `COLORTERM=truecolor`, `TERM_PROGRAM=rex`.
- Rex reads `~/.config/rex/init.lua`, or `$REX_CONFIG`. Running
  `rex config check` loads the file and reports problems.
- Two things write into `~/.claude/settings.json`. Claude Code writes its own
  keys (model, effort, `tui`, `enabledPlugins`…). Rex adds a `SessionStart`
  hook (`rex __internal session-start --agent claude …`), which is what
  reports Claude's state to Rex's activity sidebar. The merge must keep
  both.
- Claude Code comes from the Homebrew cask `claude-code`, already installed.
- Today, GitHub access on this Mac is HTTPS: `gh` (keyring, protocol https)
  and Homebrew's `osxkeychain` credential helper. GitHub is not in
  `~/.ssh/known_hosts`. The SSH keys are `id_ed25519` and a VPS key; there is
  no `~/.ssh/github`. gh's token lacks the `admin:public_key` scope needed to
  add a key from the command line.
- The author wants Git over SSH.
- Homebrew already has some runtimes installed: `node` (26) and `node@24`
  (keg-only), `rust` (1.100, linked) and `rustup` (keg-only), plus several
  Pythons pulled in as dependencies. `~/.cargo/bin` does not exist yet.

## Approaches

| | Approach | Trade-off | Verdict |
|---|---|---|---|
| A | **chezmoi, cut down to one platform** | Reuses the Claude settings merge, the local-override mechanism and their tests almost verbatim. Deploys copies, not links. Cost: chezmoi's file naming (`dot_`, `modify_`, `run_onchange_`), which the author already knows. | **Picked by the author.** |
| B | GNU Stow + `Brewfile` + `install.sh` | Most readable: the repository mirrors `$HOME`. But symlinks are what broke here, and the Claude settings merge would have to be rewritten because Claude Code rewrites that file. | Rejected |
| C | Nix (nix-darwin + home-manager) | Declarative and reproducible, but a new language to learn, and Rex and Claude Code would still come from Homebrew or a download. The opposite of an install that is easy to understand. | Rejected |

Picked because the goal (an install easy to understand) comes from removing
the platform branches, not from changing the tool.

## Design

### Repository

- `HtFilia/dotfiles-macos`: public, MIT, default branch `main`. The source
  root is `home/` (`.chezmoiroot`), as in `HtFilia/dotfiles`, so `docs/`,
  `tests/`, `CLAUDE.md` and the like are never deployed.
- **(call)** The working copy is chezmoi's source directory,
  `~/.local/share/chezmoi`, so `chezmoi cd` opens the checkout.
- `home/.chezmoi.toml.tmpl` asks nothing. It fails unless
  `.chezmoi.os == "darwin"` and `.chezmoi.arch == "arm64"`. **(call)** It
  sets `[diff] command = "delta"` and `[merge] command = "nvim", args = ["-d"]`,
  which the Mac's former chezmoi config already used.

### Install (README)

1. Install Homebrew with its official installer.
2. `brew install chezmoi && chezmoi init --apply HtFilia/dotfiles-macos`.
3. Download Rex from superlogical.com/rex. In Rex Settings › Terminal ›
   Keyboard, set "Option key → Left sends Alt" and turn on "Show key
   sequence hints". Import the palette's theme and set the colour scheme to
   Dark (see "Palette"). These are app settings that `init.lua` cannot set.
4. Create the GitHub key and register it, as on Linux:
   `ssh-keygen -t ed25519 -f ~/.ssh/github`, then
   `gh auth login --git-protocol ssh` (or `gh auth refresh -s admin:public_key`
   when already logged in), then `gh ssh-key add ~/.ssh/github.pub`. Check
   with `ssh -T git@github.com`, which also records GitHub's host key.
5. Set the Git identity in `~/.gitconfig` or `~/.gitconfig.local`.

### Packages

- **(call)** A plain `Brewfile` that is not deployed (for example at the
  repository root, outside `home/`). `run_onchange_before_10-brew.sh.tmpl`
  embeds the Brewfile's hash and runs `brew bundle --no-upgrade --file=…`.
  A Brewfile reads as it is, and it replaces the `packages.yaml` → template
  indirection.
- The list is the Fedora personal workstation's (`fedora.common` +
  `fedora.perso` in `HtFilia/dotfiles`), mapped to Homebrew names. Linux,
  KDE, Kitty, tmux, Podman, VS Code and gaming packages are left out. Added:
  the `claude-code` cask and the font casks already in use (Fira Code Nerd
  Font, JetBrains Mono, JetBrains Mono Nerd Font).
- **(call)** tealdeer, as on Linux, with its managed config. Homebrew's
  `tldr` (the C client, on this Mac today) installs the same `bin/tldr`, so
  `brew bundle` would fail. The first install on this Mac replaces it (see
  below); the Brewfile never lists `tldr`.
- Tools that the Linux repository pins in `.chezmoiexternal.toml.tmpl`
  (yazi, actionlint, procs, tealdeer, shfmt…) come from Homebrew here. With
  no pinned binaries left, `.chezmoiexternal` is dropped unless Homebrew
  lacks a tool.
- Language servers and developer tools stay pinned (`uv`, `npm`, `rustup` lists) and are
  installed by the editor-tools script. The Treesitter parsers, which are
  Fedora-only in the Linux repository because of Debian's old
  tree-sitter-cli, are installed here.

### Languages

The author's rule: Python is managed by uv; every other language is on its
latest stable release.

- **Python**: uv only. Each project gets its own uv-managed virtualenv, with
  the Python version the project asks for (`requires-python` or
  `.python-version`); uv downloads that Python itself. Nothing starts pyenv,
  and nothing sets `PYTHONPATH` or a global virtualenv. The Pythons Homebrew
  installs as dependencies of other formulas are left alone. The `pip install`
  deny rule in Claude Code's settings stays.
- **Node**: Homebrew `node` (latest; 26 today, an LTS line), not `node@24`.
  nvm, fnm and mise are not started. The pinned npm language servers install
  with this Node.
- **Rust**: rustup's `stable` toolchain, updated with `rustup update`.
  rustup is keg-only in Homebrew, so its directory and `~/.cargo/bin` go on
  `PATH` ahead of Homebrew's `rust`, which stays installed but shadowed.
  rust-analyzer comes from `rustup component add`, as on Linux.
- **Go, C/C++ (LLVM/clangd), CMake, Ninja**: the Homebrew formulas, which
  track the latest stable release. **(call)** C/C++ debugging uses `lldb`,
  macOS's native debugger, rather than `gdb`, which needs special code-signing
  privileges on macOS.
- Upgrades: `brew upgrade` and `rustup update`; the Brewfile script runs
  `brew bundle --no-upgrade` and never upgrades by itself.

### Shell

- `dot_zshrc.tmpl` is taken from `HtFilia/dotfiles` with every `osid`
  branch resolved for one Mac:
  - Kitty and tmux lines go.
  - navi's Ctrl+G widget stays: navi was Fedora-only and is in the list.
  - `dnf` aliases become `brew` aliases. Their names are left to the
    builder, in the same pattern (`brewup`, `brewi`…).
  - `wl-copy`/`xclip` uses become `pbcopy`/`pbpaste`.
  - No line for atuin, direnv, fnm, nvm, mise or pyenv: Ctrl-R is fzf's
    history search, as on Linux.
  - `PATH` order: `~/.local/bin`, `~/.cargo/bin`, rustup's Homebrew keg,
    then Homebrew (see "Languages").
- `~/.zshrc.settings` and `~/.zshrc.local` stay as the machine-local hooks.
- `~/.zprofile` (currently only `brew shellenv`) is managed.
- Starship: the managed config without its Fedora-only modules
  (`/proc/loadavg`, the VRAM segment). `starship.local.toml` is merged, as
  before.

### Git, SSH, Neovim and the other CLI configs

- Git keeps the same layout:
  - The shared settings are in `~/.config/git/config`.
  - **Git goes over SSH** (the author's choice). **(call)** All GitHub
    traffic, fetches included: `[url "git@github.com:"] insteadOf =
    https://github.com/`, where Linux only has `pushInsteadOf`. Private
    repositories then fetch without an HTTPS credential. gh's
    `git_protocol` is `ssh` (set by `gh auth login --git-protocol ssh`).
    `chezmoi init` still clones over HTTPS, before the Git config is deployed;
    later `chezmoi update` runs use SSH.
  - `~/.gitconfig` belongs to the machine (`create_`).
  - `~/.gitconfig.local` exists already and holds the identity.
  - The attributes and ignore files come along.
  - delta: one theme file, generated from the new palette. There is no
    `delta-theme` switch, and `delta-dusk`/`delta-alpenglow` are not copied.
- Neovim: the same LazyVim config and `lazy-lock.json`. The Dusk and
  Alpenglow palette files are replaced by the new palette's generated Lua
  file, and the light-mode branch goes.
- lazygit, ripgrep, yazi, navi, tealdeer, htop: as in the Linux repository,
  each with its machine-local override (`local-merge` or the tool's own
  include). `docs/LOCAL-OVERRIDES.md` lists them.
- SSH: the managed `~/.ssh/config` is the Linux one without its `context`
  branch: `Include ~/.ssh/config.local` first, then the `github.com` block
  with `IdentityFile ~/.ssh/github` and `IdentitiesOnly yes`. **(call)** A
  dedicated `~/.ssh/github` key, as on Linux, rather than reusing
  `id_ed25519`, whose use on GitHub is unknown. There is no passphrase, per
  the Linux repository's decision. The current file's single line
  (`Include …/.colima/ssh_config`) moves to `~/.ssh/config.local` during the
  first install on this Mac.

### Rex

- `home/dot_config/rex/init.lua` is today's file with these changes:
  - The `claude_workspace` block and its `ctrl+a>shift+c` binding are
    removed.
  - `safe_resume` is kept.
  - **(call)** The `rex_tour` action and its `prefix shift+t` binding are
    removed: `~/rex-tour` no longer exists on this Mac.
  - A tool that edits `init.lua` in place (Rex Tour did) shows up in
    `chezmoi diff`, and the next apply undoes it. The README says to bring
    such a change back with `chezmoi re-add`.
- Machine-local override: **(call)** the end of `init.lua` runs
  `~/.config/rex/local.lua` with `pcall(dofile, …)` when the file exists.
- Colours: every Rex terminal uses the new palette (see "Palette").
- `~/.claude/skills/rex` is written by `rex skill setup` and stays unmanaged.
  `verify.sh` reports whether it exists.

### Palette

The author wants **a new dark palette for macOS**, neither Dusk nor
Alpenglow, and no theme switching.

- **(call)** The palette is designed during the build. The builder shows the
  author three or four candidates as mockups: a terminal with a prompt and
  `ls`, Neovim on code, a delta diff, and the Claude status line. The author
  picks one, tweaks it and names it.
- **(call)** Its values live in one source file in this repository: the
  sixteen terminal colours, background, foreground, cursor and selection,
  plus the few extra shades Neovim and delta need. A small script in the
  repository generates every per-tool file from it:
  - Rex's theme (Lua);
  - the Neovim palette (Lua);
  - delta's line backgrounds;
  - the Claude status line's colours.

  `tests/repo.sh` fails when a generated file does not match the source, and
  keeps the Linux rule that terminal tools never use hex values.
  Unlike `HtFilia/dotfiles`, the generator lives in this repository: the
  palette belongs to this Mac, and the repository stays self-contained.
- Rex: found while planning, and it replaces the spike: Rex imports
  Ghostty and iTerm themes (Settings › Themes › Import Theme) and keeps a
  chosen dark theme. `rex.on` only works in scripts run by `rex do`, not in
  `init.lua`.
  - The generator writes a Ghostty-format theme, deployed to
    `~/.config/rex/themes/<Name>`.
  - The author imports it once, selects it as the Dark theme, and sets
    Settings › Interface › Appearance › Color scheme to Dark (README).
  - After a palette change, the theme is imported again.
- Starship, fzf, yazi, lazygit and bat (`ansi`) keep naming the sixteen
  terminal colours, so they follow Rex's palette.

### Claude Code

Copied from `HtFilia/dotfiles` `home/dot_claude/` and
`home/.chezmoitemplates/claude/`, with the `context == "perso"` parts
always on:

- `modify_settings.json.tmpl` + `merge.js`: the three-way merge, in this
  order: `~/.claude/settings.machine.json` > dotfiles > what Claude Code and
  Rex wrote. The test fixture gains Rex's `SessionStart` hook and must keep
  it.
- `settings.json` (managed part):
  - The same Concise output style, status line and allow/ask/deny lists.
  - Linux-only entries are dropped: `systemctl`, `journalctl`, `podman`.
  - The `chezmoi` and `gh` entries stay.
- `hooks-git.json` + `git-gate.py`. `hooks-desktop.json`, `notify.sh`,
  `hooks-podman.json` and `docker-hint.sh` go. Rex's sidebar already shows
  when Claude is working, waiting or done.
- `statusline.sh`, with its Dusk colours replaced by the new palette's;
  `rules/`, `skills/new-project`, `skills/plan-milestones`,
  `create_CLAUDE.md`, `dotfiles-tools.md.tmpl` (the single tools and aliases
  reference, rewritten for this Mac).
- `plugins.json`, the repository's own marketplace (`pyrefly-lsp`,
  `playwright` pinned) and the plugin-install script.
- **Pyrefly, not Pyright** (the author's choice): `plugins.json` enables
  `pyrefly-lsp@dotfiles` and sets `pyright-lsp@claude-plugins-official` to
  `false`. The merge gives the dotfiles priority over what Claude Code
  wrote, so this turns it off. Other plugins Claude Code enabled
  (`superpowers`) stay.

### Brief for the agent tool

**(call)** `docs/AGENT-TOOL-BRIEF.md` is short. It holds:
- The author's words: several agents in parallel, on related and separate
  tasks; a CLI to show, orchestrate and manage them in Rex; creating and
  launching workflows; the current workspace action is disliked.
- What exists to build on:
  - Rex: its Program Status Protocol (OSC 7501) and activity sidebar,
    `rex.on` events, custom actions with `rex.ui.input`/`rex.ui.pick`, and
    `rex do`.
  - Claude Code: `--worktree`, subagents and workflows, and the Rex
    `SessionStart` hook.

The fresh session may read it or ignore it.

### Checks

- `justfile`: `check`, `diff`, `apply`, `verify`, `fmt`, `outdated`,
  `test`.
- `tests/repo.sh`:
  - ShellCheck, shfmt, gitleaks over the history, actionlint, and rendering
    every template.
  - A syntax check of `init.lua` (`luac -p` or equivalent; CI has no Rex).
  - The AZERTY binding lint, extended to `init.lua`.
  - The local-overrides doc check.
- Unit tests ported: `claude-merge`, `claude-hooks`, `claude-statusline`,
  `local-merge`, `overrides`, `shell-functions`, `editor`.
- `tests/install.sh` replaces the Podman container test:
  - On a GitHub `macos` arm64 runner, it runs the README commands (Rex
    excepted) against the runner's home, then `scripts/verify.sh`.
  - It runs `chezmoi apply` again and expects `chezmoi diff` to be empty.
- `scripts/verify.sh`: the Mac's command list, Rex present and
  `rex config check` passing (locally), the Claude hooks executable.
- Dependabot updates the GitHub Actions. `just outdated` reports the pinned
  language-server versions.

### Documentation

- `README.md`: install, daily use, repository map.
- `CLAUDE.md`: the rules above, plus a fresh Decisions table whose first
  rows cite this document.
- `.claude/skills/dotfiles-change`: adapted for one machine.
- `docs/`: the guides that still apply (SHELL, GIT, SSH, EDITORS, RUNTIMES,
  KEYBINDINGS, VISUALS, LOCAL-OVERRIDES, SUPPLY-CHAIN), plus a REX guide in
  place of TERMINALS.

## First install on this Mac

**(call)** This is done by hand once and not written into the repository,
since a fresh Mac has none of it:

1. Create `~/.ssh/github` and register it on GitHub (install step 4). The
   author runs the gh scope refresh, which opens a browser, and adding the
   key is confirmed with them first.
2. Remove the three dangling symlinks (`~/.zshrc`, `~/.gitconfig`,
   `~/.config/starship.toml`). Move the SSH `Include` line to
   `~/.ssh/config.local`. Uninstall Homebrew's `tldr` (C client) so that
   tealdeer can link; ask the author first.
3. Review `chezmoi diff` with the author before the first `chezmoi apply`:
   `~/.config/nvim` and `~/.config/rex/init.lua` will be replaced.
4. `chezmoi init` regenerates `~/.config/chezmoi/chezmoi.toml`. The old one
   holds keys nothing reads any more.
5. Leave the `*.dotfiles-bak*` and `init.lua.bak-*` files alone.

Ask the author before creating the GitHub repository and before the first
push: both publish something.

## Left to the builder

- The exact Homebrew name for each package, and confirming that each
  formerly pinned tool exists in Homebrew.
- The `brew` alias names; where the `Brewfile` sits.
- The palette source format and the generator's language (stay with what
  the repository already uses: shell, Python through uv, or Lua).
- The details of porting the tests, and the runner image.
