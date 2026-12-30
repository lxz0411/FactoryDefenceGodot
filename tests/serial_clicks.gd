## Use identical pointer coordinates on every press, also on narrow layouts.
extends "res://tests/driver.gd"


func run():
	app.set_process(false)
	var g = Battle.new(712)
	var i = D.cell(-2, 0)
	app.replace(g)
	m.paused = true
	check(not g.build(i, "arc"), "place an arc tower")
	g.stock.metal = 400
	var b = g.buildings[i]
	app.orders.select(i)
	app.after_order()
	app.advance_battle(0)
	await frames(6)
	var panel = app.hud.dashboard.inspector
	var button_node = panel.upgrade
	var rect = button_node.get_global_rect()
	var place = rect.get_center() + Vector2(rect.size.x * .375, 0)
	var tray = panel.footer
	var queue = tray.get_node("Continue")
	var price = 0
	for goal in [2, 3, 4]:
		price += D.cost({"type": "arc", "level": goal - 1})
		click(place)
		await frames(1)
		check(
			(
				queue.is_visible_in_tree()
				and queue.get_global_rect().has_point(place)
				and not button_node.visible
			),
			"stable button after click " + str(goal)
		)
		check(g.stock.metal == 400 - price, "fee after click " + str(goal))
	if failures:
		return
	key(KEY_U)
	price += D.cost({"type": "arc", "level": 4})
	await frames(4)
	check(g.stock.metal == 400 - price and b.level == 1, "shortcut also enqueues while paused")
	check(queue.get_node("Title").text == "连续升级", "continuous upgrade action")
	check(int(queue.get_node("Cost").text) == D.cost({"type": "arc", "level": 5}), "next fee")
	check("3" in panel.body.get_node("Status/Facts").text, "waiting count")
	var progress = tray.get_node("Work")
	check(absf(queue.get_global_rect().size.x / rect.size.x - .25) < .01, "continue uses one quarter")
	check(progress.get_global_rect().size.x > .71 * rect.size.x, "timer spans remaining row")
	check(
		queue.get_global_rect().encloses(queue.get_node("Title").get_global_rect()),
		"title fits compact button"
	)
	check(
		queue.get_global_rect().encloses(queue.get_node("Cost").get_global_rect()), "fee fits compact button"
	)
	check(
		not queue.get_node("Title").get_global_rect().intersects(queue.get_node("Cost").get_global_rect()),
		"fee on second line"
	)
	tap(progress)
	check(g.stock.metal == 400 - price, "timer does not buy another level")
	check(
		(
			progress.visible
			and not progress.get_global_rect().intersects(queue.get_global_rect())
			and absf(progress.get_global_rect().position.y - rect.position.y) < 1.0
		),
		"live timer separated from ordering"
	)
	check(
		not progress.get_global_rect().intersects(tray.get_node("Actions/Recycle").get_global_rect()),
		"live timer separated from salvage"
	)
	var refits = app.hud.dashboard.get_node("Labels/Refits")
	if refits.get_child_count() == 0:
		check(false, "missing progress")
		return
	var marker = refits.get_child(0)
	var fill = marker.get_node("Track/Fill")
	var countdown = marker.get_node("Time")
	check(marker.size.y == 17 and fill.color.g > fill.color.r, "slim green refit timer")
	check(marker.get_node("Pointer").position.y == marker.size.y, "pointer attached to new base")
	check(marker.visible and fill.scale.x == 1.0 and "2.0" in countdown.text, "full countdown at tower")
	var from_x = fill.get_global_rect().position.x
	for j in 30:
		g.step()
	app.after_order()
	app.advance_battle(0)
	await frames(2)
	check(is_equal_approx(fill.scale.x, .5) and "1.0" in countdown.text, "visible half-time")
	check(is_equal_approx(fill.get_global_rect().position.x, from_x), "right edge recedes to left")
	for j in 69:
		g.step()
	app.after_order()
	app.advance_battle(0)
	await frames(4)
	check(b.level == 2 and "3" in progress.get_node("Title").text, "advanced timer")
	check(progress.get_node("Track/Fill").scale.x > .35, "progress shows partial completion")
	await shot("refit-queue")
	for j in 57:
		g.step()
	app.after_order()
	app.advance_battle(0)
	await frames(5)
	check(
		b.level == 3 and panel.choosing and queue.visible and progress.visible, "choose while work continues"
	)
	var remaining = b.upgrade.remaining
	tap(queue)
	await frames(1)
	check(D.planned_level(b) == 6 and b.upgrade.remaining == remaining, "order during pending skill")
	var found = false
	for item in app.hud.dashboard.get_node("Labels/Indicators").get_children():
		if item.visible and item.get_meta("symbol") == "choice":
			found = true
			check(not item.get_global_rect().intersects(marker.get_global_rect()), "marker clear of skill")
	check(found, "choice marker still visible")
	check(marker.visible and marker.get_node("Queued").visible, "timer and extra levels remain visible")
	check(not marker.get_global_rect().intersects(panel.box()), "full queue count clear of inspector")
	check(not progress.get_global_rect().intersects(queue.get_global_rect()), "separate at skill level")
	check(absf(queue.size.x / (tray.size.x - 26.0) - .25) < .01, "quarter button in wider skill panel")
	var skill = panel.body.get_node("Battery/Options/Choice0")
	var text = skill.get_node("Details")
	check(
		(
			text.get_visible_line_count() >= text.get_line_count()
			and text.get_global_rect().end.y <= skill.get_global_rect().end.y + 1
		),
		"complete skill copy"
	)
	await shot("refit-choice")
	panel.get_node("Panel/Scroll").ensure_control_visible(skill)
	await frames(2)
	tap(skill)
	await frames(3)
	check(
		b.skills == ["frost"] and b.get("upgrade") and b.upgrade.duration == 4.8,
		"choice leaves queued construction alone"
	)
	check(queue.visible and b.upgrade.remaining == remaining, "buying still available")
	# Refill after the compact button and price tests. Cover the three-digit fees too.
	for step in 4:
		g.stock.metal = D.cost(b, D.planned_level(b))
		app.advance_battle(0)
		await frames(1)
		check(int(queue.get_node("Cost").text) == g.stock.metal, "price at queue tail")
		check(queue.get_global_rect().encloses(queue.get_node("Cost").get_global_rect()), "late fee fits")
		key(KEY_U)
	await frames(5)
	check(
		queue.visible and queue.disabled and queue.get_node("Full").visible and not button_node.visible
		and not queue.get_node("Cost").visible and "10" in tray.get_node("Info").text,
		"full queue shows a disabled button until completion"
	)
	await shot("refit-limit")
	var spent = b.spent
	key(KEY_U)
	check(b.spent == spent, "no billing beyond cap")
	key(KEY_DELETE)
	check(not g.buildings.has(i), "queue releases when selling")
	check(not g.build(i, "ammo"), "place factory")
	app.orders.select(i)
	app.after_order()
	app.advance_battle(0)
	await frames(4)
	rect = button_node.get_global_rect()
	place = rect.get_center() + Vector2(rect.size.x * .375, 0)
	click(place)
	click(place)
	await frames(3)
	check(g.buildings[i].get("upgradeQueue", []).size() == 1, "double tap factory in one frame")
	check(not queue.visible and not button_node.visible, "factory honors core cap")
	await shot("refit-production")
	# At a high core tier the same compact button must fit four digits.
	g.core_level = 14
	g.update_world()
	var factory = g.buildings[i]
	while D.planned_level(factory) < 13:
		g.stock.metal = D.cost(factory, D.planned_level(factory))
		if g.upgrade(i):
			check(false, "purchase high-level factory order")
			return
	var fee := D.cost(factory, D.planned_level(factory))
	g.stock.metal = fee
	app.after_order()
	app.advance_battle(0)
	await frames(4)
	var cost_label = queue.get_node("Cost")
	var size = cost_label.get_theme_font_size("font_size")
	var needed = cost_label.get_theme_font("font").get_string_size(
		cost_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size
	).x
	check(queue.visible and fee >= 1000 and cost_label.text == str(fee), "industrial four-digit price")
	check(needed <= cost_label.size.x, "full queued price fits %s / %s" % [needed, cost_label.size.x])
	check(queue.get_global_rect().encloses(cost_label.get_global_rect()), "high price within button")
	key(KEY_U)
	check(g.stock.metal == 0 and D.planned_level(factory) == 14, "pay the exact four-digit amount")

	await cap_clicks(i)


