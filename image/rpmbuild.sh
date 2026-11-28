#!/usr/bin/env bash
# Builds ShapeBit's own packages SPEC... in an image build, at the image's
# version and commit (IMAGE_VERSION, IMAGE_REVISION), with every time in them
# the commit's (SOURCE_DATE_EPOCH), so that a commit always gives the same
# packages; copies them into OUT. A standard spec, one with a Source0, builds
# from its folder as a tarball, with the texts of the licenses its License
# names in LICENSES/, as a repository of its own would keep them. The others
# load the macros and the license texts of this tree's packaging, not of an
# installed shapebit-packaging. Options for rpmbuild, such as a --define of what
# one spec needs, go before the specs.
# Usage: PACKAGES=DIR rpmbuild.sh OUT [RPMBUILD_OPTION...] SPEC...
#        (called by the Containerfile, its os, licenses and installer stages,
#        with packages/ mounted at PACKAGES)
set -euo pipefail
: "${PACKAGES:?}" "${IMAGE_VERSION:?}" "${IMAGE_REVISION:?}" "${SOURCE_DATE_EPOCH:?}"
export SOURCE_DATE_EPOCH
out=$1
shift

# One rpmbuild for each spec: in one for several, a spec's BuildArch would
# carry over to the specs after it, and a noarch one make the next noarch.
options=() specs=()
for arg in "$@"; do
  if [[ $arg == *.spec ]]; then specs+=("$arg"); else options+=("$arg"); fi
done
licenses=$PACKAGES/packaging/data/licenses

# Source0 of the spec in folder $1: the folder, but what its .gitignore
# leaves out, such as a build's output, and LICENSES/ with the texts of the
# licenses its License names, as /tmp/rpm/SOURCES/NAME.tar.gz; every time in
# it the commit's, so that the same commit gives the same tarball.
tarball() {
  local folder=$1 name stage id
  name=$(basename "$folder")
  stage=/tmp/rpm/stage
  mkdir -p "$stage/$name/LICENSES" /tmp/rpm/SOURCES
  # License as rpm reads it, with the defines given, such as one that names
  # licenses computed in the build.
  for id in $(rpmspec -q --srpm --qf '%{LICENSE}' --define "image_version $IMAGE_VERSION" "${options[@]}" \
      "$folder/$name.spec" | grep -oE '[A-Za-z0-9.+-]+'); do
    if [ -f "$licenses/$id.txt" ]; then cp "$licenses/$id.txt" "$stage/$name/LICENSES/"; fi
  done
  tar --sort=name --mtime="@$SOURCE_DATE_EPOCH" --owner=0 --group=0 --numeric-owner \
    --exclude=__pycache__ --exclude-vcs-ignores \
    -C "$(dirname "$folder")" -cf - "$name" -C "$stage" "$name/LICENSES" | gzip -n >"/tmp/rpm/SOURCES/$name.tar.gz"
}

for spec in "${specs[@]}"; do
  if grep -q '^Source0:' "$spec"; then tarball "$(dirname "$spec")"; fi
  # The same commit gives the same packages: every time in them is the
  # commit's, not the build's, and the build host has no name.
  rpmbuild -bb --quiet --define "_topdir /tmp/rpm" --define "packages $PACKAGES" \
    --define "shapebit_macros $PACKAGES/packaging/src/package.macros" \
    --define "shapebit_licenses $licenses" \
    --define "source_date_epoch_from_changelog 0" --define "use_source_date_epoch_as_buildtime 1" \
    --define "clamp_mtime_to_source_epoch 1" --define "_buildhost shapebit" \
    --define "image_version $IMAGE_VERSION" --define "image_revision $IMAGE_REVISION" "${options[@]}" "$spec"
done
mkdir -p "$out"
cp /tmp/rpm/RPMS/*/*.rpm "$out/"
