// How light a picture is along each edge, measured from its pixels: a
// picture of the person's own, once, when it is chosen; the pictures the
// package installs were measured when it was built (backgrounds.json). It
// draws the picture small to read it, so it must be in a window, such as
// below the Backdrop.
import QtQuick
import "tone.js" as Tone

Canvas {
    id: tone

    // The picture to measure, or "".
    property string source

    // Its luminance along each edge: { Top, Bottom, Left, Right }.
    signal measured(string source, var luminances)

    // Small: the bands' means need few pixels.
    width: 48
    height: 27

    onSourceChanged: {
        if (source && isImageLoaded(source))
            requestPaint();
        else if (source)
            loadImage(source);
    }
    onImageLoaded: requestPaint()
    onPaint: {
        if (!source || !isImageLoaded(source))
            return;
        const context = getContext("2d");
        context.clearRect(0, 0, width, height);
        context.drawImage(source, 0, 0, width, height);
        measured(source, Tone.edges(context.getImageData(0, 0, width, height).data, width, height));
    }
}
