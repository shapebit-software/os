# Installing ShapeBit

ShapeBit is a developer preview. Installing it **erases the whole disk** you
choose.

## What you need

- A 64-bit PC (x86-64) with UEFI, Secure Boot, and a TPM 2.0. Most PCs
  made since 2018 have them.
- A USB drive of at least 8 GB. Writing ShapeBit to it erases it.
- A disk for ShapeBit that holds nothing you want to keep.

## 1. Download

Download the installer,
[`shapebit-medium.img.xz`](https://download.shapebit.software/shapebit-medium.img.xz).
You don't need to decompress it: the tools below read it as it is. To check
that the download is whole, compare its SHA-256 checksum with
[`SHA256SUMS`](https://download.shapebit.software/SHA256SUMS). That it's
ShapeBit's, you check in [step 4](#4-boot-the-usb-drive-and-accept-shapebits-key),
by its key. The source
code of the installer's packages is in
[`shapebit-medium-sources.tar`](https://download.shapebit.software/shapebit-medium-sources.tar).

## 2. Write it to the USB drive

Use one of these free tools:

- **[balenaEtcher](https://etcher.balena.io)** (Windows, macOS, Linux):
  **Flash from file**, pick `shapebit-medium.img.xz`, **Select target**, pick the
  USB drive, then **Flash!**
- **[Rufus](https://rufus.ie)** (Windows): pick the USB drive under
  *Device*, click **SELECT**, pick `shapebit-medium.img.xz`, then **START**. Keep
  the settings Rufus chooses.

When it's done, Windows or macOS may say it can't read the drive and offer to
format it. Choose **Cancel**: formatting would erase the installer.

### Is there an ISO?

No. The installer is a disk image (`.img`), not an ISO, and you can't convert
it to one: renaming the file doesn't work. You don't need an ISO, because
Rufus and balenaEtcher write the disk image directly.

### Installing in a virtual machine

Virtual machines don't need a USB drive: attach the installer as a disk.

1. Download `shapebit-medium.img.xz` and decompress it to `shapebit-medium.img`, for
   example with [7-Zip](https://www.7-zip.org) or `xz -d shapebit-medium.img.xz`.
2. Convert it with [`qemu-img`](https://www.qemu.org/download/) to the
   format of your virtual machine:

   | Virtual machine | Command |
   |---|---|
   | VirtualBox | `qemu-img convert -O vdi shapebit-medium.img shapebit-medium.vdi` |
   | VMware | `qemu-img convert -O vmdk shapebit-medium.img shapebit-medium.vmdk` |
   | Hyper-V | `qemu-img convert -O vhdx shapebit-medium.img shapebit-medium.vhdx` |

   QEMU and virt-manager use `shapebit-medium.img` as it is.
3. Create the virtual machine with UEFI, Secure Boot, and a TPM 2.0:
   - **VirtualBox**: *Enable EFI*, *Enable Secure Boot*, and TPM *v2.0*.
   - **VMware**: UEFI firmware with *Secure Boot*, and a *Trusted Platform
     Module*.
   - **Hyper-V**: *Generation 2*, Secure Boot with the *Microsoft UEFI
     Certificate Authority* template, and *Trusted Platform Module*.
4. Attach the converted installer and an empty disk of at least 16 GiB, and
   start from the installer. Continue with [step 4](#4-boot-the-usb-drive-and-accept-shapebits-key).
   When the installation is done, detach the installer.

## 3. Prepare the PC

In the PC's firmware settings (often **F2**, **Del**, or **F10** at power-on):

- Leave **Secure Boot** on: ShapeBit doesn't install without it, because
  it's what lets the disk unlock by itself safely. If the settings say its
  keys are cleared, or that it's in *Setup Mode*, restore the factory keys
  (often **Restore Factory Keys** or **Install default Secure Boot keys**).
- If you see an option for Microsoft's **third-party UEFI certificate**
  ("Allow Microsoft 3rd Party UEFI CA"), turn it on. Some Windows PCs turn it
  off by default.
- Turn off **Legacy boot** (CSM) if it's there.

## 4. Boot the USB drive and accept ShapeBit's key

Plug in the drive and choose it in the PC's boot menu (often **F12**, **F11**,
**F8**, or **Esc** at power-on).

The first time on each PC, the startup stops at a blue screen, because the
PC doesn't know ShapeBit's key yet. You accept it once, and that PC trusts it
from then on. No password is needed. Use the arrow keys and **Enter**:

1. **Verification failed**: choose **OK**.

   ![Verification failed](assets/mok-1-verification-failed.png)

2. **Press any key to perform MOK management**: press a key within 10
   seconds. If you miss it, restart and boot the drive again.

   ![Press any key](assets/mok-2-press-any-key.png)

3. Choose **Enroll key from disk**.

   ![Enroll key from disk](assets/mok-3-enroll-key-from-disk.png)

4. Choose the drive (**INSTALLER**), then **enroll-this-key.cer**.

   ![The drive](assets/mok-4-partition.png)
   ![The key file](assets/mok-5-certificate.png)

5. Check that the key is ShapeBit's: choose **View key 0**. Under
   **[Fingerprint]**, it must read:

   <!-- fingerprint: the SHA-1 of images/seal/release-secureboot-ca.crt (images/seal/test_keys.py) -->
   ```text
   15 4A EF 6A 67 C4 E6 BA 1C AC
   5B 4F B2 47 CC 80 00 77 58 C5
   ```

   If it reads anything else, the installer isn't ShapeBit's: don't
   continue, and turn the PC off. Otherwise, press a key to go back.

6. Choose **Continue**, then **Yes**.

   ![Continue](assets/mok-6-continue.png)
   ![Yes](assets/mok-7-yes.png)

7. Choose **Reboot**. The PC starts the installer.

   ![Reboot](assets/mok-8-reboot.png)

## 5. Install

The installer asks for your language, keyboard layout, network, time zone,
and account, then the disk.

![The installer's first page](assets/installer-1-welcome.png)

- **Network**: choose **Skip for now**. The installer can't connect to Wi-Fi
  yet, and it doesn't need the internet.

  ![Network](assets/installer-2-network.png)

- **Account**: your name and password. The password unlocks your session
  and your files.

  ![Account](assets/installer-3-account.png)

- **Disk**: pick the disk, tick the box that says all its data will be
  deleted, then **Erase disk and install ShapeBit**.

  ![Disk](assets/installer-4-disk.png)

- **Recovery key**: write it down or photograph it, and keep it away from
  the PC. It's the only way in if the PC ever can't unlock its disk by
  itself, and it's never shown again.

  ![Recovery key](assets/installer-5-recovery-key.png)

## 6. Start ShapeBit

Remove the USB drive and restart. The disk unlocks by itself, and the login
screen opens. After you sign in, **Welcome** connects you to the network and
offers a browser and apps.

If the PC ever asks for a passphrase at startup, type the recovery key
([Recovery key](Security.md#recovery-key)).
