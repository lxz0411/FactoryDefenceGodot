## Drive the six-wave lesson with real viewport events. Follow the guide until
## the second nest, accept a leak, retry and solve it using only two walls.
extends "res://tests/driver.gd"


func run():
	app.set_process(false)
	var portrait := "--portrait" in OS.get_cmdline_user_args()
	var square := "--square" in OS.get_cmdline_user_args()
	if portrait or square:
		if DisplayServer.get_name() == "headless":
			root.content_scale_size = Vector2i(588, 1273) if portrait else Vector2i(914, 914)
		else:
			root.mode = Window.MODE_WINDOWED
			root.borderless = true
			await frames(2)
		root.size = Vector2i(390, 844) if portrait else Vector2i(800, 800)
		suffix = "-390x844" if portrait else "-800x800"
		await frames(3)
		if portrait:
			check(app.hud.size.x < 795 and app.hud.size.y > app.hud.size.x, "portrait layout")
		else:
			check(app.hud.size.x < 1162 and app.hud.size.x == app.hud.size.y, "square layout")
	m.prefs.reduced = true
	app.apply_preferences()
	key(KEY_ENTER)
	await frames(2)
	check(m.levels and m.profile.recommended() == "academy", "recommended combined lesson")
	key(KEY_ENTER)
	await frames(2)
	check(app.deploying and app.deployment.mode == "academy", "deploy")
	key(KEY_ENTER)
	await frames(3)
	check(not m.in_menu and m.game.mode == "academy", "start course")
	if not await play_lesson():
		return
	check(m.in_menu and m.levels, "back to stage cards")
	check(not m.profile.resume("academy"), "finished lesson reset")
	check(m.profile.cleared == 1 and m.profile.allowed("campaign"), "unlock campaign")
	check(m.profile.contacts.get("brute", {}).get("read", false), "read enemy armor information")
	await shot("guide-graduation")


func check_radio(radio, line):
	var body = radio.get_node("Text")
	var advance = body.get_node("Advance")
	var retry = body.get_node("Retry")
	var finish = body.get_node("Finish")
	var content = body.get_node("Content")
	var review = line.id == "review"
	check(content.get_content_height() <= content.size.y + 1, line.id + " fits inside the radio")
	check(advance.visible == (line.advance and not review), line.id + " continue only on dialogue")
	check(retry.visible == review and finish.visible == review, line.id + " independent review choices")
	if advance.visible:
		var box = advance.get_global_rect()
		var text_box = body.get_global_rect()
		check(
			is_equal_approx(box.end.x, text_box.end.x) and box.end.y >= text_box.end.y - 5.0
			and advance.alignment == HORIZONTAL_ALIGNMENT_RIGHT
			and advance.text.contains("点击空白处继续"),
			line.id + " bottom-right prompt"
		)
	if review:
		check(not retry.get_global_rect().intersects(finish.get_global_rect()), "separate review choices")


func check_controls(board):
	var radio = board.get_node("Guide/Radio").get_global_rect()
	for part in ["Lower", "Orbital"]:
		var controls = board.get_node("Utilities/" + part)
		check(not radio.intersects(controls.get_global_rect()), "unobstructed " + part)


