shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, blend_add;
#include "res://render/shaders/paint.gdshaderinc"

varying vec2 plane;
varying float clearance;
varying flat vec4 state;
const float TURN = 6.2831853;

void vertex() {
    clearance = (MODEL_MATRIX*vec4(VERTEX,1.)).y;
    plane = VERTEX.xy * 2.;
    state = INSTANCE_CUSTOM;
}

float rnd(float a) {
    float v = fract(a * .1031);
    v *= v + 33.33;
    return fract(v * (v + v));
}

// Linear facets along a conductor, smooth motion from one ion path to the next.
float wire(float x, float tick, float seed) {
    float bin = floor(x) + floor(tick) * 31. + seed * 139.;
    float a = mix(rnd(bin), rnd(bin + 1.), fract(x));
    float b = mix(rnd(bin + 31.), rnd(bin + 32.), fract(x));
    return mix(a, b, smoothstep(.0, 1., fract(tick))) * 2. - 1.;
}

float path(float u, float t, float salt) {
    return wire(u * 6., t, salt) * .43 + wire(u * 13., t * 1.45, salt + 5.) * .24
         + wire(u * 31., t * 1.9, salt + 31.) * .11 + wire(u * 67., t, salt + 6.) * .046;
}

float line_core(float d, float width, float aa) {
    return (1. - smoothstep(max(0., width - aa), width + aa, abs(d))) * min(1., 1.48 * width / aa);
}

float fall(float d, float softness) {
    return exp2(-abs(d) / max(softness, .0001));
}

vec3 discharge(vec2 xy, vec3 tint, vec3 v) {
    float u = xy.y * .5 + .5;
    float phase = v.x * 9. + v.y;
    float envelope = 1. - pow(abs(xy.y), 5.);
    float front = fract(v.x * 1.2 + v.y);
    float pulse = fall(u - front, .068) + .65 * fall(u + front - 1., .043);
    float ion = path(u, phase, v.y);
    float spine = ion * envelope;
    float eps = max(.006, fwidth(xy.x)*.67);
    float thickness = (.031 + .018*pulse) * v.z;
    float d = xy.x - spine;
    float core = line_core(d, thickness, eps);
    float bloom = fall(d, .087) * .92 + fall(d, .26) * .25;
    float forked = wire(u*10., phase*.71, v.y-8.)*.23 + path(u,phase*.89,v.y+8.)*.62;
    float sub = xy.x - (ion*.34 + forked) * envelope;
    float woven = line_core(sub, .013*v.z, eps) + fall(sub,.046)*.39;
    float root = .34 + .23 * sin(phase*.41);
    float s = clamp((u-root)/.23, 0., 1.);
    float tip = spine + (forked + .78)*s;
    float spur = line_core(xy.x-tip,.017,eps)*smoothstep(.0,.11,s)*(1.-s);
    vec3 wire_color = mix(tint,vec3(.82,1.,1.),.79);
    vec3 c = tint * (bloom + woven * .78 + spur + pulse*.51*fall(d,.21));
    c += wire_color * (core*(1.15+pulse*.5) + .28*woven);
    float tapered = smoothstep(.0,.039,u) * (1. - smoothstep(.925,1.,u));
    return c * (1. - smoothstep(.78, 1., abs(xy.x))) * tapered;
}

