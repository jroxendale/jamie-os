#!/usr/bin/env bash
# Configure a clone of this repository to track ublue-os/image-template
# as a read-only "upstream" remote. Safe to run more than once.

set -euo pipefail

UPSTREAM_URL="https://github.com/ublue-os/image-template.git"
OWN_REPOSITORY="jroxendale/jamie-os"

cd "$(git rev-parse --show-toplevel)"

if git remote get-url upstream >/dev/null 2>&1; then
  git remote set-url upstream "$UPSTREAM_URL"
else
  git remote add upstream "$UPSTREAM_URL"
fi

# Fetch only the main branch of the template.
git config remote.upstream.fetch '+refs/heads/main:refs/remotes/upstream/main'

# Make pushing to the template impossible from this clone.
git remote set-url --push upstream DISABLED-read-only

# Point the GitHub CLI at this repository, never the template.
if command -v gh >/dev/null 2>&1; then
  gh repo set-default "$OWN_REPOSITORY"
else
  echo "gh not found: run 'gh repo set-default $OWN_REPOSITORY' once it is installed."
fi

git fetch upstream --prune

echo "Upstream configured. New template commits:"
git log --oneline HEAD..upstream/main
