shader_type canvas_item;

uniform float ratio : hint_range(0.0, 1.0) = 1.0;
uniform float previous : hint_range(0.0, 1.0) = 1.0;
uniform bool wave = false;

// Divisions stay fixed to the full track while health changes.
void fragment() {
    vec2 pixels = 1.0 / fwidth(UV);
    float x = UV.x;
    if (wave) {
        float skew = (UV.y - 0.5) * pixels.y * 0.404;
        x = (UV.x * pixels.x + skew - 1.0) / (pixels.x - 2.0);
    }
    vec3 shade;
    if (wave) {
        shade = mix(vec3(0.161,0.25,0.298), vec3(1.0,0.407,0.302), step(x,ratio));
    } else {
        vec3 fill = mix(vec3(0.914,0.165,0.204), vec3(1.0,0.333,0.153), min(x / 0.62, 1.0));
        fill = mix(fill, vec3(1.0,0.675,0.259), max(0.0,(x - 0.62) / 0.38));
        fill = mix(fill, vec3(1.0,0.86,0.635), (1.0 - smoothstep(1.5,2.5,UV.y*pixels.y)) * 0.41);
        shade = mix(vec3(0.294,0.157,0.192), vec3(1.0,0.90,0.635), step(x,previous));
        shade = mix(shade, fill, step(x,ratio));
    }
    float to_tick = (1.0 - fract(x * 10.0)) * pixels.x * 0.1;
    float thickness = wave ? 1.0 : 2.0;
    float tick = 1.0 - smoothstep(thickness - 0.4, thickness + 0.4, to_tick);
    vec3 mark = wave ? vec3(0.114,0.082,0.141) : vec3(0.212,0.043,0.067);
    COLOR = vec4(mix(shade,mark,tick * 0.8), step(0.0,x) * step(x,1.0));
}
