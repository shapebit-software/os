#!/usr/bin/bash
# dracut module: disk-keys in the initrd (shapebit-disk-keys.service).

check() { return 0; }

depends() { echo systemd-cryptsetup tpm2-tss; }

install() {
  inst_multiple cryptsetup systemd-cryptenroll jq base64 comm sort grep sed mount umount od keyctl touch
  inst_script "$moddir/disk-keys" /usr/libexec/shapebit/disk-keys
  inst_simple "$moddir/shapebit-disk-keys.service" "$systemdsystemunitdir/shapebit-disk-keys.service"
  $SYSTEMCTL -q --root "$initdir" add-wants initrd.target shapebit-disk-keys.service
}
