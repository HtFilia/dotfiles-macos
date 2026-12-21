#!/usr/bin/env bash
# Install the dotfiles from scratch with the README commands, from a clone of
# the committed HEAD, then check the machine with tests/machine.sh. It installs
# into the home directory and Homebrew of the machine it runs on, so it runs
# only on a GitHub Actions runner (CI=true and GITHUB_ACTIONS=true);
# .github/workflows/ci.yml names the tested commit's branch first.
set -euo pipefail
if [[ "${CI:-}" != true || "${GITHUB_ACTIONS:-}" != true ]]; then
  echo 'tests/install.sh only runs in CI' >&2
  exit 1
fi
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# chezmoi clones the checked-out branch, and chezmoi update pulls it again.
git -C "$root" symbolic-ref -q HEAD >/dev/null || {
  echo 'tests/install.sh: the checkout has no branch; run git switch -c ci-test first' >&2
  exit 1
}
printf '== Runner: macOS %s on %s, %s\n' "$(sw_vers -productVersion)" "$(uname -m)" "$(brew --version | sed -n 1p)"

# A runner is not a fresh Mac: its Homebrew may already link, where a Brewfile
# formula links, a versioned formula (node@24 owns /opt/homebrew/bin/node) or
# a formula the Brewfile one conflicts with. brew bundle would then fail to
# link the Brewfile's formula, or refuse to install it. Unlink those first; a
# fresh Mac has none of them.
formulae=()
while IFS= read -r name; do formulae+=("$name"); done < <(sed -nE 's/^brew "([^"]+)".*/\1/p' "$root/Brewfile")
in_the_way=()
while IFS= read -r keg; do
  if [[ " ${formulae[*]} " == *" ${keg%@*} "* ]]; then in_the_way+=("$keg"); fi
done < <(brew list --formula -1 | grep '@' || true)
while IFS= read -r name; do in_the_way+=("$name"); done < <(
  brew info --json=v2 --formula "${formulae[@]}" | jq -r '.formulae[].conflicts_with[]'
)
linked="$(brew --prefix)/var/homebrew/linked"
for name in ${in_the_way[@]+"${in_the_way[@]}"}; do
  if [[ -L $linked/$name ]]; then brew unlink "$name"; fi
done

install="$("$root/tests/readme-install.sh" macos "file://$root")"
printf '== Install\n%s\n' "$install"
(cd "$HOME" && bash -euo pipefail -c "$install")

# The checks come from chezmoi's own clone, as on a real machine.
source_dir="$(chezmoi source-path)"
bash "$source_dir/../tests/machine.sh"
printf '\n== The install passed\n'
