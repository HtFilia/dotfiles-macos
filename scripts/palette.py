# /// script
# requires-python = ">=3.12"
# ///
"""Generate the palette files from palette/<name>.toml.

Usage: uv run scripts/palette.py [--check]

Writes the Rex theme, the Neovim palette, the delta palette and the Claude
Code status line palette. With --check it writes nothing and exits 1 when a
file differs from what the palette would generate. PALETTE_DIR overrides the
directory that holds the single palette .toml file, and PALETTE_OUT the
root the generated files are written to or checked in (default: the
repository). Writing with PALETTE_DIR set requires PALETTE_OUT, so a
substitute palette can never overwrite the repository's files.
"""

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
