shader_type canvas_item;

void fragment(){
    vec2 size=1.0/max(fwidth(UV),vec2(0.0001));
    vec2 p=(UV-0.5)*size;
    float d=length(p);
    float from_ring=d-size.y*0.395;
    vec3 col=mix(vec3(0.047,0.071,0.122),vec3(0.153,0.11,0.137),clamp(UV.x*0.6+(1.0-UV.y)*0.4,0.0,1.0));
    col=mix(col,vec3(0.412,0.216,0.173),(1.0-smoothstep(0.0,0.457,length(UV-0.5)))*0.54);
    vec2 lines=abs(mod(p,23.6)-11.8);
    col+=vec3(0.068,0.044,0.03)*(1.0-smoothstep(0.0,1.0,min(lines.x,lines.y)));
    float angle=degrees(atan(p.y,p.x))+180.0;
    float marks=step(4.06,mod(angle,5.0))*0.58*step(abs(from_ring-7.5),2.5);
    marks=max(marks,step(44.1,mod(angle,45.0))*step(abs(from_ring-5.0),7.0));
    marks=max(marks,step(mod(angle+18.0,180.0),26.0)*step(abs(from_ring-16.0),2.2)*0.45);
    marks=max(marks,0.36*(1.0-smoothstep(0.1,1.1,abs(from_ring))));
    marks=max(marks,0.18*(1.0-smoothstep(0.1,1.1,abs(from_ring-16.0))));
    col=mix(col,vec3(1.0,0.709,0.477),marks);
    col=mix(col,vec3(0.062,0.027,0.071),0.7*(1.0-smoothstep(0.0,0.5,length((UV-vec2(0.5,0.75))/vec2(0.62,0.19)))));
    COLOR=vec4(col,1.0);
}
