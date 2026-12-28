shader_type canvas_item;
render_mode unshaded;

// A lit radio display with a faint pixel raster behind the original vector art.
void fragment() {
	vec2 uv = UV;
	vec2 px = uv / max(fwidth(uv), vec2(0.00001));
	vec3 accent = COLOR.rgb;
	vec2 d = (uv - vec2(0.51, 0.57)) * vec2(0.84, 1.0);
	float light = exp(-dot(d,d) * 8.1);
	float grid = step(0.93,fract(px.x / 13.0)) * step(0.93,fract(px.y / 13.0));
	float scan = cos(px.y * 1.7) * 0.008;
	vec3 base = mix(vec3(0.030,0.074,0.112),vec3(0.061,0.118,0.159),1.0 - uv.y);
	vec3 shade = base + accent * (0.056 + 0.23 * light + 0.18 * grid + scan);
	shade = mix(shade, base, smoothstep(0.74,1.0,uv.x) * 0.58);
	if (uv.x > 1.0 - fwidth(uv.x)) shade += accent * 0.22;
	COLOR = vec4(shade, 1.0);
}
