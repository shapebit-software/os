// A wallpaper's picture, by its file: one of the index's, such as
// "four-seasons/europe-winter-day.jpg" (Presets.resolve), or a person's own,
// by its path from /. One that does not load shows the fallback, Pebbles. The
// next one loads behind the one shown, then fades in over `fade`, its
// `focusPoint` kept in view as it is cropped to fill. The shell, the lock
// screen, the login screen, and the installer draw theirs with it.
import QtQuick

Item {
    id: backdrop

    property string file: Presets.fallback
    // How long the next picture takes to fade in, in milliseconds: quick for
    // one chosen, slow for an adaptive wallpaper's change of light.
    property int fade: 400
    // The point kept in view as the picture is cropped: [x, y], 0 to 1.
    property var focusPoint: [0.5, 0.5]
    // The file it shows now, once drawn: its own, the fallback in place of
    // one that does not load, or "" before anything has loaded.
    readonly property string shown: current.ready ? current.shownFile : ""

    // The one shown, and the one that loads behind it.
    property Look current: first
    readonly property Look next: current === first ? second : first
    property bool started

    function show() {
        if (!started || current.file === file && !fading.running)
            return;
        fading.stop();
        next.opacity = 0;
        next.z = 1;
        current.z = 0;
        next.file = file;
        if (next.ready)
            fading.start();
    }

    clip: true
    onFileChanged: show()
    Component.onCompleted: {
        first.file = file;
        started = true;
    }

    // One picture, drawn.
    component Look: Item {
        id: look

        property string file
        property var focusPoint: [0.5, 0.5]
        // Its picture did not load: the fallback in its place.
        property bool failed

        readonly property string shownFile: failed ? Presets.fallback : file
        readonly property bool ready: image.status === Image.Ready

        onFileChanged: failed = false

        Image {
            id: image

            anchors.fill: parent
            visible: status === Image.Ready
            source: look.file ? Presets.url(look.shownFile) : ""
            fillMode: Image.PreserveAspectCrop
            // The crop keeps the focus in view.
            horizontalAlignment: look.focusPoint[0] < 0.34 ? Image.AlignLeft : look.focusPoint[0] > 0.66 ? Image.AlignRight : Image.AlignHCenter
            verticalAlignment: look.focusPoint[1] < 0.34 ? Image.AlignTop : look.focusPoint[1] > 0.66 ? Image.AlignBottom : Image.AlignVCenter
            asynchronous: true
            // A picture as large as the screen at most.
            sourceSize.width: look.width
            onStatusChanged: if (status === Image.Error && !look.failed)
                look.failed = true
        }
    }

    Look {
        id: first
        anchors.fill: parent
        focusPoint: backdrop.focusPoint
    }
    Look {
        id: second
        anchors.fill: parent
        focusPoint: backdrop.focusPoint
        opacity: 0
    }

    // The next one fades in once it has loaded; then it is the one shown,
    // and the one before lets its picture go.
    Connections {
        target: backdrop.next

        function onReadyChanged() {
            if (backdrop.next.ready && backdrop.next.z === 1 && backdrop.next.opacity === 0 && !fading.running)
                fading.start();
        }
    }
    NumberAnimation {
        id: fading

        target: backdrop.next
        property: "opacity"
        to: 1
        duration: backdrop.fade
        easing.type: Easing.InOutQuad
        onFinished: {
            const before = backdrop.current;
            backdrop.current = backdrop.next;
            before.file = "";
        }
    }
}
