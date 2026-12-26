# Local overrides

Every setting belongs to one of two layers:

- **Common**: a file in `home/`, identical on every machine this repository is
  applied to.
- **Machine**: a local file that is not in this repository.

chezmoi never creates, changes or deletes a local file. `.gitignore` refuses
them if one is ever copied into the repository. Every config this repository
deploys has a row below; `tests/repo.sh` fails when a new one does not.

There are three ways a local file takes effect:

- **Read by the tool**: the tool includes the local file itself, so a change
  applies the next time it starts.
- **Merged on apply**: the tool cannot read a second file, so `chezmoi apply`
  merges the local file into the deployed config
  (`home/.chezmoitemplates/local-merge`). Run `chezmoi apply` after editing
  it. Keys are merged deeply and the local value wins; a list set locally
  replaces the managed one, except where the table says otherwise. Without a
  local file the managed config is deployed unchanged. With one, the deployed
  file loses the managed comments and key order, and `chezmoi re-add` no
  longer applies to it.
- **The machine's own file**: chezmoi writes it once, or never, and leaves
  every later change alone.

| Tool | Local file | How |
|---|---|---|
| zsh | `~/.zshrc.settings` (read before the integrations in `~/.zshrc`), `~/.zshrc.local` (read last) | Read by the tool |
| zsh (every shell) | `~/.zshenv.local`, near the end of `~/.zshenv` | Read by the tool |
| zsh (login shells) | `~/.zshenv.local`: entries it puts before the managed `PATH` ones stay first in `~/.zprofile` | Read by the tool |
| zsh (`~/.config/zsh`) | `~/.zshenv.local`: `PATH` order is set in `~/.config/zsh/path.zsh` | Read by the tool |
| Git | `~/.gitconfig.local`, included at the end of `~/.config/git/config`; `~/.gitconfig`, read after both, where `git config --global` writes | Read by the tool; `~/.gitconfig` is the machine's own file |
| SSH | `~/.ssh/config.local`, included at the top of `~/.ssh/config`: the first value wins | Read by the tool |
| Neovim | `~/.config/nvim/lua/plugins/local.lua`, `~/.config/nvim/lua/config/local.lua` | Read by the tool |
| Rex | `~/.config/rex/local.lua`, loaded last by `init.lua` with `pcall(dofile, …)`: an error prints `rex: local.lua: …` and the rest of the config still loads. The theme under `~/.config/rex/themes` is generated from the palette and has no local file | Read by the tool |
| LazyGit | `~/.config/lazygit/config.local.yml`, through `LG_CONFIG_FILE` | Read by the tool, from a shell started after the file exists |
| Starship | `~/.config/starship.local.toml` | Merged on apply |
| ripgrep | `~/.config/ripgrep/config.local`: its flags follow the managed ones | Merged on apply |
| yazi | `~/.config/yazi/yazi.local.toml`, `theme.local.toml`, `keymap.local.toml`: local keymaps come before the managed ones | Merged on apply |
| navi | `~/.config/navi/config.local.yaml`; `NAVI_PATH` (set in `~/.zshenv`) replaces navi's default cheat directory, so cheats from `navi repo add` do not show: add directories with `export NAVI_PATH="$NAVI_PATH:DIR"` in `~/.zshenv.local` (`:` separates paths) | Merged on apply; `NAVI_PATH` read by the tool |
| tealdeer | `~/.config/tealdeer/config.local.toml` | Merged on apply |
| htop | `~/.config/htop/htoprc` itself | The machine's own file: deployed once |
| btop | `~/.config/btop/btop.conf` itself; theme under `~/.config/btop/themes/kiln-calm.theme` is generated from the palette | The machine's own file: deployed once |
| fastfetch | `~/.config/fastfetch/config.local.jsonc` | Merged on apply on top of the generated `kiln-calm.jsonc` |
| glow | `~/.config/glow/glow.local.yml`; style `~/.config/glow/kiln-calm.json` is generated from the palette | Merged on apply |
| Claude Code | `~/.claude/settings.machine.json` (Claude Code owns `settings.local.json`); `~/.claude/push-allowed`, the `OWNER/REPO` globs the git gate lets a push through (without it, every push asks); `~/.claude/CLAUDE.md` is the machine's own file | Merged on apply: its keys win, its lists are added to the dotfiles' lists, and keys Claude Code writes itself stay. A list the dotfiles set (a permission rule list, a hook event's list) is replaced on apply, so a rule Claude Code adds there is dropped: put machine additions in `settings.machine.json` |

`tests/overrides.sh` checks the rows on the deployed machine (`--files` runs
the checks that need no installed tool), and `tests/local-merge.sh` checks
each merged config.

## Examples

### Git: a work identity for work repositories

`~/.gitconfig.local`:

```ini
[user]
    name = Your Name
    email = you@personal.example
[includeIf "gitdir:~/code/work/"]
    path = ~/.gitconfig.work
```

`~/.gitconfig.work` then holds the work `user.email` and any signing key.

### SSH: a second GitHub account

The managed config sends `github.com` to the dedicated GitHub key. For another
account on the same machine, add an alias in `~/.ssh/config.local`:

```sshconfig
Host github-other
    HostName github.com
    User git
    IdentityFile ~/.ssh/github_other
    IdentitiesOnly yes
```

Clone with `git clone github-other:OWNER/REPO.git`.

### Starship: one module for this machine

`~/.config/starship.local.toml`, then `chezmoi apply`:

```toml
[hostname]
ssh_only = false
```

### tealdeer: pages in a pager

`~/.config/tealdeer/config.local.toml`, then `chezmoi apply`:

```toml
[display]
use_pager = true
```

### Neovim: a plugin for this machine only

`~/.config/nvim/lua/plugins/local.lua`:

```lua
return {
  { "folke/zen-mode.nvim", cmd = "ZenMode" },
}
```

A plugin added this way is not in the managed `lazy-lock.json`; leave the lock
file's changes out of `chezmoi re-add`. Options go in `lua/config/local.lua`,
for example `vim.opt.colorcolumn = "100"`.

### zsh: an environment variable

`~/.zshrc.settings` runs before the integrations, `~/.zshrc.local` after them:

```zsh
# ~/.zshrc.settings
export DOTFILES_ENABLE_COMMAND_OVERRIDES=1

# ~/.zshrc.local
export PROJECTS="$HOME/code"
```

Variables needed by non-interactive commands, such as `ssh host cmd`, belong
in `~/.zshenv.local`.

## Rules

- Never put a secret in this repository, even in a template: it is public, and
  history keeps everything.
- Keep tokens in the macOS Keychain and read them when needed, for example
  `security find-generic-password -s github -a work -w`.
- No employer information in the repository: no host names, domains, proxies,
  internal repositories or internal tools. Everything specific lives in the
  local files above.
