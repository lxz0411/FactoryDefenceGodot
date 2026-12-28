shader_type canvas_item;

uniform bool active = true;
uniform bool hover = false;
uniform bool dock = false;
varying vec4 tint;

void vertex() {
    tint = COLOR;
}

void fragment() {
    // The source is the high-resolution portrait of the authored mesh.
    // A small negative bias preserves the hard edges at tablet and tray sizes.
    vec2 uv = UV;
    if (!dock) {
        uv = (UV - 0.5) / (hover ? 1.03 : (active ? 0.98 : 0.915)) + 0.5;
    }
    vec4 src = texture(TEXTURE,uv,-0.53);
    float luminance = dot(src.rgb,vec3(0.2126,0.7152,0.0722));
    if (dock) {
        bool expensive = tint.r < 0.7;
        COLOR = vec4(mix(src.rgb,vec3(luminance),expensive ? 0.36 : 0.0),src.a * (expensive ? 0.62 : 1.0));
    } else if (!active && !hover) {
        COLOR = vec4(mix(src.rgb,vec3(luminance),0.72) * 0.68,src.a);
    } else {
        vec2 shadow_uv = uv - vec2(0.0,0.045);
        float blur = hover ? 0.069 : 0.043;
        float mip = max(0.0,log2(blur * 2.2 / TEXTURE_PIXEL_SIZE.y));
        float mask = 0.0;
        for (int i=0; i<5; i++) {
            float a = float(i) * 1.256637;
            mask += textureLod(TEXTURE,shadow_uv + blur * vec2(sin(a),cos(a)),mip).a * 0.2;
        }
        vec3 shadow = hover ? vec3(0.26,0.77,0.93) : vec3(0.004,0.027,0.063);
        float opacity = (1.0 - src.a) * mask * (hover ? 0.26 : 0.81);
        opacity *= 1.0 - smoothstep(0.93,1.0,UV.y);
        vec3 rgb = (src.rgb * src.a + shadow * opacity) / max(0.0001,src.a + opacity);
        COLOR = vec4(rgb,src.a + opacity);
    }
    COLOR.a *= tint.a;
}
