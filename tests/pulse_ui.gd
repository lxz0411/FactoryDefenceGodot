## Use the production scene, label pool and effect layers with deterministic
## contacts. No input, screenshots, events or progress leave the test profile.
extends "res://tests/driver.gd"
const Hull := preload("res://sim/maintenance.gd")
const Weapons := preload("res://sim/weapons.gd")
const Waves := preload("res://sim/waves.gd")


func tower(g, kind, x, z, level, skills):
	var b = Hull.building(D.cell(x, z), kind)
	b.level = level
	b.skills = skills
	Hull.sync(b, 1)
	g.buildings[b.i] = b
	return b


func contact(g, kind, x, z):
	g.spawn({"type": kind, "source": D.cell(x, z), "offset": 0.0, "v": 0.0})
	var e = g.enemies.back()
	e.max = maxi(2000, e.max)  # Keep all four targets alive after a level ten beam.
	e.hp = e.max * 0.8
	return e


func paint(g, count: int):
	for j in count:
		w.render(g, 1.0 / 60, m.world_state(1.0 / 60))
		app.hud.refresh(m, w, 1.0 / 60, true)
		await process_frame


func check_copy(label: Label, card: Control, id: String):
	check(label.text == D.data.skills[id].desc, "description " + id)
	check(label.get_visible_line_count() >= label.get_line_count(), "all lines " + id)
	check(label.get_global_rect().end.y <= card.get_global_rect().end.y + 1, "inside card " + id)


func copy_test():
	var g = Battle.new(712)
	var a = tower(g, "arc", -3, -1, 3, [])
	var r = tower(g, "rail", -2, 0, 6, ["wide"])
	g.update_world()
	app.replace(g)
	var dashboard = app.hud.dashboard
	var panel = dashboard.inspector
	var battery = panel.body.get_node("Battery")
	var scroll = panel.get_node("Panel/Scroll")
	for scenario in [
		[a, 3, []], [a, 6, ["frost"]], [r, 6, ["wide"]], [r, 10, ["wide", "hunter"]], [a, 3, []]
	]:
		var b = scenario[0]
		b.level = scenario[1]
		b.skills = scenario[2]
		g.update_world()
		app.orders.select(b.i)
		app.after_order()
		await frames(6)
		for j in 2:
			var card = battery.get_node("Options/Choice" + str(j))
			check_copy(card.get_node("Details"), card, D.choices(b)[j])
		check(
			not battery.get_node("Options/Choice0").get_global_rect().intersects(
				battery.get_node("Options/Choice1").get_global_rect()
			),
			"no overlap"
		)
		if b == r and b.level == 10:
			scroll.ensure_control_visible(battery.get_node("Options/Choice0"))
			await frames(3)
			await shot("rail-branch")
	a.skills = ["frost"]
	a.level = 4
	g.update_world()
	app.orders.select(a.i)
	app.after_order()
	await frames(5)
	var token = battery.get_node("Tokens").get_child(0)
	scroll.ensure_control_visible(token)
	await frames(3)
	var feedback = app.hud.get_node("Feedback")
	move(token.get_global_rect().get_center())
	feedback.refresh(m, w, dashboard)
	await frames(3)
	var tip = feedback.get_node("Tooltip")
	check(tip.visible and tip.get_node("Title").text == D.data.skills.frost.name, "named ability tooltip")
	check_copy(tip.get_node("Desc"), tip, "frost")
	var notices = feedback.queue.duplicate(true)
	tap(token)
	await frames(2)
	check(feedback.queue == notices, "tap never duplicates a tooltip at the top")
	move(Vector2.ZERO)


