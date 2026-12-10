// A transition's clip (wallpaper.json's between), played once over the
// wallpaper, filling it, without sound, then `ended`; or `failed`, such as
// without Qt Multimedia, where Backdrop.qml crossfades instead. Apart from
// Backdrop.qml, so that only what plays a clip needs Qt Multimedia.
import QtQuick
import QtMultimedia

Item {
    id: clip

    property url source
    signal ended
    signal failed

    MediaPlayer {
        id: player

        source: clip.source
        videoOutput: output
        onMediaStatusChanged: {
            if (mediaStatus === MediaPlayer.LoadedMedia)
                play();
            else if (mediaStatus === MediaPlayer.EndOfMedia)
                clip.ended();
            else if (mediaStatus === MediaPlayer.InvalidMedia)
                clip.failed();
        }
        onErrorOccurred: clip.failed()
    }
    VideoOutput {
        id: output
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
    }

    // One that does not end, such as one stalled, ends by its length and a
    // little more, or half a minute.
    Timer {
        running: true
        interval: player.duration > 0 ? player.duration + 3000 : 30000
        onTriggered: clip.ended()
    }
}
