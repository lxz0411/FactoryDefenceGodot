shader_type canvas_item;
render_mode unshaded;

uniform sampler2D outside : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform bool motion = true;

float dust(vec2 uv,float k,float t) {
	vec2 p = uv*k+vec2(4.91,t);
	vec2 cell = floor(p);
	float u = fract(sin(dot(cell,vec2(127.1,311.7)))*32381.12);
	vec2 offset = vec2(u,fract(171.53*u))*0.84+0.08;
	return step(0.953,u)*(1.0-smoothstep(0.0,0.075,length(fract(p)-offset)));
}

void fragment(){
	float t = motion ? TIME : 0.0;
	vec2 p=UV-0.5;
	vec2 q=p*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	vec3 sky = textureLod(outside, SCREEN_UV,5.2).rgb;
	vec3 col = vec3(0.004,0.019,0.039)+sky*vec3(0.14,0.19,0.23);
	float lit = exp(-1.9*dot(q,q));
	col += vec3(0.005,0.183,0.26)*lit;
	col += vec3(0.002,0.092,0.159)*exp(-9.0*abs(p.y-0.34))*lit;
	col += vec3(0.035,0.138,0.172)*exp(-26.0*abs(p.y+0.28))*lit;
	col += vec3(0.16,0.59,0.69)*(dust(q,22.,t*.092)+.34*dust(q,38.,t*.044));
	vec2 floor_uv=vec2(q.x, 0.28)/(1.28-p.y);
	vec2 tile=abs(fract(floor_uv*vec2(7.0,53.0))-.5);
	float grid=1.-smoothstep(.008,.019,min(tile.x,tile.y));
	col += vec3(.012,.065,.09)*smoothstep(.29,.51,p.y)*grid;
	float glow=exp(-88.0*abs(p.y-.443)-q.x*q.x*5.5);
	col+=vec3(.026,.32,.49)*glow;
	COLOR = vec4(col,COLOR.a);
}
