#!/usr/bin/env bash
# Prints what ShapeBit's packages need from Fedora and the repositories
# (packages/repositories/README.md), one package per line: what they run on
# (Requires), or with --build, what they build with (BuildRequires). ShapeBit's
# own are left out, and so are Requires with a macro, the specs' own, which
# are checked when the packages are installed. The specs are SPEC..., relative
# to PACKAGES (packages/ by default), or those of the desktop: the one at the
# top of each feature folder, but the installer's, which is only on the medium,
# and the desktop's composition, images/desktop/desktop.spec, beside this.
# A tool, a folder of TOOLS (tools/ by default) with a `requires` file, is
# what only the development image has, which runs its code from the tree; its
# `requires`, a list of packages, may be given in place of a spec. With --check, fails on a
# package of any spec or list that no longer exists in FEDORA_VERSION or
# ShapeBit's repository, before an image build would find out; the query reads
# only metadata. --tools names the tools.
# Usage: requires.sh [--build] [SPEC|TOOL/requires...]   (called by the images' Containerfiles)
#        requires.sh --check                            (called by make validate)
#        requires.sh --tools
set -euo pipefail
# Where there is no tools/, as in the foundation's build, there are none.
TOOLS=${TOOLS:-$(dirname "$(realpath "$0")")/../../tools}
DESKTOP=$(dirname "$(realpath "$0")")/../desktop/desktop.spec
cd "${PACKAGES:-$(dirname "$0")/../../packages}"
tools=()
for list in "$TOOLS"/*/requires; do [ ! -e "$list" ] || tools+=("$(basename "$(dirname "$list")")"); done

field=Requires check=
case ${1:-} in
  --build) field=BuildRequires; shift ;;
  --check) check=1; shift ;;
  --tools) printf '%s\n' "${tools[@]}"; exit 0 ;;
esac
if (($# == 0)) && [[ -n $check ]]; then
  set -- ./*/*.spec "$DESKTOP" "$(dirname "$DESKTOP")/../medium/medium.spec" $(printf "$TOOLS/%s/requires " "${tools[@]}")
elif (($# == 0)); then
  set -- $(ls ./*/*.spec | grep -v -e '^\./installer/') "$DESKTOP"
fi

# A spec's field, or a list's lines but its comments.
needs() {
  local file
  for file; do
    if [[ $file == */requires ]]; then grep -v -e '^#' -e '^$' "$file"; else sed -n "s/^$field: *//p" "$file"; fi
  done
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
repos=()
for repo in hyprland third-party; do
  url=$(sed -n 's/^baseurl=//p' "repositories/system/$repo.repo" | head -1)
  repos+=(--repofrompath="$repo,$url" --setopt="$repo.repo_gpgcheck=0")
done
for package in $packages; do
  if [[ -z $(dnf -q repoquery --releasever="$FEDORA_VERSION" --latest-limit=1 "${repos[@]}" \
    "$package" 2>/dev/null) ]]; then
    echo "error: $(grep -lE "^($field: *)?$package\$" "$@" | paste -sd " "): no package $package" >&2
    status=1
  fi
done
exit "$status"
