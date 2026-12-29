## From the real tablet to deployment, three specialization screens and a reload.
extends "res://tests/driver.gd"


func run():
	app.profile.grant("campaign")
	key(KEY_ENTER)
	await frames(2)
	app.sortie("campaign")
	await frames(4)
	var page = app.deployment.tablet
	for n in 5:
		page.cards[n].grab_focus()
		key(KEY_DOWN)
		check(page.cards[n + page.columns].has_focus(), "down keeps column %d" % n)
		key(KEY_UP)
		check(page.cards[n].has_focus(), "up keeps column %d" % n)
	page.cards[3].grab_focus()
	key(KEY_ENTER)
	check(
		not app.launched and not app.deployment.kit.towers.has("rail"), "keyboard removes only focused card"
	)
	key(KEY_RIGHT)
	key(KEY_ENTER)
	check(not app.launched and app.deployment.kit.towers.has("quake"), "keyboard adds the fifth card")
	tap(page.get_node("Footer/Towers/Slots").get_child(3))
	check(not app.deployment.kit.towers.has("quake"), "click frees the fourth tower slot")
	tap(page.get_node("Kit/Towers/Cards/Quake"))
	check(app.deployment.kit.towers.has("quake"), "mouse can reequip the fifth tower")
	await frames(1)
	# A real sortie draws its map seed at launch. Use the same random stream
	# on both sides of the export comparison, leaving ordinary play random.
	seed(712)
	key(KEY_ENTER)
	check(app.launched, "Enter after a pointer selection launches the equipped kit")
	if not app.launched:
		return
	await frames(4)
	key(KEY_ESCAPE)
	await frames(5)
	app.set_process(false)
	m.paused = true
	var g = m.game
	check(g.equipped("quake") and not g.equipped("rail"), "equipped from tablet")
	var dashboard = app.hud.dashboard
	var card = dashboard.target_control("card-quake")
	check(card and card.is_visible_in_tree(), "fifth card visible in actual kit")
	if not card:
		return
	check(card.get_node("Key/Text").text == "I", "hotkey letter")
	key(KEY_I)
	await frames(2)
	check(m.tool == "quake", "hotkey selects tower")
	var i = D.cell(-2, 0)
	var metal = g.stock.metal
	move(cell(i))
	app.advance_battle(.016)
	await frames(3)
	await shot("seismic-place")
	click(cell(i))
	await frames(3)
	check(g.buildings.has(i) and g.stock.metal == metal - 85, "pay 85 to deploy via world click")
	if not g.buildings.has(i):
		return
	var b = g.buildings[i]
	app.orders.select(i)
	app.after_order()
	app.advance_battle(.016)
	await frames(6)
	var inspector = dashboard.inspector
	var panel = inspector.body.get_node("Battery")
	check(inspector.upgrade.get_node("Cost").text == "10", "first alloy cost")
	check(panel.get_node("Promotion/XP").text == "0 / %d" % D.curve(1).xp, "level one participation goal")
	check(
		not panel.get_node("Priorities").visible and not panel.get_node("PriorityTitle").visible,
		"no single-target priorities"
	)
	check(not panel.has_node("Weapon/Range") and not panel.has_node("Weapon/Pattern"), "no target rows")
	check(panel.get_node("Weapon/Damage/Right/Value").text == "25", "base damage")
	check(panel.get_node("Weapon/Cost/Right/Value").text == "8 弹药", "initial pulse cost")
	await shot("seismic-base")
	g.grant_supply()
	for lv in range(2, 11):
		move(Vector2(8, 283))
		app.after_order()
		app.advance_battle(.02)
		await frames(4)
		check(inspector.upgrade.get_node("Cost").text == str(D.cost(b, lv - 1)), "alloy tier " + str(lv))
		tap(inspector.upgrade)
		app.advance_battle(.017)
		await frames(6)
		check(b.level == lv, "upgrade " + str(lv))
		if lv in [3, 6, 10]:
			move(inspector.header.get_global_rect().get_center())
			app.advance_battle(.016)
			await frames(5)
			var a = panel.get_node("Options/Choice0")
			var z = panel.get_node("Options/Choice1")
			for item in [a, z]:
				var label = item.get_node("Details")
				check(label.size.y >= label.get_combined_minimum_size().y, "skill text fits " + str(lv))
				check(item.get_node("Model").texture != null, "part art")
			check(a.is_visible_in_tree() and z.is_visible_in_tree(), "two choices")
			var chosen = z if lv == 10 else a
			var scroll = inspector.get_node("Panel/Scroll")
			if not scroll.get_global_rect().encloses(chosen.get_global_rect()):
				scroll.ensure_control_visible(chosen)
				await frames(3)
			check(
				scroll.get_global_rect().has_point(chosen.get_global_rect().get_center()),
				"reachable specialization"
			)
			await shot("seismic-tier" + str(lv))
			tap(chosen)
			app.advance_battle(.016)
			await frames(5)
			check(not D.choices(b), "new module fitted")
	check(b.skills == ["resonance", "magma", "tunnel"], "three skill slots")
	check(not panel.has_node("Weapon/Tunnel"), "no jump countdown")
	check(not panel.has_node("Weapon/Fault"), "no attack counter")
	await shot("seismic-loadout")
	var restored = Battle.restore(D.numbers(JSON.parse_string(JSON.stringify(g.save()))))
	check(
		restored and restored.equipped("quake") and restored.buildings[i].skills == b.skills,
		"restore full kit"
	)
	check(
		g.set_priority(i, "strong") != "" and b.get("priority") != "strong",
		"omnidirectional priority immutable"
	)
