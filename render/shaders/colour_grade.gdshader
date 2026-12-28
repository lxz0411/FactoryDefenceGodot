shader_type canvas_item;
render_mode unshaded;
#include "res://render/shaders/paint.gdshaderinc"
uniform bool high = true;
uniform sampler2D colour_buffer : hint_screen_texture, repeat_disable, filter_linear;

// The two five-sample Gaussian passes in the reference used a third-size
// buffer. Evaluate the product kernel here without another render target.
vec3 light_at(vec2 p) {
    vec3 c = sample_display(textureLod(colour_buffer, p, 0.0).rgb);
    return c * smoothstep(0.76, 1.0, max(c.r, max(c.g, c.b)));
}
vec3 row(vec2 p, vec2 axis) {
    vec3 c = light_at(p) * 0.227027;
    c += (light_at(p + axis * 1.384615) + light_at(p - axis * 1.384615)) * 0.316216;
    c += (light_at(p + axis * 3.230769) + light_at(p - axis * 3.230769)) * 0.070270;
    return c;
}
vec3 graded(vec2 uv, vec2 units) {
    vec2 x = vec2(3.6 * units.x, 0.0);
    vec2 y = vec2(0.0, 3.6 * units.y);
    vec3 c = sample_display(textureLod(colour_buffer, uv, 0.0).rgb);
    if (!high) return c;
    vec3 glow = row(uv, x) * 0.227027;
    glow += (row(uv + y * 1.384615, x) + row(uv - y * 1.384615, x)) * 0.316216;
    glow += (row(uv + y * 3.230769, x) + row(uv - y * 3.230769, x)) * 0.070270;
    float luma = dot(c, vec3(0.299, 0.587, 0.114));
    c = mix(vec3(luma), c, 1.095);
    c = (c - 0.31) * 1.035 + 0.31;
    c += glow * 0.315 * (1.0 - c * 0.68);
    vec2 k = (uv - 0.5) * 1.65;
    c *= 1.0 - 0.286 * pow(dot(k,k), 1.38);
    c += vec3(0.003, 0.008, 0.013);
    return c;
}
void fragment() {
    COLOR = vec4(graded(SCREEN_UV, SCREEN_PIXEL_SIZE), 1.0);
}
