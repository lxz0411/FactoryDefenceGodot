## Hulls, construction, sandworm attacks and workshop drones.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Lesson := preload("res://sim/lesson.gd")


static func building(i: int, type: String, core_level := 1) -> Dictionary:
	var hp := D.max_hp(1, type, core_level)
	var b := {
		"i": i,
		"type": type,
		"level": 1,
		"hp": hp,
		"maxHp": hp,
		"spent": D.types[type].cost,
		"progress": 0.0,
		"cd": 0.0,
		"burst": 0,
		"done": 0,
		"kills": 0,
		"off": false,
		"yaw": 0.0
	}
	if type in D.towers:
		b.skills = []
		b.xp = 0
	return b


static func sync(b, core_level, restore := false):
	var limit := D.max_hp(b.level, b.type, core_level)
	var hp = b.get("hp", limit)
	var missing = max(0, b.get("maxHp", limit) - hp)
	b.maxHp = limit
	if hp <= 0:
		b.hp = 0
	elif restore:
		b.hp = min(limit, hp)
	else:
		b.hp = min(limit, max(1, limit - missing))
	if b.get("wall"):
		sync(b.wall, core_level, restore)


static func promote(b):
	b.level += 1
	sync(b, 1)


## Only the active job shuts down the facility. The queue holds the price
## paid for each subsequent level, in order, even across a skill decision.
static func begin_refit(b, cost: int):
	var duration := D.build_time(b)
	b.upgrade = {"remaining": duration, "duration": duration, "cost": cost}
	b.burst = 0


static func pop_refit(b) -> int:
	var cost: int = b.upgradeQueue.pop_front()
	if b.upgradeQueue.is_empty():
		b.erase("upgradeQueue")
	return cost


static func resume_refits(b):
	if b.get("upgradeQueue") and not b.get("upgrade"):
		begin_refit(b, pop_refit(b))


## Detach an entire batch before rebuilding routes. Sales share the same identity
## cleanup but only Construction.sell issues a refund. Supports are removed first.
static func detach(g, parts: Array, destroyed := false, sunk := false) -> bool:
	var removed := {}
	var towers := {}
	var vision := false
	for b in parts:
		var i: int = b.i
		var support: bool = b.type == "wall" and g.buildings[i].type == "repair"
		var mounted: bool = b.type == "repair" and b.get("wall") != null
		if support:
			g.buildings[i].erase("wall")
		elif mounted:
			g.buildings[i] = b.wall
		else:
			g.buildings.erase(i)
		var lost_support: bool = b.type == "repair" and removed.has(i)
		removed[i] = true
		if b.type in D.towers:
			towers[i] = true
		if b.type == "beacon":
			vision = true
		if destroyed:
			g.publish("destroyed", {
				"i": i, "type": b.type, "x": D.xs[i], "z": D.zs[i],
				"sunk": sunk, "support": support, "mounted": mounted or lost_support
			})
	# A tower rebuilt at this address is a new owner. Detached effects finish
	# normally but cannot credit this tile or reserve it as a boss target.
	if towers:
		for shot in g.shells:
			if towers.has(shot.i):
				shot.i = null
		for q in g.quakes:
			if towers.has(q.i):
				q.i = null
		for e in g.enemies:
			if e.has("attackers"):
				e.attackers = e.attackers.filter(func(i): return not towers.has(i))
				if e.attackers.is_empty():
					e.erase("attackers")
			if e.get("burn") and towers.has(e.burn.i):
				e.burn.i = null
			if towers.has(e.get("lock")):
				e.erase("lock")
	# A negative destination refers to a wall beneath a repair station. Drop
	# both addresses since losing either layer can change the wall's address.
	for station in g.buildings.values():
		if station.type == "repair" and station.get("drones"):
			station.drones = station.drones.filter(
				func(i): return i is int and not removed.has(i if i >= 0 else -i - 1)
			)
			if not station.drones:
				station.repairClock = 0
	if g.damaged:
		g.damaged = g.damaged.filter(func(b): return not removed.has(b.i))
	return vision


static func shock(g, x, z, radius, amount, heavy := false, frost := false):
	var fallen := []
	for b in g.buildings.values():
		if (D.xs[b.i] - x) ** 2 + (D.zs[b.i] - z) ** 2 > radius * radius:
			continue
		for part in [b.get("wall"), b]:
			if not part:
				continue
			part.hp = max(0, part.hp - amount)
			part.hitAt = g.time
			if frost and part.type in D.towers and part.type != "cryo":
				part.dragUntil = g.time + D.rules.sirenDuration
			if part.hp == 0:
				fallen.append(part)
	if fallen:
		var vision := detach(g, fallen, true)
		g.update_world(vision)
	# Marine pulses can occur at sea before a nest is scouted. Keep the
	# pressure on nearby structures without revealing it through the fog.
	if frost:
		var tile := D.cell(roundi(x),roundi(z))
		if tile < 0 or tile >= g.seen.size() or not g.seen[tile]:
			return
	g.publish("siren" if frost else "shock", {"x": x, "z": z, "r": radius, "heavy": heavy})


static func strongest(g):
	var best = null
	var attack := -1.0
	for b in g.guns:
		if D.standing(b):
			var value = g.damage_of(b)
			if value > attack:
				best = b
				attack = value
	return best


