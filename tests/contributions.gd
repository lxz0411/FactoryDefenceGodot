## A single bounty can credit several towers. Use real battles for migration,
## salvage, in-flight damage, refit refunds and the two-ended passive link.
extends "res://tests/arsenal.gd"


func fees():
	var targets := [18, 21, 24, 27, 30, 33, 36, 40, 45]
	var total := {"gun": 755, "mortar": 850, "arc": 810, "rail": 920, "quake": 810}
	for j in targets.size():
		expect(D.curve(j + 1).xp == targets[j], "participation threshold %d" % (j + 1))
	for kind in total:
		var b = {"type": kind, "level": 1}
		var paid := 0
		for lv in range(1, 10):
			var fee := D.cost(b, lv)
			expect(fee == D.data.upgrades[kind][lv - 1], "queue price %s %d" % [kind, lv])
			paid += fee
		expect(paid == total[kind], "full manual cost " + kind)
		expect(D.max_level(b, 1) == 10, "tower cap independent of core " + kind)
	for kind in D.data.upgrades:
		var fees = D.data.upgrades[kind]
		for j in range(1, fees.size()):
			expect(fees[j] > fees[j - 1], "increasing fees " + kind)
		expect(fees[-1] - fees[-2] > fees[1] - fees[0], "steeper late fees " + kind)
		if kind not in D.towers:
			expect(D.upgrade_price(kind, 10) == 2 * fees[-1] - fees[-2], "extended prices " + kind)
	var g = Battle.new(712)
	expect(g.core_cost == 100, "opening core fee")
	g.core_level = 4
	expect(g.core_cost == 295, "core curve")


func sharing():
	var g = arena()
	g.stock.metal = 150
	var a = place(g, "gun", -2, 0)
	var b = place(g, "arc", 2, 0)
	var other = place(g, "mortar", 0, 2)
	var e = target(g, "crawler", 0, 3)
	e.hp = 43
	for j in 5:
		Weapons.hit(g, e, 1, a)
	Weapons.hit(g, e, 8, b)
	expect(g.kills == 0 and a.kills == 0 and b.kills == 0, "no credit before death")
	g = reload_state(g)
	expect(g != null, "reload assisted target")
	if not g:
		return
	a = g.buildings[a.i]
	b = g.buildings[b.i]
	e = g.enemies[0]
	Weapons.hit(g, e, 30, null)
	Weapons.hit(g, e, 60, b)
	expect(a.kills == 1 and b.kills == 1 and a.xp == 1 and b.xp == 1, "strike finisher shares credit")
	expect(g.buildings[other.i].kills == 0, "nonparticipant")
	expect(g.kills == 1 and g.stock.metal == 151 and g.streak == 1, "one global kill, reward and combo")
	var goal = D.curve(1).xp
	for j in goal - 2:
		e = target(g, "crawler", 1, -2)
		e.hp = 4
		Weapons.hit(g, e, 1, b)
		Weapons.hit(g, e, 3, a)
	expect(a.xp == goal - 1 and b.xp == goal - 1, "just before shared promotion")
	expect(g.upgrade(a.i) == "" and g.upgrade(a.i) == "", "prepay two")
	var cash = g.stock.metal
	e = target(g, "crawler", 0, 3)
	Weapons.hit(g, e, 2, a)
	Weapons.hit(g, e, 60000, b)
	expect(a.level == 2 and b.level == 2 and a.xp == 0 and b.xp == 0, "both advance on the same kill")
	expect(
		a.get("upgrade") and a.upgrade.cost == D.cost(a) and not a.get("upgradeQueue"), "resume next paid job"
	)
	expect(g.stock.metal == cash + D.cost(a, 1) + 1, "one paid job refunded plus one bounty")
	expect(a.kills == goal and b.kills == goal and g.kills == goal, "shared takedown counts")
	e = target(g, "crawler", 2, 2)
	Weapons.hit(g, e, 5, b)
	var i = b.i
	g.terrain[i] = null
	for unit in g.enemies:
		unit.to = D.cell(-3, 1)
	expect(g.sell(i) == "" and g.build(i, "arc") == "", "replacement tower")
	Weapons.hit(g, e, 60000, null)
	expect(g.buildings[i].kills == 0, "no inherited assists at reused address")
	e = target(g, "crawler", 2, 2)
	Weapons.hit(g, e, 5, g.buildings[i])
	e.from = D.cell(2, 0)
	e.to = D.cell(1, 0)
	e.progress = .99
	e.speed = 1.3
	g.move(D.TICK)
	expect(g.buildings[i].kills == 0 and g.lost == 1, "leaks never grant assists")


