#!/usr/bin/bash
# dracut module: the handover image's initrd (handover), only when asked for
# (dracut --add shapebit-handover): images/handover/build.sh.

check() { return 255; }

depends() { echo shapebit-disk-keys systemd-udevd; }

install() {
  inst_multiple cryptsetup udevadm od awk tail grep sort head chattr
  inst_script "$moddir/handover" /usr/libexec/shapebit/handover
  inst_simple "$moddir/shapebit-handover.service" "$systemdsystemunitdir/shapebit-handover.service"
  inst_simple "$moddir/shapebit-handover.target" "$systemdsystemunitdir/shapebit-handover.target"
}
