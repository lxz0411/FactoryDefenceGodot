## Browser save at tick 48291 of the recorded desert campaign. Continue through
## the last wave via the game controller, including the first boss shock,
## a mid-fight JSON round trip, the orbital strike and entry into endless mode.
## Rebuild its destroyed mine and power plant with available resources. The full-health
## desert route is checked separately by campaign.gd.
extends "res://tests/driver.gd"

const STRIKE_TILE := 874
var tick := 0
var g
var peak := 0
var repairs := false
var max_flashes := 0
var locked := false


func advance_until(limit: int):
	while tick < limit and not g.ended:
		var steps := mini(27, limit - tick)
		app.advance_battle(steps * D.TICK / m.speed)
		tick += steps
		peak = maxi(peak, g.enemies.size())
		max_flashes = maxi(max_flashes, w.get_node("Effects/Light").n)
		if not repairs and not w.flights.is_empty():
			repairs = true
			print("Repair in flight at ", tick)
		var boss = app.hud.dashboard.get_node("Boss")
		if boss.visible and "锁定" in boss.get_node("Stats/Row/Bearing").text:
			locked = true
		await frames(1)
	check(tick == limit, "timeline %d" % limit)


func run():
	# Compare the same debris and muzzle flashes in the exported pack.
	seed(712)
	app.set_process(false)
	g = Battle.restore(D.load_json("res://tests/dunes.json"))
	check(g and g.mode == "dunes" and g.wave == 14 and g.kills == 2059, "load browser session")
	if not g:
		return
	m.profile.grant("campaign")
	app.replace(g)
	w.rig.overview()
	app.advance_battle(0)
	await frames(5)
	await shot("dunes-prep")
	# This v11 fixture starts with two destroyed sites. Replace them from scratch,
	# reconnect to the retained pipework and pay for one refit on each.
	check(not g.buildings.has(690) and not g.buildings.has(689), "no free legacy restoration")
	check(g.field[690] < 0 and g.field[689] > 0, "ore is still blocked, plant site is free")
	var metal = g.stock.metal
	check(not g.build(690, "mine") and not g.upgrade(690), "rebuild crystal mine")
	check(not g.build(689, "power") and not g.upgrade(689), "rebuild generator")
	check(metal - g.stock.metal == 150 and g.buildings[690].linked, "paid orders reconnect existing pipes")
	app.after_order()
	key(KEY_ENTER)
	key(KEY_T)
	key(KEY_T)
	check(g.phase == "combat" and g.wave == 15 and m.speed == 3, "engage the devourer")
	await advance_until(611)
	check(g.buildings[690].level == 2 and g.buildings[689].level == 2, "refits finished in combat")
	check(g.kills == 2136 and g.spawned == 455 and g.enemies.size() == 378, "wave 15 observation at 48902")
	var charge = app.hud.dashboard.get_node("Utilities/Orbital/Charge")
	check(
		(
			charge.material.get_shader_parameter("charge") > 0.5
			and not charge.material.get_shader_parameter("available")
		),
		"partial orbital recharge"
	)
	var meter = app.hud.dashboard.get_node("Boss")
	var stats = meter.get_node("Stats/Row")
	check(stats.get_global_rect().end.x <= meter.get_global_rect().end.x, "six-digit boss health fits")
	check(
		stats.get_node("Name").text == "巨噬沙虫" and stats.get_node("Percent").text == "100%",
		"boss identity and percentage"
	)
	await shot("dunes-boss")
	await advance_until(986)
	var boss = g.enemies.filter(func(e): return e.type == "devourer")
	check(boss.size() == 1 and is_equal_approx(boss[0].pulseIn, 10.), "15 s lock has 10 s left")
	check(boss.size() == 1 and is_equal_approx(boss[0].nearPulseIn, 4.), "independent 8 s local shock")
	check(locked, "desert boss target and countdown")
	await shot("dunes-pulse")
	var replay := JSON.stringify(g.save(), "", false, true)
	var slot = Battle.restore(D.numbers(JSON.parse_string(replay)))
	check(slot and slot.kills == g.kills and slot.field == g.field, "reload during boss attack")
	if not slot:
		return
	# JSON counts with a zero fractional part reload as integer values.
	# Dictionary equality compares their types as well as their magnitudes.
	check(slot.stock.size() == g.stock.size(), "all stock categories retained")
	for item in g.stock:
		check(slot.stock[item] == g.stock[item], "exact amount of " + item + " after reload")

	g = slot
	app.replace(slot, false, true)
	check(m.paused, "resume pauses the battlefield")
	key(KEY_SPACE)
	key(KEY_T)
	key(KEY_T)
	w.rig.overview()
	await advance_until(1530)
	key(KEY_Z)
	check(m.tool == "pulse", "orbital strike is available")
	move(cell(STRIKE_TILE))
	app.advance_battle(0)
	await frames(2)
	check(m.hover == STRIKE_TILE, "target tile under cursor")
	var fx = w.get_node("Effects")
	for layer in fx.get_children():
		if not layer is MultiMeshInstance3D:
			continue
		print(layer.name, " during target preview ", layer.n, "/", layer.capacity)
	check(charge.material.get_shader_parameter("available"), "orbital attack ready")
	await shot("dunes-aim")
	click(cell(STRIKE_TILE))
	check(g.strike_cd > 89, "strike paid and launched")
	app.advance_battle(0)
	await frames(1)
	print("Weapon flashes ", fx.light.n, "/", fx.light.capacity, " queued ", fx.combat.anim.size())
	check(fx.combat.anim.any(func(e): return e.get("orbital", false)), "orbital blast event")
	check(fx.light.n < fx.light.capacity, "orbital beam fits emission buffer")
	check(is_zero_approx(charge.material.get_shader_parameter("charge")), "orbital cooldown reset")
	await shot("dunes-strike")
	await advance_until(2109)
	check(g.kills == 2647 and g.enemies.size() == 52 and g.hp == 1000, "wave 15 observation at 50400")
	await advance_until(4181)
	check(repairs, "active repair drones")
	print("Delivered ", g.stock, " in transit ", g.packets.size())
	check(g.phase == "victory" and m.modal == "result", "victory modal")
	check(not g.trophy and not app.dialogs.get_node("Report/Reward").visible, "breaching boss drops no item")
	check(
		g.hp == 250 and g.kills == 2698 and g.lost == 1 and g.packets.size() == 5
		and is_equal_approx(g.stock.power, 1458.368) and is_equal_approx(g.stock.ammo, 230.072),
		"rebuilt power line, one breach at 52472"
	)
	check(m.profile.cleared == D.STAGES.find("polar") and m.profile.allowed("polar") and m.profile.slots.dunes == g, "victory saved")
	await frames(15)
	await shot("dunes-victory")
	tap(app.dialogs.get_node("Report/Footer/Endless"))
	await frames(2)
	check(g.endless and g.phase == "prep" and not m.modal, "endless from report")
	key(KEY_ENTER)
	app.advance_battle(0.13)
	check(
		g.wave == 16 and g.phase == "combat" and g.plan.count > 640 and g.checkpoint.endless, "begin wave 16"
	)
	await frames(2)
	await shot("dunes-endless")
	print("Peak light stamps ", max_flashes, "/", fx.light.capacity)
	print("Desert peak ", peak, ", kills ", g.kills, ", HP ", g.hp)
