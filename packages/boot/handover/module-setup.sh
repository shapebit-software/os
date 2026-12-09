#!/usr/bin/bash
# dracut module: the handover image's initrd (handover), only when asked for
# (dracut --add handover): images/handover/build.sh.

check() { return 255; }

depends() { echo disk-keys systemd-udevd; }

install() {
  inst_multiple cryptsetup udevadm od awk tail grep sort head chattr
  inst_script "$moddir/handover" /usr/libexec/handover
  inst_simple "$moddir/handover.service" "$systemdsystemunitdir/handover.service"
  inst_simple "$moddir/handover.target" "$systemdsystemunitdir/handover.target"
}
