## One authored surface layer for all ground imprints. Debris, light and
## depth-tested vapor reuse the battlefield pools. No per-hit nodes or timers.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const DURATIONS := {"aftershock": .43, "shatter": .29, "tunnel": .69}
const SLAM := .61
var faults
var departures
var light
var plasma
var pyro
var shards


func _init(fx):
	faults = fx.faults
	departures = fx.departures
	light = fx.light
	plasma = fx.plasma
	pyro = fx.pyro
	shards = fx.shards


static func radial(angle: float, radius: float, height: float) -> Vector3:
	return Vector3(sin(angle) * radius, height, cos(angle) * radius)


func imprint(p: Vector3, r: float, color: int, alpha: float, mode: int, phase: Vector3):
	faults.stamp(
		p + Vector3.UP * .059, Vector3.RIGHT * (2 * r), Vector3.BACK * (2 * r), color, alpha, mode, phase
	)


func slam(w, e, p: Vector3, f: float, rng, busy: bool):
	if not w.rig.on_screen(p.x, p.z, e.r + .5):
		return
	var echo: bool = e.kind == "aftershock"
	var color := 0x8be4ff if echo else (0xff8642 if e.ignite else 0xffc470)
	var front := 1. - pow(1. - minf(1., f * 1.39), 2.)
	var rim: float = e.r * front
	var fade := 1. - smoothstep(.36, 1., f)
	var strength := (.62 if echo else .9) * fade * (.78 if w.reduced else 1.)
	var seed: float = p.x * .57 + p.z * 1.31
	imprint(p, e.r, color, strength * maxf(.5, e.exposure), int(echo), Vector3(f, seed, 0))
	if f < .52:
		light.glow(p + Vector3.UP * .24, 1.81, color, .55 * (1. - f / .52))
		plasma.hoop(p + Vector3.UP * .153, Vector3.UP, .46 + f * 1.51, color, .63 * fade, .046, seed, .78)
	if e.get("spray"):
		spray(p, e.spray, f, busy or w.reduced)
	if w.reduced or f > .86:
		return
	var count := 8 if busy or echo else 20
	for j in count:
		var a: float = (j + rng.next() * .88) * TAU / count
		var phase: float = clampf(f * 1.66 - rng.next() * .33, 0., 1.)
		var size: float = .085 + rng.next() * .083
		var distance: float = .48 + phase * (.53 + rng.next() * (e.r - 1.15))
		var height: float = phase * (1. - phase) * (1.22 + 1.77 * rng.next())
		var dust: float = .37 + (.58 + f * .39) * rng.next()
		var speed: float = rng.next() * 8. + 7.
		var point := p + radial(a, distance, .06 + height)
		if phase > 0. and phase < 1. and not echo:
			shards.emit(
				point,
				radial(a + phase * 4., .88, .51),
				Vector3(.7, 1., .58) * size * (1. - phase),
				phase * speed,
				0x6d645a if j % 2 else 0x4c5052,
				.03
			)
		if not echo and rim > .44:
			pyro.smoke(
				p + radial(a, rim * .91, .13 + f * .41),
				dust,
				0xb1987e,
				.51 * fade * sin(PI * minf(1., 1.38 * f)),
				f,
				e.seed * 7. + j
			)
		if j % 2 == 0:
			light.line(
				point, point - radial(a, .12, .098 * (1. - phase * 2.)), .021, color, sin(phase * PI) * .82
			)


