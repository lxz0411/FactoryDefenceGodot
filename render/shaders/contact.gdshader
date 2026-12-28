shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, blend_mul;

#include "res://render/shaders/paint.gdshaderinc"

uniform sampler2D view_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D surface : hint_screen_texture, repeat_disable, filter_nearest;

void vertex() {
    POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

// The game uses an orthographic lens. Reverse Z is linear and only differences
// matter here. Use a fixed world-space sampling radius when zooming in.
float depth_at(vec2 point, float span) {
    return textureLod(view_depth, point, 0.0).r * span;
}

float contact(vec2 at, vec2 pixel, vec3 extent) {
    float z = depth_at(at, extent.z);
    vec2 pitch = pixel * extent.xy;
    float l = z - depth_at(at - vec2(pixel.x, 0.0), extent.z);
    float r = depth_at(at + vec2(pixel.x, 0.0), extent.z) - z;
    float b = z - depth_at(at + vec2(0.0, pixel.y), extent.z);
    float t = depth_at(at - vec2(0.0, pixel.y), extent.z) - z;
    vec2 slope = vec2(abs(l) < abs(r) ? l : r, abs(b) < abs(t) ? b : t);
    vec3 n = normalize(vec3(-slope / pitch, 1.0));
    vec2 dir = vec2(0.866, 0.5);
    float ao = 0.0;
    float radius = clamp(pitch.x * 13.0, 0.164, 0.345);
    for (int j=0; j<12; j++) {
        float k = (float(j) + 0.93) / 12.0;
        vec2 step_uv = floor(dir * (k * radius) / pitch + 0.5) * pixel;
        vec2 sample_at = at + step_uv * vec2(1.0, -1.0);
        vec3 ray = vec3(extent.xy * step_uv, depth_at(sample_at, extent.z) - z);
        float d2 = dot(ray, ray);
        float weight = max(0.0, 1.0 - d2 * 5.2);
        ao += max(0.0, dot(ray, n) - 0.0045) * inversesqrt(d2 + 0.0008) * weight;
        dir = mat2(vec2(-0.737369, 0.67549), vec2(-0.67549, -0.737369)) * dir;
    }
    return min(0.48, ao * 0.121);
}

void fragment() {
    vec3 extent = abs(vec3(2.0 * INV_PROJECTION_MATRIX[0].x,
                           2.0 * INV_PROJECTION_MATRIX[1].y,
                           INV_PROJECTION_MATRIX[2].z));
    float ao = contact(SCREEN_UV, 1.0 / VIEWPORT_SIZE, extent);
    vec3 linear = max(textureLod(surface, SCREEN_UV, 0.0).rgb, vec3(0.00001));
    vec3 color = mix(linear * 12.92, 1.055 * pow(linear, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), linear));
    if (board_buffer) color = linear;
    float peak = max(color.r, max(color.g, color.b));
    float amount = ao * (1.0 - smoothstep(0.73, 1.0, peak) * 0.83);
    ALBEDO = board_light(color * (1.0 - amount * vec3(1.0, 0.94, 0.87))) / linear;
    ALPHA = 1.0;
}
