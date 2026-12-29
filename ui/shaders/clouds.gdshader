shader_type canvas_item;

uniform sampler2D cloud_a : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D cloud_b : source_color, repeat_enable, filter_linear_mipmap;
uniform float t;
uniform bool dunes;
uniform bool polar;
void fragment(){
    vec2 size=1.0/SCREEN_PIXEL_SIZE;
    vec2 point=SCREEN_UV*size;
    float p=smoothstep(0.43,3.28,t);
    float alpha=1.0-smoothstep(1.04,2.61,t);
    vec3 sky=(dunes ? vec3(0.875,0.733,0.557) : vec3(0.329,0.475,0.584))*alpha;
    for(int i=0;i<3;i++){
        float j=float(i);
        float s=max(size.x,size.y)*(0.65+0.18*j+p*(0.54+0.34*j));
        vec2 at=point/s-vec2(0.37*j+p*(i==1 ? -0.6:0.8),0.575*j+p*0.55);
        vec4 bank=i==1?texture(cloud_b,at):texture(cloud_a,at);
        float fade=(1.0-0.1*j)*(1.0-smoothstep(1.59+0.24*j,2.62+0.28*j,t))*bank.a;
        sky=mix(sky,bank.rgb,fade);
        alpha=mix(alpha,1.0,fade);
    }
    sky/=max(0.0001,alpha);
    if (polar) sky=mix(sky,vec3(.49,.738,.858)+sky*.23,.48);
    if (dunes) sky=mix(sky,vec3(0.969,0.71,0.392),0.29);
    vec2 center=size*vec2(0.53-0.03*p,0.58-0.08*p);
    float r=length(size)*(0.095+0.76*smoothstep(0.76,3.24,t));
    float d=clamp((distance(point,center)/r-0.11)/0.89,0.0,1.0);
    float opening=d<0.32 ? 1.0-0.625*d : (1.0-d)*1.17647;
    alpha*=1.0-smoothstep(0.76,1.77,t)*opening;
    COLOR=vec4(sky,alpha);
}
