## Menu -> changed loadout -> launch -> field controls -> combat resume.
extends "res://tests/driver.gd"
const Build := preload("res://sim/construction.gd")
var g
var rig


func run():
	app.set_process(false)
	m.prefs.reduced = true
	m.prefs.gm = true
	app.apply_preferences()
	rig = w.rig
	await sortie()
	await camera()
	await construction()
	await save_and_resume()


func sortie():
	tap(app.title.get_node("Operations/Levels"))
	await frames(3)
	var board = app.levels.get_node("Board")
	check(m.levels and not m.profile.allowed("campaign"), "new profile locks campaign")
	tap(app.level_buttons()[1])
	check(not app.deploying, "locked stage cannot launch")
	tap(board.get_node("Progress/GM"))
	await frames(2)
	check(app.levels.gm, "GM switch")
	await shot("ops-gm")
	tap(app.levels.cards[0].get_node("Grant"))
	check(
		m.profile.cleared == 1 and m.profile.allowed("campaign") and not m.profile.allowed("dunes"),
		"grant course chain"
	)
	tap(board.get_node("Progress/GM"))
	tap(app.level_buttons()[1])
	await frames(3)
	var d = app.deployment
	check(d.interactive and d.mode == "campaign", "campaign loadout")
	if not d.interactive:
		return
	var buttons = {}
	for card in d.cards:
		buttons[card.get_meta("unit")] = card
	tap(buttons.repair)
	check(
		"repair" not in d.kit.tactics and "选满" in d.tablet.get_node("Kit/Hint").text,
		"reject excess equipment"
	)
	tap(buttons.charge)
	tap(buttons.repair)
	tap(buttons.mortar)
	check(
		"repair" in d.kit.tactics and "charge" not in d.kit.tactics and "mortar" not in d.kit.towers,
		"customize loadout"
	)
	await shot("ops-loadout")
	tap(d.tablet.get_node("Footer/Launch"))
	await frames(3)
	g = m.game
	check(not m.in_menu and not app.deploying and g.mode == "campaign", "land on campaign")
	check(g.equipped("repair") and not g.equipped("mortar"), "committed loadout")
	check(
		(
			app.hud.dashboard.target_control("card-repair").visible
			and not app.hud.dashboard.target_control("card-mortar").visible
		),
		"kit reflected on toolbar"
	)
	key(KEY_5)
	check(not m.tool, "unequipped shortcut rejected")
	key(KEY_N)
	check(m.tool == "repair", "equipped shortcut works")
	key(KEY_ESCAPE)
	app.advance_battle(0.02)
	await shot("ops-basin")


func touch(index: int, pos: Vector2, down: bool):
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = pos
	event.pressed = down
	root.push_input(event, true)


func finger(index: int, pos: Vector2):
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = pos
	root.push_input(event, true)


func drag(a: Vector2, b: Vector2, index := MOUSE_BUTTON_LEFT, shift := false):
	move(a)
	button(a, true, index, shift)
	move(b)
	button(b, false, index, shift)


