#!/usr/bin/bash
# dracut module: esp-guard, the initrd's first process (esp-guard).

check() { return 0; }

depends() { echo systemd; }

install() {
  inst_multiple rm
  inst_script "$moddir/esp-guard" /usr/libexec/shapebit/esp-guard
}
