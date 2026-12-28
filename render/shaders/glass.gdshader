shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never;
#include "res://render/shaders/playable.gdshaderinc"
#include "res://render/shaders/paint.gdshaderinc"

varying vec3 vPos;
void vertex(){
    vPos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
uniform sampler2D geology : filter_linear_mipmap, repeat_enable;
#include "res://render/shaders/border_vision.gdshaderinc"
uniform sampler2D upper : filter_linear, repeat_disable;

  void fragment(){
    vec2 p=vPos.xz;
    vec3 c=sample_display(texture(upper,SCREEN_UV).rgb);
    float mask=texture(survey,survey_uv(p)).r * step(0.,board_edge(p));
    vec2 dist=abs(fract(p)-0.5)/max(fwidth(p),vec2(0.0001));
    float crosshair=1.0-smoothstep(1.0,2.1,length(dist));
    float line=1.0-smoothstep(0.0,0.87,min(dist.x,dist.y));
    float luma=dot(c,vec3(0.24,0.61,0.15));
    vec3 glass=mix(c,vec3(luma)*vec3(0.49,1.1,1.43),0.54);
    glass+=vec3(0.19,0.54,0.67)*(crosshair+0.13*line);
    ALBEDO=board_light(mix(c,glass,smoothstep(0.05,0.78,mask))); ALPHA=0.31+0.13*smoothstep(0.18,0.84,luma);
  }
