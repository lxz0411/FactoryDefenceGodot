shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://render/shaders/paint.gdshaderinc"
#include "res://render/shaders/lighting.gdshaderinc"

#include "res://render/shaders/playable.gdshaderinc"

uniform bool scenery = false;
varying vec3 vPos;
varying vec3 vNormal;
varying vec3 vColor;
varying float vGlow;
void vertex() {
    vPos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
    if (scenery) {
        float exposed = smoothstep(.12, .86, survey_sight(vPos.xz));
        VERTEX.y = mix(-.45, VERTEX.y, exposed);
        vPos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
    }
    vNormal = normalize((scenery ? MODEL_NORMAL_MATRIX : mat3(MODEL_MATRIX)) * CUSTOM0.xyz);
    vColor = COLOR.rgb;
    vGlow = CUSTOM0.w;
}
const float ghost=0.0;
  uniform vec3 ghostTint;
  uniform bool display_preview = false;
  uniform vec3 eye = vec3(0.305,0.805,0.508);
  void fragment(){
    vec3 N=normalize(vNormal);
    vec3 V=normalize(eye);
    vec2 st=vPos.xz+vPos.y*vec2(0.59,0.821);
    float rock=step(vGlow,-0.1);
    float rough=mix(0.26,0.88,rock);
    vec4 wear=texture(geology,st*0.245);
    vec4 grain=texture(geology,st*0.949);
    vec3 bump=(wear.gbr-0.5)+0.4*(grain.gbr-0.5);
    N=normalize(N+bump*mix(0.096,0.62,rock));
    float lambert=max(dot(N,sun),0.0);
    float sky=clamp(N.y*0.52+0.48,0.0,1.0);
    float shadow=shadowAt(vPos,N);
    float lit=shadow*lambert;
    vec3 refl=reflect(-V,N);
    vec3 rimLight=normalize(vec3(0.4,0.38,-0.79));
    float rim=max(0.0,dot(rimLight,N));
    float spec=pow(max(dot(normalize(V+sun),N),0.0),mix(38.0,12.0,rock));
    float spec2=pow(max(dot(normalize(V+rimLight),N),0.0),24.0);
    float fresnel=pow(clamp(1.0-dot(N,V),0.0,1.0),3.0);
    vec3 amb=mix(vec3(0.14,0.181,0.235),vec3(0.524,0.632,0.767),sky);
    vec3 c=vColor;
    float deep=1.0-smoothstep(0.027,0.54,vPos.y);
    float ao=1.0-0.33*deep;
    if(thumb>0.5) { amb+=0.078; ao=mix(0.83,1.0,smoothstep(0.0,0.23,vPos.y)); }
    vec3 illumination=amb*(0.66+0.34*shadow)+vec3(0.915,0.706,0.50)*lit+vec3(0.154,0.21,0.29)*rim;
    float aging=(grain.r*0.38+wear.r*0.62-0.5)*(0.27+0.58*rock);
    c*=1.0+aging;
    c*=1.0-rock*(1.0-wear.a)*0.226;
    vec3 shaded=c*illumination*ao;
    float mirror=clamp(refl.y*0.5+0.5,0.0,1.0);
    shaded+=mix(vec3(0.045,0.032,0.021),vec3(0.089,0.123,0.17),mirror)*(0.53+0.47*fresnel)*(1.0-rough)*ao;
    shaded+=(spec*shadow*vec3(1.0,0.851,0.66)*0.475+spec2*vec3(0.45,0.774,1.0)*0.30)*(1.0-rough*0.71);
    shaded+=(vec3(0.264,0.463,0.573)*rim+vec3(0.136,0.157,0.19)*sky)*fresnel*(1.0-rock*0.56);
    if(rock<0.5){
      // A low horizon reflection on brushed steel, broken up by the grain.
      float brushed=0.48+0.52*grain.r;
      float line=1.0-smoothstep(0.015,0.21,abs(refl.y+0.14*refl.x-0.032));
      vec3 horizon=mix(vec3(1.0,0.65,0.34),vec3(0.32,0.74,1.0),smoothstep(-0.9,0.6,refl.x));
      float polish=clamp(1.5-max(c.r,max(c.g,c.b)),0.0,1.0);
      shaded+=horizon*line*brushed*(0.106+fresnel*0.29)*ao*polish;
      // Blue local bounce from the central ion column falls off with distance.
      vec3 fromCore=vec3(0.0,1.58,0.0)-vPos;
      float distSq=dot(fromCore,fromCore)+0.083;
      float spill=max(0.0,dot(N,fromCore*inversesqrt(distSq))+0.24);
      if(thumb<0.5)shaded+=vec3(0.015,0.125,0.17)*spill/(0.17+distSq);
      shaded*=1.0-min(0.133,max(shaded.r,max(shaded.g,shaded.b))*0.119)*smoothstep(0.58,1.25,length(shaded));
    }
    if(vGlow>0.01){
      vec3 emission=vColor*(0.94+vGlow*0.38)+0.037*vGlow;
      shaded=mix(shaded,emission,clamp(vGlow*1.61,0.0,1.0));
    }
    if(scenery) {
      shaded*=mix(vec3(.60,.66,.73),vec3(.84,.87,.89),smoothstep(.0,1.3,vPos.y));
    }
    if(thumb<0.5) {
      float m=field(vPos.xz).r;
      shaded=mix(vec3(0.065,0.118,0.155),shaded,smoothstep(0.13,0.725,m));
    }
    if(ghost>0.0) {
      float scan=sin(vPos.y*223.0-tm*6.0)*0.075;
      shaded=mix(shaded,ghostTint,0.53+scan)+fresnel*0.27;
    }
    ALBEDO=display_preview ? display_light(shaded) : board_light(shaded);
  }
