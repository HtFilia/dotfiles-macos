---
name: dotfiles-change
description: Add, change or remove a tool, alias, package or config file in this chezmoi dotfiles repository for one Mac, end to end — source files, the tools file Claude Code reads, docs, cheat sheets, checks, commit, then merge, CI and apply when asked. Use for any change to what the dotfiles install or configure.
---

# Change the dotfiles

The repository sets up one machine, a Mac on Apple Silicon. There is no
machine to choose and nothing to guard: a template exists to merge a
machine-local override or to read chezmoi data, never to test the OS. The
source root is `home/` (`.chezmoiroot`).

## 1. Source

| Change | Where |
|---|---|
| Homebrew formula or cask | `Brewfile` at the repository root, in the group it belongs to. The next apply runs `brew bundle --no-upgrade`, which installs only what is missing. Never `cleanup`, never an uninstall: removing a line uninstalls nothing |
| Language server or Treesitter parser | `home/.chezmoidata/editor.yaml`, at a pinned version |
| Config file | the matching path under `home/` (`dot_` = `.`, `.tmpl` = template), plus its machine-local override: the tool's own include of a local file if it has one, otherwise the managed text in `home/.chezmoitemplates/managed/` and a wrapper calling `local-merge`. Add its row to `docs/LOCAL-OVERRIDES.md`; `tests/repo.sh` fails without it. A file the tool writes itself (like `~/.gitconfig`) is `create_` or merged by a `modify_` script, never plainly managed |
| Alias or shell helper | `home/dot_zshrc.tmpl`; the `PATH` order is in `home/dot_config/zsh/path.zsh`. Aliases that replace standard commands stay off when `CLAUDECODE=1` |
| Rex key or action | `home/dot_config/rex/init.lua`; machine-only additions go in `~/.config/rex/local.lua` |
| Colours | `palette/`: change the palette's values, then `uv run scripts/palette.py`. Its output (`home/dot_config/rex/themes/<Name>`, `home/dot_config/nvim/lua/palette.lua`, `home/dot_config/git/delta-palette`, `home/dot_claude/statusline-palette.sh`) is never edited by hand. Starship, fzf, yazi, lazygit, navi and bat name the sixteen terminal colours (`magenta`, `bright-black`…), never a hex value; `tests/repo.sh` refuses a hex value that is not in the palette |
| Claude Code | settings, hooks and plugins in `home/.chezmoitemplates/claude/`; the hook, status line, rules and skills in `home/dot_claude/` |
| Explanation | `docs/`: the guide that covers the part being changed |

The repository is public: no secrets, host names or employer details, even
in templates.

Key bindings, in any tool: typable on a French AZERTY keyboard, so no digit
(F-keys excepted) and none of `[ ] { } | \ ~`; in Rex, position names such
as `[Digit1]` are the allowed form. Check a new tool's default bindings too
and rebind the ones that break the rule.

Scripts run with BSD `sed`, `date` and `stat` (no `sed -i` without a suffix,
no `date -d`, no `stat -c`), and `run_onchange_before_*` scripts are POSIX
`sh`.

## 2. Everything that describes the change

Three places, no more:

- The source itself (step 1). The comments in the `Brewfile` and in
  `editor.yaml` are the documentation of what they list.
- `home/dot_claude/dotfiles-tools.md.tmpl`: the one reference for tools,
  aliases and helpers, read by Claude Code and linked from the README. It
  names every alias and helper that `~/.zshrc` defines.
- The guide in `docs/` that explains the part, only when the change alters
  what it says (`SHELL.md`, `GIT.md`, `REX.md`, `VISUALS.md`, `EDITORS.md`,
  `KEYBINDINGS.md`, …).

Touch the README only when the install steps change, and a navi cheat sheet
(`home/dot_local/share/navi/cheats/dotfiles/*.cheat`) only for a command
worth recalling with Ctrl+G. Extend `tests/` when the change adds behaviour.

## 3. Check

```sh
just diff    # only the expected files change on this Mac
just check   # chezmoi config, ShellCheck, shfmt, gitleaks over the history, templates, palette, key bindings, unit tests
```

Tests render templates with `chezmoi --source "$root" execute-template` and
deploy into a throwaway directory (`deploy` in `tests/lib.sh`), never into
the real `$HOME`.

## 4. Commit and ship

- Branch per change, Conventional Commits (`feat:`, `fix:`, `docs:`,
  `test:`, …).
- Push the branch and watch CI with `gh run watch`; once every job passes,
  merge into `main`, push, and watch CI on `main` (the author's standing
  rule, no need to ask).
- Then `chezmoi apply` on the Mac, and `just verify`. The apply rewrites
  files in `~` without backups, so show `chezmoi diff` first.
- Give the user any manual step that remains: import the Rex theme again
  after a palette change, reload Rex's config (`ctrl+a` then `r`), open a new
  shell (`reload`), `tldr --update`, …
