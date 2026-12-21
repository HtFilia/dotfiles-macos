# /// script
# requires-python = ">=3.12"
# ///
"""Render candidate palettes side by side as one self-contained HTML page.

Usage: uv run scripts/palette-preview.py OUT.html PALETTE.toml...

Each palette is shown four ways: a shell prompt with `eza -l`, Python in
Neovim (mini.base16 mapping), a delta diff and Claude Code's status line.
Fails when a palette misses the contrast floors the plan sets: text 7:1,
ANSI colours 1-6 4.5:1 against the background.
"""

import html
import sys
import tomllib
from pathlib import Path


def luminance(hex_colour: str) -> float:
    channels = [int(hex_colour[i : i + 2], 16) / 255 for i in (1, 3, 5)]
    linear = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels]
    return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]


def contrast(a: str, b: str) -> float:
    la, lb = sorted((luminance(a), luminance(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)


def check_floors(p: dict) -> list[str]:
    bg = p["ui"]["background"]
    problems = []
    if (c := contrast(p["ui"]["foreground"], bg)) < 7:
        problems.append(f"foreground {c:.1f}:1 < 7:1")
    for n in range(1, 7):
        if (c := contrast(p["ansi"][f"color{n}"], bg)) < 4.5:
            problems.append(f"color{n} {c:.1f}:1 < 4.5:1")
    return problems


# Machado et al. (2009) colour-vision-deficiency matrices, severity 1, linear RGB.
CVD = {
    "deuteranopia": ((0.367322, 0.860646, -0.227968), (0.280085, 0.672501, 0.047413), (-0.011820, 0.042940, 0.968881)),
    "protanopia": ((0.152286, 1.052583, -0.204868), (0.114503, 0.786281, 0.099216), (-0.003882, -0.048116, 1.051998)),
}
SIM = None  # set while rendering a simulated panel


def simulate(hex_colour: str, kind: str) -> str:
    ch = [int(hex_colour[i : i + 2], 16) / 255 for i in (1, 3, 5)]
    lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in ch]
    out = [min(max(sum(m * v for m, v in zip(row, lin)), 0), 1) for row in CVD[kind]]
    enc = [12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055 for c in out]
    return "#" + "".join(f"{round(c * 255):02X}" for c in enc)


def span(text: str, fg: str | None = None, bg: str | None = None, bold: bool = False, italic: bool = False) -> str:
    if SIM:
        fg = simulate(fg, SIM) if fg else fg
        bg = simulate(bg, SIM) if bg else bg
    style = []
    if fg:
        style.append(f"color:{fg}")
    if bg:
        style.append(f"background:{bg}")
    if bold:
        style.append("font-weight:700")
    if italic:
        style.append("font-style:italic")
    return f'<span style="{";".join(style)}">{html.escape(text)}</span>'


def terminal(p: dict) -> str:
    a, ui = p["ansi"], p["ui"]
    prompt = (
        span("~/projects/", a["color6"], bold=True)
        + span("ledger", a["color6"], bold=True)
        + span(" on ", ui["foreground"])
        + span(" main", a["color5"], bold=True)
        + span(" [!+]", a["color1"], bold=True)
        + span(" via ", ui["foreground"])
        + span("🐍 3.13", a["color3"], bold=True)
        + "\n"
        + span("❯ ", a["color2"], bold=True)
        + span("eza -l", ui["foreground"])
    )
    rows = [
        ("drwxr-xr-x", "-", "src/", a["color4"], True),
        ("drwxr-xr-x", "-", "tests/", a["color4"], True),
        (".rw-r--r--", "1.2k", "pyproject.toml", ui["foreground"], False),
        (".rw-r--r--", "4.8k", "README.md", a["color3"], False),
        (".rwxr-xr-x", "612", "run.sh", a["color2"], True),
    ]
    lines = [prompt]
    for perms, size, name, colour, bold in rows:
        coloured = "".join(
            span(ch, {"d": a["color4"], "r": a["color3"], "w": a["color1"], "x": a["color2"]}.get(ch, a["color8"]))
            for ch in perms
        )
        lines.append(f"{coloured} {span(size.rjust(5), a['color2'])} {span('fibo', a['color3'])} {span('21 déc 18:52', a['color4'])} {span(name, colour, bold=bold)}")
    lines.append(span("❯ ", a["color1"], bold=True) + span("false", ui["foreground"]) + span("   ✗ exit 1", a["color1"]))
    selection = span(" selected text ", ui["selection_foreground"], ui["selection_background"])
    cursor = span(" ", None, ui["cursor"])
    lines.append(span("❯ ", a["color2"], bold=True) + selection + " " + cursor)
    return "\n".join(lines)


def neovim(p: dict) -> str:
    b = p["base16"]
    k, s, f, n, c, t, o = b["base0E"], b["base0B"], b["base0D"], b["base09"], b["base03"], b["base0A"], b["base05"]
    code = [
        [("from ", k), ("pathlib ", o), ("import ", k), ("Path", t)],
        [],
        [("# Sum the amounts in a ledger file.", c)],
        [("def ", k), ("total", f), ("(path: ", o), ("Path", t), (") -> ", o), ("float", t), (":", o)],
        [("    amounts = [", o), ("float", f), ("(line.split(", o), ('","', s), (")[", o), ("2", n), ("])", o)],
        [("               ", o), ("for ", k), ("line ", o), ("in ", k), ("path.read_text().splitlines()", o)],
        [("               ", o), ("if ", k), ("line ", o), ("and not ", k), ("line.startswith(", o), ('"#"', s), (")]", o)],
        [("    ", o), ("return ", k), ("round", f), ("(", o), ("sum", f), ("(amounts), ", o), ("2", n), (")", o)],
        [],
        [("TODO", b["base0A"]), (": handle a missing file", c)],
    ]
    lines = []
    for i, tokens in enumerate(code, 1):
        number = span(f"{i:>3} ", b["base03"], b["base01"])
        body = "".join(span(text, colour, italic=colour == c) for text, colour in tokens)
        bg = b["base01"] if i == 4 else None
        lines.append(number + (f'<span style="background:{bg}">{body}</span>' if bg else body))
    status = (
        span(" NORMAL ", b["base00"], b["base0D"], bold=True)
        + span(" ledger.py ", b["base05"], b["base02"])
        + span("  python  utf-8  4:12 ", b["base04"], b["base01"])
    )
    lines.append(status)
    return "\n".join(lines)


def delta(p: dict) -> str:
    d, b, a = p["diff"], p["base16"], p["ansi"]
    header = span("src/ledger.py", b["base05"], bold=True) + "\n" + span("─" * 40, a["color5"])
    hunk = span("@@ -4,4 +4,5 @@ def total(path: Path) -> float:", a["color5"])
    lines = [header, hunk]
    lines.append(span("     amounts = [float(line.split(\",\")[2])", b["base05"]))
    lines.append(
        span("-    return ", b["base05"], d["minus"])
        + span("sum(amounts)", b["base05"], d["minus_emph"])
        + span("                         ", None, d["minus"])
    )
    lines.append(
        span("+    return ", b["base05"], d["plus"])
        + span("round(sum(amounts), 2)", b["base05"], d["plus_emph"])
        + span("               ", None, d["plus"])
    )
    lines.append(span("+    # amounts are in euros", b["base03"], d["plus"]) + span("                ", None, d["plus"]))
    return "\n".join(lines)


def statusline(p: dict) -> str:
    b, a = p["base16"], p["ansi"]
    sep = span("  │  ", b["base03"])
    meter = span("▰▰▰", b["base0E"]) + span("▱▱", b["base02"])
    line1 = (
        span("Opus 5.5", b["base0E"], bold=True) + " " + meter + span(" xhigh", a["color7"])
        + sep + span("dotfiles-macos", b["base05"])
        + sep + span(" build/dotfiles-macos", b["base0C"]) + span(" +2", b["base0B"]) + span(" ~1", b["base0A"])
        + sep + span("+120", b["base0B"]) + span(" −14", b["base08"])
        + sep + span("42m", b["base04"])
    )
    line2 = (
        span("ctx ", b["base04"]) + span("38%", b["base0C"])
        + sep + span("5h ", b["base04"]) + span("61%", b["base0A"])
        + span("  wk ", b["base04"]) + span("88%", b["base08"]) + span(" ⚠", b["base08"])
        + sep + span("$4.20", b["base05"]) + span(" · $6/h", b["base04"])
        + sep + span("cache ", b["base04"]) + span("92%", b["base0B"])
    )
    return line1 + "\n" + line2


def signals(p: dict) -> str:
    a, b, d = p["ansi"], p["base16"], p["diff"]
    lines = [
        span("✗ error", a["color1"], bold=True) + span(": cannot find module 'ledger'", b["base05"]),
        span("⚠ warning", a["color3"], bold=True) + span(": unused variable 'amounts'", b["base05"]),
        span("✓ 42 passed", a["color2"], bold=True) + span(" in 0.31s", b["base04"]),
        span("ℹ info", a["color4"], bold=True) + span(": using Python 3.13 from uv", b["base05"]),
        span(" M", a["color1"]) + span(" src/ledger.py   ", b["base05"]) + span("A ", a["color2"]) + span(" tests/test_total.py   ", b["base05"]) + span("??", a["color1"]) + span(" notes.md", b["base05"]),
        span("- return sum(amounts)          ", b["base05"], d["minus"]) + " " + span("+ return round(sum(amounts), 2)", b["base05"], d["plus"]),
    ]
    return "\n".join(lines)


def bg_simulated(colour: str) -> str:
    return simulate(colour, SIM) if SIM else colour


def swatches(p: dict) -> str:
    cells = []
    for n in range(16):
        colour = p["ansi"][f"color{n}"]
        cells.append(f'<div class="sw" style="background:{colour}" title="color{n} {colour}"></div>')
    return '<div class="swatches">' + "".join(cells) + "</div>"


def metrics_line(p: dict) -> str:
    ui, b, d = p["ui"], p["base16"], p["diff"]
    parts = [
        ("text", contrast(b["base05"], ui["background"]), 7),
        ("comments", contrast(b["base03"], ui["background"]), 4.5),
        ("ANSI min", min(contrast(p["ansi"][f"color{n}"], ui["background"]) for n in range(1, 7)), 4.5),
        ("selection", contrast(ui["selection_foreground"], ui["selection_background"]), 7),
        ("diff min", min(contrast(b["base05"], d[k]) for k in d), 5.5),
    ]
    return " · ".join(
        f'{name} <b style="color:{"#E05A4E" if value < floor else "inherit"}">{value:.1f}:1</b>' for name, value, floor in parts
    )


def card(p: dict) -> str:
    global SIM
    ui = p["ui"]
    note = metrics_line(p)
    panels = [("Terminal", terminal(p)), ("Neovim", neovim(p)), ("delta", delta(p)), ("Claude status line", statusline(p)), ("Signals", signals(p))]
    for kind in ("deuteranopia", "protanopia"):
        SIM = kind
        panels.append((f"Signals as seen with {kind}", f'<div style="background:{bg_simulated(ui["background"])};padding:6px 8px;border-radius:4px">{signals(p)}</div>'))
    SIM = None
    body = "".join(
        f'<div class="label" style="color:{p["base16"]["base04"]}">{title}</div><pre>{content}</pre>' for title, content in panels
    )
    return (
        f'<section style="background:{ui["background"]};color:{ui["foreground"]}">'
        f'<h2>{html.escape(p["name"])}</h2><p class="why" style="color:{p["base16"]["base05"]}">{html.escape(p.get("_comment", ""))}</p><div class="note" style="color:{p["base16"]["base04"]}">{note}</div>'
        f"{swatches(p)}{body}</section>"
    )


PAGE = """<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><title>Mac palette candidates</title>
<style>
body {{ margin: 0; background: #000; font-family: -apple-system, sans-serif; }}
main {{ display: grid; grid-template-columns: repeat(auto-fit, minmax(620px, 1fr)); gap: 2px; }}
section {{ padding: 20px 24px 28px; }}
h2 {{ margin: 0 0 2px; font-size: 22px; letter-spacing: .02em; }}
.note {{ font-size: 12px; margin-bottom: 10px; }}
.why {{ font-size: 13px; line-height: 1.45; margin: 4px 0 6px; max-width: 70ch; }}
.label {{ font-size: 11px; text-transform: uppercase; letter-spacing: .08em; margin: 14px 0 4px; }}
pre {{ margin: 0; font: 13px/1.45 "JetBrains Mono", "Fira Code", ui-monospace, monospace; white-space: pre; overflow-x: auto; }}
.swatches {{ display: grid; grid-template-columns: repeat(8, 1fr); gap: 3px; max-width: 360px; }}
.sw {{ height: 16px; border-radius: 3px; }}
</style></head><body><main>{cards}</main></body></html>
"""


def main() -> int:
    out, *sources = sys.argv[1:]
    palettes, failed = [], False
    for source in sources:
        text = Path(source).read_text()
        p = tomllib.loads(text)
        p["_comment"] = next((line.lstrip("# ") for line in text.splitlines() if line.startswith("#")), "")
        if problems := check_floors(p):
            print(f"{source}: {'; '.join(problems)}", file=sys.stderr)
            failed = True
        palettes.append(p)
    Path(out).write_text(PAGE.format(cards="".join(card(p) for p in palettes)))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
