#!/usr/bin/env bash
# Git and SSH: the deployed git config and ssh config, and proof that a deploy
# leaves the real chezmoi config and state untouched.
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

real="$HOME/.config/chezmoi"
fingerprint() {
  local file
  for file in "$real/chezmoi.toml" "$real/chezmoistate.boltdb"; do
    [[ -f $file ]] && shasum -a 256 "$file"
  done
  return 0
}

dest="$(mktemp -d)"
trap 'rm -rf "$dest"' EXIT

before="$(fingerprint)"
deploy "$dest" >/dev/null
after="$(fingerprint)"

step 'Real chezmoi state'
check 'a deploy leaves the real config and state unchanged' "$before" "$after"

step 'Git'
git_config="$dest/.config/git/config"
check 'insteadOf rewrites https://github.com/' 'https://github.com/' "$(git config -f "$git_config" --get url.git@github.com:.insteadof)"
check 'no pushInsteadOf remains' '' "$(git config -f "$git_config" --get url.git@github.com:.pushinsteadof || true)"
check 'the delta palette is included' 'delta-palette' "$(git config -f "$git_config" --get-all include.path | grep -x 'delta-palette' || true)"
check 'the empty ~/.gitconfig exists' yes "$([[ -f $dest/.gitconfig ]] && echo yes || echo no)"
for file in attributes ignore difftastic delta-palette; do
  check "$file is deployed" yes "$([[ -f $dest/.config/git/$file ]] && echo yes || echo no)"
done

step 'SSH'
ssh_config="$dest/.ssh/config"
resolved="$(ssh -G -F "$ssh_config" github.com 2>/dev/null)"
check 'GitHub uses the dedicated key' 'identityfile ~/.ssh/github' "$(grep -x 'identityfile ~/.ssh/github' <<<"$resolved" || true)"
check 'only that key is offered' 'identitiesonly yes' "$(grep -x 'identitiesonly yes' <<<"$resolved" || true)"
check 'the ssh config is private (600)' 600 "$(stat -f %Lp "$ssh_config")"
check 'the ssh config includes the local file first' 'Include ~/.ssh/config.local' "$(grep -m1 -v '^#' "$ssh_config" | grep -v '^$' || true)"

finish
