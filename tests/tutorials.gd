## Finish each lesson using the controls and map marks presented to the player.
## Advance the actual game clock while awaiting deliveries and combat events.
extends "res://tests/driver.gd"


func run():
	app.set_process(false)
	m.prefs.reduced = true
	app.apply_preferences()
	key(KEY_ENTER)
	await frames(2)
	for mode in ["academy", "range"]:
		check(m.levels and m.profile.recommended() == mode, "recommended lesson " + mode)
		key(KEY_ENTER)
		await frames(2)
		check(app.deploying and app.deployment.mode == mode, "deploy " + mode)
		key(KEY_ENTER)
		await frames(3)
		check(not m.in_menu and m.game.mode == mode, "begin " + mode)
		if not await play_lesson(mode):
			return
		check(m.in_menu and m.levels, "back to stage cards")
		check(not m.profile.resume(mode), "finished lesson reset")
	check(m.profile.cleared == 2 and m.profile.allowed("campaign"), "unlock campaign")
	check(m.profile.contacts.crawler.read, "read the first contact")
	await shot("guide-graduation")


func play_lesson(mode: String):
	var hud = app.hud
	var board = hud.dashboard
	var g = m.game
	var idle := 0
	var last := ""
	var shots_taken := {}
	var waves := {}
	for step in 600:
		if m.in_menu:
			break
		app.advance_battle(0.1)
		app.refresh()
		if m.modal:
			check(m.modal == "enemy" and m.page == "crawler", "expected first contact")
			if m.modal != "enemy":
				return false
			await shot("guide-first-contact")
			key(KEY_ESCAPE)
			await frames(2)
			continue
		if not hud.cue:
			for j in 5:
				app.advance_battle(0.32)
				if hud.cue or m.modal:
					break
			continue
		var line = hud.cue
		var context := "%s/%s/%s %s" % [mode, g.lesson, line.id, line.target]
		idle = idle + 1 if last == context else 0
		if idle > 2:
			check(false, "stuck at " + context + " focus=" + str(hud.map_focus) + " hover=" + str(m.hover))
			await shot("guide-stuck")
			return false
		last = context
		if idle == 0:
			print(roundi(g.time), " ", context)
		if g.lesson == "battle":
			waves[g.wave] = true
		check("{" not in line.text and "{" not in line.title, context + " tokens")
		if (
			(
				line.id
				in [
					"passIronPlace",
					"returnEnd",
					"loadingMetal",
					"price",
					"passWallTwoPlace",
					"passWave2",
					"specialize",
					"rangeWave1",
					"rangePowerPlace",
					"rangeMortarPlace",
					"rangeWave3",
					"rangeComplete"
				]
			)
			and not shots_taken.has(line.id)
		):
			await shot("guide-" + line.id)
			shots_taken[line.id] = true
		if line.advance:
			tap(board.get_node("Guide/Radio/Text/Advance"))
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
	check(
		waves.size() == 3 and g.wave == 3 and g.lesson == "complete" and g.hp > 0,
		mode + " survived all waves"
	)
	check(g.stock.ammo > 0 and g.kills > 0, mode + " functioning ammunition supply")
	if mode == "academy":
		check(
			g.count("wall") == 2 and g.guns[0].level == D.data.tiers[0] and g.guns[0].skills,
			"specialization and detour"
		)
	else:
		check(g.stock.power > 0 and g.guns.size() == 4, "energy grid and all four defenses")
	return m.in_menu
