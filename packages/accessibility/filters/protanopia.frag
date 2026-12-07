#version 300 es
// Red-green, protanopia: Settings > Accessibility > Color filter, the compositor's screen
// shader (decoration.screen_shader). For red that reads as dark: what is lost of red goes to green and blue.
// Daltonization: Machado, Oliveira and Fernandes (2009), in linear light.

precision mediump float;
in vec2 v_texcoord;
layout(location = 0) out vec4 fragColor;
uniform sampler2D tex;

// What the person sees, row by row.
const vec3 seen0 = vec3(0.152286, 1.052583, -0.204868);
const vec3 seen1 = vec3(0.114503, 0.786281, 0.099216);
const vec3 seen2 = vec3(-0.003882, -0.048116, 1.051998);
// Where what is lost goes, row by row.
const vec3 moved0 = vec3(0.000000, 0.000000, 0.000000);
const vec3 moved1 = vec3(0.700000, 1.000000, 0.000000);
const vec3 moved2 = vec3(0.700000, 0.000000, 1.000000);

vec3 apply(vec3 r0, vec3 r1, vec3 r2, vec3 c) {
    return vec3(dot(r0, c), dot(r1, c), dot(r2, c));
}

void main() {
    vec4 c = texture(tex, v_texcoord);
    vec3 linear = pow(c.rgb, vec3(2.2));
    vec3 lost = linear - apply(seen0, seen1, seen2, linear);
    vec3 corrected = clamp(linear + apply(moved0, moved1, moved2, lost), 0.0, 1.0);
    fragColor = vec4(pow(corrected, vec3(1.0 / 2.2)), c.a);
}
