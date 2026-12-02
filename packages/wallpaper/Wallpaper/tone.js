// Whether dark text and icons read better than light ones along a
// wallpaper's edges, and over it as a whole, by each edge's luminance, which the build and the
// importing measure (manifest/manifest.py).
.pragma library

// Relative luminance (WCAG) of sRGB channels from 0 to 1.
function luminance(r, g, b) {
    const linear = c => c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
    return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b);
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

// Whether marks of luminance `dark` read better than marks of luminance
// `light` over the wallpaper as a whole: by the mean of its edges.
function isLight(luminances, dark, light) {
    const values = Object.values(luminances);
    if (!values.length)
        return false;
    const mean = values.reduce((a, b) => a + b, 0) / values.length;
    return contrast(mean, dark) > contrast(mean, light);
}