func run():
	app.set_process(false)
	seed(4839)
	var g = Battle.new(712)
	var a = tower(g, "arc", -3, -1, 6, ["frost", "surge"])
	var b = tower(g, "arc", -3, 2, 3, ["chain"])
	var r = tower(g, "rail", -2, 0, 10, ["wide", "hunter", "fork"])
	var relay = Hull.building(D.cell(-4, 0), "wall")
	g.buildings[relay.i] = relay
	g.update_world(true)
	g.stock.power = g.cap.power
	g.drain()
	app.replace(g)
	w.rig.zoom_by(1.82 if w.rig.screen.x > 795 else 1.42)
	w.rig.orbit(-0.82, 0.19)
	w.rig.pan_to(Vector2(-3.7, 0.17))
	await paint(g, 4)
	check(g.arc_links.pairs.size() == 1, "link in prep")
	var plasma = w.get_node("Effects/Plasma")
	var light = w.get_node("Effects/Light")
	light.begin(w.rig)
	plasma.begin(w.rig)
	w.get_node("Effects").electric_links(w, g, 0.1)
	check(plasma.n >= 1 and light.n >= 2, "conducting filament and emitter light")
	g.toggle(b.i)
	w.refresh(g)
	light.begin(w.rig)
	plasma.begin(w.rig)
	w.get_node("Effects").electric_links(w, g, 0.1)
	check(not light.n and not plasma.n and not g.arc_links.pairs, "disabled endpoint erases all link effects")
	g.toggle(b.i)
	g.wave = 10
	g.plan = Waves.plan(g.mode, g.seed_value, 11)
	g.start_wave()
	g.spawned = g.plan.count
	var brute = contact(g, "brute", -5, 0)
	var on_line = contact(g, "swarm", -3, 0)
	contact(g, "crawler", -4, -1)
	contact(g, "swift", -5, 1)
	g.drain()
	g.move(D.TICK)
	check(g.arc_links.shocked.has(on_line.id), "shock state for live enemy")
	g.drain()
	Weapons.fire(g, r, brute, -2, 0)
	w.add_effects(g.drain())
	await paint(g, 6)
	var labels = app.hud.dashboard.get_node("Labels")
	var bars = labels.get_node("Gauges")
	check(labels.bar_count == 4, "four enemies on screen")
	if labels.bar_count < 4:
		return
	var cracked = bars.get_child(0).get_node("Debuffs/Armor")
	check(cracked.is_visible_in_tree() and cracked.texture != null, "visible silver shield")
	check(
		cracked.get_global_rect().end.y < bars.get_child(0).get_global_rect().position.y, "badge above bar"
	)
	check(bars.get_child(1).get_node("Debuffs/Armor").is_visible_in_tree(), "second armored enemy")
	check(not bars.get_child(2).get_node("Debuffs/Armor").is_visible_in_tree(), "unarmored enemy")
	await shot("rail-relay")
	await paint(g, 40)
	await shot("arc-link")
	brute.armorBreak = 25
	labels.refresh(m, w, {})
	check(cracked.is_visible_in_tree(), "broken icon stays at zero armor")
	var row = bars.get_child(0).get_node("Debuffs")
	var blue = row.get_node("Resistance")
	check(not blue.is_visible_in_tree() and cracked.size.x <= 17, "compact single armor break")
	brute.acid = true
	await paint(g, 3)
	check(row.get_child_count() == 2 and blue.is_visible_in_tree() and cracked.is_visible_in_tree(),
		"acid plus 25 rail hits share one silver and one blue shield")
	check(blue.self_modulate.b > blue.self_modulate.r and not blue.get_rect().intersects(cracked.get_rect()),
		"silver and blue marks separated")
	check(absf(row.get_global_rect().get_center().x - bars.get_child(0).get_global_rect().get_center().x) < 1,
		"debuff row centered")
	await shot("dual-debuff")
	g.enemies = g.enemies.slice(2)
	labels.refresh(m, w, {})
	check(not cracked.is_visible_in_tree() and bars.get_child(0).visible, "no stale shield on reused bar")
	g.enemies.clear()
	var boss = contact(g, "boss", -3, 0)
	boss.armorBreak = 25
	await paint(g, 2)
	var physical = app.hud.dashboard.get_node("Boss/Stats/Row/Resistance/Physical")
	check(cracked.is_visible_in_tree() and not physical.get_child(0).visible, "boss armor cleared")
	boss.erase("armorBreak")
	await paint(g, 2)
	check(not cracked.is_visible_in_tree() and physical.get_child(2).visible, "full armor restored on reuse")
	await copy_test()
