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
uniform sampler2D geology : filter_linear_mipmap, repeat_enable;



void fragment(){
    vec3 eye_position=INV_VIEW_MATRIX[3].xyz;
  vec3 N=normalize(vNormal),V=normalize(eye_position-vPos);
  vec3 L=normalize(vec3(-0.86,0.55,-0.77));
  vec3 B=normalize(vec3(0.32,1.0,0.48));
  vec4 fine=texture(geology,(vPos.xz+vPos.y*vec2(0.17,0.76))*0.62);
  N=normalize(N+(fine.gbr-0.5)*0.149);
  float key=max(0.0,dot(N,L)),fill=max(0.0,dot(N,B));
  float glint=pow(max(dot(normalize(V+L),N),0.0),46.0);
  float sheen=pow(max(dot(normalize(V+B),N),0.0),25.0);
  float edge=pow(max(1.0-dot(V,N),0.0),3.0);
  vec3 fromCore=vec3(0.0,1.7,0.0)-vPos;
  float occlusion=smoothstep(-0.04,0.43,vPos.y)*0.48+0.52;
  float blue=max(0.0,0.28+dot(normalize(fromCore),N))/(0.28+dot(fromCore,fromCore));
  vec3 steel=vColor*(vec3(0.115,0.186,0.244)+key*vec3(1.35,0.84,0.56)+fill*vec3(0.425,0.664,0.897));
  steel+=vec3(1.0,0.641,0.393)*(glint*0.93+edge*key*0.58);
  steel+=vec3(0.386,0.691,0.962)*(edge*0.368+sheen*0.38);
  steel+=vec3(0.14,0.65,1.0)*(blue*0.61);
  vec3 refl=reflect(-V,N);
  steel+=mix(vec3(1.0,0.63,0.319),vec3(0.354,0.697,0.865),smoothstep(-0.7,0.45,refl.x))*
    (0.083+edge*0.23)*exp(-abs(refl.y+refl.x*0.18-0.037)*11.0);
  steel*=occlusion*(0.83+fine.r*0.21);
  steel/=1.0+max(steel-0.77,0.0)*0.81;
  vec3 c=mix(steel,vColor*(0.90+0.33*vGlow)+0.018*vGlow,smoothstep(0.0,0.78,vGlow));
  float range=length(vPos.xz);
  float fog=smoothstep(2.2,14.0,range);
  vec3 haze=mix(vec3(0.113,0.225,0.346),vec3(0.88,0.561,0.329),(1.0-smoothstep(-6.0,0.8,vPos.x))*0.68);
  // Backlit columns disappear gradually into the same dust as the deck.
  float beams=exp(-abs(vPos.x+0.222*(7.674-vPos.z))*0.62);
  vec3 sunlit=vec3(0.903,0.562,0.316)*beams*smoothstep(3.8,13.0,-vPos.z);
  ALBEDO=display_light(mix(c,haze,fog*0.796)+sunlit*0.62);
}
