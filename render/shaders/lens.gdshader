shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, depth_draw_never, cull_disabled;
uniform vec4 tint : source_color = vec4(1.0);
instance uniform float intensity = 1.0;
void vertex(){
    vec3 side = INV_VIEW_MATRIX[0].xyz * length(MODEL_MATRIX[0].xyz);
    vec3 up = INV_VIEW_MATRIX[1].xyz * length(MODEL_MATRIX[1].xyz);
    vec3 p = MODEL_MATRIX[3].xyz + VERTEX.x * side + VERTEX.y * up;
    POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p,1.0);
}
void fragment(){
    float d=length(UV-0.5)*2.0;
    float a=1.0 - 0.19*clamp(d/0.045,0.0,1.0);
    a-=0.34*clamp((d-0.045)/0.072,0.0,1.0);
    a-=0.23*clamp((d-0.117)/0.123,0.0,1.0);
    a-=0.156*clamp((d-0.24)/0.32,0.0,1.0);
    a-=0.084*clamp((d-0.56)/0.44,0.0,1.0);
    ALBEDO=tint.rgb;
    ALPHA=max(0.0,a)*tint.a*intensity;
}
