#version 300 es
// Inverted: Settings > Accessibility > Color filter, the compositor's screen
// shader (decoration.screen_shader). Light becomes dark, colors their opposites.

precision mediump float;
in vec2 v_texcoord;
layout(location = 0) out vec4 fragColor;
uniform sampler2D tex;

void main() {
    vec4 c = texture(tex, v_texcoord);
    fragColor = vec4(1.0 - c.rgb, c.a);
}
