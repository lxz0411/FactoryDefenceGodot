## All weapons and lingering hits settle here. A kill has one bounty and
## one streak increment, while each contributing tower owns a promotion counter.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Hull := preload("res://sim/maintenance.gd")


static func distance2(x: float, z: float, e) -> float:
	var dx: float = x - e.x
	var dz: float = z - e.z
	return dx * dx + dz * dz


static func credit_kill(g, b):
	b.kills += 1
	# Repairable wrecks retain their owner's contributions. Hull.sync keeps
	# a wreck at its current repair progress even if an assist earns a level.
	if b.level >= D.data.tiers[-1]:
		return
	b.xp = b.get("xp", 0) + 1
	if b.xp >= D.curve(b.level).xp:
		promote_earned(g, b)


## Reconcile carried progress at the new threshold without creating a kill.
static func promote_earned(g, b):
	var required = D.curve(b.level).xp
	if b.xp < required:
		return
	b.xp -= required
	# A shell in flight or a lingering burn may earn a level while the
	# matching job is running. Return its fee, never skip a skill decision.
	var rebate := 0
	if b.get("upgrade"):
		rebate = b.upgrade.get("cost", D.cost(b))
		b.erase("upgrade")
	elif b.get("upgradeQueue"):
		rebate = Hull.pop_refit(b)
	if rebate:
		g.credit("metal", rebate)
		b.spent -= rebate
	Hull.promote(b)
	if b.level == D.data.tiers[-1]:
		b.xp = 0
	Hull.resume_refits(b)
	g.revision += 1
	g.publish(
		"upgrade", {"i": b.i, "level": b.level, "choice": not D.choices(b).is_empty(), "automatic": true}
	)


## Keep only the distinct attacking tile IDs in the save. Selling a tower
## removes its ID from living enemies and detaches in-flight damage sources.
static func assist(e, b):
	if not b or b.type not in D.towers:
		return
	if not e.has("attackers"):
		e.attackers = [b.i]
	elif b.i not in e.attackers:
		e.attackers.append(b.i)


static func hit(
	g,
	e,
	damage: float,
	b,
	penetration := 0.0,
	kind := "",
	vulnerability := 1.0,
	flash := true,
	execute := false
):
	if e.hp <= 0 or damage <= 0:
		return
	assist(e, b)
	if not kind:
		kind = D.damage_kind(b.type if b else null)
	var cfg = D.bugs[e.type]
	var resistance: float = D.resistance(e, kind)
	var resist: float = resistance * (1 - penetration)
	var voltage := 1.0
	for tower in g.guns:
		if "reach" in tower.skills and D.standing(tower) and not tower.off and not tower.get("upgrade"):
			if distance2(D.xs[tower.i], D.zs[tower.i], e) <= D.reach(tower) ** 2:
				voltage = D.effects.reach.damage
				break
	var dealt: float = damage * (1.0 - resist / (resist + D.rules.resistK)) * vulnerability * voltage
	if e.get("quantum", 0) > 0:
		dealt *= D.effects.tunnel.damage
	e.hp = D.precise(e.hp - dealt)
	var shatter: bool = (
		execute
		and e.hp > 0
		and e.hp < e.max * D.effects.reaper.threshold
		and not D.boss(e.type)
		and not D.elite(e.type)
	)
	if shatter:
		e.hp = 0
	if flash:
		e.hurt = 0.1
	if e.hp <= 0:
		g.credit("metal", cfg.reward)
		g.kills += 1
		g.chain = g.streak + 1
		g.last_kill = g.time
		g.wave_streak = maxi(g.wave_streak, g.chain)
		g.best_streak = maxi(g.best_streak, g.chain)
		for i in e.get("attackers", []):
			var owner = g.buildings.get(i)
			if owner and owner.type in D.towers:
				credit_kill(g, owner)
		if g.seen[e.from if e.progress < .5 else e.to]:
			g.publish("shatter" if shatter else "kill", {"x": e.x, "z": e.z, "type": e.type})
