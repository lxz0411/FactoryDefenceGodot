shader_type canvas_item;

uniform bool stacked = false;

void fragment() {
    vec2 size = 1.0 / fwidth(UV);
    vec2 p = UV * size;
    float x = clamp(UV.x + (UV.y - 0.5) * 0.036, 0.0, 1.0);
    vec4 base = mix(vec4(0.392,0.133,0.133,0.96), vec4(0.165,0.078,0.106,0.93), min(x * 4.0, 1.0));
    base = mix(base, vec4(0.094,0.059,0.094,0.93), clamp((x - 0.25) / 0.58, 0.0, 1.0));
    base = mix(base, vec4(0.22,0.09,0.122,0.93), clamp((x - 0.83) / 0.17, 0.0, 1.0));
    float seam = min(p.x, size.x - p.x) + size.y - p.y;
    float edge = min(p.y, size.y - p.y);
    base.rgb = mix(base.rgb, vec3(1.0,0.467,0.31), (1.0 - smoothstep(0.6,1.4,edge)) * 0.54);
    base.rgb += vec3(0.21,0.043,0.0) * exp(-length((UV - vec2(0.08,0.52)) * vec2(25.0,3.1)));
    if (!stacked) {
        base.a *= smoothstep(15.3,16.6,seam);
    }
    COLOR = base;
}
