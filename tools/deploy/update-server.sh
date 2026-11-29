#!/usr/bin/env bash
# Runs on the Lightsail server as the forced command of GitHub's deploy key (README, "Deploying to Lightsail").
# The deploy job sends the commit it tested; this fast-forwards the clone to it and rebuilds the container.
# The braces make bash read the whole script before running it, so a pull that changes this file is safe.
{
  set -euo pipefail
  sha="${SSH_ORIGINAL_COMMAND:-}"
  [[ "$sha" =~ ^[0-9a-f]{40}$ ]] || { echo "expected a 40-character commit SHA" >&2; exit 2; }

  cd "$(dirname "$(realpath "$0")")/../.."
  exec 9>/tmp/svaion-deploy.lock
  flock 9   # one deploy at a time

  git fetch --quiet origin main
  git merge-base --is-ancestor "$sha" origin/main || { echo "$sha is not on main" >&2; exit 2; }
  git merge --ff-only --quiet "$sha"   # an older commit than the one deployed is a no-op, never a rollback

  # The image runs npm test before building; --wait fails unless the new container reports healthy.
  docker compose up --build --detach --wait
  docker image prune --force > /dev/null
  echo "deployed $(git rev-parse --short HEAD)"
  exit
}
