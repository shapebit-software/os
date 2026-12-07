#!/usr/bin/env bash
# Generate the release keys once, in KEYS_DIR, outside build/; an existing key
# is kept (release/README.md#signing):
# - release-image.key, the sigstore key that signs releases for updates,
#   without a passphrase. Its public half goes to
#   packages/updates/trust/release-image.pub, which every build trusts, to commit.
# - update-root.key, the update metadata's root key, Ed25519, encrypted with a
#   passphrase that this asks for; it never leaves KEYS_DIR.
# - update-targets.key and update-online.key, Ed25519 without a passphrase,
#   which become the secrets UPDATE_TARGETS_KEY and UPDATE_ONLINE_KEY.
# Each with its public half beside it, .pub.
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
if [[ ! -f $KEYS_DIR/release-image.key ]]; then
  passphrase=$(mktemp)
  trap 'rm -f "$passphrase"' EXIT
  skopeo generate-sigstore-key --output-prefix "$KEYS_DIR/release-image" --passphrase-file "$passphrase" >/dev/null
  mv "$KEYS_DIR/release-image.private" "$KEYS_DIR/release-image.key"
  cp "$KEYS_DIR/release-image.pub" packages/updates/trust/release-image.pub
  echo "Wrote packages/updates/trust/release-image.pub: commit it"
fi

# The update metadata's keys (release/README.md#update-metadata).
for role in root targets online; do
  key=$KEYS_DIR/update-$role.key
  [[ -f $key ]] && continue
  if [[ $role == root ]]; then
    echo "The update metadata's root key: choose its passphrase, and keep it apart from the key"
    openssl genpkey -algorithm ed25519 -aes-256-cbc -out "$key"
  else
    openssl genpkey -algorithm ed25519 -out "$key"
  fi
  openssl pkey -in "$key" -pubout -out "${key%.key}.pub"
  echo "Wrote $key"
done
