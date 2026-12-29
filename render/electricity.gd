## The collision pairs are authoritative. No floor decal or range rectangle
## is drawn for a link. A contact can arc down from the actual conductor.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Shape := preload("res://render/plasma_layer.gd").Shape
var light
var plasma
var charged := {}


func _init(lamps, energy):
	light = lamps
	plasma = energy


static func electrode(b) -> Vector3:
	return D.pos(b.i, 1.075 + D.curve(b.level).steps * .00416)


static func radial(a: float, r: float, height := 0.0) -> Vector3:
	return Vector3(sin(a) * r, height, cos(a) * r)


func links(w, g, t: float):
	var crowded: bool = g.arc_links.pairs.size() > 42
	var compact: bool = crowded or w.rig.pixels < 35 or w.reduced
	var clock := 0.0 if w.reduced else t
	for link in g.arc_links.pairs:
		var a := electrode(link.a)
		var b := electrode(link.b)
		var middle := (a + b) * .5
		if not w.rig.on_screen(middle.x, middle.z, 2.2):
			continue
		var seed := fposmod(link.a.i * .173 + link.b.i * .991, 19.)
		var strength := .76 + .15 * sin(clock * 8. + seed * 7.)
		var thickness := clampf(71.0 / w.rig.pixels, .8, 2.25)
		var span := clampf(a.distance_to(b) * .24, .41, .83)
		plasma.bolt(a, b, span, 0x1ea4ff, strength * (.64 if crowded else 1.), clock, seed, thickness)
		if crowded:
			continue
		for endpoint in [a, b]:
			light.glow(endpoint, .67, 0x22d7ff, .73 * strength)
			plasma.flash(endpoint, .63, 0x7feaff, strength * .78, seed * .18, .59)
		if compact:
			continue
		# Opposing packets meet and form a briefly brighter discharge.
		var front := fposmod(clock * 1.2 + seed, 1)
		for u in [front, 1. - front]:
			var k := sin(u * PI)
			var point := a.lerp(b, u)
			light.glow(point, .57, 0x21cfff, .71 * k)
			plasma.flash(point, .27, 0xb7faff, .73 * k, u * 2.1, .59)
		var normal := (b - a).cross(Vector3.UP).normalized()
		for j in 4:
			var u := fposmod(front * .5 + .25 * j, 1.)
			var point := a.lerp(b, u)
			var turn := clock * 8. + seed + TAU * u
			var loose := point + (normal * cos(turn) + Vector3.UP * sin(turn)) * (.18 * sin(PI * u))
			light.line(loose, loose + normal * .025 + Vector3.UP * .039, .014, 0x9deaff, .69)
			light.glow(loose, .16, 0x3dccff, .82)


func contact(e, link, p: Vector3, scale: float, t: float, compact: bool):
	var a := electrode(link.a)
	var b := electrode(link.b)
	var path := Vector3(link.dx, 0, link.dz)
	var near := clampf((p - a).dot(path) / link.length_sq, 0., 1.)
	var touch := a.lerp(b, near)
	var hit := p + Vector3.UP * minf(.88, .34 * scale)
	var seed := fmod(e.id * .716, 31.)
	plasma.bolt(touch, hit, .39, 0x38ccff, 1.0, t, seed)
	plasma.flash(hit, .78 * scale, 0x45eaff, .87, .27, .68)
	if not compact:
		for j in 3:
			var phi: float = seed + j * TAU / 3 + t * 2.2
			var end := p + radial(phi, scale * .41, .076)
			plasma.bolt(hit, end, .26, 0x74efff, .81, t, phi, .69)
			light.glow(end, .31, 0x32cfff, .84)


