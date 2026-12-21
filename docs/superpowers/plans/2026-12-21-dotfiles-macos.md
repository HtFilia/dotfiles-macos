# dotfiles-macos Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A public chezmoi repository, `HtFilia/dotfiles-macos`, that installs the author's shell, Git, Neovim, Rex and Claude Code setup on one Apple Silicon Mac, with no platform branches.

**Architecture:** A port of `HtFilia/dotfiles`, with every `osid`/`profile`/`context`/`gaming` branch resolved for one personal Mac. Packages come from a plain `Brewfile`. A new dark palette lives in one source file, and a generator in the repository writes each tool's colour file from it. Tests are bash scripts against a throwaway `HOME`. CI installs from scratch on a GitHub macOS runner.

**Tech Stack:**
- chezmoi (templates, `modify_`/`create_`/`run_onchange_` scripts)
- Homebrew (`brew bundle`)
- zsh; bash tests, plus `sh` for the first-run script
- Node (the Claude settings merge), Python through `uv run` (palette generator, git-gate hook)
- Lua (Rex `init.lua`), GitHub Actions

**Spec:** `docs/superpowers/specs/2026-12-21-dotfiles-macos-design.md`. Read it before any task. This plan argues from it.

**Source to port:** the plan calls `HtFilia/dotfiles` "Linux repo". It is cloned at `/private/tmp/claude-501/s/191776365933/scratchpad/dotfiles-src`; re-clone it with `git clone https://github.com/HtFilia/dotfiles.git` if that directory is gone. "Port X" means: copy the file, resolve every `osid` branch as the Fedora perso workstation, then remove what the spec's Non-goals list (Kitty, tmux, Plasma, Podman, VS Code, systemd, notify-send, fastfetch greeting, Debian).

## Global Constraints

