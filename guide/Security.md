# Security

## Encryption

Everything on the disk is encrypted, except the files the computer starts
from. Your home is encrypted again, with your password, so other people of
the computer can't read your files.

At startup, the disk unlocks by itself, with the computer's security chip
(TPM). The chip unlocks it only if the computer starts ShapeBit as expected,
signed by ShapeBit.

## Recovery key

The installer shows a **recovery key** once. Write it down or photograph it,
and keep it away from the computer.

The computer asks for it at startup when it can't unlock the disk by itself,
for example after:

- turning off Secure Boot or changing its settings,
- replacing the motherboard or the security chip, or
- a fault of the security chip.

Type the recovery key where it asks for a passphrase. Without it, the data on
the disk can't be recovered. With Secure Boot on, the computer opens the disk
by itself again from then on, and says so once you sign in: if nobody
updated the firmware or changed its settings, someone may have tampered with
the computer.

Lost it? An administrator can make a new one in **Settings** > **About** >
**Computer recovery key**: choose **Make a new key**, then restart. After the
restart, open the page again, choose **Show the key**, keep it, and choose
**I have the key**. From then on, the old key no longer works.

## Recovery

When ShapeBit doesn't start, or asks for the recovery key at every start,
press **Space** repeatedly as the computer starts, and choose
**ShapeBit Recovery** in the menu. It offers:

- **Start the previous release**, once, without a key. To keep it, go back
  to it in **Settings**.
- With the recovery key: **Check the disk for errors**, **Let the TPM open
  the disk again**, as after a firmware update, which stops the computer
  asking for the key at every start, and **Open a shell**.

## Reporting a problem

Report security problems privately, as the
[security policy](https://github.com/shapebit-software/os/security/policy)
says.
