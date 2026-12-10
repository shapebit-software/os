#!/usr/bin/bash
# dracut module: the recovery image's initrd (recovery), only when asked for
# (dracut --add shapebit-recovery): the desktop image's build (images/desktop).

check() { return 255; }

depends() { echo systemd-cryptsetup tpm2-tss btrfs systemd-udevd; }

install() {
  inst_multiple cryptsetup systemd-cryptenroll udevadm btrfs od awk tail grep chattr mount umount mkdir date
  inst_script "$moddir/recovery" /usr/libexec/shapebit/recovery
  inst_simple "$moddir/shapebit-recovery.service" "$systemdsystemunitdir/shapebit-recovery.service"
  inst_simple "$moddir/shapebit-recovery.target" "$systemdsystemunitdir/shapebit-recovery.target"
}
