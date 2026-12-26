# Keybindings cheat sheet

Every key the repository binds is typable on a French AZERTY keyboard: no
digit (F-keys excepted), and none of `[ ] { } | \ ~`, which need Shift or
Option there. `tests/repo.sh` refuses a binding that breaks the rule. Where
a tool's default uses such a key, the table gives the replacement.

## Rex

The full description is in [Rex](REX.md). Rex's own ⌘ shortcuts that AZERTY
can press stay as they are (⌘D, ⇧⌘D, ⌘T, ⌘W, ⌘N, ⌘K, ⌘P, ⌘F…).
`init.lua` moves the ones it cannot press, by naming the key's position
(`[BracketLeft]` is the key that types `^`):

| Action | Keys | Replaces Rex's default |
|---|---|---|
| Previous / next pane | `⌘^` / `⌘$` | `⌘[` / `⌘]` |
| Previous / next tab | `⇧⌘^` / `⇧⌘$` | `⇧⌘[` / `⇧⌘]` |
| Navigate back / forward | `⌥⌘^` / `⌥⌘$` | `⌥⌘[` / `⌥⌘]` |
| Sidebar | `⇧⌘:` | `⌘/` |
| Activity sidebar | `⇧⌘;` | `⌘.` |
| Clear the screen and scrollback | `⌃⇧K` | |

On AZERTY, `/` is Shift with the `:` key and `.` is Shift with the `;` key,
so `⇧⌘:` and `⇧⌘;` are ⌘/ and ⌘. as you would type them there.

