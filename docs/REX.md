# Rex

Rex is the terminal, and its own multiplexer: sessions hold windows (tabs),
which hold blocks (panes). It is not in
Homebrew: download it from [superlogical.com/rex](https://superlogical.com/rex);
it updates itself. In its terminals Rex sets `TERM=xterm-256color`,
`COLORTERM=truecolor` and `TERM_PROGRAM=rex`, and the `rex` command controls
it from the shell (`rex --help`).

## Configuration

Rex reads `~/.config/rex/init.lua` (or the file `$REX_CONFIG` names), which
chezmoi deploys from `home/dot_config/rex/init.lua`. `rex config check FILE`
loads a file and reports problems; the prefix then `r` reloads the running
config, and the prefix then `e` opens it in `$EDITOR` in a new tab (the
"Edit Rex Config" action, also in the command palette).

The file keeps Rex's own ⌘ shortcuts, moves those a French AZERTY keyboard
cannot press, and puts everything else behind one prefix, `ctrl+a`. A key
that needs Shift or Option on AZERTY is named by its position on a US
keyboard, such as `[BracketLeft]` for the key that types `^`. The bindings
are listed in [keybindings](KEYBINDINGS.md#rex); `tests/repo.sh` lints them
like every other tool's.

Rex resumes the programs of a session after a restart. `init.lua` lets it
resume Claude Code, but never with `--dangerously-skip-permissions`: that
flag is dropped.

Custom actions also launch `btop`, `yazi`, `glow`, `cbonsai`, `lavat`, `cava`
and `pipes.sh` in a new tab (`ctrl+a` then `d`, `y`, `u`, `t`, `w`, `i` or
`Space`); press `ctrl+a f` afterwards to float any pane over the layout.

These are app settings that `init.lua` cannot set, made once by hand
([install](../README.md#install)):

- Settings › Terminal › Keyboard: "Option key → Left sends Alt", so the left
  Option key is Meta for the shell and the right one still types `~ | { } [ ] \`;
  and "Show key sequence hints", so Rex lists what may follow the prefix.
- Settings › Themes › Import Theme → `~/.config/rex/themes/Kiln Calm`,
  selected as the Dark theme, and Settings › Interface › Appearance › Color
  scheme: Dark. The theme file is generated from the palette
  ([appearance](VISUALS.md#rex)) and has no local file; import it again
  after a palette change.

## Changes made in place

The deployed `init.lua` is a copy. A tool that edits it in place shows up in
`chezmoi diff`, and the next `chezmoi apply` undoes the edit. To keep it,
bring it back into the source, then review and commit it:

```sh
chezmoi re-add ~/.config/rex/init.lua
```

Settings for this Mac alone go in `~/.config/rex/local.lua`, which chezmoi
never writes and `.gitignore` keeps out of the repository
([local overrides](LOCAL-OVERRIDES.md)). `init.lua` loads it last, with
`pcall(dofile, …)`, when it exists: an error in it prints
`rex: local.lua: …` and the rest of the config still loads.

```lua
-- ~/.config/rex/local.lua
rex.bind("ctrl+a>shift+y", "client.tab.new")
```

## Claude Code

Rex adds a `SessionStart` hook to `~/.claude/settings.json`
(`rex __internal session-start --agent claude …`). It reports Claude Code's
state (working, waiting, done) to Rex's activity sidebar, which `⇧⌘;`
opens. The dotfiles merge that file on every apply and keep the hook.

`~/.claude/skills/rex`, which teaches Claude Code the `rex` command, is
written by `rex skill setup` and is not managed by the dotfiles.

There is no Claude workspace action: a separate tool, still to be designed,
will run and manage several Claude Code agents in Rex
([brief](AGENT-TOOL-BRIEF.md)).

## Checks

`tests/rex.sh`, part of `just check`, loads `init.lua` with LuaJIT under a
stub of Rex's API (`tests/rex-stub.lua`): the file must load with and
without a `local.lua`, a failing `local.lua` must not stop it, and the
removed actions and keys must stay gone. Where Rex is installed, it also runs
`rex config check` on the file and compares the number of bindings.
