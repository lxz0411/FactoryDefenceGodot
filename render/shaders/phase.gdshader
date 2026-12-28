// Transient digital afterimage. Per-instance alpha tracks the part of the
// original shell still visible as the scan plane climbs from the ground up.
shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never;
#include "res://render/shaders/paint.gdshaderinc"
varying flat float remaining;
varying vec3 local;
varying vec3 normal;

void vertex(){
    remaining = COLOR.a;
    local = VERTEX;
    normal = normalize(MODELVIEW_NORMAL_MATRIX*CUSTOM0.xyz);
}

void fragment(){
    float t = 1.-remaining;
    vec3 tile = floor(local*23.);
    float salt = fract(dot(vec3(.75487766,.5698403,.4562),tile));
    float cutoff = t*1.04 - .19 + .18*(salt-.5);
    float z = local.y - cutoff;
    if(z<0.)discard;
    float pulse = .5+.5*cos(74.*local.y-18.*t);
    float edge = pow(1.-clamp(abs(normal.z),0.,1.),1.27);
    float scan = 1.-smoothstep(.018,.098,z);
    vec3 rgb = mix(vec3(.045,.258,.412),vec3(.53,.935,1.),.13*pulse+.54*edge+.65*scan);
    ALBEDO=board_light(rgb);
    ALPHA=clamp((.51+.33*edge+.17*pulse+.28*scan)*(1.-smoothstep(.4,1.,t)),0.,1.);
}
