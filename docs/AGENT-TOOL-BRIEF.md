# Brief for the agent tool

The agent tool is a separate project, to be designed in a fresh Claude Code
session. This brief is what the dotfiles hand over; that session may read it
or ignore it.

## What the author wants

- Several Claude Code agents running in parallel, on related tasks and on
  separate ones.
- A CLI to show, orchestrate and manage them in Rex, the terminal.
- Creating and launching workflows.
- Not the current workspace action: Rex's "Claude workspace" action (one
  Claude Code beside one shell) is disliked, and the tool replaces it.

## What exists to build on

Rex:

- The Program Status Protocol (OSC 7501) and the activity sidebar.
- `rex.on` events.
- Custom actions, with `rex.ui.input` and `rex.ui.pick`.
- `rex do`.

Claude Code:

- `--worktree`.
- Subagents and workflows.
- The `SessionStart` hook Rex adds to Claude Code's settings
  (`rex __internal session-start --agent claude …`).
