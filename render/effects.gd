## Environment and order feedback. Geometry lives in preallocated
## layers. Construction continues to animate during a tactical pause.
extends Node3D
const D := preload("res://sim/catalog.gd")
const Batches := preload("res://render/instances.gd")
const Invasion := preload("res://render/invasion.gd")
const Electricity := preload("res://render/electricity.gd")
const Combat := preload("res://render/combat_fx.gd")
@onready var under = $Decals
@onready var faults = $Faults
@onready var departures = Batches.new($Departures)
@onready var light = $Light
@onready var haze = $Haze
@onready var plasma = $Plasma
@onready var pyro = $Pyro
@onready var shards = $Shards
@onready var brass = $Brass
@onready var electric = Electricity.new(light, plasma)
@onready var trail = $Signals
var seeds := []
var invasion := Invasion.new()
var combat := Combat.new()


func _ready():
	var rng := D.Sequence.new(77)
	for i in 258:
		seeds.append(Vector4(rng.next(), rng.next(), rng.next(), rng.next()))
	combat.bind(self)


func reset():
	$Breakup.reset()
	combat.anim.clear()
	combat.new_impacts = false
	invasion.last_revision = -1


func add(event):
	combat.add(event)


func render(w, g, dt, ui):
	$Breakup.advance(dt)
	for layer in [under, faults, light, haze, trail, plasma, pyro, shards, brass]:
		layer.begin(w.rig)
	electric.charged.clear()
	core(w, w.t)
	sites(w, w.t)
	facilities(w, g, w.t, ui)
	if not ui.get("underground"):
		electric_links(w, g, w.t)
	combat.units(w, g, w.t, ui)
	if g.teaching:
		perimeter(w.rig)
	orders(g, w, w.t, ui)
	particles(w.t, w, g)
	departures.begin()
	combat.render(w, dt, ui.get("ui_delta", dt))
	departures.commit()
	for layer in [under, faults, light, haze, trail, plasma, pyro, shards, brass]:
		layer.finish()


static func radial(a: float, r: float, height := 0.0) -> Vector3:
	return Vector3(sin(a) * r, height, cos(a) * r)


static func wave(x, y = 0) -> float:
	return (sin(x + y) + 1) * 0.5


func core(w, t):
	var pulse := wave(t * 2.7)
	light.glow(Vector3(0, 1.8, 0), 3.05, 0x209dff, 0.275 + pulse * 0.09)
	light.glow(Vector3(0, 1.8, 0), 1.62, 0x22cfff, 0.48)
	light.sprite(Vector3(0, 1.78, 0), 3.3, 0.097, 0x72eeff, 0.86)
	light.sprite(Vector3(0, 1.75, 0) + w.rig.eye * 0.463, 2.59, 2.59, 0x008fff, 0.176 + pulse * 0.09)
	light.sprite(Vector3(0, 1.73, 0) + w.rig.eye * 0.463, 3.27, 0.072, 0x79eaff, 0.436 + pulse * 0.114)
	light.flat(Vector3(0, 0.024, 0), 6.28, 6.28, 0x00aeff, 0.63, 1)
	for j in 2:
		var p: Vector3 = w.reactor.get_node("Hauler" + str(j)).position
		under.flat(Vector3(p.x + 0.1, 0.039, p.z), 0.634, 0.538, 0x020c19, 0.71, 1)
		light.glow(p - Vector3.UP * 0.06, 0.453, 0x6ef5ff, 0.744)
		light.flat(Vector3(p.x, 0.053, p.z), 0.683, 0.683, 0x40dfff, 0.21, 1)
	for j in 4:
		light.glow(radial(PI * j / 2, 1.473, 0.432), 0.816, 0x1bcfff, 0.45)
	for j in 15:
		var f := fmod(t * 0.34 + j / 15.0, 1)
		var p := radial(j * 2.4 + t * 0.88, 0.495, 1.37 + f * 1.29)
		light.line(p, p + Vector3.UP * 0.05, 0.015, 0x76eaff, sin(f * PI) * 0.81)


