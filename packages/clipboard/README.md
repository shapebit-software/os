# Clipboard

Copied text, kept after the application it came from closes: the package
`shapebit-clipboard`.

[shapebit-clipboard.service](clipboard.service) runs with the session: wl-paste hands
each copy to clipman, which keeps only the last one, in the runtime
directory, so nothing copied reaches the disk, and offers it again once the
application that copied it closes.
