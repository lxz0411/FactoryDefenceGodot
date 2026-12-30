## Exact spell and armor computations. Reference points have no dependence on
## pre-recorded campaigns, targeting AI, VFX or rendering cadence.
extends SceneTree

const Industry := preload("res://sim/industry.gd")
const D := preload("res://sim/catalog.gd")
const Battle := preload("res://sim/battle.gd")
const Hull := preload("res://sim/maintenance.gd")
const Weapons := preload("res://sim/weapons.gd")
var checks := 0
var failures := 0


func expect(ok: bool, why: String):
	checks += 1
	if not ok:
		failures += 1
		if failures < 18:
			push_error("FAIL " + why)


func close(a: float, b: float, why: String):
	expect(absf(a - b) < 1e-5, "%s  %.8f vs %.8f" % [why, a, b])


func arena():
	var g = Battle.new(712)
	g.start_wave()
	g.spawned = g.plan.count
	g.stock.power = g.cap.power
	g.stock.ammo = 40
	return g


func place(g, kind, x, z, level = 1, skills = []):
	var b = Hull.building(D.cell(x, z), kind)
	if kind == "mine":
		g.terrain[b.i] = "iron"
	if kind in D.towers:
		b.skills = skills.duplicate()
		b.level = level
		Hull.sync(b, 1)
	g.buildings[b.i] = b
	g.update_world()
	return b


func target(g, kind, x, z, pace = 0.0):
	g.spawn({"type": kind, "source": D.cell(-3, 0), "offset": 0.0, "v": pace})
	var e = g.enemies.back()
	e.x = x
	e.z = z
	e.to = D.cell(-2, 0)
	e.max = 50000
	e.hp = e.max
	return e


func shoot(g, b, e):
	b.cd = 0.0
	Weapons.fire(g, b, e, D.xs[b.i], D.zs[b.i])


func reload_state(g):
	return Battle.restore(D.numbers(JSON.parse_string(JSON.stringify(g.save(), "", false, true))))


func grenade():
	var g = arena()
	var b = place(g, "gun", -2, 0, 10, ["burst", "rotor", "grenade"])
	var dmg = g.damage_of(b)
	var main = target(g, "crawler", -4, 0)
	var inside = target(g, "crawler", -4.28, .28)
	var edge = target(g, "crawler", -4, .4)
	var outside = target(g, "crawler", -4, -.401)
	var diagonal = target(g, "crawler", -3.7, .3)
	g.drain()
	shoot(g, b, main)
	close(main.max - main.hp, dmg * 1.45, "direct hit plus grenade")
	close(inside.max - inside.hp, dmg * .45, "grenade inside circle")
	close(edge.max - edge.hp, dmg * .45, "grenade includes radius 0.4")
	close(outside.max - outside.hp, 0., "grenade beyond radius 0.4")
	close(diagonal.max - diagonal.hp, 0., "grenade excludes corners")
	var blasts = g.drain().filter(func(e): return e.kind == "blast" and e.source == "grenade")
	expect(blasts.size() == 1, "one grenade effect per shot")
	if blasts:
		close(blasts[0].r, .4, "grenade FX uses damage radius")


func hunter():
	var g = arena()
	var b = place(g, "rail", -2, 0, 6, ["wide", "hunter"])
	var e = target(g, "brute", -4, 0)
	var plain = target(g, "crawler", -4.5, 0)
	var damage: float = g.damage_of(b)
	var initial = D.bugs.brute.physical
	for n in range(1, 27):
		var before = e.hp
		g.stock.power = 84
		shoot(g, b, e)
		close(before - e.hp, damage * (1.2 if n <= 25 else 1.0), "armor damage on beam " + str(n))
		if n in [1, 2, 12, 24, 25, 26]:
			expect(e.get("armorBreak", 0) == mini(25, n), "additive armor steps " + str(n))
			var armor = initial * maxf(0.0, 1.0 - .04 * n)
			before = e.hp
			Weapons.hit(g, e, 100, null, 0.0, "physical")
			close(before - e.hp, 10000.0 / (100.0 + armor), "remaining armor " + str(n))
			before = e.hp
			Weapons.hit(g, e, 100, null, .2, "physical")
			close(before - e.hp, 10000.0 / (100.0 + armor * .8), "pierce after break " + str(n))
		if n == 2:
			g = reload_state(g)
			expect(g != null and g.enemies[0].get("armorBreak") == 2, "armor reduction persists")
			if not g:
				return
			b = g.guns[0]
			e = g.enemies[0]
			plain = g.enemies[1]
	close(plain.max - plain.hp, 26 * damage, "unarmored targets have no bonus")
	expect(not plain.get("armorBreak") and D.bugs.brute.physical == initial, "per-enemy armor only")
	var raw = g.save()
	for malformed in [-1, 26, .5, "2"]:
		raw.enemies[0].armorBreak = malformed
		expect(Battle.restore(raw) == null, "reject bad armor stacks " + str(malformed))


