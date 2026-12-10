// A state's video (wallpaper.json), looping without sound over its poster,
// filling the wallpaper, while `playing`; paused, its frame stays. Apart
// from Backdrop.qml, as Clip.qml is, so that only what plays one needs Qt
// Multimedia; without it, the poster shows alone.
import QtQuick
import QtMultimedia

Item {
    id: loop

    property url source
    property bool playing

    onPlayingChanged: playing ? player.play() : player.pause()

    MediaPlayer {
        id: player

        source: loop.source
        videoOutput: output
        loops: MediaPlayer.Infinite
        onMediaStatusChanged: if (mediaStatus === MediaPlayer.LoadedMedia && loop.playing)
            play()
    }
    VideoOutput {
        id: output
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
    }
}
