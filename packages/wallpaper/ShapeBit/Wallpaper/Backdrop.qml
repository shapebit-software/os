// A wallpaper's picture, by its file: one of the index's, such as
// "four-seasons/europe-winter-day.jpg" (Presets.resolve), or a person's own,
// by its path from /. One that does not load shows the fallback, Pebbles. The
// next one loads behind the one shown, then comes in as its `transition`
// says (adaptive.js): crossfade fades it in; dissolve, in grains; wipe, from
// the bottom up; blur, the one before blurring away; or a clip plays once
// over both (Clip.qml), and it shows as the clip ends. A state that moves,
// an animation or a video (Loop.qml), plays over its poster, the file, while
// `moving`. An adaptive wallpaper's layers go over it (Layers.qml). Its
// `focusPoint` stays in view as it is cropped to fill. The shell, the lock
// screen, the login screen, and the installer draw theirs with it.
import QtQuick
import QtQuick.Effects

Item {
    id: backdrop

    property string file: Presets.fallback
    // How the next picture comes in: { style, seconds, video }.
    property var transition: ({ style: "crossfade", seconds: 0.4, video: "" })
    // The point kept in view as the picture is cropped: [x, y], 0 to 1.
    property var focusPoint: [0.5, 0.5]
    // Whether it is the wallpaper itself, live: it plays a transition's clip
    // and shows the layers, where what shows it behind, such as Settings,
    // comes in by its style alone, without them.
    property bool live
    // An adaptive wallpaper's layers, over its state (Layers.qml), and where
    // the computer is, for the sun.
    property var layers: []
    property var place: null
    // What moves, by its poster's file: { kind, file }, an animation or a
    // video (the index's motion); whether it moves now, or is paused; and
    // whether motion is reduced: still, and every change a crossfade.
    property var motions: ({})
    property bool moving
    property bool reduced
    // The file it shows now, once drawn: its own, the fallback in place of
    // one that does not load, or "" before anything has loaded.
    readonly property string shown: current.ready ? current.shownFile : ""

    // The one shown, and the one that loads behind it, and how far it has
    // come in, from 0 to 1.
    property Look current: first
    readonly property Look next: current === first ? second : first
    property real progress
    property string style: "crossfade"
    // The next one has to load before it comes in.
    property bool waiting
    property bool started

    function show() {
        if (!started || current.file === file && !fading.running && !clips.active)
            return;
        fading.stop();
        waiting = false;
        clips.active = false;
        current.blur = 0;
        next.mask = "";
        next.opacity = 0;
        next.z = 1;
        current.z = 0;
        next.file = file;
        next.motion = motions[file] ?? null;
        if (reduced) {
            begin("crossfade");
        } else if (transition?.video && live) {
            clips.clipFile = Presets.url(transition.video);
            clips.active = true;
        } else {
            begin(transition?.style ?? "crossfade");
        }
    }

    // The next one comes in, once it has loaded, in a style.
    function begin(how: string) {
        style = how;
        next.mask = how === "dissolve" || how === "wipe" ? how : "";
        next.maskItem = how === "dissolve" ? grains : rising;
        progress = 0;
        apply();
        waiting = !next.ready;
        if (!waiting)
            fading.start();
    }

    function apply() {
        next.opacity = style === "crossfade" || style === "blur" ? progress : 1;
        next.reveal = progress;
        current.blur = style === "blur" ? progress : 0;
    }

    // It is the one shown; the one before lets its picture go.
    function finish() {
        const before = current;
        next.mask = "";
        next.opacity = 1;
        before.blur = 0;
        current = next;
        before.file = "";
    }

    clip: true
    onFileChanged: show()
    onProgressChanged: apply()
    Component.onCompleted: {
        first.file = file;
        first.motion = motions[file] ?? null;
        started = true;
    }

    // One picture, drawn, and as it comes in: masked, or blurred.
    component Look: Item {
        id: look

        property string file
        property var focusPoint: [0.5, 0.5]
        // Its picture did not load: the fallback in its place.
        property bool failed
        property string mask
        property Item maskItem
        property real reveal: 1
        property real blur
        // What moves over it, as the backdrop says.
        property var motion: null
        property bool live
        property bool moving
        property bool reduced

        readonly property string shownFile: failed ? Presets.fallback : file
        readonly property bool ready: image.status === Image.Ready
        // Masked or blurred, while it comes in: drawn through the effect.
        readonly property bool effected: mask !== "" || blur > 0

        onFileChanged: failed = false

        Image {
            id: image

            anchors.fill: parent
            visible: status === Image.Ready && !look.effected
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
        MultiEffect {
            anchors.fill: parent
            visible: look.effected && image.status === Image.Ready
            source: image
            maskEnabled: look.mask !== ""
            maskSource: look.maskItem
            maskThresholdMin: 1 - look.reveal
            maskSpreadAtMin: 0.3
            blurEnabled: look.blur > 0
            blur: look.blur
            blurMax: 64
        }
        // Its motion, over its poster, once it has come in: an animation, or a
        // video (Loop.qml), paused while it does not move.
        Loader {
            anchors.fill: parent
            active: look.live && !look.reduced && look.motion !== null && look.file !== ""
            visible: !look.effected
            sourceComponent: look.motion?.kind === "animation" ? animated : null
            source: look.motion?.kind === "video" ? Qt.resolvedUrl("Loop.qml") : ""
            onLoaded: {
                item.source = Presets.url(look.motion.file);
                if (look.motion.kind === "video")
                    item.playing = Qt.binding(() => look.moving);
                else
                    item.paused = Qt.binding(() => !look.moving);
            }
        }
        Component {
            id: animated

            AnimatedImage {
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }
    }

    Look {
        id: first
        anchors.fill: parent
        focusPoint: backdrop.focusPoint
        live: backdrop.live
        moving: backdrop.moving
        reduced: backdrop.reduced
    }
    Look {
        id: second
        anchors.fill: parent
        focusPoint: backdrop.focusPoint
        live: backdrop.live
        moving: backdrop.moving
        reduced: backdrop.reduced
        opacity: 0
    }

    Layers {
        anchors.fill: parent
        z: 1.5
        visible: backdrop.live && backdrop.layers.length > 0
        list: visible ? backdrop.layers : []
        place: backdrop.place
        moving: backdrop.moving
        reduced: backdrop.reduced
    }

    // The masks: grains, drawn once, and a rise from the bottom.
    Canvas {
        id: grains

        width: 160
        height: 90
        visible: false
        layer.enabled: true
        onPaint: {
            const context = getContext("2d");
            const data = context.createImageData(width, height);
            for (let i = 0; i < data.data.length; i += 4) {
                data.data[i] = data.data[i + 1] = data.data[i + 2] = 255;
                data.data[i + 3] = 1 + Math.floor(Math.random() * 254);
            }
            context.putImageData(data, 0, 0);
        }
    }
    Rectangle {
        id: rising

        width: 16
        height: 90
        visible: false
        layer.enabled: true
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.01) }
            GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 1) }
        }
    }

    // The next one comes in once it has loaded.
    Connections {
        target: backdrop.next

        function onReadyChanged() {
            if (backdrop.next.ready && backdrop.waiting) {
                backdrop.waiting = false;
                fading.start();
            }
        }
    }
    NumberAnimation {
        id: fading

        target: backdrop
        property: "progress"
        from: 0
        to: 1
        duration: (backdrop.transition?.seconds ?? 0.4) * 1000
        easing.type: Easing.InOutQuad
        onFinished: backdrop.finish()
    }

    // A clip, over both, if the transition has one: as it ends, the next one
    // shows, and the clip fades away; one that cannot play crossfades.
    Loader {
        id: clips

        property url clipFile

        anchors.fill: parent
        z: 2
        active: false
        // Only as one plays, so that what never plays one needs no Qt
        // Multimedia.
        source: active ? Qt.resolvedUrl("Clip.qml") : ""
        onLoaded: item.source = clipFile
        onStatusChanged: if (status === Loader.Error) {
            active = false;
            backdrop.begin("crossfade");
        }

        Connections {
            target: clips.item
            ignoreUnknownSignals: true

            function onEnded() {
                backdrop.finish();
                clipFading.start();
            }
            function onFailed() {
                clips.active = false;
                backdrop.begin("crossfade");
            }
        }
        NumberAnimation on opacity {
            id: clipFading
            running: false
            from: 1
            to: 0
            duration: 300
            onFinished: {
                clips.active = false;
                clips.opacity = 1;
            }
        }
    }
}
