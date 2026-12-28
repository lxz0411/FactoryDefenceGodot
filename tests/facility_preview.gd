## Exercise real mouse hover, including the second purchasable level in a queue.
extends "res://tests/driver.gd"

const Pipes := preload("res://sim/pipes.gd")
var panel
var plant
var reactor
var g


func hover(button):
	move(button.get_global_rect().get_center() if button else Vector2(346, 260))
	app.advance_battle(.016)
	await frames(4)


func select(i):
	await hover(null)
	app.orders.select(i)
	app.after_order()
	app.advance_battle(.016)
	await frames(5)
	idle()


func idle():
	check(not panel.preview_level, "no preview while selecting")
	for label in panel.body.find_children("Gain", "Label", true, false):
		check(not label.is_visible_in_tree(), "no future stats on " + str(label.get_path()))


func forecast(row, next := "", red := false):
	var label = row.get_node_or_null("Right/Gain")
	check(label and label.is_visible_in_tree(), "visible preview for " + str(row.name))
	if not label:
		return
	if next:
		check(label.text == "→ " + next, "next " + str(row.name) + " " + label.text + " expected " + next)
	var number = row.get_node("Right/Value")
	check(number.text != label.text.trim_prefix("→ "), "never highlight a constant")
	var clip = panel.get_node("Panel/Scroll").get_global_rect().grow(1)
	check(
		clip.encloses(label.get_global_rect()),
		"frame fits viewport " + str(row.name) + " " + str(label.get_global_rect()) + " in " + str(clip)
	)
	check(label.modulate.r > label.modulate.g if red else label.modulate.g > label.modulate.r, "gain color")
	var title = row.get_node("Title")
	var width = (
		title
		. get_theme_font("font")
		. get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title.get_theme_font_size("font_size"))
		. x
	)
	check(
		(
			title.global_position.x + width < number.global_position.x
			and number.get_global_rect().end.x < label.global_position.x
		),
		"clear of title " + str(row.name)
	)
	var outline = label.get_node_or_null("Frame")
	check(outline != null, "shared frame")
	if outline:
		var before = outline.self_modulate.a
		app.advance_battle(.10)
		var second = outline.self_modulate.a
		app.advance_battle(.10)
		check(before != second or before != outline.self_modulate.a, "frame pulses while paused")


func deposit(kind: String):
	for i in g.seen.size():
		if g.seen[i] and not g.preview(i, kind).get("error") and not g.build(i, kind):
			return g.buildings[i]
	check(false, "place " + kind)
	return null


func run():
	app.set_process(false)
	g = Battle.new(712, "campaign", null, true)
	app.replace(g)
	m.paused = true
	m.prefs.reduced = false
	g.stock.metal = g.cap.metal
	m.prefs.labels = false
	m.prefs.paths = false
	g.stock.power = 40
	g.stock.ammo = 28
	panel = app.hud.dashboard.inspector
	plant = panel.body.get_node("Production")
	reactor = panel.body.get_node("Reactor")
	await select(D.HOME)
	check(panel.upgrade.visible, "core selectable")
	await hover(panel.upgrade)
	check(panel.preview_level == 2, "core previews even without matrix")
	for row in ["Bonus0", "Bonus1", "Bonus2", "Bonus3", "Durability", "Limit"]:
		forecast(reactor.get_node(row))
	await shot("factory-core")
	await hover(null)
	idle()
	g.collected.append(g.terrain.find("cache"))
	app.after_order()
	await frames(4)
	tap(panel.upgrade)
	await frames(4)
	check(g.core_level == 2, "upgraded core before previews")
	g.stock.metal = g.cap.metal
	var storage_forecasts := {}
	check(g.build(791, "mine") == "" and g.build(792, "ammo") == "", "connected supply line")
	check(
		not g.lay_pipe([791, 792]).error and not g.lay_pipe([792, 793, 794, 757, 720]).error, "pipes to core"
	)
	check(g.buildings[792].boost, "short line active")
	w.rig.pan_to(Vector2(-2., 1.67))
	for kind in ["ammo", "power", "foundry", "mine"]:
		var b = (
			g.buildings[791] if kind == "mine" else (g.buildings[792] if kind == "ammo" else deposit(kind))
		)
		if not b:
			continue
		await select(b.i)
		if kind == "ammo":
			await shot("factory-idle")
		var bounds = panel.upgrade.get_global_rect()
		await hover(panel.upgrade)
		check(panel.preview_level == 2 and panel.upgrade.get_global_rect() == bounds, "button stays still")
		forecast(panel.body.get_node("Hull/HP"), str(D.max_hp(2, kind, 2)))
		forecast(plant.get_node("Efficiency"))
		forecast(plant.get_node("Cycle"), "%.2f 秒" % (b.cycle / D.production(2)))
		forecast(plant.get_node("Rate"), str(D.js_round(b.amount * 60.0 / b.cycle * D.production(2))))
		if kind != "mine":
			forecast(
				plant.get_node("Reserve"), str(Pipes.storage(b, 2) + D.expand(D.recipes[kind].buffer, 2))
			)
			forecast(plant.get_node("Stored"))
			storage_forecasts[b.output] = plant.get_node("Stored/Right/Gain").text
			forecast(plant.get_node("Usage"), "", true)
		if kind == "ammo":
			await shot("factory-hover")
		await hover(null)
		idle()
		if kind == "mine":
			await shot("factory-mine")
		tap(panel.upgrade)
		await frames(4)
		await hover(panel.enqueue)
		check(panel.preview_level == 3 and D.planned_level(b) == 2, "preview only queued purchase")
		forecast(panel.body.get_node("Hull/HP"), str(D.max_hp(3, kind, 2)))
		forecast(plant.get_node("Cycle"), "%.2f 秒" % (b.cycle / D.production(3)))
		if kind == "ammo":
			await shot("factory-queue")
		await hover(panel.progress)
		idle()
	for n in 300:
		g.step()
	for key in storage_forecasts:
		check(storage_forecasts[key] == "→ %d" % g.cap[key], "matches capacity after actual work " + key)
	g.grant_supply()
	var shop = g.plants.filter(func(p): return p.type == "power")[0]
	await select(shop.i)
	await hover(panel.upgrade)
	var extra = plant.get_node_or_null("Stored/Right/Gain")
	check(extra and not extra.visible, "GM floor never shows a false gain")
	await hover(null)
	idle()
