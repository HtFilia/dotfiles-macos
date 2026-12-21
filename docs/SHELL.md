# Zsh startup and customization

macOS's `/bin/zsh` is the login shell; Homebrew's zsh is installed beside
it. Both read the same managed files.

## Startup files

`~/.zshenv` runs for every zsh, including the non-interactive ones that
`ssh host command` starts. It sets `XDG_CONFIG_HOME`, sources
`~/.config/zsh/path.zsh`, points tealdeer, navi and (when
`~/.config/lazygit/config.local.yml` exists) LazyGit at their configs, and
reads `~/.zshenv.local`. It runs no external command and prints nothing.

`~/.config/zsh/path.zsh` holds the `PATH` order, in one place:

1. `~/.local/bin`
2. `~/.cargo/bin`, then rustup's Homebrew directory
   (`/opt/homebrew/opt/rustup/bin`), so rustup's `cargo` and `rustc` win
   over Homebrew's `rust` formula
3. `/opt/homebrew/bin`, `/opt/homebrew/sbin`
4. the system's directories
5. `$GOBIN` (default `~/go/bin`), then Homebrew's LLVM, last, so Apple's
   clang stays the default compiler

`~/.zprofile` runs for login shells. macOS's `/etc/zprofile` (`path_helper`)
and `brew shellenv` both reorder `PATH`, so it runs `brew shellenv`, then
sources `path.zsh` again; entries that `~/.zshenv.local` put before the
managed ones stay first.

`~/.zshrc` reads `~/.zshrc.settings`, adds Homebrew's completions, sets the
editor, pager, locale and history, runs compinit with its permission check,
loads the plugins, starts the integrations of installed tools, defines
aliases and helpers, reads `~/.zshrc.local` and finally loads syntax
highlighting. Every integration is guarded with `command -v`, so a missing
tool never breaks the shell. uv's completion is cached and regenerated when
its executable changes.

No per-project version manager is started: uv manages Python, and every
other language uses the version on `PATH` ([runtimes](RUNTIMES.md)).

## Plugins

zsh-autosuggestions, zsh-syntax-highlighting and fzf-tab come from
Homebrew. `~/.zshrc` sources a plugin only if the file and every parent
directory belong to root or to you and are not writable by others, nor by a
group other than `admin` (Homebrew's Cellar, where the plugin links lead, is
writable by `admin`).

## Customize

Use `~/.zshrc.settings` for inputs needed during setup:

```zsh
export DOTFILES_ENABLE_COMMAND_OVERRIDES=1
```

Replacements that accept the original command's everyday arguments are always
on: `ls`/`tree` → eza, `cat` → bat, `vi`/`vim` → Neovim and `top` → htop; see
the [tools and aliases reference](../home/dot_claude/dotfiles-tools.md.tmpl).
The flag adds those whose arguments differ: `less` → bat, `grep` → rg,
`find` → fd, and `mkdir` → `mkdir -p`. Leave it unset if that causes
friction. `command NAME` or `\NAME` runs the original command, and shell
scripts do not inherit aliases.

Starship and ripgrep settings for this Mac go in
`~/.config/starship.local.toml` and `~/.config/ripgrep/config.local`, merged by
`chezmoi apply` ([local overrides](LOCAL-OVERRIDES.md)). Use
`~/.zshrc.local` for final aliases, environment changes and custom widgets;
syntax highlighting loads after them. Local files execute shell code: keep
them private and review copied content. Variables that non-interactive
commands need belong in `~/.zshenv.local`.

`reload` executes a fresh zsh. Save active command-line work before
reloading. `zshconfig` and `nvimconfig` open their configs.

## Integrations

- **Starship** draws a two-line prompt: user and host (over SSH only), the
  directory and the Git branch and state, then the prompt character, green
  or red after a failure. On the right: background jobs, the last exit
  status, the Python, Node, Rust or Go version of the project, and the
  duration of commands that took two seconds or more.
- **zoxide** provides `z` and `zi`; interactive `cd` is `z`.
- **fzf** supplies the file (Ctrl-t, with a bat preview), directory (Alt-c,
  with a tree preview) and history (Ctrl-r) widgets; Alt-p hides the preview.
- **fzf-tab** turns Tab completion into an fzf list with previews: eza for
  directories, bat for files, `git diff` for `git add`, the command line of a
  process for `kill`. `<` and `>` switch completion groups; both are on the
  key left of W on AZERTY. It loads after compinit and before
  autosuggestions and syntax highlighting, which wrap its widget. Typing `**`
  then Tab still runs fzf's own path completion.
- **navi** opens cheat sheets on Ctrl+G, or completes the command already
  typed. The managed sheets live in `~/.local/share/navi/cheats/dotfiles`;
  `NAVI_PATH` names the cheat directories
  ([local overrides](LOCAL-OVERRIDES.md)).
- **yazi**: `y [DIR]` opens it; quitting with `q` leaves the shell in yazi's
  last directory, `Q` quits without moving. poppler previews PDFs and ffmpeg
  videos.
- `procs`, `gping` and `difft` (see [Git](GIT.md)) have no alias; `ps` and
  `ping` stay the standard ones.

## Claude Code

chezmoi writes `~/.claude/dotfiles-tools.md` on every apply: the tools that
are installed, how they are configured, and the aliases of the interactive
shell. It creates `~/.claude/CLAUDE.md` once, importing that file, and never
overwrites it; personal instructions for Claude go there.

Claude Code copies the aliases of the shell it starts from into the shell that
runs its commands, and sets `CLAUDECODE=1`. With that variable set, `~/.zshrc`
leaves out the aliases that replace standard commands (`ls`, `cat`, `cd`,
`fd`, `grep` and the opt-in ones), so Claude's commands behave as documented
upstream. A `cd` aliased to zoxide jumps to the most-used matching directory
when the path does not exist, and the next command would run there. It also
leaves out the Git shortcuts that commit or push (`gc`, `gcm`, `gca`, `gp`
and `gwip`): Claude Code's git gate checks only commands that start with
`git`, and would not see them.

## History

History is shared between shells, includes timestamps, and ignores commands
beginning with a space. Do not put secrets directly in command arguments.
Ctrl-r searches it with fzf and returns the selected command to the prompt,
so you can edit it before running it.

## Performance

Measure on your machine with `time zsh -lic exit` or a temporary `zprof`
session. The first start generates completions and is slower than the next
ones. Measure Starship's Git status in large repositories before removing
useful prompt information. Completion auditing stays enabled; caching is not
a reason to skip permissions.
