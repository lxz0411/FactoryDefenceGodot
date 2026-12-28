shader_type canvas_item;

uniform bool victory=true;
void fragment(){
    float x=abs(UV.x-0.5);
    vec3 c=mix(vec3(0.063,0.15,0.21),vec3(0.031,0.09,0.137),x*2.0);
    c+=vec3(0.028)*step(3.0,mod(UV.y*275.0,4.0))*smoothstep(0.09,0.44,x);
    vec3 glow= victory?vec3(0.87,0.65,0.32):vec3(0.77,0.255,0.19);
    c=mix(c,glow,(1.0-smoothstep(0.0,0.52,length((UV-vec2(0.5,0.4))*vec2(1.37,0.96))))*0.23);
    COLOR=vec4(c,1.0);
}
