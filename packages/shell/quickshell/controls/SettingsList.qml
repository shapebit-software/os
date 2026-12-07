// A list in Settings: its rows, one under another, in a card with a border,
// as wide as where it is unless given a width. Rows are its children; one
// that may have none says when it shows, as hiding it hides them too.
import QtQuick
import qs.services

Rectangle {
    default property alias rows: column.data

    width: parent?.width ?? 0
    height: column.height + 2
    color: Theme.surface
    border.color: Theme.line

    Column {
        id: column

        // As wide as the list less its border: not mirrored.
        x: 1
        y: 1
        width: parent.width - 2
    }
}