func sites(w, t):
	for source in w.surface.sources:
		var i = source.i
		var p := D.pos(i)
		var phase = source.phase
		if not w.rig.on_screen(p.x, p.z, 2):
			continue
		var q := wave(t * 2.9, phase)
		if source.type in D.ORE:
			var c: String = D.data.ores[source.type].color
			var ink := c.substr(1).hex_to_int()
			if source.rich:
				light.ring(D.pos(i, 0.095), 0.49, 0.029, ink, 0.69 + q * 0.2)
			light.flat(D.pos(i, 0.041), 3.31, 3.31, ink, 0.68 + q * 0.17, 1)
			light.glow(D.pos(i, 0.484), 2.14, ink, 0.17 + q * 0.15)
			for k in 5:
				var f := fmod(t * (0.23 + k * 0.011) + phase + k * 0.27, 1)
				light.glow(
					p + Vector3(sin(k * 2.366) * 0.421, 0.3 + f * 1.07, cos(k * 2.366) * 0.35),
					0.123,
					ink,
					sin(f * PI) * 1.42
				)
		elif source.type == "nest":
			light.flat(D.pos(i, 0.131), 3.44, 3.44, 0xff1021, 0.85 + q * 0.55, 1)
			light.glow(D.pos(i, 0.392), 1.78, 0xff1933, 0.736)
			light.ring(D.pos(i, 0.168), 0.45 + q * 0.24, 0.034, 0xff2c2c, 0.8)
			for k in 5:
				var f := fmod(k * 0.32 + t * 0.417, 1)
				haze.sprite(
					p + Vector3(sin(k * 1.34) * 0.28, 0.28 + f * 1.85, f * 0.317),
					0.39 + f * 1.25,
					0.6 + f * 0.564,
					0x592635,
					sin(f * PI) * 0.81,
					2,
					k
				)
		elif source.type == "cache":
			light.glow(D.pos(i, 0.499), 1.27, 0x82ffc3, 0.41 + q * 0.45)
			light.line(D.pos(i, 0.338), D.pos(i, 1.546), 0.048, 0x58ffbb, 0.67)
		elif source.type == "ruins":
			var column := Vector3(-0.304, 0.638, -0.052) if source.kind == 4 else Vector3(0.02, 0.565, 0.38)
			var fire := p + column.rotated(Vector3.UP, source.angle)
			var flicker := q * 0.32 + wave(18 * t + phase) * 0.21 + 0.43
			light.flat(Vector3(fire.x, 0.039, fire.z), 2.83, 2.83, 0xff5517, flicker * 0.61, 1)
			light.glow(fire, 1.18, 0xff5e0c, flicker * 1.25)
			light.glow(fire + Vector3.UP * 0.058, 0.473, 0xffaf2e, flicker * 1.27)
			if w.reduced:
				continue
			for k in 9:
				var u := fmod(t * (0.274 + k % 3 * 0.073) + phase + k * 0.11, 1)
				var dx := u * u * 0.72 + 0.059 * sin(k * 5 + u * 8)
				var d := 0.342 + u * 0.836
				haze.sprite(
					fire + Vector3(dx, u * 1.46, -u * 0.237),
					d,
					d * 1.19,
					0x252631 if k % 3 else 0x3e342b,
					0.54 * (1 - u),
					2,
					phase + k + t * 0.191
				)
				var f := fmod(t * (0.56 + k % 3 * 0.189) + phase + k * 0.278, 1)
				var ember := fire + Vector3(f * (0.214 + sin(k) * 0.429), f * 0.978, cos(k * 1.8) * f * 0.318)
				light.glow(ember, 0.088, 0xff8734, 2.12 * (1 - f))
				light.line(ember, ember + Vector3(0.018, 0.062, 0), 0.012, 0xff9745, 1 - f)
		elif source.type == "pool" and not w.reduced:
			for k in 3:
				var u := fmod(t * 0.269 + phase + k * 0.37, 1)
				var bubble := p + Vector3(0.286 * sin(k + phase), 0, 0.317 * cos(k * 1.92))
				light.ring(bubble + Vector3.UP * 0.038, 0.034 + u * 0.24, 0.014, 0x3df3c8, (1 - u) * 0.73, 14)
				haze.sprite(
					bubble + Vector3(u * 0.31, 0.07 + 0.56 * u, 0),
					0.65 + u,
					0.37 + u,
					0x6befcf,
					sin(PI * u) * 0.21,
					2,
					k
				)


