#!/usr/bin/env bash
# Publish separately built RPM versions and assemble their Pages repository.
set -euo pipefail
here=$(dirname "$0")
case "${1:-}" in
  releases)
    export FEDORA_VERSION=$(sed -n 's/^FEDORA_VERSION *?= *//p' Makefile)
    recipes=$("$here/recipes.py")
    while IFS= read -r recipe; do
      [[ -n "$recipe" ]] || continue
      name=$(basename "$recipe")
      # Expand the release in Fedora so its dist tag matches the build.
      nvr=$(docker run --rm -v "$PWD/$recipe:/package:ro" "registry.fedoraproject.org/fedora:$FEDORA_VERSION" \
        bash -c 'dnf -q -y install rpm-build >/dev/null && rpmspec -q --srpm --qf "%{name}-%{version}-%{release}" "$1"' \
        -- "/package/$name.spec")
      if gh release view "rpm-$nvr" >/dev/null 2>&1; then
        echo "rpm-$nvr is released"
        continue
      fi
      "$here/rpm-build.sh" "$recipe" "build/rpms/$name"
      gh release create "rpm-$nvr" build/rpms/"$name"/*.rpm --latest=false \
        --title "$nvr (package)" --notes "Built from $recipe at $GITHUB_SHA, for ShapeBit's package repository (packages/repositories/README.md)."
    done <<< "$recipes"
    ;;
  repository)
    gh release list --limit 1000 --json tagName -q '.[].tagName | select(startswith("rpm-"))' | while IFS= read -r tag; do
      gh release download "$tag" --pattern '*.rpm' --dir "build/rpms/releases/$tag"
    done
    "$here/rpm-repo.sh" build/rpms/releases build/rpms/pages/rpms
    ;;
  *) echo "usage: $0 releases|repository" >&2; exit 2 ;;
esac
