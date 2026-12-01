// A wallpaper, by its name (Presets.qml): a picture, by its file name, or one
// of an adaptive wallpaper's, "SET/NAME.jpg"; a gradient; or "Image", a
// picture of the person's own. Anything else, and a picture that does not
// load, shows the fallback, Pebbles. The next one loads behind the one shown, then fades in
// over `fade`. The shell, the lock screen, the login screen, and the
// installer draw theirs with it.
import QtQuick
import Colors

Item {
    id: backdrop

    property string name: Presets.fallback
    // The picture of one's own, for "Image".
    property url picture
    // How long the next wallpaper takes to fade in, in milliseconds: quick
    // for one chosen, slow for an adaptive wallpaper's change of light.
    property int fade: 400
    // The wallpaper it shows now, once drawn: its name, Pebbles in place of
    // one that does not load, or "" before anything has loaded.
    readonly property string shown: current.ready ? current.shownName : ""

    // The one shown, and the one that loads behind it.
    property Look current: first
    readonly property Look next: current === first ? second : first
    property bool started

    function show() {
        if (!started)
            return;
        if (current.name === name && current.picture.toString() === picture.toString() && !fading.running)
            return;
        fading.stop();
        next.opacity = 0;
        next.z = 1;
        current.z = 0;
        next.name = name;
        next.picture = picture;
        if (next.ready)
            fading.start();
    }

    clip: true
    onNameChanged: show()
    onPictureChanged: show()
    Component.onCompleted: {
        first.name = name;
        first.picture = picture;
        started = true;
    }

    // One wallpaper, drawn.
    component Look: Item {
        id: look

        property string name
        property url picture
        // Its picture did not load: Pebbles in its place.
        property bool failed

        readonly property var gradient: Presets.gradients[name] ?? null
        readonly property bool own: name === "Image" && picture.toString() !== ""
        readonly property url source: name === "" || gradient ? ""
            : failed || !own && !Presets.picture(name).toString() ? Presets.picture(Presets.fallback)
            : own ? picture : Presets.picture(name)
        readonly property bool ready: gradient !== null || image.status === Image.Ready
        readonly property string shownName: gradient || !failed && (own || Presets.picture(name).toString()) ? name : Presets.fallback

        onNameChanged: failed = false
        onPictureChanged: failed = false

        // A gradient along a CSS angle: 180 runs from top to bottom. A
        // vertical gradient, turned to the angle, as long as CSS makes it, so
        // its ends touch the corners, and wide enough to cover the screen.
        Rectangle {
            id: gradientFill

            readonly property real angle: look.gradient?.[0] ?? 180
            readonly property real radians: angle * Math.PI / 180

            function stop(i: int): var {
                const stops = look.gradient?.[1] ?? [[0, 0, 0, 0]];
                return stops[Math.min(i, stops.length - 1)];
            }

            visible: look.gradient !== null
            anchors.centerIn: parent
            width: look.width + look.height
            height: Math.abs(look.width * Math.sin(radians)) + Math.abs(look.height * Math.cos(radians))
            rotation: angle - 180
            // Two stops or three; with two, the last repeats.
            gradient: Gradient {
                GradientStop { position: gradientFill.stop(0)[0]; color: Colors.oklch(...gradientFill.stop(0).slice(1)) }
                GradientStop { position: gradientFill.stop(1)[0]; color: Colors.oklch(...gradientFill.stop(1).slice(1)) }
                GradientStop { position: gradientFill.stop(2)[0]; color: Colors.oklch(...gradientFill.stop(2).slice(1)) }
            }
        }

        Image {
            id: image

            anchors.fill: parent
            visible: status === Image.Ready
            source: look.source
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            // A picture as large as the screen at most.
            sourceSize.width: look.width
            onStatusChanged: if (status === Image.Error)
                look.failed = true
        }
    }

    Look {
        id: first
        anchors.fill: parent
    }
    Look {
        id: second
        anchors.fill: parent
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
            before.name = "";
        }
    }
}
