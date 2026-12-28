shader_type canvas_item;

uniform vec2 center;
uniform vec2 extent;
uniform vec4 mark : source_color=vec4(1.0,0.855,0.47,1.0);
uniform bool map_point=false;
uniform float pulse=1.0;
void fragment(){
    vec2 px=max(fwidth(UV),vec2(0.00001));
    vec2 d=(abs(UV-center)-extent)/px;
    float dist=max(d.x,d.y);
    float shade=map_point?0.49:0.57;
    float glow=0.4*exp(-abs(dist)/8.0);
    float corners=step(-16.0,min(d.x,d.y))*(1.0-smoothstep(0.85,2.2,abs(dist)));
    float edge=1.0-smoothstep(0.0,1.0,abs(dist));
    float shine=max(max(corners*pulse,edge*0.45),glow);
    float alpha=max(shade*smoothstep(0.0,1.0,dist),shine);
    COLOR=vec4(mix(vec3(0.004,0.028,0.059),mark.rgb,shine/max(0.001,alpha)),alpha);
}