func fork():
	var g = arena()
	var b = place(g, "rail", -2, 0, 10, ["wide", "hunter", "fork"])
	var dmg = g.damage_of(b)
	var center = target(g, "crawler", -5, 0)
	var left = target(g, "crawler", -5, 1.06)
	var right = target(g, "brute", -5, -1.06)
	var missed = target(g, "crawler", -5, 2.12)
	shoot(g, b, center)
	close(center.max - center.hp, dmg, "main beam")
	close(left.max - left.hp, dmg * .7, "left beam")
	close(right.max - right.hp, dmg * .7 * 1.2, "right beam with hunter")
	expect(right.get("armorBreak") == 1 and missed.max == missed.hp, "outer edge and one armor hit")
	for kind in [
		"ammo",
		"mine",
		"power",
		"foundry",
		"depot",
		"wall",
		"repair",
		"beacon",
		"gun",
		"mortar",
		"rail",
		"arc"
	]:
		g = arena()
		b = place(g, "rail", -2, 0, 10, ["wide", "hunter", "fork"])
		var site = place(g, kind, -4, 0)
		if kind == "repair":
			site.wall = Hull.building(site.i, "wall")
		place(g, "gun", -4, 1)
		place(g, "gun", -1, 0)
		place(g, "gun", -8, 0)
		center = target(g, "crawler", -6, 0)
		# Behind the emitter and side beams cannot trigger additional blasts.
		var at_edge = target(g, "brute", -4, 1.5)
		var outside = target(g, "brute", -4, 1.501)
		shoot(g, b, center)
		var blasts = g.events.filter(func(ev): return ev.kind == "blast")
		expect(
			blasts.size() == 1 and blasts[0].x == -4 and blasts[0].r == 1.5 and blasts[0].plasma,
			"one main relay at " + kind
		)
		close(at_edge.hp - outside.hp, -dmg * .3, "1.5 tile magic blast at " + kind)
		expect(at_edge.get("armorBreak") == 1, "blast does not add another beam hit")
		site.hp = 1
		Hull.shock(g, -4, 0, .1, 1)
		if kind == "repair":
			g.drain()
			shoot(g, b, center)
			expect(
				g.events.filter(func(ev): return ev.kind == "blast" and ev.relay).size() == 1,
				"supporting wall still conducts"
			)
			Hull.shock(g, -4, 0, .1, site.wall.hp)
		g.drain()
		shoot(g, b, center)
		expect(not g.events.any(func(ev): return ev.kind == "blast"), "destroyed facility does not conduct")


func surge():
	var g = arena()
	var b = place(g, "arc", -2, 0, 6, ["frost", "surge"])
	var a = target(g, "crawler", -3, 0)
	var edge = target(g, "crawler", -2, 3.4)
	var magic = target(g, "swift", -3, 1)
	var outside = target(g, "crawler", -2, 3.401)
	var damage: float = g.damage_of(b)
	for j in 3:
		shoot(g, b, a)
		close(a.max - a.hp, (j + 1) * damage, "ordinary attacks before surge")
		expect(edge.hp == edge.max and a.slow == 0, "no old ice proc and no early AOE")
	g.stock.power = 0
	shoot(g, b, a)
	expect(b.charge == 3 and b.done == 3, "empty power does not count")
	g.stock.power = 60
	g = reload_state(g)
	if not g:
		expect(false, "reload third charge")
		return
	b = g.guns[0]
	a = g.enemies[0]
	edge = g.enemies[1]
	magic = g.enemies[2]
	outside = g.enemies[3]
	shoot(g, b, a)
	close(a.max - a.hp, 5.2 * damage, "fourth replaces normal attack")
	close(edge.max - edge.hp, 2.2 * damage, "storm includes range boundary")
	close(magic.max - magic.hp, 2.2 * damage * .1, "storm resisted as magic")
	expect(outside.hp == outside.max and b.charge == 0 and not edge.slow, "storm range and reset")
	for j in 4:
		shoot(g, b, a)
	close(edge.max - edge.hp, 4.4 * damage, "eighth attack")
	expect(g.stock.power == 10, "one 10-power payment per attack, including surge")


