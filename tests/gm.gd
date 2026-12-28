## Play through both tutorials with the optional grant, then exercise a live, paused queue.
extends "res://tests/tutorials.gd"
const Industry := preload("res://sim/industry.gd")
const Hull := preload("res://sim/maintenance.gd")
const Profile := preload("res://game/profile.gd")


func settings(enable: bool):
	if m.in_menu:
		key(KEY_ESCAPE)
	else:
		tap(app.hud.dashboard.get_node("StatusBar/Actions/Settings"))
	await frames(3)
	var panel = app.dialogs.get_node("Settings")
	check(panel.visible, "settings shown")
	var toggle = panel.get_node("GM")
	check(toggle.button_pressed != enable, "initial GM switch")
	tap(toggle)
	await frames(2)
	check(m.prefs.gm == enable and toggle.button_pressed == enable, "change GM setting")
	if enable:
		await shot("storm-settings")
	key(KEY_ESCAPE)
	await frames(2)


func check_grant(g):
	for id in D.data.stock:
		check(g.stock[id] == 9999 and g.cap[id] >= 9999, id + " replenished")
	check(g.matrices == 9999 and g.instant_refits, "matrices and instant finish")


func run():
	app.set_process(false)
	m.prefs.reduced = true
	app.apply_preferences()
	var gm = app.hud.dashboard.get_node("StatusBar/Actions/GM")
	var mode_gm = app.levels.get_node("Board/Progress/GM")
	check(not m.prefs.get("gm") and not Profile.new("").prefs.get("gm"), "default off")
	key(KEY_ENTER)
	await frames(3)
	check(not mode_gm.visible, "level button hidden")
	app.levels._on_action("gm")
	app.levels._pass_stage(1)
	check(not app.levels.gm and m.profile.cleared == 0, "hidden command cannot grant progress")
	key(KEY_ESCAPE)
	await frames(2)
	await settings(true)
	key(KEY_ENTER)
	await frames(3)
	check(mode_gm.is_visible_in_tree() and not app.levels.gm, "setting exposes button only")
	for stage in ["academy", "range"]:
		key(KEY_ENTER)
		await frames(2)
		key(KEY_ENTER)
		await frames(3)
		check(gm.is_visible_in_tree() and not m.game.instant_refits, stage + " fresh")
		tap(gm)
		await frames(2)
		check_grant(m.game)
		if not await play_lesson(stage):
			return
	check(m.profile.cleared == 2, "lessons finish with grant")
	var g = Battle.new(712)
	app.replace(g)
	m.paused = true
	var i := D.cell(-2, 0)
	var f := D.cell(2, 0)
	check(g.build(i, "arc") == "" and g.build(f, "ammo") == "", "place tower and factory")
	if not g.buildings.has(i) or not g.buildings.has(f):
		return
	var gun = g.buildings[i]
	var plant = g.buildings[f]
	plant.buffer = 3
	for j in 5:
		check(g.upgrade(i) == "", "enqueue")
	check(g.upgrade(f) == "", "start factory")
	app.consume()
	app.refresh()
	await frames(2)
	var spent = gun.spent
	tap(gm)
	await frames(2)
	check_grant(g)
	check(g.time == 0 and g.wave == 0 and gun.spent == spent, "no time jump or double charge")
	check(gun.level == 6 and not gun.has("upgradeQueue") and not gun.get("upgrade"), "drain paid queue")
	check(plant.level == 2 and not plant.get("upgrade"), "factory completed")
	check(not g.collected and g.terrain.count("cache") == 14, "no fake caches")
	check(g.upgrade(D.HOME) == "" and g.matrices == 9998, "spend matrix")
	var price = D.cost(gun)
	var metal = g.stock.metal
	check(g.upgrade(i) == "" and gun.level == 7 and g.stock.metal == metal - price, "instant paid refit")
	check(not g.choose(i, "frost") and not g.choose(i, "reach"), "delayed specializations")
	app.orders.select(i)
	app.refresh()
	await frames(3)
	check(gm.is_visible_in_tree(), "HUD button")
	move(Vector2(80, 200))
	await frames(3)
	await shot("storm-gm")
	tap(gm)
	await frames(2)
	g.update_world(true)
	check_grant(g)
	var snapshot = D.numbers(JSON.parse_string(JSON.stringify(g.save(), "", false, true)))
	var restored = Battle.restore(snapshot)
	check(restored != null and restored.core_level == 2, "GM core saved")
	if restored:
		check_grant(restored)
		check(restored.buildings[f].buffer == 3, "factory stock stays in place")
	for key in ["instant", "reserve", "matrixGrant"]:
		var bad = snapshot.duplicate(true)
		bad.gm[key] = -1
		check(not Battle.restore(bad), "reject invalid grant " + key)
	plant.route = [f, D.cell(1, 0)]
	plant.buffer = 0
	g.stock.ammo = 0
	var remaining = g.gm.reserve.iron
	Industry.step(g, D.TICK)
	check(plant.loaded and g.gm.reserve.iron == remaining - D.recipes.ammo.required, "process granted ore")
	await settings(false)
	check(not gm.visible and not g.instant_refits, "turn off")
	g.stock.metal = 500
	app.command("gmGrant")
	check(g.stock.metal == 500 and not g.instant_refits, "inactive command")
	check(g.upgrade(i) == "" and gun.has("upgrade"), "normal refit after switch off")
	if restored:
		app.replace(restored)
		check(not restored.instant_refits and restored.stock.metal == 9999, "resume with GM turned off")
	var normal = Battle.new()
	check(normal.cap.ammo < 9999 and not normal.save().has("gm"), "ordinary save unaffected")
	app.open_menu(true)
	check(not mode_gm.visible, "selector hidden after switch off")
