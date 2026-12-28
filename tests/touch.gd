## Classic fixed basin, as used by the mobile production walkthrough.
## All interactions pass through Godot's input parser.
extends "res://tests/driver.gd"
var dash
var inspector
var g


func finger_at(point: Vector2):
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.pressed = down
		event.position = root.get_final_transform() * point
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await frames(1)
	await frames(2)


func hit(control: Control):
	if control == null or not control.is_visible_in_tree():
		check(false, "No visible control " + str(control))
		return
	var box := control.get_global_rect()
	check(Rect2(Vector2.ZERO, app.hud.size).has_point(box.get_center()), "reachable " + str(control.name))
	await finger_at(box.get_center())


func run():
	app.set_process(false)
	if root.size.x > root.size.y:
		root.size = Vector2i(390, 844)
		await frames(3)
	if DisplayServer.get_name() == "headless":
		root.content_scale_size = Vector2i(588, 1273)
		await frames(3)
	m.profile.grant("academy")
	g = Battle.new(712, "campaign", null, true)
	m.profile.save(g)
	m.prefs.reduced = true
	app.apply_preferences()
	app.refresh()
	await frames(3)
	dash = app.hud.dashboard
	inspector = dash.inspector
	await hit(app.title.get_node("Operations/Levels"))
	check(m.levels, "touch opened levels")
	if not m.levels:
		return
	await hit(app.level_buttons()[1])
	check(m.modal == "resumeBattle" and not app.deploying, "touch opens resume prompt")
	if m.modal != "resumeBattle":
		return
	await hit(app.dialogs.get_node("ResumeBattle/Footer/Continue"))
	check(not app.deploying and m.game == g and not m.paused, "launch")
	if app.deploying:
		return
	app.advance_battle(0.05)
	await frames(3)
	await shot("touch-start")
	var toggle = dash.target_control("dockToggle")
	await hit(toggle)
	check(m.prefs.dockHidden, "fold dock")
	await hit(toggle)
	check(not m.prefs.dockHidden, "expand dock")
	await hit(dash.target_control("card-mine"))
	check(m.tool == "mine", "touch mining card")
	var mine = D.cell(5, -2)
	if root.size == Vector2i(390, 844):
		check(
			(root.get_final_transform() * cell(mine)).distance_to(Vector2(352, 442)) < 1.0,
			"same picking coordinates as web"
		)
	await finger_at(cell(mine))
	check(g.count("mine") == 1 and not m.tool, "touch placement")
	await shot("touch-placed")
	if not g.count("mine"):
		return
	await build("foundry", 3, -2)
	await connect_factory(mine, D.cell(3, -2))
	check(g.stock.metal == 320, "classic production line costs 95")
	await hit(dash.target_control("surface"))
	wait_sim(6)
	check(not m.underground and g.stock.metal > 320, "first alloy delivery")
	await build("mine", -4, 3)
	await build("ammo", -3, 2)
	await connect_factory(D.cell(-4, 3), D.cell(-3, 2))
	wait_sim(6)
	check(g.stock.ammo > 0, "first ammunition delivery")
	await shot("touch-pipes")
	await hit(dash.target_control("surface"))
	await build("gun", -2, 1)
	var site = D.cell(-2, 1)
	await finger_at(cell(site))
	check(m.selected == site and inspector.visible, "inspect gun")
	if m.selected != site:
		return
	var gun = g.buildings[site]
	for level in [2, 3]:
		await hit(inspector.upgrade)
		check(gun.has("upgrade"), "start machine work")
		wait_sim(6)
		await frames(4)
		app.refresh()
		check(gun.level == level, "gun Lv." + str(level))
		check_feedback()
		await shot("touch-lv" + str(level))
	check(inspector.choosing, "ready to specialize")
	check(not dash.get_node("Threat").get_global_rect().intersects(inspector.box()), "clear of wave panel")
	await hit(inspector.body.get_node("Battery/Options/Choice0"))
	check(gun.skills == ["burst"], "select five-round burst")
	await hit(inspector.body.get_node("Battery/Tokens").get_child(0))
	var notices = app.hud.get_node("Feedback").queue
	check(notices and "五连速射" in notices[0].text, "equipped perk info")
	await hit(inspector.header.get_node("Dismiss"))
	await hit(dash.target_control("card-beacon"))
	var site_beacon := D.cell(-1, 6)
	# In a shorter window the radar covers the scout site as well as the cache.
	if dash.get_node("Radar/Map").get_global_rect().has_point(cell(site_beacon)):
		await hit(toggle)
	await finger_at(cell(site_beacon))
	check(g.count("beacon") == 1, "construct beacon")
	if not m.prefs.dockHidden:
		await hit(toggle)
	wait_sim(0.4)
	await finger_at(cell(D.cell(-2, 8)))
	check(g.matrices == 1, "retrieve the southern cache")
	await hit(toggle)
	await hit(dash.target_control("stock-matrix"))
	await hit(inspector.upgrade)
	check(g.core_level == 2 and g.cap.ammo == 157 and g.matrices == 0, "reactor upgrade")
	await frames(3)
	app.refresh()
	check_feedback()
	await shot("touch-core")
	await hit(inspector.header.get_node("Dismiss"))
	root.size = Vector2i(844, 390)
	if DisplayServer.get_name() == "headless":
		root.content_scale_size = Vector2i(1370, 633)
	await frames(6)
	await hit(dash.get_node("StatusBar/Actions/Help"))
	await frames(8)
	check(m.modal == "manual", "manual in landscape")
	var page = app.dialogs.get_node("Manual/Pages/Quick")
	var start: Vector2 = page.get_global_rect().get_center() + Vector2(0, 120)
	await swipe(start, start - Vector2(0, 230))
	check(page.scroll_vertical >= 70, "drag the help chapter up")
	await shot("touch-quick")
	await hit(app.dialogs.get_node("Manual/Header/Dismiss"))
	await hit(dash.get_node("StatusBar/Actions/Settings"))
	await hit(app.dialogs.get_node("Settings/Saves/Save"))
	check(m.profile.bookmark and m.profile.pinned_battle().core_level == 2, "touch save preserves core")
	await hit(app.dialogs.get_node("Settings/Saves/Load"))
	check(m.modal == "archive", "touch archive")
	await shot("touch-archive")
	await hit(app.dialogs.get_node("Archive/Details/Manual"))
	check(m.game.core_level == 2 and not m.modal, "resume pinned touch progress")


