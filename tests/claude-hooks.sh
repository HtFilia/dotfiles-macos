#!/usr/bin/env bash
# Claude Code's git gate (home/dot_claude/hooks/executable_git-gate.py): it gets
# the JSON Claude Code would send and is checked on its exit code and output.
# gh is a stub; repositories live in a throwaway directory. Needs git,
# gitleaks, just, jq and python3.
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
hooks="$root/home/dot_claude/hooks"
# has PATTERN FILE: "yes" when FILE contains PATTERN.
has() { if grep -qF -- "$1" "$2"; then echo yes; else echo no; fi; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export HOME="$work/home" GIT_CONFIG_GLOBAL="$work/gitconfig"
mkdir -p "$HOME/.claude" "$work/bin"
git config --global user.name Test
git config --global user.email test@example.invalid
git config --global init.defaultBranch main
printf 'OwnUser/*\n# comment\n' >"$HOME/.claude/push-allowed"

# gh stub: forks are named fork-*, CI conclusions come from $work/ci/<sha>.
cat >"$work/bin/gh" <<'EOF'
#!/usr/bin/env bash
case "$1 $2" in
  "repo view") [[ "$3" == */fork-* ]] && fork=true || fork=false
    printf '{"isFork": %s, "defaultBranchRef": {"name": "main"}}\n' "$fork" ;;
  "run list") args="$*"; sha="${args##*--commit }"; sha="${sha%% *}"
    if [[ -f "$CI_DIR/$sha" ]]; then printf '[{"name":"CI","status":"completed","conclusion":"%s"}]\n' "$(<"$CI_DIR/$sha")"; else echo '[]'; fi ;;
esac
EOF
chmod +x "$work/bin/gh"
export PATH="$work/bin:$PATH" CI_DIR="$work/ci"
mkdir -p "$CI_DIR"

# hook NAME COMMAND CWD: run a PreToolUse hook; prints "exit|stdout". The hook
# runs with HOOK_PATH as its PATH when that is set.
hook() {
  local out status=0
  out="$(jq -n --arg c "$2" --arg d "$3" '{hook_event_name: "PreToolUse", tool_name: "Bash", tool_input: {command: $c}, cwd: $d}' |
    env PATH="${HOOK_PATH:-$PATH}" "$hooks/$1" 2>"$work/stderr")" || status=$?
  printf '%s|%s' "$status" "$(jq -r '.hookSpecificOutput.permissionDecision // empty' <<<"${out:-{\}}")"
}
# Stand-ins for gitleaks and just, put first on the hook's PATH.
shims="$work/shims"
mkdir -p "$shims"
# shim NAME BODY: a shell script named NAME in $shims.
shim() { printf '#!/bin/sh\n%s\n' "$2" >"$shims/$1" && chmod +x "$shims/$1"; }

repo="$work/repo"
git init -q "$repo"
printf 'check:\n    test -e ok\n' >"$repo/justfile"
touch "$repo/ok"
git -C "$repo" add -A && git -C "$repo" commit -qm init
gate() { hook executable_git-gate.py "$1" "${2:-$repo}"; }

check 'a clean commit passes' '0|' "$(gate 'git add -A && git commit -m "mentions git push in the message"')"
rm "$repo/ok"
check 'a failing just check blocks the commit' '2|' "$(gate 'git commit -am wip')"
check 'the block shows just check' yes "$(has 'just check' "$work/stderr")"
touch "$repo/ok"
# A random token-shaped string made at run time, so the repository holds no
# secret; gitleaks ignores low-entropy ones.
printf 'token = "ghp_%s"\n' "$(head -c 300 /dev/urandom | LC_ALL=C tr -dc 'A-Za-z0-9' | head -c 36)" >"$repo/settings.py"
check 'a secret in an untracked file blocks the commit' '2|' "$(gate "cd $repo && git add -A && git commit -m add")"
# Without Homebrew on PATH, the gate still finds gitleaks and just in
# /opt/homebrew/bin.
check 'without Homebrew on PATH, a secret still blocks the commit' '2|' \
  "$(HOOK_PATH="$work/bin:/usr/bin:/bin" && gate 'git commit -am add')"
check 'the block shows gitleaks' yes "$(has 'gitleaks found a secret' "$work/stderr")"
rm "$repo/settings.py"

# The commit gate fails closed: whatever keeps it from checking a commit blocks
# the commit (exit 2), since any other exit lets the commit through unchecked.
status=0
printf '{"tool_input": {"command": "git commit' | "$hooks/executable_git-gate.py" >/dev/null 2>"$work/stderr" || status=$?
check 'unreadable hook input blocks the call' 2 "$status"
shim gitleaks 'echo "gitleaks: cannot open the repository" >&2; exit 126'
check 'a gitleaks error blocks the commit' '2|' "$(HOOK_PATH="$shims:$PATH" && gate 'git commit -m x')"
check 'the block shows the gitleaks error' yes "$(has 'cannot open the repository' "$work/stderr")"
shim gitleaks 'exec sleep 30'
started=$SECONDS
check 'a gitleaks scan past the deadline blocks the commit' '2|' \
  "$(export GIT_GATE_DEADLINE=1 && HOOK_PATH="$shims:$PATH" && gate 'git commit -m x')"