func late_damage():
	var g = arena()
	var a = place(g, "gun", -2, 0)
	var b = place(g, "quake", -3, 1, 3, ["aftershock"])
	var e = target(g, "crawler", -4, 0)
	a.xp = D.curve(1).xp - 1
	a.kills = a.xp
	e.hp = g.damage_of(b) + 5
	Weapons.hit(g, e, 1, a)
	shoot(g, b, e)
	a.hp = 0
	Hull.reconcile(g, a)
	expect(e.hp == 4. and not g.kills, "only the delayed pulse kills")
	for k in 6:
		Weapons.engage(g, D.TICK)
	expect(
		a.hp == 0 and a.wreck and a.level == 2 and a.xp == 0,
		"late assist earns a level without repairing a wreck"
	)
	expect(a.kills == D.curve(1).xp and b.kills == 1 and b.xp == 1 and g.kills == 1, "one per participating tower")
	g.enemies.clear()
	e = target(g, "crawler", -4, 0)
	e.hp = g.damage_of(b) + 4
	e.to = D.cell(-4, 0)
	shoot(g, b, e)
	var i = b.i
	g.terrain[i] = null
	g.loadout.towers = ["gun", "quake"]
	g.stock.metal = 300
	expect(g.sell(i) == "" and g.build(i, "quake") == "", "replace pending echo source")
	if not g.buildings.has(i):
		return
	g.stock.ammo = 0
	for k in 6:
		Weapons.engage(g, D.TICK)
	expect(g.kills == 2 and g.buildings[i].kills == 0, "old echo cannot credit replacement")


func legacy():
	var g = arena()
	var b = place(g, "gun", -2, 0)
	g.stock.metal = 100
	expect(g.upgrade(b.i) == "" and g.upgrade(b.i) == "", "old queued orders")
	# The previous release charged 20 and 25 for the same two jobs.
	b.upgrade.cost = 20
	b.upgradeQueue[0] = 25
	b.spent = 105
	g.stock.metal = 55
	b.xp = 33
	b.kills = 33
	var before = g.stock.metal
	var saved = g.save()
	g = Battle.restore(saved)
	expect(g != null, "valid prior queue")
	if not g:
		return
	b = g.guns[0]
	expect(b.kills == 33 and b.level == 2 and b.xp == 15, "old progress qualifies without extra kill")
	expect(g.stock.metal == before + 20 and b.spent == 85 and b.upgrade.cost == 25, "refund honors old price")
	expect(reload_state(g).stock.metal == g.stock.metal, "migration only once")
	# A late-game v14 save can cross several thresholds at once. Preserve
	# remaining progress and unclaimed specializations through the next save.
	var prior = arena()
	var older = place(prior, "gun", -2, 0)
	older.level = 5
	older.hp = 500
	older.maxHp = 500
	older.skills = ["burst"]
	older.xp = 149
	older.kills = 149
	var updated = reload_state(prior)
	var promoted = updated.guns[0]
	expect(promoted.level == 9 and promoted.xp == 10, "carry surplus through earned levels")
	expect(promoted.kills == 149 and promoted.hp == 900 and D.choices(promoted), "keep health and pending tier")
	var again = reload_state(updated)
	expect(again.guns[0].level == 9 and again.guns[0].xp == 10, "no second promotion on reload")


func _init():
	fees()
	sharing()
	late_damage()
	legacy()
	print("FAIL" if failures else "PASS", " ", checks, " contribution checks, ", failures, " failures")
	quit(int(failures > 0))
