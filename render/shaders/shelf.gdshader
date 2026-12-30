shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://render/shaders/playable.gdshaderinc"
#include "res://render/shaders/paint.gdshaderinc"
#include "res://render/shaders/lighting.gdshaderinc"

// R = seabed, G = artificial ice, B = thaw deadline, A = depth in cells.
// Linear filtering shapes the natural shoreline. Centre samples preserve
// exact squares on the freeze machine's buildable surface.
uniform sampler2D coast : filter_linear, repeat_disable;
uniform vec4 gates;
uniform float gridStrength = 1.0;
uniform float battle_seconds;
uniform float thaw_length = 5.;
uniform vec3 eye;
uniform vec2 preview_tile = vec2(-100.);
uniform float freeze_radius_sq;
varying vec3 world;

vec2 map_uv(vec2 p) {
	return .5 + p / vec2(textureSize(coast, 0));
}

vec2 nearest_eddy(vec2 p) {
	vec2 a = p - gates.xy;
	vec2 b = p - gates.zw;
	return dot(a,a) < dot(b,b) ? a : b;
}

// Two broad crossing currents bend both the moving surface and the glints.
vec2 fetch_arc(vec2 p) {
	vec2 a = vec2(dot(p,vec2(-.41,.3)),dot(p,vec2(.23,.53)));
	return p + .71*sin(a + vec2(.17,-.24)*tm) + .21*cos(1.76*a.yx-.25*tm);
}

float swell(vec2 point) {
	vec2 p = fetch_arc(point);
	return .48 * sin(dot(p,vec2(2.26,1.24))+1.38*tm)
		 + .28 * sin(dot(p,vec2(-1.18,3.7))-.98*tm)
		 + .19 * sin(dot(p,vec2(5.2,2.1))+2.53*tm);
}

