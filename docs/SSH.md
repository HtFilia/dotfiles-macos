# SSH hosts and identities

The managed, private `~/.ssh/config` starts with `Include ~/.ssh/config.local`,
so hosts and identities for this Mac come first and win, then defines
GitHub. chezmoi never touches `config.local` or any key.

## GitHub key

GitHub uses a dedicated key, `~/.ssh/github`, and only that key
(`IdentitiesOnly yes`, public key authentication only). `AddKeysToAgent yes`
adds it to the SSH agent that macOS starts for the login session, on first
use.

```sh
ssh-keygen -t ed25519 -f ~/.ssh/github
gh auth login --git-protocol ssh   # or, when already logged in: gh auth refresh -s admin:public_key
gh ssh-key add ~/.ssh/github.pub
ssh -T git@github.com              # authenticates and records GitHub's host key; GitHub offers no shell
```

Adding a key from the command line needs gh's `admin:public_key` scope,
which `gh auth refresh` asks for in the browser.

Git reaches GitHub over SSH for every operation, fetches included (see
[Git](GIT.md)), so the key must exist before `chezmoi update`, a clone from
GitHub, or Neovim's plugin manager can work. The first apply's install
scripts are the exception: they fetch public sources over HTTPS.

## Other hosts and accounts

Put servers in `~/.ssh/config.local`:

```sshconfig
Host dev-vps
    HostName your-server.example
    User your-user
    IdentityFile ~/.ssh/id_ed25519_vps
    IdentitiesOnly yes
    ServerAliveInterval 30
    ServerAliveCountMax 3
```

A line another tool asks you to add to `~/.ssh/config`, such as an
`Include` of its own file, goes in `~/.ssh/config.local` too. A second
GitHub account on the same Mac uses a host alias there; see
[local overrides](LOCAL-OVERRIDES.md#ssh-a-second-github-account).

```sh
chmod 700 ~/.ssh && chmod 600 ~/.ssh/config.local
```

Host key verification keeps OpenSSH's defaults: check the fingerprints of
new or changed servers through a trusted channel. Agent forwarding is not
enabled. Rex sets `TERM=xterm-256color`, which every server knows, so a
remote host needs no extra terminfo entry.
