"""The machines that the OS is tested on, from testkit, the tests' library
(testkit/machines/__init__.py), as a command: `make disk`, `vm`, `ssh`,
`devices`, `update-vm`, `publish`, and `test-system-medium`."""

from testkit import machines

__doc__ = machines.__doc__


def main(argv):
    machines.main(argv)
