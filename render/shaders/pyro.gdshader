shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, blend_mix;
#include "res://render/shaders/paint.gdshaderinc"
uniform sampler3D vapor : filter_linear, repeat_enable;
varying vec2 plane;
varying float altitude;
varying flat vec4 state;

void vertex() {
    altitude = (MODEL_MATRIX*vec4(VERTEX,1.)).y;
    plane = VERTEX.xy * 2.;
    state = INSTANCE_CUSTOM;
}

float turbulence(vec3 p) {
    vec2 roll = textureLod(vapor,p,0.).rg;
    vec2 grain = textureLod(vapor,p*2.29+roll.y*.15,0.).rg;
    vec2 cut = textureLod(vapor,p*5.2+grain.x*.08,0.).rg;
    return dot(vec3(roll.x,grain.y,cut.x),vec3(.54,.29,.17));
}

// Black powder, orange fuel and the brief yellow-white core.
vec3 thermal(float heat) {
    vec3 c=mix(vec3(.132,.092,.104),vec3(.51,.115,.035),smoothstep(.02,.34,heat));
    c=mix(c,vec3(1.,.29,.033),smoothstep(.28,.55,heat));
    c=mix(c,vec3(1.24,.81,.18),smoothstep(.47,.77,heat));
    return mix(c,vec3(1.5,1.3,.83),smoothstep(.69,1.04,heat));
}

vec4 billow(vec2 q, vec3 tint, vec3 v, bool smoke) {
    float age=v.x;
    float power=v.z;
    vec3 salt=fract(v.y*vec3(.131,.73,.37));
    float r2=dot(q,q);
    float z=sqrt(max(0.,1.-r2));
    vec3 p=vec3(q, z*.72);
    vec3 flow=salt+vec3(age*.027,-age*.146,age*.141);
    vec3 surface=p*(.092+.051*age)+flow;
    vec2 swirl=textureLod(vapor,surface,0.).gr-.5;
    float mass=turbulence(surface+vec3(swirl*.067, .0));
    float inner=turbulence(surface*1.56 + vec3(.13,-age*.12,.27));
    float d=sqrt(r2) - .87*(mass-.5) - .31*(inner-.5);
    float density=(1.-smoothstep(.44,.88,d))*(1.-smoothstep(.82,1.,r2));
    float depth=clamp(.46+.55*z+mass-.56,0.,1.);
    float lighting=dot(normalize(p+vec3(0.,0.,.01)),vec3(-.53,.77,.35))*.5+.5;
    float silver=pow(1.-z,2.)*.22;
    vec3 ash=tint*(.57+.57*lighting+silver+.65*(mass-.52));
    float heat=power*(.22+.73*depth+1.32*(inner-.5)+.77*(mass-.47)-.23*d-.21*q.y);
    if(smoke) {
        ash+=vec3(1.,.33,.065)*max(.0,heat)*smoothstep(-.4,.83,-q.y)*.9;
        return vec4(ash,density*(.56+.4*depth));
    }
    float ignition=smoothstep(.0,.12,age);
    heat += .21*(1.-ignition);
    vec3 c=mix(ash,thermal(heat),smoothstep(.04,.28,heat));
    c+=vec3(.46,.136,.018)*power*smoothstep(.51,.69,d)*(1.-smoothstep(.72,.87,d));
    return vec4(c,density);
}

vec4 fire(vec2 q,vec3 v) {
    float h=q.y*.5+.5;
    float t=v.x;
    float seed=v.y;
    vec3 salt=fract(seed*vec3(.714,.376,.115));
    vec2 drift=textureLod(vapor,salt+vec3(q.x*.055,h*.2-t*.9,t*.18),0.).rg;
    float x=q.x + (.45*sin(h*6.-t*10.+seed) + (drift.x-.5)*1.54)*h;
    float width=.32+.49*(1.-smoothstep(.22,.86,h));
    float pockets=turbulence(salt+vec3(x*.124,h*.23-t*.50,t*.13));
    float curl=1.-abs(x)/width - h*.82 + (pockets-.42)*1.48 + (drift.y-.52)*.91;
    float mask=smoothstep(-.27,.22,curl)*smoothstep(.0,.09,h)*(1.-smoothstep(.7,1.,h))*(1.-smoothstep(.8,1.,abs(q.x)));
    float heat=.31+.46*curl+.19*drift.x-.32*h;
    return vec4(thermal(heat),mask);
}

vec4 carbon(vec2 q, vec3 tint, vec3 v) {
    float d=length(q);
    float a=atan(q.y,q.x+.00001);
    float n=turbulence(vec3(q*.26,v.y));
    float l=turbulence(vec3(q*.55,.5+v.y));
    float rim=d+(n-.46)*.87 + sin(a*17.)*.038;
    float soot=(1.-smoothstep(.49,.93,rim))*(1.-smoothstep(.8,1.,d));
    float flecks=smoothstep(.54,.81,l)*smoothstep(.42,.69,n);
    float fissure=1.-smoothstep(.006,.043,abs(l-.596));
    float heat=(flecks*2.3+fissure*.43)*v.z;
    return vec4(tint*(n+.46)+vec3(1.,.31,.03)*heat,soot*(.48+.47*l));
}

void fragment() {
    int mode=int(state.w+.5);
    if(mode!=2 && dot(plane,plane)>1.)discard;
    vec4 body;
    if(mode==2)body=fire(plane,state.xyz);
    else if(mode==3)body=carbon(plane,COLOR.rgb,state.xyz);
    else body=billow(plane,COLOR.rgb,state.xyz,mode==1);
    float contact = mode == 3 ? 1. : smoothstep(.04,.28,altitude);
    // Let enemy silhouettes show through layered ash and fire. Compress
    // hot highlights equally in RGB to keep the flame colour intact.
    float density = mode == 1 ? .76 : (mode == 3 ? .92 : .83);
    ALPHA=clamp(body.a*COLOR.a*contact*density,0.,1.);
    float peak = max(body.r,max(body.g,body.b));
    ALBEDO=board_light(body.rgb / (1. + .19 * max(peak - .48, 0.)));
}
