# dotfiles-macos

chezmoi dotfiles for one machine: a personal Mac on Apple Silicon. The
source directory is `~/.local/share/chezmoi` and the source root is `home/`
(`.chezmoiroot`), so files at the repository root, such as this one,
`Brewfile`, `palette/`, `docs/` and `.claude/`, are never deployed.
`README.md` and `docs/` explain each part.

- Changes: follow the `dotfiles-change` skill (`.claude/skills/`).
- One machine, no questions: `chezmoi init` prompts for nothing, and
  `home/.chezmoi.toml.tmpl` fails unless `.chezmoi.os` is `darwin` and
  `.chezmoi.arch` is `arm64`. A template exists to merge a machine-local
  override or to read chezmoi data, never to test the OS.
- The repository is public: no secrets, host names or employer details, even
  in templates. gitleaks runs before each commit (`.githooks/pre-commit`) and
  over the whole history in `tests/repo.sh`.
- Every key binding, in any tool, is typable on a French AZERTY keyboard: no
  digit (F-keys excepted) and none of `[ ] { } | \ ~`. Rex position names
  such as `[Digit1]` and `[BracketLeft]` are the one allowed form.
  `tests/repo.sh` lints the bindings.
- Content in English; Conventional Commits (`feat:`, `fix:`, `docs:`,
  `test:`, `refactor:`, `chore:`). A commit written with Claude Code ends
  with the `Co-Authored-By:` trailer that Claude Code supplies for the model
  that actually wrote it, never with another model's name.
- Default branch `main`. Once every CI job passes on a branch, merge it into
  `main`, push, watch CI again, then `chezmoi diff` and `chezmoi apply` (the
  author's standing rule).
- Tests never touch the real `$HOME`. They render templates with
  `chezmoi --source "$root" execute-template`, and deploy into a throwaway
  directory with `deploy` from `tests/lib.sh`.
- Checks: `just check` (`tests/repo.sh`) before each commit; `just verify`
  (`scripts/verify.sh`) on this Mac after an apply. CI runs `tests/repo.sh`,
  and installs from scratch on a macOS runner: `tests/install.sh` runs the
  README's install block, then `tests/machine.sh` checks the machine.
  `tests/install.sh` refuses to run outside CI.
- Python is managed by uv only. The `pip install` and `pip3 install` deny
  rules in Claude Code's settings stay.
- Terminal tools (Starship, fzf, yazi, lazygit, bat's `ansi` theme) name the
  sixteen terminal colours, never hex values. Generated palette files start
  with `Generated from palette/<name>.toml; do not edit.` and are never
  edited by hand: change the palette and run `uv run scripts/palette.py`.
- What the repository must not do: no `brew bundle cleanup`, no uninstall,
  no `defaults write`. Files are deployed as copies, never as symlinks into
  the checkout.
- Mac userland: scripts run with BSD `sed`, `date` and `stat`, so no `sed -i`
  without a suffix argument, no `date -d`, no `stat -c`. A
  `run_onchange_before_*` script may run before Homebrew's bash exists, so it
  is POSIX `sh`.
- Ask the author, and wait for the answer, before: creating a GitHub
  repository or pushing one for the first time; adding an SSH key to GitHub;
  uninstalling anything, Homebrew's `tldr` included; the first
  `chezmoi apply` on a Mac.

## Decisions

The first rows come from the design,
[`docs/superpowers/specs/2026-12-21-dotfiles-macos-design.md`](docs/superpowers/specs/2026-12-21-dotfiles-macos-design.md),
which gives the full reasoning. The choices it marks "(call)" were Claude's,
and the author can overturn any of them.

| Date | Decision | Reason |
|---|---|---|
| 2026-12-21 | A repository of its own for the Mac, derived from the author's Linux dotfiles but standing alone. Files both need (Claude Code setup, Neovim, Git, Starship, zsh aliases) are copied once; the two then diverge, and nobody keeps them in sync. | To avoid case splits and cross-platform tool incompatibilities that would make installing the dotfiles too hard to understand. A single-platform repository reads straight through. |
| 2026-12-21 | chezmoi, cut down to one platform, rather than GNU Stow with a Brewfile, or Nix. | It reuses the Claude Code settings merge, the local overrides and their tests, and deploys copies: symlinks into a checkout are what broke on this Mac, and Nix is a new language to learn. An install easy to understand comes from removing the platform branches, not from changing the tool. |
| 2026-12-21 | No macOS system preferences (`defaults write`: Dock, Finder, key repeat, trackpad…). Nothing the Mac has outside the managed files is uninstalled or changed. | Ruled out by the author when setting the scope. |
| 2026-12-21 | Python is managed by uv: each project gets its own virtualenv with the Python it asks for. Every other language is on its latest stable release: Homebrew's `node`, rustup's `stable`, Homebrew's Go, LLVM, CMake and Ninja. No other version manager is started; those already installed stay installed. Upgrades are `brew upgrade` and `rustup update`. | The author's rule: one current version of each language, with uv handling per-project Python. The author uses none of the other version managers. |
| 2026-12-21 | A new dark palette for the Mac, neither of the Linux palettes, with no light theme and no switching. Its source and generator live in this repository. | The author wants the Mac to have its own palette and to stay dark; the palette belongs to this Mac, so the repository stays self-contained. |
| 2026-12-21 | The palette is Kiln Calm (`palette/kiln-calm.toml`): muted syntax colours, saturation reserved for errors, warnings and the cursor. | The author chose it from UX-designed candidates. It is built for long focus sessions. |
| 2026-12-21 | Git goes over SSH for all GitHub traffic, fetches included (`insteadOf`), with a dedicated `~/.ssh/github` key without a passphrase; gh's `git_protocol` is `ssh`. | The author's choice. Private repositories then fetch without an HTTPS credential. The dedicated key and the absence of a passphrase follow the Linux dotfiles. |
| 2026-12-21 | The install scripts that fetch public sources (Neovim's plugins and parsers, the Claude Code plugins) export `GIT_CONFIG_GLOBAL=/dev/null`, so they fetch over HTTPS; `insteadOf` stays for everything else. | The first apply runs before the GitHub key exists, on a fresh Mac and on CI. |
| 2026-12-21 | Pyrefly, not Pyright: Claude Code enables `pyrefly-lsp@dotfiles` and sets `pyright-lsp@claude-plugins-official` to `false`. | The author's choice: Pyrefly is the Python checker in Neovim and in the rules, so Claude Code reports the same diagnostics. |
| 2026-12-21 | The agent tool, a CLI to run, show and manage several Claude Code agents in Rex, is a separate project, designed later in a fresh Claude Code session. This repository keeps only its brief (`docs/AGENT-TOOL-BRIEF.md`) and drops Rex's "Claude workspace" action. | The tool is a project of its own; the author dislikes the workspace action, which the tool will replace. |
