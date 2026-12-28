shader_type canvas_item;

uniform vec4 accent : source_color = vec4(0.4,0.93,1.0,1.0);
uniform bool locked = false;
uniform bool active = false;
uniform bool hover = false;
uniform bool briefing = false;
void fragment() {
    vec2 size=1.0 / fwidth(UV);
    vec2 p=UV*size;
    vec2 image_size=1.0/TEXTURE_PIXEL_SIZE;
    float factor=max(size.x/image_size.x,size.y/image_size.y)*(hover?1.027:1.0);
    vec2 stretch=size/(factor*image_size);
    vec2 st=UV*stretch+(1.0-stretch)*(briefing?vec2(0.68,0.43):vec2(0.69,0.46));
    vec3 col=texture(TEXTURE,st).rgb;
    if (locked) col=mix(vec3(dot(col,vec3(0.213,0.715,0.072))),col,0.73)*0.76;
    if (hover) col*=1.12;
    float x=UV.x;
    float y=UV.y;
    float shade=0.4*(1.0-clamp(y/0.28,0.0,1.0))+0.188*clamp((y-0.28)/0.24,0.0,1.0)+0.628*clamp((y-0.52)/0.34,0.0,1.0)+0.164*clamp((y-0.86)/0.14,0.0,1.0);
    float left=0.788-0.666*clamp(x/0.56,0.0,1.0)-0.122*clamp((x-0.56)/0.44,0.0,1.0);
    if(briefing){
        shade=clamp((y-0.25)/0.75,0.0,1.0);
        left=0.42*clamp(1.0-x/0.8,0.0,1.0);
    }
    col=mix(col,briefing?vec3(0.027,0.086,0.153):vec3(0.016,0.063,0.122),shade);
    col=mix(col,vec3(0.02,0.067,0.118),left);
    vec2 edge=min(p,size-p);
    float cut=min(p.x+p.y,size.x+size.y-p.x-p.y)-18.0;
    float d=min(min(edge.x,edge.y),cut*0.7071);
    float weight = active || hover ? 2.0 : 1.0;
    vec3 frame=active||hover?accent.rgb:vec3(0.105,0.18,0.243);
    float frame_mask=1.0-smoothstep(weight-0.5,weight+0.5,d);
    if(active && p.x<size.x*0.21 && (size.y-p.y)<3.0) frame_mask=1.0;
    if(hover && (size.y-p.y)<3.0) frame_mask=1.0;
    COLOR=briefing ? vec4(col,1.0) : vec4(mix(col,frame,frame_mask),smoothstep(-0.5,0.5,d));
}
