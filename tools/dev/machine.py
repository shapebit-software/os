"""The machines that the OS is tested on, from the testing library
(testing/src/testing/machines.py), as a command: `make disk`, `vm`, `ssh`,
`devices`, `update-vm`, `publish`, and `test-system-medium`."""

from testing import machines

__doc__ = machines.__doc__


def main(argv):
    machines.main(argv)