**Repository and platform**
- One machine: `.chezmoi.os == "darwin"`, `.chezmoi.arch == "arm64"`. `chezmoi init` asks no questions.
- A template exists to merge a machine-local override or read chezmoi data, **never to test the OS**.
- Source dir `~/.local/share/chezmoi`; source root `home/` (`.chezmoiroot`, already present). Default branch `main`. Once every CI job passes, merge to `main`, push, watch CI again, then `chezmoi diff` and `chezmoi apply` (the author's standing rule; from Task 13 on).
- **Never run `chezmoi apply`, `chezmoi init` or `just apply` against the real `$HOME` before Task 13.**
  - Tests render with `chezmoi --source "$root" execute-template`.
  - To deploy, tests use `chezmoi --source "$root" --destination "$tmp" --config "$tmp/chezmoi.toml" apply --exclude scripts` against a throwaway directory.

**Rules carried over from the Linux repo**
- Public repository: no secrets, host names or employer details, even in templates.
- Every bound key, in any tool, is typable on a French AZERTY keyboard: no digit (F-keys excepted) and none of `[ ] { } | \ ~`. Rex position names such as `[Digit1]` and `[BracketLeft]` are the one allowed form.
- English content; Conventional Commits (`feat:`, `fix:`, `docs:`, `test:`, `refactor:`, `chore:`). Every commit ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Python is managed by uv only. The `pip install` / `pip3 install` deny rules stay.
- Terminal tools (Starship, fzf, yazi, lazygit, bat `ansi`) name the sixteen terminal colours, never hex.
- Generated palette files start with `Generated from palette/<name>.toml; do not edit.` and are never edited by hand.

**What the repository must not do**
- No `brew bundle cleanup`, no uninstall, no `defaults write`.
- Files are deployed as copies, never as symlinks into the checkout.

**Mac userland**
- Scripts run with BSD `sed`, `date` and `stat`: no `sed -i` without a suffix argument, no `date -d`, no `stat -c`.
- `run_onchange_before_*` scripts may run before Homebrew's bash exists, so they are POSIX `sh`.

**Ask the author first, and wait for the answer, before:**
- creating the GitHub repository, and the first push;
- adding an SSH key to GitHub;
- uninstalling Homebrew's `tldr`;
- the first `chezmoi apply`.

## Review Focus

1. **macOS config locations.**
   - lazygit, navi and tealdeer read `~/Library/Application Support/…` on macOS unless told otherwise. A managed `~/.config/<tool>` file that nothing reads looks deployed but does nothing.
   - Expected: each tool reports the managed path.
   - Pinned by `tests/overrides.sh` "reads ~/.config" checks (Task 8).
2. **First apply on a fresh Mac.**
   - The brew script may run under `/bin/sh` with `/opt/homebrew/bin` missing from `PATH`, and before Homebrew's bash is installed.
   - Expected: the README commands alone finish the install.
   - Pinned by `shellcheck --shell=sh` and a "finds brew off PATH" test (Task 2), plus the CI install (Task 12).
3. **What the author already set in `~/.claude/settings.json`.**
   - The current file holds model, effort, `modelSettings`, `tui`, `skipDangerousModePermissionPrompt`, Rex's `SessionStart` hook and `enabledPlugins`.
   - Expected: everything stays, except that `pyright-lsp` becomes `false`.
   - Pinned by a fixture copied from that shape (Task 10).
4. **A broken or missing `~/.config/rex/local.lua`.**
   - Expected: when the file is missing, nothing is said. When it fails, a warning is printed and every managed binding still loads.
   - Pinned by a luajit harness with a stub `rex` table (Task 9).
5. **Homebrew name collisions on a Mac that already has packages.**
   - `tldr` vs `tealdeer`; `node` vs keg-only `node@24`; Homebrew `rust` vs rustup's proxies.
   - Expected: `brew bundle` links everything, and `cargo`/`rustc` resolve to rustup's.
   - Pinned by `tests/brewfile.sh` (Task 2) and the `PATH` order test (Task 5).

---

### Task 1: Repository foundation

**Files:**
- Create: `LICENSE` (MIT, "Lucas Lebihan", 2026), `.editorconfig`, `.gitattributes`, `.gitignore`, `.gitleaks.toml`, `.githooks/pre-commit`. Port these from the Linux repo; `.gitignore` drops the Kitty/VS Code/fastfetch/tmux entries.
- Create: `home/.chezmoi.toml.tmpl`, `home/.chezmoiignore` (empty, with a header comment), `justfile`, `tests/repo.sh`, `tests/lib.sh`.
- Create: `home/run_onchange_after_70-repository-hooks.sh.tmpl`, ported unchanged.
- Commit as well: `docs/superpowers/specs/…`, `docs/superpowers/plans/…`, `.chezmoiroot`.

**Interfaces:**
- Produces:
  - `tests/lib.sh`, sourced by every test. It defines `check LABEL EXPECTED ACTUAL` (prints `ok - LABEL` or `FAIL - …`, counts failures), `step TITLE`, `finish` (exits 1 if any check failed), and `root` (the repository root).
  - `tests/repo.sh`: each later task appends one `step` block to it.
  - `justfile` recipes: `check` (`tests/repo.sh`), `fmt`, `diff`, `apply`, `verify`, `outdated`, `test`.

- [ ] **Step 1: `git init -b main` in `~/.local/share/chezmoi`. Write `tests/lib.sh` and a `tests/repo.sh` whose first step is "chezmoi config template".**
  - Render `home/.chezmoi.toml.tmpl` with `chezmoi --source "$root" execute-template --init --override-data '{"chezmoi":{"os":"darwin","arch":"arm64"}}'`.
    - `check` that the output contains `command = "delta"`.
    - `check` that it contains `command = "nvim"`.
  - Render again with `{"chezmoi":{"os":"linux","arch":"amd64"}}`.
    - `check` that it exits non-zero.
    - `check` that stderr contains `this repository installs one Apple Silicon Mac`.
- [ ] **Step 2: Run `bash tests/repo.sh`.** Expected: FAIL, because the template is missing.
- [ ] **Step 3: Write `home/.chezmoi.toml.tmpl`.**
  - It calls `fail "this repository installs one Apple Silicon Mac (darwin/arm64)"` unless the OS and architecture match.
  - Then it emits `[diff]` with `command = "delta"` and `args = ["--paging", "never"]`, and `[merge]` with `command = "nvim"` and `args = ["-d"]`.
  - No `[data]`, no prompt.
- [ ] **Step 4: Extend `tests/repo.sh`.**
  - Add steps for: `actionlint` (skipped when `.github/workflows` is empty); `gitleaks git --redact --no-banner`; `shellcheck` and `shfmt -d` on `tests scripts .githooks`; `shellcheck` on every rendered `home/run_*.tmpl`. Scripts with a `#!/bin/sh` shebang are checked with `--shell=sh`, all others with `--shell=bash`.
  - Port the step "The repository stands alone" from the Linux repo.
  - Write the `justfile`, ported. `test` runs `tests/install.sh` (Task 12), and `test-all` is dropped.
- [ ] **Step 5: Run `bash tests/repo.sh`.** Expected: every line is `ok`, and the exit status is 0.
- [ ] **Step 6: Commit.** `chore: repository foundation, chezmoi config for one Apple Silicon Mac`. Stage the spec, the plan and `.chezmoiroot` too.

### Task 2: Packages (Brewfile)

**Files:**
- Create: `Brewfile` at the repository root (not deployed).
- Create: `home/run_onchange_before_10-brew.sh.tmpl` (POSIX `sh`).
- Create: `tests/brewfile.sh`.
- Modify: `tests/repo.sh` (add the step "Brewfile").

**Interfaces:**
- Produces:
  - `Brewfile`, read by `brew bundle`.
  - The rendered script carries the line `# Brewfile sha256: <hash>` (from `{{ include "../Brewfile" | sha256sum }}`; the builder confirms the path syntax against `.chezmoiroot`), so editing the Brewfile reruns it.

- [ ] **Step 1: Write `tests/brewfile.sh`.**
  - Check `brew bundle list --all --file="$root/Brewfile"` exits 0.
  - Check that the listed names include each of:
    - shell and Git: `zsh zsh-autosuggestions zsh-syntax-highlighting chezmoi git bash gh`;
    - core tools: `neovim starship lazygit fzf ripgrep fd bat eza zoxide git-delta difftastic jq yq just htop`;
    - runtimes and helpers: `uv rustup node go cmake ninja llvm luajit`;
    - lint and release tools: `shellcheck shfmt gitleaks actionlint`;
    - terminal utilities: `tealdeer navi yazi poppler ffmpeg tree-sitter-cli procs gping hyperfine dust`;
    - casks: `claude-code font-fira-code-nerd-font font-jetbrains-mono font-jetbrains-mono-nerd-font`.
  - Check that none of `tldr node@24 rust tmux kitty podman fastfetch atuin direnv` is listed.
  - Render the script, then:
    - check `shellcheck --shell=sh` passes;
    - check it contains `Brewfile sha256: $(shasum -a 256 Brewfile | cut -d' ' -f1)`.
  - **"Finds brew off PATH":** run the rendered script with `PATH=/usr/bin:/bin`, against a stub `brew` placed at a path the script is told about through `DOTFILES_BREW` (default `/opt/homebrew/bin/brew`). Check that the stub was called with `bundle --no-upgrade --file=`.
- [ ] **Step 2: Run `bash tests/brewfile.sh`.** Expected: FAIL, because the files are missing.
- [ ] **Step 3: Write `Brewfile` with exactly the names above.**
  - Group them with one comment per group, saying why each group is there.
  - Note: `node` = latest Node; `rustup` provides Rust; `luajit` = Lua 5.1 for checking `init.lua`; `llvm` = clangd + lldb.
- [ ] **Step 4: Write `run_onchange_before_10-brew.sh.tmpl`.**
  - Shebang `#!/bin/sh` and `set -eu`.
  - It sets `brew="${DOTFILES_BREW:-/opt/homebrew/bin/brew}"`, then runs `"$brew" bundle --no-upgrade --file="{{ .chezmoi.sourceDir }}/../Brewfile"`.
  - It prints what it does first. It never calls `cleanup`.
- [ ] **Step 5: Run `bash tests/brewfile.sh && bash tests/repo.sh`.** Expected: all `ok`.
- [ ] **Step 6: Commit.** `feat: Homebrew packages from a Brewfile`.

### Task 3: Palette choice (controller only: needs the author)

**Files:**
- Create: `palette/<name>.toml`, the name chosen by the author.
- Create: `scripts/palette-preview.py`, which builds the preview page.

**Interfaces:**
- Produces: the palette source format, which Task 4 reads.

```toml
name = "<Name>"            # also the Rex theme's name
[ui]      # background, foreground, cursor, cursor_text, selection_background, selection_foreground
[ansi]    # color0 … color15 (normal 0–7, bright 8–15)
[base16]  # base00 … base0F, as used by mini.base16
[diff]    # plus, plus_emph, minus, minus_emph (delta line backgrounds)
```

Every value is `#RRGGBB`, uppercase.

- [ ] **Step 1: Write four candidate palettes as `palette/candidates/<id>.toml`.**
  - All are dark, all are new (neither Dusk nor Alpenglow), and they differ clearly from each other: hue family and contrast.
  - Normal text on the background has a contrast of at least 7:1. Every ANSI colour 1–6 has at least 4.5:1 against the background.
- [ ] **Step 2: `scripts/palette-preview.py` (a uv inline script, `requires-python = ">=3.12"`) writes one self-contained HTML file.** It shows each candidate in four panels:
  - a zsh prompt plus `eza -l` output, in ANSI colours;
  - Python code in Neovim, with the base16 mapping;
  - a delta diff, using the `[diff]` backgrounds;
  - the Claude status line's two lines.
- [ ] **Step 3: Show the page to the author and get a pick.** Publish it as a private artifact, or `rex open` the file. The author picks one, asks for tweaks and names it. Iterate until they approve.
- [ ] **Step 4: Save the approved file as `palette/<name>.toml`, and delete `palette/candidates/`.**
- [ ] **Step 5: Commit.** `feat(palette): <Name>, the Mac's dark palette`.

### Task 4: Palette generator

**Files:**
- Create: `scripts/palette.py` (a uv inline script, standard library only, `tomllib`).
- Create: `tests/palette.sh`.
- Modify: `tests/repo.sh` (add the step "Palette").

**Interfaces:**
- Consumes: `palette/<name>.toml` (Task 3). Exactly one `.toml` file sits directly under `palette/`.
- Produces: `uv run scripts/palette.py [--check]`. It writes, or with `--check` compares and exits 1 on any difference, these four files:
  - `home/dot_config/rex/themes/<Name>`: Ghostty theme format. Lines `palette = N=#RRGGBB` for N = 0–15, then `background`, `foreground`, `cursor-color`, `cursor-text`, `selection-background`, `selection-foreground`.
  - `home/dot_config/nvim/lua/palette.lua`: `return { base00 = "#…", … base0F = "#…" }`.
  - `home/dot_config/git/delta-palette`: a `[delta]` section with `plus-style = syntax "#…"`, `plus-emph-style`, `minus-style` and `minus-emph-style`.
  - `home/dot_claude/statusline-palette.sh`: shell assignments for `lavender text soft muted faint empty teal green sand rose red`. They map to `base0E base05 color7 base04 base03 base02 base0C base0B base0A base0F base08`.

- [ ] **Step 1: Write `tests/palette.sh`.**
  - After `uv run scripts/palette.py`, check that each of the four files exists and starts with the generated-file header.
  - Check that the Rex theme has 16 `palette =` lines.
  - Check that `palette.lua` loads under `luajit` and returns 16 keys.
  - Check that `bash -n` passes on the status-line file.
  - Check that `uv run scripts/palette.py --check` exits 0.
  - Change one colour in a temporary copy of the source (via `PALETTE_DIR=…`), then check that `--check` exits 1.
- [ ] **Step 2: Run it.** Expected: FAIL, because the generator is missing.
- [ ] **Step 3: Implement `scripts/palette.py`.**
  - One function per output: `rex_theme(p) -> str`, `nvim_palette(p) -> str`, `delta_palette(p) -> str`, `statusline_palette(p) -> str`.
  - It validates that every value matches `^#[0-9A-F]{6}$` and fails naming the bad key.
- [ ] **Step 4: Run `uv run scripts/palette.py`, then `bash tests/palette.sh`.** Expected: all `ok`.
- [ ] **Step 5: Add the "Palette" step to `tests/repo.sh`.**
  - It runs `--check`.
  - It ports the Linux check "Hand-written colours belong to the palette". The palette is now the values in `palette/<name>.toml`; there are no tints. It scans `home/.chezmoitemplates/managed/*`, `home/dot_zshrc.tmpl`, `home/dot_config/git/config` and `home/dot_claude/executable_statusline.sh`.
- [ ] **Step 6: Commit.** `feat(palette): generate Rex, Neovim, delta and status line colours`.

### Task 5: Shell

**Files:**
- Create: `home/dot_zshrc.tmpl`, `home/dot_zshenv`, `home/dot_zprofile`.
- Create: `home/.chezmoitemplates/managed/starship.toml`, `home/dot_config/starship.toml.tmpl`.
- Create: `home/.chezmoiexternal.toml` (fzf-tab only, kept only if Homebrew lacks it).
- Create: `tests/shell-functions.sh`, `tests/shell.sh`.
- Modify: `tests/repo.sh` (add the step "zsh").

**Interfaces:**
- Consumes: `local-merge` (Task 8 creates it). Create it here if Task 8 has not run yet; Task 8 owns its tests.
- Produces: `~/.zshrc.settings`, `~/.zshrc.local` and `~/.zshenv.local` hooks; the alias names Task 11's tools reference must list.

- [ ] **Step 1: Port `tests/shell-functions.sh`.** Then write `tests/shell.sh`, which renders `dot_zshrc.tmpl` and `dot_zshenv` into a throwaway `ZDOTDIR` and checks:
  - `zsh -n` passes;
  - no line matches `atuin|direnv|fnm|nvm|pyenv|mise|tmux|kitty|KITTY|dnf|apt|wl-copy|xclip|/proc/`;
  - in `zsh -ic 'print -l $path'`, the order is `~/.local/bin`, `~/.cargo/bin`, `/opt/homebrew/opt/rustup/bin`, then `/opt/homebrew/bin`, and `/opt/homebrew/opt/llvm/bin` (keg-only: clangd, lldb) comes last, after `/usr/bin`, so Apple's `clang` stays the default compiler;
  - `zsh -ic 'bindkey "^R"'` is bound to `fzf-history-widget`;
  - the aliases `brewup brewi brews brewrm brewinfo` exist;
  - `XDG_CONFIG_HOME` is `$HOME/.config` in `zsh -c` (from `.zshenv`).
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Port the files.**
  - `dot_zshrc.tmpl`: port it with the Fedora branches kept (fzf-tab, navi widget, `y` yazi helper). Drop the fastfetch greeting, Kitty and tmux (`tm`), and the `dnf`/`apt` aliases. Add `brewup='brew update && brew upgrade'`, `brewi='brew install'`, `brews='brew search'`, `brewrm='brew uninstall'` and `brewinfo='brew info'`. zsh-autosuggestions and zsh-syntax-highlighting are sourced from `/opt/homebrew/share/…`.
  - `dot_zshenv`: port it and add `XDG_CONFIG_HOME="$HOME/.config"` and the `PATH` order above.
  - `dot_zprofile`: `eval "$(/opt/homebrew/bin/brew shellenv)"`.
  - `managed/starship.toml`: drop the Fedora-only modules (`/proc/loadavg`, VRAM).
  - fzf-tab: if `brew info fzf-tab` fails, keep the Linux external entry unchanged (pinned archive and checksum).
- [ ] **Step 4: Run both tests and `bash tests/repo.sh`.** Expected: all `ok`.
- [ ] **Step 5: Commit.** `feat(shell): zsh, Starship and fzf for the Mac`.

### Task 6: Neovim and language tooling

**Files:**
- Create: `home/dot_config/nvim/**`, ported. `core.lua`'s colorscheme becomes `require("mini.base16").setup({ palette = require("palette"), use_cterm = true })` with `vim.g.colors_name = "<name>"`. The `OptionSet background` switch and `dusk_palette.lua`/`alpenglow_palette.lua` go.
- Create: `home/.chezmoidata/editor.yaml`: the `editor` block of the Linux `packages.yaml`. The lists `uv`, `npm` and `rustup` are flattened to plain lists (no `common`/`workstation` keys), and `parsers` is kept.
- Create: `home/run_once_after_40-rust-toolchain.sh.tmpl`: runs `/opt/homebrew/opt/rustup/bin/rustup default stable` unless the `stable` toolchain exists.
- Create: `home/run_onchange_after_45-editor-tools.sh.tmpl`: ported with the branches flattened. Parsers are installed unconditionally.
- Create: `tests/editor.sh`, ported with its `osid` branch removed.

**Interfaces:**
- Consumes: `home/dot_config/nvim/lua/palette.lua` (Task 4).
- Produces: the `.editor` chezmoi data, used by `scripts/outdated.sh` (Task 12).

- [ ] **Step 1: Port `tests/editor.sh`.** Add a check that `nvim --headless -u NONE --cmd 'set rtp+=…/nvim' '+lua assert(#vim.tbl_keys(require("palette")) == 16)' +qa` exits 0 against the source tree.
- [ ] **Step 2: Render both run scripts with `execute-template`.** `shellcheck` passes, and the rendered `uv` list contains `pyrefly==1.4.1` and `ruff==0.17.5`.
- [ ] **Step 3: Port the files as listed.**
- [ ] **Step 4: Run `bash tests/repo.sh`.** Expected: all `ok`. `tests/editor.sh` itself runs on the deployed machine in Task 12.
- [ ] **Step 5: Commit.** `feat(nvim): LazyVim with the Mac palette, pinned language servers`.

### Task 7: Git and SSH

**Files:**
- Create: `home/dot_config/git/config`, ported with these changes:
  - `[url "git@github.com:"]` sets `insteadOf = https://github.com/` (not `pushInsteadOf`), and its comment says all GitHub traffic goes over SSH;
  - the delta `[include]` is a single `path = delta-palette`;
  - the delta-theme comment goes.
- Create: `home/dot_config/git/attributes`, `ignore` and `difftastic`, ported.
- Create: `home/create_empty_dot_gitconfig`, ported.
- Create: `home/private_dot_ssh/private_config`: the Linux template without its `context` branch (`IdentityFile ~/.ssh/github`). Not a template.
- Create: `tests/git-ssh.sh`.

**Interfaces:**
- Consumes: `home/dot_config/git/delta-palette` (Task 4).

- [ ] **Step 1: Write `tests/git-ssh.sh`.** It deploys into a throwaway destination and checks:
  - `git config -f "$dest/.config/git/config" --get url.git@github.com:.insteadof` = `https://github.com/`;
  - `--get-all include.path` contains `delta-palette`;
  - `ssh -G -F "$dest/.ssh/config" github.com | grep -x 'identityfile ~/.ssh/github'` matches;
  - `identitiesonly yes` is set;
  - the deployed `.ssh/config` has mode `600` (`stat -f %Lp`).
- [ ] **Step 2: Run it.** Expected: FAIL.
- [ ] **Step 3: Port the files.**
- [ ] **Step 4: Run it, then `bash tests/repo.sh`.** Expected: all `ok`.
- [ ] **Step 5: Commit.** `feat(git): Git over SSH with a dedicated GitHub key`.

### Task 8: Command-line tool configs and local overrides

**Files:**
- Create: `home/.chezmoitemplates/local-merge`, ported unchanged.
- Create: managed configs with their wrappers, ported:
  - `ripgrep`, `tealdeer.toml`, `navi.yaml`, `yazi.toml`, `yazi-theme.toml`, `yazi-keymap.toml`;
  - `home/dot_config/lazygit/config.yml`;
  - `home/dot_config/htop/create_private_htoprc`.
- Create: `home/dot_local/share/navi/cheats/dotfiles/*.cheat`, ported. `containers.cheat` is dropped, and the Linux-only entries in `system.cheat` go.
- Modify: `home/dot_zshenv`. Export `TEALDEER_CONFIG_DIR="$HOME/.config/tealdeer"`, plus whatever lazygit and navi need to read `~/.config` (`XDG_CONFIG_HOME` already covers lazygit; navi takes `NAVI_CONFIG`).
- Create: `tests/local-merge.sh`, `tests/overrides.sh` (ported without the tmux, Kitty, VS Code and fastfetch cases), and `docs/LOCAL-OVERRIDES.md` (one row per managed config).
- Modify: `tests/repo.sh`. Port "Every managed config has a machine-local override" and "Local override files cannot be committed", with the `.gitignore` list updated.

- [ ] **Step 1: Port the tests.** Add to `tests/overrides.sh` one "reads ~/.config" check per tool, run with the deployed `HOME`:
  - `lazygit --print-config-dir` = `$HOME/.config/lazygit`;
  - `navi info config-path` = `$HOME/.config/navi/config.yaml`;
  - `tldr --show-paths` names `$HOME/.config/tealdeer/config.toml`;
  - `yazi --debug` names `$HOME/.config/yazi`.
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Port the files and add the environment variables.**
- [ ] **Step 4: Run `bash tests/local-merge.sh && bash tests/repo.sh`.** Expected: all `ok`. `tests/overrides.sh` runs on the deployed machine in Task 12.
- [ ] **Step 5: Commit.** `feat: tool configs with machine-local overrides`.

### Task 9: Rex

**Files:**
- Create: `home/dot_config/rex/init.lua`, starting from the live `~/.config/rex/init.lua`:
  - delete the whole `rex-tour: workspace` block, including its `rex.bind("ctrl+a>shift+c", …)`;
  - delete the `rex_tour` action and `p("shift+t", "rex_tour")`;
  - keep the `rex-tour: safe_resume` block, with its marker comments renamed to plain comments;
  - append `local ok, err = pcall(dofile, HOME .. "/.config/rex/local.lua")`, which prints `rex: local.lua: <err>` only when the file exists and fails.
- Create: `tests/rex.sh`, `tests/rex-stub.lua`.
- Modify: `tests/repo.sh` (add the step "Rex", and extend the AZERTY lint).

**Interfaces:**
- Consumes: `home/dot_config/rex/themes/<Name>` (Task 4), which is deployed as is.

- [ ] **Step 1: Write `tests/rex-stub.lua`.** It defines a global `rex` with `bind`, `mode`, `action`, `set`, and `layout`/`session` tables, all recording their calls. `os.getenv("HOME")` is redirected to a throwaway directory.
- [ ] **Step 2: Write `tests/rex.sh`.** It runs `luajit -e 'dofile("tests/rex-stub.lua")' home/dot_config/rex/init.lua` and checks:
  - it exits 0 with no output when `local.lua` is missing;
  - with a `local.lua` containing `error("boom")`, it exits 0, prints `rex: local.lua:`, and records the same number of `bind` calls as without the file;
  - no bound key equals `ctrl+a>shift+c` or `ctrl+a>shift+t`;
  - `rex.set` was called with `resume.trust.claude.flags.--dangerously-skip-permissions`.
- [ ] **Step 3: Run it.** Expected: FAIL.
- [ ] **Step 4: Write `init.lua` as described.**
- [ ] **Step 5: Extend the AZERTY lint.** Collect the literal keys of `rex.bind("…",` and `p("…",`. Strip the `\[[A-Za-z0-9]+\]` position names, then apply the existing digit and bracket rule.
- [ ] **Step 6: Run `bash tests/rex.sh && bash tests/repo.sh`.** Expected: all `ok`.
- [ ] **Step 7: Commit.** `feat(rex): Rex config without the Claude workspace, with a local override`.

### Task 10: Claude Code

**Files:**
- Create, ported from the Linux repo `home/dot_claude/` and `home/.chezmoitemplates/claude/`:
  - `modify_settings.json.tmpl` with only `settings.json`, `hooks-git.json` and `plugins.json` in `managedTexts`;
  - `merge.js`;
  - `settings.json` without the `systemctl`, `journalctl` and `podman` entries;
  - `hooks-git.json`, `hooks/executable_git-gate.py`, `executable_statusline.sh`;
  - `rules/*`, `skills/new-project`, `skills/plan-milestones`, `create_CLAUDE.md`;
  - the local marketplace under `home/dot_local/share/claude-plugins/`;
  - `run_onchange_after_80-claude-plugins.sh.tmpl`, without its `context` guard.
- Modify: `plugins.json`. Add `"pyright-lsp@claude-plugins-official": false`.
- Modify: `executable_statusline.sh`. Replace the two hex lines and the literal `38;2;124;115;109` with `. "$HOME/.claude/statusline-palette.sh"` and the `faint` value.
- Create: `tests/claude-merge.sh`, `tests/claude-hooks.sh` (git-gate cases only), `tests/claude-statusline.sh`.

**Interfaces:**
- Consumes: `home/dot_claude/statusline-palette.sh` (Task 4).
- Produces: `~/.claude/dotfiles-tools.md`, the deploy target that Task 11 writes.

- [ ] **Step 1: Port the three tests.** Add to `tests/claude-merge.sh` the fixture "the Mac's current settings". It is the JSON object below, merged and then checked:

```json
{"model":"opus","effortLevel":"xhigh","tui":"fullscreen","skipDangerousModePermissionPrompt":true,
 "modelSettings":{"claude-opus-5-5":{"effortLevel":"xhigh"}},
 "enabledPlugins":{"pyright-lsp@claude-plugins-official":true,"superpowers@claude-plugins-official":true},
 "hooks":{"SessionStart":[{"hooks":[{"type":"command","command":"/bin/sh -c 'rex __internal session-start --agent claude --feature-session-naming=false 2>/dev/null || true'","timeout":5}]}]}}
```

  - Check `opus|xhigh|fullscreen|true` from `.model`, `.effortLevel`, `.tui` and `.skipDangerousModePermissionPrompt`.
  - Check that `.hooks.SessionStart[0].hooks[0].command` contains `rex __internal session-start`.
  - Check that `.hooks.PreToolUse[0].hooks[0].command` ends in `git-gate.py`.
  - Check `.enabledPlugins` gives `false|true|true` for pyright-lsp, superpowers and `pyrefly-lsp@dotfiles`.
  - Check that `.permissions.allow` contains no `systemctl`, `journalctl` or `podman` entry.
  - In `tests/claude-statusline.sh`, check that the output contains the `lavender` RGB from `statusline-palette.sh` and no colour outside the palette.
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Port the files with the changes listed.**
- [ ] **Step 4: Run the three tests and `bash tests/repo.sh`.** Expected: all `ok`. Then add their `step` lines and the plugin manifest JSON check to `repo.sh`.
- [ ] **Step 5: Commit.** `feat(claude): managed settings, git gate, status line, Pyrefly`.

### Task 11: Documentation and the agent tool brief

**Files:**
- Create: `README.md`.
  - The install block is marked `<!-- install:macos -->` and ends with `chezmoi init --apply HtFilia/dotfiles-macos`.
  - It contains the spec's install steps 1–5, plus "Rex: Settings › Themes › Import Theme → `~/.config/rex/themes/<Name>`, select it as Dark theme; Settings › Interface › Appearance › Color scheme: Dark".
  - It covers daily use (including `chezmoi re-add` for a file another tool edited, such as `init.lua`), the repository map, and how to change the palette (`palette/<name>.toml`, then `uv run scripts/palette.py`).
- Create: `CLAUDE.md`, ported.
  - It covers one machine, plus all the Global Constraints above.
  - Its Decisions table starts on 2026-12-21. One row per author decision in the spec: separate repository, chezmoi, no macOS preferences, uv for Python and latest stable for the rest, new dark palette with no switching, Git over SSH, Pyrefly, the agent tool as a separate project. Each row says why.
- Create: `.claude/skills/dotfiles-change/SKILL.md`, ported. The machine choice goes, and the table points at `Brewfile`, `palette/` and `docs/`.
- Create: `home/dot_claude/dotfiles-tools.md.tmpl`, rewritten for the Mac. It must name every alias and helper that `~/.zshrc` defines (`tests/machine.sh` enforces this in Task 12).
- Create: `docs/{SHELL,GIT,SSH,EDITORS,RUNTIMES,KEYBINDINGS,VISUALS,SUPPLY-CHAIN,REX}.md`, ported where a Linux guide exists. `REX.md` replaces `TERMINALS.md`, and `RUNTIMES.md` states the uv and latest-stable rule.
- Create: `docs/AGENT-TOOL-BRIEF.md`, with the content listed in the spec's "Brief for the agent tool" section. Nothing more.

- [ ] **Step 1: Write `tests/readme-install.sh`, ported.** The OS argument becomes `macos`, and the expected last line is `chezmoi init --apply HtFilia/dotfiles-macos`. Running `tests/readme-install.sh macos file:///src` prints the block with the URL replaced.
- [ ] **Step 2: Run it.** Expected: FAIL, because there is no README.
- [ ] **Step 3: Write the files.**
- [ ] **Step 4: Run it, then `bash tests/repo.sh`.** Expected: all `ok`. gitleaks and "stands alone" must pass.
- [ ] **Step 5: Commit.** `docs: README, guides, CLAUDE.md and the agent tool brief`.

### Task 12: Verification and CI

**Files:**
- Create: `scripts/verify.sh`, ported with no `answers` block.
  - The command list is the Brewfile's commands plus `pyrefly ruff bash-language-server typescript-language-server rust-analyzer clangd lldb rustup cargo`.
  - It checks that `cargo` resolves under `/opt/homebrew/opt/rustup/bin`.
  - It checks the SSH key path, as in Task 7.
  - When `rex` is on `PATH`: `rex config check` passes, `test -d /Applications/Rex.app` holds, and it reports whether `~/.claude/skills/rex` exists.
  - The Kitty, Plasma, tmux, fontconfig and XDG-dirs checks go.
- Create: `tests/machine.sh`, ported. It runs `verify.sh`, idempotence, `chezmoi update`, `re-add`, the pre-commit refusal, the shell, the tools reference, `overrides.sh` and `editor.sh`.
- Create: `tests/install.sh`. It replaces `container.sh` and runs on a CI runner only. It refuses to run unless `CI=true`. It runs the README block from `tests/readme-install.sh macos "file://$root"` with `--source "$root"`, then `tests/machine.sh`.
- Create: `.github/workflows/ci.yml` with two jobs, both on `macos-latest` (arm64):
  - `check`: Homebrew installs `actionlint gitleaks shellcheck shfmt chezmoi uv luajit jq node`, then `tests/repo.sh`;
  - `install`: `tests/install.sh`.
  - Actions are pinned by SHA, as in the Linux repo.
- Create: `.github/dependabot.yml` (GitHub Actions only), and `scripts/outdated.sh`, ported for the `editor` pins and the fzf-tab external.

- [ ] **Step 1: Run `bash -n` and `shellcheck` on the three scripts.** Run `actionlint` on the workflow. Expected: clean.
- [ ] **Step 2: Locally, run `bash tests/install.sh` without `CI`.** Expected: it exits 1 with `tests/install.sh only runs in CI`, because it would change this Mac.
- [ ] **Step 3: Commit.** `ci: install from scratch on a macOS runner`.

### Task 13: Publish and first install on this Mac (controller only, with the author)

- [ ] **Step 1: Ask the author, then `gh repo create HtFilia/dotfiles-macos --public --source ~/.local/share/chezmoi`.** No push yet.
- [ ] **Step 2: Create the GitHub key.**
  - Run `ssh-keygen -t ed25519 -N '' -f ~/.ssh/github -C dotfiles-macos`.
  - Have the author run `! gh auth refresh -h github.com -s admin:public_key`.
  - Ask the author, then run `gh ssh-key add ~/.ssh/github.pub --title "Mac"` and `gh config set git_protocol ssh`.
  - Run `ssh -T git@github.com -o StrictHostKeyChecking=accept-new`. Expected: `Hi HtFilia!`.
- [ ] **Step 3: Ask the author, then set the remote to `git@github.com:HtFilia/dotfiles-macos.git` and `git push -u origin main`.** Watch CI with `gh run watch`. Fix failures until both jobs pass.
- [ ] **Step 4: Prepare this Mac.**
  - `rm ~/.zshrc ~/.gitconfig ~/.config/starship.toml`, only after checking with `readlink` that each still points into `~/Documents/apps/dotfiles`.
  - Move the `Include …/.colima/ssh_config` line into `~/.ssh/config.local`.
  - Ask the author, then `brew uninstall tldr`.
- [ ] **Step 5: Run `chezmoi init`.** It regenerates `~/.config/chezmoi/chezmoi.toml`. Then run `chezmoi diff --exclude scripts`. Show the author the diff for `~/.config/nvim`, `~/.config/rex/init.lua`, `~/.claude/settings.json` and `~/.ssh/config`. Wait for their approval.
- [ ] **Step 6: Run `chezmoi apply`.** The brew, rust, editor and plugin scripts run. Then run `bash "$(chezmoi source-path)/../scripts/verify.sh"`. Expected: `0 verification failure(s).`
- [ ] **Step 7: Rex.** The author imports the theme and sets Color scheme to Dark (README). Run `rex config reload`, then `rex config check`. Expected: no error.
- [ ] **Step 8: Run `exec zsh` and check by hand.**
  - The prompt shows.
  - Ctrl-R opens fzf.
  - `which cargo` points to rustup's keg.
  - `uv run --python 3.13 python -V` works.
- [ ] **Step 9: Run `chezmoi diff`.** Expected: empty. Report to the author.
