shader_type canvas_item;
render_mode unshaded;
uniform bool occupied = false;
uniform bool hover = false;
uniform vec3 tint : source_color = vec3(.32,.85,1.);

void fragment() {
	vec2 size=1.0/max(fwidth(UV),vec2(.0001));
	vec2 px=UV*size;
	vec2 inset=min(px,size-px);
	float cut=min(px.x+px.y,size.x+size.y-px.x-px.y);
	float edge=min(min(inset.x,inset.y),(cut-7.0)*.7071);
	float frame=1.-smoothstep(.15,1.35,edge);
	float corners=1.-smoothstep(8.,10.,max(inset.x,inset.y));
	float rim=1.-smoothstep(1.,2.6,size.y-px.y);
	vec3 base=mix(vec3(.018,.067,.112),vec3(.045,.161,.217),UV.y);
	float shine=exp(-4.*length((UV-vec2(.5,.44))*vec2(.89,1.)));
	if(occupied) {
		base+=tint*(.025+.18*shine);
		base=mix(base,tint,frame*(.35+.49*corners));
		base+=tint*rim*.66;
	} else {
		base*=.78;
		base+=tint*frame*(.18+.40*corners);
	}
	if(hover) base+=tint*(.11+frame*.32);
	COLOR=vec4(base,smoothstep(-.7,.65,edge));
}
