shader_type canvas_item;
render_mode unshaded;

uniform bool motion = true;
uniform bool overlay = false;

void fragment(){
	vec2 px=1.0/max(fwidth(UV),vec2(.0001));
	vec2 p=px*UV;
	vec2 edge=min(p,px-p);
	float chamfer=0.018*min(px.x,px.y);
	float d=min(min(edge.x,edge.y),(edge.x+edge.y-chamfer)*.7071);
	float mask=smoothstep(-.7,.7,d);
	float t=motion? TIME:0.0;
	float diag=UV.x+UV.y*.28;
	if (overlay){
		float scan=.5+.5*sin(p.y*2.05);
		float sheen=(1.0-smoothstep(.20,.65,diag))*.075;
		sheen+=.02*(1.0-smoothstep(.0,.02,abs(diag-.28)));
		sheen+=.019*(1.0-smoothstep(.0,.05,abs(diag-.38)));
		float sweep=fract(t*.081)*1.56-.29;
		float pass=motion? .035*exp(-abs(UV.y-sweep)*30.):0.;
		float light=.13*exp(-max(0.,d)*.1);
		COLOR=vec4(vec3(.4,.87,1.),(sheen+scan*.016+pass+light)*mask);
	}else{
		vec3 c=mix(vec3(.026,.098,.163),vec3(.006,.048,.094),UV.y);
		c+=vec3(.0,.068,.094)*exp(-5.5*length(UV-vec2(.77,.23)));
		vec2 grid=abs(fract(p/24.)-.5);
		c+=vec3(.025,.083,.123)*(.21*(1.-smoothstep(.005,.026,min(grid.x,grid.y)))+
		      .76*(1.-smoothstep(.008,.064,length(grid))));
		c+=vec3(.0,.22,.29)*exp(-max(0.0,d)/13.0);
		c+=vec3(.16,.65,.78)*(1.-smoothstep(.5,1.6,d));
		float corner=(1.0-step(chamfer*4.,max(edge.x,edge.y)))*(1.-smoothstep(1.8,3.1,d));
		c+=vec3(.42,.94,1.)*corner;
		COLOR=vec4(c,mask);
	}
}
