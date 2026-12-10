// What the capture overlay picks, as plain geometry (CaptureSelection.qml),
// tested by tst_selection.qml. Rectangles are Qt.rect values in the screen's
// coordinates.
.pragma library

const none = Qt.rect(0, 0, 0, 0);

// What lights up: the area being marked up; nothing when nothing is picked;
// the whole screen; the window under the pointer, in Window until one is
// clicked; or what is picked.
function lit(marking, area, picks, mode, whole, picked, hovered) {
    return marking ? area
        : !picks ? none
        : mode === "Screen" ? whole
        : mode === "Window" && picked.width === 0 ? hovered : picked;
}

// The window, {address, rect}, at a point, or null.
function windowAt(windows, x, y) {
    return windows.find(w => x >= w.rect.x && x < w.rect.x + w.rect.width
        && y >= w.rect.y && y < w.rect.y + w.rect.height) ?? null;
}

// Whether a point is inside a rectangle that is not empty.
function inside(r, x, y) {
    return r.width > 0 && r.x <= x && x < r.x + r.width && r.y <= y && y < r.y + r.height;
}

// The selection between where a drag started and where it is.
function drawn(start, x, y) {
    return Qt.rect(Math.min(start.x, x), Math.min(start.y, y), Math.abs(x - start.x), Math.abs(y - start.y));
}

// A rectangle kept inside a screen of a width and a height.
function bounded(r, width, height) {
    const x = Math.max(0, Math.min(r.x, width - r.width)), y = Math.max(0, Math.min(r.y, height - r.height));
    return Qt.rect(x, y, Math.min(r.width, width), Math.min(r.height, height));
}

// A selection resized from a corner, [0 or 1, 0 or 1] (left or right, top or
// bottom), moved by dx and dy: the opposite corner stays where it is.
function resized(from, corner, dx, dy) {
    const fixedX = corner[0] ? from.x : from.x + from.width;
    const fixedY = corner[1] ? from.y : from.y + from.height;
    const x = (corner[0] ? from.x + from.width : from.x) + dx;
    const y = (corner[1] ? from.y + from.height : from.y) + dy;
    return Qt.rect(Math.min(fixedX, x), Math.min(fixedY, y), Math.abs(x - fixedX), Math.abs(y - fixedY));
}

// Whether a selection is large enough to capture.
function big(r) {
    return r.width >= 4 && r.height >= 4;
}
