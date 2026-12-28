shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://render/shaders/paint.gdshaderinc"

varying vec3 vPos;
varying vec3 vNormal;
varying vec3 vColor;
varying float vGlow;
void vertex() {
    vPos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
    vNormal = normalize(mat3(MODEL_MATRIX) * CUSTOM0.xyz);
    vColor = COLOR.rgb;
    vGlow = CUSTOM0.w;
}
void fragment(){
    vec3 eye_position=INV_VIEW_MATRIX[3].xyz;
    vec3 n=normalize(vNormal);
    vec3 v=normalize(eye_position-vPos);
    vec3 l=normalize(vec3(0.42,0.93,0.48));
    float side=max(dot(n,normalize(vec3(-0.8,0.26,-0.5))),0.0);
    float sun=max(dot(n,l),0.0);
    float spec=pow(max(dot(n,normalize(v+l)),0.0),33.0);
    float edge=pow(1.0-clamp(dot(v,n),0.0,1.0),3.0);
    vec3 lit=vColor*(vec3(0.44,0.49,0.58)+0.69*sun+vec3(0.68,0.36,0.23)*side);
    lit+=spec*0.28+edge*vec3(0.12,0.18,0.21)+vec3(0.39,0.12,0.05)*side*side*side;
    ALBEDO=display_light(mix(lit,vColor*(1.0+vGlow*0.39),clamp(vGlow*1.6,0.0,1.0)));
  }
