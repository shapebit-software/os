"""dev's commands, each in its folder with its module, for their tests, which
import them by name, as dev's __main__.py does."""

import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), *(str(p) for p in sorted(HERE.iterdir()) if p.is_dir() and p.name not in ("tests", "__pycache__"))]
