// What the camera sees, mirrored as in a mirror, in a rounded frame: the
// picture that capture/camera writes, read again up to 25 times a second,
// in turns into two images; the last one read whole is on top. In the
// overlay's preview (CapturePreview.qml) and in the camera's own window
// (CaptureCamera.qml).
import QtQuick
import QtQuick.Effects
import qs.services
import qs.capture

Item {
    id: view

    property real corner
    property bool shadow
    property int frame
    property Image front: first

    function next() {
        const back = front === first ? second : first;
        if (back.status === Image.Loading)
            return;
        back.source = `file://${Capture.cameraPicture}?${++frame}`;
    }

    RectangularShadow {
        visible: view.shadow
        anchors.fill: parent
        offset.y: 6
        blur: 20
        radius: view.corner
        color: Theme.shadow(0.35)
    }
    Rectangle {
        anchors.fill: parent
        radius: view.corner
        color: Theme.scrim(0.8)
    }
    Timer {
        running: view.visible && Capture.cameraShown
        interval: 40
        repeat: true
        onTriggered: view.next()
    }
    Item {
        id: pictures

        anchors.fill: parent
        visible: false

        Image {
            id: first

            anchors.fill: parent
            z: view.front === first ? 1 : 0
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            onStatusChanged: {
                if (status === Image.Ready)
                    view.front = first;
            }
        }
        Image {
            id: second

            anchors.fill: parent
            z: view.front === second ? 1 : 0
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            onStatusChanged: {
                if (status === Image.Ready)
                    view.front = second;
            }
        }
    }
    Item {
        id: shape

        anchors.fill: parent
        visible: false
        layer.enabled: true

        Rectangle {
            anchors.fill: parent
            radius: view.corner
        }
    }
    MultiEffect {
        anchors.fill: parent
        visible: view.front.status === Image.Ready
        source: pictures
        maskEnabled: true
        maskSource: shape
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
        transform: Scale {
            origin.x: view.width / 2
            xScale: -1
        }
    }
}
