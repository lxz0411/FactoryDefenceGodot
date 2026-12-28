shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://render/shaders/paint.gdshaderinc"

varying vec3 vPos;
void vertex(){
    vPos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
uniform sampler2D geology : filter_linear_mipmap, repeat_enable;


void fragment(){
    vec3 eye_position=INV_VIEW_MATRIX[3].xyz;
  vec2 p=vPos.xz;
  float d=length(p);
  vec4 grain=texture(geology,p*0.29);
  vec2 g=abs(fract(p*vec2(1.0,2.0)-0.5)-0.5);
  float seam=smoothstep(0.002,0.009,min(g.x,g.y));
  vec3 steel=vec3(0.087,0.12,0.167)*(0.64+0.62*grain.r)*(0.45+0.55*seam);
  steel*=0.37+0.63*smoothstep(-5.0,-2.0,p.y);
  float damp=0.38+0.81*grain.b;
  steel+=vec3(0.0,0.192,0.27)*damp*exp(-abs(p.x)*1.82);
  steel+=vec3(0.071,0.134,0.187)*smoothstep(1.0,3.0,d)*damp;
  steel+=vec3(0.98,0.415,0.12)*0.3*exp(-abs(p.x+2.2)*1.7)*damp;
  steel*=0.27+0.73*smoothstep(1.68,2.09,d);
  // Scattered light over the far end of the deck softens the horizon.
  float distant=smoothstep(5.0,25.0,d);
  float shaft=exp(-abs(p.x+0.222*(7.674-p.y))*0.247);
  vec3 mist=vec3(0.104,0.185,0.259)+vec3(0.81,0.388,0.152)*shaft*0.48;
  steel=mix(steel,mist,distant);
  steel*=1.0-0.63*exp(-dot(p-vec2(-2.48,-2.87),p-vec2(-2.48,-2.87))*2.6);
  steel*=1.0-0.76*exp(-dot(p-vec2(2.625,-0.31),p-vec2(2.625,-0.31))*2.4);
  ALBEDO=board_light(steel);
}
