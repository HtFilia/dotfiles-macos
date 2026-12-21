#!/usr/bin/env -S python3 -I
"""Claude Code PreToolUse hook for Bash calls that run git.

Commit gate: before `git commit`, run directly or through a Git alias such as
the dotfiles' `git amend`, gitleaks scans the uncommitted changes (staged,
unstaged and untracked, since `git add` often runs in the same call) and the
repository's `just check` runs if its justfile has that recipe. A failure
blocks the call (exit 2) and Claude sees why. The gate fails closed: input it
cannot read, gitleaks missing, and a command that fails or runs out of time
block the commit too, with the reason, as a commit it could not check must not
go through. Without just, `just check` is skipped and the user is told.

The gate has one deadline, GIT_GATE_DEADLINE seconds (240 at most and by
default), shared by every command it runs. It is below the hook's timeout in
settings.json (300 s), so the gate stops and blocks before Claude Code gives up
on it; settings.json also blocks the call when the hook fails or times out
(`onFailure`).

Push gate: asks the user (permissionDecision "ask") before a push that goes
outside the repositories listed in ~/.claude/push-allowed (OWNER/REPO globs,
`#` comments), to a fork, to every branch at once, force-pushes the default
branch, or brings into the default branch a branch whose CI has not passed;
a shell alias (`!...`) that pushes always asks. It never approves: an
approval would cover the whole command line and skip auto mode's review of
the rest. Any error or timeout in the push gate asks too.

Out of scope: git called in ways meant to evade the parser, such as
`env git`, `command git`, an absolute path to git or `bash -c`.
"""

from __future__ import annotations

import contextlib
import fnmatch
import json
import os
import re
import shlex
import shutil
import signal
import subprocess
import sys
import tempfile
import time
from pathlib import Path

PUSH_ALLOWED = Path.home() / ".claude" / "push-allowed"
BREW_BIN = "/opt/homebrew/bin"  # a hook's PATH may lack Homebrew
DEFAULT_DEADLINE = 240  # seconds; the hook's own timeout in settings.json is 300
SEPARATORS = {"&&", "||", ";", "|", "|&", "&", "(", ")"}
HEREDOC = re.compile(r"<<-?\s*(['\"]?)([A-Za-z_][A-Za-z0-9_]*)\1")
GITHUB_REPO = re.compile(r"github\.com[:/]+([^/]+)/([^/]+?)(?:\.git)?/?$")
CI_PASSED = {"success", "skipped", "neutral"}
ALIAS_NAME = re.compile(r"[A-Za-z][A-Za-z0-9-]*")
MAX_ALIAS_DEPTH = 10


def deadline_seconds() -> float:
    """GIT_GATE_DEADLINE when it is a number of seconds below the default."""
    try:
        seconds = float(os.environ.get("GIT_GATE_DEADLINE", ""))
    except ValueError:
        return DEFAULT_DEADLINE
    return seconds if 0 < seconds < DEFAULT_DEADLINE else DEFAULT_DEADLINE


LIMIT = deadline_seconds()
DEADLINE = time.monotonic() + LIMIT


class OutOfTime(Exception):
    """The gate's deadline passed while one of its commands ran."""

    def __init__(self, args: list[str]) -> None:
        command = " ".join([Path(args[0]).name, *args[1:]])
        super().__init__(f"the git gate did not finish within {LIMIT:g} s: `{command[:200]}` was still running")


def run(args: list[str], cwd: str) -> subprocess.CompletedProcess[str]:
    """Run a command with the time left before the gate's deadline."""
    left = DEADLINE - time.monotonic()
    if left <= 0:
        raise OutOfTime(args)
    with subprocess.Popen(
        args,
        cwd=cwd,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        errors="replace",
        start_new_session=True,
    ) as process:
        try:
            stdout, stderr = process.communicate(timeout=left)
        except subprocess.TimeoutExpired:
            # Its whole process group: `just check` runs other commands.
            with contextlib.suppress(ProcessLookupError):
                os.killpg(process.pid, signal.SIGKILL)
            process.wait()
            raise OutOfTime(args) from None
    return subprocess.CompletedProcess(args, process.returncode, stdout, stderr)


def git(cwd: str, *args: str) -> str:
    result = run(["git", *args], cwd)
    if result.returncode != 0:
        raise RuntimeError(f"git {' '.join(args)}: {result.stderr.strip()}")
    return result.stdout.strip()


