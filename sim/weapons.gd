## Target policies, on-hit effects and the six independent specialisation trees.
## Keep all simulation coordinates as doubles. Vector3 is for display only.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Damage := preload("res://sim/damage.gd")
const Cryo := preload("res://sim/cryogenics.gd")
const Seismic := preload("res://sim/seismograph.gd")


static func distance2(x: float, z: float, e) -> float:
	return Damage.distance2(x, z, e)


static func speed(e, g) -> float:
	if e.get("stun", 0.0) > 0.0 or e.has("frozen") or e.has("iceLock"):
		return 0.0
	var pace := 0.6 if e.slow > 0 else 1.0
	if e.has("chill"):
		pace = minf(pace, 1.0 - (D.effects.permafrost.slow if e.has("deepChill") else D.rules.chillSlow))
	if g.arc_links.shocked.has(e.id):
		pace = minf(pace, D.effects.frost.speed)
	return e.speed * pace


static func elite(e) -> bool:
	return D.elite(e.type) or D.boss(e.type)


static func credit_kill(g, b):
	Damage.credit_kill(g, b)


static func hit(g, e, damage: float, b, penetration := 0., kind := "", vulnerability := 1., flash := true):
	Damage.hit(g, e, damage, b, penetration, kind, vulnerability, flash)


static func blast(g, x, z, r, dmg, b, orbital := false, penetration := 0.0, burn_dps := 0.0, source := ""):
	for e in g.enemies:
		if not g.targetable(e) or distance2(x, z, e) > r * r:
			continue
		hit(g, e, dmg, b, 1.0 if orbital else penetration)
		if e.hp > 0 and burn_dps:
			if e.get("burn"):
				e.burn.remaining = D.effects.stasis.duration
			else:
				e.burn = {"remaining": D.effects.stasis.duration, "dps": burn_dps, "i": b.i if b else null}
	g.publish(
		"blast",
		{
			"x": x,
			"z": z,
			"r": r,
			"orbital": orbital,
			"plasma": b != null and b.type in ["arc", "rail"],
			"relay": D.has(b, "fork"),
			"burning": burn_dps > 0.,
			"source": source,
			"penetrating": penetration > 0.
		}
	)


static func strike_issue(g) -> String:
	var w = D.data.weapons.pulse
	if g.phase != "combat":
		return "开战后可呼叫" + w.name
	if g.strike_cd > 0:
		return w.name + "冷却中"
	if g.stock.ammo < w.ammo or g.stock.power < w.power:
		return "%s需要 %d 弹药和 %d 电能" % [w.name, w.ammo, w.power]
	return ""


static func strike(g, i) -> String:
	var issue := strike_issue(g)
	if issue:
		return issue
	if i == null or i < 0 or i >= g.seen.size() or not g.seen[i]:
		return "目标位于战争迷雾中"
	var w = D.data.weapons.pulse
	g.stock.ammo -= w.ammo
	g.stock.power -= w.power
	g.strike_cd = w.cooldown
	blast(g, D.xs[i], D.zs[i], w.radius, w.damage, null, true, 0., 0., "orbital")
	return ""


static func buckets(g, r: float) -> Dictionary:
	var result := {}
	for e in g.enemies:
		if not g.targetable(e):
			continue
		var key := 128 * floori(e.z / r) + floori(e.x / r)
		if not result.has(key):
			result[key] = []
		result[key].append(e)
	return result


static func density(g, index, e, r: float) -> int:
	var count := 0
	if index == null:
		for other in g.enemies:
			if g.targetable(other) and distance2(e.x, e.z, other) <= r * r:
				count += 1
		return count
	var x := floori(e.x / r)
	var z := floori(e.z / r)
	for a in range(x - 1, x + 2):
		for b in range(z - 1, z + 2):
			for other in index.get(128 * b + a, []):
				if distance2(e.x, e.z, other) <= r * r:
					count += 1
	return count


static func target(g, b, x, z, r, laser := false):
	var choice = null
	var best := INF
	var rank := -INF
	var lock := -1
	var policy = b.get("priority", "auto")
	var radius: float = D.effects.chain.radius if b.type == "arc" else D.blast_radius(b)
	if b.type == "cryo":
		radius = Cryo.radius(b)
	var index = null
	for e in g.enemies:
		if not g.targetable(e) or distance2(x, z, e) > r * r:
			continue
		if laser:
			var weight := (
				(2 if elite(e) else 0)
				+ (1 if b.get("laserTarget") == e.id and b.get("laserPolicy") == policy else 0)
			)
			if weight < lock:
				continue
			if weight > lock:
				lock = weight
				rank = -INF
				best = INF
		var value := 0.0
		match policy:
			"strong":
				value = e.hp
			"swift":
				value = e.speed
			"pack":
				if g.enemies.size() >= 64 and index == null:
					index = buckets(g, radius)
				value = density(g, index, e, radius)
		# Movement completes the current step before consulting the live path
		# field again, even when a wall just changed the best exit from e.from.
		# Manual policies keep their existing tie break.
		var score: float = (g.field[e.to] + 1 if policy == "auto" else g.field[e.from]) - e.progress
		if value > rank or (value == rank and score < best):
			choice = e
			best = score
			rank = value
	return choice


