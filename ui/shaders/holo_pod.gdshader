shader_type canvas_item;
render_mode unshaded;

uniform bool active = true;
uniform bool hover = false;
uniform bool motion = true;
uniform bool locked = false;
uniform bool compact = false;

float ring(float d, float radius, float w, float aa) {
	return 1.0-smoothstep(w-aa,w+aa,abs(d-radius));
}

void fragment(){
	vec2 sz=1./max(fwidth(UV),vec2(0.0001));
	vec2 px=sz*UV;
	vec2 side=min(px,sz-px);
	float corner=min(px.x+px.y,sz.x+sz.y-px.x-px.y);
	float d=min(min(side.x,side.y),.7071*(corner-min(11.,sz.x*.056)));
	float t=motion ? TIME : 0.0;
	vec3 accent=active ? vec3(.14,.90,1.) : vec3(.38,.58,.73);
	if (locked && active) accent=vec3(.33,.84,1.);
	if (hover) accent=vec3(.52,1.,1.);
	float power=hover?1.0:(active?.78:.23);
	vec2 center=vec2(.5,compact?.646:.66);
	vec2 p=UV-center;
	float radius=.31;
	vec2 plane=vec2(p.x,p.y*sz.y/sz.x*4.9);
	float dist=length(plane);
	float a=atan(plane.y,plane.x+1e-6);
	float aa=clamp(fwidth(dist)*.48,.001,.042);
	float grid=1.-smoothstep(.02,.16,length(fract(px/9.5)-.5));
	vec3 c=mix(vec3(.014,.065,.12),vec3(.035,.142,.205),UV.y);
	c+=grid*vec3(.014,.032,.056);
	c+=accent*(.06+.065*(1.-UV.y))*power;
	c+=accent*power*(.32*exp(-dist*6.0)+.066*exp(-abs(dist-.29)*13.));
	float rings=ring(dist,.345,.0035,aa)*.65+ring(dist,.295,.0045,aa);
	float stripe=step(.14,fract(a*1.274+t*.068));
	rings+=stripe*(ring(dist,.365,.0021,aa)*.68+ring(dist,.222,.0021,aa)*.54);
	float focus=pow(max(.0,.5+.5*cos(a-t*.63)),8.0);
	rings+=focus*ring(dist,.318,.006,aa);
	c+=accent*rings*.73*power;
	float column=smoothstep(.02,.66,UV.y)*smoothstep(-.024,.033,-p.y);
	float width=radius+.026*p.y;
	float beam=(1.-smoothstep(width*.68,width,abs(p.x)))*column;
	c+=accent*beam*(.136+.031*sin(88.*p.x))*power;
	c+=accent*exp(-abs(abs(p.x)-width)*180.)*.055*column*power;
	float vignette=1.-smoothstep(.0,19.,d);
	c+=accent*(.028+float(hover)*.06)*vignette;
	float bottom=step(center.y+.074,UV.y);
	c*=1.-bottom*.18;
	float edge=1.-smoothstep(.36,1.45,d);
	c=mix(c,accent*(hover?.94:(active?.61:.49)),edge);
	float cap=step(abs(p.x),.168)*(1.-smoothstep(2.0,3.5,sz.y-px.y));
	c+=accent*cap*power*.93;
	float notch=step(max(side.x,side.y),sz.x*.098)*(1.-smoothstep(1.28,2.25,d));
	c+=accent*notch*power*.65;
	COLOR=vec4(c,smoothstep(-.65,.7,d)*(active||hover? .97:.76));
}
