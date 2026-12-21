# Git configuration

The default branch name is `main`. Neovim edits commit messages and merge
files; delta pages diffs with bat's `ansi` syntax theme, which takes its
colours from the terminal palette, on Kiln Calm's green and red line
backgrounds (`~/.config/git/delta-palette`, generated from the palette).
Delta and Neovim must be on PATH for these integrations.

## Daily behaviour

Pull rebases local commits and automatically stashes dirty changes during
the rebase. Review conflicts when that stash is reapplied. Autosquash
supports fixup commits. Push defaults to the current branch, sets its
upstream on the first push, and includes annotated tags of the pushed
commits. Fetch prunes stale remote branches; it does not prune local tags.

Merge conflicts use `zdiff3`; diff uses the histogram algorithm and colours
moved lines. Rerere records conflict resolutions for reuse. Line endings use
`autocrlf=input`; a repository's own `.gitattributes` decides its rules.

The global ignore file lists only operating system and editor files (Finder
metadata, swap and backup files, `.idea/`). Build output, dependencies, logs,
virtual environments and `.env` files stay visible until a repository's own
`.gitignore` excludes them, so each project states its policy.

## Identity and authentication

The shared settings live in `~/.config/git/config`. Git reads three user
files, and for the same key the last one wins:

1. `~/.config/git/config`: the dotfiles.
2. `~/.gitconfig.local`, included at the end of that file: overrides you
   write by hand. chezmoi never creates or changes it.
3. `~/.gitconfig`: the machine's own file, where `git config --global` and
   setup tools write. chezmoi creates it once with a comment and never
   changes it again.

```sh
git config --global user.name 'Your Name'
git config --global user.email 'you@example.com'
```

Use conditional includes in `~/.gitconfig.local` for separate identities; see
[local overrides](LOCAL-OVERRIDES.md#git-a-work-identity-for-work-repositories).

All GitHub traffic goes over SSH, fetches included:
`url."git@github.com:".insteadOf = https://github.com/` rewrites every
GitHub HTTPS URL, with the key chosen in [SSH](SSH.md). Private
repositories then fetch with no HTTPS credential, and `gh`, logged in with
`--git-protocol ssh`, clones over SSH too. `chezmoi init` clones this
repository over HTTPS because it runs before the Git config is deployed, and
the install scripts that fetch public sources (Neovim's plugins and parsers,
the Claude Code plugins) skip that config (`GIT_CONFIG_GLOBAL=/dev/null`), so
the first apply needs no key. Every later `chezmoi update` uses SSH, and so
does anything else that clones from GitHub, `:Lazy update` included: the
[install](../README.md#install) creates the key right after the first apply.

## Internal aliases

`git s`, `lg`, `lga`, `last`, `br` and `aliases` show status, logs and the
alias list. `git undo` soft-resets one commit; `git amend` amends without
editing its message. These change local history, so check whether a commit
has already been shared.

`git cleanup [BASE]` deletes branches merged into the given base, by default
the remote's default branch (`main` when there is no remote), and keeps
`main`, `master` and `develop`. Git refuses to delete a checked-out branch.
It runs only when you call it.

For a one-off side-by-side diff:

```sh
git -c delta.side-by-side=true diff
```

`git mergetool` opens the local, remote and merged files in Neovim's diff
mode.

## difftastic

`~/.config/git/difftastic`, included before `~/.gitconfig.local`, adds
syntax-aware diffs that compare code structure rather than lines:
`git dft [REV]` runs it as a difftool, `git dlg` shows the log with its
diffs and `git dshow REV` one commit. Plain `git diff` still pages through
delta.

## Signed commits

Git can sign commits with the SSH key that already authenticates to GitHub.
The setting goes in `~/.gitconfig.local`:

```ini
[gpg]
    format = ssh
[user]
    signingkey = ~/.ssh/github.pub
[commit]
    gpgsign = true
```

Add the same public key to GitHub a second time, as a signing key, for the
"Verified" badge: `gh ssh-key add ~/.ssh/github.pub --type signing` (after
`gh auth refresh -s admin:ssh_signing_key`).
