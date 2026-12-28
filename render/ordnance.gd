## Rounds follow the same aim, confirmed hit positions and flight time as
## the simulation. Spent brass and embers have no gameplay collision.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Shape := preload("res://render/plasma_layer.gd").Shape
var light
var energy
var pyro
var brass
var impact
var electric


func _init(fx, blasts):
	light = fx.light
	energy = fx.plasma
	pyro = fx.pyro
	brass = fx.brass
	electric = fx.electric
	impact = blasts


static func polar(a: float, r: float, h := .0) -> Vector3:
	return Vector3(sin(a) * r, h, cos(a) * r)


static func projectile(shot, u: float) -> Vector3:
	return Vector3(
		lerpf(shot.x, shot.tx, u), .933 * (1. - u) + 1.42 * sin(u * PI) + .192, lerpf(shot.z, shot.tz, u)
	)


func burn(e, p: Vector3, s: float, t: float, w, crowded: bool):
	var clock := 0.0 if w.reduced else t
	var seed: float = e.id * .386
	var compact: bool = w.reduced or w.rig.pixels * s < 32 or crowded
	var fade := smoothstep(.0, .41, e.burn.remaining)
	var flicker := .5 + .5 * sin(clock * 16. + seed)
	var base := p + Vector3.UP * .25 * s
	light.glow(base, s * (1.72 + .24 * flicker), 0xff390a, fade * .77)
	light.flat(p + Vector3.UP * .077, s * 1.51, s * 1.51, 0xff5012, .33 * fade, 1.)
	for j in 2 if compact else 5:
		var u := fposmod(clock * (1.22 + .13 * j) + seed + j * .32, 1.)
		var angle: float = e.yaw + j * 2.4 + .22 * sin(clock * 6. + seed)
		var foot := base + polar(angle, s * (.10 if not j else .25))
		var h := s * (.87 if j == 0 else .58) * (.96 + .14 * sin(TAU * u))
		pyro.flame(
			foot, s * (.59 if j == 0 else .39), h, fade * (.93 if j == 0 else .76), clock, seed + j * .57
		)
		if compact:
			continue
		var direction := polar(angle, u * s * .24, s * (.36 + .87 * u))
		var ember := foot + direction
		light.line(ember, ember + direction * .071, .018 * s, 0xffc53b, fade * (1. - u))
		light.glow(ember, .162 * s, 0xff6d0d, fade * (1. - u) * 1.21)
		if j % 2 == 0:
			var loft := base + polar(e.yaw, -.41 * s * u, s * (.44 + u * .98))
			pyro.smoke(
				loft, s * (.39 + .63 * u), 0x4c3b37, fade * sin(PI * u) * .57, u, seed + j, .24 * (1. - u)
			)


func shell(shot, w, t: float, subtick: float):
	var f := clampf(1. - (shot.remaining - subtick) / shot.duration, 0., 1.)
	var seed: float = shot.tz * 1.26 + shot.tx * .89
	var compact: bool = w.reduced or w.rig.pixels < 36.
	if shot.get("delayed"):
		var p := Vector3(shot.tx, .106, shot.tz)
		var r: float = shot.r
		energy.hoop(p, Vector3.UP, r * (1. - f * .86), 0xffab51, .85, .016, t * 5., 1.)
		energy.flash(p + Vector3.UP * .11, .84 + f, 0xff8c27, f, .19, .61)
		for j in 4 if compact else 9:
			var a := seed + j * 2.399 + f * 1.32
			var from := p + polar(a, r * (1. - f * .78) + .19, .12)
			var end := p + polar(a + .37, r * (1. - f * .9) * .51, .26)
			energy.ribbon(from, end, .077, 0xff7722, .93 * f, Shape.TRACER, Vector3(0., 0., 1.3))
		return
	var a := projectile(shot, f)
	var dir := (a - projectile(shot, f - .016)).normalized()
	var burning := bool(shot.get("burnDps", 0.))
	var heavy := bool(shot.get("penetration", 0.))
	var size := 1.23 if heavy else 1.
	var ink := 0xff5a12 if burning else 0xff9e37
	brass.emit(a, dir, Vector3(.132, .239, .132) * size, f * 13., 0x573726, .094)
	brass.emit(a + dir * .115 * size, dir, Vector3(.103, .075, .103) * size, 0., 0xffb74f, 1.)
	light.glow(a, .76 * size, ink, .86)
	energy.flash(a - dir * .16, .61, ink, .93, seed, .57)
	var count := 3 if compact else 10
	var last := a - dir * .079
	for j in count:
		var age := (j + 1.) / count
		var v := f - age * (.41 if burning else .29)
		if v <= 0.:
			break
		var point := projectile(shot, v)
		var width := .138 * (1. - age * .75) * size
		energy.ribbon(point, last, width * 2., ink, (1. - age) * 1.06, Shape.TRACER, Vector3(0., 0., 1.))
		if not compact:
			pyro.smoke(
				point + Vector3.UP * age * .121,
				.18 + .41 * age,
				0x9d8b76,
				.51 * (1. - age),
				age,
				seed + j * .1,
				.53
			)
			if burning:
				var spark := point + polar(j * 2.09, age * .29, .125 * age)
				light.glow(spark, .23, 0xff5c11, 1.21 * (1. - age))
				pyro.flame(point, .24 + age * .19, .41, .67 * (1. - age), t, seed + j)
		last = point


