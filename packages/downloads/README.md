# Downloads

The one queue of everything the desktop downloads and installs: the package
`shapebit-downloads`.

Everything goes through [downloads](downloads): the browser and apps from
Welcome, installs and removals in Settings > Apps, extras, and the daily app
updates. One job runs at a time, outside the shell, so it goes on if the
shell restarts; `shapebit-downloads.service` resumes what a logout stopped at the next
sign-in, and a download goes on where it stopped. Its QML,
[queue](shell-extension/), the module `qs.downloads` and a shell extension
([extension.qml](shell-extension/extension.qml)), only shows the queue, from
`~/.local/state/shapebit/downloads.json`, and puts jobs in: Settings >
Downloads, and the downloads in the notifications' panel.
