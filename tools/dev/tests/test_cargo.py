"""Each Rust package's crates_license, in its spec, is the licenses of the
crates it is built from, as `cargo tree` lists them with Fedora's crates: one
SPDX expression, each term once, a choice in parentheses and in one order."""

import re
import shutil
import subprocess

import pytest
from testkit import package_dir

PACKAGES = package_dir(__file__).parents[1] / "packages"
RUST = sorted(cargo.parent for cargo in PACKAGES.glob("*/Cargo.toml"))


def crates(lines):
    """{(name, version): license} of `cargo tree --prefix none --format
    '{p}|{l}'` lines, without the package itself, whose path cargo shows."""
    found = {}
    for line in lines:
        package, _, license = line.rstrip("\n").partition("|")
        match = re.fullmatch(r"(\S+) v(\S+)(?: \((proc-macro|\*)\))*", package.strip())
        if match:
            found[match[1], match[2]] = license.removesuffix(" (*)").strip()
    return found


def expression(licenses):
    terms = set()
    for license in licenses:
        # Old crates write a choice as "MIT/Apache-2.0", as Cargo once did.
        license = license.replace("/", " OR ")
        for term in re.split(r" AND (?![^(]*\))", license):
            choices = term.strip().removeprefix("(").removesuffix(")").split(" OR ")
            terms.add(choices[0] if len(choices) == 1 else "(" + " OR ".join(sorted(choices)) + ")")
    return " AND ".join(sorted(terms))


TREE = """\
network v0.0.0 (/tmp/network)|GPL-3.0-or-later
zbus v6.3.0|MIT
serde v1.0.229|MIT OR Apache-2.0
serde v1.0.229|MIT OR Apache-2.0 (*)
serde_derive v1.0.229 (proc-macro)|MIT OR Apache-2.0
unicode-ident v1.0.27|(MIT OR Apache-2.0) AND Unicode-3.0
rustix v1.1.6|Apache-2.0 WITH LLVM-exception OR Apache-2.0 OR MIT
foreign-types v0.3.2|MIT/Apache-2.0
""".splitlines(keepends=True)


def test_the_crates_are_those_in_the_tree_once_without_the_package():
    assert sorted(crates(TREE)) == [("foreign-types", "0.3.2"), ("rustix", "1.1.6"), ("serde", "1.0.229"),
                                    ("serde_derive", "1.0.229"), ("unicode-ident", "1.0.27"), ("zbus", "6.3.0")]


def test_their_licenses_are_one_expression_with_each_term_once():
    assert expression(crates(TREE).values()) == (
        "(Apache-2.0 OR Apache-2.0 WITH LLVM-exception OR MIT) AND (Apache-2.0 OR MIT) AND MIT AND Unicode-3.0")


@pytest.mark.integration
@pytest.mark.parametrize("package", RUST, ids=[p.name for p in RUST])
def test_the_spec_names_the_crates_licenses(package, tmp_path):
    if not shutil.which("cargo"):
        pytest.skip("cargo is missing: run in the development image, as `make test-integration` does")
    copy = tmp_path / package.name
    shutil.copytree(package, copy, ignore=shutil.ignore_patterns("target", "Cargo.lock", "__pycache__", "tests"))
    spec = (package / f"{package.name}.spec").read_text()
    # With the features the spec builds with.
    features = re.search(r"^%cargo_build -f (\S+)", spec, re.M)
    tree = subprocess.run(["cargo", "tree", "--offline", "--edges", "normal", "--prefix", "none", "--format", "{p}|{l}",
                           *(["--features", features[1]] if features else [])],
                          cwd=copy, capture_output=True, text=True, check=True).stdout
    named = re.search(r"^%global crates_license (.+)$", spec, re.M)[1]
    assert named == expression(crates(tree.splitlines()).values())
