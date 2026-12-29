## Ice and sea effects share the authored light, vapor and mesh pools.
## Positions depend on simulation time, including the bow wave and shell plates.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const DURATIONS := {"siren": .62, "glaciate": .81, "iceBreak": .73, "melt": .81, "splash": .97}
const BLUE := 0x56ccff
const RIME := 0xc7f6ff
const FROST := 0x869aff
var light
var vapor
var energy
var shards
var solids


func _init(fx):
	light = fx.light
	vapor = fx.pyro
	energy = fx.plasma
	shards = fx.shards
	solids = fx.departures


static func polar(a: float, r: float, h: float) -> Vector3:
	return Vector3(sin(a) * r, h, cos(a) * r)


func status(e, p: Vector3, size: float, t: float, swimming: bool, reduced: bool):
	if reduced:
		t = 0.
	if swimming and not reduced:
		# Two short, broken foam streaks taper behind rather than encircling it.
		var front := p + polar(e.yaw, size * .29, -.04)
		for side in [-1, 1]:
			var a: float = e.yaw + 2.36 * side
			var v := polar(a, size * .81, 0.)
			var f := fmod(t * 1.58 + e.id * .671, 1.)
			var dst := front + v * (.54 + .44 * f)
			light.line(front + v * .11, dst, size * .033, RIME, .40 * (1. - f))
			light.glow(dst, .17 * size, RIME, .35 * (1. - f))
	if swimming and e.type != "leviathan":
		return
	if e.has("frozen"):
		var strength := smoothstep(0., .23, float(e.frozen))
		for j in 6:
			var a := j * PI / 3.0
			var h := (.41 + .23 * float(j % 2)) * size * strength
			shards.emit(
				p + polar(a, size * .29, h * .45),
				polar(a, .22, 1.),
				Vector3(size * .129, h, size * .115),
				a,
				BLUE if j % 2 else RIME,
				.16
			)
	elif e.has("chill") and not swimming:
		var hue := RIME if e.has("deepChill") else BLUE
		energy.hoop(
			p + Vector3.UP * .093,
			Vector3.UP,
			size * .36,
			hue,
			.76 * minf(e.chill * 4., 1.),
			.077,
			t * 2.1,
			.57
		)
	if e.type == "siren" and e.get("pulseIn", 10.) < 1.15:
		energy.hoop(
			p + Vector3.UP * .067, Vector3.UP, D.bugs.siren.pulse.radius, FROST, .78, .036, -t * 1.4, .26
		)
	if e.type != "leviathan":
		return
	var powered: bool = e.has("shellHP")
	var y := -.016 if swimming else .081
	energy.hoop(p + Vector3.UP * y, Vector3.UP, 1.43, BLUE if powered else 0xff6941, .92, .028, t * .43, .21)
	if powered:
		# A segmented ice mantle is separate from the health indicator.
		var amount := clampf(float(e.shellHP) / (e.max * D.rules.shellRatio), 0., 1.)
		var n := ceili(9. * amount)
		for j in n:
			var a: float = e.yaw + j * TAU / 9. + .084 * sin(.8 * t)
			var h := .55 + .082 * sin(1.91 * t + j)
			var q := p + polar(a, 1.16, h + y)
			shards.emit(q, polar(a, .24, 1.), Vector3(.201, .69, .145), a, RIME if j % 2 else BLUE, .26)
			light.line(q + polar(a, .066, .336), q + polar(a, -.058, -.31), .021, RIME, .68)
		energy.hoop(p + Vector3.UP * (y + .39), Vector3.UP, 1.22, RIME, .67, .028, -.97 * t, .21)
	elif e.has("iceLock"):
		energy.hoop(p + Vector3.UP * (y + .17), Vector3.UP, 1.08, RIME, .8, .06, t * 1.2, .47)


func burst(p: Vector3, center: float, r: float, f: float, rng, count: int, color: int, plume: float):
	# Chipped plates decelerate outwards while gravity pulls them back.
	for j in count:
		var a: float = (j + rng.next() * .8) * TAU / count
		var u: float = clampf(f * (1. + .32 * rng.next()), 0., 1.)
		var flight: float = u * (1. - u)
		var width: float = .041 + rng.next() * .071
		var magnitude: float = (.42 + .52 * rng.next()) * r
		var h: float = center * (1. - u * u) + flight * plume * (1.1 + 2.6 * rng.next())
		var pos := p + polar(a, magnitude * (2. - u) * u, h + .028)
		var axis := polar(a, 1., cos(7. * u + a))
		var spin: float = u * (5. + rng.next() * 7.)
		if u >= 1.:
			continue
		var dim := width * (1. - smoothstep(.53, 1., u))
		shards.emit(pos, axis, Vector3(.83, 1.95, .52) * dim, spin, RIME if j % 3 == 0 else color, .17)
		if j % 2 == 0:
			light.line(pos, pos - axis * (.13 * (1. - u)), .017, RIME, .93 * (1. - u))
		if j % 4 == 0:
			vapor.smoke(
				p + polar(a, r * .72 * u, .103 + .26 * u), .36 + .49 * u, color, .41 * sin(PI * u), u, a
			)


