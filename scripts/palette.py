# /// script
# requires-python = ">=3.12"
# ///
"""Generate the palette files from palette/<name>.toml.

Usage: uv run scripts/palette.py [--check]

Writes the Rex theme, the Neovim palette, the delta palette, the Claude Code
status line palette, the btop theme, the fastfetch config and the glow style.
With --check it writes nothing and exits 1 when a
file differs from what the palette would generate. PALETTE_DIR overrides the
directory that holds the single palette .toml file, and PALETTE_OUT the
root the generated files are written to or checked in (default: the
repository). Writing with PALETTE_DIR set requires PALETTE_OUT, so a
substitute palette can never overwrite the repository's files.
"""

import json
import os
import re
import sys
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HEX = re.compile(r"^#[0-9A-F]{6}$")

# Status line name -> palette key.
STATUSLINE = {
    "lavender": ("base16", "base0E"),
    "text": ("base16", "base05"),
    "soft": ("ansi", "color7"),
    "muted": ("base16", "base04"),
    "faint": ("base16", "base03"),
    "empty": ("base16", "base02"),
    "teal": ("base16", "base0C"),
    "green": ("base16", "base0B"),
    "sand": ("base16", "base0A"),
    "rose": ("base16", "base0F"),
    "red": ("base16", "base08"),
}


def header(source: str, comment: str) -> str:
    return f"{comment} Generated from palette/{source}; do not edit.\n"


def validate(p: dict) -> None:
    for section, table in p.items():
        if not isinstance(table, dict):
            continue
        for key, value in table.items():
            if not isinstance(value, str) or not HEX.match(value):
                sys.exit(f"palette: [{section}] {key} = {value!r} is not #RRGGBB (uppercase)")


def rex_theme(p: dict, source: str = "kiln-calm.toml") -> str:
    out = header(source, "#")
    for n in range(16):
        out += f"palette = {n}={p['ansi'][f'color{n}']}\n"
    ui = p["ui"]
    out += f"background = {ui['background']}\n"
    out += f"foreground = {ui['foreground']}\n"
    out += f"cursor-color = {ui['cursor']}\n"
    out += f"cursor-text = {ui['cursor_text']}\n"
    out += f"selection-background = {ui['selection_background']}\n"
    out += f"selection-foreground = {ui['selection_foreground']}\n"
    return out


def nvim_palette(p: dict, source: str = "kiln-calm.toml") -> str:
    out = header(source, "--") + "return {\n"
    for key, value in p["base16"].items():
        out += f'  {key} = "{value}",\n'
    return out + "}\n"


def delta_palette(p: dict, source: str = "kiln-calm.toml") -> str:
    d = p["diff"]
    out = header(source, "#") + "[delta]\n"
    out += f'    plus-style = syntax "{d["plus"]}"\n'
    out += f'    plus-emph-style = syntax "{d["plus_emph"]}"\n'
    out += f'    minus-style = syntax "{d["minus"]}"\n'
    out += f'    minus-emph-style = syntax "{d["minus_emph"]}"\n'
    return out


def statusline_palette(p: dict, source: str = "kiln-calm.toml") -> str:
    out = header(source, "#")
    out += "# shellcheck shell=bash disable=SC2034 # sourced by the status line script\n"
    for name, (section, key) in STATUSLINE.items():
        out += f"{name}='{p[section][key]}'\n"
    return out


def hex_to_sgr_fg(value: str) -> str:
    r = int(value[1:3], 16)
    g = int(value[3:5], 16)
    b = int(value[5:7], 16)
    return f"38;2;{r};{g};{b}"


def btop_theme(p: dict, source: str = "kiln-calm.toml") -> str:
    ui = p["ui"]
    b = p["base16"]
    a = p["ansi"]
    values = {
        "main_bg": "",
        "main_fg": ui["foreground"],
        "title": ui["foreground"],
        "hi_fg": ui["cursor"],
        "selected_bg": b["base02"],
        "selected_fg": ui["selection_foreground"],
        "inactive_fg": b["base03"],
        "graph_text": b["base04"],
        "meter_bg": b["base02"],
        "proc_misc": a["color6"],
        "cpu_box": b["base03"],
        "mem_box": b["base03"],
        "net_box": b["base03"],
        "proc_box": b["base03"],
        "div_line": b["base02"],
        "temp_start": a["color2"],
        "temp_mid": a["color3"],
        "temp_end": a["color1"],
        "cpu_start": a["color6"],
        "cpu_mid": a["color5"],
        "cpu_end": a["color1"],
        "free_start": a["color2"],
        "free_mid": a["color6"],
        "free_end": a["color4"],
        "cached_start": a["color3"],
        "cached_mid": b["base09"],
        "cached_end": a["color1"],
        "available_start": a["color4"],
        "available_mid": a["color6"],
        "available_end": a["color5"],
        "used_start": a["color3"],
        "used_mid": b["base0F"],
        "used_end": a["color1"],
        "download_start": a["color6"],
        "download_mid": a["color2"],
        "download_end": a["color4"],
        "upload_start": a["color5"],
        "upload_mid": b["base0F"],
        "upload_end": a["color1"],
        "process_start": a["color6"],
        "process_mid": a["color3"],
        "process_end": a["color1"],
    }
    out = header(source, "#")
    for key, value in values.items():
        out += f'theme[{key}]="{value}"\n'
    return out


