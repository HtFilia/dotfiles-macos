-- Rex configuration: AZERTY edition (French Mac, ISO keyboard)
-- Written 2026-12-21. Machine-local additions go in ~/.config/rex/local.lua.
--
-- The idea: use Rex's own ⌘ shortcuts, fix the ones AZERTY can't press, and
-- keep ONE prefix key for everything else. The shell gets ctrl+p/n/s/t/o/h/b/g
-- back (history, search, backspace…).
--
-- ── How Rex reads a key, and why some lines below use [Brackets] ───────────
-- • "a", ",", ";", "=", "-" mean "the key that types this character, without
--   Shift, on your layout". AZERTY has all of those, so they just work.
-- • Rex only understands US characters, and digits / [ ] / . \ ` are not typed
--   without Shift or Option on AZERTY, so Rex shortcuts written with them
--   (⌘/ ⌘. ⌘[ ⌘] …) can never fire on your keyboard.
-- • The fix is to name the key by its *position*, with its US name in brackets:
--
--     [Digit1] … [Digit0]   & é " ' ( § è ! ç à     (the number row)
--     [Minus]  )            [BracketLeft]  ^          [BracketRight] $
--     [Quote]  ù            [Period]       :  (/)     [Comma]        ;  (.)
--
-- Rex's defaults that already work on AZERTY are untouched: ⌘D ⇧⌘D ⌘T ⌘W ⌘N
-- ⌘K ⌘P ⇧⌘P ⌘F ⌘1…9 ⌘= ⌘- ⌘0 ⇧⌘↵ ⌥⌘arrows ⌥⇧⌘arrows ⇧⌘C ⌘↑ ⌘↓ …
--
-- Two app settings complete this file (Rex Settings › Terminal › Keyboard):
-- • Option key → "Left sends Alt": left ⌥ is Meta for the shell, right ⌥
--   still types ~ | { } [ ] \ œ.
-- • Show key sequence hints → on: after the prefix, Rex lists what comes next.

local PREFIX = "ctrl+a"  -- the one prefix key. Change it here and nowhere else.

----------------------------------------------------------------------------
-- 1. Rex defaults AZERTY can't press, moved to keys it can
----------------------------------------------------------------------------
-- ⌘( and ⌘) would clash with ⌘5 (tab 5), so the bracket shortcuts use the
-- ^ and $ keys: the same physical keys as [ and ] on a US Mac.
-- Mnemonic from vim: ^ goes back, $ goes forward.
rex.bind("cmd+[BracketLeft]",        "pane.focus_previous")      -- ⌘^   (US ⌘[)
rex.bind("cmd+[BracketRight]",       "pane.focus_next")          -- ⌘$   (US ⌘])
rex.bind("shift+cmd+[BracketLeft]",  "client.tab.previous")      -- ⇧⌘^  (US ⇧⌘[)
rex.bind("shift+cmd+[BracketRight]", "client.tab.next")          -- ⇧⌘$  (US ⇧⌘])
rex.bind("alt+cmd+[BracketLeft]",    "client.navigate.back")     -- ⌥⌘^  (US ⌥⌘[)
rex.bind("alt+cmd+[BracketRight]",   "client.navigate.forward")  -- ⌥⌘$  (US ⌥⌘])

-- Symbols AZERTY types with Shift: hold ⌘ and type the symbol as usual.
rex.bind("shift+cmd+[Period]", "client.sidebar.toggle")           -- ⌘/  = ⌘⇧:
rex.bind("shift+cmd+[Comma]",  "client.sidebar.activity.toggle")  -- ⌘.  = ⌘⇧;

-- Clear the screen and scrollback.
rex.bind("ctrl+shift+k", "com.superlogical.terminal.clear")

----------------------------------------------------------------------------
-- 2. The prefix: ctrl+a, then one key
----------------------------------------------------------------------------
local function p(key, action, args)
  rex.bind(PREFIX .. ">" .. key, action, args)
end

-- Press the prefix twice (or prefix a) to send it to the program:
-- ctrl+a is "start of line" in the shell.
p(PREFIX, "pane.send_key", { key = PREFIX })
p("a",    "pane.send_key", { key = PREFIX })

-- What comes next? (the ? key, Shift+,)
p("shift+,", "client.key_hints.show")

-- Splits, on keys AZERTY types without Shift
p("-",             "pane.split", { direction = "down" })   -- -  a flat line: new pane below
p("[Quote]",       "pane.split", { direction = "right" })  -- ù  the % key (the % key): new pane right
p("shift+[Quote]", "pane.split", { direction = "right" })  -- %  same, with Shift held
p("enter",         "pane.split", { direction = "auto" })   -- ↵  best fit

-- Focus: vim keys or arrows
for _, f in ipairs({ { "h", "left" }, { "j", "down" }, { "k", "up" }, { "l", "right" },
                     { "left", "left" }, { "down", "down" }, { "up", "up" }, { "right", "right" } }) do
  p(f[1], "pane.focus", { direction = f[2] })
end
p("o", "pane.focus_next")         -- o: next pane
p(";", "client.navigate.back")    -- ;: the pane you were in before

-- Panes
p("z",       "pane.zoom")              -- zoom / unzoom
p("x",       "pane.close")             -- close this pane
p("f",       "pane.float")             -- float the pane over the layout (again to dock it)
p("shift+f", "pane.new_floating")      -- a new floating terminal
p("b",       "pane.move_to_new_tab")   -- break the pane out into its own tab
p("shift+b", "pane.move_to_tab")       -- move the pane to another tab…
p("shift+r", "pane.rename")            -- name this pane
p("v",       "pane.copy_mode.enter")   -- copy mode, vi keys (the [ key is unreachable on AZERTY)
p("=",       "pane.balance")           -- even out the splits

-- Resize: prefix ⇧H/J/K/L nudges by 5 %, prefix ⌃R enters resize mode
p("shift+h", "pane.resize", { direction = "left",  amount = 5 })
p("shift+j", "pane.resize", { direction = "down",  amount = 5 })
p("shift+k", "pane.resize", { direction = "up",    amount = 5 })
p("shift+l", "pane.resize", { direction = "right", amount = 5 })

rex.mode("resize", { exclusive = true })
p("ctrl+r", "client.mode.enter", { name = "resize" })
for _, f in ipairs({ { "h", "left" }, { "j", "down" }, { "k", "up" }, { "l", "right" },
                     { "left", "left" }, { "down", "down" }, { "up", "up" }, { "right", "right" } }) do
  rex.bind("resize/" .. f[1],            "pane.resize", { direction = f[2], amount = 5 })
  rex.bind("resize/shift+" .. f[1],      "pane.resize", { direction = f[2], amount = 15 })
end
rex.bind("resize/=",     "pane.balance")
rex.bind("resize/enter", "client.mode.exit")   -- Escape leaves too

-- Move mode: prefix m, then h/j/k/l or arrows push the pane around
rex.mode("move", { exclusive = true })
p("m", "client.mode.enter", { name = "move" })
for _, f in ipairs({ { "h", "left" }, { "j", "down" }, { "k", "up" }, { "l", "right" },
                     { "left", "left" }, { "down", "down" }, { "up", "up" }, { "right", "right" } }) do
  rex.bind("move/" .. f[1], "pane.move", { direction = f[2] })
end
rex.bind("move/enter", "client.mode.exit")

-- Tabs
p("c",       "client.tab.new")
p(",",       "client.tab.rename")
p("n",       "client.tab.next")
p("p",       "client.tab.previous")
p("shift+x", "client.tab.close")
for i = 1, 9 do                        -- prefix & é " ' ( § è ! ç  →  tab 1…9
  p("[Digit" .. i .. "]", "client.tab.goto", { index = i })
end
p("[Digit0]", "client.tab.goto", { index = -1 })   -- prefix à  →  last tab

-- Sessions
p("s",              "session.switch")     -- pick a session (same as ⌘K)
p("shift+n",        "session.next")
p("shift+p",        "session.previous")
p("[BracketRight]", "session.rename")     -- $

-- Everything else
p("[Period]", "client.palette.toggle")    -- :  (command prompt) → command palette
p("g",        "pane.go_to")               -- go to anything
p("r",        "client.config.reload")     -- reload this file
p("e",        "edit_config")              -- edit this file

-- Calm tech & animated tool views (press ctrl+a f afterwards to float any pane)
p("d",     "open_btop")                   -- live telemetry (btop)
p("y",     "open_yazi")                   -- file manager (yazi)
p("u",     "open_glow")                   -- markdown reader (glow)
p("t",     "open_bonsai")                 -- growing ASCII bonsai (cbonsai)
p("w",     "open_lavat")                  -- slow amber lava lamp (lavat)
p("i",     "open_cava")                   -- audio visualizer (cava)
p("space", "open_pipes")                  -- slow geometric pipes (pipes.sh)

----------------------------------------------------------------------------
-- 3. Custom actions (also in the command palette, and `rex do NAME`)
----------------------------------------------------------------------------
local HOME  = os.getenv("HOME")
local SHELL = "com.superlogical.terminal.shell"

local function open_tab(label, command, cwd)
  local w, err = rex.session.new_window{
    window_label = label,
    layout = rex.layout.block{
      flavor  = SHELL,
      options = { command = command, cwd = cwd },
    },
  }
  if err ~= nil then error(err, 0) end
  return { window_id = w.window_id }
end

rex.action{
  name        = "edit_config",
  title       = "Edit Rex Config",
  description = "Opens init.lua in your editor in a new tab. Reload with ctrl+a r.",
  category    = "Config",
  keywords    = "init.lua settings keys bindings",
  run = function(ctx, args)
    -- Rex starts commands with your login PATH (Homebrew included), but the
    -- server doesn't see EDITOR from .zshrc, hence the fallback.
    local editor = os.getenv("VISUAL") or os.getenv("EDITOR") or "nvim"
    return open_tab("init.lua", { editor, HOME .. "/.config/rex/init.lua" }, HOME .. "/.config/rex")
  end,
}

rex.action{
  name        = "open_btop",
  title       = "System Telemetry (btop)",
  description = "Opens btop in a new tab using the Kiln Calm theme.",
  category    = "Tools",
  keywords    = "btop cpu memory monitor telemetry",
  run = function()
    return open_tab("btop", { "btop" }, HOME)
  end,
}

rex.action{
  name        = "open_yazi",
  title       = "File Manager (yazi)",
  description = "Opens yazi in a new tab.",
  category    = "Tools",
  keywords    = "yazi files explorer preview",
  run = function()
    return open_tab("yazi", { "yazi" }, HOME)
  end,
}

rex.action{
  name        = "open_glow",
  title       = "Markdown Reader (glow)",
  description = "Opens glow in a new tab using the Kiln Calm style.",
  category    = "Tools",
  keywords    = "glow markdown docs reader",
  run = function()
    return open_tab("glow", { "glow", "-s", HOME .. "/.config/glow/kiln-calm.json" }, HOME)
  end,
}

rex.action{
  name        = "open_bonsai",
  title       = "Calm Bonsai (cbonsai)",
  description = "Opens a live growing ASCII bonsai tree in a new tab.",
  category    = "Ambient",
  keywords    = "cbonsai zen ambient animation",
  run = function()
    return open_tab("bonsai", { "cbonsai", "-l", "-i" }, HOME)
  end,
}

rex.action{
  name        = "open_lavat",
  title       = "Lava Lamp (lavat)",
  description = "Opens a slow amber metaball animation in a new tab.",
  category    = "Ambient",
  keywords    = "lavat ambient animation calm",
  run = function()
    return open_tab("lavat", { "lavat", "-c", "yellow", "-R", "1", "-s", "2" }, HOME)
  end,
}

rex.action{
  name        = "open_cava",
  title       = "Audio Visualizer (cava)",
  description = "Opens cava in a new tab.",
  category    = "Ambient",
  keywords    = "cava audio spectrum visualizer",
  run = function()
    return open_tab("cava", { "cava" }, HOME)
  end,
}

rex.action{
  name        = "open_pipes",
  title       = "Animated Pipes (pipes.sh)",
  description = "Opens slow geometric pipes in a new tab.",
  category    = "Ambient",
  keywords    = "pipes ambient screensaver animation",
  run = function()
    return open_tab("pipes", { "pipes.sh", "-p", "3", "-t", "1", "-f", "35" }, HOME)
  end,
}

-- Resume Claude after a restart, but never with its permission checks off.
rex.set("resume.trust.claude.flags.--dangerously-skip-permissions", "drop")

----------------------------------------------------------------------------
-- 4. Machine-local overrides
----------------------------------------------------------------------------
-- ~/.config/rex/local.lua is yours and never committed. A broken file is
-- reported, never fatal; a missing one is fine.
local local_file = HOME .. "/.config/rex/local.lua"
local fh = io.open(local_file, "r")
if fh then
  fh:close()
  local ok, err = pcall(dofile, local_file)
  if not ok then print("rex: local.lua: " .. tostring(err)) end
end
