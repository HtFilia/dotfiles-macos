# Tasks for this repository. `just` lists them.

# List recipes
default:
    @just --list

# Lint and scan the repository: actionlint, gitleaks, ShellCheck, shfmt, rendered templates
check:
    tests/repo.sh

# Install from scratch with the README commands, then check the Mac (CI only)
test:
    tests/install.sh

# Format the repository's shell scripts
fmt:
    shfmt -w scripts tests .githooks

# Show what `chezmoi apply` would change on this machine
diff:
    chezmoi diff

# Deploy to this machine, then check it
apply:
    chezmoi apply
    scripts/verify.sh

# Check this machine's tools and files
verify:
    scripts/verify.sh

# Compare each pinned release with the project's latest one
outdated:
    scripts/outdated.sh
