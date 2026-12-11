#!/usr/bin/env python3
"""How a build becomes a release (README.md): every step that the workflows
take with GHCR and GitHub's releases, so that the workflows only call it. Each
step lives with the image it releases, where what it decides is tested:
images/desktop/desktop.py, images/medium.py, and what they share in registry/registry.py. This file is only the
command line.

Usage, for developers and image builds:
  release.py metadata-root ROOT_KEY RELEASE_PUBLIC RENEWAL_PUBLIC
                                                 the first root of the update metadata, once, by a person
  release.py metadata-rotate KEYS_DIR           the next root of the update metadata, by a person: trusting KEYS_DIR's
                                                 root keys, release.pub and renewal.pub, signed with its root keys
  release.py pull-medium REF MEDIUM           a published medium, with its record, checked
  release.py sbom IMAGE DIR                      IMAGE's SBOM, in SPDX, into DIR

Usage, in the workflows (.github/workflows):
  release.py candidate VERSION IMAGE ARCHIVE UPDATE_ARCHIVE
      push a built candidate to desktop/candidate, with the build the update test
      moves on to, its sources and its SBOM; print its digest=, for GITHUB_OUTPUT
  release.py draft VERSION DIGEST [--bootstrap]
      replace the draft release with this tested candidate's, with its record
  release.py promote
      release the draft's candidate: copy it, its sources and its SBOM to desktop,
      move latest to it, and name it in the update metadata, with RELEASE_KEY and
      RENEWAL_KEY; MINIMUM, if set, is the oldest release that may still run
  release.py undo                                move latest back to the release before, and name it
                                                 (RELEASE_KEY, RENEWAL_KEY, MINIMUM)
  release.py refresh                             re-sign the update metadata that expires, with RENEWAL_KEY

Usage, by a person rotating the PCR key (images/README.md#rotation):
  release.py handover FILE FROM TO               publish the handover image FILE, from the PCR key FROM
                                                 to TO (make handover prints them), with RELEASE_KEY and RENEWAL_KEY
  release.py prune                               delete what nobody may download any more
  release.py latest ARCHIVE SOURCES              desktop:latest, by digest, into ARCHIVE, with its
                                                 sources; print DESKTOP_IMAGE= and VERSION=, for GITHUB_ENV
  release.py medium VERSION MEDIUM_IMAGE MEDIUM OS_SOURCES
      push a built medium and its sources to medium
  release.py medium-digest VERSION             print DIGEST= for GITHUB_OUTPUT
  release.py medium-files DIGEST_OR_VERSION DIR
                                                 a pushed medium and its sources, checked, as
                                                 the download server names them
"""

import pathlib
import sys

# Its parts, each in a folder of its own, which import each other by name.
sys.path[:0] = [str(pathlib.Path(__file__).resolve().parent / part) for part in ("registry", "images", "images/desktop", "sbom", "metadata")]
import desktop  # noqa: E402
import medium  # noqa: E402
import publish  # noqa: E402
import sbom  # noqa: E402

# Each command, with its arguments, and its optional flag.
COMMANDS = {
    "pull-medium": (2, None, medium.pull),
    "sbom": (2, None, sbom.generate),
    "candidate": (4, None, desktop.candidate),
    "draft": (2, "--bootstrap", desktop.draft),
    "promote": (0, None, desktop.promote),
    "undo": (0, None, desktop.undo),
    "refresh": (0, None, publish.refresh),
    "handover": (3, None, publish.handover),
    "metadata-root": (3, None, publish.root),
    "metadata-rotate": (1, None, publish.rotate),
    "prune": (0, "--dry-run", desktop.prune),
    "latest": (2, None, medium.latest),
    "medium": (4, None, medium.push),
    "medium-digest": (1, None, medium.pin),
    "medium-files": (2, None, medium.files),
}


def main(command=None, *args):
    count, flag, function = COMMANDS.get(command, (0, None, None))
    extra = args[count:]
    if function is None or len(args) < count or extra not in ((), (flag,)):
        sys.exit(__doc__)
    function(*args[:count], *([True] if extra else []))


if __name__ == "__main__":
    main(*sys.argv[1:])
