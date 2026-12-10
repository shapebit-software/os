# Fonts

The system's fonts, from Fedora but for IBM Plex Sans SC, JP, and KR, which
ShapeBit builds ([ibm-plex-sans-sc-fonts](../../third-party/ibm-plex-sans-sc-fonts/ibm-plex-sans-sc-fonts.spec),
[jp](../../third-party/ibm-plex-sans-jp-fonts/ibm-plex-sans-jp-fonts.spec),
[kr](../../third-party/ibm-plex-sans-kr-fonts/ibm-plex-sans-kr-fonts.spec)),
and one fontconfig file that orders them
([configuration/52-desktop-fonts.conf](configuration/52-desktop-fonts.conf)), a chain a role:

| Role | Chain |
| --- | --- |
| Interface (`system-ui`), Sans-serif | IBM Plex Sans → IBM Plex Sans Arabic → IBM Plex Sans SC → IBM Plex Sans JP → IBM Plex Sans KR → Noto Sans |
| Serif | IBM Plex Serif → Noto Naskh Arabic → Noto Serif CJK SC → Noto Serif |
| Monospace | IBM Plex Mono → Noto Sans Mono CJK SC → IBM Plex Sans Arabic → Noto Sans Mono |
| Emoji, at the end of each | Noto Color Emoji |

The rule: IBM Plex wherever it has a font for the role and the script, Noto
where it has none. IBM Plex draws Polish and Bulgarian, the Bulgarian letter
shapes included, in every role; Arabic, Chinese, Japanese, and Korean come
next, so that ShapeBit's languages show in each; Noto fills the rest, such
as polytonic Greek. Text in Japanese or Korean puts its own fonts first (IBM
Plex Sans JP or KR, Noto Serif CJK and Noto Sans Mono CJK in JP or KR), so
that the characters it shares with Chinese are drawn as its readers write
them; the serif and monospace chains' Noto CJK fonts draw all three. Programs name
a role, never a family: the shell and the login screen too, and GTK, whose
settings name them ([configuration/desktop-fonts.gschema.override](configuration/desktop-fonts.gschema.override)).
Flatpak applications see the fonts but not the rules, so the portal gives
them the families the roles are ([portal](../portal/backend/settings.rs)).

Settings > Appearance chooses a font for each role and adds one's own: the
extension in [shell-extension/](shell-extension/extension.qml), `shapebit-fonts-shell`. It
writes the person's choice as rules of their own
(`~/.config/fontconfig/conf.d/50-chosen-fonts.conf`), which apps follow as
they start, and sets the shell's own (`Theme.font`, `Theme.mono`), which
changes at once; it copies a font file to `~/.local/share/fonts` and loads
it into the shell, which reads the fonts installed only as it starts.

The file loads after the person's own (`50-user.conf`): each rule puts its
fonts before the role's name, so a later rule's go after an earlier one's,
and the person's choice comes first, if it is as strong (`binding="same"`),
since fontconfig weighs a strong family above a weak one, wherever it is.
Cantarell, which Fedora's default fonts bring, would take `system-ui` first
in an earlier rule, so the system's copy is not used. `fc-match` reads
`system-ui` as the family `system` at size `ui`: write `system\-ui`. Why these fonts, and the checks made by
hand, are in issue #57 and [language](../language/README.md).
