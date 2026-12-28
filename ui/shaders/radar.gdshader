shader_type canvas_item;

uniform float yaw=0.0;
uniform float phase=0.0;
uniform bool reduced=false;
void fragment(){
    vec2 uv=(UV-0.5)*220.0;
    float r=length(uv);
    float a=atan(uv.x,-uv.y)-yaw;
    vec3 c=mix(vec3(0.077,0.22,0.295),vec3(0.026,0.086,0.132),clamp(r/90.0,0.0,1.0));
    if(r<90.0){
        vec2 coord=vec2(sin(a),cos(a))*r;
        vec2 grid=abs(fract(coord/14.16+0.5)-0.5);
        c+=vec3(0.018,0.053,0.065)*(1.0-smoothstep(0.0,0.047,min(grid.x,grid.y)));
        if(r<73.0)c+=vec3(0.022,0.047,0.057)*(1.0-smoothstep(0.0,0.84,abs(fract(r/24.0+0.5)-0.5)*24.0));
        float delta=mod(phase-atan(uv.x,-uv.y),6.283185);
        if(!reduced)c+=vec3(0.0,0.215,0.231)*pow(max(0.0,1.0-delta/0.84),2.4);
    }else{
        c=vec3(0.021,0.068,0.118);
        float t=abs(fract(a*11.45916+0.5)-0.5);
        float k=mod(round(a*11.45916)+144.0,9.0);
        float h=k<0.5?6.0:mod(k,3.0)<0.5?3.0:1.6;
        if(r>98.0-h&&r<98.0)c+=vec3(0.32,0.48,0.59)*(1.0-smoothstep(0.009,0.112,t));
        if(r>98.0)c=vec3(0.07,0.16,0.217);
        float q=abs(fract(a/1.5708+0.5)-0.5)*1.5708;
        if(q<0.089&&abs(r-101.0)<1.04)c=vec3(0.43,0.85,0.93);
        if(r>104.0)c=q>0.035&&q<0.38?vec3(0.32,0.548,0.615):vec3(0.17,0.286,0.339);
    }
    c+=vec3(0.19,0.38,0.45)*(1.0-smoothstep(0.0,1.1,abs(r-90.0)));
    COLOR=vec4(c,(1.0-smoothstep(105.0,106.4,r))*0.955);
}
