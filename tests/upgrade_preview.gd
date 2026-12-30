## Drive the real inspector with hover events, including a paused queue and an
## unselected specialization. Only the button's next purchase can be previewed.
extends "res://tests/driver.gd"
const Hull := preload("res://sim/maintenance.gd")
var panel
var health
var damage
var cost


func point(at: Vector2):
	move(at)
	app.advance_battle(.016)
	await frames(3)


func present(b):
	Hull.sync(b, 1)
	app.orders.select(b.i)
	app.after_order()
	app.advance_battle(.016)
	await frames(5)


func current(b):
	check(not health.visible and not damage.visible, "idle shows actual values only")
	check(not cost or not cost.visible, "idle hides future electricity use")
	var hp = health.get_parent().get_node("Value")
	check(hp.text == "%d / %d" % [b.hp, b.maxHp], "actual hp after leaving")
	check(
		str(D.shot_cost(b)) + " " in panel.body.get_node("Battery/Weapon/Cost/Right/Value").text,
		"actual shot cost after leaving"
	)


func frame_fits(label):
	var row = label.get_parent().get_parent()
	var copy = row.get_node("Title")
	var w = (
		copy
		. get_theme_font("font")
		. get_string_size(copy.text, HORIZONTAL_ALIGNMENT_LEFT, -1, copy.get_theme_font_size("font_size"))
		. x
	)
	var number = row.get_node("Right/Value").get_global_rect()
	return (
		copy.get_global_rect().position.x + w <= number.position.x
		and number.end.x < label.get_global_rect().position.x
	)


func compare(b, target, extra):
	var clip = panel.get_node("Panel/Scroll").get_global_rect().grow(1)
	var tip = app.hud.get_node("Feedback/Tooltip")
	check(not tip.visible or not clip.intersects(tip.get_global_rect()), "tooltip clear of comparison")
	for label in [health, damage]:
		check(label.is_visible_in_tree(), "visible gain " + str(label.get_path()))
		check(clip.encloses(label.get_global_rect()), "readable in scroll area " + label.text)
		check(label.modulate.g > label.modulate.r, "positive green gain")
		check("→ " in label.text, "numeric delta")
	check(health.text == "→ %d" % D.max_hp(target, b.type, 1), "health of ordered level")
	var forecast = m.game.damage_of(b.merged({"level": target}, true))
	check(float(damage.text.trim_prefix("→ ")) == forecast, "precise attack gain at the indicated level")
	check(frame_fits(health) and frame_fits(damage), "green outline clear of current values")
	check(cost.is_visible_in_tree() == extra, "only show increased consumption at tier " + str(target))
	if extra:
		check(cost.text == "→ %d %s" % [D.shot_cost(b, target), D.data.stock[D.types[b.type].resource].name], "cost at ordered level")
		check(cost.modulate.r > cost.modulate.g, "red warning")
		check(clip.encloses(cost.get_global_rect()), "power comparison readable")
		var container = cost.get_parent()
		check(
			not container.get_node("Icon").get_global_rect().intersects(
				container.get_node("Value").get_global_rect()
			),
			"stock icon clear of numbers"
		)
		check(
			not container.get_node("Value").get_global_rect().intersects(cost.get_global_rect()),
			"both costs separate"
		)
		check(
			(
				container.get_global_rect().position.x + 62
				<= container.get_node("Icon").get_global_rect().position.x
			),
			"cost title clear"
		)


