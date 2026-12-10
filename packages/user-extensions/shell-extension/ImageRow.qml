// A picture row of a user extension (userextensions.js), its own PNG or SVG,
// which the host checked: a wide control of a row (SettingsRow.qml), as tall
// as the picture at its width, up to 240 px.
import QtQuick

Item {
    id: image

    property var row

    implicitHeight: Math.min(240, picture.sourceSize.width > 0 ? width * picture.sourceSize.height / picture.sourceSize.width : 0)

    Image {
        id: picture

        anchors.fill: parent
        source: image.row?.data?.picture ?? ""
        fillMode: Image.PreserveAspectFit
        sourceSize.width: 640
    }
}
