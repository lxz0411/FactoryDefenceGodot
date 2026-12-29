## Transient weapon and damage effects driven solely by simulation events.
extends RefCounted
const Impact := preload("res://render/impact_fx.gd")
const Cold := preload("res://render/cryo_fx.gd")
const Seismic := preload("res://render/seismic_fx.gd")
const Ordnance := preload("res://render/ordnance.gd")
const D := preload("res://sim/catalog.gd")
const DURATION := {"gun": .29, "mortar": .428, "arc": .32, "rail": .45, "quake": Seismic.SLAM, "cryo": .56}
const TIME := {
	"build": 0.7,
	"upgrade": 0.92,
	"sell": 0.46,
	"collect": 0.56,
	"repair": 0.64,
	"discover": 1.45
}
const COMBAT_GLOW := .76
const MIN_EXPOSURE := .11
const REAL_TIME := ["build", "upgrade", "sell", "collect", "discover", "repair", "demolish"]
var anim := []
var new_impacts := false
var under
var light
var electric
var plasma
var pyro
var haze
var impact
var rounds
var seismic
var cold


func bind(fx):
	electric = fx.electric
	plasma = fx.plasma
	pyro = fx.pyro
	under = fx.under
	light = fx.light
	haze = fx.haze
	impact = Impact.new(light, fx.plasma, fx.pyro, fx.shards)
	rounds = Ordnance.new(fx, impact)
	seismic = Seismic.new(fx)
	cold = Cold.new(fx)


static func polar(a, r, h := 0.0) -> Vector3:
	return Vector3(sin(a) * r, h, cos(a) * r)


func add(event):
	var length = TIME.get(event.kind)
	if event.kind == "thaw":
		for i in event.cells:
			add({"kind": "melt", "i": i})
		return
	if event.kind == "destroyed" and event.get("sunk"):
		# Stacked walls share the falling machine's bow wave.
		if not event.get("support"):
			add({"kind": "splash", "i": event.i})
		return
	if event.kind in Cold.DURATIONS:
		length = Cold.DURATIONS[event.kind]
	elif event.kind == "shot":
		length = DURATION[event.type]
	elif event.kind in Seismic.DURATIONS:
		length = Seismic.DURATIONS[event.kind]
	elif event.kind in ["shock", "destroyed", "blast", "kill", "hitCore", "demolish"]:
		length = Impact.duration(event)
	if length and not event.get("batch"):
		var e = event.duplicate()
		e.age = 0.0
		e.length = length
		e.seed = randf()
		if event.kind not in TIME:
			var where: Vector2
			if e.kind == "shot":
				where = Vector2(e.tx, e.tz)
			elif e.has("x"):
				where = Vector2(e.x, e.z)
			else:
				where = Vector2(D.xs[e.i], D.zs[e.i])
			e.cell = Vector2i(where.round())
			new_impacts = true
		anim.append(e)


## Only overlapping hits share light. Bin the active events by target cell
## when a volley arrives, then hold each new gain until the animation ends.
## A later hit cannot make a previous flash flicker or dim a distant base.
func _meter():
	var weight := {}
	for e in anim:
		if e.has("cell") and e.age < e.length:
			var strength = 1.0 - e.age / e.length
			weight[e.cell] = weight.get(e.cell, 0.0) + strength * strength
	for e in anim:
		if not e.has("cell") or e.has("exposure"):
			continue
		var nearby := 0.0
		for y in range(-1, 2):
			for x in range(-1, 2):
				nearby += weight.get(e.cell + Vector2i(x, y), 0.0) * (1.0 - .25 * (x * x + y * y))
		e.exposure = maxf(MIN_EXPOSURE, 1.0 / (1.0 + .53 * maxf(0.0, nearby - 1.45)))
	new_impacts = false


