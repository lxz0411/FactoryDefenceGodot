## Persistence of quality selection and transitions across game states.
extends "res://tests/driver.gd"


func run():
	var settings = app.dialogs.get_node("Settings")
	var quality = settings.get_node("Quality")
	var atmosphere = w.get_node("Atmosphere")
	var capture = atmosphere.get_node("Surface")
	var camera = w.rig
	m.profile.grant("campaign")
	app.replace(Battle.new(712, "dunes"))
	app.hud.frame_start(m, w)
	await frames(2)
	for chip in app.hud.dashboard.get_node("StatusBar/Inventory").get_children():
		var art = chip.get_node("Image").get_global_rect()
		var name = chip.get_node("Title").get_global_rect()
		check(art.end.x - 1.0 <= name.position.x, "stock title clear of " + str(chip.name) + " icon")
	var original = w.reactor.get_node("Foundation").mesh
	var marked = camera.project(Vector3.ZERO)
	var initial = app.hud.dashboard.get_node("StatusBar").get_global_rect()
	for index in [2, 1, 0]:
		key(KEY_ESCAPE)
		await frames(14)
		check(settings.visible, "settings on the active map")
		quality.select(index)
		quality.item_selected.emit(index)
		var mode = ["auto", "high", "low"][index]
		check(m.prefs.quality == mode and quality.selected == index, "quality " + mode)
		if index == 2:
			tap(settings.get_node("Reduced"))
			check(m.prefs.reduced and w.reduced, "reduced motion")
		elif index == 1:
			tap(settings.get_node("Reduced"))
			check(not m.prefs.reduced and not w.reduced, "restore motion")
		key(KEY_ESCAPE)
		await frames(8)
		check(not m.modal and not m.paused, "resume")
		check(atmosphere.graphics.shadows == (index != 2), "sun pass")
		check(atmosphere.get_node("ContactShadows").visible == atmosphere.graphics.high, "contact pass")
		check(
			is_equal_approx(root.scaling_3d_scale, atmosphere.graphics.resolution_scale(Vector2(root.size))),
			"render budget"
		)
		check(original == w.reactor.get_node("Foundation").mesh, "same full detail asset")
		check(camera.project(Vector3.ZERO).is_equal_approx(marked), "aim unchanged")
		check(
			app.hud.dashboard.get_node("StatusBar").get_global_rect().is_equal_approx(initial),
			"native HUD geometry"
		)
		check(w.surface_at(camera.project(Vector3.UP)) == D.HOME, "geometry picking")
		check(
			not atmosphere.get_node("Wind").visible if m.prefs.reduced else true, "no dust in reduced motion"
		)
		await shot("quality-" + mode)
	key(KEY_P)
	await frames(28)
	check(capture.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "underground capture")
	app.command("returnTitle")
	await frames(3)
	check(m.in_menu and not w.visible, "leave underground")
	check(capture.render_target_update_mode == SubViewport.UPDATE_DISABLED, "suspend hidden viewport")
	app.replace(m.profile.resume("dunes"))
	await frames(3)
	check(not m.underground and w.rig.cull_mask == 1, "re-enter on surface")
	key(KEY_P)
	await frames(27)
	check(capture.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "re-enable underground rendering")
	key(KEY_P)
	await frames(28)
	check(capture.render_target_update_mode == SubViewport.UPDATE_DISABLED, "release capture on exit")
	var tick = m.game.time
	app._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	app._process(0.25)
	check(m.game.time == tick and app.background and app.sound.inactive, "simulation stopped on suspend")
	app._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	app._process(0.25)
	check(m.game.time > tick and not app.background and not app.sound.inactive, "resume from suspend")
