## Reveal and operate a real rich blue crystal vein. No editing of terrain,
## fog, funds or warehouse status, including during the save/load cycle.
extends "res://tests/driver.gd"
const Pipes := preload("res://sim/pipes.gd")


func run():
	app.set_process(false)
	m.prefs.reduced = true
	m.prefs.labels = true
	m.profile.grant("academy")
	var g = Battle.new(519)
	app.replace(g)
	var site := D.cell(12, 6)
	check(g.rich.has(site) and not g.seen[site], "rich crystal in the fog")
	check(not w.surface.sources.any(func(src): return src.i == site), "no hidden label or glint")
	if not g.rich.has(site):
		return
	check(g.build(690, "beacon") == "" and g.build(769, "beacon") == "", "extend real sight")
	app.consume()
	w.rig.pan_to(Vector2(12, 6))
	w.rig.zoom_by(1.65)
	app.advance_battle(.01)
	await frames(5)
	check(g.seen[site] and g.ore_name(site) == "蓝晶富矿", "scouted deposit")
	check(w.surface.sources.any(func(src): return src.i == site and src.rich), "surface uses ore grade")
	move(cell(site))
	app.advance_battle(.1)
	await frames(3)
	await shot("crystal")
	click(cell(site))
	app.after_order()
	await frames(5)
	var panel = app.hud.dashboard.inspector
	var survey = panel.body.get_node("Survey")
	check(m.selected == site and panel.header.get_node("Title").text == "蓝晶富矿", "pick the outcrop")
	check(survey.get_node("Deposit/Rate").text == "3.0 蓝晶矿 / 1.3 秒", "rich yield on deposit")
	await shot("survey")
	tap(survey.get_node("Mine"))
	app.advance_battle(.1)
	await frames(3)
	check(g.count("mine") == 1, "survey deploys miner")
	if not g.buildings.has(site):
		return
	var machine = g.buildings[site]
	var destination = Array(D.near[site]).find_custom(func(i): return not g.preview(i, "power").get("error"))
	check(destination != -1, "room for a processor")
	if destination == -1:
		return
	var station = D.near[site][destination]
	check(not g.build(station, "power"), "nearby generator")
	check(not g.lay_pipe(Pipes.gesture(g, site, station)).error, "ore feed")
	check(not g.lay_pipe(Pipes.gesture(g, station, D.HOME)).error, "long return to core")
	app.orders.select(site)
	app.after_order()
	app.advance_battle(7.5)
	await frames(6)
	check(g.stock.power > 0 and machine.done > 0, "real shipment reached the core")
	var production = panel.body.get_node("Production")
	var yield_text = production.get_node("Recipe/Product/Current/Amount")
	check(yield_text.is_visible_in_tree() and yield_text.text == "3.0 蓝晶矿", "rich amount in formula")
	check(is_equal_approx(machine.cycle, 1.3) and machine.amount == 3, "grade applied to yield")
	await shot("mine")
	move(panel.upgrade.get_global_rect().get_center())
	app.advance_battle(.1)
	await frames(4)
	var rate = production.get_node("Recipe/Product/Gain")
	check(rate.is_visible_in_tree() and rate.text == "→ 4.7 蓝晶矿", "level two includes rich multiplier")
	await shot("forecast")
	tap(panel.upgrade)
	app.advance_battle(4)
	var copy = Battle.restore(D.numbers(JSON.parse_string(JSON.stringify(g.save(), "", false, true))))
	check(copy and copy.rich == g.rich, "same ore after reload")
	if copy:
		check(is_equal_approx(copy.buildings[site].amount, 4.65), "no doubled bonus")
		check(copy.stock.power == g.stock.power and copy.packets.size() == g.packets.size(), "preserve cargo")
