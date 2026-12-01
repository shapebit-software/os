// How light a wallpaper is along each edge, for the text and icons drawn on
// it (Tone.qml): the mean luminance of a band along each edge, of a picture's
// pixels or of a gradient's stops, and whether dark marks read better there
// than light ones.
.pragma library

// How deep the band along an edge is, as a share of the picture.
const band = 0.15;

// Relative luminance (WCAG) of sRGB channels from 0 to 1.
function luminance(r, g, b) {
    const linear = c => c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
    return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b);
}

// The mean luminance of each edge's band of RGBA pixels, row by row.
function edges(data, width, height) {
    const rows = Math.max(1, Math.round(height * band));
    const columns = Math.max(1, Math.round(width * band));
    const sums = { Top: 0, Bottom: 0, Left: 0, Right: 0 };
    for (let y = 0; y < height; y++) {
        for (let x = 0; x < width; x++) {
            const i = (y * width + x) * 4;
            const l = luminance(data[i] / 255, data[i + 1] / 255, data[i + 2] / 255);
            if (y < rows)
                sums.Top += l;
            if (y >= height - rows)
                sums.Bottom += l;
            if (x < columns)
                sums.Left += l;
            if (x >= width - columns)
                sums.Right += l;
        }
    }
    return {
        Top: sums.Top / (rows * width),
        Bottom: sums.Bottom / (rows * width),
        Left: sums.Left / (columns * height),
        Right: sums.Right / (columns * height),
    };
}

// The luminance at each edge's middle of a gradient (Presets.gradients): a
// CSS angle, 180 from top to bottom, and stops of [position, OKLCH lightness,
// chroma, hue]. Lightness cubed is near enough luminance for its low chroma.
function gradientEdges(gradient) {
    const radians = gradient[0] * Math.PI / 180;
    const dx = Math.sin(radians), dy = -Math.cos(radians);
    const length = Math.abs(dx) + Math.abs(dy);
    const stops = gradient[1];
    const at = t => {
        if (t <= stops[0][0])
            return stops[0][1];
        for (let i = 1; i < stops.length; i++) {
            if (t <= stops[i][0]) {
                const f = (t - stops[i - 1][0]) / (stops[i][0] - stops[i - 1][0]);
                return stops[i - 1][1] + f * (stops[i][1] - stops[i - 1][1]);
            }
        }
        return stops[stops.length - 1][1];
    };
    const middles = { Top: [0, -0.5], Bottom: [0, 0.5], Left: [-0.5, 0], Right: [0.5, 0] };
    const found = {};
    for (const edge in middles)
        found[edge] = Math.pow(at(0.5 + (middles[edge][0] * dx + middles[edge][1] * dy) / length), 3);
    return found;
}

function contrast(a, b) {
    return (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05);
}

// Each edge true where marks of luminance `dark` read better than marks of
// luminance `light`.
function lightEdges(luminances, dark, light) {
    const found = {};
    for (const edge in luminances)
        found[edge] = contrast(luminances[edge], dark) > contrast(luminances[edge], light);
    return found;
}