func gun(w, e, start: Vector3, p: Vector3, end: Vector3, a: float, f: float, rng):
	var piercing: bool = "rotor" in e.skills
	var rapid: bool = "pierce" in e.skills
	var golden: bool = "burst" in e.skills
	var critical: bool = e.get("critical", false)
	var color := 0xd180ff if critical else (0x7accff if piercing else (0xff9534 if golden else 0xffba5a))
	var fade := 1. - f
	var muzzle := pow(1. - minf(1., f * 3.24), 1.7)
	var flight := minf(1., (f + .056) * 5.1)
	var hit := minf(1., maxf(.0, f - .13) * 1.75)
	var dir := (end - start).normalized()
	var side := polar(a + PI * .5, 1.)
	var from := start + side * (.083 if e.round % 2 == 1 else -.083)
	var head := from.lerp(end, flight)
	var tail := from.lerp(end, clampf(f * 2.9 - .24, 0., 1.))
	var width := .197 if piercing else .156
	energy.ribbon(tail, head, width, color, fade * 1.06, Shape.TRACER, Vector3(0., 0., 1.04))
	energy.flash(from, .97, color, muzzle * 1.38, e.seed, .81)
	light.glow(from, .69, color, muzzle * .99)
	light.flat(Vector3(from.x, .107, from.z), 1.44, 1.44, color, muzzle * .34, 1.)
	if flight < 1.:
		light.glow(head, .36, color, 1.15)
		brass.emit(head, dir, Vector3(.046, .142, .046), a, 0xffb265, .89)
	if e.get("bounce") and f > .1:
		var other := Vector3(e.bounce[0], .209, e.bounce[1])
		var b := clampf((f - .1) * 4.2, 0., 1.)
		energy.ribbon(end, end.lerp(other, b), .112, 0x5dffbc, fade * .96, Shape.TRACER, Vector3(0., 0., .89))
		energy.flash(other, .71, 0x74ffda, fade * b, 1.15, .73)
		light.glow(other, .42, 0x44ffbb, fade * b)
	if hit > 0. and hit < 1.:
		energy.flash(end, .98 if critical else .58, color, 1. - hit, .81, .65)
		if critical:
			energy.flash(end, 1.18, 0xff96f4, 1. - hit, -.81, .42)
			energy.hoop(end, w.rig.eye, .18 + .19 * hit, color, 1. - hit, .036, hit * 8., 1.)
		if not w.reduced:
			impact.sparks(end - Vector3.UP * .18, .47, hit, rng, 5 if piercing else 3, color, .25)
	if w.reduced:
		return
	# Side port at the breech. Eject with a short ballistic arc and tumble.
	var speed: float = .49 + e.seed * .21
	var h := .708 * (1. - f) + f * (1. - f) * 1.24
	var port := p + side * (.27 + f * speed) + polar(a, .09 - f * .18, h + .05)
	var rot: float = e.seed * 8. + f * 11.
	var axis := polar(rot, cos(rot), sin(rot))
	brass.emit(
		port, axis, Vector3(.043, .112, .043) * (1. - smoothstep(.78, 1., f)), rot, 0xffbc53, muzzle * .41
	)
	if f < .51:
		pyro.smoke(
			from + dir * f * .64 + Vector3.UP * f * .57,
			.28 + .47 * f,
			0xba9d7a,
			fade * .36,
			f,
			e.seed,
			muzzle * .78
		)
		if rapid:
			energy.ribbon(from, from + dir * .31, .17, color, muzzle, Shape.TRACER, Vector3(.0, .0, 1.))
		if golden and e.round == 4:
			energy.hoop(from + dir * f, dir, .17 + .32 * f, 0xffbc51, muzzle, .04, .0, 1.)