func run():
	app.set_process(false)
	var g = Battle.new(712)
	app.replace(g)
	m.paused = true
	m.prefs.reduced = false
	var i = D.cell(-2, 0)
	check(not g.build(i, "arc"), "deploy arc")
	g.stock.metal = 310
	g.stock.power = 44
	g.stock.ammo = 27
	var b = g.buildings[i]
	b.level = 2
	b.hp -= 13
	panel = app.hud.dashboard.inspector
	health = panel.body.get_node("Hull/HP/Right/Gain")
	damage = panel.body.get_node("Battery/Weapon/Damage/Right/Gain")
	cost = panel.body.get_node_or_null("Battery/Weapon/Cost/Right/Gain")
	await present(b)
	current(b)
	await shot("focus-idle")
	var bounds = panel.upgrade.get_global_rect()
	await point(bounds.get_center())
	check(cost != null, "authored power warning")
	if not cost:
		return
	compare(b, 3, true)
	check(bounds == panel.upgrade.get_global_rect(), "fixed upgrade target")
	check(b.level == 2 and D.shot_cost(b) == 6, "preview doesn't charge or change power")
	await shot("focus-hover")
	var frame = cost.get_node("Frame")
	var bright = frame.self_modulate.a
	app.advance_battle(.30)
	check(
		(
			frame.self_modulate.a < bright - .12
			and damage.get_node("Frame").self_modulate.a == frame.self_modulate.a
		),
		"synchronized pulse while paused"
	)
	await point(bounds.get_center() - Vector2(0, 48))
	current(b)
	await point(bounds.get_center())
	m.prefs.reduced = true
	app.advance_battle(.01)
	bright = frame.self_modulate.a
	app.advance_battle(.32)
	check(bright == frame.self_modulate.a and bright > .65, "stable frame in reduced motion")
	m.prefs.reduced = false
	var right = bounds.get_center() + Vector2(bounds.size.x * .375, 0)
	click(right)
	await frames(4)
	app.advance_battle(.016)
	check(panel.preview_level == 4, "stationary pointer now over new queue button")
	await point(panel.progress.get_global_rect().get_center())
	current(b)
	var queue = panel.enqueue
	await point(queue.get_global_rect().get_center())
	compare(b, 4, false)
	check(D.planned_level(b) == 3 and b.level == 2, "preview does not enqueue")
	tap(queue)
	await frames(2)
	app.advance_battle(.01)
	await frames(3)
	compare(b, 5, false)
	tap(queue)
	await frames(2)
	app.advance_battle(.01)
	await frames(3)
	compare(b, 6, true)
	check("8 电能" in cost.get_parent().get_node("Value").text, "queue compares paid level with new purchase")
	await shot("focus-queue")
	await point(Vector2(80, 200))
	current(b)
	for j in 100:
		g.step()
	app.after_order()
	app.advance_battle(.016)
	await frames(5)
	check(
		b.level == 3 and panel.choosing and D.shot_cost(b) == 8, "pending choice already pays for level three"
	)
	var queue_rect = queue.get_global_rect()
	await point(queue_rect.get_center())
	compare(b, 6, true)
	check(queue_rect == queue.get_global_rect(), "choice preview keeps queue in place")
	await shot("focus-pending")
	await point(Vector2(80, 200))
	check(
		panel.body.get_node("Battery/Options").is_visible_in_tree() and not damage.is_visible_in_tree(),
		"skill options back on exit"
	)
	key(KEY_DELETE)
	check(not g.build(i, "gun"), "deploy ammo tower")
	b = g.buildings[i]
	b.level = 2
	await present(b)
	current(b)
	await point(panel.upgrade.get_global_rect().get_center())
	compare(b, 3, false)
	await shot("focus-ammo")
	await point(Vector2(80, 200))
	current(b)
	b.level = 9
	b.skills = ["burst", "rotor"]
	await present(b)
	await point(panel.upgrade.get_global_rect().get_center())
	compare(b, 10, true)
	key(KEY_U)
	await frames(3)
	app.advance_battle(.016)
	check(
		queue.is_visible_in_tree() and queue.disabled and not panel.upgrade.visible
		and not panel.preview_level and not health.visible and not damage.visible,
		"no stale preview after final order"
	)
	await point(Vector2(80, 200))
	g = Battle.new(712)
	app.replace(g)
	m.paused = true
	check(not g.build(i, "rail"), "deploy rail tower")
	b = g.buildings[i]
	b.level = 9
	b.skills = ["wide", "hunter"]
	g.stock.power = 16
	g.stock.metal = 0
	await present(b)
	current(b)
	var button_rect = panel.upgrade.get_global_rect()
	await point(button_rect.get_center())
	compare(b, 10, true)
	check(cost.text == "→ 18 电能", "rail tier ten")
	check(
		panel.upgrade.get_node("Cost").get_theme_color("font_color").g < .5,
		"preview preserves metal shortage"
	)
	check(cost.get_parent().get_node("Value").get_theme_color("font_color").g > .7, "current shot affordable")
	await shot("focus-rail")
	m.touch_input = true
	app.advance_battle(.016)
	current(b)
	m.touch_input = false
	await point(Vector2(80, 200))
	# Force the short scroll area also on desktops.
	panel.max_height = 315
	panel._fit()
	await frames(4)
	var scroll = panel.get_node("Panel/Scroll")
	scroll.scroll_vertical = 91
	await frames(3)
	var saved = scroll.scroll_vertical
	check(saved > 0, "test scrolled readout")
	var short_rect = panel.upgrade.get_global_rect()
	await point(short_rect.get_center())
	compare(b, 10, true)
	check(short_rect == panel.upgrade.get_global_rect(), "short panel retains button")
	await shot("focus-short")
	await point(Vector2(80, 200))
	check(scroll.scroll_vertical == saved, "restore previous scroll on exit")
	current(b)
	g.grant_supply()
	app.after_order()
	await frames(4)
	await point(panel.upgrade.get_global_rect().get_center())
	compare(b, 10, true)
	tap(panel.upgrade)
	await frames(3)
	app.advance_battle(.016)
	check(
		b.level == 10 and not panel.upgrade.visible and D.shot_cost(b) == 18,
		"immediate upgrade applies before choice"
	)
	check(panel.preview_level == 0, "clear preview at instant cap")
