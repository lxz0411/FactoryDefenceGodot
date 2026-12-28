shader_type canvas_item;

uniform bool active = true;
uniform bool hover = false;

float stroke(float d, float radius, float width, float aa) {
    return 1.0 - smoothstep(width - aa, width + aa, abs(d - radius));
}

void fragment() {
    vec2 size = 1.0 / max(fwidth(UV), vec2(0.00001));
    float stretch = size.y / size.x;
    vec2 p = UV - vec2(0.5,stretch > 1.42 ? 0.649 : 0.598);
    vec2 plane = p * vec2(1.0,5.4 * stretch);
    float d = length(plane);
    float aa = max(0.002, fwidth(d) * 0.60);
    float line = stroke(d,0.287,0.0026,aa);
    line += stroke(d,0.33,0.0018,aa) * 0.34;
    float arc = step(0.072,fract(atan(plane.y,plane.x) * 1.27324));
    line += stroke(d,0.36,0.002,aa) * 0.72 * arc;
    line *= clamp(0.005 / aa,0.22,1.0);

    vec3 c = mix(vec3(0.032,0.096,0.16),vec3(0.07,0.17,0.245),UV.y);
    if (active) {
        c += vec3(0.02,0.11,0.15) * exp(-d*6.0);
        c += vec3(0.25,0.8,1.0) * line * 0.72;
    } else {
        c = vec3(0.037,0.109,0.166);
    }
    if (hover) {
        c += vec3(0.039,0.095,0.11);
        vec2 edge = min(UV,1.0 - UV) * size;
        c = mix(vec3(0.24,0.57,0.68),c,smoothstep(0.45,1.4,min(edge.x,edge.y)));
    }
    if ((1.0-UV.y) * size.y < 2.0) {
        if (!active) c = vec3(0.17,0.267,0.329);
        else if (abs(p.x) < 0.474) c = vec3(0.526,0.945,1.0) * (abs(p.x) < 0.18 ? 1.0 : 0.57);
    }
    COLOR = vec4(c,active ? 1.0 : 0.72);
}
