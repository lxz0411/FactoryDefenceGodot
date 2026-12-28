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
	app.command("recycle")
	check(g.buildings[base.i].type == "wall", "station removal preserves wall")
