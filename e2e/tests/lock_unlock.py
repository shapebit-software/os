"""The lock screen covers the session, refuses a wrong password, and opens with
the right one."""

import sys

from testapi import *

sys.path.insert(0, get_var("CASEDIR") + "/lib")
import sut

post_fail_hook = sut.journal_on_failure("lock_unlock")

# The shell's own answer; --pid selects it with no display to match.
CALL = "qs ipc --pid $(pgrep -x qs | head -n 1) call lock "


def locked():
    return sut.as_owner(CALL + "isLocked").strip() == "true"


def checking():
    return sut.as_owner(CALL + "isChecking").strip() == "true"


def run(self):
    assert not locked()
    send_key("super-l")
    assert_screen("lock-screen", 30)
    sut.wait_for(locked, 15)
    type_string("notthepassword")
    send_key("ret")
    # The field takes a password again once the check, which Enter starts,
    # ends: after the system has said no (pam_faildelay).
    sut.wait_for(lambda: not checking(), 30)
    assert_screen("lock-screen-refused", 30)
    assert locked(), "a wrong password opened the session"
    type_password(get_var("OWNER_PASSWORD"))
    send_key("ret")
    assert_screen("desktop", 30)
    sut.wait_for(lambda: not locked(), 15)
