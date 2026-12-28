// A depth-tested imprint on the playable terrain. The advancing front,
// splitting substrate and four-second incandescent field share one footprint.
// Phase, time and seed travel with the instance, including after a reload.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, blend_mix;
#include "res://render/shaders/paint.gdshaderinc"

uniform sampler3D vapor : filter_linear, repeat_enable;
varying vec2 plane;
varying flat vec4 state;

void vertex() {
    state = INSTANCE_CUSTOM;
    plane = VERTEX.xy * 2.;
}

vec2 site(vec2 cell) {
    vec3 m = fract(cell.xyx * vec3(.1031,.1030,.0973));
    m += dot(m, m.yzx+33.33);
    return .13 + .74 * fract((m.xx+m.yz)*m.zy);
}

// The gap between the nearest two jittered rock centres is zero on a seam.
float fracture(vec2 p) {
    vec2 tile = floor(p);
    vec2 v = fract(p);
    vec2 best = vec2(9.);
    for(int j=-1; j<=1; j++){
        for(int i=-1; i<=1; i++){
            vec2 cell=vec2(float(i),float(j));
            vec2 d=cell+site(tile+cell)-v;
            float h=dot(d,d);
            best=vec2(min(best.x,h),min(best.y,max(best.x,h)));
        }
    }
    return sqrt(best.y)-sqrt(best.x);
}

void fragment(){
    float r=length(plane);
    if (r>1.) discard;
    float age=state.x;
    float seed=state.y;
    float t=state.z;
    bool smoldering=state.w>1.5;
    vec3 pos=vec3(plane*.29,seed*.133);
    vec2 grain=textureLod(vapor,pos*2.3,0.).rg;
    vec2 warp=textureLod(vapor,pos+grain.r*.037,0.).gr-.5;
    float edge=1.-smoothstep(.83,.999,r+warp.y*.067);
    float seam=fracture((plane+warp*.141+(grain-.5)*.036)*4.7+seed);
    float aa=clamp(fwidth(seam)*.56,.006,.079);
    float line=1.-smoothstep(.017,.026+aa,seam);
    float plate=1.-smoothstep(.02,.151+aa,seam);
    float uneven=smoothstep(.29,.76,grain.x+warp.x*.54);
    float alpha;
    vec3 ink;
    if (smoldering) {
        float tremor=.88+.12*sin(7.2*t+grain.y*25.+8.*r);
        float heat=(.25+.75*uneven)*tremor;
        float veins=(line*.95+plate*.44)*heat;
        ink=mix(vec3(.185,.083,.04),vec3(1.03,.271,.038),min(1.,veins*1.82));
        ink+=vec3(.14,.44,.115)*smoothstep(.68,1.28,veins);
        alpha=edge*(.17+.14*uneven+min(.63,veins));
    }else{
        // The second front is narrower and rides a cooler, blue-white crest.
        float front=1.-pow(1.-min(1.,age*1.39),2.);
        float distance_to_wave=front-r+.042*warp.y+.017*(grain.y-.5);
        float crest=1.-smoothstep(.004,.023+fwidth(r),abs(distance_to_wave));
        float tail=1.-smoothstep(.016,.128,abs(distance_to_wave-.041));
        float inner=smoothstep(-.025,.032,distance_to_wave)*edge;
        float energy=crest*(.67+.39*uneven)+tail*.27;
        float echo=1.-smoothstep(.004,.018+fwidth(r),abs(distance_to_wave-.081));
        energy+=.24*echo;
        ink=mix(vec3(.105,.071,.055),COLOR.rgb,clamp(energy+.21*uneven,.0,1.));
        ink+=vec3(.16,.17,.11)*crest;
        alpha=(.21*plate+.57*line)*inner+energy*(1.-smoothstep(.91,1.,r));
    }
    ALPHA=clamp(alpha*COLOR.a,0.,1.);
    ALBEDO=board_light(ink);
}
