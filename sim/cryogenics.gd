## Shot count, distinct targets and banked hail belong to the emitter.
## Timed conditions belong to the victim and survive sales and reloads.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Damage := preload("res://sim/damage.gd")


static func radius(b) -> float:
	if D.has(b, "diamond"):
		return D.reach(b)
	if D.has(b, "hail") and b.get("hailCharge", 0) >= D.effects.hail.targets:
		return D.effects.hail.radius
	return D.rules.frostRadius


static func fire(g, b, damage: float, shot):
	var fx := D.effects
	shot.crystal = D.has(b, "diamond")
	shot.hail = D.has(b, "hail") and b.get("hailCharge", 0) >= fx.hail.targets
	shot.freeze = false
	shot.r = radius(b)
	if shot.crystal:
		shot.tx = shot.x
		shot.tz = shot.z
	if shot.hail:
		b.hailCharge -= fx.hail.targets
		damage *= fx.hail.damage
	if D.has(b, "nitrogen"):
		b.nitrogenCount = (b.get("nitrogenCount", 0) + 1) % fx.nitrogen.shots
		shot.freeze = b.nitrogenCount == 0
	var r2: float = shot.r * shot.r
	for e in g.enemies:
		if not g.targetable(e) or Damage.distance2(shot.tx, shot.tz, e) > r2:
			continue
		e.chill = D.rules.chillDuration
		if D.has(b, "permafrost"):
			e.deepChill = D.rules.chillDuration
		if D.has(b, "brittle"):
			e.brittle = D.rules.chillDuration
		if shot.freeze:
			e.frozen = fx.nitrogen.duration
		if D.has(b, "hail"):
			if not b.has("hailSeen"):
				b.hailSeen = []
			if e.id not in b.hailSeen:
				b.hailSeen.append(e.id)
				b.hailCharge = b.get("hailCharge", 0) + 1
		Damage.hit(g, e, damage, b, 0., "magic")


static func timer(e, key: String, dt: float):
	if e.has(key):
		e[key] -= dt
		if e[key] <= D.EPS:
			e.erase(key)


static func expire(e, dt: float):
	if e.has("chill"):
		timer(e, "chill", dt)
		timer(e, "deepChill", dt)
		timer(e, "brittle", dt)
	timer(e, "frozen", dt)
	timer(e, "iceLock", dt)


static func armor(g, e, dt: float):
	var period: float = D.rules.shellSea if g.submerged(e) else D.rules.shellShore
	e.shellClock = e.get("shellClock", 0.) + dt
	if e.shellClock + D.EPS < period:
		return
	e.shellClock = 0.
	e.shellHP = e.max * D.rules.shellRatio
	if g.visible(e):
		g.publish("glaciate", {"x": e.x, "z": e.z, "r": 1.15})