// Ground discharges follow separate irregular paths in each sector.
// The current runs outward, leaving breathing space between the filaments.
vec3 step_voltage(vec2 q, vec3 tint, vec3 v) {
    float r = length(q);
    float a = atan(q.y, q.x+.00001)/TURN+.5;
    float x = a*14.;
    float lane = floor(x);
    float t = v.x;
    float seed = v.y + lane;
    float turn = rnd(seed*18.13);
    float beat = fract(t*.58 + .17*v.y);
    float phase = t*4.6 + seed;
    float p = fract(t*.74 + turn);
    float along = abs(p-r*.53-.17);
    float wave = fall(along, .096);
    float span = smoothstep(.10,.29,r)*(1.-smoothstep(.79,.976,r));
    float aa = clamp(fwidth(r)*.68, .0018,.022);
    float sweep = fall(beat-r, .065) * sin(beat*3.141592);
    float branch = path(r,phase,seed)*.43;
    float d = fract(x)-.5-branch;
    float dd = d - (.32+wire(16.*r,phase+1.,seed)*.133)*smoothstep(.38,.73,r);
    float minor = line_core(dd*r,.0029,aa*1.95)*smoothstep(.37,.64,r);
    float fork = (line_core(d*r,.0047,aa*1.95) + minor*.78 + fall(d,.056)*.28)*span;
    float arc = .939 + .027*wire(a*137.,t*5.6,v.y) + .012*wire(a*284.,t*6.7,v.y+4.);
    float flicker = smoothstep(.46,.99,.55+.38*sin(5.*TURN*a-t*2.12)+.19*cos(11.*TURN*a+phase*.67));
    float ridge = (line_core(r-arc,.0037,aa)+.31*fall(r-arc,.016))*flicker;
    float lip = line_core(r-.952,.0029,aa)*(.11+.26*flicker);
    float glow = fall(r-.93,.045) * (.038+.064*flicker);
    float ripple = fall(r-beat,.009)*sweep*.65;
    float conduction = fork*(.082+.74*wave + .26*sweep) + ridge*.77 + ripple*.62;
    vec3 c = tint*(glow + lip + sweep*.097 + conduction)
            + vec3(.36,.66,.57)*(ridge*.55+conduction*.24);
    return c * (1. - smoothstep(.98,1.,r)) * v.z;
}

vec3 rail(vec2 q, vec3 tint, vec3 v) {
    float t=v.x;
    float u=q.y*.5+.5;
    float d=abs(q.x);
    float aa=max(.006,fwidth(q.x)*.72);
    float teeth = .55+.45*sin(u*97. - t*24. + v.y);
    float waist=.056 + .027*sin(t*8.) + teeth*.008;
    float r=.30+v.z*.13 + (.09+.15*v.z)*u;
    float c = line_core(d,waist,aa);
    float rail_edge=line_core(d-r,.016,aa)*(.28+.4*teeth);
    float spiral = sin(27.*u-13.*t+v.y)*r;
    float helix=line_core(q.x-spiral,.017,aa)*.42;
    float pulse=fall(u-t*1.57,.08);
    float radial = fall(d,.51)*.18+fall(d,.134)*.96;
    vec3 color=tint*(radial+helix+rail_edge + pulse*fall(d,.32)) + vec3(.84,.88,1.)*(c+rail_edge*.25);
    return color*(1.-smoothstep(.68,1.,d))*(1.-smoothstep(.923,1.,u));
}

vec3 shock(vec2 q, vec3 tint, vec3 v) {
    float f=v.x;
    float r=length(q);
    float angle=atan(q.y,q.x+.00001)/TURN+.5;
    float aa=clamp(fwidth(r)*.7,.001,.09);
    float edge=.936*(1.-pow(1.-f,3.1));
    float cracks=wire(angle*67., f*4.,v.y)*.022 + wire(angle*249.,f*7.,v.y+8.)*.011;
    float d=r-edge-cracks*v.z;
    float blade=line_core(d,.006+.006*(1.-f),aa);
    float back=fall(d,.039)*(1.-smoothstep(-.01,.04,d));
    float inner=fall(r-edge*.77,.013)*(.49+.35*sin(9.*TURN*angle+f*9.));
    float rays=pow(max(0.,wire(angle*123.,1.,v.y)),3.)*max(0.,1.-abs(d)*3.);
    float power=fall(d,.068)*.23 + back*.42 + blade*.81 + inner*.49 + rays*v.z*.38;
    vec3 c=tint*power + vec3(1.,.92,.79)*blade*.43;
    return c*(1.-smoothstep(.94,1.,r));
}

vec3 star(vec2 p, vec3 tint) {
    float r = length(p);
    float blade = fall(p.y,.013 + abs(p.x)*.014) * fall(p.x,.32);
    float oct = fall(p.x,.023) * fall(p.y,.156);
    float flare = fall(r,.123)+.42*fall(r,.36);
    float core = fall(r,.039)*2.45;
    return (tint*(blade*1.5+oct+flare)+vec3(1.,.94,.76)*(core+blade*.47))*(1.-smoothstep(.68,1.,r));
}