func facilities(w, g, t, ui):
	for f in w.flights:
		var a: Vector3 = f.p - Vector3.UP * 0.036
		var b := D.pos(f.dest.i, 0.48 if f.dest.type == "wall" else 0.67)
		light.line(a, b, 0.042, 0x1cfd91, 0.82)
		light.line(a, b, 0.013, 0xc6ffef, 1.15)
		light.glow(b, 0.416, 0x22fe94, 0.74)
		light.glow(a, 0.23, 0x32ffe6, 0.93)
	for b in g.buildings.values():
		var p := D.pos(b.i)
		var field = D.has(b, "reach") and not b.off and not b.get("upgrade") and not ui.get("underground")
		if not w.rig.on_screen(p.x, p.z, D.reach(b) if field else 2):
			continue
		if b.get("dragUntil", 0.) > g.time and not ui.get("underground"):
			var f: float = minf(1., (b.dragUntil - g.time)*2.)
			for j in 5:
				var a := j * TAU / 5.
				shards.emit(p+radial(a,.391,.28),radial(a,.21,.8),Vector3(.085,.39,.092)*f,a,0x89baff,.18)
		if b.get("upgrade"):
			var done = 1 - b.upgrade.remaining / b.upgrade.duration
			var u := 0.6 if w.reduced else fmod(t * 0.89, 1)
			light.ring(D.pos(b.i, 0.283 + u * 0.87), 0.51, 0.028, 0xffce6f, 0.89, 32)
			light.flat(D.pos(b.i, 0.114), 1.123, 1.123, 0xffbc46, 0.158)
			for s in [-1, 1]:
				var a = s * PI * 0.5 + done * TAU * 3
				light.glow(
					p + Vector3(cos(a) * 0.401, 0.31 + u * 0.857, sin(a) * 0.401), 0.462, 0xffc056, 0.95
				)
		if b.off or b.get("upgrade") or (D.types[b.type].group == 0 and g.status(b) != "running"):
			continue
		match b.type:
			"cryo":
				var k := .19 if w.reduced else .16 + .09 * wave(3.3*t)
				light.glow(p+Vector3.UP*.974,.697,0x5af5ff,k)
				if D.has(b,"diamond"):
					var charge := clampf(1. - b.cd / D.fire_rate(b), 0., 1.)
					for j in 3:
						var a: float = 3.2*t+j*TAU/3.
						var spot := p+radial(a,.263*(1.-.67*charge),1.04+.57*charge)
						light.glow(spot,.156,0xa8faff,.69)
			"ammo":
				for j in 9:
					var f := fmod(t * 0.69 + j * 0.219, 1)
					var y := (0.995 if j % 2 else 1.16) + f * 1.13
					haze.sprite(
						(
							p
							+ Vector3(
								(0.21 if j % 2 else -0.21) + 0.44 * f * f, y, -0.242 + 0.081 * sin(6 * f + j)
							)
						),
						0.24 + f * 0.667,
						0.293 + f * 0.77,
						0xc0c8ce,
						(1 - f) * 0.53,
						2,
						j + 0.42 * t
					)
				light.glow(p + Vector3(0, 0.494, 0.416), 0.86, 0xff6424, 0.73)
			"mine":
				var ink: int = D.data.ores[g.terrain[b.i]].color.substr(1).hex_to_int()
				light.glow(p + Vector3(0, 0.344, 0.367), 0.722, ink, 0.63)
				for j in 3:
					var f := fmod(t * 2.21 + j * 0.37, 1)
					var v := j * 2.136
					light.glow(
						(
							p
							+ Vector3(
								cos(v) * f * 0.451, 0.222 + sin(f * PI) * 0.23, 0.317 + sin(v) * f * 0.44
							)
						),
						0.081,
						ink,
						(1 - f) * 2
					)
			"foundry":
				light.glow(p + Vector3(0, 0.772, 0.057), 0.916, 0xff8c1e, 0.751)
				for k in 5:
					var f := fmod(t * 0.673 + k * 0.327, 1)
					light.glow(
						p + Vector3(sin(k * 8) * 0.213 + f * f * 0.187, 0.841 + f * 0.713, cos(k) * 0.192),
						0.069,
						0xffb343,
						(1 - f) * 2
					)
			"power":
				light.glow(D.pos(b.i, 0.818), 1.79, 0x2efafd, 0.41)
			"arc":
				light.intensity = .8
				if field:
					electric.field(g, b, p, t, w, light.n > 1200 or plasma.n > 192)
				if g.stock.power >= D.shot_cost(b):
					light.glow(D.pos(b.i, 1.08), 1.25, 0x20cbff, 0.44)
				for j in int(b.get("charge", 0)):
					light.glow(p + Vector3((j - 1) * 0.15, 1.45, 0), 0.24, 0xffba44, 0.95)
				if b.get("laserTarget") != null:
					for enemy in g.enemies:
						if enemy.id != b.laserTarget or not g.targetable(enemy):
							continue
						var yaw = w.yaws.get(b.i, b.yaw)
						var factor = 1 + D.curve(b.level).steps * 0.0075
						var start = p + radial(yaw, 0.217 * factor, 0.518 + 1.04 * factor)
						var end := Vector3(enemy.x, 0.26 * D.bugs[enemy.type].size, enemy.z)
						electric.laser(start, end, 0. if w.reduced else t)
						break
				light.intensity = 1.
			"beacon":
				if g.seen[b.i]:
					light.glow(D.pos(b.i, 1.235), 1.41, 0x2affb1, 0.43)
					if not w.reduced:
						var f := fmod(t * 0.195 + b.i * 0.145, 1)
						light.ring(
							D.pos(b.i, 0.036), 0.479 + f * D.reach(b), 0.026, 0x5af7ce, (1 - f) * 0.47, 72
						)


