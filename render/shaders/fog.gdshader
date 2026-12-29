shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never;
#include "res://render/shaders/paint.gdshaderinc"
uniform sampler2D volume : filter_linear, repeat_disable;
uniform float highBand = 0.0;
uniform float desert;
uniform bool marine;

void fragment(){
    vec4 d=texture(volume,SCREEN_UV);
    vec2 stratum=mix(d.xy,d.zw,highBand);
    if(stratum.y<0.004)discard;
    float l=clamp(stratum.x/max(stratum.y,0.004),0.0,1.0);
    vec3 ink=vec3(0.016,0.036,0.069);
    vec3 silver=mix(vec3(0.219,0.381,0.497),vec3(0.304,0.483,0.586),highBand);
    if(desert>0.5){
      ink=vec3(0.069,0.058,0.088);
      silver=mix(vec3(0.596,0.314,0.186),vec3(0.812,0.546,0.298),highBand);
    }
    if (marine) {
      ink = mix(vec3(.122,.234,.319),vec3(.23,.357,.438),highBand);
      silver = mix(vec3(.576,.728,.818),vec3(.835,.927,.985),highBand);
    }
    vec3 fog=mix(ink,silver,l*l*0.78+l*0.22);
    ALBEDO=board_light(fog); ALPHA=stratum.y*mix(0.805,0.841,highBand);
  }
