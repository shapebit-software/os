// An adaptive wallpaper's layers (wallpaper.json), over the state it shows,
// in order: pictures with transparency, PNGs or animated WebPs, one moving
// along its path by the sun, from sunrise to sunset, one fading by the
// sun's height, one filling the screen, each shown while its conditions fit
// (adaptive.js). They move in steps, each `every` minutes, gliding over
// `glide` seconds between, so that nothing is drawn again in between; an
// animated one plays while `moving`. With motion `reduced`, they keep
// still, and step without gliding. Backdrop.qml shows them on the wallpaper
// itself.
// A picture, the sun's path across the sky: not mirrored.
pragma ComponentBehavior: Bound
import QtQuick
import "adaptive.js" as Adaptive

Item {
    id: layers

    // The layers, as the index has them: { image, when, move, fade, size,
    // every, glide }, image a file (Presets.url).
    property var list: []
    // Where the computer is (Presets.placeOf), or null.
    property var place: null
    property bool moving
    property bool reduced

    LayoutMirroring.enabled: false
    LayoutMirroring.childrenInherit: true
    Repeater {
        model: layers.list

        Item {
            id: layer

            required property var modelData
            readonly property bool moves: modelData.move !== undefined
            readonly property bool animated: /\.webp$/.test(modelData.image)
            readonly property int glide: layers.reduced ? 0 : (modelData.glide ?? 4) * 1000
            // The conditions, as of the last step.
            property var now: Adaptive.conditions(new Date(), layers.place)
            property real day: Adaptive.daylight(new Date(), layers.place) ?? -1
            readonly property var point: moves && day >= 0 ? Adaptive.along(modelData.move.path, day) : [0.5, 0.5]
            // The picture's own width and height, once loaded.
            readonly property real aspect: picture.implicitWidth > 0 ? picture.implicitHeight / picture.implicitWidth : 1

            function step() {
                now = Adaptive.conditions(new Date(), layers.place);
                day = Adaptive.daylight(new Date(), layers.place) ?? -1;
            }

            visible: Adaptive.fitsAll(modelData.when, now) && (!moves || day >= 0)
            opacity: modelData.fade ? Adaptive.fade(modelData.fade.sun, now.sun, now.time) : 1
            width: moves ? layers.width * (modelData.size ?? 0.1) : layers.width
            height: moves ? width * aspect : layers.height
            x: moves ? point[0] * layers.width - width / 2 : 0
            y: moves ? point[1] * layers.height - height / 2 : 0

            Behavior on x {
                NumberAnimation { duration: layer.glide; easing.type: Easing.InOutSine }
            }
            Behavior on y {
                NumberAnimation { duration: layer.glide; easing.type: Easing.InOutSine }
            }
            Behavior on opacity {
                NumberAnimation { duration: layer.glide }
            }

            Loader {
                id: picture

                anchors.fill: parent
                sourceComponent: layer.animated ? animation : still
            }
            Component {
                id: still

                Image {
                    source: Presets.url(layer.modelData.image)
                    asynchronous: true
                    fillMode: layer.moves ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                    sourceSize.width: layer.width
                }
            }
            Component {
                id: animation

                AnimatedImage {
                    source: Presets.url(layer.modelData.image)
                    asynchronous: true
                    fillMode: layer.moves ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                    paused: !layers.moving || layers.reduced
                }
            }

            Timer {
                interval: (layer.modelData.every ?? 15) * 60000
                running: true
                repeat: true
                onTriggered: layer.step()
            }
        }
    }
}
