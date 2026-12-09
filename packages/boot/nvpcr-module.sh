#!/usr/bin/bash
# dracut module: systemd's NvPCRs, which only the initrd may initialize, with
# the UKI's PCR policy signed for it (images/seal/Containerfile). Fedora's
# dracut leaves out the units that do it: the TPM's early setup, which
# allocates them, and the separator that closes their initialization.

check() { return 0; }

depends() { echo systemd-pcrextend tpm2-tss; }

install() {
  inst_multiple /usr/lib/systemd/systemd-tpm2-setup /usr/lib/systemd/systemd-pcrextend
  inst_multiple -o /usr/lib/nvpcr/*.nvpcr
  for unit in systemd-tpm2-setup-early.service systemd-pcrnvdone.service; do
    inst_simple "$systemdsystemunitdir/$unit"
    $SYSTEMCTL -q --root "$initdir" add-wants sysinit.target "$unit"
  done
}
