shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
#include "res://render/shaders/paint.gdshaderinc"
varying vec3 normal_ws;
varying float heat;

void vertex() {
    normal_ws = normalize(MODEL_NORMAL_MATRIX*NORMAL);
    heat = INSTANCE_CUSTOM.x;
}

void fragment() {
    float lit = max(0.,dot(normalize(normal_ws),vec3(-.60,.79,.09)));
    float edge = pow(1.-abs(dot(normalize(NORMAL),VIEW)),3.);
    vec3 metal=COLOR.rgb*(.44+lit*.78)+vec3(.23,.29,.39)*edge;
    vec3 hot=mix(vec3(1.,.18,.025),vec3(1.34,1.,.42),lit);
    ALBEDO = board_light(mix(metal,hot*.89,clamp(heat,0.,1.)));
}
