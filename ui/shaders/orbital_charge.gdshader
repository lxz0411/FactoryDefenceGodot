shader_type canvas_item;

uniform float charge : hint_range(0.0, 1.0) = 1.0;
uniform bool available = true;

void fragment() {
    vec2 p = UV - 0.5;
    float r = length(p);
    float aa = max(fwidth(r), 0.001);
    float angle = fract(atan(p.x, -p.y) / 6.2831853 + 1.0);
    float arc = (1.0 - smoothstep(0.5 - aa,0.5,r)) * smoothstep(0.449,0.464 + aa,r);
    float power = mix(0.07,1.0,step(angle,charge));
    float aura = max(0.0,1.0 - r * 2.0);
    float opacity = arc * power * (available ? 1.0 : 0.38);
    opacity += available ? aura * 0.22 : 0.0;
    COLOR = vec4(0.439,0.918,1.0,opacity);
}
