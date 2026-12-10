# About

What the computer is and runs, in Settings > About: the package
`shapebit-about`, a shell extension ([extension.qml](shell-extension/extension.qml)).

[settings](shell-extension/) is its QML, the module `qs.about`:
[About](shell-extension/About.qml) reads, as Settings opens, the computer's name,
model, processor, memory, and graphics, and how it is kept safe: Secure
Boot, whether the system booted sealed (`composefs=` on the kernel's command
line, in the signed boot image), and whether the person's home is
encrypted; [about.js](shell-extension/about.js) makes that readable. An
administrator makes a new recovery key for the disk
([ComputerKey](shell-extension/ComputerKey.qml), with boot's
[computer-key](../boot/computer-key/computer-key)): the computer makes it when
it restarts, as only then can the TPM unseal the disk
([boot](../boot/README.md#unlocking-the-disk)); it is shown as the person's
own key is ([RecoveryKeyView](../account/shell-extension/recovery-key/RecoveryKeyView.qml)), and the old
one stops working once they have it. An
administrator renames the computer through hostnamectl. The Storage page
shows what [storage](storage/storage) measures: the disk, the person's home,
their apps, the extras, and their trash, which it empties.
[StorageWarning](shell-extension/StorageWarning.qml) tells the person, in a
notification, as the room the homes have left gets low, critical, or full
([home-sizes](../homes/sizes/home-sizes) `state`). The licenses add
their rows and page here ([licenses](../licenses/README.md)).