vec3 trace(vec2 q, vec3 tint, vec3 v) {
    float aa=max(.012,fwidth(q.x)*.75);
    float u=q.y*.5+.5;
    float d=abs(q.x);
    float core=line_core(d,v.z*(.031+.094*u),aa);
    float tail=pow(u,.76);
    float ember=fall(u-.92,.095)*fall(d,.32);
    return (tint*(fall(d,.23)+.26*fall(d,.48)+ember)+vec3(1.,.94,.79)*(core+.76*ember))
        *tail*(1.-smoothstep(.73,1.,d))*(1.-smoothstep(.94,1.,u));
}

vec3 halo(vec2 q, vec3 tint, vec3 v) {
    float r=length(q);
    float phi=atan(q.y,q.x+.00001);
    float d=abs(r-.904);
    float aa=clamp(fwidth(r)*.73,.002,.093);
    float band=line_core(d,v.x,aa);
    float pieces=mix(1.,smoothstep(-.7,-.33,cos(phi*8.+v.y)),v.z);
    return (tint*(band+.47*fall(d,.045)) + vec3(.51,.72,.76)*band*.47)*pieces*(1.-smoothstep(.95,1.,r));
}

vec3 singularity(vec2 q, vec3 tint, vec3 v) {
    float r=length(q);
    float a=atan(q.y,q.x+.00001);
    float d=abs(sin(a*3. + r*9. - v.x*9.));
    float lip=.83*sqrt(v.x+.03);
    float aa=max(.003, fwidth(r)*.66);
    float viscous=fall(d,.16)*(.41+.57*sin(r*17.+v.y));
    float brightness=fall(r-lip,.092) + line_core(r-lip,.015,aa);
    return (tint*(abs(viscous)*.8+brightness+fall(r,.38)*.55)+vec3(.8,.74,1.)*brightness*.24)
        * (1.-smoothstep(.69,.98,r));
}

vec3 curtain(vec2 q, vec3 tint, vec3 v) {
    float a = atan(q.y,q.x+.00001)/TURN+.5;
    float r = length(q);
    float w = wire(a*84.,v.x*6.,v.y);
    float n = wire(a*161.,v.x*7.,v.y+81.);
    float ring=.94*(1.-pow(1.-v.x,2.8));
    float ray=abs(w+n*.55);
    float strand=fall(ray,.058 + .11*(1.-r))*(.72+.67*max(0.,n));
    float front=fall(r-ring,.139);
    vec3 c = tint*(strand+.18*front+fall(r-ring,.021));
    return c*smoothstep(.0,.16,r)*(1.-smoothstep(.75,1.,r))*(.17+front);
}

void fragment() {
    int mode = int(state.w + .5);
    vec3 tint = COLOR.rgb;
    vec3 c;
    if(mode == 0) c=discharge(plane, tint, state.xyz);
    else if(mode == 1) c=step_voltage(plane, tint, state.xyz);
    else if(mode == 2) c=rail(plane, tint, state.xyz);
    else if(mode == 3) c=shock(plane, tint, state.xyz);
    else if(mode == 4) c=star(plane,tint)*smoothstep(.04,.21,clearance);
    else if(mode == 5) c=trace(plane,tint,state.xyz);
    else if(mode == 6) c=halo(plane,tint,state.xyz);
    else if(mode == 7) c=singularity(plane,tint,state.xyz);
    else c=curtain(plane,tint,state.xyz);
    vec3 base = vec3(.245);
    // Keep the original paths, timing and colour ratios. Broad starbursts
    // contribute less than the thin wires and rounds, especially at peaks.
    float gain = mode == 4 ? .63 : (mode == 5 ? .88 : .82);
    vec3 light = c * COLOR.a * gain;
    float peak = max(light.r,max(light.g,light.b));
    light /= 1. + .4 * max(peak - .40, 0.);
    ALBEDO=board_light(base + light)-board_light(base);
    ALPHA=1.;
}
