## Check the usable rectangles, not only the visibility of each button.
extends "res://tests/driver.gd"
var dash
var dock


func run():
	app.set_process(false)
	m.prefs.reduced = false
	dash = app.hud.dashboard
	dock = dash.get_node("Dock")
	var screen = app.title.get_global_rect().grow(1.0)
	for item in app.title.get_node("Operations").get_children():
		check(screen.encloses(item.get_global_rect()), "main menu button " + item.name)
	check(
		not app.title.get_node("Saving").get_global_rect().intersects(
			app.title.get_node("Operations/Exit").get_global_rect()
		),
		"player footer clear"
	)
	app.replace(Battle.new(712))
	await frames(3)
	move(Vector2(1, 1))
	await shot("layout-idle")
	key(KEY_4)
	await frames(3)
	check(m.tool == "gun", "selected gun")
	check("合金" in dash.get_node("Tool/Message").text, "selected cost")
	check_panel("Tool")
	await shot("layout-build")
	var start = dock.position.y
	key(KEY_J)
	for i in 18:
		app.advance_battle(1. / 60)
		if i == 7:
			check(dock.position.y > start and dock.position.y < dash.size.y, "middle of slide")
			check_panel("Tool")
			await shot("layout-slide")
	check(m.prefs.dockHidden and dock.position.y == dash.size.y, "fully hidden")
	check_panel("Tool")
	key(KEY_J)
	app.advance_battle(.28)
	check(is_equal_approx(start, dock.position.y), "returns to exact height")
	tap(dash.get_node("Tool"))
	check(m.tool == null, "touch cancel")
	key(KEY_P)
	await frames(3)
	check(m.underground, "entered pipes")
	check_panel("Pipe")
	await shot("layout-pipe")
	key(KEY_P)
	app.replace(Battle.new(712, "academy"))
	await frames(3)
	var face = dash.get_node("Guide/Radio/Portrait")
	check(face.visible, "officer fits this screen")
	check(
		face.get_global_rect().grow(.15).encloses(face.get_node("Officer").get_global_rect()),
		"no portrait spill"
	)
	tap(dash.target_control("card-gun"))
	await frames(4)
	check(not app.hud.get_node("Feedback/Tooltip").visible, "tooltip hides after selecting")
	check(
		not dash.get_node("Tool").get_global_rect().intersects(
			dash.get_node("Guide/Radio").get_global_rect()
		),
		"no overlap with guide"
	)
	await shot("layout-teaching")


func check_panel(name: String):
	var control = dash.get_node(name)
	check(control.is_visible_in_tree() and not control.has_node("Key"), "cost only " + name)
	var box = control.get_global_rect()
	check(dash.get_global_rect().encloses(box), "inside screen")
	for target in [
		"Radar",
		"Utilities/Lower",
		"Utilities/Orbital",
		"Dock/Tray",
		"Dock/Handle/Toggle",
		"Dock/Handle/Surface"
	]:
		var other = dash.get_node(target)
		if other.is_visible_in_tree():
			check(
				not box.intersects(other.get_global_rect()),
				name + " clear of " + target + " " + str(box) + " " + str(other.get_global_rect())
			)
