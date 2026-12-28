extends "res://tests/driver.gd"
const Hull := preload("res://sim/maintenance.gd")
var inspector
var body
var footer
var g


func build(type):
	for i in g.seen.size():
		if g.seen[i] and not g.buildings.has(i) and not g.preview(i, type).get("error"):
			if app.orders.placed(i, type):
				app.orders.select(i)
				return g.buildings.get(i)
	check(false, "Could not place " + type)
	return null


func display(id: String):
	app.after_order()
	await frames(4)
	check(inspector.visible and inspector.box().size.y > 110, id + " is visible")
	print("CHECK ", id, " bounds ", inspector.box(), " content ", body.size, " tray ", footer.size)
	await shot("unit-" + id)


func run():
	app.profile.grant("campaign")
	g = Battle.new(712, "campaign")
	app.replace(g)
	m.paused = true
	inspector = app.hud.dashboard.inspector
	body = inspector.body
	footer = inspector.footer
	click(cell(D.HOME))
	await display("core")
	tap(footer.get_node("Upgrade"))
	check(g.core_level == 1, "core upgrade requires matrix")
	g.collected.append(g.terrain.find("cache"))
	g.hp -= 300
	app.refresh()
	await frames(3)
	tap(footer.get_node("Upgrade"))
	check(g.core_level == 2 and g.matrices == 0, "core upgrade")
	tap(footer.get_node("Repair"))
	check(g.hp == 900 and g.repair_cd == 20, "repair cooldown")
	await display("repair")
	key(KEY_ESCAPE)
	g.stock.metal = 415
	var gun = build("gun")
	if not gun:
		return
	await display("gun")
	var battery = body.get_node("Battery")
	var caption = battery.get_node("PriorityTitle")
	check(caption.text == "设置攻击优先级" and caption.is_visible_in_tree(), "priority group label")
	check(caption.get_global_rect().end.y <= battery.get_node("Priorities").global_position.y, "above options")
	check(not battery.has_node("Weapon/Range") and not battery.has_node("Weapon/Interval"), "compact tower")
	check(not body.get_node("Status/Facts").visible, "no shot statistics")
	tap(body.get_node("Battery/Priorities/Strong"))
	check(gun.get("priority") == "strong", "tower targeting")
	tap(footer.get_node("Actions/Power"))
	check(gun.off, "turn off")
	tap(footer.get_node("Actions/Power"))
	check(not gun.off, "turn on")
	tap(footer.get_node("Upgrade"))
	check(gun.has("upgrade"), "begin upgrade")
	await display("work")
	for j in 65:
		g.step()
	app.after_order()
	check(gun.level == 2, "finish upgrade")
	key(KEY_U)
	for j in 320:
		g.step()
	app.after_order()
	check(gun.level == 3 and not D.choices(gun).is_empty(), "first skill tier")
	await display("skills")
	tap(body.get_node("Battery/Options/Choice0"))
	check(gun.skills == ["burst"], "specialize")
	await display("burst")
	var feedback = app.hud.get_node("Feedback")
	var token = battery.get_node("Tokens/Slot0")
	var before = feedback.queue.duplicate(true)
	move(token.get_global_rect().get_center())
	app.refresh()
	await frames(2)
	check(token.get_meta("hint") == "info/burst", "hover hint remains available")
	tap(token)
	check(feedback.queue == before, "equipped token never posts another notice")
	key(KEY_DELETE)
	check(not g.buildings.has(gun.i), "recycle")
	var depot = build("depot")
	await display("depot")
	tap(body.get_node("Utility/Cargo/Metal"))
	check(depot.get("cargo") == "metal", "assign cargo")
	await display("cargo")
	m.selected = g.terrain.find("iron")
	await display("ore")
	var rock = g.terrain.find(D.data.clearable[0])
	if rock >= 0:
		app.orders.select(rock)
		await display("terrain")
	if build("mine"):
		await display("mine")
	if build("ammo"):
		await display("ammo")
	app.command("stock/metal")
	await display("stock")
	app.command("foe")
	await display("wave")
	tap(inspector.header.get_node("Dismiss"))
	check(m.panel == "" and not inspector.visible, "dismiss inspector")
	g = Battle.restore(D.load_json("res://tests/late_basin.json"))
	app.replace(g)
	m.paused = true
	w.rig.overview()
	app.command("foe")
	await display("manifest")
	app.command("stock/ammo")
	await display("logistics")
	app.orders.cancel()
	g = Battle.new(712, "dunes", {"towers": D.towers, "tactics": ["repair", "depot", "beacon"]})
	app.replace(g)
	m.paused = true
	var base = build("wall")
	check(g.build(base.i, "repair") == "", "mount repair unit")
	app.orders.select(base.i)
	await display("station")
	var repair_value = body.get_node("Utility/Healing/Right/Value")
	check(repair_value.text == "5 生命 / 秒", "base repair speed per drone")
	g.core_level = 3
	g.update_world()
	app.refresh()
	check(repair_value.text == "7 生命 / 秒", "repair building reflects core level")
	app.command("recycle")
	check(g.buildings[base.i].type == "wall", "station removal preserves wall")

	await repair_display()


func repair_display():
	g = Battle.new(712, "dunes")
	var i := D.cell(-2, 0)
	var station := D.cell(-2, 2)
	check(g.build(i, "gun") == "" and g.build(station, "repair") == "", "tower in service area")
	if not g.buildings.has(station):
		return
	app.replace(g)
	m.paused = true
	var b = g.buildings[i]
	g.upgrade(i)
	g.upgrade(i)
	app.orders.select(i)
	app.after_order()
	await frames(4)
	var mesh = w.surface.facilities.buffers
	var status = body.get_node("Status/Text")
	var hp = body.get_node("Hull/HP/Right/Value")
	check(inspector.progress.visible and inspector.enqueue.visible, "prepaid upgrade visible")
	Hull.shock(g, -2, 0, .1, 100)
	await display("wreck")
	check(status.text.contains("已摧毁") and hp.text == "0 / 100", "destroyed readout")
	check(mesh["wreck-gun"].n == 1 and mesh.gun.n == 0, "wreck replaces tower")
	for j in 4:
		Hull.step(g, 1.)
	await display("repairing")
	check(status.text.contains("60%") and hp.text == "60 / 100", "partial repair readout")
	check(mesh["wreck-gun"].n == 1 and mesh.gun.n == 0, "partial repair keeps the wreck")
	check(not inspector.progress.visible and not inspector.enqueue.visible, "queue hidden while disabled")
	check(not inspector.upgrade.visible and not footer.get_node("Actions/Power").visible, "no early restart")
	check(not body.get_node("Battery/Priorities").visible, "no inactive targeting")
	check(b.upgrade.remaining == 2 and g.field[i] > 0, "paused work and walkable tile")
	for j in 3:
		Hull.step(g, 1.)
	await display("restored")
	check(hp.text == "100 / 100" and inspector.progress.visible, "resume at full HP")
	check(mesh["wreck-gun"].n == 0 and mesh.gun.n == 1, "repaired tower model returns")
	check(inspector.enqueue.visible and b.upgrade.remaining == 2 and g.field[i] < 0, "queue and collision back")
