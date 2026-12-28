shader_type canvas_item;
render_mode unshaded;
uniform bool motion = true;

void fragment(){
	vec2 q=(UV-vec2(.5,.59))*vec2(1.,2.63);
	float t=motion?TIME:0.;
	float d=length(q);
	float a=atan(q.y,q.x+1e-6);
	float aa=max(.0002,fwidth(d));
	float angle=mod(a-t*.64,6.283185);
	float m=1.-smoothstep(.42,.49,d);
	float trail=.24*exp(-angle*2.4);
	float beam=1.-smoothstep(.0,.027,angle);
	float fine=.6*(1.-smoothstep(.0,aa*1.55,abs(d-.42)));
	float inner=1.-smoothstep(.0,aa*.89,abs(d-.34));
	float ticks=step(.65,fract(a*12.7324))*(1.-smoothstep(.008,.021,abs(d-.451)));
	float c=m*(.09+.08*inner+.25*fine+.53*ticks+trail+.46*beam);
	COLOR=vec4(.13,.865,1.,c);
}