func rail(w, e, start: Vector3, end: Vector3, a: float, f: float):
	var fade := 1. - f
	var pulse := 1. - smoothstep(.08, .64, f)
	var force := .63 * fade * fade + .37 * pulse
	var seed: float = e.seed * TAU
	var dir := (end - start).normalized()
	var wide: float = 1. if e.get("wide") else .0
	var optic: bool = "optic" in e.skills
	var color := 0xa471ff if not optic else 0xeb77ff
	var width := .61 + .41 * wide
	if e.get("fork"):
		for signum in [-1, 1]:
			var off: Vector3 = Vector3(e.fork[0], 0, e.fork[1]) * signum
			energy.ribbon(
				start + off, end + off, .52, 0x4dbeff, force * .83, Shape.RAIL, Vector3(f, seed + signum, .05)
			)
			energy.bolt(start, start + off, .26, 0x46baff, force * .74, f, seed)
			energy.flash(start + off, .91, 0xa1faff, force, .17, .61)
	energy.ribbon(start, end, width, color, force * 1.05, Shape.RAIL, Vector3(f, seed, wide))
	energy.flash(start, 2.06, color, pulse * .84, .21, .61)
	energy.flash(end, 1.37, color, force * .87, -.31, .72)
	light.glow(start, 1.17, color, force)
	if optic:
		energy.hoop(end, dir, .12 + .31 * f, 0xeb92ff, fade, .039, seed, 1.)
	if w.reduced:
		return
	var offset := polar(a + PI * .5, 1.)
	for j in 4 if "charger" in e.skills else 3:
		var u := clampf(f * 1.77 - j * .105, 0., 1.)
		var pos := start.lerp(end, u)
		var strength := sin(u * PI) * fade
		energy.hoop(
			pos,
			dir,
			.13 + u * .27 + .13 * wide,
			0x8bdeff if wide else 0xffacff,
			strength * .81,
			.021,
			seed + f * 8.,
			1.
		)
		light.glow(pos, .91, color, strength * .48)
	for mark in e.get("sparks", []):
		var spot := Vector3(mark.x, .34 * D.bugs[mark.type].size, mark.z)
		var ink := 0xffc069 if mark.armor else 0xbda2ff
		energy.flash(spot, .87, ink, pulse * .73, seed, .76)
		for j in 4 if mark.armor else 2:
			var q: Vector3 = (
				spot
				+ offset * sin(j * 4.4 + seed) * f * .57
				+ Vector3.UP * (.13 + f * (1. - f) * (.49 + j * .47))
			)
			light.line(q, q + offset * cos(j * 2.) * .057 + Vector3.UP * .077, .019, ink, fade)
	for k in 9:
		var q := start.lerp(end, (k + .39) / 9.)
		light.glow(Vector3(q.x, .084, q.z), .86, color, force * .34)


func discharge(w, e, p: Vector3, f: float, rng):
	var a := atan2(e.tx - p.x, e.tz - p.z)
	var extent: float = 1. + D.curve(e.get("level", 1)).steps * .0075
	var y: float = .52 + {"gun": .188, "rail": .346}.get(e.type, .555) * extent
	var reach: float = {
		"gun": .915 if "rotor" in e.get("skills", []) else .642, "mortar": .356, "arc": .0, "rail": .82
	}[e.type]
	var start := p + polar(a, reach * extent, y)
	var end := Vector3(e.tx, .246, e.tz)
	match e.type:
		"arc":
			electric.discharge(w, e, start, f)
		"gun":
			gun(w, e, start, p, end, a, f, rng)
		"rail":
			rail(w, e, start, end, a, f)
		"mortar":
			var dir := polar(a, .71, .76).normalized()
			var fade := 1. - f
			var flash := 1. - smoothstep(.0, .39, f)
			var ink := 0xff5e1a if "stasis" in e.skills else 0xffad42
			energy.flash(start, 1.69, ink, flash * 1.49, .16, .68)
			light.glow(start, 1.37, ink, flash * 1.22)
			pyro.smoke(start + dir * f * .94, .52 + f * 1.03, 0xb6a999, fade * .82, f, e.seed, flash)
			if not w.reduced:
				energy.hoop(start + dir * f * .84, dir, .12 + .36 * f, ink, fade * .73, .041, .0, .65)
				for j in 5:
					var at := start + dir * (f * (.35 + .21 * j)) + polar(j * 2.399, f * .41)
					light.line(at, at + dir * .084, .021, ink, fade * .82)
