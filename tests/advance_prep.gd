## Compare manual early launch with elapsed preparation, including paid levels,
## fractional timers, production and the last tick at accelerated battle speed.
extends "res://tests/driver.gd"
const Hull := preload("res://sim/maintenance.gd")


func run():
	app.set_process(false)
	var g = Battle.new(712)
	var i := D.cell(-2, 0)
	g.stock.metal = 400
	check(not g.build(i, "gun"), "can build test gun")
	for job in 4:
		check(not g.upgrade(i), "reserve a job")
	g.strike_cd = 14.5
	g.repair_cd = 3.5
	g.guns[0].cd = 11.0
	g.next_in = 7.25
	app.replace(g)
	var funds = g.stock.metal
	m.paused = true
	key(KEY_ENTER)
	check(g.time == 0 and g.guns[0].upgrade.remaining == 2, "paused launch has no side effects")
	m.paused = false
	key(KEY_ENTER)
	check(g.phase == "combat" and g.wave == 1 and g.spawned == 0 and g.elapsed == 0, "no pre-spawn")
	var b = g.guns[0]
	check(is_equal_approx(g.time, 7.25), "skip the exact fractional wait")
	check(is_equal_approx(g.strike_cd, 7.25) and g.repair_cd == 0, "both core cooldowns advance and clamp")
	check(is_equal_approx(b.cd, 3.75), "tower fire timer")
	check(
		b.level == 3 and D.choices(b) and is_equal_approx(b.upgrade.remaining, 2.75),
		"carry rest to level four"
	)
	check(g.stock.metal == funds + D.early(7.25), "original launch bonus, charged exactly once")
	var snapshot = g.save()
	key(KEY_ENTER)
	check(snapshot == g.save(), "repeated launch does not double-advance")
	var retry = Battle.restore(g.checkpoint)
	check(
		retry and retry.time == 0 and retry.guns[0].level == 1 and retry.stock.metal == funds,
		"pre-skip checkpoint"
	)
	g.spawned = g.plan.count
	m.speed = 3
	app.refresh()
	var indicator = app.hud.dashboard.get_node("StatusBar/Actions/Speed/Value")
	check(indicator.text == "3×", "accelerated indicator")
	app.advance_battle(.12)
	check(
		g.phase == "prep" and is_equal_approx(g.next_in, float(D.rules.prep)), "no fast ticks leak into rest"
	)
	check(m.speed == 1, "wave clear restores normal play speed")
	check(indicator.text == "1×", "indicator resets on the first rest frame")
	app.advance_battle(.1)
	check(is_equal_approx(g.next_in, D.rules.prep - .1), "normal speed throughout rest")
	verify_partial_job()
	verify_industry()
	verify_full_rest("late_basin")
	verify_full_rest("dunes")
	verify_drones()
	verify_growth()


func verify_partial_job():
	var g = Battle.new(712)
	var i = D.cell(-2, 0)
	g.build(i, "arc")
	for j in 3:
		check(not g.upgrade(i), "paid level after a partial tick")
	g.guns[0].upgrade.remaining = .012
	g.next_in = 3.237
	var real = Battle.restore(g.save())
	g.start_wave()
	var b = g.guns[0]
	check(b.level == 3 and D.choices(b), "unresolved choice after a partial tick")
	check(is_equal_approx(b.upgrade.remaining, 4.775), "all fractions reach the next paid level")
	for j in 97:
		real.step()
	real.step(3.237 - 97 * D.TICK)
	check(is_equal_approx(real.guns[0].upgrade.remaining, 4.775), "same timer after ordinary elapsed time")


