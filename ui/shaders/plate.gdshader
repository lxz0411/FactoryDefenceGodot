shader_type canvas_item;

uniform vec4 start_color : source_color = vec4(0.05,0.14,0.2,1.0);
uniform vec4 end_color : source_color = vec4(0.024,0.082,0.145,1.0);
uniform float cut = 21.0;
uniform bool grid = true;
void fragment(){
    vec2 size=1.0/fwidth(UV);
    vec2 p=UV*size;
    vec4 c=mix(start_color,end_color,clamp(UV.x+UV.y*0.3,0.0,1.0));
    float m=min(p.x+p.y,size.x+size.y-p.x-p.y)-cut;
    vec2 edge=min(p,size-p);
    float d=min(min(edge.x,edge.y),m*0.7071);
    if(grid){
        c.rgb=mix(c.rgb,vec3(0.063,0.208,0.294),max(0.0,0.43-0.61*distance(UV,vec2(0.67,0.42))));
        float glint=1.0-smoothstep(0.3,1.15,length(mod(p+6.5,13.0)-6.5));
        c.rgb+=vec3(0.471,0.86,1.0)*glint*0.14*abs(UV.x+UV.y-1.0);
        c.rgb=mix(c.rgb,vec3(0.36,0.78,0.91),m<1.2?0.96:0.35*(1.0-smoothstep(0.5,1.5,d)));
    }else{
        c.rgb*=1.0-0.14*(1.0-step(edge.y,0.5))*step(size.y-4.0,p.y);
    }
    COLOR=vec4(c.rgb,c.a*smoothstep(-0.5,0.5,d));
}