# Drive the same spot on the right of the row through 3, 6 and 10.
# Extra clicks must not select a branch, sell the tower or reach the board.
func cap_clicks(i: int):
	var g = Battle.new(712)
	app.replace(g)
	m.paused = true
	g.grant_supply()
	check(g.build(i, "arc").is_empty(), "instant refit tower")
	var b = g.buildings[i]
	var panel = app.hud.dashboard.inspector
	var recycle = panel.footer.get_node("Actions/Recycle")
	var info = panel.footer.get_node("Info")
	app.orders.select(i)
	app.after_order()
	app.advance_battle(0.)
	await frames(5)
	var original: Rect2 = panel.upgrade.get_global_rect()
	var point := original.get_center() + Vector2(original.size.x * .375, 0)
	var sale: Rect2 = recycle.get_global_rect()
	for level in range(2, 11):
		click(point)
		if level == 10:
			click(point)  # One more click in the very same frame.
		app.advance_battle(.016)
		await frames(3)
		check(g.buildings.has(i) and b.level == level and not b.skills, "repeat order to %d" % level)
		if not g.buildings.has(i) or b.level != level or b.skills:
			return
		check(recycle.get_global_rect() == sale, "stable salvage target at %d" % level)
		if level >= 3 and level < 10:
			check(panel.progress.visible and panel.enqueue.visible, "retained order row while deciding")
			check(panel.progress.get_node("Time").text == "可特化", "idle bar replaces countdown")
			check(panel.enqueue.get_global_rect().has_point(point), "continue stays under pointer")
			check(int(panel.enqueue.get_node("Cost").text) == D.cost(b), "instant next price")
			check(panel.preview_level == level + 1, "continue previews actual next level")
		if level == 9:
			await shot("refit-nine")
	var paid = g.stock.metal
	check(panel.choosing and not panel.preview_level, "limit clears preview without choosing")
	check(info.is_visible_in_tree() and "已满级" in info.text and "3 项特化待选" in info.text, "three choices left")
	check(info.get_global_rect() == original, "limit label fills the original purchase area")
	await shot("refit-max-pending")
	for j in 5:
		click(point)
	check(g.buildings.has(i) and g.stock.metal == paid and not b.skills, "post-cap clicks are inert")
	if not g.buildings.has(i):
		return
	for remaining in [2, 1, 0]:
		var choice = panel.body.get_node("Battery/Options/Choice0")
		panel.get_node("Panel/Scroll").ensure_control_visible(choice)
		await frames(3)
		tap(choice)
		app.advance_battle(.016)
		await frames(4)
		check(b.skills.size() == 3 - remaining, "one explicit choice")
		var expected := "%d 项特化待选" % remaining if remaining else "3 项特化已激活"
		check(info.visible and expected in info.text, "accurate max level feedback " + str(remaining))
		check(recycle.get_global_rect() == sale and info.get_global_rect() == original, "fixed rows after choice")
		click(point)
		check(g.buildings.has(i) and g.stock.metal == paid, "max row stays inert after choosing")
	await shot("refit-max-chosen")
	tap(recycle)
	check(not g.buildings.has(i), "intentional dismantling remains available")
