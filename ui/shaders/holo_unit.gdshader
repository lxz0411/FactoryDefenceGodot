shader_type canvas_item;
render_mode unshaded;

// A cell of the shared live turntable. The regular TextureRect thumbnail
// remains a self-contained preview when opening the scene in the editor.
uniform sampler2D table : filter_linear, repeat_disable;
uniform vec2 slot = vec2(0.);
uniform bool live = false;
uniform bool active = true;
uniform bool hover = false;
uniform bool motion = true;

void fragment(){
	float time=motion?TIME:0.;
	vec2 size=1./max(fwidth(UV),vec2(.0001));
	float aspect=size.x*.75/size.y;
	// Align the foot of the model with the projection ring on tall cards.
	vec2 pivot=vec2(.5,.5+.33*max(0.,1.-aspect));
	vec2 local=(UV-pivot)*max(vec2(aspect,1./aspect),vec2(1.))/(hover?1.0:(active?.976:.918))+0.5;
	vec2 uv=(slot+clamp(local,vec2(.002),vec2(.998)))*vec2(1./6.,.5);
	vec4 sampled=texture(TEXTURE,local);
	if (live) {
		vec2 spread=vec2(.30)/vec2(textureSize(table,0));
		sampled=(texture(table,uv+spread)+texture(table,uv-spread)+
			texture(table,uv+vec2(-spread.x,spread.y))+texture(table,uv+vec2(spread.x,-spread.y)))*.25;
	}
	vec3 col=sampled.rgb;
	float luma=dot(col, vec3(.2126,.7152,.0722));
	if (!active && !hover) col=mix(col,vec3(.59,.8,.975)*luma,.66)*.76;
	else col=col*vec3(.975,1.01,1.06)+vec3(.009,.032,.038);
	float scan=1.-smoothstep(0.,.084,abs(local.y+fract(time*.17+slot.x*.126)*1.5-1.32));
	col+=vec3(.04,.17,.21)*scan*(motion?(hover?1.:.39):.0);
	col+=vec3(.004,.014,.017)*sin(local.y*245.0);
	COLOR=vec4(col, sampled.a*step(max(abs(local.x-.5),abs(local.y-.5)),.5));
}
