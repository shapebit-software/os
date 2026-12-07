#version 300 es
// Grayscale: Settings > Accessibility > Color filter, the compositor's screen
// shader (decoration.screen_shader). Every color as its luminance (Rec. 709).

precision mediump float;
in vec2 v_texcoord;
layout(location = 0) out vec4 fragColor;
uniform sampler2D tex;

void main() {
    vec4 c = texture(tex, v_texcoord);
    float y = dot(c.rgb, vec3(0.2126, 0.7152, 0.0722));
    fragColor = vec4(vec3(y), c.a);
}