static func nearest(g, enemy, r, excluded):
	var closest = null
	var best = r * r
	for other in g.enemies:
		if not g.targetable(other) or other.id in excluded:
			continue
		var d := distance2(enemy.x, enemy.z, other)
		if d <= best:
			best = d
			closest = other
	return closest


static func fire(g, b, e, x, z):
	var t = D.types[b.type]
	var cost := D.shot_cost(b)
	if b.type != "quake" and not g.attackable(e):
		return
	if not D.standing(b) or b.off or b.get("upgrade") or b.cd > 0 or g.stock[t.resource] < cost:
		return
	var dmg = g.damage_of(b)
	g.stock[t.resource] -= cost
	b.done += 1
	b.cd = D.fire_rate(b)
	b.yaw = 0.0 if b.type == "quake" else atan2(e.x - x, e.z - z)
	var shot := {"type": b.type, "i": b.i, "x": x, "z": z, "tx": e.x, "tz": e.z, "level": b.level}
	match b.type:
		"cryo":
			Cryo.fire(g, b, dmg, shot)
		"quake":
			Seismic.fire(g, b, dmg, shot)
		"gun":
			machine_gun(g, b, e, dmg, shot)
		"mortar":
			mortar(g, b, e, dmg, shot)
		"arc":
			arc(g, b, e, dmg, shot)
		"rail":
			rail(g, b, e, dmg, shot)
	# Cosmetic information belongs to the transient event, never the saved projectile.
	shot.skills = b.skills.duplicate()
	g.publish("shot", shot)


static func machine_gun(g, b, e, dmg, shot):
	var fx := D.effects
	var piercing = fx.rotor.penetration if "rotor" in b.skills else 0.0
	var vulnerability := 1.0
	if "execute" in b.skills and e.hp <= e.max * fx.execute.threshold:
		vulnerability = fx.execute.elite if elite(e) else fx.execute.damage
	shot.critical = vulnerability > 1.0
	shot.round = b.burst
	hit(g, e, dmg, b, piercing, "physical", vulnerability)
	if "ricochet" in b.skills:
		var other = nearest(g, e, fx.ricochet.radius, [e.id])
		if other:
			hit(g, other, dmg * fx.ricochet.damage, b, piercing)
			shot.bounce = [other.x, other.z]
	if "grenade" in b.skills:
		blast(g, e.x, e.z, fx.grenade.radius, dmg * fx.grenade.damage, b, false, piercing, 0., "grenade")
	b.burst = (b.burst + 1) % D.burst_size(b)
	if b.burst > 0:
		b.cd = D.burst_gap(b)


static func mortar(g, b, e, dmg, shot):
	var duration = D.rules.shellFlight
	var v := minf(1 - e.progress, speed(e, g) * duration)
	shot.tx += v * (D.xs[e.to] - D.xs[e.from])
	shot.tz += v * (D.zs[e.to] - D.zs[e.from])
	# A projectile remains valid after the original launcher is sold.
	var shell: Dictionary = shot.duplicate()
	shell.merge(
		{
			"duration": duration,
			"remaining": duration,
			"dmg": dmg,
			"r": D.blast_radius(b),
			"burnDps": dmg * D.effects.stasis.damage if "stasis" in b.skills else 0,
			"echo": "echo" in b.skills,
			"cluster": "cluster" in b.skills,
			"penetration": D.effects.siege.penetration if "siege" in b.skills else 0
		}
	)
	g.shells.append(shell)


static func detonate(g, s):
	var fx := D.effects
	var b = g.buildings.get(s.i)
	var owner = b if b and b.type == "mortar" else null
	var penetration = s.get("penetration", fx.siege.penetration if s.get("ignore") else 0)
	var burn = s.get("burnDps", s.dmg * fx.stasis.damage if s.get("slow") else 0)
	blast(
		g,
		s.tx,
		s.tz,
		s.get("r", D.rules.blastRadius),
		s.dmg,
		owner,
		false,
		penetration,
		burn,
		"echo" if s.get("delayed") else "shell"
	)
	if s.get("echo"):
		var echo = s.duplicate()
		echo.merge(
			{
				"remaining": fx.echo.delay,
				"duration": fx.echo.delay,
				"delayed": true,
				"echo": false,
				"cluster": false,
				"dmg": s.dmg * fx.echo.damage
			},
			true
		)
		g.shells.append(echo)
	if s.get("cluster"):
		var angle := atan2(s.tx - s.x, s.tz - s.z)
		for side in [-1, 1]:
			var x = s.tx + side * cos(angle) * fx.cluster.distance
			var z = s.tz - side * sin(angle) * fx.cluster.distance
			blast(
				g,
				x,
				z,
				fx.cluster.radius,
				s.dmg * fx.cluster.damage,
				owner,
				false,
				penetration,
				burn,
				"cluster"
			)


