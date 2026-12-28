shader_type spatial;
render_mode unshaded, fog_disabled,cull_disabled;
#include "res://render/shaders/paint.gdshaderinc"

varying vec3 vPos;
void vertex(){
    vPos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

void fragment(){
    vec3 sun = normalize(vec3(-0.82,1.08,0.10));
    float z = clamp((45.9-dot(vPos,sun))/94.9,0.0,1.0);
    vec2 packed = vec2(floor(z*255.0)/255.0,fract(z*255.0));
    ALBEDO = display_light(vec3(packed,1.0));
}
