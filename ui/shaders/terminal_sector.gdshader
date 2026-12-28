shader_type canvas_item;
render_mode unshaded;
uniform bool motion = true;
uniform bool compact = false;
uniform bool relief = false;

void fragment(){
	vec2 px=1.0/max(fwidth(UV),vec2(.00001));
	vec2 local=UV*px;
	float time=motion?TIME:0.;
	vec2 edge=min(local,px-local);
	float seam=.7071*(min(local.x+local.y,px.x+px.y-local.x-local.y)-min(13.,px.x*.055));
	float d=min(min(edge.x,edge.y),seam);
	vec3 blue=vec3(.25,.95,1.);
	// Cover a wide image without compressing the planet or the skyline.
	float ratio=(px.x*TEXTURE_PIXEL_SIZE.x)/(px.y*TEXTURE_PIXEL_SIZE.y);
	vec2 span=min(vec2(1.),vec2(ratio,1./ratio));
	vec2 sample_at=UV*span+(vec2(1.)-span)*vec2(.66,.36);
	vec4 tex=texture(TEXTURE,sample_at);
	if (relief) {
		// Fit the complete hologram, even in a very short info strip.
		vec2 fit=(UV-.5)*max(vec2(1.),vec2(ratio,1./ratio))+.5;
		tex=texture(TEXTURE,clamp(fit, vec2(0.),vec2(1.)));
		tex.a*=step(max(abs(fit.x-.5),abs(fit.y-.5)),.5);
		float sweep=fract(time*.157)*1.35-.195;
		float band=motion?exp(-abs(UV.y-sweep)*41.):0.;
		float sweep_x=fract(time*.091)*1.45-.26;
		float pulse=motion?exp(-abs(UV.x-sweep_x)*37.):0.;
		float factor=.93+.52*band+.27*pulse+.066*sin(local.y*1.4);
		vec3 c=tex.rgb*vec3(.84,1.,1.1)*factor;
		float line=band*.27*(1.-smoothstep(.17,.50,abs(UV.x-.5)));
		COLOR=vec4(c+blue*line,min(1.,tex.a*1.27+line));
	} else {
		float bottom=smoothstep(.25,.93,UV.y);
		vec3 c=tex.rgb*vec3(.92,.978,1.06);
		float shade=compact?max(1.-smoothstep(.20,.99,UV.x),.91*smoothstep(.62,.86,UV.y)):bottom;
		c=mix(c,vec3(.009,.059,.10),clamp(.12+shade*.94,0.,1.));
		c+=blue*(.016+.006*sin(local.y*2.12));
		c+=blue*.22*exp(-d*.17);
		c=mix(c,blue*.76,1.-smoothstep(.32,1.28,d));
		if(edge.x<min(23.,px.x*.11) && edge.y<min(23.,px.x*.11)) {
			c+=blue*.83*(1.-smoothstep(1.2,2.41,d));
		}
		COLOR=vec4(c,smoothstep(-.65,.64,d));
	}
}
