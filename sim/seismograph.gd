## Omnidirectional attacks. Delayed pulses and ground fire outlive the
## launcher. Their origin and base damage are fixed at the primary impact.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Damage := preload("res://sim/damage.gd")


## Radial ground attacks sample living positions rather than a selected
## visible target. They never reveal a hidden tile or disclose an enemy model.
static func contains_enemy(g, x: float, z: float, r: float) -> bool:
	for e in g.enemies:
		if g.attackable(e) and Damage.distance2(x, z, e) <= r * r:
			return true
	return false


static func pulse(g, b, wave, damage: float, primary: bool):
	var acid := bool(wave.acid)
	var mist := bool(wave.execute)
	var droplets := []
	var r2: float = wave.r * wave.r
	for enemy in g.enemies:
		if not g.attackable(enemy) or Damage.distance2(wave.x, wave.z, enemy) > r2:
			continue
		if acid:
			enemy.acid = true
			if primary and droplets.size() < 18 and g.visible(enemy):
				droplets.append([enemy.x, enemy.z])
		if wave.stun:
			enemy.stun = maxf(enemy.get("stun", 0.), D.effects.resonance.stun)
		Damage.hit(g, enemy, damage, b, 0., "physical", 1., true, mist)
	if acid and primary:
		wave.spray = droplets


static func fire(g, b, damage: float, shot):
	var fx = D.effects
	shot.r = D.reach(b)
	shot.tx = shot.x
	shot.tz = shot.z
	shot.acid = D.has(b, "acid")
	shot.stun = D.has(b, "resonance")
	shot.execute = D.has(b, "reaper")
	shot.ignite = false
	if D.has(b, "magma"):
		b.faultCount = (b.get("faultCount", 0) + 1) % fx.magma.shots
		shot.ignite = b.faultCount == 0
	pulse(g, b, shot, damage, true)
	if D.has(b, "aftershock"):
		g.quakes.append(
			{
				"kind": "aftershock",
				"i": b.i,
				"x": shot.x,
				"z": shot.z,
				"r": shot.r,
				"dmg": damage * fx.aftershock.damage,
				"remaining": fx.aftershock.delay,
				"acid": shot.acid,
				"stun": false,
				"execute": shot.execute
			}
		)
	if shot.ignite:
		g.quakes.append(
			{
				"kind": "magma",
				"i": b.i,
				"x": shot.x,
				"z": shot.z,
				"r": shot.r,
				"dmg": damage * fx.magma.damage,
				"remaining": fx.magma.duration
			}
		)


static func advance(g, dt: float):
	for k in range(g.quakes.size() - 1, -1, -1):
		var q = g.quakes[k]
		var b = g.buildings.get(q.i)
		var elapsed := minf(q.remaining, dt)
		q.remaining -= elapsed
		if q.kind == "magma":
			for e in g.enemies:
				if g.attackable(e) and Damage.distance2(q.x, q.z, e) <= q.r * q.r:
					Damage.hit(g, e, q.dmg * elapsed, b, 0., "burn", 1., false)
		if q.remaining > D.EPS:
			continue
		if q.kind == "aftershock":
			pulse(g, b, q, q.dmg, false)
			g.publish("aftershock", {"x": q.x, "z": q.z, "r": q.r, "acid": q.acid})
		g.quakes.remove_at(k)


## Keep real route history, including turns and changes to the maze.
## If construction has since blocked the destination, land on the nearest
## reachable segment towards the current position, never inside a building.
static func rewind(g, e, steps: int):
	var path: Array = e.get("trail", [])
	if not path:
		e.progress = 0.
	else:
		var n := path.size()
		var index := maxi(0, n - steps)
		while index < n:
			var a: int = path[index]
			var b: int = path[index + 1] if index + 1 < n else e.from
			if g.field[a] > 0 and g.field[b] > 0:
				e.from = a
				e.to = b
				if n < steps:
					e.progress = 0.
				path.resize(index)
				break
			index += 1
		if index == n:
			e.progress = 0.
	position_on_path(e)


static func position_on_path(e):
	var dx := D.xs[e.to] - D.xs[e.from]
	var dz := D.zs[e.to] - D.zs[e.from]
	e.x = D.xs[e.from] + dx * e.progress + dz * e.offset
	e.z = D.zs[e.from] + dz * e.progress - dx * e.offset
	e.yaw = atan2(dx, dz)


## Bank one charge while the area is empty or all enemies have used their
## jumps. The charge belongs to the station, the lifetime limit to the enemy.
static func tunnel(g, b, dt: float):
	var fx = D.effects.tunnel
	b.tunnelCD = maxf(0., b.get("tunnelCD", fx.interval) - dt)
	if b.tunnelCD > D.EPS:
		return
	b.tunnelCD = 0.
	var paths := []
	var r := D.reach(b)
	var x := D.xs[b.i]
	var z := D.zs[b.i]
	for e in g.enemies:
		if not g.attackable(e) or Damage.distance2(x, z, e) > r * r:
			continue
		var jumps: int = e.get("tunnelCount", 0)
		if jumps >= D.tunnel_limit(e.type):
			continue
		var seen: bool = g.visible(e)
		var heading: float = e.yaw
		var old_x: float = e.x
		var old_z: float = e.z
		rewind(g, e, fx.distance)
		e.tunnelCount = jumps + 1
		e.quantum = fx.duration
		g.arc_links.shocked.erase(e.id)
		# These coordinates are presentation only. Do not pass hidden positions to the renderer.
		paths.append(
			{
				"departure": Vector2(old_x, old_z) if seen else null,
				"arrival": Vector2(e.x, e.z) if g.visible(e) else null,
				"type": e.type,
				"yaw": heading
			}
		)
	if paths:
		b.tunnelCD = fx.interval
		g.publish("tunnel", {"i": b.i, "x": x, "z": z, "r": r, "paths": paths})