def find(tool: str) -> str | None:
    """TOOL's path, from PATH or else from Homebrew."""
    return shutil.which(tool) or shutil.which(tool, path=BREW_BIN)


def strip_heredocs(command: str) -> str:
    """Drop heredoc bodies: a commit message may mention `git push`."""
    kept, pending = [], []
    for line in command.split("\n"):
        if pending:
            if line.strip() == pending[0]:
                pending.pop(0)
            continue
        kept.append(line)
        pending.extend(match.group(2) for match in HEREDOC.finditer(line))
    return "\n".join(kept)


def segments(command: str) -> list[list[str]]:
    """Split a command line into simple commands at shell operators."""
    lexer = shlex.shlex(strip_heredocs(command).replace("\n", " ; "), posix=True, punctuation_chars=True)
    lexer.whitespace_split = True
    parts: list[list[str]] = [[]]
    for token in lexer:
        if token in SEPARATORS:
            parts.append([])
        else:
            parts[-1].append(token)
    return [part for part in parts if part]


def resolve(path: str, cwd: str) -> str:
    return os.path.normpath(os.path.join(cwd, os.path.expandvars(os.path.expanduser(path))))


def skip_options(words: list[str], where: str) -> tuple[int, str]:
    """Index of the subcommand after git's own options, and the directory -C names."""
    index = 0
    while index < len(words) and words[index].startswith("-"):
        option = words[index]
        if option == "-C" and index + 1 < len(words):
            where = resolve(words[index + 1], where)
            index += 2
        elif option in ("-c", "--git-dir", "--work-tree", "--namespace") and index + 1 < len(words):
            index += 2
        else:
            index += 1
    return index, where


def git_alias(name: str, where: str) -> str | None:
    """The value of the Git alias NAME as seen from WHERE, or None."""
    if not ALIAS_NAME.fullmatch(name):
        return None
    # A directory the command creates first does not exist yet: global config.
    result = run(["git", "config", "--get", f"alias.{name}"], where if os.path.isdir(where) else "/")
    if result.returncode == 1:
        return None
    if result.returncode != 0:
        raise RuntimeError(f"git config --get alias.{name}: {result.stderr.strip()}")
    return result.stdout.strip()


def subcommand_calls(words: list[str], where: str, depth: int) -> list[tuple[str, str, list[str]]]:
    """The commits and pushes that `git WORDS` runs, following aliases."""
    if not words:
        return []
    name, args = words[0], words[1:]
    if name in ("commit", "push"):
        return [(name, where, args)]
    value = git_alias(name, where) if depth < MAX_ALIAS_DEPTH else None
    if value is None:
        return []
    if value.startswith("!"):
        # A shell command, given the arguments too: it commits or pushes if it
        # says so, or runs an alias that does.
        body = value[1:]
        try:
            kinds = {kind for kind, _, _ in git_calls(body, where, depth + 1)}
        except ValueError:
            kinds = set()
        calls: list[tuple[str, str, list[str]]] = []
        if "commit" in kinds or re.search(r"\bcommit\b", body):
            calls.append(("commit", where, []))
        if kinds & {"push", "shell push"} or re.search(r"\bpush\b", body):
            calls.append(("shell push", where, [name, value]))
        return calls
    try:
        expansion = shlex.split(value)
    except ValueError:
        expansion = value.split()
    index, where = skip_options(expansion, where)
    return subcommand_calls(expansion[index:] + args, where, depth + 1)


def git_calls(command: str, cwd: str, depth: int = 0) -> list[tuple[str, str, list[str]]]:
    """(kind, directory, arguments) of each commit and push the command line runs.

    kind is "commit", "push", or "shell push" for a shell alias that pushes,
    whose arguments are then the alias's name and value.
    """
    calls = []
    for words in segments(command):
        while words and re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*=.*", words[0]):
            words = words[1:]
        if not words:
            continue
        if words[0] == "cd":
            cwd = resolve(words[1] if len(words) > 1 else "~", cwd)
            continue
        if words[0] != "git":
            continue
        index, where = skip_options(words[1:], cwd)
        calls += subcommand_calls(words[1 + index :], where, depth)
    return calls


def has_recipe(just: str, justfile: Path, recipe: str) -> bool:
    result = run([just, "--justfile", str(justfile), "--summary"], str(justfile.parent))
    if result.returncode != 0:
        raise RuntimeError(f"just could not read {justfile}: {result.stderr.strip()}")
    return recipe in result.stdout.split()


