## Camera-independent trajectories come from each event's persistent seed.
## At high density retain the origin, leading edge and damage colour of a hit.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Shape := preload("res://render/plasma_layer.gd").Shape
var light
var energy
var pyro
var fragments


func _init(lamps, plasma, fire, debris):
	light = lamps
	energy = plasma
	pyro = fire
	fragments = debris


static func radial(a: float, r: float, h := 0.) -> Vector3:
	return Vector3(sin(a) * r, h, cos(a) * r)


static func duration(e) -> float:
	if e.kind == "kill":
		return 1.54 if D.boss(e.type) else (.83 if D.elite(e.type) else .37)
	if e.kind == "shock":
		return 1.04
	if e.kind != "blast":
		return 1.11 if e.kind == "demolish" else .82
	match e.get("source", ""):
		"grenade":
			return .37
		"orbital":
			return 1.32
		"echo":
			return .78
		"cluster":
			return .61
		"relay":
			return .56
		"nova", "impact", "surge":
			return .76
	return 1.42 if e.get("burning") else 1.06


func spall(p: Vector3, r: float, seed: float, f: float, rng, n: int, ink: int, hot: bool):
	for k in n:
		var a: float = seed + k * 2.39996 + rng.next() * .28
		var radius: float = (.33 + rng.next() * .8) * r
		var apex: float = (.12 + rng.next() * .41) * r
		var size: float = clampf((.017 + rng.next() * .047) * r, .024, .128)
		var rate: float = 1.08 + rng.next() * .68
		var u := minf(1., f * rate)
		if u >= 1.:
			continue
		var dist := radius * (1. - pow(1. - u, 1.72))
		var pos := p + radial(a, dist, .133 + 4. * u * (1. - u) * apex)
		var yaw := a + u * rate * 5.
		var axis := radial(yaw, cos(yaw), sin(yaw))
		var extent := Vector3(.79, 1.36, .67) * size * (1. - smoothstep(.61, 1., u))
		fragments.emit(pos, axis, extent, a + u * 15., ink, (1. - u) * .88 if hot else .03)


func sparks(p: Vector3, r: float, f: float, rng, n: int, ink: int, height: float):
	for k in n:
		var a: float = rng.next() * TAU
		var d: float = r * (.49 + rng.next() * .67)
		var h: float = height * (.19 + .75 * rng.next())
		var pace: float = 1.03 + rng.next() * .72
		var width: float = .012 + rng.next() * .023
		var u := minf(1., f * pace)
		if u >= 1.:
			continue
		var v := maxf(0., u - .091)
		var head := p + radial(a, d * u * (1.64 - .64 * u), .115 + .21 * (1. - u) + 4. * h * u * (1. - u))
		var tail := p + radial(a, d * v * (1.64 - .64 * v), .115 + .21 * (1. - v) + 4. * h * v * (1. - v))
		var fade := 1. - u * u
		light.line(tail, head, width, ink, 1.16 * fade)
		if k % 3 == 0:
			light.glow(head, .181, ink, fade)


