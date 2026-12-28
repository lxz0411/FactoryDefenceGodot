shader_type canvas_item;

uniform vec4 accent : source_color=vec4(0.34,0.87,0.95,1.0);
uniform bool active=false;
uniform bool hover=false;
uniform bool recommended=false;
void fragment(){
    vec2 px=fwidth(UV);
    vec2 u=min(UV,1.0-UV)/px;
    float near=min(u.x,u.y);
    vec3 hue=recommended?vec3(1.0,0.78,0.365):accent.rgb;
    vec3 c=mix(vec3(0.033,0.079,0.121),vec3(0.065,0.137,0.177),UV.y);
    c+=hue*exp(-length((UV-vec2(0.5,0.34))*vec2(3.35,6.0)))*0.091;
    if(hover||active||recommended){
        c+=hue*(active?0.19:hover?0.113:0.046);
        if(near<1.2)c=mix(c,hue,active?0.86:0.52);
    }
    if(u.y<2.0&&UV.y>0.5)c=mix(c,hue,(active||recommended)?0.95:0.13);
    COLOR=vec4(c,0.948);
}
