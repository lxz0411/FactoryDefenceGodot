shader_type canvas_item;

uniform bool primary = true;
void fragment(){
    vec2 p = UV;
    float t=p.x+p.y*0.027-0.027;
    vec4 ink=primary ? mix(vec4(0.031,0.490,0.643,1.0),vec4(0.082,0.463,0.604,0.77),min(t*1.96,1.0))
                      : mix(vec4(0.071,0.192,0.278,0.933),vec4(0.114,0.294,0.392,0.76),min(t*1.76,1.0));
    ink=mix(ink,primary?vec4(0.012,0.337,0.475,0.333):vec4(0.067,0.18,0.275,0.0),clamp((t-0.51)/0.465,0.0,1.0));
    float mask = smoothstep(-0.001,0.001,t)*(1.0-smoothstep(0.972,0.974,t));
    float edge=min(p.y,1.0-p.y);
    ink=mix(ink,vec4(0.515,0.925,1.0,0.8),0.45*(1.0-t)*(1.0-smoothstep(0.0,0.02,edge)));
    ink=mix(vec4(0.68,0.98,1.0,1.0),ink,smoothstep(0.008,0.010,t));
    COLOR=ink*vec4(1.0,1.0,1.0,mask);
}
