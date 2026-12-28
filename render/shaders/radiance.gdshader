shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, blend_add;
#include "res://render/shaders/paint.gdshaderinc"
uniform sampler2D geology : filter_linear_mipmap, repeat_enable;
varying float effect;
varying vec2 coords;
void vertex(){
    effect=INSTANCE_CUSTOM.w;
    coords=VERTEX.xy+0.5;
    // The bilinear correction keeps circular bands watertight at low zoom.
    vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz+INSTANCE_CUSTOM.xyz*(VERTEX.x*VERTEX.y*4.0);
    POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.0);
}
void fragment(){
    float a=COLOR.a;
    vec3 c=COLOR.rgb;
    if(effect>=3.0){
        float phase=fract(effect)*6.283185;
        float h=coords.y;
        float wobble=0.20*sin(phase+7.0*h)+0.12*sin(phase*2.0-12.0*h);
        float x=abs(coords.x*2.0-1.0-wobble*h);
        float width=(1.0-h)*(0.32+0.64*smoothstep(0.0,0.27,h));
        float d=x/max(width,0.001);
        a*=(1.0-smoothstep(0.58,1.0,d))*smoothstep(0.0,0.16,h)*(1.0-smoothstep(0.78,1.0,h));
        float heat=(1.0-smoothstep(0.02,0.58,d))*(1.0-smoothstep(0.19,0.7,h));
        c=mix(c,vec3(1.0,0.86,0.28),heat);
    }else if(effect>0.5){
        float d=length(2.0*(coords-0.5));
        if(d>1.0)discard;
        if(effect>1.5){
            vec4 n=texture(geology,coords*0.49);
            a*=pow(1.0-d*d,2.0)*(n.r*1.1+n.g*0.27);
        }else{
            a*=pow(1.0-d,2.72);
        }
    }
    if(a<0.0001)discard;
    vec3 base=vec3(0.245);
    ALBEDO=board_light(base+c*a)-board_light(base);
    ALPHA=1.0;
}
