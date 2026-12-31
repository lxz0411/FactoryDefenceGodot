## Android launches in landscape. Narrow windows still exercise the fallback
## layout and back gestures without changing the device orientation.
extends "res://tests/touch.gd"
const Main := preload("res://game/main.gd")
const BACK := Node.NOTIFICATION_WM_GO_BACK_REQUEST


func rotate(screen: Vector2i):
	root.size = screen
	await frames(3)
	root.content_scale_size = Main.handheld_size(Vector2(screen))
	await frames(4)


func run():
	check(
		ProjectSettings.get_setting("display/window/handheld/orientation")
		== DisplayServer.SCREEN_SENSOR_LANDSCAPE,
		"Android starts in landscape, including when portrait rotation is locked"
	)
	for width in [720, 1080, 1440]:
		var narrow := Main.handheld_size(Vector2(width, width * 20. / 9.))
		var wide := Main.handheld_size(Vector2(width * 20. / 9., width))
		check(narrow == Vector2i(600, 1333), "portrait independent of density")
		check(wide == Vector2i(1587, 714), "landscape independent of density")
	await rotate(Vector2i(540, 1080))
	m.profile.grant("dunes")
	m.prefs.reduced = true
	app.apply_preferences()
	app.refresh()
	await frames(5)
	await hit(app.title.get_node("Operations/Levels"))
	check(m.levels and app.levels.get_node("Board/Stages").columns == 1, "portrait level cards")
	if not m.levels:
		return
	await hit(app.level_buttons()[3])
	check(app.deploying and app.deployment.tablet.name == "Portrait", "portrait tablet")
	if not app.deploying:
		return
	await shot("handheld-portrait")
	app._notification(BACK)
	await frames(4)
	check(not app.deploying and m.levels, "system back cancels deployment")
	await rotate(Vector2i(1080, 540))
	await hit(app.level_buttons()[3])
	check(app.deploying and app.deployment.tablet.name == "Tablet", "landscape tablet")
	await hit(app.deployment.tablet.get_node("Footer/Launch"))
	if app.deploying:
		app._notification(BACK)
	await frames(6)
	check(not app.deploying and m.game.polar, "polar entry")
	if not m.game.polar:
		return
	app.set_process(false)
	g = m.game
	dash = app.hud.dashboard
	inspector = dash.inspector
	w.rig.pan_to(Vector2(2., 0.))
	app.advance_battle(0.)
	await frames(3)
	await hit(dash.target_control("card-cryo"))
	check(m.tool == "cryo", "select freezer")
	app._notification(BACK)
	check(not m.tool and not m.modal, "cancel construction")
	await hit(dash.target_control("card-cryo"))
	await finger_at(cell(D.cell(3, 0)))
	check(g.ice.has(D.cell(6, 0)), "touch freezes sea")
	await hit(dash.target_control("card-gun"))
	await finger_at(cell(D.cell(6, 0)))
	check(g.buildings.has(D.cell(6, 0)), "touch places sea battery")
	app.advance_battle(0.)
	await frames(4)
	await shot("handheld-battery")
	app.orders.cancel()
	app._notification(BACK)
	check(m.modal == "settings", "open settings")
	app._notification(BACK)
	check(not m.modal, "return to ice")