func spray(p: Vector3, targets, f: float, busy: bool):
	if f > .72:
		return
	var count = targets.size()
	var strength := clampf(3.4 / maxf(count, 1.), .42, .92)
	var n := 3 if busy or count > 9 else 7
	for j in count:
		var dest := Vector3(targets[j][0], .34, targets[j][1])
		var start := p + Vector3(0., .96, .422 * signf(dest.z - p.z))
		var a := clampf(f * 2.65 - (j % 4) * .041, 0., 1.)
		var previous = start
		for k in n + 1:
			var u := clampf(a - .32 + .32 * k / n, 0., 1.)
			var point := start.lerp(dest, u) + Vector3.UP * 2.13 * u * (1. - u)
			if k > 0:
				light.line(
					previous,
					point,
					.024 + .013 * k / n,
					0xa3f933,
					strength * (.33 + .67 * k / n) * (1. - smoothstep(.36, .57, f))
				)
			previous = point
		light.glow(previous, .223, 0xcfff42, strength * (1. - smoothstep(.39, .71, f)))
		if a >= 1.:
			var spray_age := clampf((f - .37) * 3.2, 0., 1.)
			plasma.hoop(
				dest, Vector3.UP, .07 + .32 * spray_age, 0xb1ff44, .56 * (1. - spray_age), .062, float(j), .55
			)
			if not busy:
				for k in 4:
					var drop := dest + radial(k * 2.4 + j, .36 * spray_age, .33 * sin(PI * spray_age))
					light.glow(drop, .081, 0xcdff57, 1. - spray_age)


func ground(w, g, clock: float):
	for patch in g.quakes:
		if patch.kind != "magma" or not w.rig.on_screen(patch.x, patch.z, patch.r + .5):
			continue
		var p := Vector3(patch.x, 0., patch.z)
		var seed: float = patch.x * .57 + patch.z * 1.31
		var age: float = D.effects.magma.duration - patch.remaining
		var heat := (.32 + .68 * smoothstep(.0, .39, age)) * smoothstep(0., .35, patch.remaining)
		var t := 0. if w.reduced else clock
		imprint(p, patch.r, 0xff5424, heat, 2, Vector3(age, seed, t))
		var count := 6 if w.reduced or g.quakes.size() > 5 else 13
		for k in count:
			var phase := fposmod(.31 * k + seed + t * .71, 1.)
			var r: float = patch.r * (.24 + .63 * fposmod(k * .737 + seed, 1.))
			var start := p + radial(seed + k * 2.39996, r, .071)
			var energy := (1. - .61 * phase) * heat
			pyro.flame(start, .36 + .15 * phase, .39 + .24 * phase, .86 * energy, t * .77, seed + k)
			light.flat(start, .91, .88, 0xff4d0a, .29 * energy, 1)
			if not w.reduced:
				var ember := start + radial(seed + k, .17 * phase, phase * .65)
				light.line(ember, ember + Vector3.UP * .034, .017, 0xff9d39, heat * sin(phase * PI))


func status(e, p: Vector3, s: float, t: float, reduced: bool):
	if e.get("stun", 0.) > 0.:
		var a: float = .6 if reduced else t * 5. + e.id
		var head := p + Vector3.UP * .87 * s
		plasma.hoop(head, Vector3.UP, .197 * s, 0xffbc42, .49, .045, a, .88)
		for j in 3:
			var point := head + radial(a + j * TAU / 3., s * .20, .027)
			plasma.flash(point, .175 * s, 0xffe282, .96, a + j)
	if e.get("quantum", 0.) > 0.:
		var q: float = 0. if reduced else t * 2.6 + e.id
		plasma.hoop(
			p + Vector3.UP * .101, Vector3.UP, .32 * s, 0x6bbdff, .39 * minf(1., e.quantum * 2.), .049, q, 1.
		)
	if e.get("acid", false):
		# Small vents under the shell, distinct from magnetic armor breaks.
		var f := .5 if reduced else fposmod(t * 1.39 + e.id * .66, 1.)
		var spot := p + radial(e.yaw - .9, .23 * s, (.52 + .21 * f) * s)
		light.glow(spot, .29 * s, 0x99e53c, .63 * sin(f * PI))


