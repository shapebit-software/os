#!/usr/bin/env bash
# Prints the foundation's recipe: a hash of everything it is made from but
# Fedora's packages themselves. A published foundation, or a development image
# made on one, is taken instead of a build only with the same recipe.
# Usage: recipe.sh (called by build.sh here and in images/development)
set -euo pipefail
cd "$(dirname "$0")/../.."
: "${FEDORA_VERSION:?}"
{
  echo "$FEDORA_VERSION"
  cat images/foundation/Containerfile
  cat packages/repositories/{hyprland.repo,third-party.repo} packages/repositories/third-party.asc
  images/foundation/requires.sh
} | sha256sum | cut -d ' ' -f 1
