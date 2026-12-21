#!/usr/bin/env bash
# The Claude Code modify_ script keeps what Claude Code wrote, lets the
# dotfiles win over it, and lets ~/.claude/settings.machine.json win over the
# dotfiles, its lists added to theirs. Needs chezmoi, node and jq; uses a
# throwaway HOME.
# "$defaults" below is a literal entry of Claude Code's auto-mode lists.
# shellcheck disable=SC2016
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

home="$(mktemp -d)"
trap 'rm -rf "$home"' EXIT
mkdir -p "$home/.claude"
deployed="$home/.claude/settings.json"
machine="$home/.claude/settings.machine.json"
chezmoi --source "$root" execute-template \
  <"$root/home/dot_claude/modify_settings.json.tmpl" >"$home/settings.sh"
# merge < deployed file: what chezmoi would write.
merge() { HOME="$home" sh "$home/settings.sh"; }

merge </dev/null >"$deployed"
check 'a new machine gets the dotfiles settings' true \
  "$(jq '.permissions.deny | index("Bash(sudo *)") != null' "$deployed")"

# Claude Code writes keys of its own and drops a rule the dotfiles set.
jq '.model = "opus" | .modelSettings = {"some-model": {"effortLevel": "high"}}
  | .permissions.deny = ["Bash(other *)"]' "$deployed" >"$home/edited.json"
merge <"$home/edited.json" >"$deployed"
check 'keys written by Claude Code stay' 'opus|high' \
  "$(jq -r '"\(.model)|\(.modelSettings["some-model"].effortLevel)"' "$deployed")"
check 'the dotfiles win over Claude Code for their keys' 'true|false' \
  "$(jq -r '.permissions.deny | "\(index("Bash(sudo *)") != null)|\(index("Bash(other *)") != null)"' "$deployed")"

printf '%s\n' '{"permissions": {"deny": ["Read(//data/**)"]}, "model": "sonnet",
  "autoMode": {"environment": ["$defaults", "first briefing"]}}' >"$machine"
merge <"$deployed" >"$home/out.json"
check 'the machine file wins over the dotfiles' sonnet "$(jq -r .model "$home/out.json")"
check 'machine lists are added to the dotfiles lists' 'true|true' \
  "$(jq -r '.permissions.deny | "\(index("Bash(sudo *)") != null)|\(index("Read(//data/**)") != null)"' "$home/out.json")"

# A list only the machine file sets replaces the deployed one, so a stale
# entry goes away.
printf '%s\n' '{"autoMode": {"environment": ["$defaults", "second briefing"]}}' >"$machine"
merge <"$home/out.json" >"$home/out2.json"
check 'a machine list replaces the deployed list' '$defaults|second briefing' \
  "$(jq -r '.autoMode.environment | join("|")' "$home/out2.json")"
check 'a second apply changes nothing' "$(cat "$home/out2.json")" "$(merge <"$home/out2.json")"
check 'the deployed key order is kept' "$(jq -c keys_unsorted "$deployed")" \
  "$(jq -c --argjson n "$(jq length "$deployed")" 'keys_unsorted[:$n]' "$home/out2.json")"

# The Mac's settings as Claude Code and Rex left them: its values stay, Rex's
# SessionStart hook survives, the dotfiles add their own and win for plugins.
printf '%s\n' '{"model":"opus","effortLevel":"xhigh","tui":"fullscreen","skipDangerousModePermissionPrompt":true,
 "modelSettings":{"claude-opus-5-5":{"effortLevel":"xhigh"}},
 "enabledPlugins":{"pyright-lsp@claude-plugins-official":true,"superpowers@claude-plugins-official":true},
 "hooks":{"SessionStart":[{"hooks":[{"type":"command","command":"/bin/sh -c '"'"'rex __internal session-start --agent claude --feature-session-naming=false 2>/dev/null || true'"'"'","timeout":5}]}]}}' >"$home/mac.json"
rm -f "$machine"
merge <"$home/mac.json" >"$home/mac-out.json"
check "the Mac's model, effort, tui and prompt setting stay" 'opus|xhigh|fullscreen|true' \
  "$(jq -r '"\(.model)|\(.effortLevel)|\(.tui)|\(.skipDangerousModePermissionPrompt)"' "$home/mac-out.json")"
check "Rex's SessionStart hook survives" yes \
  "$(jq -r '.hooks.SessionStart[0].hooks[0].command | contains("rex __internal session-start") | if . then "yes" else "no" end' "$home/mac-out.json")"
check 'the git gate is added as the first PreToolUse hook' yes \
  "$(jq -r '.hooks.PreToolUse[0].hooks[0].command | endswith("git-gate.py") | if . then "yes" else "no" end' "$home/mac-out.json")"
# The gate's own deadline (240 s) comes first; a crash or a timeout still blocks.
check 'a git gate that fails or times out blocks the call' 'block|300' \
  "$(jq -r '.hooks.PreToolUse[0].hooks[0] | "\(.onFailure)|\(.timeout)"' "$home/mac-out.json")"
check 'plugins: pyright off, the Mac'"'"'s own kept, Pyrefly on' 'false|true|true' \
  "$(jq -r '.enabledPlugins | "\(.["pyright-lsp@claude-plugins-official"])|\(.["superpowers@claude-plugins-official"])|\(.["pyrefly-lsp@dotfiles"])"' "$home/mac-out.json")"
check 'no Linux service entry in the allow list' 0 \
  "$(jq '[.permissions.allow[] | select(test("systemctl|journalctl|podman"))] | length' "$home/mac-out.json")"
check 'the marketplace is the dotfiles directory under the home directory' "$HOME/.local/share/claude-plugins" \
  "$(jq -r '.extraKnownMarketplaces.dotfiles.source.path' "$home/mac-out.json")"

# chezmoi deletes a target when a modify_ script prints nothing and exits 0:
# a node that prints nothing, or fails, must make the script fail instead.
mkdir -p "$home/shim-empty" "$home/shim-fail"
printf '#!/bin/sh\nexit 0\n' >"$home/shim-empty/node"
printf '#!/bin/sh\necho boom >&2\nexit 3\n' >"$home/shim-fail/node"
chmod +x "$home/shim-empty/node" "$home/shim-fail/node"
for mode in empty fail; do
  status=0
  out="$(PATH="$home/shim-$mode:$PATH" HOME="$home" sh "$home/settings.sh" <"$home/mac.json" 2>"$home/err-$mode")" || status=$?
  check "a node that ${mode}s makes the merge exit non-zero, printing nothing" '1|' "$status|$out"
  check "the $mode failure is explained on stderr" yes "$([[ -s $home/err-$mode ]] && echo yes || echo no)"
done
finish