func verify_industry():
	var g = Battle.restore(D.load_json("res://tests/late_basin.json"))
	g.next_in = 13.0
	g.stock.ammo = 0
	g.stock.power = 0
	g.repair_cd = 17.0
	g.strike_cd = 14.0
	var real = Battle.restore(g.save())
	var clock = Time.get_ticks_usec()
	g.start_wave()
	print("late battle 13-second skip in ", (Time.get_ticks_usec() - clock) / 1000.0, "ms")
	for j in 390:
		real.step()
	check(g.phase == real.phase and g.wave == real.wave and real.wave == 15, "same start")
	check(g.packets == real.packets and g.transit == real.transit, "deliveries match ordinary preparation")
	for key_name in g.stock:
		if key_name != "metal":
			check(g.stock[key_name] == real.stock[key_name], key_name + " reserves match")
	check(g.stock.ammo > 0 or g.stock.power > 0, "connected plants produced during skipped time")
	check(g.repair_cd == real.repair_cd and g.strike_cd == real.strike_cd, "ready timers match frame ticks")
	for p in g.plants:
		var q = real.buildings[p.i]
		check(q.done == p.done and q.progress == p.progress, "machine and mine match")


func verify_full_rest(name: String):
	var g = Battle.restore(D.load_json("res://tests/" + name + ".json"))
	g.next_in = float(D.rules.prep)
	g.repair_cd = D.rules.repairCooldown
	g.strike_cd = 60.0
	g.guns[0].cd = 1.7
	var jobs := 0
	for b in g.guns:
		if g.upgrade(b.i) == "":
			jobs += 1
			if g.upgrade(b.i) == "":
				jobs += 1
		if jobs >= 8:
			break
	var real = Battle.restore(g.save())
	var clock = Time.get_ticks_usec()
	g.start_wave()
	print(
		"Skip ",
		name,
		" ",
		g.buildings.size(),
		" buildings, ",
		jobs,
		" fees, ",
		(Time.get_ticks_usec() - clock) / 1000.0,
		" ms"
	)
	for j in roundi(D.rules.prep / D.TICK):
		real.step()
	check(real.phase == "combat" and real.wave == g.wave, "ready after a full rest")
	check(
		g.time == real.time and g.strike_cd == real.strike_cd and g.repair_cd == real.repair_cd,
		"timers match"
	)
	check(g.packets == real.packets and g.transit == real.transit, "all late wave shipments")
	real.credit("metal", D.early(D.rules.prep))
	for key_name in g.stock:
		check(real.stock[key_name] == g.stock[key_name], "late supplies " + key_name)
	for b in g.buildings.values():
		var other = real.buildings[b.i]
		check(b.level == other.level and b.hp == other.hp and b.spent == other.spent, "late work results")
		check(
			b.get("upgrade") == other.get("upgrade") and b.get("upgradeQueue") == other.get("upgradeQueue"),
			"late work remaining"
		)
		check(
			(
				b.progress == other.progress
				and b.cd == other.cd
				and b.get("repairClock") == other.get("repairClock")
			),
			"late machines"
		)


func verify_drones():
	var g = Battle.new(712, "dunes")
	var i = D.cell(-2, 1)
	var j = D.cell(-2, 2)
	g.buildings[i] = Hull.building(i, "wall")
	g.buildings[j] = Hull.building(j, "repair")
	g.buildings[i].hp = 50
	g.update_world()
	g.next_in = 3.1
	g.start_wave()
	check(g.buildings[i].hp == 50 + D.rules.droneHeal * 3 * 3, "three actual drone cycles")


func verify_growth():
	var g = Battle.new()
	for key_name in ["gun", "arc", "rail", "mortar"]:
		var b = Hull.building(D.cell(2, 0), key_name)
		var base_attack = {"gun": 8.5, "arc": 26.0, "rail": 70.0, "mortar": 54.0}[key_name]
		check(is_equal_approx(g.damage_of(b), base_attack), key_name + " base")
		for lv in range(2, 11):
			b.level = lv
			var n = D.curve(lv).steps
			var bonus = 1.04 if key_name in ["gun", "arc"] else 1.0
			var expected = D.js_round(base_attack * (1.0 + bonus * (.16 * n + .008 * n * n)))
			check(g.damage_of(b) == expected, key_name + " growth " + str(lv))
