## Step the actual deployment clock, checking that the HUD enters only after
## the camera stops. Forced refreshes and the dock animation share the layout.
extends "res://tests/driver.gd"


func run():
	app.set_process(false)
	key(KEY_ENTER)
	await frames(3)
	m.profile.grant("academy")
	m.prefs.reduced = false
	for stage in ["campaign", "academy"]:
		app.sortie(stage, true)
		await frames(2)
		app.deployment_action("start")
		var destination = app.deployment.destination.duplicate()
		check(app.launched and not destination.is_empty(), "take off " + stage)
		for j in 19:
			app._process(.2)
		check(app.launched and not app.hud.visible, "no HUD during descent")
		app._process(.09)
		check(not app.hud.visible and w.rig.pose() == destination, "camera stops first")
		app._process(.02)
		var dash = app.hud.dashboard
		var upper = dash.get_node("StatusBar")
		var lower = dash.get_node("Dock")
		var top0 = upper.position.y
		var bottom0 = lower.position.y
		check(not app.deploying and app.hud.visible, "land")
		check(upper.get_global_rect().end.y <= 0 and bottom0 >= dash.size.y, "both layers start outside")
		check(dash.get_node("Labels").modulate.a == 0, "no flashing world labels")
		await shot("arrival-" + stage + "-before")
		var prev_top = top0
		var prev_bottom = bottom0
		for j in 36:
			app.advance_battle(1.0 / 60)
			check(
				upper.position.y >= prev_top - .01 and lower.position.y <= prev_bottom + .01,
				"monotonic entry"
			)
			check(w.rig.pose() == destination, "steady destination")
			prev_top = upper.position.y
			prev_bottom = lower.position.y
			if j == 8:
				check(upper.position.y > top0 and upper.position.y < 0, "upper in motion")
				check(
					lower.position.y < bottom0 and lower.get_global_rect().end.y > dash.size.y,
					"lower in motion"
				)
				app.refresh()
				check(
					absf(prev_top - upper.position.y) < .001 and absf(prev_bottom - lower.position.y) < .001,
					"refresh without shift"
				)
				await shot("arrival-" + stage + "-mid")
		check(is_zero_approx(upper.position.y), "status reaches top")
		check(is_equal_approx(lower.get_global_rect().end.y, dash.size.y), "dock reaches bottom")
		check(dash.get_node("Labels").modulate.a == 1, "markers visible")
		app.refresh()
		check(is_equal_approx(lower.get_global_rect().end.y, dash.size.y), "no residual displacement")
		await shot("arrival-" + stage + "-end")
		app.open_menu(true)
	m.prefs.reduced = true
	app.sortie("academy", true)
	app.deployment_action("start")
	check(
		(
			not app.deploying
			and app.hud.visible
			and is_zero_approx(app.hud.dashboard.get_node("StatusBar").position.y)
		),
		"reduced motion bypass"
	)
