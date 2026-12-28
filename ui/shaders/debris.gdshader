shader_type canvas_item;

render_mode blend_add;
uniform float phase;
varying vec2 mark;
void vertex(){
    float x=INSTANCE_CUSTOM.x;
    float y=INSTANCE_CUSTOM.y;
    float a=INSTANCE_CUSTOM.z;
    float b=INSTANCE_CUSTOM.w;
    float t=phase*1.43-y-COLOR.r;
    float alpha=(t<-0.06 || t>0.48) ? 0.0:clamp(1.0-t*2.1,0.0,0.9);
    vec2 size=a>0.89?vec2(6,10):vec2(1.0+a*9.0,b>0.83?12.0:1.0+b*4.0);
    VERTEX=vec2(x*1323.0+t*(x-0.5)*218.0,y*810.0-t*(80.0+280.0*b))+VERTEX*size;
    COLOR=vec4((b>0.8?vec3(0.88,0.996,1.0):vec3(0.255,0.91,1.0)),alpha);
    mark=vec2(a,b);
}
void fragment(){
    vec2 d=abs(UV-vec2(0.5));
    if(mark.x>0.89){
        if(mark.y>0.5){
            if(d.x<0.30 && d.y<0.36) discard;
        }else if(d.x>0.12 && UV.y<0.84 && (UV.y>0.26 || UV.x>0.44)) discard;
    }
}
