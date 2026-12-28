shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://render/shaders/playable.gdshaderinc"
#include "res://render/shaders/paint.gdshaderinc"
#include "res://render/shaders/lighting.gdshaderinc"

varying vec3 vPos;
uniform sampler2D scenery_shadow : filter_linear_mipmap, repeat_disable;
uniform float gridStrength = 1.0;
uniform float desert;
uniform vec3 eye;

vec2 rot(vec2 v) {
    return mat2(vec2(.797,.604),vec2(-.604,.797))*v;
}

void vertex() {
    vec2 p=VERTEX.xz;
    // Flat, surveyed shelf along the playable edge. The far terrain rises
    // into long sand crests or broken basalt ridges, with no buildable grid.
    float ramp=smoothstep(5.8,15.,-board_edge(p));
    if (ramp>0.0) {
        float a=textureLod(geology,rot(p)*.025,1.0).r;
        float b=textureLod(geology,p*.061,1.0).r;
        float strata=sin(.35*p.x+.49*p.y+4.1*a);
        float relief=mix(4.8*a+1.65*b-1.38,1.6+1.24*strata+.7*b,desert);
        VERTEX.y+=ramp*max(.0,relief)*survey_sight(p);
    }
    vPos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

vec3 perimeter_paint(vec3 soil,vec2 p,vec2 margin,float edge,float aa) {
    // The thin continuous line is the last cell boundary. Meter ticks lie
    // on the unplayable side and remain legible at both camera extremes.
    vec3 light=mix(vec3(.32,.78,.87),vec3(1.,.74,.38),desert);
    float along=margin.x<margin.y?p.y:p.x;
    float mark=abs(fract(along+.5)-.5);
    float meter=1.-smoothstep(.045,.045+aa,mark);
    float lane=smoothstep(-.31,-.23,edge);
    float stripe=1.-smoothstep(.014,.014+aa,abs(edge+.033));
    float bars=meter*smoothstep(-.2-aa,-.18,edge)*(1.-smoothstep(-.105,-.09,edge));
    soil*=1.-lane*.51;
    return soil+light*(stripe*.73+bars*.76+.123*exp(5.*edge));
}

vec3 fogged_earth(vec3 soil, vec3 fog, vec4 hills, vec4 noise, float visibility) {
    float mist=clamp((hills.r-0.52)*0.59+(noise.r-0.5)*0.25,-0.24,0.24);
    float reveal=smoothstep(0.061,0.874,visibility+mist*(1.0-visibility)*1.38);
    float halo=pow(1.0-abs(reveal*2.0-1.0),2.0);
    fog+=vec3(0.095,0.169,0.195)*halo*(hills.r+0.12);
    return mix(fog,soil,reveal);
}

vec3 earth(){
    vec2 p=vPos.xz;
    vec2 margin=board_distance(p);
    float edge=min(margin.x,margin.y);
    float edgeAA=max(.008,length(fwidth(p))*.6);
    bool exterior=edge<0.;
    vec4 f=field(p);
    float visibility=f.r;
    vec3 fog=dust(p)*.72;
    if(desert>0.5)fog=mix(vec3(0.053,0.041,0.077),vec3(0.53,0.298,0.18),fog.b*2.15);
    if(visibility<0.02) return fog;
    vec4 continent=texture(geology,rot(p)*0.022+vec2(0.192,0.307));
    vec4 hills=texture(geology,p*0.086);
    vec4 noise=texture(geology,rot(p)*0.309);
    vec4 grit=texture(geology,p*0.778);
    vec4 fracture=texture(geology,p*0.064+(noise.rg-0.5)*0.006);
    float stone=clamp(hills.r*0.97+0.44*continent.r+noise.r*0.37-0.38,0.0,1.0);
    float rust=smoothstep(0.43,0.88,continent.r+hills.r*0.53-0.184);
    vec3 soil=mix(vec3(0.171,0.216,0.27),vec3(0.33,0.38,0.415),stone);
    soil=mix(soil,vec3(0.399,0.322,0.262),rust*0.66);
    // Dry riverbeds, gravel, fractured slabs and fine sand.
    float rockMix=smoothstep(0.2,0.68,noise.r*0.45+hills.r*0.63);
    vec2 bump=(noise.gb-0.5)*0.84+(grit.gb-0.5)*0.63+(hills.gb-0.5)*0.95;
    float detail=(0.49-hills.r)*0.16+(noise.r-0.5)*0.183+(grit.r-0.5)*0.12;
    float crack=(1.0-fracture.a)*smoothstep(0.12,0.63,noise.r)*(1.0-rockMix*0.67);
    float sand=pow(max(0.01,noise.r),2.0)*0.097;
    soil+=detail+vec3(0.92,0.82,0.63)*sand;
    soil*=1.0-0.38*crack;
    if(desert>0.5){
      // Long leeward crests and cross-wind ripples at three scales.
      float v=p.x*0.47+p.y*0.87;
      float swale=sin(v*1.41+continent.g*4.7+hills.g*0.97);
      float ridge=pow(0.5+0.5*swale,2.5);
      float ripple=sin(v*23.0+hills.r*16.0+noise.r*1.93);
      float fine=1.0-smoothstep(0.04,0.16,length(fwidth(p)));
      soil=mix(vec3(0.544,0.293,0.142),vec3(0.928,0.691,0.394),clamp(0.22+ridge*0.43+stone*0.49,0.0,1.0));
      soil+=vec3(1.0,0.74,0.52)*(detail*0.69+ripple*0.031*fine+sin(v*4.0+noise.b)*0.022);
      soil*=1.0-crack*0.12;
      bump=bump*0.54+vec2(0.11,0.213)*(cos(v*1.41+continent.g*4.7)+ripple*0.39*fine);
    }
    if(exterior) {
      vec3 bank=normalize(cross(dFdy(vPos),dFdx(vPos)));
      if(bank.y<0.) bank=-bank;
      vec3 slope=normalize(mix(vec3(0.,1.,0.),bank,.68)+vec3(-bump.x,0.,-bump.y)*.57);
      float sunlight=max(0.,dot(slope,sun));
      vec3 shade=soil*(vec3(.39,.49,.63)+vec3(.88,.66,.45)*sunlight);
      float basin=smoothstep(.08,.68,continent.r*.72+hills.r*.54);
      shade*=mix(.67,.91,basin);
      shade*=mix(vec3(.85,.94,1.),vec3(.97,.89,.84),desert);
      vec2 shadow_uv=p/80.+.5;
      float contact=texture(scenery_shadow,shadow_uv,2.55).r;
      float cast=texture(scenery_shadow,shadow_uv,.72).r;
      shade*=1.-vec3(.39,.34,.28)*cast-.17*contact;
      return fogged_earth(perimeter_paint(shade,p,margin,edge,edgeAA),fog,hills,noise,visibility);
    }
    // Dusty square foundation plating and concentric service apron.
    vec2 local=abs(fract(p+0.5)-0.5);
    float slab=hash(floor(p+0.5));
    float built=smoothstep(0.26,0.86,f.a+noise.r*0.213);
    vec3 plate=mix(vec3(0.24,0.299,0.359),vec3(0.349,0.388,0.417),slab);
    plate+=detail*0.83;
    float d=max(local.x,local.y);
    float border=smoothstep(0.452,0.485,d);
    plate*=1.0-border*0.46;
    plate*=1.0-0.21*smoothstep(0.746,0.799,local.x+local.y);
    float line=length(p);
    float track=1.0-smoothstep(0.012,0.039,abs(line-1.975));
    float notch=step(0.59,fract(atan(p.y,p.x)*7.64));
    plate=mix(plate,vec3(0.66,0.619,0.434),track*notch*0.7);
    // Recessed fasteners on the chamfered landing plates. Small markings
    // fade out when the camera is high enough to make them sub-pixel.
    float closeUp=1.0-smoothstep(0.012,0.026,length(fwidth(p)));
    float stud=length(local-vec2(0.384));
    float rimBolt=smoothstep(0.020,0.029,stud)*(1.0-smoothstep(0.034,0.044,stud));
    plate+=vec3(0.077,0.084,0.091)*closeUp*rimBolt;
    plate*=1.0-0.61*(1.0-smoothstep(0.012,0.026,stud))*closeUp;
    float stripe=1.0-smoothstep(0.001,0.014,abs(d-0.429));
    plate+=vec3(0.036,0.051,0.064)*stripe*closeUp;
    float radial=1.0-smoothstep(0.005,0.014,abs(line-1.881));
    plate*=1.0-radial*0.51;
    float dock=step(0.36,fract((atan(p.y,p.x)+0.159)*3.82))*(1.0-smoothstep(0.007,0.024,abs(line-1.851)));
    plate+=vec3(0.035,0.071,0.099)*dock;
    if(desert>0.5)plate=mix(plate,vec3(0.651,0.464,0.321)*(0.79+slab*0.25),0.43);
    soil=mix(soil,plate,built*0.895);
    bump*=mix(1.0,0.43,built)*(0.37+0.44*rockMix);
    vec3 N=normalize(vec3(-bump.x,1.0,-bump.y));
    float shadow=shadowAt(vPos,vec3(0.0,1.0,0.0));
    float illumination=clamp(dot(sun,N),0.0,1.0)*shadow;
    vec3 ambient=vec3(0.43,0.556,0.711);
    vec3 c=soil*(ambient+vec3(0.96,0.737,0.516)*illumination);
    float moist=pow(max(dot(normalize(sun+eye),N),0.0),22.0);
    c+=vec3(0.127,0.127,0.138)*moist*illumination*(0.28+rockMix);
    c*=vec3(0.275,0.325,0.39)+vec3(0.725,0.675,0.61)*f.g;
    float l=length(p);
    c+=vec3(0.012,0.115,0.183)*exp(-max(l-1.16,0.0)*1.83);
    // Acid pools share the same occupancy map as movement.
    float water=f.b+(hills.r-0.5)*0.46+(noise.r-0.5)*0.29;
    if(f.b>0.0){
      float ripple=texture(geology,p*0.09+vec2(tm*0.009,tm*0.006)).r;
      float shore=smoothstep(0.19,0.36,water)*(1.0-smoothstep(0.37,0.56,water));
      vec3 pool=mix(vec3(0.187,0.504,0.47),vec3(0.046,0.194,0.232),smoothstep(0.31,1.0,water))*mix(0.73,1.36,ripple);
      vec4 caustic=texture(geology,p*0.131+(noise.gb-0.5)*0.018+vec2(-0.002,0.003)*tm);
      float film=(1.0-caustic.a)*(0.34+0.39*noise.r)*smoothstep(0.33,0.79,water);
      pool+=vec3(0.058,0.148,0.106)*(film+smoothstep(0.53,0.71,hills.r*noise.r+0.217));
      pool+=vec3(0.092,0.182,0.169)*pow(abs(caustic.g-0.5)*1.86,4.0);
      if(desert>0.5){
        pool=mix(vec3(0.27,0.83,0.718),vec3(0.044,0.287,0.362),smoothstep(0.36,0.94,water))*(0.66+ripple*0.72);
        pool+=vec3(0.12,0.45,0.42)*film+vec3(0.09,0.16,0.15)*pow(abs(caustic.g-0.5)*1.91,4.0);
        c=mix(c,vec3(0.251,0.45,0.19),shore*0.74);
      }
      c=mix(c,pool,smoothstep(0.27,0.385,water));
      c+=shore*mix(vec3(0.156,0.371,0.226),vec3(0.163,0.236,0.067),desert);
    }
    // Analytically antialiased tile edges and etched surveying crosshairs.
    vec2 a=abs(fract(p)-0.5);
    vec2 fw=max(fwidth(p),vec2(0.0001));
    vec2 onLine=1.0-smoothstep(vec2(0.0),fw*1.13,a);
    float grid=max(onLine.x,onLine.y);
    float joint=(1.0-smoothstep(0.034,0.065,max(a.x,a.y)))*grid;
    float mixIn=gridStrength*(grid*0.258+joint*0.58)*(0.66+f.g*0.34);
    c=mix(c,mix(vec3(0.55,0.84,0.946),vec3(0.221,0.333,0.384),desert),mixIn*(1.0+desert*0.6));
    return fogged_earth(c,fog,hills,noise,visibility);
}
void fragment(){
    ALBEDO = board_light(earth());
}
