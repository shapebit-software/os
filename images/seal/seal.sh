#!/usr/bin/env bash
# Builds a bootable image in two phases: the unsealed image from CONTAINERFILE,
# with packages/ as the build context, images/ as the context `images`, and
# LICENSES/ as `license-texts`, then IMAGE, sealed with its signed UKI
# (images/seal/Containerfile; ../README.md#build). Saves the result as
# the OCI archive ARCHIVE, which bootc installs from. The system image, the
# installer medium and the update test's builds are all sealed so.
# Usage: seal.sh CONTAINERFILE IMAGE ARCHIVE [BUILD_OPTION...]
#        (called by `make desktop` and `make medium`; the build options go to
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

# A release is signed only by a key of the CA whose certificate is committed,
# the one people enroll and the guide shows the fingerprint of.
committed=images/seal/release-secureboot-ca.crt
if [[ $SIGNING_KEY == release ]] && ! cmp -s "$committed" "$KEYS_DIR/release-secureboot-ca.crt"; then
  echo "error: $KEYS_DIR/release-secureboot-ca.crt is not $committed" >&2
  exit 1
fi

secrets=(
  --secret "id=signing.key,src=$KEYS_DIR/$SIGNING_KEY-secureboot.key"
  --secret "id=signing.crt,src=$KEYS_DIR/$SIGNING_KEY-secureboot.crt"
  --secret "id=ca.crt,src=$KEYS_DIR/$SIGNING_KEY-secureboot-ca.crt"
  --secret "id=pcr.key,src=$KEYS_DIR/$SIGNING_KEY-pcr.key"
)
# Build caches ignore secret contents; KEYS_ID makes signing steps rerun when
# a key changes.
keys_id=$({ cat "$KEYS_DIR/$SIGNING_KEY-secureboot-ca.crt" "$KEYS_DIR/$SIGNING_KEY-secureboot.crt"; openssl pkey -in "$KEYS_DIR/$SIGNING_KEY-pcr.key" -pubout; } |
  sha256sum | cut -d ' ' -f 1)
# The PCR key's fingerprint, the SHA-256 of its public key as the UKI carries
# it and the disk's TPM2 slot keeps it: a label of the sealed image, which the
# update metadata names (release/metadata).
pcr_key=$(openssl pkey -in "$KEYS_DIR/$SIGNING_KEY-pcr.key" -pubout | sha256sum | cut -d ' ' -f 1)

$ENGINE build --build-arg KEYS_ID="$keys_id" "${secrets[@]}" "$@" -f "$containerfile" -t "$unsealed" \
  --build-context images=images --build-context license-texts=LICENSES packages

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

# The seal stage starts from the unsealed image alone; the keys are only in a
# stage on the Fedora image its foundation was built from.
base=$($ENGINE image inspect --format '{{index .Config.Labels "software.shapebit.foundation.base"}}' "$unsealed")
[[ $base == *@sha256:* ]] || { echo "error: $unsealed names no Fedora base image by digest: $base" >&2; exit 1; }
$ENGINE build --build-arg UNSEALED="$unsealed" --build-arg BASE="$base" --build-arg COMPOSEFS_DIGEST="$digest" \
  --build-arg KEYS_ID="$keys_id" \
  --build-arg PCR_FINGERPRINT="$pcr_key" \
  "${secrets[@]}" -f images/seal/Containerfile --target seal -t "$image" packages
save "$image" "$archive"
