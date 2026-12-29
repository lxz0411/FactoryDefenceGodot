shader_type spatial;
render_mode unshaded, skip_vertex_transform, fog_disabled, depth_prepass_alpha;
#include "res://render/shaders/paint.gdshaderinc"

uniform bool shadow_only = false;
uniform sampler2D pivots : filter_nearest, repeat_disable;
instance uniform int first_vertex = 0;
varying vec3 pigment;
varying vec3 world_normal;
varying float opacity;
varying float heat;

vec3 tumble(vec3 v, vec3 axis, float angle) {
    float c = cos(angle);
    return v*c + cross(axis,v)*sin(angle) + axis*dot(v,axis)*(1.-c);
}

void vertex() {
    int index = first_vertex + VERTEX_ID;
    int stride = textureSize(pivots, 0).x;
    vec4 hub = texelFetch(pivots, ivec2(index % stride,index / stride), 0);
    vec3 pivot = (MODEL_MATRIX * vec4(hub.xyz,1.)).xyz;
    vec3 local = mat3(MODEL_MATRIX) * (VERTEX - hub.xyz);
    vec2 tile = round(MODEL_MATRIX[3].xz);
    vec2 radial = pivot.xz - tile;
    float seed = dot(hub, vec4(13.19,31.83,37.11,17.07)) + INSTANCE_CUSTOM.y * 43.7;
    vec4 noise = fract(sin(seed + vec4(0.,17.,41.,73.)) * 4375.54);
    float mass = smoothstep(.06,1.05,hub.w);
    float force = INSTANCE_CUSTOM.z;
    float age = INSTANCE_CUSTOM.x;
    float t = max(0.,age - .04 * length(radial));
    // Central plates get a free heading. Outer parts leave through their side.
    float angle = noise.x * TAU;
    vec2 dir = normalize(radial + vec2(cos(angle),sin(angle)) * (.09 + .055 * noise.w));
    float speed = mix(1.15,.72,mass) * (.73 + noise.y*.65) * force;
    float vy = (1.34 + noise.z * 1.04 - .53 * mass) * force;
    float gravity = 18.6;
    float floor_y = min(pivot.y, .026 + mass * .054);
    float impact = sqrt(vy*vy + 2.*gravity*max(0.,pivot.y-floor_y));
    float land = (vy + impact) / gravity;
    float rebound = impact * (.15 + noise.w*.14);
    float air = min(t,land);
    float bounce = clamp(t-land,0.,2.*rebound/gravity);
    float flight = air + .52*bounce;
    vec3 at = pivot;
    at.y += air*(vy-.5*gravity*air) + bounce*(rebound-.5*gravity*bounce);
    vec3 axis = normalize(vec3(dir.y, noise.z*1.68-.84, -dir.x));
    float spin = flight*(5.3+noise.w*10.2-3.8*mass)*force;
    float settle = smoothstep(0.,.24,t-air);
    float end = .92 + .19 * noise.w + .17 * mass;
    opacity = 1.-smoothstep(end-.5,end,age);
    // Fit the entire rotating part, including the tips of long barrels,
    // within the tile plus a narrow 0.055-cell lip on each side.
    float release = smoothstep(0.,.14,t);
    float scale = mix(1.,mix(.76,.44,mass),release) * (1.-.18*settle-.29*(1.-opacity));
    float radius = .5 * hub.w * length(MODEL_MATRIX[0].xyz);
    scale = min(scale, .55 / max(.01,radius));
    float limit = .555 - radius * scale - (.014 + .117*noise.x)*release;
    vec2 offset = radial + dir*(speed*flight/(1.+.58*flight));
    // Vary the stopping point so the boundary never draws a square of debris.
    float reach = mix(max(abs(offset.x),abs(offset.y)),length(offset),release*.7);
    at.xz = tile + offset * clamp(limit/max(reach,.001),0.,1.);
    vec3 point = at + tumble(local,axis,spin)*scale;
    bool sinking = INSTANCE_CUSTOM.w > .5;
    if (sinking) {
        // One tile-space rotation for every piece of the same machine.
        // The surface depth buffer hides submerged parts before the final fade.
        axis = normalize(vec3(.41,0.,.91));
        spin = .49*force*smoothstep(.0,.69,age);
        vec3 foot = vec3(tile.x,.0,tile.y);
        point = foot + tumble(pivot+local-foot,axis,spin);
        point.y -= 3.72*age*age;
        opacity = 1.-smoothstep(.56,.91,age);
        settle = min(1.,age*1.53);
        if (shadow_only) opacity = 0.;
    }
    if (shadow_only) {
        // Project the very same pose onto the playable plane, toward the
        // side opposite the sun. Airborne pieces cast fainter shadows.
        point.xz += clamp(point.y,0.,.15)*vec2(.62,-.08);
        point.xz = tile + clamp(point.xz-tile,vec2(-.56),vec2(.56));
        point.y = .014;
        opacity *= mix(.175,.055,smoothstep(.075,.92,at.y));
    }
    VERTEX = (VIEW_MATRIX*vec4(point,1.)).xyz;
    world_normal = tumble(normalize(mat3(MODEL_MATRIX)*CUSTOM0.xyz),axis,spin);
    pigment = mix(COLOR.rgb,vec3(dot(COLOR.rgb,vec3(.24,.65,.11))),.29*settle) * (1.-.41*settle);
    heat = sinking ? 0. : (1.-smoothstep(.0,.41,age)) * (.18 + .72*clamp(CUSTOM0.w,0.,1.));
}

void fragment() {
    vec3 rgb = vec3(.027,.036,.058);
    if (!shadow_only) {
        vec3 light_dir = normalize(vec3(-.82,1.08,.1));
        vec3 eye = INV_VIEW_MATRIX[2].xyz;
        vec3 rim = normalize(vec3(.4,.38,-.79));
        vec3 n = normalize(world_normal);
        float sky = n.y*.5+.5;
        float fresnel = pow(1.-clamp(dot(n,eye),0.,1.),3.);
        vec3 light = mix(vec3(.13,.17,.22),vec3(.51,.60,.72),sky);
        light += max(0.,dot(n,light_dir))*vec3(.91,.71,.5);
        light += max(0.,dot(n,rim))*vec3(.15,.21,.29);
        rgb = pigment*light + vec3(.043,.059,.077)*sky;
        rgb += pow(max(0.,dot(n,normalize(eye+light_dir))),36.)*vec3(.36,.28,.22);
        rgb += pow(max(0.,dot(n,normalize(eye+rim))),25.)*vec3(.09,.17,.23);
        rgb += fresnel*vec3(.115,.18,.22) + heat*vec3(.82,.27,.045);
    }
    ALBEDO = board_light(rgb);
    ALPHA = opacity;
}