func voltage():
	var g = arena()
	var a = place(g, "arc", -2, 0, 6, ["chain", "reach"])
	var b = place(g, "arc", -3, 0, 6, ["chain", "reach"])
	var e = target(g, "crawler", -4, 0)
	var outside = target(g, "crawler", -6.401, 0)
	for kind in ["magic", "physical"]:
		var before = e.hp
		Weapons.hit(g, e, 100, null, 0.0, kind)
		close(before - e.hp, 120, kind + " voltage non-stacking")
	Weapons.hit(g, outside, 100, null)
	close(outside.max - outside.hp, 100, "voltage ends at range")
	g.toggle(a.i)
	g.upgrade(b.i)
	var hp = e.hp
	Weapons.hit(g, e, 100, null)
	close(hp - e.hp, 100, "offline voltage ignored")


func power_cost():
	var ballistic := {"gun":[1,1,2,3],"mortar":[5,7,10,14],"quake":[8,8,12,16]}
	for kind in ["arc", "rail", "gun", "mortar", "quake"]:
		var g = arena()
		var b = place(g, kind, -2, 0)
		var e = target(g, "brute", -4, 0)
		var t = D.types[kind]
		for level in range(1, 11):
			b.level = level
			var step = int(level >= 3) + int(level >= 6) + int(level >= 10)
			var units = t.consume + step * 2 if t.resource == "power" else ballistic[kind][step]
			expect(D.shot_cost(b) == units, "tiered shot cost %s Lv.%d" % [kind, level])
		for n in 4:
			b.level = [2, 3, 6, 10][n]
			Hull.sync(b, 1)
			var cost = t.consume + n * 2 if t.resource == "power" else ballistic[kind][n]
			var label = "%s / %d" % [kind, n]
			g.stock[t.resource] = cost - 1
			b.cd = 0
			expect(Industry.status(g, b) == "empty", "short supply " + label)
			shoot(g, b, e)
			expect(b.done == n and g.stock[t.resource] == cost - 1, "no partial payments " + label)
			g.stock[t.resource] = cost
			expect(Industry.status(g, b) == "ready", "supplied " + label)
			close(
				Industry.rates(g)[t.resource].usage,
				cost * D.burst_size(b) / D.volley_time(b),
				"rates " + label
			)
			shoot(g, b, e)
			expect(b.done == n + 1 and not g.stock[t.resource], "exact payment " + label)
			if n > 0:
				var pending = reload_state(g)
				expect(pending != null and D.shot_cost(pending.guns[0]) == cost, "restore pending " + label)
				expect(g.choose(b.i, D.choices(b)[0]) == "", "decide " + label)
				expect(D.shot_cost(b) == cost, "no second increase after choice " + label)
		g = reload_state(g)
		expect(g != null and g.guns[0].skills.size() == 3, "restore skills " + kind)
		if g and t.resource == "power":
			g.stock.power = t.consume + 5
			shoot(g, g.guns[0], g.enemies[0])
			expect(g.guns[0].done == 4, "restored cost " + kind)


func descriptions():
	expect("直径 0.8 格" in D.data.skills.grenade.desc, "grenade diameter")
	expect(D.data.skills.frost.name == "高压拦截", "intercept skill name")
	expect(D.data.skills.surge.desc == "每攻击3次，下次攻击对范围内所有敌人造成攻击力220%的法术伤害。", "surge description")
	expect(
		D.data.skills.frost.desc == "与攻击范围内其他电弧塔之间生成一条电弧线，经过电弧线的敌人移动速度降低60%，每秒造成相当于两端电弧塔攻击力20%的法术伤害。",
		"link description"
	)
	expect(D.data.skills.fork.desc == "增加两条攻击力70%的副射束，主束经过其他设施时，在其位置造成相当于磁轨炮攻击力30%的法术震爆。", "fork description")
	expect("120%" in D.data.skills.hunter.desc and "4%" in D.data.skills.hunter.desc, "hunter description")
	expect("20%" in D.data.skills.reach.desc and "不可叠加" in D.data.skills.reach.desc, "voltage description")


func _init():
	power_cost()
	descriptions()
	grenade()
	hunter()
	fork()
	surge()
	voltage()
	print("FAIL" if failures else "PASS", " ", checks, " weapon checks, ", failures, " failures")
	quit(1 if failures else 0)