func discharge(w, e, origin: Vector3, f: float, rng, busy: bool):
	if not w.rig.on_screen(origin.x, origin.z, 4.):
		return
	var center := Vector3(e.tx, .0, e.tz)
	var hue := FROST if e.freeze else BLUE
	var tiny: bool = w.reduced or busy
	if e.crystal:
		var top := origin + Vector3.UP * 1.357
		energy.flash(top, 1.35, RIME, .81 * (1. - f), .31)
		burst(center, 1.39, e.r * .75, f, rng, 7 if tiny else 21, hue, .59)
	else:
		var flight := .46 if e.hail else .19
		if f < flight:
			var u := f / flight
			var forward := origin.direction_to(center)
			var muzzle := origin + Vector3.UP * .771 + forward * .34
			var end := center + Vector3.UP * .176
			var pos := muzzle.lerp(end, u)
			if e.hail:
				pos.y += u * (1. - u) * 3.4
				solids.add("hailstone", pos, u * 4.23, 1.04, u * 2.2)
				energy.hoop(pos, Vector3.UP, .257, RIME, .75, .079, u * 4.)
			else:
				light.line(pos, muzzle.lerp(end, maxf(u - .49, 0.)), .058, RIME, .92)
				light.line(pos, muzzle, .084, BLUE, .37)
			light.glow(pos, .74 if e.hail else .36, BLUE, .72)
			return
		f = (f - flight) / (1. - flight)
		burst(
			center,
			.186,
			e.r * 1.05,
			f,
			rng,
			5 if tiny else (16 if e.hail else 8),
			hue,
			.86 if e.hail else .48
		)
	var front := 1. - (1. - f) * (1. - f) * (1. - f)
	var strength := 1. - smoothstep(.26, 1., f)
	energy.hoop(
		center + Vector3.UP * .102,
		Vector3.UP,
		e.r * front,
		hue,
		strength,
		.044 if e.crystal else .091,
		e.seed * 4.,
		.17
	)
	light.glow(center + Vector3.UP * .19, minf(e.r * 1.73, 1.26), hue, .51 * (1. - f))
	if e.freeze or e.crystal:
		for j in 6:
			var a: float = j * PI / 3. + e.seed
			var q := center + polar(a, e.r * front, .092)
			var m := center.lerp(q, .63)
			light.line(m, q, .026, RIME, .86 * strength)
			for s in [-1, 1]:
				light.line(m, m + polar(a + s * .86, e.r * front * .17, .0), .018, hue, .92 * strength)


func react(w, e, p: Vector3, f: float, rng, busy: bool):
	var tiny: bool = busy or w.reduced
	var fade := 1. - smoothstep(.28, 1., f)
	match e.kind:
		"melt":
			if not w.current.seen[e.i]:
				return
			var onset: float = .26 * e.seed
			if f < onset:
				return
			var u := clampf((f - onset) / (1. - onset), 0., 1.)
			# Flat slabs bob and split into smaller chips as the surface gives way.
			for j in 2 if tiny else 4:
				var angle: float = (j + rng.next()) * TAU / 4.
				var r: float = rng.next() * .29 + .27 * u
				var height: float = -.055 + sin(PI * u) * (.08 + rng.next() * .14) - .13 * u * u
				var moment: float = .19 + .25 * rng.next()
				var size: float = (.33 + rng.next() * .38) * (1. - smoothstep(moment, 1., u))
				if size > .029:
					var pos := p + polar(angle, r, height)
					solids.add("floe" + str(j), pos, angle + u * .38, size, u * .54, u * .28)
			vapor.smoke(p + Vector3.UP * .08, .84, 0x91cbdf, .21 * sin(PI * u), u, e.seed)
		"splash":
			if not w.current.seen[e.i]:
				return
			var u := clampf((f - .17) / .83, .0, 1.)
			var pressure := sin(PI * u)
			var radius := .32 + .52 * (2. - u) * u
			for j in 6 if tiny else 13:
				var angle: float = (j + rng.next() * .47) * .483
				var strength: float = .17 + .43 * rng.next()
				var pos := p + polar(angle, radius * .81, pressure * strength - .015)
				light.line(pos, pos + polar(angle, .038, -pressure * .118), .022, RIME, pressure)
				if j % 3 == 0:
					vapor.smoke(pos, .36 + .16 * u, 0x94d6e6, .48 * pressure, u, j * e.seed)
			energy.hoop(p, Vector3.UP, radius, RIME, .47 * pressure, .049, e.seed + u, .53)
		"glaciate":
			for j in 3:
				var u := clampf(1.31 * f - .14 * j, .0, 1.)
				energy.hoop(
					p + Vector3.UP * (.03 + u * 1.34),
					Vector3.UP,
					e.r * (.88 + .27 * sin(u * PI)),
					RIME,
					.78 * sin(PI * u),
					.048,
					4. * u,
					.13
				)
		"iceBreak":
			burst(p, .83, e.r * 1.13, f, rng, 10 if tiny else 26, BLUE, 1.06)
			energy.flash(p + Vector3.UP * .65, 2.74, RIME, .97 * fade, .43)
			energy.hoop(
				p + Vector3.UP * .107, Vector3.UP, 1.11 + f * .93, BLUE, fade, .041, e.seed - f * .8, .38
			)
		"siren":
			burst(p, .27, e.r, f, rng, 7 if tiny else 15, FROST, .89)
			energy.hoop(
				p + Vector3.UP * .102,
				Vector3.UP,
				e.r * (1. - (1. - f) * (1. - f)),
				FROST,
				.96 * fade,
				.054,
				e.seed + f * .5,
				.197
			)