func wait_sim(seconds: float):
	var n := ceili(seconds / 0.2)
	for j in n:
		app.advance_battle(seconds / n)
	app.refresh()


func build(tool: String, x: int, z: int):
	await hit(dash.target_control("card-" + tool))
	check(m.tool == tool, "select " + tool)
	var i = D.cell(x, z)
	await finger_at(cell(i))
	check(g.buildings.get(i, {}).get("type") == tool, "construct " + tool)
	wait_sim(0.05)


func connect_factory(mine: int, processor: int):
	await hit(dash.target_control("card-pipe"))
	check(m.underground and w.rig.top_view, "enter top view")
	await finger_at(cell(mine))
	check(m.pipe_anchor == mine, "tap ore mine")
	await finger_at(cell(processor))
	check(m.pipe_anchor == processor, "continue from factory")
	await finger_at(cell(D.HOME))
	check(m.pipe_anchor == null and not g.pipes.is_empty(), "return to core")


func swipe(start: Vector2, end: Vector2):
	var prev: Vector2 = root.get_final_transform() * start
	var press := InputEventScreenTouch.new()
	press.position = prev
	press.pressed = true
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	await frames(1)
	for j in range(1, 8):
		var p := root.get_final_transform() * start.lerp(end, j / 7.0)
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = p
		drag.relative = p - prev
		drag.screen_relative = p - prev
		Input.parse_input_event(drag)
		Input.flush_buffered_events()
		prev = p
		await frames(1)
	var release := InputEventScreenTouch.new()
	release.position = prev
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	await frames(4)


func check_feedback():
	var feedback = app.hud.get_node("Feedback")
	check(m.touch_input and not feedback.get_node("Tooltip").visible, "no mouse hint after touch")
	for toast in feedback.get_node("Notices").get_children():
		if toast.visible:
			check(not toast.get_global_rect().intersects(inspector.box()), "notification clear of inspector")