static func arc(g, b, e, dmg, shot):
	var fx := D.effects
	if "surge" in b.skills:
		b.charge = (b.get("charge", 0) + 1) % fx.surge.shots
	var storm: bool = "surge" in b.skills and b.charge == 0
	shot.chain = [] if storm else [[e.x, e.z]]
	if storm:
		var radius := D.reach(b)
		blast(g, shot.x, shot.z, radius, dmg * fx.surge.damage, b, false, 0., 0., "surge")
	else:
		hit(g, e, dmg, b)
	if not storm and "chain" in b.skills:
		var chain := [e.id]
		var last = e
		while chain.size() < fx.chain.targets:
			var victim = nearest(g, last, fx.chain.radius, chain)
			if not victim:
				break
			hit(g, victim, dmg * fx.chain.damage ** chain.size(), b)
			chain.append(victim.id)
			last = victim
			shot.chain.append([victim.x, victim.z])
	if "nova" in b.skills:
		blast(g, e.x, e.z, fx.nova.radius, dmg * fx.nova.damage, b, false, 0., 0., "nova")


static func rail(g, b, e, dmg, shot):
	var fx := D.effects
	var dx := sin(b.yaw)
	var dz := cos(b.yaw)
	var length := D.reach(b) + 0.65
	var half: float = (fx.wide.width if "wide" in b.skills else D.rules.railWidth) / 2.0
	shot.tx = shot.x + dx * length
	shot.tz = shot.z + dz * length
	shot.wide = "wide" in b.skills
	shot.sparks = []
	if "fork" in b.skills:
		shot.fork = [dz * fx.fork.distance, -dx * fx.fork.distance]
	for other in g.enemies:
		if not g.targetable(other):
			continue
		var px = other.x - shot.x
		var pz = other.z - shot.z
		var along = px * dx + pz * dz
		if along < 0 or along > length:
			continue
		var offset := absf(px * dz - pz * dx)
		var weight := 1.0
		if offset > half:
			if not shot.get("fork") or absf(offset - fx.fork.distance) > half:
				continue
			weight = fx.fork.damage
		var hunter := 1.0
		if "hunter" in b.skills and D.armor(other) > 0:
			hunter = fx.hunter.damage
			other.armorBreak = other.get("armorBreak", 0) + 1
		var optic := 1.0
		if "optic" in b.skills:
			optic += fx.optic.bonus * minf(1.0, sqrt(px * px + pz * pz) / D.reach(b))
		if shot.sparks.size() < 12:
			shot.sparks.append({"x": other.x, "z": other.z, "type": other.type, "armor": hunter > 1.})
		hit(g, other, dmg * weight * hunter * optic, b)
	if shot.get("fork"):
		# One shock per occupied tile on the centre ray, including support
		# and production buildings. Side beams never relay an explosion.
		for site in g.buildings.values():
			if site.i == b.i or not D.blocks_tile(site):
				continue
			var px = D.xs[site.i] - shot.x
			var pz = D.zs[site.i] - shot.z
			var along = px * dx + pz * dz
			if along > 0 and along <= length and absf(px * dz - pz * dx) <= half:
				blast(
					g,
					D.xs[site.i],
					D.zs[site.i],
					fx.fork.radius,
					dmg * fx.fork.blast,
					b,
					false,
					0.,
					0.,
					"relay"
				)
	if "impact" in b.skills:
		blast(g, e.x, e.z, fx.impact.radius, dmg * fx.impact.damage, b, false, 0., 0., "impact")


static func engage(g, dt):
	if g.quakes:
		Seismic.advance(g, dt)
	for k in range(g.shells.size() - 1, -1, -1):
		var shell = g.shells[k]
		shell.remaining -= dt
		if shell.remaining <= 0:
			detonate(g, shell)
			g.shells.remove_at(k)
	for b in g.guns:
		if b.off or not D.standing(b) or b.get("upgrade"):
			continue
		var t = D.types[b.type]
		if b.type == "quake" and D.has(b, "tunnel"):
			Seismic.tunnel(g, b, dt)
		var laser: bool = "twin" in b.skills
		var ready: bool = b.cd <= 0 and g.stock[t.resource] >= D.shot_cost(b)
		if not laser and not ready:
			continue
		var x := D.xs[b.i]
		var z := D.zs[b.i]
		if b.type == "quake":
			if Seismic.contains_enemy(g, x, z, D.reach(b)):
				fire(g, b, {"x": x, "z": z}, x, z)
			continue
		if ready:
			var victim = target(g, b, x, z, D.reach(b))
			if victim:
				fire(g, b, victim, x, z)
		if laser:
			var locked = target(g, b, x, z, D.reach(b), true) if b.cd > 0 else null
			b.laserTarget = locked.id if locked else null
			b.laserPolicy = b.get("priority", "auto")
			if locked:
				hit(g, locked, g.damage_of(b) * D.effects.twin.laser * dt, b)