func electric_links(w, g, t: float):
	light.intensity = Combat.COMBAT_GLOW
	electric.links(w, g, t)
	light.intensity = 1.


func perimeter(rig):
	var width := clampf(1.1 / rig.pixels, 0.017, 0.075)
	var cyan := 0x4ecbea
	for z in [-14.5, 2.5]:
		var c := 0xff5244 if z < 0 else cyan
		trail.line(Vector3(-4.5, 0.065, z), Vector3(4.5, 0.065, z), width, c, 0.45)
		for x in [-4.5, 4.5]:
			var p := Vector3(x, 0.065, z)
			trail.line(p, p + Vector3(0.6 if x < 0 else -0.6, 0, 0), width * 2, c, 0.9)
			trail.line(p, p + Vector3(0, 0, 0.65 if z < 0 else -0.65), width * 2, c, 0.9)
	for x in [-4.5, 4.5]:
		trail.line(Vector3(x, 0.065, -14.5), Vector3(x, 0.065, 2.5), width, cyan, 0.32)
		for j in range(1, 17):
			var p := Vector3(x, 0.065, j - 14.5)
			trail.line(p, p + Vector3.RIGHT * signf(x) * (0.08 if j % 4 else 0.17), width, cyan, 0.6)


func brackets(i, c, height, r := 0.49):
	var p := D.pos(i, height)
	for dx in [-1, 1]:
		for dz in [-1, 1]:
			var a := p + Vector3(dx * r, 0, dz * r)
			light.line(a, p + Vector3(dx * r * 0.47, 0, dz * r), 0.041, c)
			light.line(a, p + Vector3(dx * r, 0, dz * r * 0.47), 0.041, c)


