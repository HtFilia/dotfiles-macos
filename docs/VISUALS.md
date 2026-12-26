# Kiln Calm appearance

Kiln Calm is the Mac's one palette, dark, with no light theme and no
switching. It is low stimulus: code colours are muted and equal in weight,
so only errors, warnings and the cursor carry real saturation. The
background is a warm clay, text stands at 13.2:1 against it and comments at
5.4:1, and each hue keeps one meaning: vermilion for errors and deletions,
yellow for warnings, green for success and additions, amber for the cursor.
The palette was designed in OKLCH, so roles of equal weight look equal; the
comments in [`palette/kiln-calm.toml`](../palette/kiln-calm.toml) give the
measures.

## One source, generated files

`palette/kiln-calm.toml` holds every value: the sixteen terminal colours,
background, foreground, cursor and selection, the sixteen base16 slots
Neovim uses and delta's four line backgrounds.
[`scripts/palette.py`](../scripts/palette.py) generates from it:

| File | Used by |
|---|---|
| `home/dot_config/rex/themes/Kiln Calm` | Rex, as a Ghostty-format theme imported once |
| `home/dot_config/nvim/lua/palette.lua` | Neovim, through `mini.base16` |
| `home/dot_config/git/delta-palette` | delta's added and removed line backgrounds |
| `home/dot_claude/statusline-palette.sh` | Claude Code's status line |
| `home/dot_config/btop/themes/kiln-calm.theme` | btop, with transparent terminal background |
| `home/dot_config/fastfetch/kiln-calm.jsonc` | fastfetch, compact calm telemetry layout |
| `home/dot_config/glow/kiln-calm.json` | glow, Markdown reader stylesheet |

Each starts with `Generated from palette/kiln-calm.toml; do not edit.` and
is never edited by hand. `just check` runs `uv run scripts/palette.py
--check`, which fails when a generated file differs from what the palette
gives. The [README](../README.md#palette) explains how to change the
palette.

Every other tool names the sixteen terminal colours (`magenta`,
`bright-black`…) instead of hex values, so it follows Rex's theme: Starship,
fzf, zsh's suggestions, yazi, LazyGit, navi, htop, and bat and delta, which
highlight syntax with their `ansi` theme. `tests/repo.sh` refuses a hex
colour in their files that is not a palette value.

## Rex

Rex applies its theme from its own settings; `init.lua` cannot set it, and
`rex.on` only works in scripts that `rex do` runs. chezmoi deploys the theme
to `~/.config/rex/themes/Kiln Calm`. Import it once (Settings › Themes ›
Import Theme), select it as the Dark theme, and set Settings › Interface ›
Appearance › Color scheme to Dark. After a palette change, import it again.

## Neovim

Neovim draws its colours with `mini.base16` from the sixteen base16 slots in
`lua/palette.lua`, so the editor matches the terminal around it. Its colour
scheme is named `kiln-calm`.

## Claude Code status line

`~/.claude/statusline.sh` draws two lines under Claude Code's input box, in
the separators and colours of the Starship prompt:

```text
Fable 5.2 · ▰▰▰▰▰ high  │  status line redesign  │  main ●3 ↑1  │  +412 −87  │  1h12
ctx ━━━───── 42% · 184k  │  5h ━━────── 31% ↻ 2h10  │  7d ━──── 18%  │  $4.21 · $3.51/h  │  cache 91%
```

The first line says who is working and where: the model in lavender, a
five-cell effort meter (one cell per level, low to max, warming from teal to
red) with the level beside it, the session name (the project folder, dimmed,
until the session has one), the Git branch with its changed files and the
commits ahead and behind, the lines the session added and removed, and how
long it has run.

The second line says what it costs: the context window (share used before
auto-compact, and its size in tokens), the 5-hour limit with the time to its
reset, the weekly limit, the session cost with its average per hour, and the
share of input tokens read from the prompt cache. The cost is Claude Code's
estimate at API prices. The limits appear after a session's first reply, and
only on a subscription.

Context and limits are teal under 50%, sand from 50%, rose from 75% and red
from 90%. A limit used faster than its window allows turns rose whatever its
share, and red once it would run out within the hour; the 5-hour one then
says `full in 43m`. That projection takes the window's average pace so far
and stays silent under 10% used.

Claude Code gives the pane's width in `COLUMNS`. A line that would not fit
leaves out its least important segments: duration, then lines, then the
branch on the first; cache, then the weekly limit, then the cost on the
second. `refreshInterval` in the settings runs the script every minute, so
the countdowns move while a session is idle. The script runs under macOS's
own bash 3.2 as well as Homebrew's. `tests/claude-statusline.sh` checks the
text it prints and that it uses no colour outside the palette.

## Fonts

The Brewfile installs Fira Code Nerd Font, JetBrains Mono and JetBrains Mono
Nerd Font. `init.lua` sets no font: Rex uses the one chosen in its settings,
and a Nerd Font there draws the icons of Starship, eza and yazi.

## htop and btop

htop uses its built-in Black Night scheme, which takes the terminal's
colours, with a 500 ms refresh. chezmoi deploys `htoprc` once and never
overwrites it, so settings saved with F2 stay on the Mac.

btop uses the generated `kiln-calm` theme with braille graphs and a
transparent background so it inherits Rex's backdrop. chezmoi deploys
`btop.conf` once and never overwrites it.

## Animations

Motion follows the same low-stimulus rule as the palette: smooth and calm
rather than flashy.

- **Neovim** (`home/dot_config/nvim/lua/plugins/animations.lua`):
  `snacks.nvim` animates scrolling, indent guides and dim transitions, and
  `smear-cursor.nvim` draws a smooth cursor trail inheriting the terminal's
  amber cursor.
- **Startup banner**: top-level interactive zsh shells run `fastfetch`
  through `terminaltexteffects` (`tte`) once per session (skipped in nested
  shells, in Claude Code, or when `DOTFILES_BANNER=0` is set in
  `~/.zshrc.settings`).
- **Ambient views**: Rex binds `cbonsai`, `lavat`, `cava` and `pipes.sh` to
  single keys after the prefix; press `ctrl+a f` to float any of them.
