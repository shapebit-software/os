#!/usr/bin/env python3
"""How a build becomes a release (README.md): every step that the workflows
take with GHCR and GitHub's releases, so that the workflows only call it. Each
step lives with the image it releases, where what it decides is tested:
images/desktop/desktop.py, images/medium.py, and what they share in registry/registry.py. This file is only the
command line.

Usage, for developers and image builds:
  release.py pull-medium REF MEDIUM           a published medium, with its record, checked
  release.py sbom IMAGE DIR                      IMAGE's SBOM, in SPDX, into DIR

Usage, in the workflows (.github/workflows):
  release.py candidate VERSION IMAGE ARCHIVE UPDATE_ARCHIVE
      push a built candidate to os/candidate, with the build the update test
      moves on to, its sources and its SBOM; print its digest=, for GITHUB_OUTPUT
  release.py draft VERSION DIGEST [--bootstrap]
      replace the draft release with this tested candidate's, with its record
  release.py promote KEY
      release the draft's candidate: copy it, its sources and its SBOM to os,
      sign the image with KEY, the sigstore private key, and move stable to it
  release.py undo                                move stable back to the release before
  release.py prune                               delete what nobody may download any more
  release.py stable ARCHIVE SOURCES              os:stable, by digest, into ARCHIVE, with its
                                                 sources; print DESKTOP_IMAGE= and VERSION=, for GITHUB_ENV
  release.py medium VERSION MEDIUM_IMAGE MEDIUM OS_SOURCES
      push a built medium and its sources to os/installer
  release.py medium-files VERSION DIR         a pushed medium and its sources, checked, as
                                                 the download server names them
"""

import pathlib
import sys

# Its parts, each in a folder of its own, which import each other by name.
sys.path[:0] = [str(pathlib.Path(__file__).resolve().parent / part) for part in ("registry", "images", "images/desktop", "sbom")]
import desktop  # noqa: E402
import medium  # noqa: E402
import sbom  # noqa: E402

# Each command, with its arguments, and its optional flag.
COMMANDS = {
    "pull-medium": (2, None, medium.pull_installer),
    "sbom": (2, None, sbom.generate),
    "candidate": (4, None, desktop.candidate),
    "draft": (2, "--bootstrap", desktop.draft),
    "promote": (1, None, desktop.promote),
    "undo": (0, None, desktop.undo),
    "prune": (0, "--dry-run", desktop.prune),
    "stable": (2, None, medium.stable),
    "medium": (4, None, medium.installer),
    "medium-files": (2, None, medium.installer_files),
}


def main(command=None, *args):
    count, flag, function = COMMANDS.get(command, (0, None, None))
    extra = args[count:]
    if function is None or len(args) < count or extra not in ((), (flag,)):
        sys.exit(__doc__)
    function(*args[:count], *([True] if extra else []))


if __name__ == "__main__":
    main(*sys.argv[1:])