func smooth_top():
	var prior = rig.pose()
	var paused = m.paused
	var btn = app.hud.dashboard.get_node("Utilities/Lower/Top")
	m.paused = true
	m.prefs.reduced = false
	key(KEY_Y)
	check(rig.pose() == prior, "no snapping into top view")
	var progress = [prior.pitch]
	for j in 6:
		app.advance_battle(.07)
		progress.append(rig.pitch)
		check(rig.pitch > progress[j] and rig.pitch <= PI / 2, "ascending while paused")
		check(rig.yaw == prior.yaw and rig.focus == prior.focus and rig.zoom == prior.zoom, "stable pivot")
		if j == 2:
			await shot("ops-top-half")
	check(progress[1] - progress[0] < progress[3] - progress[2], "ease in")
	check(progress[6] - progress[5] < progress[4] - progress[3], "ease out")
	check(rig.top_view and btn.get_node("Label").text == "还原", "finish at exactly 90 degrees")
	await shot("ops-top")
	tap(btn)
	check(rig.top_view, "no snapping back from HUD")
	app.advance_battle(.17)
	check(rig.pitch > prior.pitch and rig.pitch < PI / 2, "descending")
	var mid = rig.pitch
	key(KEY_Y)
	check(rig.pitch == mid, "reverse in place")
	app.advance_battle(.09)
	check(rig.pitch > mid, "reverse towards top")
	key(KEY_Y)
	app.advance_battle(.5)
	check(rig.pose() == prior and not rig.transition, "restore exact initial tilt after reversing")
	key(KEY_Y)
	key(KEY_Y)
	check(rig.pose() == prior and not rig.transition, "two inputs in a single frame cancel")
	key(KEY_Y)
	app.advance_battle(.15)
	rig.pan(Vector2(32, -41))
	rig.zoom_by(1.12)
	var moved = rig.pose()
	app.advance_battle(.5)
	key(KEY_Y)
	app.advance_battle(.5)
	check(rig.pitch == prior.pitch and rig.focus == moved.focus and rig.zoom == moved.zoom, "preserve pan and zoom")
	key(KEY_Y)
	app.advance_battle(.18)
	var c = cell(D.HOME)
	drag(c, c + Vector2(0, -32), MOUSE_BUTTON_RIGHT)
	var manual = rig.pitch
	app.advance_battle(.6)
	check(rig.pitch == manual and not rig.transition and not rig.top_view, "manual tilt interrupts")
	rig.restore(prior)
	key(KEY_Y)
	app.advance_battle(.08)
	key(KEY_P)
	app.advance_battle(.6)
	key(KEY_P)
	app.advance_battle(.6)
	check(rig.top_view, "pipe mode keeps requested top pose")
	key(KEY_Y)
	app.advance_battle(.6)
	check(rig.pose() == prior, "pipe mode retains original pitch")
	m.prefs.reduced = true
	m.paused = paused


func camera():
	key(KEY_F)
	var center = cell(D.HOME)
	touch(0, center, true)
	touch(0, center, false)
	check(m.selected == D.HOME, "finger select")
	key(KEY_ESCAPE)
	var original = rig.pose()
	var a = center + Vector2(60, 0)
	click(a, MOUSE_BUTTON_WHEEL_UP)
	check(rig.zoom > 1 and rig.project(D.pos(D.HOME)).x < center.x, "wheel tracks cursor")
	var before_drag = rig.pose()
	drag(center, a)
	check(rig.pose() == before_drag, "left drag reserves the map for construction")
	drag(center, a, MOUSE_BUTTON_MIDDLE)
	check(rig.focus != before_drag.focus and rig.yaw == original.yaw, "middle drag pans")
	var panned = rig.focus
	drag(a, center + Vector2(0, 30), MOUSE_BUTTON_RIGHT)
	check(
		rig.yaw != original.yaw and rig.pitch != original.pitch and rig.focus == panned, "right drag orbits"
	)
	key(KEY_F)
	check(rig.pose() == original, "reset camera")
	touch(1, center - Vector2(45, 0), true)
	touch(2, center + Vector2(45, 0), true)
	finger(2, center + Vector2(86, 0))
	touch(1, center - Vector2(45, 0), false)
	touch(2, center + Vector2(86, 0), false)
	check(rig.zoom > 1.3 and not m.drag and m.selected == null, "pinch without placing")
	key(KEY_B)
	check(rig.zoom < 1, "overview")
	var overview_pitch = rig.pitch
	key(KEY_R)
	check(rig.pitch != overview_pitch, "change tilt")
	key(KEY_Y)
	check(rig.top_view, "top-down")
	key(KEY_Y)
	check(not rig.top_view, "restore tilt")
	await smooth_top()
	key(KEY_F)
	var radar = app.hud.dashboard.get_node("Radar/Map")
	click(radar.get_global_rect().get_center() + Vector2(25, 8))
	check(rig.focus.length() > 1, "radar navigation")
	key(KEY_F)
	key(KEY_M)
	key(KEY_G)
	key(KEY_V)
	key(KEY_J)
	check(
		not m.prefs.sound and not m.prefs.grid and not m.prefs.paths and m.prefs.dockHidden, "preference keys"
	)
	key(KEY_J)
	key(KEY_V)
	key(KEY_G)
	key(KEY_C)
	check(m.watch and not app.hud.dashboard.visible, "cinematic camera")
	key(KEY_T)
	key(KEY_SPACE)
	check(m.speed == 2 and m.paused, "watch transport")
	key(KEY_ESCAPE)
	check(not m.watch and m.paused, "return preserving pause")
	key(KEY_ENTER)
	check(g.wave == 0, "cannot start while paused")
	key(KEY_SPACE)
	await frames(2)