void vertex() {
	vec2 p = VERTEX.xz;
	vec4 zone = textureLod(coast,map_uv(p),0.);
	float water = smoothstep(.26,.88,zone.r) * (1.-smoothstep(.06,.48,zone.g));
	float d = length(nearest_eddy(p));
	float dip = pow(max(0.,1.-d/1.12),2.);
	VERTEX.y += water * (-.104 + swell(p)*.054 - .58*dip);
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

// A dark throat surrounded by concentric streaks of foam and a rotating lip.
vec3 current(vec3 color, vec2 q, float grain) {
	float r = length(q);
	float a = atan(q.y,q.x+.00001) + tm*1.62 + 4.2*log(.32+r);
	float stripe = .5+.5*sin(5.*a+grain*3.1+.8*sin(3.*a-1.1*tm));
	float churn = smoothstep(.64,.96,stripe) + .28*sin(9.*a-1.32*tm);
	float flow = 1.-smoothstep(.72,1.83,r+.19*(grain-.5));
	vec3 deep = mix(vec3(.008,.034,.093),vec3(.09,.47,.58),smoothstep(.24,1.21,r));
	deep += vec3(.34,.44,.52)*churn*smoothstep(.17,.81,r);
	deep += vec3(.37,.56,.66)*pow(max(0.,1.-abs(r-.93)*3.7),3.)*grain;
	return mix(color,deep,flow);
}

vec3 ocean(vec2 p, float depth, float foam, vec4 grain) {
	vec2 arc = fetch_arc(p);
	vec2 shift = vec2(.068,-.034)*tm;
	vec2 uv = mix(p,arc,.61);
	vec4 ripple = texture(geology,(uv+shift)*vec2(.124,.247)+grain.gb*.016);
	vec4 crest = texture(geology,vec2(dot(uv,vec2(.217,.114)),dot(uv,vec2(-.39,.71)))-shift*.41+ripple.gb*.025);
	vec2 n = (ripple.gb-.5)*.77+(crest.gb-.5)*.45;
	float wave = swell(p+n*.47);
	n += vec2(.082,.049)*cos(2.26*arc.x+1.24*arc.y+tm*1.38)
	   + vec2(-.041,.103)*cos(-1.18*arc.x+3.7*arc.y-.98*tm);
	vec3 norm = normalize(vec3(-n.x,1.,-n.y));
	vec3 water = mix(vec3(.063,.525,.636),vec3(.026,.194,.324),smoothstep(.35,5.4,depth));
	water = mix(water,vec3(.039,.118,.246),smoothstep(5.,15.,depth)*.66);
	water += vec3(.074,.121,.13)*(wave*.54+ripple.r-.44);
	float sky = pow(1.-clamp(dot(norm,eye),.0,1.),2.4);
	float reflection = max(.0,dot(normalize(sun+eye),norm));
	float silver = pow(reflection,39.)+.35*pow(reflection,7.);
	water += vec3(.27,.47,.59)*sky + vec3(.33,.46,.49)*silver;
	float streak = smoothstep(.68,.92,crest.r*.62+.23*ripple.r+.23*wave);
	water += vec3(.42,.55,.55)*streak;
	float lace = (1.-crest.a)*.8+(ripple.r-.38)*.67;
	water += vec3(.12,.19,.22)*lace*exp(-depth*.34);
	float froth = smoothstep(.42,.73,foam+lace*.43+.13*wave);
	water = mix(water,vec3(.68,.93,.988),froth*.83);
	vec2 q = nearest_eddy(p);
	if (dot(q,q) < 4.) water = current(water,q,crest.r);
	return water;
}

vec3 snow(vec2 p, vec4 grain, vec4 roll, float beach, float pad) {
	vec2 wind = vec2(dot(p,vec2(.19,.11)),dot(p,vec2(-.045,.077)));
	vec4 dune = texture(geology,wind + (roll.gb-.5)*.038);
	float drift = sin(p.x*1.7+p.y*.84+roll.r*5.53+grain.r*.56);
	float light = clamp(.68*dune.r+.47*roll.r+.23*grain.r-.14+.094*drift,0.,1.);
	vec3 surface = mix(vec3(.548,.719,.822),vec3(.924,.966,.992),smoothstep(.03,.87,light));
	float cut = (1.-texture(geology,p*.068+(grain.rg-.5)*.004).a)*smoothstep(.28,.73,dune.r);
	surface -= vec3(.165,.116,.079)*cut;
	surface += .056*(grain.r-.51)+.042*(dune.b-.5);
	surface = mix(surface,vec3(.53,.857,.92),beach*.63);
	surface = mix(surface,vec3(.279,.42,.544)+grain.r*.068,pad*.88);
	return surface;
}

vec3 sheet(vec2 p, vec4 grain, float deadline, float rim) {
	vec2 uv = fract(p+.5)-.5;
	vec4 fault = texture(geology,p*.193+(grain.gb-.5)*.01);
	float elapsed = deadline > .0 ? 1.-clamp((deadline-battle_seconds)/thaw_length,0.,1.) : .0;
	float width = max(abs(uv.x),abs(uv.y));
	float bevel = smoothstep(.449,.49,width);
	float fracture = 1.-smoothstep(.18,.63+.31*elapsed,fault.a);
	vec3 ice = mix(vec3(.224,.702,.889),vec3(.728,.956,.996),clamp(fault.r+.43*(grain.r-.52),.0,1.));
	ice += vec3(.16,.16,.15)*(fracture+.11*grain.g);
	ice += vec3(.19,.11,.069)*rim + vec3(.12,.115,.06)*bevel;
	if (deadline > .0) {
		float split = max(fracture,(1.-texture(geology,p*.376+grain.gb*.008).a)*elapsed);
		ice = mix(ice,vec3(.045,.245,.38),(.41+.54*elapsed)*split+.14*elapsed);
		ice = mix(ice,vec3(1.,.493,.19),bevel*(.62+.34*sin(8.*tm)));
	}
	return ice;
}

vec3 polar_surface() {
	vec2 p = world.xz;
	vec4 f = field(p);
	vec4 drift = texture(geology,vec2(.024,.059)*p+vec2(.004,-.002)*tm);
	vec3 fog = mix(vec3(.157,.282,.378),vec3(.381,.513,.618),smoothstep(.12,.89,drift.r));
	if (f.r < .015) return fog;
	vec2 tile = floor(p+.5);
	vec4 grains = texture(geology,p*.578);
	vec4 zone = texture(coast,map_uv(p));
	vec4 cell = texture(coast,map_uv(tile));
	vec4 roll = texture(geology,p*.087);
	vec2 delta = abs(fract(p)-.5);
	vec2 fw = max(fwidth(p),vec2(.001));
	float aa = clamp(length(fw),.01,.13);
	float line = zone.r + (grains.r-.5)*.195 + (roll.r-.5)*.083;
	float water = smoothstep(.52-aa*.69,.52+aa*.69,line);
	float beach = 1.-smoothstep(.06,.48,abs(line-.5));
	float foam = max(beach*.91,zone.g*.95);
	float shelf = step(.5,cell.g) * step(.0,board_edge(p));
	vec3 color = snow(p,grains,roll,beach,smoothstep(.19,.97,f.a));
	if (water > .0) color = mix(color,ocean(p,zone.a,foam,grains),water);
	if (shelf > .0) color = sheet(p,grains,cell.b,1.-zone.g);
	float shadow = shadowAt(world,vec3(0.,1.,0.));
	color *= (vec3(.585,.723,.847)+vec3(.415,.277,.153)*shadow)*(.59+.41*f.g);
	if (board_edge(p)<0.) {
		float border = 1.-smoothstep(.007,.017+aa,abs(.038+board_edge(p)));
		color = color*.724+vec3(.246,.66,.79)*border;
	} else {
		vec2 ink = 1.-smoothstep(vec2(.0),1.15*fw,delta);
		float trace = max(ink.x,ink.y);
		float crosshair = (1.-smoothstep(.023,.079,max(delta.x,delta.y)))*trace;
		vec3 survey_color = mix(vec3(.123,.352,.497),vec3(.298,.752,.938),water*(1.-shelf));
		color = mix(color,survey_color,min(1.,gridStrength*(trace*.24+crosshair*.39)));
		vec2 offset = tile - preview_tile;
		if (cell.r > .5 && dot(offset, offset) <= freeze_radius_sq && length(nearest_eddy(tile)) > .5) {
			color = mix(color,vec3(.297,.93,1.),.25+.46*trace);
		}
	}
	float fade = smoothstep(.045,.943,f.r+(roll.r-.51)*.19*(1.-f.r));
	return mix(fog,color,fade);
}
void fragment() {
	ALBEDO = board_light(polar_surface());
}
