# Runtimes and project environments

The rule: **Python is managed by uv; every other language is on its latest
stable release.** No per-project version manager other than uv is started
by the shell. Version managers the Mac already has stay installed, unused.

| Language | Comes from | Upgraded by | Project control |
|---|---|---|---|
| Python | uv, which downloads the Python each project asks for | `brew upgrade` (uv itself) | `pyproject.toml` (`requires-python`), `.python-version`, `uv.lock` |
| Node | Homebrew's `node`, the latest release | `brew upgrade` | lockfile, `engines`, `packageManager` |
| Rust | rustup's `stable` toolchain (Homebrew's `rustup`) | `rustup update` | `rust-toolchain.toml`, `Cargo.lock` |
| Go | Homebrew's `go` | `brew upgrade` | `go.mod`, including its `toolchain` line |
| C, C++ | Apple's clang, clangd and `lldb` (Command Line Tools); Homebrew's `llvm` (clang-format, clang-tidy), `cmake`, `ninja` | Software Update, `brew upgrade` | `CMakeLists.txt`, `compile_commands.json` |

`chezmoi apply` runs `brew bundle --no-upgrade`: it installs what is missing
and never upgrades, so upgrades happen when you run `brew upgrade` (or
`brewup`) and `rustup update`.

## Python

Each project has its own uv-managed virtualenv, with the Python version the
project asks for; uv downloads that Python itself. Nothing sets `PYTHONPATH`
or a global virtualenv, and the Pythons Homebrew installs as dependencies of
other formulas are left alone. `pip install` is never used: Claude Code's
settings deny it.

`uv init`, `uv add`, `uv sync` and `uv run` cover project work; `uv run` uses
the project's environment without activating it:

```sh
uv python pin 3.14
uv add --dev pytest ruff
uv run pytest
```

`uvx` runs a command-line tool in a throwaway environment, and `uv tool
install` keeps one. `activate` enters an existing `.venv` or `venv`.

## Rust

On the first `chezmoi apply`, a run-once script asks Homebrew's rustup for
the stable toolchain. rustup is keg-only in Homebrew, so `~/.cargo/bin` and
its directory come before Homebrew on `PATH` ([shell](SHELL.md#startup-files)):
`cargo` and `rustc` are rustup's, and Homebrew's `rust` formula stays
installed but shadowed. `rustup update` upgrades the toolchain; a project's
`rust-toolchain.toml` selects another version when you build there.
rust-analyzer comes from `rustup component add`.

## Node and Go

Node is Homebrew's `node`, the latest release; an older `node@…` formula the
Mac has stays installed and unused. Respect each project's package manager
and lockfile; use `npx` or `corepack` rather than global installs. The pinned
npm language servers install into `~/.local` with this Node.

Go reads the `toolchain` line of `go.mod` and downloads that version when it
is newer than the installed one. Binaries from `go install` land in `$GOBIN`
(default `~/go/bin`), which is on PATH.

## C and C++

Apple's clang, from the Command Line Tools that Homebrew's installer sets
up, is the default compiler, and its clangd is the one Neovim starts.
Homebrew's LLVM is keg-only and comes last on `PATH`: it adds clang-format
and clang-tidy without replacing Apple's tools. CMake and Ninja come from
Homebrew. `lldb`, macOS's native debugger, also comes with the Command Line
Tools (Homebrew's `llvm` no longer includes it); `gdb` would need special
code-signing privileges on macOS.
