#!/usr/bin/env bash
# Generate the release image key once, in KEYS_DIR, outside build/:
# release-image.key, the sigstore key that signs releases for updates, without a
# passphrase (release/README.md#signing). Its public half goes to
# packages/updates/trust/release-image.pub, which every build trusts, to commit.
# An existing key is kept.
# Usage: keys.sh (called by `make release-key`)
set -euo pipefail
: "${KEYS_DIR:?}"
cd "$(dirname "$0")/../.."

# `make clean` removes build/.
case $(realpath -m "$KEYS_DIR")/ in
  "$(realpath -m build)"/*)
    echo "error: keep the release keys outside build/: make release-key KEYS_DIR=<directory>" >&2
    exit 1
    ;;
esac
mkdir -p "$KEYS_DIR"
umask 077
if [[ ! -f $KEYS_DIR/release-image.key ]]; then
  passphrase=$(mktemp)
  trap 'rm -f "$passphrase"' EXIT
  skopeo generate-sigstore-key --output-prefix "$KEYS_DIR/release-image" --passphrase-file "$passphrase" >/dev/null
  mv "$KEYS_DIR/release-image.private" "$KEYS_DIR/release-image.key"
  cp "$KEYS_DIR/release-image.pub" packages/updates/trust/release-image.pub
  echo "Wrote packages/updates/trust/release-image.pub: commit it"
fi
