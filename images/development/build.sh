#!/usr/bin/env bash
# Builds the development image as DEV_IMAGE on FOUNDATION (images/README.md#foundation),
# or takes DEVELOPMENT_CACHE, a published one, when it was made from the same
# recipe: the foundation's, and INPUTS, the files that the image is made from.
# With --cached, only takes it, and fails without one, so that make builds the
# foundation first.
# Usage: build.sh [--cached] INPUTS... (called by make development)
set -euo pipefail
cd "$(dirname "$0")/../.."
: "${ENGINE:?}" "${DEV_IMAGE:?}"
cached=
if [[ ${1:-} == --cached ]]; then cached=1; shift; fi

recipe=$({ images/foundation/recipe.sh; cat "$@"; } | sha256sum | cut -d ' ' -f 1)

# ENGINE is unquoted on purpose: it may be a command with arguments, e.g. "sudo podman".
if [[ -n ${DEVELOPMENT_CACHE:-} ]] && $ENGINE pull -q "$DEVELOPMENT_CACHE" >/dev/null 2>&1 &&
  [[ $($ENGINE image inspect --format '{{index .Config.Labels "software.shapebit.development.recipe"}}' \
    "$DEVELOPMENT_CACHE") == "$recipe" ]]; then
  $ENGINE tag "$DEVELOPMENT_CACHE" "$DEV_IMAGE"
  exit 0
fi
[[ -z $cached ]] || exit 1

: "${FOUNDATION:?}"
# Without Docker's provenance attestation, as the foundation (images/foundation/build.sh).
BUILDX_NO_DEFAULT_ATTESTATIONS=1 $ENGINE build -t "$DEV_IMAGE" --build-arg FOUNDATION="$FOUNDATION" \
  --build-arg RECIPE="$recipe" -f images/development/Containerfile --build-context images=images packages