func orders(g, w, t, ui):
	var tool = ui.get("tool")
	var hover = ui.get("hover")
	var selected = ui.get("selected")
	var preview = ui.get("preview") if ui.get("preview") else {}
	if ui.get("paths", true) and not g.ended and not ui.get("logistics") and not ui.get("underground"):
		invasion.draw(under, light, trail, w, g, t, preview)
	if ui.get("underground"):
		return
	var picked = hover != null and g.seen[hover] and not g.ended
	if ui.get("guide_tile") != null and selected == null:
		var i = ui.guide_tile
		var mining = g.terrain[i] == "titanium"
		var c := 0xffc139 if mining else 0x54fbe8
		brackets(i, c, 0.147, (0.675 if mining else 0.509) + wave(t * 3) * 0.081)
		light.ring(D.pos(i, 0.083), (0.622 if mining else 0.429) + wave(t * 3) * 0.069, 0.029, c, 0.926, 40)
		light.flat(D.pos(i, 0.052), 1.004, 1.004, c, 0.164)
	if tool == "wall" and g.lesson == "gaps" and g.count("wall") == 0:
		var next = D.posts.academy.gapB
		brackets(next, 0xfbc472, 0.135, 0.435)
		under.flat(D.pos(next, 0.09), 0.84, 0.84, 0xfbc472, 0.19)
	if tool == "mine" and not g.guided:
		for src in w.surface.sources:
			if src.type in D.ORE:
				brackets(src.i, 0x6df9cf, 0.184, 0.663)
	if tool == "charge":
		for i in w.surface.clearable:
			if w.rig.on_screen(D.xs[i], D.zs[i]):
				brackets(
					i, 0xfff6a6 if i == hover else 0xff9e46, 0.11 if g.terrain[i] == "pool" else 0.54, 0.47
				)
	for i in preview.get("skipped", []):
		if g.seen[i]:
			under.flat(D.pos(i, 0.165), 0.946, 0.946, 0xfb291f, 0.34)
			brackets(i, 0xff4a32, 0.533)
	if picked:
		var ok = not preview.get("error") and tool != "sell" and hover not in preview.get("skipped", [])
		var c := 0x65edff if ok else 0xff5947
		under.flat(D.pos(hover, 0.059), 0.98, 0.98, c, 0.25 if tool else 0.115)
		brackets(hover, c, 0.101)
	if selected != null:
		brackets(selected, 0x76ffe7, 0.106, 1.55 if selected == D.HOME else 0.546)
	var idx = (hover if picked else null) if tool else selected
	if idx == null:
		return
	var b = g.buildings.get(idx)
	if not tool and b and not D.standing(b):
		return
	var type = tool if tool else (b.type if b else null)
	var r: float = (
		D.data.weapons.pulse.radius
		if type == "pulse"
		else (D.types.get(tool, {}).get("range", 0) if tool else (D.reach(b) if b else 0))
	)
	if not r:
		return
	var ink := 0x5effb6 if type in ["beacon", "repair"] else (0xff9752 if type == "pulse" else 0x54dbff)
	if tool and preview.get("error"):
		ink = 0xff6046
	under.flat(D.pos(idx, 0.063), 2 * r, 2 * r, ink, 0.155, 2)
	light.ring(D.pos(idx, 0.086), r, 0.032, ink, 0.78, 100)
	light.ring(D.pos(idx, 0.087), r - 0.086, 0.023, ink, 0.57, 96, true, t * 0.063)


func particles(t, w, g):
	if w.reduced:
		return
	for j in seeds.size():
		var r: Vector4 = seeds[j]
		var f := fmod(t * (0.035 + r.z * 0.062) + r.y, 1)
		var p := Vector3(
			(r.x - 0.5) * 23 + f * 2.89, 0.059 + f * (1.36 + r.z * 3.92), (r.w - 0.5) * 19 + f * 0.618
		)
		if not w.rig.on_screen(p.x, p.z, 3):
			continue
		if j % 4 == 0:
			var l := 2.64 + r.z * 3.74
			p.y *= 0.45
			haze.sprite(p, l, l * 0.53, 0xffbf60 if g.desert else 0x99bac9, 0.073 * sin(f * PI), 2, 0.1)
		else:
			var c := 0xffbd56 if g.desert else (0xffaf59 if r.z < 0.54 else 0x89e6ff)
			var alpha := sin(f * PI) * (0.32 + r.z * 0.751)
			light.glow(p, 0.032 + r.x * 0.06, c, alpha)
			if r.z < 0.45 and j % 7 == 2:
				light.line(p, p + Vector3(0.049, 0.038, 0), 0.013, c, alpha)
