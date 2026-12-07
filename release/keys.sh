#!/usr/bin/env bash
# Generate the update metadata's keys once, in KEYS_DIR, outside build/; an
# existing key is kept (release/README.md#signing). Each is Ed25519, with its
# public half beside it, .pub:
# - release-root.key, the root key, which signs only root.json; encrypted
#   with a passphrase that this asks for, it never leaves KEYS_DIR.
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
for name in release-root release renewal; do
  key=$KEYS_DIR/$name.key
  [[ -f $key ]] && continue
  if [[ $name == release-root ]]; then
    echo "The root key: choose its passphrase, and keep it apart from the key"
    openssl genpkey -algorithm ed25519 -aes-256-cbc -out "$key"
  else
    openssl genpkey -algorithm ed25519 -out "$key"
  fi
  openssl pkey -in "$key" -pubout -out "${key%.key}.pub"
  echo "Wrote $key"
done
