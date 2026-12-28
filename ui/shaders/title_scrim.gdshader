shader_type canvas_item;

void fragment(){
    vec2 p = UV;
    bool tall = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x < 0.95;
    if(tall) {
        float alpha = (1.0-clamp(p.y/0.34,0.0,1.0))*0.68+0.94*clamp((p.y-0.51)/0.16,0.0,1.0)+0.06*clamp((p.y-0.67)/0.30,0.0,1.0);
        COLOR=vec4(0.012,0.062,0.117,alpha);
    } else {
        float layer = 0.96-0.042*clamp(p.x/0.21,0.0,1.0)-0.218*clamp((p.x-0.21)/0.14,0.0,1.0)-0.70*clamp((p.x-0.35)/0.18,0.0,1.0);
        float edges = 0.38*(1.0-clamp(p.y/0.24,0.0,1.0))+0.72*clamp((p.y-0.67)/0.33,0.0,1.0);
        vec3 light=mix(vec3(0.012,0.047,0.094),vec3(0.014,0.075,0.133),min(p.x*2.86,1.0));
        vec3 base=mix(vec3(0.012,0.063,0.137),vec3(0.008,0.031,0.067),p.y);
        float alpha=layer+(1.0-layer)*edges;
        COLOR=vec4((light*layer+base*edges*(1.0-layer))/max(alpha,0.001),alpha);
    }
}