func field(g, b, p: Vector3, t: float, w, crowded: bool):
	var radius := D.reach(b)
	var compact: bool = w.reduced or w.rig.pixels < 35 or crowded
	var clock := 0.0 if w.reduced else t
	var seed := fmod(b.i * .618, 23.)
	var floor_point := p + Vector3.UP * .092
	var factor := .43 if crowded else (.64 if compact else .87)
	plasma.ground(floor_point, radius / .952, 0x27e5b2, factor, Shape.GRID, Vector3(clock, seed, 1.))
	light.flat(floor_point, 1.62, 1.62, 0x11e59c, .36, 1)
	if compact:
		return
	for j in 5:
		var u := fposmod(clock * .53 + seed + j * .2, 1.)
		var a := j * TAU * .2 + clock * .28 + seed
		var start := floor_point + radial(a, .92 * radius)
		var end := floor_point + radial(a + .23, .97 * radius, .051)
		var strength := sin(u * PI)
		plasma.bolt(start, end, .32, 0x23ffd1, .56 * strength, clock, a, .76)
		light.glow(start, .39, 0x37ffd8, .64 * strength)
		plasma.flash(end, .37, 0x78ffdc, .66 * strength, a, .67)
	# The area damage bonus cannot stack. Avoid a second visual on the same unit.
	for e in g.enemies:
		if charged.size() >= 28:
			break
		if charged.has(e.id) or not g.targetable(e) or not w.rig.on_screen(e.x, e.z, .7):
			continue
		var at := Vector3(e.x, .083, e.z)
		if Vector2(at.x - p.x, at.z - p.z).length_squared() > radius * radius:
			continue
		charged[e.id] = true
		var a: float = e.id * .471 + clock * 1.32
		var size: float = D.bugs[e.type].size
		var x := at + radial(a, .46 * size)
		var y := at + radial(a + 1.92, .46 * size, .12 * size)
		plasma.bolt(x, y, .28 * size, 0x29fbc3, .8, clock, a, .77)
		light.glow(x, .38 * size, 0x29fbc3, .53)


func laser(a: Vector3, b: Vector3, t: float):
	var u := fposmod(t * 1.89, .99)
	plasma.ribbon(a, b, .34, 0xbb48ff, .78, Shape.RAIL, Vector3(u, 2., .05))
	plasma.flash(b, .93, 0xf67cff, .77, .17, .68)
	light.glow(b, .54, 0xff64fa, .75)
	light.glow(a.lerp(b, u), .29, 0xffb6ff, 1.1)


func discharge(w, e, start: Vector3, f: float):
	var t: float = 0. if w.reduced else e.age
	var strength := pow(1. - f, 1.45)
	var tint := 0x60baff if e.chain.size() <= 1 else 0x9580ff
	var seed: float = e.seed * 23.
	var size := clampf(81. / w.rig.pixels, .86, 1.92)
	plasma.flash(start, 1.65, tint, strength * 1.24, .22, .73)
	var a := start
	for j in e.chain.size():
		var point = e.chain[j]
		var hit := Vector3(point[0], .26, point[1])
		var span := clampf(a.distance_to(hit) * .33, .46, 1.09)
		plasma.bolt(a, hit, span, tint, strength * 1.38, t * 1.63, seed + j, size)
		light.glow(hit, .97, tint, strength * 1.17)
		plasma.flash(hit, 1.17, 0xb9faff, strength, seed + j, .58)
		if not w.reduced and light.n < 3900:
			for k in 3:
				var phi: float = seed + k * TAU / 3. + j
				var end := hit + radial(phi, .22 + f * .27, -.164)
				plasma.bolt(hit, end, .27, 0x76efff, strength * .64, t, phi, .56)
		a = hit
	if e.chain.is_empty() and not w.reduced:
		for k in 9:
			var phi: float = TAU * k / 9. + seed
			var end := start + radial(phi, D.types.arc.range * (.54 + f * .45), -.97)
			plasma.bolt(
				start, end, .68, 0xffbd47 if k % 3 == 0 else 0x29bdff, .67 * strength, t, seed + k, .84
			)
