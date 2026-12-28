shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://render/shaders/playable.gdshaderinc"
#include "res://render/shaders/paint.gdshaderinc"

varying vec3 vPos;
void vertex(){
    vPos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
uniform sampler2D geology : filter_linear_mipmap, repeat_enable;
#include "res://render/shaders/border_vision.gdshaderinc"
uniform sampler2D upper : filter_linear, repeat_disable;

  uniform vec3 eye;
  void fragment(){
    vec2 p=vPos.xz;
    vec4 a=texture(geology,p*0.223);
    vec4 b=texture(geology,p*0.051+a.gb*0.014);
    vec2 gridPlane=p+(-0.8590-vPos.y)*eye.xz/eye.y;
    vec2 f=abs(fract(gridPlane)-0.5)/max(fwidth(gridPlane),vec2(0.0001));
    float grid=1.0-smoothstep(0.02,1.06,min(f.x,f.y));
    float studs=1.0-smoothstep(0.9,2.28,length(f));
    float ore=0.53*a.r+0.37*b.r+0.10*a.a;
    vec3 stone=mix(vec3(0.003,0.011,0.024),vec3(0.054,0.125,0.165),ore);
    stone+=vec3(0.14,0.47,0.54)*(grid*0.44+studs*0.55);
    vec3 above=sample_display(texture(upper,SCREEN_UV).rgb);
    float mask=texture(survey,survey_uv(gridPlane)).r * step(0.,board_edge(gridPlane));
    ALBEDO=board_light(mix(above,mix(stone,above,0.18),smoothstep(0.0,0.72,mask)));
  }
