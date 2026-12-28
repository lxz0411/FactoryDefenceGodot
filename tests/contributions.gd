## A single bounty can credit several towers. Use real battles for migration,
## salvage, in-flight damage, refit refunds and the two-ended passive link.
extends "res://tests/arsenal.gd"


func fees():
	var old = {"gun": 60, "mortar": 95, "arc": 85, "rail": 125}
	for lv in range(1, 11):
		expect(D.curve(lv).xp == lv * 30, "kills for each tier %d" % lv)
		for kind in old:
			var former := ceili(old[kind] * (.15 + .025 * D.curve(lv).steps) / 5.0) * 5
			expect(
				D.cost({"type": kind, "level": lv}) == former + 10,
				kind + " previous price plus ten " + str(lv)
			)
		if "quake" in D.towers:
			expect(D.cost({"type": "quake", "level": lv}) == lv * 10, "seismic schedule")
	expect(D.cost({"type": "power", "level": 1}) == 50, "plant excluded")
	expect(D.cost({"type": "ammo", "level": 2}) == 75, "factory step unchanged")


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
	for j in 28:
		e = target(g, "crawler", 1, -2)
		e.hp = 4
		Weapons.hit(g, e, 1, b)
		Weapons.hit(g, e, 3, a)
	expect(a.xp == 29 and b.xp == 29, "just before shared promotion")
	expect(g.upgrade(a.i) == "" and g.upgrade(a.i) == "", "prepay two")
	var cash = g.stock.metal
	e = target(g, "crawler", 0, 3)
	Weapons.hit(g, e, 2, a)
	Weapons.hit(g, e, 60000, b)
	expect(a.level == 2 and b.level == 2 and a.xp == 0 and b.xp == 0, "both advance at thirty")
	expect(
		a.get("upgrade") and a.upgrade.cost == D.cost(a) and not a.get("upgradeQueue"), "resume next paid job"
	)
	expect(g.stock.metal == cash + 21, "one 20-alloy refund plus one bounty")
	expect(a.kills == 30 and b.kills == 30 and g.kills == 30, "shared takedown counts")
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
	a.xp = 29
	a.kills = 29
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
	expect(a.kills == 30 and b.kills == 1 and b.xp == 1 and g.kills == 1, "one per participating tower")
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
	b.upgrade.cost = 10
	b.upgradeQueue[0] = 15
	b.spent = 85
	b.xp = 33
	b.kills = 33
	var before = g.stock.metal
	var saved = g.save()
	g = Battle.restore(saved)
	expect(g != null, "valid prior queue")
	if not g:
		return
	b = g.guns[0]
	expect(b.kills == 33 and b.level == 2 and b.xp == 3, "old progress qualifies without extra kill")
	expect(g.stock.metal == before + 10 and b.spent == 75 and b.upgrade.cost == 15, "refund honors old price")
	expect(reload_state(g).stock.metal == g.stock.metal, "migration only once")


func _init():
	fees()
	sharing()
	late_damage()
	legacy()
	print("FAIL" if failures else "PASS", " ", checks, " contribution checks, ", failures, " failures")
	quit(int(failures > 0))
