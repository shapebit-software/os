// Keeps a window as it is in every language, for what is the screen's or has
// no direction, such as the hot corner or what a screenshot picks: the module
// Translations mirrors each window's root in a language written right to
// left, and this turns it off again over the window's own content, `item`,
// the window's contentItem.
import QtQuick

QtObject {
    id: off

    required property Item item

    property list<QtObject> bindings: [
        Binding {
            target: off.item
            property: "LayoutMirroring.enabled"
            value: false
        },
        Binding {
            target: off.item
            property: "LayoutMirroring.childrenInherit"
            value: true
        }
    ]
}
