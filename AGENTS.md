# ShapeBit Agents

## General Guidelines

- Always be as precise and concise as possible, without sacrificing completeness or clarity.
- Keep repository content in English; only the OS's catalogs (`po/*.po`) hold other languages. The website and the documentation stay English.
- A translation an AI writes is a draft: mark it `#, fuzzy`. Never change or delete a translation without that flag: a person reviewed it.
- Prioritize pragmatic, maintainable code that balances simplicity with flexibility, avoiding both over-engineering and fragile shortcuts unless specific requirements demand otherwise.
- Do not credit AI tools, such as Claude or ChatGPT, in commit messages, pull
  requests, or code comments: no `Co-Authored-By` lines or "Generated with" notes.

## ShapeBit OS

- Product: **ShapeBit OS**; use **ShapeBit** as the short name.
- Monorepo: https://github.com/shapebit-software/os
- GitHub organization: https://github.com/shapebit-software
- Website: https://shapebit.software
- GitHub issues: set the issue type (Bug, Feature, or Task) always.

## Architecture Guidelines

- Name folders for features, responsibilities, or build steps. Use a tool’s native layout where it helps.
- One word per thing: installer (the app), medium (its image), desktop (the image computers run), foundation, fedora.
- Use the standard Linux names in the source (`po/`, `schema/`, units by type, D-Bus files by bus name) and keep them plain: no `shapebit`. Installed names in a namespace other packages share carry it, given by the install rule: `shapebit-<name>` for units, programs, tmpfiles, sysusers, catalogs and users; one `shapebit/` folder in `/usr`, `/var/lib`, `/run`, `/etc` and the XDG folders; `ShapeBit.<Name>` QML modules, the `shapebit` Python package, `software.shapebit.<Name>` ids (packages/README.md).
- Dependencies follow the pipeline: `third-party/` → `packages/` → `images/` → `release/`; `tools/` may read anything, and nothing calls `tools/`.
- What an image holds is its composition, a metapackage in `images/<image>/`, never a folder grouping.
- External packages live in the package that needs them.
- Verify with unit tests.
- A test of one file or program sits beside it, named `test_<name>` or `tst_<name>`; a test of the whole (a package as installed, an image, the repository) sits at that folder's root, or in its `tests/` when there are several. Markers say the level: none (unit), `integration`, `system_*` (testkit/README.md). End-to-end tests test the whole medium, together in `e2e/` (e2e/README.md).
- One folder, one part: a folder's root holds its entry point and its metadata (spec, Makefile, README); each other part has a folder of its own, named for what it does, with its code, data, and tests. A folder that is a single part stays flat, and no folder holds a single file: it stays where its folder would be, but where a tool names the folder. In a Python package, a part is a module named for what it does, and `__init__.py` holds no code but the package's few shared names. Install rules never install a test.
- A package builds from its own source archive, with its spec and native build entry point at the root. Tests use `package_dir` and `sibling` (packages/README.md).
- A package's shell extension is always in its `shell-extension/`, even when it is the package's only part; a QML module that other packages import is in its `qml-library/`, in Qt's layout (`qml-library/ShapeBit/<Name>/`); a QML module of more than about 12 files has a folder for each sub-feature, which its `qmldir` lists.
- A recipe of software that Fedora lacks is in `third-party/NAME/`, named as its RPM; the package that needs it requires it.
- A Makefile includes nothing but plumbing's `package.mk`, which its spec BuildRequires (packages/plumbing).
- Prefer built-in tools.
- Workflows only call commands.
- A bug becomes a regression test
- Never put credentials in the image or disk.
- Keep shell scripts small.
- Tools are one program, `tools/dev`: a command is a module in Python; Bash only where it is trivial.
- Languages: QML for the shell, Rust for services and complex programs, Python for scripts, integration tests, and simple programs; Bash where it is simpler than Python; C and C++ only in legacy code.

## Documentation

- `guide/` is for people who use ShapeBit, end-users.
- Developer documentation lives beside its code: README files.
