#!/usr/bin/env bash
# Builds a bootable image in two phases: the unsealed image from CONTAINERFILE,
# with packages/ as the build context and image/ as the context `image`, then
# IMAGE, sealed with its signed UKI (the seal stage of image/Containerfile;
# README.md#sealing). Saves the result as
# the OCI archive ARCHIVE, which bootc installs from. The system image, the
# installer medium and the update test's builds are all sealed so.
# Usage: seal.sh CONTAINERFILE IMAGE ARCHIVE [BUILD_OPTION...]
#        (called by `make image` and `make installer`; the build options go to
#        the first phase).
set -euo pipefail
: "${ENGINE:?}" "${BUILD:?}" "${KEYS_DIR:?}" "${SIGNING_KEY:?}"
containerfile=$1 image=$2 archive=$3
shift 3

unsealed=$image-unsealed
unsealed_archive=$BUILD/unsealed.tar
trap 'rm -f "$unsealed_archive"' EXIT
mkdir -p "$BUILD"

# ENGINE is unquoted on purpose: it may be a command with arguments, e.g. "sudo podman".
# bootc reads images from OCI archives, so they work with any engine's storage.
# Docker always saves OCI layout; Podman needs --format.
save() {
  local args=()
  if $ENGINE save --help | grep -q -- --format; then
    args=(--format oci-archive)
  fi
  $ENGINE save "${args[@]}" -o "$2" "$1"
}

secrets=(
  --secret "id=signing.key,src=$KEYS_DIR/$SIGNING_KEY-secureboot.key"
  --secret "id=signing.crt,src=$KEYS_DIR/$SIGNING_KEY-secureboot.crt"
  --secret "id=pcr.key,src=$KEYS_DIR/$SIGNING_KEY-pcr.key"
)
# Build caches ignore secret contents; KEYS_ID makes signing steps rerun when
# a key changes.
keys_id=$({ cat "$KEYS_DIR/$SIGNING_KEY-secureboot.crt"; openssl pkey -in "$KEYS_DIR/$SIGNING_KEY-pcr.key" -pubout; } |
  sha256sum | cut -d ' ' -f 1)

$ENGINE build --build-arg KEYS_ID="$keys_id" "${secrets[@]}" "$@" -f "$containerfile" -t "$unsealed" \
  --build-context image=image --build-context license-texts=LICENSES packages

# The digest comes from the image as `bootc install` reads it: imported into
# container storage (an anonymous volume) from an OCI archive.
save "$unsealed" "$unsealed_archive"
digest=$($ENGINE run --rm --privileged \
  -v "$(realpath "$unsealed_archive"):/image.tar:ro" \
  -v /var/lib/containers \
  "$unsealed" \
  bash -c 'skopeo copy -q oci-archive:/image.tar containers-storage:localhost/unsealed &&
           bootc container compute-composefs-digest-from-storage localhost/unsealed' |
  tail -n 1)
[[ $digest =~ ^[0-9a-f]{128}$ ]] || { echo "error: bad composefs digest: $digest" >&2; exit 1; }

# The seal stage starts from the unsealed image alone, but the engine reads
# every FROM, and the foundation's BASE has no default (image/Containerfile).
$ENGINE build --build-arg UNSEALED="$unsealed" --build-arg COMPOSEFS_DIGEST="$digest" --build-arg KEYS_ID="$keys_id" \
  --build-arg BASE=scratch "${secrets[@]}" -f image/Containerfile --target seal -t "$image" packages
save "$image" "$archive"