def fastfetch_config(p: dict, source: str = "kiln-calm.toml") -> str:
    a = p["ansi"]
    ui = p["ui"]
    config = {
        "$schema": "https://github.com/fastfetch-cli/fastfetch/raw/dev/doc/json_schema.json",
        "logo": {
            "type": "small",
            "color": {
                "1": hex_to_sgr_fg(ui["cursor"]),
                "2": hex_to_sgr_fg(a["color6"]),
                "3": hex_to_sgr_fg(a["color5"]),
                "4": hex_to_sgr_fg(a["color4"]),
                "5": hex_to_sgr_fg(a["color2"]),
            },
            "padding": {"top": 0, "left": 1, "right": 2},
        },
        "display": {
            "separator": " │ ",
            "color": {
                "keys": hex_to_sgr_fg(a["color6"]),
                "title": hex_to_sgr_fg(ui["cursor"]),
                "output": hex_to_sgr_fg(ui["foreground"]),
                "separator": hex_to_sgr_fg(a["color8"]),
            },
            "key": {"width": 9},
        },
        "modules": [
            "title",
            {"type": "separator", "string": "─"},
            {"type": "os", "key": "os"},
            {"type": "host", "key": "host"},
            {"type": "kernel", "key": "kernel"},
            {"type": "uptime", "key": "uptime"},
            {"type": "shell", "key": "shell"},
            {"type": "terminal", "key": "term"},
            {"type": "cpu", "key": "cpu"},
            {"type": "memory", "key": "mem"},
            {"type": "colors", "symbol": "circle"},
        ],
    }
    return header(source, "//") + json.dumps(config, indent=2) + "\n"


def glow_style(p: dict, source: str = "kiln-calm.toml") -> str:
    ui = p["ui"]
    a = p["ansi"]
    b = p["base16"]
    style = {
        "_comment": f"Generated from palette/{source}; do not edit.",
        "document": {
            "color": ui["foreground"],
            "margin": 2,
        },
        "heading": {
            "color": ui["cursor"],
            "bold": True,
            "block_suffix": "\n",
        },
        "h1": {
            "prefix": "▌ ",
            "color": ui["cursor"],
            "bold": True,
        },
        "h2": {
            "prefix": "│ ",
            "color": a["color5"],
            "bold": True,
        },
        "h3": {
            "prefix": "· ",
            "color": a["color6"],
            "bold": True,
        },
        "h4": {"color": a["color4"], "bold": True},
        "h5": {"color": a["color2"], "bold": True},
        "h6": {"color": a["color8"], "bold": True},
        "text": {"color": ui["foreground"]},
        "emph": {"color": b["base0A"], "italic": True},
        "strong": {"color": ui["selection_foreground"], "bold": True},
        "strikethrough": {"crossed_out": True, "color": a["color8"]},
        "horizontal_rule": {
            "color": b["base02"],
            "format": "\n────────────────────────────────────────\n",
        },
        "block_quote": {
            "indent": 1,
            "indent_token": "│ ",
            "color": b["base04"],
        },
        "list": {"level_indent": 2},
        "item": {"block_prefix": "• "},
        "enumeration": {"block_prefix": ". "},
        "task": {"ticked": "[x] ", "unticked": "[ ] "},
        "link": {"color": a["color4"], "underline": True},
        "link_text": {"color": a["color6"], "bold": True},
        "code": {
            "color": a["color2"],
            "background_color": b["base01"],
            "prefix": " ",
            "suffix": " ",
        },
        "code_block": {
            "color": ui["foreground"],
            "background_color": b["base01"],
            "margin": 2,
            "chroma": {
                "text": {"color": ui["foreground"]},
                "error": {"color": a["color1"]},
                "comment": {"color": a["color8"], "italic": True},
                "keyword": {"color": b["base0E"]},
                "name_function": {"color": b["base0D"]},
                "literal_string": {"color": b["base0B"]},
                "literal_number": {"color": b["base09"]},
                "operator": {"color": b["base0C"]},
                "punctuation": {"color": b["base04"]},
            },
        },
        "table": {"center_separator": "┼", "column_separator": "│", "row_separator": "─"},
    }
    return json.dumps(style, indent=2) + "\n"


def find_source() -> Path:
    directory = Path(os.environ.get("PALETTE_DIR") or ROOT / "palette")
    files = sorted(directory.glob("*.toml"))
    if len(files) != 1:
        sys.exit(f"palette: expected exactly one .toml in {directory}, found {len(files)}")
    return files[0]


def main() -> int:
    check = "--check" in sys.argv[1:]
    out_root = Path(os.environ.get("PALETTE_OUT") or ROOT)
    if not check and os.environ.get("PALETTE_DIR") and not os.environ.get("PALETTE_OUT"):
        sys.exit("palette: PALETTE_DIR without --check needs PALETTE_OUT; refusing to write the repository")
    source = find_source()
    p = tomllib.loads(source.read_text())
    validate(p)
    name = source.name
    outputs = {
        out_root / "home/dot_config/rex/themes" / p["name"]: rex_theme(p, name),
        out_root / "home/dot_config/nvim/lua/palette.lua": nvim_palette(p, name),
        out_root / "home/dot_config/git/delta-palette": delta_palette(p, name),
        out_root / "home/dot_claude/statusline-palette.sh": statusline_palette(p, name),
        out_root / "home/dot_config/btop/themes/kiln-calm.theme": btop_theme(p, name),
        out_root / "home/dot_config/fastfetch/kiln-calm.jsonc": fastfetch_config(p, name),
        out_root / "home/dot_config/glow/kiln-calm.json": glow_style(p, name),
    }
    drift = False
    for path, text in outputs.items():
        rel = path.relative_to(out_root)
        if check:
            if not path.exists() or path.read_text() != text:
                print(f"out of date: {rel}", file=sys.stderr)
                drift = True
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text)
            print(f"wrote {rel}")
    return 1 if drift else 0


if __name__ == "__main__":
    sys.exit(main())
