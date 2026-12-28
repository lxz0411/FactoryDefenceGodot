shader_type canvas_item;

void fragment(){
    float r=distance(UV,vec2(0.6,0.45));
    vec2 px=UV/SCREEN_PIXEL_SIZE;
    float dot_grid=1.0-smoothstep(0.6,1.5,length(mod(px+11.5,23.0)-11.5));
    float rings=smoothstep(1.4,0.0,abs(mod(length((UV-vec2(0.67,-0.4))*1030.0),57.0)-43.0));
    vec4 skin=mix(vec4(0.071,0.204,0.302,0.85),vec4(0.027,0.082,0.13,0.96),smoothstep(0.0,0.49,r));
    skin=mix(skin,vec4(0.016,0.055,0.098,0.98),smoothstep(0.49,0.74,r));
    skin.rgb+=vec3(0.60,0.87,1.0)*(dot_grid*0.093+rings*0.041)*abs(UV.x+UV.y-1.0);
    COLOR=skin;
}
