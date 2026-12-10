// What the portal adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/portal.qml, with its
// QML as the module qs.portal beside it: the shell's end of the portal
// backend, from the start (Portal.qml), which answers what applications ask
// with the file chooser and the questions, and passes the rest to the
// extensions that answer them (Extension.portals), such as capture's
// screenshots. It provides the file chooser to the shell too, as
// `choose-file`: (question, reply), the question as an application's (the
// title, the accept button's label, the filters), reply given the paths
// picked.
import QtQuick
import qs.portal
import qs.services

Extension {
    // The portals listen from the start, for applications to ask.
    readonly property string listening: Portal.path

    name: "portal"
    api: 2
    surfaces: [fileChooser, question]
    provides: ({ "choose-file": (question, reply) => FileChooser.askFor(question, reply) })

    property Component fileChooser: Component { FileChooserDialog {} }
    property Component question: Component { QuestionDialog {} }
}