func thermal(p: Vector3, e, r: float, f: float, rng, compact: bool):
	var burning: bool = e.get("burning", false)
	var hot: bool = burning or e.get("penetrating", false)
	var small: bool = e.get("source") in ["grenade", "cluster"]
	var flare := minf(1., f * 3.9)
	var fade := 1. - f
	var flash := pow(1. - flare, 2.) * (.32 if small else .78)
	var spread := 1. - pow(1. - minf(1., f * 1.9 + .074), 3.)
	var seed: float = e.seed * 33.
	var center := p + Vector3.UP * .081
	var ember := 0xff4a0c if burning else (0xff7725 if hot else 0xff963a)
	var hot_spot := p + Vector3.UP * .38
	var front := minf(1., f * 2.2)
	var lift := minf(r, 2.17)
	pyro.soot(center, r * .98, fade * .84, f, seed, fade * (1.47 if burning else .69))
	light.flat(
		center, r * 2.9, r * 2.9, ember, fade * fade * (.37 if burning else .28) * (.52 if small else 1.), 1
	)
	if front < 1.:
		energy.ground(
			center + Vector3.UP * .036,
			r * 1.067,
			ember,
			(.43 if small else .73) * (1. - front),
			Shape.PULSE,
			Vector3(front, seed, .71)
		)
		energy.flash(hot_spot, r * 3.1, 0xffbd68, flash * 1.91, seed * .023, .39)
		light.flat(center, r * 2.31, r * 2.31, ember, flash * .52, 1.)
	var size := r * (.39 + .98 * spread)
	var heat := (1. - smoothstep(.033, .56 if burning else .41, f)) * (.78 if small else .96)
	pyro.cloud(p + Vector3.UP * (.28 + lift * f * .86), size, size * 1.1, 0x494046, .95 * fade, f, seed, heat)
	if not small:
		energy.flash(hot_spot, r * 2.2, 0xffeb9d, flash * 1.13, 1.87, .39)
	if f < .92:
		sparks(p, r * 1.14, f * 1.09, rng, 5 if compact else (9 if small else 23), 0xffbc45, lift * .84)
		if not compact and not small:
			spall(p, r, seed, f, rng, 13, 0x412c26, true)
	if compact:
		return
	for k in 4 if small else 8:
		var a := k * 2.4 + seed
		var reach := spread * r * (.31 + .23 * sin(a * .71))
		var width := size * (.44 + .13 * sin(seed + a * 3.))
		var height := .162 + lift * (.069 + f * (.47 + .31 * sin(a * 1.64)))
		var q := p + radial(a, reach, height)
		var intensity := heat * (.91 + .31 * cos(a * 1.56))
		pyro.cloud(q, width, width * (.87 + .34 * f), 0x5b4740, .8 * fade, f, seed + k * .71, intensity)
		if not small and k % 2 == 0:
			var roll := p + radial(a, r * spread * .775, .106 + f * .26)
			pyro.smoke(roll, r * (.42 + f * .55), 0x988073, .61 * fade, f, seed + a * 13., heat * .55)
		if burning and f < .76:
			var ground := p + radial(a, reach * 1.18, .083)
			var tail := 1. - smoothstep(.29, .76, f)
			pyro.flame(
				ground, lift * .46, lift * (.39 + .14 * cos(a + 8. * f)) * tail, tail * .94, e.age, seed + a
			)
			light.glow(ground + Vector3.UP * .18, lift * .72, 0xff4809, .43 * tail)
	if not small:
		for k in 5:
			var a := k * 2.4 + seed
			var d := (1. - pow(1. - f, 2.)) * (1. + .2 * cos(a))
			var q := p + radial(a, r * d * .76, .25 + lift * d * (.33 + .36 * absf(cos(a))))
			var strength := sin(PI * f) * .61
			pyro.smoke(q, .4 + lift * (.29 + .51 * f), 0x5b5351, strength, f, seed + k * 7., .48 * heat)


func orbital(p: Vector3, r: float, f: float, seed: float, compact: bool):
	var pulse := smoothstep(.0, .09, f)
	var beam := 1. - smoothstep(.12, .63, f)
	var collapse := 1. - smoothstep(.04, .51, f)
	var cyan := 0x54dfff
	var point := p + Vector3.UP * .117
	pyro.soot(point, r, 1. - f, f, seed, .37)
	energy.ground(point, r * 1.07, cyan, .76 * (1. - f), Shape.PULSE, Vector3(f, seed, .7))
	energy.ground(point, r * 1.16, 0x267fff, .58 * (1. - f), Shape.ION, Vector3(f, seed, 0.))
	if beam <= .0:
		return
	var top := p + Vector3.UP * 18.
	energy.ribbon(point, top, 1.24 * beam, 0x44b1ff, beam * .96, Shape.RAIL, Vector3(f * 1.9, seed, 1.0))
	light.line(point, top, .107 * beam, 0xeaffff, beam * 1.21)
	light.flat(point, r * 2., r * 2., cyan, collapse * .49, 1.)
	energy.flash(point + Vector3.UP * .39, r * 2.1, 0x68e5ff, .83 * collapse, .083, .29)
	if compact:
		return
	for k in 6:
		var a := seed + k * TAU / 6. + f * 1.5
		var upper := p + radial(a, 1.42 * beam, 9.5)
		var contact := p + radial(a, .56 * pulse, .16)
		energy.bolt(contact, upper, .91, 0x39aaff, .41 * beam, f * 1.2, seed + k)
		var y := fmod(f * 9. + k * 1.26, 5.8)
		energy.hoop(p + Vector3.UP * y, Vector3.UP, (.48 + y * .06) * beam, cyan, .53 * beam, .026, a, 1.)
		var base := p + radial(a, (.9 - collapse * .81) * r, .19 + f * .39)
		pyro.smoke(base, .56 + r * .62, 0x7fabbb, .67 * pulse * beam, f, a, .04)


