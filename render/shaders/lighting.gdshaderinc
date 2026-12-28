uniform sampler2D geology : filter_linear_mipmap, repeat_enable;
#include "res://render/shaders/border_vision.gdshaderinc"

uniform sampler2D sun_depth : filter_nearest, repeat_disable;
uniform float pixel = 0.00032552083333;
uniform float shadowOn = 0.0;
uniform float thumb = 0.0;
uniform float tm;
const vec3 sun = normalize(vec3(-0.82,1.08,0.10));
const vec3 light_x = normalize(vec3(0.10,0.0,0.82));
const vec3 light_y = cross(sun,light_x);
vec4 field(vec2 xz){
  return texture(survey,survey_uv(xz));
}
float occ(vec2 p, float z) {
  vec4 texel=texture(sun_depth,p);
  return texel.a<0.5?1.0:step(z,texel.x+texel.y/255.0);
}
float shadowAt(vec3 pos, vec3 norm){
  if(shadowOn<0.5 || thumb>0.5) return 1.0;
  vec3 q = pos+norm*0.022;
  vec3 p=vec3(vec2(dot(q,light_x),-dot(q,light_y))/44.0+0.5,(45.9-dot(q,sun))/94.9);
  if(min(p.x,p.y)<0.001 || max(p.x,p.y)>0.999) return 1.0;
  float bias=0.00036 + 0.00018*(1.0-max(dot(sun,norm),0.0));
  float z=p.z-bias;
  vec2 a=vec2(0.79,0.37)*pixel;
  vec2 b=vec2(-a.y,a.x);
  return (occ(p.xy,z)*2.0+occ(p.xy-a,z)+occ(p.xy+a,z)+occ(p.xy-b,z)+occ(p.xy+b,z)
            +occ(p.xy+a+b,z)+occ(p.xy-a+b,z)+occ(p.xy+a-b,z)+occ(p.xy-a-b,z))*0.1;
}
float hash(vec2 p) {
  vec3 q=fract(vec3(p.xyx)*vec3(0.1031,0.103,0.0973));
  q+=dot(q,q.yzx+33.33);
  return fract((q.x+q.y)*q.z);
}
vec3 dust(vec2 p){
  vec2 drift=vec2(1.0,-0.42)*tm;
  vec4 f=texture(geology,p*0.053+drift*0.0027);
  vec4 g=texture(geology,p*0.098-drift*0.0028+(f.r-0.5)*0.2);
  vec4 j=texture(geology,p*0.031+drift*0.0011);
  float w=clamp(f.r*0.6+g.r*0.49+j.r*0.51-0.49,0.0,1.0);
  vec3 fog=mix(vec3(0.018,0.042,0.077),vec3(0.132,0.243,0.319),w*w*1.45);
  float mist=smoothstep(0.4,0.84,g.r)*j.r;
  fog+=vec3(0.064,0.117,0.159)*mist;
  return fog;
}
