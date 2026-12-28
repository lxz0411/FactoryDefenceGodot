shader_type canvas_item;

uniform float ratio=1.0;
uniform vec4 fill_color : source_color=vec4(0.37,0.945,0.94,1.0);
void fragment(){
    float bar=step(0.08,fract(UV.x*10.0));
    vec3 c=mix(vec3(0.07,0.17,0.21),mix(vec3(0.06,0.73,0.94),fill_color.rgb,UV.x),step(UV.x,ratio));
    if(ratio<0.4)c=mix(vec3(0.12,0.19,0.21),vec3(1.0,0.37,0.29),step(UV.x,ratio));
    COLOR=vec4(c,0.45+bar*0.55);
}
