// The capture overlay (Capture.qml) over one screen, with its windows: the
// overlay itself (CaptureWindow.qml), dimmed, with a panel at the bottom in
// the popovers' light glass, which picks what to capture
// (CapturePanel.qml), or what to share when an application asks
// (SharePicker.qml), and marks a screenshot up (CaptureMarkupBar.qml); the
// camera, in a window of its own that the person can drag
// (CaptureCamera.qml); the timer's countdown (CaptureCountdown.qml); and the
// flash where a screenshot saved without markup was taken (CaptureFlash.qml).
import QtQuick
import Quickshell
import qs.capture

Scope {
    id: overlay

    required property ShellScreen modelData

    CaptureWindow {
        display: overlay.modelData
    }
    CaptureCamera {
        display: overlay.modelData
    }
    CaptureCountdown {
        display: overlay.modelData
    }
    CaptureFlash {
        display: overlay.modelData
    }
}
