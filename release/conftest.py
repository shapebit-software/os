"""release/'s modules, each in its part's folder, which import each other by
name, for its tests."""

import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), *(str(HERE / part) for part in ("registry", "images", "images/desktop", "sources", "sbom", "metadata"))]