func construction():
	g = Battle.new(712, "campaign", g.loadout)
	app.replace(g)
	key(KEY_F)
	key(KEY_Y)
	rig.zoom_by(0.75)
	await frames(2)
	app.advance_battle(0.1)
	var path := []
	for z in range(-3, 4):
		for x in range(-5, 3):
			var row := [D.cell(x, z), D.cell(x + 1, z), D.cell(x + 2, z)]
			if Build.wall_plan(g, row).filled.size() == 3:
				path = row
				break
		if path:
			break
	check(path.size() == 3, "wall site")
	if not path:
		return
	var a = cell(path[0])
	var b = cell(path[2])
	key(KEY_8)
	var focus = rig.focus
	drag(a, b, MOUSE_BUTTON_MIDDLE)
	check(rig.focus != focus and g.buildings.is_empty() and m.tool == "wall", "middle pan keeps wall tool")
	rig.pan_to(focus)
	move(a)
	button(a, true)
	move(b)
	check(m.preview.get("filled", []).size() == 3 and g.buildings.is_empty(), "uncommitted wall preview")
	app.advance_battle(0.05)
	await shot("ops-preview")
	button(b, false)
	check(g.count("wall") == 3, "commit continuous row")
	app.advance_battle(0.05)
	key(KEY_X)
	drag(a, b)
	check(g.count("wall") == 0, "dismantle continuous row")
	click(a, MOUSE_BUTTON_RIGHT)
	check(not m.tool, "right-click cancel")
	key(KEY_4)
	click(a, MOUSE_BUTTON_LEFT, true)
	check(m.tool == "gun" and g.count("gun") == 1, "shift retains selected tower")
	click(b)
	check(not m.tool and g.count("gun") == 2, "single-click placement")
	app.advance_battle(0.05)
	key(KEY_P)
	check(m.underground, "enter conduits")
	key(KEY_R)
	check(m.vertical, "bend order")
	drag(a, b)
	check(g.pipes.size() == 2, "drag pipe")
	await frames(2)
	app.advance_battle(0.04)
	await shot("ops-pipe")
	key(KEY_X)
	check(m.erasing and not m.vertical, "pipe removal mode")
	drag(b, a)
	check(not g.pipes, "pipe removal drag")
	click(a)
	check(m.pipe_anchor != null, "set anchor")
	click(b, MOUSE_BUTTON_RIGHT)
	check(m.underground and m.pipe_anchor == null, "cancel anchor")
	key(KEY_ESCAPE)
	check(not m.underground, "exit pipe view")
	key(KEY_F)
	await frames(2)


func save_and_resume():
	key(KEY_ENTER)
	check(g.phase == "combat" and g.checkpoint != null, "launch wave with checkpoint")
	for j in 9:
		app.advance_battle(0.21)
	var wave_time = g.time
	var seed_value = g.seed_value
	var metal = g.stock.metal
	check(not g.enemies.is_empty(), "active enemies")
	key(KEY_ESCAPE)
	await frames(2)
	app.advance_battle(0.2)
	check(g.time == wave_time, "modal suspends simulation")
	tap(app.dialogs.get_node("Settings/Footer/Title"))
	await frames(2)
	check(m.in_menu and m.profile.resume("campaign").time == wave_time, "save on return")
	key(KEY_ENTER)
	await frames(2)
	tap(app.level_buttons()[1])
	await frames(3)
	check(not app.deploying and m.modal == "resumeBattle", "resume choice")
	await shot("ops-resume")
	tap(app.dialogs.get_node("ResumeBattle/Footer/Continue"))
	await frames(3)
	g = m.game
	check(m.paused and g.phase == "combat", "resume paused")
	check(g.equipped("repair") and not g.equipped("mortar"), "resume retains custom equipment")
	check(
		g.time == wave_time and g.seed_value == seed_value and g.stock.metal == metal and g.count("gun") == 2,
		"resume retains world"
	)
	key(KEY_SPACE)
	app.advance_battle(0.1)
	check(g.time > wave_time, "resume fighting")
