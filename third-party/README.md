# Third-party

Recipes of software that Fedora lacks, which ShapeBit builds and publishes in
its own dnf repository: each a folder named as its RPM, with its spec, its
`sources` (the SHA-512 of each Source), and any patches. The package that
needs one requires it. They are built and published apart from the OS, before
the packages ([repositories](../packages/repositories/README.md#how-it-works),
[`dev external`](../tools/dev/external/external.py)).
