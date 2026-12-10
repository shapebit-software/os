#!/usr/bin/env bash
# Prints what ShapeBit's packages need from Fedora and the repositories
# (packages/repositories/README.md), one dependency per line: what they run on
# (Requires), or with --build, what they build with (BuildRequires). ShapeBit's
# own are left out, and so are Requires with a macro, the specs' own, which
# are checked when the packages are installed. The specs are SPEC..., relative
# to PACKAGES (packages/ by default), or those of the desktop: the one at the
# top of each feature folder, but the installer's, which is only on the medium,
# and the desktop's composition, images/desktop/desktop.spec, beside this.
# A spec may also be given by its path, such as the development image's
# composition, images/development/development.spec. With --check, fails on a
# package of any spec that no longer exists in FEDORA_VERSION or ShapeBit's
# repository, the development image's included, before an image build would
# find out; the query reads only metadata.
# Usage: requires.sh [--build] [SPEC...]   (called by the images' Containerfiles)
#        requires.sh --check              (called by make validate)
set -euo pipefail
DESKTOP=$(dirname "$(realpath "$0")")/../desktop/desktop.spec
cd "${PACKAGES:-$(dirname "$0")/../../packages}"

field=Requires check=
case ${1:-} in
  --build) field=BuildRequires; shift ;;
  --check) check=1; shift ;;
esac
if (($# == 0)) && [[ -n $check ]]; then
  set -- ./*/*.spec "$DESKTOP" "$(dirname "$DESKTOP")/../medium/medium.spec" \
    "$(dirname "$DESKTOP")/../development/development.spec"
elif (($# == 0)); then
  set -- $(ls ./*/*.spec | grep -v -e '^\./installer/') "$DESKTOP"
fi

# A spec's field.
needs() {
  local file
  for file; do sed -n "s/^$field: *//p" "$file"; done
}
packages=$(needs "$@" | grep -v -e '%{' -e '^shapebit-' | sort -u)
if [[ -z $check ]]; then
  echo "$packages"
  exit 0
fi

: "${FEDORA_VERSION:?}"
status=0
# Fedora's repositories, and the two that the foundation's build turns on
# (images/foundation/Containerfile); metadata needs no signature check here.
# Their metadata expires hourly, as their repository files say, so that a
# package just published is found: dnf's cache outlives the container.
repos=()
for repo in hyprland third-party; do
  url=$(sed -n 's/^baseurl=//p' "repositories/$repo.repo" | head -1)
  repos+=(--repofrompath="$repo,$url" --setopt="$repo.repo_gpgcheck=0" --setopt="$repo.metadata_expire=1h")
done
while IFS= read -r package; do
  if [[ -z $(dnf -q repoquery --releasever="$FEDORA_VERSION" --latest-limit=1 "${repos[@]}" \
    --whatprovides="$package" 2>/dev/null) ]]; then
    specs=()
    for spec; do
      if grep -Fxq -- "$package" <<< "$(needs "$spec")"; then
        specs+=("$spec")
      fi
    done
    echo "error: ${specs[*]}: no package $package" >&2
    status=1
  fi
done <<< "$packages"
exit "$status"
