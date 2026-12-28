shader_type canvas_item;

uniform sampler2D snapshot : hint_screen_texture, filter_linear_mipmap;
void fragment(){
    vec2 d=SCREEN_PIXEL_SIZE*3.7;
    vec3 image=textureLod(snapshot,SCREEN_UV,3.0).rgb*0.32;
    image+=(textureLod(snapshot,SCREEN_UV+d,3.0).rgb+textureLod(snapshot,SCREEN_UV-d,3.0).rgb)*0.17;
    d.x=-d.x;
    image+=(textureLod(snapshot,SCREEN_UV+d,3.0).rgb+textureLod(snapshot,SCREEN_UV-d,3.0).rgb)*0.17;
    float k=UV.x*0.71+UV.y*0.29;
    COLOR=vec4(mix(image,mix(vec3(0.016,0.063,0.102),vec3(0.008,0.035,0.071),k),mix(0.79,0.59,k)),1.0);
}