func play_lesson():
	var hud = app.hud
	var board = hud.dashboard
	var panel = board.get_node("Guide/Radio")
	check(not panel.has_node("Text/Return"), "no exit button on the radio")
	check(panel.size.aspect() >= 2.47, "keep the radio wide")
	var idle := 0
	var last := ""
	var shots_taken := {}
	var waves := {}
	var retried := false
	var g = m.game
	var p = D.posts.academy
	for step in 600:
		if m.in_menu:
			break
		g = m.game
		app.advance_battle(0.1)
		app.refresh()
		if m.modal:
			check(m.modal == "enemy" and m.page == "brute", "expected first contact")
			if m.modal != "enemy":
				return false
			var facts = app.dialogs.get_node("Encounter/Record/Facts")
			check(facts.get_node("Physical/Label").text == "护甲" and facts.get_node("Magic/Label").text == "法抗", "dossier terminology")
			check(facts.get_node("Physical/Value").text == "3 级" and facts.get_node("Magic/Empty").visible, "visible brute defenses")
			await shot("guide-first-contact")
			key(KEY_ESCAPE)
			await frames(2)
			continue
		if g.lesson == "battle":
			waves[g.wave] = true
		if g.lesson == "field":
			check(g.nests.size() == 2 and g.count("wall") == 2, "second front and restored checkpoint")
			check(g.hp == D.rules.coreHP, "full health at the start of independent defense")
			check(board.get_node("Utilities/Lower/Dismantle").is_visible_in_tree(), "independent player can sell")
			var launch = board.get_node("Threat/Preparation/Launch")
			check(launch.get_node("Title").text == "立刻出怪", "orders name the visible launch button")
			check_controls(board)
			await shot("guide-field")
			if retried:
				tap(board.target_control("card-wall"))
				await frames(2)
				click(cell(D.cell(3, -2)))
				click(cell(D.cell(4, -1)))
				await frames(2)
				check(g.count("wall") == 4, "built two unmarked walls")
				key(KEY_ESCAPE)
				tap(launch)
			else:
				for collapsed in [true, false]:
					tap(board.target_control("dockToggle"))
					await frames(2)
					check(m.prefs.dockHidden == collapsed, "toggle during free deployment")
					check_controls(board)
					if collapsed:
						await shot("guide-folded")
				key(KEY_ENTER)
			await frames(2)
			check(g.phase == "combat", "launch the final wave")
			if g.phase != "combat":
				return false
			continue
		if not hud.cue or g.free_training:
			for j in 5:
				app.advance_battle(0.32)
				if (hud.cue and not g.free_training) or m.modal:
					break
			continue
		var line = hud.cue
		var context := "%s/%s %s" % [g.lesson, line.id, line.target]
		idle = idle + 1 if last == context else 0
		if idle > 2:
			check(false, "stuck at " + context + " focus=" + str(hud.map_focus) + " hover=" + str(m.hover))
			await shot("guide-stuck")
			return false
		last = context
		if idle == 0:
			print(roundi(g.time), " ", context)
		check("{" not in line.text and "{" not in line.title, context + " tokens")
		check_radio(panel, line)
		if line.id == "armor":
			check("90%" in line.text and "物理伤害" in line.text and "法术伤害" in line.text, "armor lesson matches damage")
		if line.id in [
			"passGun", "passWallPlace", "passDetour", "passIronPlace", "returnEnd", "passWave2",
			"loadingMetal", "specialize", "counter", "passWave4", "armor", "passArcPlace", "types", "front", "review", "passComplete"
		] and not shots_taken.has(line.id):
			await shot("guide-" + line.id)
			shots_taken[line.id] = true
		if line.id == "review":
			check(not retried and g.lost > 0, "first try leaked")
			if retried:
				return false
			click(cell(p.gapA))
			await frames(2)
			check(m.game == g and g.lesson == "review", "a map click cannot reset the attempt")
			if "--finish-after-leak" in OS.get_cmdline_user_args():
				tap(panel.get_node("Text/Finish"))
				await frames(2)
				check(g.lesson == "complete" and m.in_menu, "accept a surviving defense")
				return m.in_menu
			retried = true
			tap(panel.get_node("Text/Retry"))
		elif line.id == "passReady":
			click(cell(p.gapA))
			check(g.phase == "combat" and g.wave == 1, "blank battlefield advances once")
		elif line.advance:
			tap(panel.get_node("Text/Advance"))
		elif line.id == "passWallPlace":
			move(cell(p.gapA))
			button(cell(p.gapA), true)
			move(cell(p.gapB))
			app.advance_battle(0.0)
			check(m.preview.get("routes", []) != g.routes() and m.preview.get("detour", 0) > 0, "preview reroutes the enemy")
			check(not m.preview.has("coverage"), "no fire coverage overlay")
			var hint = board.get_node("Tool/Message").text
			check("合金" in hint and "绕行" not in hint and "覆盖" not in hint, "only price and placement count")
			await shot("guide-wall-preview")
			button(cell(p.gapB), false)
			check(g.count("wall") == 2, "drag both walls in one gesture")
		elif line.id in ["powerPipe", "forgePipe"]:
			if not m.underground:
				tap(board.target_control("card-pipe"))
			else:
				var order = Lesson.goal(g)
				if m.anchor == null:
					click(cell(order.from))
				click(cell(order.to))
			idle = 0
		elif line.target is int:
			check(hud.map_focus.get("target") == line.target, "visible target " + context)
			var point = cell(line.target) if not hud.map_focus else hud.map_focus.box.get_center()
			click(point)
		else:
			var control = board.target_control(line.target)
			if line.target == "skillOptions":
				control = control.get_node("Choice0")
			tap(control)
		await frames(2)
	check(waves.size() == 6 and g.wave == 6 and g.lesson == "complete", "finished six waves")
	check(retried and g.hp == D.rules.coreHP and g.lost == 0, "rerouted without a leak")
	check(g.count("wall") == 4 and g.guns[0].skills.size() > 0, "specialization and detour")
	check(g.stock.ammo > 0 and g.stock.power > 0 and g.guns.size() == 2, "all supply lines working")
	return m.in_menu