func units(w, g, t, ui):
	if g.quakes and not ui.get("underground"):
		light.intensity = COMBAT_GLOW
		seismic.ground(w, g, t)
		light.intensity = 1.
	for e in g.enemies:
		if e.type == "devourer" and e.get("lock") != null and g.seen[e.lock] and not ui.get("underground"):
			var center := D.pos(e.lock)
			var pct = 1 - e.pulseIn / float(D.bugs[e.type].pulse.interval)
			var c := 0xff4622 if e.pulseIn < 3 else 0xff9a24
			light.ring(D.pos(e.lock, 0.089), 2, 0.047, c, 0.92, 64, true, 0.0 if w.reduced else t * 0.36)
			light.ring(D.pos(e.lock, 0.095), 0.35 + pct * 1.65, 0.029, c, 0.8, 64)
			under.flat(D.pos(e.lock, 0.081), 4, 4, c, 0.075 + 0.19 * pct, 2)
			for j in 4:
				light.line(
					center + polar(j * PI * 0.5, 2.149, 0.083),
					center + polar(j * PI * 0.5, 1.78, 0.083),
					0.063,
					c,
					0.95
				)
		if not g.visible(e) or not w.rig.on_screen(e.x, e.z, 1):
			continue
		var p := Vector3(e.x, 0, e.z)
		var s: float = D.bugs[e.type].size
		var diving: bool = g.submerged(e)
		if not diving:
			under.flat(p + Vector3.UP * 0.046, 0.98 * s, 0.847 * s, 0x010716, 0.94, 1)
		if not ui.get("underground") and (diving or e.type in ["siren", "leviathan"] or e.has("chill") or e.has("frozen")):
			cold.status(e, p, s, t, diving, w.reduced)
		if diving and e.type != "leviathan":
			continue
		var link = w.arc_contacts.get(e.id)
		light.intensity = COMBAT_GLOW
		if (e.has("stun") or e.has("quantum") or e.has("acid")) and not ui.get("underground"):
			seismic.status(e, p, s, t, w.reduced)
		if e.slow > 0 or link:
			light.glow(p + Vector3.UP * 0.15, s, 0x29cdff, 0.62)
		if link and not ui.get("underground"):
			electric.contact(e, link, p, s, 0. if w.reduced else t, w.reduced or g.enemies.size() > 150)
		if e.get("burn"):
			rounds.burn(e, p, s, t, w, g.enemies.size() > 150)
		light.intensity = 1.
		if e.type == "queen":
			light.glow(p + Vector3.UP * 0.367, 2.208, 0xff1535, 0.41)
		if e.type in ["worm", "devourer"]:
			var f := fmod(t * 1.4 + e.id * 0.41, 1)
			haze.sprite(p + polar(e.yaw, -s * 0.28, 0.178), s * 1.04, 0.59 * s, 0xffb561, 0.42, 2, f)
			var nearby = D.bugs[e.type].get("nearPulse", D.bugs[e.type].pulse)
			if e.get("nearPulseIn" if e.type == "devourer" else "pulseIn", 99) <= 1.6:
				light.ring(p + Vector3.UP * 0.064, nearby.radius, 0.052, 0xffae3d, 0.83, 36, true, t * 0.53)
		if D.boss(e.type) and e.type != "leviathan":
			var beat := 0.5 if w.reduced else (sin(t * 3.7) + 1) * 0.5
			light.ring(p + Vector3.UP * 0.061, 1.62, 0.04, 0xff3622, 0.68, 64)
			light.ring(
				p + Vector3.UP * 0.062, 1.7, 0.064, 0xff8b36, 0.74, 48, true, 0.0 if w.reduced else t * 0.37
			)
			light.glow(p + Vector3.UP * 0.28, 4.2, 0xff2709, 0.56)
			light.glow(p + polar(e.yaw, -0.28, 1.95), 1.46 + beat * 0.42, 0xff831f, 0.87)
	light.intensity = COMBAT_GLOW
	for shot in g.shells:
		rounds.shell(shot, w, 0. if w.reduced else t, ui.get("subtick", 0.))
	light.intensity = 1.


func cone(p: Vector3, f: float, rng, c: int, n: int, radius: float, y: float):
	var v := maxf(f - 0.107, 0)
	for k in n:
		var a = rng.next() * TAU
		var d = (0.24 + rng.next() * 0.76) * radius
		var h = rng.next() * 1.61
		var start := p + polar(a, d * f, 0.08 + y * (1 - f) + f * (1 - f) * h * radius)
		var end := p + polar(a, d * v, 0.08 + y * (1 - v) + v * (1 - v) * h * radius)
		light.line(start, end, 0.01 + radius * 0.011, c, 1 - f)


func render(w, dt, ui_delta):
	if new_impacts:
		_meter()
	for j in range(anim.size() - 1, -1, -1):
		var e = anim[j]
		var f: float = e.age / e.length
		if f >= 1:
			anim.remove_at(j)
			continue
		var fade := 1 - f
		e.age += ui_delta if e.kind in REAL_TIME else dt
		var p := Vector3(e.x, 0, e.z) if e.has("x") else D.pos(e.i)
		if e.kind not in ["shot", "tunnel"] and not w.rig.on_screen(p.x, p.z, maxf(3, e.get("r", 0))):
			continue
		var rng := D.Sequence.new(floori(e.seed * 1678167))
		# Lower additive glows more than the smoke and flame silhouettes.
		var gain: float = e.get("exposure", 1.)
		light.intensity = COMBAT_GLOW * gain if e.has("exposure") else 1.
		plasma.intensity = gain
		pyro.intensity = lerpf(1., gain, .68)
		match e.kind:
			"shot", "aftershock":
				if e.kind == "aftershock" or e.type == "quake":
					seismic.slam(w, e, p, f, rng, anim.size() > 56)
				elif e.type == "cryo":
					cold.discharge(w, e, p, f, rng, anim.size() > 56)
				else:
					rounds.discharge(w, e, p, f, rng)
			"siren", "glaciate", "iceBreak", "melt", "splash":
				cold.react(w, e, p, f, rng, anim.size() > 56)
			"tunnel":
				seismic.tunnel(w, e, f, anim.size() > 56)
			"shatter":
				seismic.shatter(e, p, f, rng, w.reduced or anim.size() > 32)
			"shock", "destroyed", "blast", "kill", "hitCore", "demolish":
				impact.detonate(w, e, p, f, rng, anim.size() > 72)
			_:
				if e.kind == "upgrade" and e.i == D.HOME:
					light.ring(Vector3(0, 0.08, 0), 1.65 + f * 2, 0.075 * fade, 0x9bf9ff, fade)
					light.ring(Vector3(0, 0.1 + f * 2.35, 0), 1.8 - f, 0.062 * fade, 0xc9a5ff, fade)
					light.glow(Vector3(0, 1.85, 0), 4.1, 0x9bf9ff, 0.87 * fade)
					cone(p, f, rng, 0x9bf9ff, 32, 2.2, 0.82)
					continue
				var c := 0xff9658 if e.kind == "sell" else (0xff3a36 if e.kind == "discover" else 0x74ffdf)
				light.ring(
					p + Vector3.UP * 0.155,
					0.484 + f * (2.34 if e.kind == "discover" else 0.654),
					0.063 * fade,
					c,
					fade
				)
				light.ring(p + Vector3.UP * (0.092 + f * 1.121), 0.603 - 0.263 * f, 0.058 * fade, c, fade)
				light.glow(p + Vector3.UP * 0.38, 2.19, c, fade * 0.712)
				cone(p, f, rng, c, 12, 0.81, 0.48)
	light.intensity = 1.
	plasma.intensity = 1.
	pyro.intensity = 1.
