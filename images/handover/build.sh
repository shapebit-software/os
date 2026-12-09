#!/usr/bin/env bash
# Builds the handover image (Containerfile) from the sealed DESKTOP to OUTPUT:
# signed with KEYS_DIR's previous PCR key, carrying its current one; prints
# both keys' fingerprints.
# Usage: build.sh DESKTOP OUTPUT   (called by `make handover`)
set -euo pipefail
: "${ENGINE:?}" "${KEYS_DIR:?}" "${SIGNING_KEY:?}"
desktop=$1 output=$2
key=$KEYS_DIR/$SIGNING_KEY
[[ -f $key-pcr-previous.key ]] || { echo "error: no $key-pcr-previous.key: nothing to hand over (make rotate-pcr-key)" >&2; exit 1; }

dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
# The public key as seal.sh fingerprints it.
openssl pkey -in "$key-pcr.key" -pubout >"$dir/pcr.pem"
keys_id=$({ cat "$key-secureboot.crt" "$dir/pcr.pem"; openssl pkey -in "$key-pcr-previous.key" -pubout; } | sha256sum | cut -d ' ' -f 1)
# ENGINE is unquoted on purpose: it may be a command with arguments.
# Signed on the Fedora image the desktop's foundation was built from.
base=$($ENGINE image inspect --format '{{index .Config.Labels "software.shapebit.foundation.base"}}' "$desktop")
[[ $base == *@sha256:* ]] || { echo "error: $desktop names no Fedora base image by digest: $base" >&2; exit 1; }
$ENGINE build --build-arg DESKTOP="$desktop" --build-arg BASE="$base" --build-arg KEYS_ID="$keys_id" \
  --secret "id=signing.key,src=$key-secureboot.key" --secret "id=signing.crt,src=$key-secureboot.crt" \
  --secret "id=previous-pcr.key,src=$key-pcr-previous.key" --secret "id=pcr.pem,src=$dir/pcr.pem" \
  --output "type=local,dest=$dir/out" -f images/handover/Containerfile images/handover
mv "$dir/out/handover.efi" "$output"
# The fingerprints release.py handover names it by, as seal.sh computes them.
echo "$output moves disks from the PCR key $(openssl pkey -in "$key-pcr-previous.key" -pubout | sha256sum | cut -d ' ' -f 1)" \
  "to $(sha256sum <"$dir/pcr.pem" | cut -d ' ' -f 1)"
