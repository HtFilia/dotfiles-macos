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

# hook NAME COMMAND CWD: run a PreToolUse hook; prints "exit|stdout".
hook() {
  local out status=0
  out="$(jq -n --arg c "$2" --arg d "$3" '{hook_event_name: "PreToolUse", tool_name: "Bash", tool_input: {command: $c}, cwd: $d}' |
    "$hooks/$1" 2>"$work/stderr")" || status=$?
  printf '%s|%s' "$status" "$(jq -r '.hookSpecificOutput.permissionDecision // empty' <<<"${out:-{\}}")"
}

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
rm "$repo/settings.py"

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
git -C "$repo" branch -qd feature
echo fix >>"$repo/ok" && git -C "$repo" commit -qam 'small fix'
check 'a small fix committed on main is left to auto mode' '0|' "$(gate "git -C $repo push" /)"
finish
