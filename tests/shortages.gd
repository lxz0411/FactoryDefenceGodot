## All resource prices turn red independently, even while another requirement
## is missing or the action is on cooldown. Exercise both transitions.
extends "res://tests/driver.gd"


func price(label: Label, short: bool):
	var color = label.get_theme_color("font_color")
	var red = color.r > .90 and color.g < .5 and color.b < .5
	check(label.is_visible_in_tree(), "price displayed " + str(label.get_path()))
	check(red == short, "red=%s in %s, got %s" % [str(short), str(label.get_path()), color.to_html()])


func run():
	app.set_process(false)
	var g = Battle.new(712)
	app.replace(g)
	m.paused = true
	var dash = app.hud.dashboard
	var panel = dash.inspector
	var purchase = panel.upgrade
	var repair = panel.footer.get_node("Repair/Cost")
	g.hp -= 400
	app.orders.select(D.HOME)
	g.stock.metal = 99.999
	app.after_order()
	app.advance_battle(0)
	await frames(4)
	price(purchase.get_node("Cost"), true)
	price(purchase.get_node("Count"), true)
	price(repair, true)
	await shot("red-core")
	g.stock.metal = 100
	app.advance_battle(.016)
	price(purchase.get_node("Cost"), false)
	price(purchase.get_node("Count"), true)
	price(repair, false)
	tap(panel.footer.get_node("Repair"))
	await frames(2)
	check(g.repair_cd > 0 and g.stock.metal == 0, "paid repair")
	price(repair, true)
	g.collected.append(g.terrain.find("cache"))
	g.stock.metal = 130
	app.refresh()
	price(purchase.get_node("Count"), false)
	price(purchase.get_node("Cost"), false)
	price(repair, true)
	g.stock.metal = 150
	app.advance_battle(.016)
	price(repair, false)
	var i = D.cell(-2, 0)
	check(not g.build(i, "gun"), "deploy gun")
	app.orders.select(i)
	g.stock.metal = 0
	app.after_order()
	app.advance_battle(0)
	price(purchase.get_node("Cost"), true)
	price(panel.body.get_node("Battery/Weapon/Cost/Right/Value"), true)
	g.stock.metal = D.cost(g.guns[0])
	g.stock.ammo = D.types.gun.consume
	app.advance_battle(.016)
	price(purchase.get_node("Cost"), false)
	price(panel.body.get_node("Battery/Weapon/Cost/Right/Value"), false)
	key(KEY_U)
	var fee = panel.footer.get_node("Continue/Cost")
	price(fee, true)
	await frames(2)
	await shot("red-queue")
	g.stock.metal = D.cost(g.guns[0], 2)
	app.advance_battle(.016)
	price(fee, false)
	for test in [
		["iron", "Mine"], [g.terrain.filter(func(kind): return kind in D.data.clearable)[0], "Charge"]
	]:
		var cell_id = g.terrain.find(test[0])
		check(cell_id >= 0, "on map " + test[0])
		if cell_id == -1:
			continue
		app.orders.select(cell_id)
		var amount = panel.body.get_node("Survey/" + test[1] + "/Price")
		g.stock.metal = 0
		app.refresh()
		price(amount, true)
		g.stock.metal = 400
		app.refresh()
		price(amount, false)
	app.orders.set_tool("gun")
	g.stock.metal = 0
	app.after_order()
	app.advance_battle(0)
	price(dash.get_node("Tool/Message"), true)
	g.stock.metal = D.types.gun.cost
	app.refresh()
	price(dash.get_node("Tool/Message"), false)
	app.orders.set_tool("wall")
	var path = [D.cell(-2, 1), D.cell(-2, 2), D.cell(-2, 3)]
	g.stock.metal = 2 * D.types.wall.cost
	m.preview = preload("res://sim/construction.gd").wall_plan(g, path)
	check(m.preview.filled.size() == 2 and m.preview.get("shortage", false), "third wall exceeds budget")
	app.refresh()
	price(dash.get_node("Tool/Message"), true)
	m.preview = preload("res://sim/construction.gd").wall_plan(g, [i, path[0], path[1]])
	check(m.preview.skipped == [i], "occupied site is skipped")
	app.refresh()
	price(dash.get_node("Tool/Message"), false)
	app.orders.enter_deck()
	g.stock.metal = 1
	m.preview = {"price": 3, "changes": [0, 1, 2], "error": "合金不足"}
	app.refresh()
	price(dash.get_node("Pipe/Price"), true)
	g.stock.metal = 3
	m.preview.error = ""
	app.refresh()
	price(dash.get_node("Pipe/Price"), false)