def gitleaks(program: str, args: list[str], cwd: str) -> str:
    """Findings of one gitleaks run, or "" when it found none."""
    result = run([program, *args, "--redact", "--no-banner", "--no-color", "--log-level", "error", "-v"], cwd)
    if result.returncode == 0:
        return ""
    if result.returncode == 1:
        return (result.stdout + result.stderr).strip()
    raise RuntimeError(f"gitleaks failed (exit {result.returncode}): {result.stderr.strip()}")


def scan_secrets(program: str, root: str) -> str:
    reports = [
        gitleaks(program, ["git", "--pre-commit", "--staged", root], root),
        gitleaks(program, ["git", "--pre-commit", root], root),
    ]
    untracked = [name for name in git(root, "ls-files", "--others", "--exclude-standard", "-z").split("\0") if name]
    if untracked:
        with tempfile.TemporaryDirectory() as copy:
            for name in untracked:
                source = Path(root, name)
                if source.is_file() and source.stat().st_size < 5_000_000:
                    target = Path(copy, name)
                    target.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copyfile(source, target)
            config = Path(root, ".gitleaks.toml")
            extra = ["--config", str(config)] if config.exists() else []
            reports.append(gitleaks(program, ["dir", *extra, copy], root).replace(copy + "/", ""))
    return "\n".join(report for report in reports if report)


def commit_gate(cwd: str, notes: list[str]) -> list[str]:
    """Why a commit in CWD must not go ahead; a skipped check adds to NOTES.

    Raises when it cannot check: the caller blocks the commit then too.
    """
    try:
        root = git(cwd, "rev-parse", "--show-toplevel")
    except (RuntimeError, FileNotFoundError, NotADirectoryError):
        return []  # not a repository, or not one yet: git itself will refuse the commit
    problems = []
    program = find("gitleaks")
    if program is None:
        problems.append(
            f"gitleaks was not found on PATH or in {BREW_BIN}, so the uncommitted changes could not be "
            "scanned for secrets. Ask the user to install it (it is in the dotfiles' Brewfile)."
        )
    else:
        leaks = scan_secrets(program, root)
        if leaks:
            problems.append("gitleaks found a secret in the uncommitted changes:\n" + leaks)
    justfile = next((Path(root, name) for name in ("justfile", "Justfile", ".justfile") if Path(root, name).exists()), None)
    if justfile:
        just = find("just")
        if just is None:
            notes.append(f"`just check` did not run before this commit in {root}: just was not found on PATH or in {BREW_BIN}.")
        elif has_recipe(just, justfile, "check"):
            result = run([just, "--justfile", str(justfile), "check"], root)
            if result.returncode != 0:
                tail = (result.stdout + result.stderr).strip().splitlines()[-60:]
                problems.append("`just check` failed:\n" + "\n".join(tail))
    return problems


def allowed_repositories() -> list[str]:
    if not PUSH_ALLOWED.exists():
        return []
    lines = (line.split("#", 1)[0].strip() for line in PUSH_ALLOWED.read_text().splitlines())
    return [line for line in lines if line]


def gh_json(args: list[str], cwd: str):
    result = run(["gh", *args], cwd)
    if result.returncode != 0:
        raise RuntimeError(f"gh {' '.join(args[:2])}: {result.stderr.strip()}")
    return json.loads(result.stdout)


def ci_problem(repository: str, sha: str, root: str) -> str:
    """Why the CI of `sha` has not passed, or "" when it has (or there is no CI)."""
    if not git(root, "ls-tree", "--name-only", sha, ".github/workflows/"):
        return ""
    runs = gh_json(["run", "list", "--repo", repository, "--commit", sha, "--json", "name,status,conclusion"], root)
    short = sha[:9]
    if not runs:
        return f"no CI run found for {short}: push the branch and watch its CI first"
    if any(run["status"] != "completed" for run in runs):
        return f"CI is still running for {short}"
    failed = sorted({run["name"] for run in runs if run["conclusion"] not in CI_PASSED})
    return f"CI failed for {short} ({', '.join(failed)})" if failed else ""


