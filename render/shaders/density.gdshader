shader_type canvas_item;
render_mode blend_disabled,unshaded;
#include "res://render/shaders/playable.gdshaderinc"
#include "res://render/shaders/border_vision.gdshaderinc"
uniform sampler2D geology : filter_linear_mipmap, repeat_enable;

uniform sampler2D perimeter : filter_linear, repeat_disable;
uniform sampler3D vapor : filter_linear, repeat_enable;
uniform vec3 eye;
uniform float wind;
uniform int samples = 18;
uniform bool marine;
uniform vec2 center;
uniform vec2 across;
uniform vec2 down;





  float jitter(vec2 p){return fract(52.982*fract(dot(p,vec2(0.06711056,0.00583715))));}
  vec4 integrate(vec2 uv, vec2 xy){
    vec2 foot=center+(uv.x-0.5)*across+(uv.y-0.5)*down;
    vec2 ray=eye.xz/max(eye.y,0.43);
    float openness=survey_sight(foot);
    if(openness>0.99 && survey_sight(foot+ray*1.73)>0.99 && survey_sight(foot+ray*3.52)>0.99){
      return vec4(0.0);
    }
    float dh=(marine?2.15:3.78)/float(samples);
    float shift=0.416+0.168*jitter(xy);
    vec2 flow=(marine?vec2(-.187,.061):vec2(.062,-.031))*wind;
    vec4 bands=vec4(0.0);
    for(int j=0;j<18;j++){
      if(j>=samples)break;
      float y=(float(j)+shift)*dh;
      vec2 p=foot+ray*y;
      float explored=survey_sight(p);
      if(explored>0.962)continue;
      vec2 a=p-flow;
      float rim=texture(perimeter,survey_uv(p)).r;
      vec3 at=vec3(a.x,y+0.055*wind,a.y);
      if(marine){
        // Long banks of spindrift travelling in from the open water. The
        // vertical noise scale keeps the upper tendrils distinct from the deck.
        at=vec3(.57*a.x-.24*a.y,2.1*y+.086*wind,.44*a.x+1.55*a.y);
      }
      vec2 roll=texture(vapor,at*vec3(0.051,0.081,0.052)).rg;
      vec2 curl=texture(vapor,vec3(0.72*at.x-0.70*at.z,y*0.91,0.70*at.x+0.72*at.z)*0.123+roll.x*0.16).rg;
      float tuft=textureLod(geology,(a+flow*0.62)*0.184+vec2(roll.x,curl.x)*0.092,1.2).r;
      float f=0.57*roll.x+0.29*curl.x+0.14*tuft;
      float banks=1.0-smoothstep(0.068,0.931,explored+(0.52-curl.x)*0.363);
      float ceiling=0.13+3.56*smoothstep(0.21,0.83,f)+rim*0.47;
      if(marine) {
        ceiling=.24+1.53*smoothstep(.18,.79,f)+.17*rim;
        banks=1.-smoothstep(.074,.95,explored+(.49-curl.x)*.48);
      }
      float plume=(1.0-smoothstep(ceiling-0.684,ceiling+0.46,y));
      float mass=banks*plume*(0.21+smoothstep(0.214,0.699,f)*1.59);
      // Preserve the placement area on the viewer-facing side at grazing
      // angles, where a tall foreground bank would otherwise cover many tiles.
      mass*=mix(1.0,0.072,smoothstep(0.28,0.973,openness));
      if(marine) mass*=1.74;
      float alpha=1.0-exp(-mass*dh/max(eye.y,0.54));
      float cap=smoothstep(0.24,1.0,y/max(0.4,ceiling));
      float silver=clamp(0.38+1.79*(f-0.69*roll.y-0.31*curl.y)+0.48*(tuft-0.53),0.0,1.0);
      float edge=4.0*banks*(1.0-banks);
      float illumination=clamp(0.018+cap*(0.162+0.31*silver)+0.415*silver+0.12*edge
                       +rim*(0.054+0.284*silver+0.097*cap)*smoothstep(0.22,0.66,f+0.044),0.0,1.0);
      if(marine) illumination=clamp(.16+.61*illumination+.31*cap+.136*(curl.x-.49)+.056*rim,0.,1.);
      vec2 sampleFog=vec2(illumination,1.0)*alpha;
      if(y<(marine?.74:1.25))bands.xy=sampleFog+(1.0-alpha)*bands.xy;
      else bands.zw=sampleFog+(1.0-alpha)*bands.zw;
    }
    return bands;
  }
void fragment(){
    COLOR=integrate(UV,FRAGCOORD.xy);
}