check 'the gate stops at its deadline' yes "$( ((SECONDS - started < 10)) && echo yes || echo no)"
check 'the block says the gate ran out of time' yes "$(has 'did not finish within 1 s' "$work/stderr")"
shim gitleaks 'exit 0'
shim just 'case "$*" in *--summary*) echo check ;; *) exec sleep 30 ;; esac'
check 'a just check past the deadline blocks the commit' '2|' \
  "$(export GIT_GATE_DEADLINE=2 && HOOK_PATH="$shims:$PATH" && gate 'git commit -m x')"
check 'the block names just check' yes "$(has 'just --justfile' "$work/stderr")"
rm "$shims/gitleaks" "$shims/just"

# missing TOOL: run the gate on a commit as if TOOL were installed nowhere;
# prints "exit|stdout".
missing() {
  python3 -I - "$hooks/executable_git-gate.py" "$1" "$repo" 2>"$work/stderr" <<'EOF'
import contextlib, importlib.util, io, json, sys
path, tool, repo = sys.argv[1:]
spec = importlib.util.spec_from_file_location("gate", path)
gate = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gate)
find = gate.find
gate.find = lambda name: None if name == tool else find(name)
sys.stdin = io.StringIO(json.dumps({"tool_input": {"command": "git commit -m x"}, "cwd": repo}))
out, status = io.StringIO(), 0
with contextlib.redirect_stdout(out):
    try:
        gate.main()
    except SystemExit as exit:
        status = exit.code
print(f"{status}|{out.getvalue().strip()}", end="")
EOF
}
check 'without gitleaks, the commit is blocked' '2|' "$(missing gitleaks)"
check 'the block says gitleaks is missing' yes "$(has 'gitleaks was not found' "$work/stderr")"
skipped="$(missing just)"
check 'without just, the commit goes ahead' 0 "${skipped%%|*}"
check 'and the user is told just check was skipped' yes \
  "$(grep -qF 'did not run' <<<"$(jq -r '.systemMessage' <<<"${skipped#*|}")" && echo yes || echo no)"

# Git aliases are followed, the dotfiles' `git amend` first.
git config --global alias.amend "$(git config -f "$root/home/dot_config/git/config" --get alias.amend)"
git config --global alias.fix amend
git config --global alias.st 'status -sb'
git config --global alias.save '!git add -A && git commit -m save'
rm "$repo/ok"
check 'git amend runs the commit gate' '2|' "$(gate 'git amend')"
check 'an alias of a commit alias runs the commit gate' '2|' "$(gate 'git -C . fix')"
check 'a shell alias that commits runs the commit gate' '2|' "$(gate 'git save')"
check 'an alias that does not commit is left alone' '0|' "$(gate 'git st')"
touch "$repo/ok"
check 'git amend passes once the check passes' '0|' "$(gate 'git amend')"

git -C "$repo" remote add origin https://github.com/OwnUser/project.git
git -C "$repo" switch -qc feature
check 'pushing a branch of an own repository is left to auto mode' '0|' "$(gate 'git push -u origin feature')"
git -C "$repo" remote set-url origin git@github.com:someone/else.git
check 'a push outside push-allowed asks' '0|ask' "$(gate 'git push origin feature')"
git -C "$repo" remote set-url origin https://github.com/OwnUser/fork-project.git
check 'a push to a fork asks' '0|ask' "$(gate 'git push origin feature')"
git -C "$repo" remote set-url origin https://github.com/OwnUser/project.git

mkdir -p "$repo/.github/workflows" && touch "$repo/.github/workflows/ci.yml"
git -C "$repo" add -A && git -C "$repo" commit -qm 'add CI'
sha="$(git -C "$repo" rev-parse HEAD)"
git -C "$repo" switch -q main && git -C "$repo" merge -q --ff-only feature
check 'merging a branch without a CI run asks' '0|ask' "$(gate 'git push origin main')"
echo failure >"$CI_DIR/$sha"
check 'merging a branch whose CI failed asks' '0|ask' "$(gate 'git push')"
echo success >"$CI_DIR/$sha"
check 'merging a branch whose CI passed is left to auto mode' '0|' "$(gate 'git push origin main')"
check 'force-pushing the default branch asks' '0|ask' "$(gate 'git push --force origin main')"
git config --global alias.fpush 'push --force'
check 'force-pushing the default branch through an alias asks' '0|ask' "$(gate 'git fpush origin main')"
git config --global alias.ship '!git push origin HEAD'
check 'a shell alias that pushes asks' '0|ask' "$(gate 'git ship')"
git -C "$repo" branch -qd feature
echo fix >>"$repo/ok" && git -C "$repo" commit -qam 'small fix'
check 'a small fix committed on main is left to auto mode' '0|' "$(gate "git -C $repo push" /)"
finish