def push_gate(cwd: str, args: list[str]) -> list[str]:
    root = git(cwd, "rev-parse", "--show-toplevel")
    options = [arg for arg in args if arg.startswith("-")]
    positional = [arg for arg in args if not arg.startswith("-")]
    if any(option in ("--all", "--mirror") for option in options):
        return ["it pushes every branch at once"]
    if positional:
        remote = positional[0]
    else:
        upstream = run(["git", "rev-parse", "--abbrev-ref", "--symbolic-full-name", "@{u}"], root)
        remote = upstream.stdout.strip().split("/", 1)[0] if upstream.returncode == 0 else "origin"
    url = run(["git", "remote", "get-url", remote], root)
    url = url.stdout.strip() if url.returncode == 0 else remote
    match = GITHUB_REPO.search(url)
    if not match:
        return [f"{url} is not a GitHub repository listed in {PUSH_ALLOWED}"]
    repository = f"{match.group(1)}/{match.group(2)}"
    if not any(fnmatch.fnmatch(repository.lower(), pattern.lower()) for pattern in allowed_repositories()):
        return [f"{repository} is not listed in {PUSH_ALLOWED}"]
    info = gh_json(["repo", "view", repository, "--json", "isFork,defaultBranchRef"], root)
    if info.get("isFork"):
        return [f"{repository} is a fork"]
    default = (info.get("defaultBranchRef") or {}).get("name") or "main"
    deleting = any(option in ("-d", "--delete") for option in options)
    forcing = any(option in ("-f", "--force") or option.startswith("--force-with-lease") for option in options)
    current = git(root, "rev-parse", "--abbrev-ref", "HEAD")
    refspecs = positional[1:] or [current]
    reasons = []
    for refspec in refspecs:
        plus = refspec.startswith("+")
        source, _, target = refspec.lstrip("+").partition(":")
        target = (target or source).removeprefix("refs/heads/")
        if target == "HEAD":
            target = current
        if deleting or not source or target != default:
            continue
        if plus or forcing:
            reasons.append(f"it force-pushes {default}")
            continue
        sha = git(root, "rev-parse", f"{source}^{{commit}}")
        parents = git(root, "rev-list", "--parents", "-n", "1", sha).split()
        if len(parents) > 2:
            merged = parents[2]
        else:
            others = [name for name in git(root, "for-each-ref", "--points-at", sha, "--format=%(refname:short)", "refs/heads").split() if name != default]
            merged = sha if others else ""
        problem = ci_problem(repository, merged, root) if merged else ""
        if problem:
            reasons.append(problem)
    return reasons


def block(message: str) -> None:
    print(message, file=sys.stderr)
    sys.exit(2)


def main() -> None:
    try:
        data = json.load(sys.stdin)
        command = (data.get("tool_input") or {}).get("command", "")
        cwd = data.get("cwd") or os.getcwd()
    except Exception as error:  # noqa: BLE001 - whatever it is, the call goes unchecked unless blocked
        block(f"Git gate (~/.claude/hooks/git-gate.py): could not read the hook input ({error}), so the call is blocked.")
    try:
        calls = git_calls(command, cwd)
    except ValueError:  # unbalanced quotes: git will most likely refuse it too
        calls = [(name, cwd, []) for name in ("commit", "push") if re.search(rf"\bgit\b.*\b{name}\b", command)]
    except Exception as error:  # noqa: BLE001 - a commit could hide in what was not read
        block(f"Git gate (~/.claude/hooks/git-gate.py): could not read this command ({error}), so the call is blocked.")
    notes: list[str] = []
    checked = set()
    for kind, where, _ in calls:
        if kind != "commit" or where in checked:
            continue
        checked.add(where)
        try:
            problems = commit_gate(where, notes)
        except Exception as error:  # noqa: BLE001 - fail closed: an unchecked commit is blocked
            problems = [f"The commit gate could not check this commit: {error}."]
        if problems:
            block("Commit blocked by the commit gate (~/.claude/hooks/git-gate.py).\n\n" + "\n\n".join(problems))
    reasons = []
    for kind, where, args in calls:
        if kind == "shell push":
            reasons.append(f"`git {args[0]}` is a shell alias that pushes ({args[1]})")
        elif kind == "push":
            try:
                reasons += push_gate(where, args)
            except Exception as error:  # noqa: BLE001 - any failure must ask, never let the push through unchecked
                reasons.append(f"the push gate could not check this push: {error}")
    output: dict = {}
    if notes:
        print("\n".join(notes), file=sys.stderr)
        output["systemMessage"] = "Git gate: " + " ".join(notes)
    if reasons:
        output["hookSpecificOutput"] = {
            "hookEventName": "PreToolUse",
            "permissionDecision": "ask",
            "permissionDecisionReason": "Push gate: " + "; ".join(reasons) + ".",
        }
    if output:
        print(json.dumps(output))


if __name__ == "__main__":
    main()