func shatter(e, p: Vector3, f: float, rng, busy: bool):
	var size: float = D.bugs[e.type].size
	var fade := 1. - smoothstep(.23, 1., f)
	var push := 1. - (1. - f) ** 3
	var center := p + Vector3.UP * (.31 + .32 * f) * size
	pyro.smoke(center, (.8 + .74 * push) * size, 0x110e1a, 1.77 * fade, f, e.seed)
	for j in 6 if busy else 14:
		var theta: float = rng.next() * TAU
		var extent: float = (.29 + rng.next() * .45) * size
		var lift: float = (.9 * rng.next() - .18) * size
		var offset := radial(theta, extent, lift)
		var b := center + offset * push
		if j % 2 == 0:
			pyro.smoke(b, (.33 + f * .69) * size, 0x251222 if j % 4 else 0x0d0a11, 1.28 * fade, f, e.seed + j)
		if f < .79:
			shards.emit(b, offset, Vector3(.048, .148, .054) * size * fade, theta + f * 4., 0x1f101a, .0)


func portal(p: Vector3, size: float, phase: float, rising: bool, seed: float, busy: bool, reduced: bool):
	if phase < .0 or phase >= 1.:
		return
	var direction := 1. if rising else -1.
	var axis := phase if rising else 1. - phase
	var appear := sin(PI * phase)
	var radius := (.35 + .072 * appear) * size
	var color := 0x79edff if rising else 0x729eff
	var height: float = (.08 + axis * 1.19) * size
	var offset := Vector3.UP * height
	plasma.hoop(
		p + Vector3.UP * .088,
		Vector3.UP,
		radius * 1.13,
		color,
		.55 * appear,
		.038,
		seed + phase * 6. * direction,
		.84
	)
	plasma.hoop(p + offset, Vector3.UP, radius, color, .69 * appear, .056, seed - phase * 7. * direction, .93)
	light.glow(p + offset, 1.17 * size, color, .46 * appear)
	if reduced:
		return
	var count := 4 if busy else 11
	for k in count:
		var angle := seed + k * 2.4
		var length := .087 + .34 * fposmod(k * .263 + seed, 1.)
		var local := clampf(axis * 1.44 - fposmod(k * .381 + seed, 1.) * .41, 0., 1.)
		var top := p + radial(angle, radius * (.66 + .36 * fposmod(k * .77, 1.)), (.11 + local * 1.47) * size)
		var ink := color if k % 3 else 0xb2fbff
		light.line(top, top - Vector3.UP * (direction * length * size), .018 * size, ink, .73 * appear)
		light.sprite(top, .054 * size, .063 * size, ink, appear, 0.)
	if not busy:
		# Two luminous chevrons that point in the direction of travel.
		for signum in [-1., 1.]:
			var tip: Vector3 = p + offset + light.eye * radius
			light.line(
				tip,
				tip + light.right * signum * .126 * size - Vector3.UP * direction * .105 * size,
				.032 * size,
				0xa7f6ff,
				appear
			)


func tunnel(w, e, f: float, busy: bool):
	var places := {}
	var crowded: bool = busy or e.paths.size() > 12
	for j in e.paths.size():
		var pair = e.paths[j]
		var size: float = D.bugs[pair.type].size
		for end in 2:
			var point = pair.departure if end == 0 else pair.arrival
			if point == null or not w.rig.on_screen(point.x, point.y, 2.):
				continue
			var p := Vector3(point.x, 0., point.y)
			if end == 0 and not w.reduced and f < .48:
				var age := f / .48
				var pivot := p + Vector3.UP * (.025 + age * age * .44 * size)
				for part in ["bug-", "leg-1", "leg1"]:
					departures.add(
						part + pair.type, pivot, pair.yaw, size, 0., 0., Color(1., 1., 1., 1. - age)
					)
			var mark := Vector3i(roundi(p.x * 2.), end, roundi(p.z * 2.))
			if places.has(mark):
				continue
			places[mark] = true
			var t := (f - .38) / .62 if end else f / .55
			portal(p, clampf(size, .71, 1.86), t, end == 0, j * .614, crowded, w.reduced)