static func pulse_attack(g, e, dt):
	var cfg = D.bugs[e.type]
	var pulse = cfg.pulse
	var heavy: bool = cfg.has("nearPulse")
	# The local tremor remains active even when there is no gun to lock.
	if heavy:
		var near = cfg.nearPulse
		e.nearPulseIn = e.get("nearPulseIn", near.interval) - dt
		if e.nearPulseIn <= D.EPS:
			e.nearPulseIn = near.interval
			shock(g, e.x, e.z, near.radius, near.damage)
	var target = strongest(g) if heavy else null
	if heavy:
		e.lock = target.i if target else null
	e.pulseIn = e.get("pulseIn", pulse.interval) - dt
	if e.pulseIn > D.EPS:
		return
	e.pulseIn = pulse.interval
	if heavy and not target:
		return
	shock(
		g,
		D.xs[target.i] if heavy else e.x,
		D.zs[target.i] if heavy else e.z,
		pulse.radius,
		pulse.damage,
		heavy,
		e.type == "siren"
	)


static func destination(g, key):
	if key == null:
		return null
	return g.buildings.get(-key - 1, {}).get("wall") if key < 0 else g.buildings.get(key)


static func assignments(g, station, sites) -> Array:
	if not D.standing(station) or station.off:
		return []
	var radius2: float = D.reach(station) ** 2
	var out := []
	var hits := []
	for b in sites:
		if D.dist2(station.i, b.i) > radius2:
			continue
		# Negative destinations address the supporting wall on a shared tile.
		for part in [b, b.get("wall")]:
			if not D.standing(part) or part.hp >= part.maxHp:
				continue
			var j := hits.bsearch(part.hp, false)
			if j >= 3:
				continue
			hits.insert(j, part.hp)
			out.insert(j, -b.i - 1 if part.type == "wall" and b.type == "repair" else b.i)
			if hits.size() > 3:
				hits.pop_back()
				out.pop_back()
	while out and out.size() < 3:
		out.append(out[0])
	return out


static func maintain(g, dt):
	for s in g.stations:
		if not D.standing(s):
			continue
		s.drones = assignments(g, s, g.damaged)
		if not s.drones:
			s.repairClock = 0
			continue
		s.repairClock = (s.repairClock if s.get("repairClock") else 1.0) - dt
		if s.repairClock > D.EPS:
			continue
		for key in s.drones:
			var b = destination(g, key)
			if not D.standing(b) or b.hp >= b.maxHp:
				continue
			b.hp = min(b.maxHp, b.hp + D.drone_heal(g.core_level))
		s.drones = assignments(g, s, g.damaged)
		s.repairClock = 1 if s.drones else 0


static func complete_refit(g, b, batch := false):
	b.erase("upgrade")
	# Stock was debited when this batch started. Keep its recipe through
	# every queued refit, then switch to the newly installed equipment.
	if b.type in D.recipes and b.get("loaded") and not b.has("batchLevel"):
		b.batchLevel = b.level
	promote(b)
	resume_refits(b)
	if D.has(b, "supercool"):
		g.refresh_cooling()
	if g.lesson == "upgrade" and b.i == D.posts.academy.gun:
		Lesson.change(g, "elite")
	if b.type in D.towers:
		if b.level == D.data.tiers[-1]:
			b.xp = 0
		g.revision += 1
	var report := {"i": b.i, "level": b.level, "choice": not D.choices(b).is_empty()}
	if batch:
		report.batch = true
	g.publish("upgrade", report)


static func complete_queue(g, b, batch := false):
	while b.get("upgrade"):
		complete_refit(g, b, batch)


## No new attacks or orders can arrive while the player skips a rest.
## Healthy idle sites cannot start work, so omit them from the repeated scan.
static func preparing_sites(g) -> Array:
	var sites := []
	for b in g.buildings.values():
		var wall = b.get("wall")
		if (
			b.cd > 0
			or b.has("dragUntil")
			or b.get("upgrade")
			or b.hp < b.maxHp
			or (wall and wall.hp < wall.maxHp)
		):
			sites.append(b.i)
	return sites


static func step(g, dt, sites = null):
	var refresh := false
	var fallen := []
	g.damaged.clear()
	for i in g.buildings if sites == null else sites:
		var b = g.buildings.get(i)
		if not b:
			continue
		var wall = b.get("wall")
		if wall and wall.hp <= 0:
			fallen.append(wall)
		if b.hp <= 0:
			fallen.append(b)
			continue
		if g.stations and (b.hp < b.maxHp or (wall and wall.hp < wall.maxHp)):
			g.damaged.append(b)
		if b.cd > 0:
			var elapsed: float = dt
			if g.superconducting or b.has("dragUntil"):
				var factor: float = D.effects.supercool.interval if g.superconducting.has(i) else 1.
				var slowed := clampf(b.get("dragUntil", 0.) - (g.time - dt), 0., dt) if b.type != "cryo" else 0.
				elapsed = (dt - slowed + slowed / D.rules.sirenDrag) / factor
			b.cd = 0.0 if b.cd <= elapsed + D.EPS else b.cd - elapsed
		if b.get("dragUntil", INF) <= g.time + D.EPS:
			b.erase("dragUntil")
		if not b.get("upgrade"):
			continue
		if g.instant_refits:
			complete_queue(g, b)
			refresh = true
			continue
		b.upgrade.remaining -= dt
		if b.upgrade.remaining > 1e-7:
			continue
		# A restored timer can complete between fixed ticks. The unused
		# fraction of this step belongs to the next paid level.
		var carry := clampf(-b.upgrade.remaining, 0.0, dt)
		complete_refit(g, b)
		if carry > 1e-7 and b.get("upgrade"):
			b.upgrade.remaining -= carry
		if b.type not in D.towers:
			refresh = true
	if fallen:
		var vision := detach(g, fallen, true)
		g.update_world(vision)
	elif refresh:
		g.update_world()
	if g.stations and (g.damaged or g.stations.any(func(s): return not s.get("drones", []).is_empty())):
		maintain(g, dt)
