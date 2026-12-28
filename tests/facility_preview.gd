## Exercise real mouse hover, including the second purchasable level in a queue.
extends "res://tests/driver.gd"

const Read := preload("res://ui/readout.gd")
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
	var forecasts := {}
	check(g.build(791, "mine") == "" and g.build(792, "ammo") == "", "connected supply line")
	check(
		not g.lay_pipe([791, 792]).error and not g.lay_pipe([792, 793, 794, 757, 720]).error, "pipes to core"
	)
	check(g.buildings[792].cycle == 1 and not g.buildings[792].has("boost"), "fixed recipe time")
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
		forecast(panel.body.get_node("Hull/HP"), "200")
		var recipe = plant.get_node("Recipe")
		var raw = recipe.get_node("Source/Input")
		var arrow = recipe.get_node("Arrow")
		var clock = recipe.get_node("Cycle")
		var current = recipe.get_node("Product/Current/Amount")
		var gain = recipe.get_node("Product/Gain")
		check(clock.text == ("1.3 秒" if kind == "mine" else "1.0 秒"), "fixed time in recipe")
		check(clock.global_position.y < arrow.global_position.y, "cycle above arrow")
		check(not panel.body.get_node("Status/Facts").visible, "no coordinates")
		for obsolete in ["Boost", "Efficiency", "Rate", "Usage", "Stored", "Destination", "Cycle"]:
			check(not plant.has_node(obsolete), "removed " + obsolete)
		check(current.text.begins_with(Read.output_text(b.amount)), "current shipment value")
		var base = {"ammo": 6., "power": 10., "foundry": 1.5, "mine": 2.}[kind]
		var actual = base * 1.01 * (1.55 if kind == "mine" else 1.72)
		forecasts[b.i] = actual
		check(gain.is_visible_in_tree() and gain.text.begins_with("→ " + Read.output_text(actual)),
			"includes core and facility multipliers " + gain.text)
		check(gain.modulate.g > gain.modulate.r and gain.has_node("Frame"), "positive upgrade frame")
		check(recipe.get_global_rect().encloses(gain.get_global_rect()), "gain contained by formula")
		check(not gain.get_global_rect().intersects(current.get_global_rect()), "no gain overlap")
		check(raw.text == "单次产出" if kind == "mine" else raw.text.begins_with("1 "), "per ore")
		if kind != "mine":
			forecast(plant.get_node("Reserve"), str(Pipes.storage(b, 2) + D.expand(D.recipes[kind].buffer, 2)))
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
		forecast(panel.body.get_node("Hull/HP"), "300")
		var future = Read.output_text(base * 1.01 * (2.16 if kind == "mine" else 2.65))
		check(gain.text.begins_with("→ " + future), "queued yield " + kind)
		check(current.text.begins_with(Read.output_text(actual)), "preview from last paid level")
		if kind == "ammo":
			await shot("factory-queue")
		await hover(panel.progress)
		idle()
	for n in 300:
		g.step()
	for i in forecasts:
		check(is_equal_approx(g.buildings[i].amount, forecasts[i]), "actual cargo matches preview")
	g.grant_supply()
	var shop = g.plants.filter(func(p): return p.type == "power")[0]
	await select(shop.i)
	await hover(panel.upgrade)
	check(plant.get_node("Recipe/Product/Gain").is_visible_in_tree(), "GM yield preview remains")
	await hover(null)
	idle()
