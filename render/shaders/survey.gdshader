shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Each cell records visibility, occluder, acid and construction state.
// Recompute the original 10 samples/tile falloffs on map edits only.
uniform sampler2D cells : filter_nearest,repeat_disable;
float dab(float d2,float r){
    float k=max(0.0,1.0-d2/(r*r));
    return k*k;
}
void fragment(){
    ivec2 size=textureSize(cells,0);
    vec2 p=UV*vec2(size);
    vec2 q=p-vec2(size)*0.5;
    float ao=1.0-0.99*dab(dot(q,q),2.74);
    float pad=1.7*dab(dot(q,q),3.64);
    float acid=0.0;
    float reveal=0.0;
    ivec2 center=ivec2(floor(p));
    for(int y=-2;y<=2;y++){
        for(int x=-2;x<=2;x++){
            ivec2 b=center+ivec2(x,y);
            if(any(lessThan(b, ivec2(0))) || any(greaterThanEqual(b,size)))continue;
            vec4 cell=texelFetch(cells,b,0);
            vec2 delta=p-vec2(b)-0.5;
            float d2=dot(delta,delta);
            reveal+=0.264*dab(d2,1.93)*cell.r;
            ao*=1.0-0.78*dab(d2,1.32)*cell.g;
            acid+=1.4*dab(d2,0.972)*cell.b;
            if(cell.a>0.85){
                ao*=1.0-0.857*dab(d2,1.04);
                pad=max(pad,1.04*dab(d2,1.46));
            }else if(cell.a>0.1){
                pad=max(pad,0.8*dab(d2,1.49));
            }
        }
    }
    COLOR=clamp(floor(vec4(reveal,max(40.0/255.0,ao),acid,pad)*255.0)/255.0,vec4(0.0),vec4(1.0));
}
