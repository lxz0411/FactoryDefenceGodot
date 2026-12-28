shader_type canvas_item;

uniform vec4 top_color : source_color=vec4(0.05,0.11,0.16,0.96);
uniform vec4 bottom_color : source_color=vec4(0.03,0.08,0.13,0.96);
uniform vec4 trim : source_color=vec4(0.21,0.4,0.49,0.66);
uniform vec4 bevel=vec4(0.0);
uniform float edge=0.0;
uniform float sheen=0.0;
uniform vec4 right_accent : source_color = vec4(0.0);
uniform float accent_start = 0.0;
void fragment(){
    vec2 pixel=max(fwidth(UV),vec2(0.00001));
    vec2 p=UV/pixel;
    vec2 d=(1.0-UV)/pixel;
    float seam=min(min(p.x+p.y-bevel.x,d.x+p.y-bevel.y),min(d.x+d.y-bevel.z,p.x+d.y-bevel.w));
    float a=min(min(p.x,p.y),min(d.x,d.y));
    vec4 c=mix(top_color,bottom_color,UV.y);
    c.rgb+=vec3(0.05,0.26,0.42)*pow(1.0-UV.x,2.0)*sheen;
    float u = clamp((UV.x + (UV.y - 0.5) * 0.12 - accent_start) / max(0.01,1.0 - accent_start),0.0,1.0);
    c.rgb = mix(c.rgb,right_accent.rgb, u * right_accent.a);
    if(edge>0.0)c=mix(trim,c,smoothstep(edge-0.6,edge+0.4,min(seam,a)));
    COLOR=c*vec4(1.0,1.0,1.0,smoothstep(-0.6,0.6,seam));
}
