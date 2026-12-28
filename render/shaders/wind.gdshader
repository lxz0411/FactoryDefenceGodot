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

    uniform float tm;
    void fragment(){
      vec2 p=vPos.xz;
      float sight=texture(survey,survey_uv(p)).r;
      if(sight<0.07 || board_edge(p)<0.) discard;
      float phase=mod(tm+3.0,16.0);
      float gust=smoothstep(0.0,2.3,phase)*(1.0-smoothstep(6.0,10.0,phase));
      vec2 q=mat2(vec2(0.953,-0.302),vec2(0.302,0.953))*p;
      float billows=texture(geology,vec2(q.x-tm*1.87,q.y)*vec2(0.048,0.162)).r;
      q.y+=0.79*billows+0.22*sin(q.x*0.76-tm);
      float wisps=texture(geology,vec2(q.x-tm*3.4,q.y)*vec2(0.041,0.46)).r;
      float tail=texture(geology,vec2(q.x-tm*4.1,q.y)*vec2(0.12,1.41)).r;
      float streak=smoothstep(0.46,0.81,wisps*0.61+billows*0.27+tail*0.31);
      float front=1.0-smoothstep(0.0,9.0,abs(q.x+15.0-phase*3.45));
      float alpha=streak*(0.1+0.46*front)*gust*smoothstep(0.04,0.78,sight);
      ALBEDO=board_light(vec3(1.0,0.764,0.414)); ALPHA=alpha;
    }
