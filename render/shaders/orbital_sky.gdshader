shader_type spatial;
render_mode unshaded, fog_disabled,depth_draw_never,cull_disabled;
#include "res://render/shaders/paint.gdshaderinc"

void vertex() {
    POSITION=vec4(VERTEX.xy,0.000001,1.0);
}
uniform vec3 screen = vec3(0.703,0.449,1.6);
uniform sampler2D geology : filter_linear_mipmap, repeat_enable;

uniform float t;

float rnd(vec2 p){
  vec3 a=fract(p.xyx*vec3(0.1031,0.1093,0.0973));
  a+=dot(a,a.yzx+33.33);
  return fract((a.x+a.y)*a.z);
}
float noise(vec2 p){return texture(geology,p).r;}
float dust(vec2 p){
  return noise(p*0.42)*0.64+noise(p)*0.27+noise(p*4.57)*0.09;
}
float stars(vec2 p){
  vec2 cell=floor(p);
  float h=rnd(cell);
  vec2 uv=fract(p)-vec2(0.23+0.54*fract(h*284.5),0.2+0.6*fract(h*14.3));
  return smoothstep(0.88,1.0,h)*exp(-dot(uv,uv)*350.0);
}
void fragment(){
  vec2 v = vec2(SCREEN_UV.x,1.0-SCREEN_UV.y);
  vec2 p=(v-vec2(screen.x,screen.y))*vec2(screen.z,1.0);
  vec2 sunPos=vec2(-0.284,0.244);
  float d=length((p-sunPos)*vec2(0.85,1.4));
  float latitude=clamp(p.y*1.58+0.28,0.0,1.0);
  vec3 sky=mix(vec3(0.47,0.65,0.76),vec3(0.012,0.043,0.096),sqrt(latitude));
  vec2 q=p*vec2(0.92,1.85);
  float nebula=smoothstep(0.33,0.74,dust(q+vec2(-0.6,0.48)));
  sky+=vec3(0.014,0.08,0.16)*nebula;
  sky+=vec3(0.85,0.45,0.19)*exp(-4.8*d);
  sky+=(stars(p*25.0)*0.59+stars(p*54.0)*0.3)*smoothstep(0.12,0.48,p.y);
  // A banded, ice-covered planet. Project the crust onto the lit hemisphere.
  vec2 moon=(p-vec2(0.177,0.353))/0.24;
  float r=length(moon);
  vec3 N=vec3(moon,sqrt(max(0.0,1.0-r*r)));
  vec3 key_direction=normalize(vec3(-0.88,-0.51,-0.18));
  float phase=dot(N,key_direction);
  vec2 arc=mat2(vec2(0.94,-0.342),vec2(0.342,0.94))*moon;
  float ring=length(arc*vec2(1.0,10.0));
  float stripe=1.0-smoothstep(0.0,0.48,abs(ring-1.84));
  float ribbon=max(0.009,fwidth(ring));
  float rim=max(0.0,phase+0.28);
  sky+=vec3(0.14,0.39,0.66)*exp(-abs(r-1.0)*12.0)*(0.25+rim);
  if(r<1.0){
    vec2 uv=vec2(atan(N.x,N.z)*0.36,asin(N.y)*0.26);
    uv.y+=uv.x*0.28;
    float rock=dust(uv*1.22);
    float mist=dust(uv*vec2(1.86,7.0)+vec2(0.64,rock*0.19));
    vec3 color=mix(vec3(0.046,0.127,0.228),vec3(0.72,0.81,0.86),smoothstep(0.34,0.75,rock+mist*0.3));
    color*=vec3(0.68,0.84,1.0)*(0.14+0.8*smoothstep(0.0,0.86,phase));
    color+=vec3(0.092,0.286,0.53)*pow(r,4.0)*(0.14+rim);
    color+=vec3(0.68,0.83,0.96)*pow(r,64.0)*(0.065+0.8*rim);
    sky=mix(sky*0.14+color,sky,smoothstep(0.994,1.0,r));
  }
  float ringMask=step(1.0,r)+step(arc.y,0.0)*(1.0-step(1.0,r))*0.58;
  sky+=vec3(0.89,0.85,0.72)*ringMask*(
    stripe*(0.084+0.091*rnd(vec2(10.0,floor(ring*138.0))))+
    exp(-abs(ring-1.57)/ribbon)*0.65+exp(-abs(ring-1.78)/ribbon)*0.23+
    exp(-abs(ring-2.235)/ribbon)*0.34);
  // Strata of wind-driven ash and backlit cirrus.
  vec2 wind=p*vec2(0.43,1.68)+vec2(0.08+t*0.0017,0.54);
  float vapor=dust(wind+vec2(0.0,0.31*dust(wind*0.93)));
  float haze=smoothstep(0.26,0.77,vapor)*exp(-abs(p.y-0.131)*5.0);
  sky=mix(sky,vec3(0.78,0.84,0.87)+vec3(0.37,0.113,-0.11)*exp(-d*4.0),haze*0.74);
  sky+=vec3(1.0,0.657,0.289)*(0.037/(d+0.067)+exp(-d*29.0)*0.24);
  sky+=vec3(1.0,0.62,0.33)*0.24*exp(-abs(p.y-sunPos.y)*118.0-d*5.0);
  // A long valley opens below the sun. The receding silhouettes lose
  // contrast to the dust; asymmetric highlights catch only the sunlit slopes.
  for(int j=0;j<4;j++){
    float k=float(j);
    float u=p.x+0.017*k;
    float flank=smoothstep(0.012,0.54,abs(u-sunPos.x));
    float a=noise(vec2(u*0.108+0.32*k,0.372));
    float b=noise(vec2(u*0.365,0.23+0.193*k));
    float c=noise(vec2(u*1.27,0.51-0.102*k));
    float ridge=(a-0.5)*0.209+(b-0.5)*0.076+(c-0.5)*0.022;
    float edge=0.215+0.088*flank+ridge*(0.42+0.65*flank)-0.032*k;
    float light=clamp(dFdx(edge)*310.0*sign(u-sunPos.x),0.0,1.0);
    float facet=noise(vec2((u+p.y*0.38)*0.63+0.53*k,p.y*0.53));
    float fall=smoothstep(0.0,0.065,edge-p.y);
    float width=max(fwidth(edge-p.y),0.00135);
    vec3 tint=mix(vec3(0.358,0.494,0.61),vec3(0.062,0.112,0.18),0.265*k);
    tint+=vec3(1.0,0.599,0.354)*exp(-d*5.7)*(1.03-0.243*k);
    tint+=vec3(0.141,0.157,0.193)*(1.0-fall)*light*exp(-110.0*abs(p.y-edge));
    tint+=vec3(0.06,0.095,0.127)*fall;
    tint+=vec3(0.112,0.128,0.152)*(facet-0.46)*(1.0-fall);
    sky=mix(sky,tint,1.0-smoothstep(-width,width,p.y-edge));
  }
  vec3 scattering=vec3(1.0,0.603,0.299)*exp(-d*10.0);
  sky+=scattering*(0.35+0.15*exp(-94.0*abs(p.y-sunPos.y)));
  float solar=length(p-sunPos);
  sky+=vec3(0.991,0.567,0.282)*exp(-91.0*abs(p.y-0.191)-abs(p.x+0.33)*6.0)*0.13;
  sky=sky/(1.0+max(sky-0.71,0.0)*0.91);
  sky+=vec3(0.215,0.099,0.029)*exp(-14.0*solar);
  sky=mix(sky,vec3(1.24,1.14,0.982),0.98*(1.0-smoothstep(0.019,0.022,solar))*smoothstep(0.205,0.222,p.y));
  ALBEDO=display_light(sky);
}