Everything else goes through one prefix, **`ctrl+a`**, then one key. Press
the prefix twice, or the prefix then `a`, to send `ctrl+a` to the program
(the shell's start of line).

| Action | Keys after `ctrl+a` |
|---|---|
| What comes next | `?` |
| Split below / right / best fit | `-` / `ù` (or `%`) / `Enter` |
| Focus a pane | `h` `j` `k` `l` or arrows; `o` next pane; `;` the pane before |
| Zoom, close a pane | `z`, `x` |
| Float the pane / a new floating terminal | `f` (again to dock it) / `F` |
| Pane to a new tab / to another tab | `b` / `B` |
| Rename the pane | `R` |
| Copy mode (vi keys) | `v` |
| Even out the splits | `=` |
| Resize by 5 % | `H` `J` `K` `L` |
| Resize mode (`h` `j` `k` `l`, Shift for 15 %, `=`; `Enter` or `Esc` leaves) | `⌃R` |
| Move mode (`h` `j` `k` `l` push the pane; `Enter` leaves) | `m` |
| New tab, rename it, close it | `c`, `,`, `X` |
| Next / previous tab | `n` / `p` |
| Tab 1 to 9 / the last tab | `&` `é` `"` `'` `(` `§` `è` `!` `ç` / `à` |
| Pick a session; next / previous; rename it | `s`; `N` / `P`; `$` |
| Command palette | `:` |
| Go to anything | `g` |
| Reload / edit `init.lua` | `r` / `e` |
| Telemetry (`btop`) / files (`yazi`) / Markdown (`glow`) | `d` / `y` / `u` |
| Ambient views: `cbonsai` / `lavat` / `cava` / `pipes.sh` | `t` / `w` / `i` / `Space` |

## Neovim

Leader: **`<Space>`**; local leader: **`,`**

`(` and `)` stand in for Vim's `[` and `]` prefixes: `(b` / `)b` previous and
next buffer, `(d` / `)d` diagnostic, `(h` / `)h` Git hunk, `(q` / `)q`
quickfix entry. The sentence motions that `(` and `)` had are gone.

`~/.config/nvim` holds the single managed LazyVim profile. See
[Neovim](EDITORS.md) for its language servers.

### LazyVim

| Action | Keys |
|---|---|
| Save | `Ctrl-s` |
| Find files | `<leader>` + `ff` |
| Live grep | `<leader>` + `/` |
| Recent files | `<leader>` + `fr` |
| Buffers | `<leader>` + `,` |
| Switch buffer | `Shift-h` / `Shift-l` |
| Other buffer | `<leader>` + `bb` |
| Split right / below | `<leader>` + `wv` / `ws` |
| File explorer | `<leader>` + `e` |
| Keymap help | `<leader>` + `?` |
| Terminal | `<leader>` + `ft` |
| LazyGit | `<leader>` + `gg` |

### LSP

| Action | Keys |
|---|---|
| Go to definition | `gd` |
| Find references | `gr` |
| Hover docs | `K` |
| Code action | `<leader>` + `ca` |
| Rename | `<leader>` + `cr` |
| Format | `<leader>` + `cf` |
| Diagnostics list | `<leader>` + `xx` |
| Servers attached to the buffer | `<leader>` + `cl` |

### Editing

| Action | Keys |
|---|---|
| Paste over without losing the clipboard | `p` (in visual mode) |
| Clear the search highlight | `Esc` |

### Splits

These keys move between Neovim splits. Between Rex panes, use the prefix
followed by `h` `j` `k` `l`.

| Action | Keys |
|---|---|
| Move to the split left / down / up / right | `Ctrl-h` / `Ctrl-j` / `Ctrl-k` / `Ctrl-l` |

## LazyGit

`~/.config/lazygit/config.yml` moves the actions whose default key is a
bracket, a brace, `@` or a backtick.

| Action | Keys |
|---|---|
| Previous / next panel | `h` / `l`, or `Tab` |
| Previous / next tab of a panel | `(` / `)` |
| More / less context around a diff | `Ctrl-a` / `Ctrl-x` |
| Raise / lower the rename similarity threshold | `!` / `;` |
| Command log menu | `Ctrl-g` |
| Files as a tree or a flat list | `Ctrl-v` |
| All keys of the current panel | `?` |

## yazi

| Action | Keys |
|---|---|
| New tab | `t` |
| Previous / next tab | `Alt-h` / `Alt-l` |
| Move the tab left / right | `Alt-Shift-h` / `Alt-Shift-l` |
| Help | `F1` |

## Shell (zsh)

Alt is the left Option key, once Rex sends it as Alt
([install](../README.md#install)).

| Action | Keys |
|---|---|
| Fuzzy file search, with a bat preview | `Ctrl-t` (fzf) |
| Fuzzy cd into a directory, with a tree preview | `Alt-c` (fzf) |
| Hide or show the fzf preview | `Alt-p` |
| History search | `Ctrl-r` (fzf) |
| Accept the autosuggestion | `→` (right arrow) or `End` |
| Move back / forward one word | `Ctrl-←` / `Ctrl-→`, `Alt-←` / `Alt-→`, `Alt-b` / `Alt-f` |
| Delete the word before / after the cursor | `Ctrl-Backspace` / `Ctrl-Delete` |
| Completion in fzf, with a preview | `Tab` (fzf-tab) |
| Previous / next completion group | `<` / `>` |
| Cheat sheets | `Ctrl-g` (navi) |

### Custom functions

| Command | Purpose |
|---|---|
| `fe` | Fuzzy find a file and open it in `$EDITOR` |
| `fcd` | Fuzzy cd |
| `fga` | Git add with fzf |
| `fkill` | Kill processes with fzf |
| `frg` | ripgrep + fzf, then open the match in `$EDITOR` |
| `fh` | Fuzzy shell history into the current command line |
| `mkcd` | `mkdir` + `cd` |
| `extract` | Unpack any archive |
| `groot` | cd to the current Git repository's root |
| `gclone` | Clone a repository and cd into it |
| `gwip` / `gunwip` | Create or undo a timestamped WIP commit |
| `serve` | Start `python3 -m http.server` |
| `activate` | Source `.venv/bin/activate` or `venv/bin/activate` |
| `y` | yazi, leaving the shell in its last directory |