func electric(p: Vector3, e, r: float, f: float, rng, compact: bool):
	var point := p + Vector3.UP * .122
	var source = e.get("source", "")
	var relay: bool = e.get("relay", false)
	var violet: bool = source == "impact"
	var surge: bool = source == "surge"
	var ink := 0xb476ff if violet else (0x57bdff if relay else 0x35deff)
	var seed: float = e.seed * 17.
	var fade := 1. - f
	var size := minf(r, 1.89)
	energy.ground(
		point,
		r * 1.07,
		ink,
		fade * (.72 if relay else .68),
		Shape.PULSE,
		Vector3(f, seed, 0. if relay else .72)
	)
	light.flat(point, r * 2.1, r * 2.1, ink, fade * fade * .23, 1)
	light.glow(p + Vector3.UP * .53, size * .97, ink, .25 * fade * fade)
	energy.flash(p + Vector3.UP * .39, size * 1.62, ink, .52 * fade * fade, seed, .57)
	if violet:
		energy.ground(point, r * 1.05, ink, fade * .56, Shape.DISTORTION, Vector3(f, seed, 1.))
		energy.hoop(
			point + Vector3.UP * .49,
			Vector3(.36, .81, .24),
			r * (1. - f) * .79,
			0x96abff,
			fade,
			.026,
			-f * 7.,
			1.
		)
	elif not relay:
		energy.ground(
			point, r * 1.027, 0xffad42 if surge else ink, fade * .44, Shape.ION, Vector3(f, seed, 1.)
		)
	if compact:
		return
	if relay:
		energy.hoop(
			point + Vector3.UP * f * .48,
			Vector3.UP,
			r * (1. - fade * fade) * .81,
			0x9893ff,
			fade * .78,
			.019,
			f * 6.,
			1.
		)
		for k in 6:
			var q := point + radial(seed + k * TAU / 6., r * (1. - fade * fade))
			energy.ribbon(
				q, q + Vector3.UP * (.46 * fade), .079, 0x83dcff, fade, Shape.TRACER, Vector3(0., 0., 1.)
			)
	else:
		for k in 6:
			var a := seed + k * TAU / 6.
			var start := point + radial(a, r * (1. - fade * fade) * .52, .085)
			var end := point + radial(a + .55, r * (1. - fade * fade), .27 * fade)
			energy.bolt(start, end, .45, ink, fade * .61, f * .78, seed + k, .81)
		sparks(p, r, f, rng, 14, 0xabfaff, size * .53)


func quake(p: Vector3, e, f: float, rng, compact: bool):
	var fade := 1. - f
	var seed: float = e.seed * 19.
	var heavy: bool = e.heavy
	var r: float = e.r
	var radius := r * (1. - fade * fade * fade)
	var extent := 1.39 if heavy else 1.
	var point := p + Vector3.UP * .125
	energy.ground(point, r * 1.08, 0xffb551, fade * 1.33, Shape.PULSE, Vector3(f, seed, 1.54))
	energy.ground(point, r * .97, 0xff6836, fade * .79, Shape.ION, Vector3(f, seed + 1., .0))
	light.flat(point, r * 2., r * 2., 0xff9a46, .46 * fade * fade, 1.)
	spall(p, r, seed, f, rng, 4 if compact else 22, 0x86573a, false)
	for j in 5 if compact else 16:
		var a := j * 2.4 + seed
		var q := p + radial(a, radius * (.82 + .15 * cos(a * 2.)), .11 + f * fade * 1.61 * extent)
		var width := (.71 + .82 * absf(sin(a))) * extent
		pyro.smoke(q, width, 0xd49357 if j % 3 else 0xffce91, fade * .89, f, seed + j, .32 * fade)


func detonate(w, e, p: Vector3, f: float, rng, busy: bool):
	var compact: bool = w.reduced or w.rig.pixels < 32 or busy
	var seed: float = e.seed * 19.
	var boss := D.boss(e.get("type", ""))
	var small: bool = e.kind == "kill" and not boss and not D.elite(e.type)
	var r: float = e.get("r", 3. if boss else (.48 if small else 1.37))
	if e.kind == "shock":
		quake(p, e, f, rng, compact)
	elif e.kind == "destroyed":
		var fade := 1. - f
		var at := p + Vector3.UP * (.66 if e.mounted else .26)
		light.glow(at, .76, 0xff8c3a, fade * fade * .93)
		pyro.cloud(at + Vector3.UP * f * .28, .31 + f * .46, .38 + f * .5,
			0x504641, .7 * fade, f, seed, .6 * fade * fade)
		if not compact:
			sparks(at, .41, f, rng, 7, 0xffb447, .34)
	elif e.get("orbital"):
		orbital(p, r, f, seed, compact)
		if not compact:
			sparks(p, r, f, rng, 30, 0x9ceaff, 1.63)
	elif e.get("plasma"):
		electric(p, e, r, f, rng, compact)
	elif small:
		var fade := 1. - f
		light.glow(p + Vector3.UP * .26, 1.13, 0xff7025, fade * fade * .72)
		pyro.cloud(
			p + Vector3.UP * (.24 + f * .26),
			.58 + f * .53,
			.54 + f * .49,
			0x663c31,
			.92 * fade,
			f,
			seed,
			fade * fade
		)
		if not compact:
			sparks(p, .57, f, rng, 5, 0xffae48, .31)
			spall(p, .65, seed, f, rng, 3, 0x622e26, false)
	else:
		thermal(p, e, r, f, rng, compact)
