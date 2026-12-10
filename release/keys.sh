#!/usr/bin/env bash
# Generate the update metadata's keys once, in KEYS_DIR, outside build/; an
# existing key is kept (release/README.md#signing). Each is ML-DSA-65, with its
# public half beside it, .pub:
# - release-root.key and release-root-2.key, the root keys, each of which
#   alone signs root.json, and nothing else; encrypted with passphrases that
#   this asks for, they never leave KEYS_DIR, and are kept apart, so that one
#   lost isn't the end of updates.
# - release.key and renewal.key, without a passphrase, which become the
#   secrets RELEASE_KEY and RENEWAL_KEY.
# Usage: keys.sh (called by `make release-key`)
set -euo pipefail
: "${KEYS_DIR:?}"
cd "$(dirname "$0")/.."

# `make clean` removes build/.
case $(realpath -m "$KEYS_DIR")/ in
  "$(realpath -m build)"/*)
    echo "error: keep the release keys outside build/: make release-key KEYS_DIR=<directory>" >&2
    exit 1
    ;;
esac
mkdir -p "$KEYS_DIR"
umask 077
work=$(mktemp -d "$KEYS_DIR/.metadata-keys.XXXXXX")
trap 'rm -rf "$work"' EXIT
for name in release-root release-root-2 release renewal; do
  key=$KEYS_DIR/$name.key
  if [[ -f $key ]]; then
    if ! openssl asn1parse -in "${key%.key}.pub" | grep -Eq 'OBJECT +:ML-DSA-65$'; then
      echo "error: $key needs its ML-DSA-65 public key; use a fresh directory for new metadata keys" >&2
      exit 1
    fi
    continue
  fi
  encryption=()
  if [[ $name == release-root* ]]; then
    echo "The root key $name: choose its passphrase, and keep it apart from the key"
    encryption=(-aes-256-cbc)
  fi
  # cryptography loads the seed-only PKCS#8 representation of ML-DSA.
  openssl genpkey -algorithm ML-DSA-65 -provparam ml-dsa.output_formats=seed-only "${encryption[@]}" \
    -out "$work/private" -outpubkey "$work/public"
  mv "$work/public" "${key%.key}.pub"
  mv "$work/private" "$key"
  echo "Wrote $key"
done
