## Render the whole 640-enemy final wave at the 30 Hz simulation rate, sampling
## display frames every 0.32 seconds. No arena setup or combat shortcuts.
extends "res://tests/driver.gd"


func run():
	# Compare the same debris and muzzle flashes in the exported pack.
	seed(712)
	app.set_process(false)
	var fx = w.get_node("Effects")
	var layers = fx.get_children().filter(func(layer): return layer is MultiMeshInstance3D)
	for type in D.bugs:
		for prefix in ["bug-", "leg-1", "leg1"]:
			check(fx.departures.buffers.has(prefix + type), "static afterimage " + prefix + type)
	for layer in layers:
		var expected = {
			"Decals": 4100,
			"Faults": 128,
			"Light": 6500,
			"Haze": 1500,
			"Signals": 512,
			"Plasma": 2048,
			"Pyro": 1536,
			"Brass": 512,
			"Shards": 1024
		}[String(layer.name)]
		check(
			layer.capacity == expected and layer.multimesh.instance_count == expected,
			"authored capacity for " + layer.name
		)
	# Stress a real layer before the game resets its counters on the first tick.
	var signals = fx.get_node("Signals")
	signals.begin(w.rig)
	for j in 513:
		signals.flat(Vector3(2, 0.5, 0), 0.5, 0.5, 0x65edff, 0.25)
	signals.finish()
	check(signals.allocated == 1024 and signals.n == 513, "overflow expands without dropping stamps")
	if DisplayServer.get_name() != "headless":
		for index in [0, 512]:
			check(
				signals.multimesh.get_instance_transform(index).origin == Vector3(2, 0.5, 0),
				"retained flash position"
			)
			check(is_equal_approx(signals.multimesh.get_instance_color(index).a, 0.25), "retained opacity")
	m.profile.grant("academy")
	var g = Battle.restore(D.load_json("res://tests/late_basin.json"))
	app.replace(g)
	key(KEY_ENTER)
	await frames(3)
	check(g.wave == 15, "enter the last basin wave")
	check(g.plan.count == 640 and g.phase == "combat", "final wave manifest")
	key(KEY_T)
	key(KEY_T)
	check(m.speed == 3, "fast forward")
	var peak := 0
	var light = w.get_node("Effects/Light")
	var max_flashes := 0
	var peak_layers := {}
	var busy := false
	var boss := false
	var hits := false
	var t0 := Time.get_ticks_msec()
	for j in range(174):
		if g.ended:
			break
		app.advance_battle(0.32)
		peak = maxi(peak, g.enemies.size())
		max_flashes = maxi(max_flashes, light.n)
		for layer in layers:
			peak_layers[layer.name] = maxi(layer.n, peak_layers.get(layer.name, 0))
		check(g.enemies.size() <= 640 and g.events.is_empty(), "consume all discrete events")
		await frames(1)
		if j == 7:
			await shot("basin-opening")
		if not busy and g.enemies.size() >= 100:
			busy = true
			await shot("basin-swarm")
		if not boss and app.hud.dashboard.get_node("Boss").visible:
			boss = true
			await frames(2)
			var dash = app.hud.dashboard
			var health = dash.get_node("Boss").get_global_rect()
			var handle = dash.get_node("Dock/Handle/Toggle").get_global_rect()
			for name in ["Threat", "Streak", "Contacts"]:
				var widget = dash.get_node(name)
				check(not health.intersects(widget.get_global_rect()), "boss bar clear of " + name)
			for name in ["Utilities/Lower", "Utilities/Orbital"]:
				check(
					not handle.intersects(dash.get_node(name).get_global_rect()),
					"dock handle clear of " + name
				)
			for badge in dash.get_node("Contacts").get_children():
				if badge.visible:
					check(
						not badge.get_global_rect().intersects(dash.get_node("Threat").get_global_rect()),
						"contact clear of wave controls"
					)
			await shot("basin-boss")
		if not hits and g.hp < D.rules.coreHP:
			hits = true
			await shot("basin-breach")
		if j == 90:
			key(KEY_C)
			app.advance_battle(0)
			await frames(2)
			await shot("basin-watch")
			key(KEY_C)
	print(
		"Elapsed: ", Time.get_ticks_msec() - t0, "ms, peak ", peak, " enemies, ", g.kills, " kills, hp ", g.hp
	)
	check(max_flashes > 1024 and max_flashes < light.allocated, "all volleys drawn")
	print("Peak light stamps ", max_flashes, "/", light.capacity)
	print("Peak layer use ", peak_layers)
	for layer in layers:
		check(peak_layers[layer.name] < layer.multimesh.instance_count, "no overflow " + layer.name)
	check(busy and boss and hits, "swarm, boss and reactor damage")
	check(g.phase == "victory" and g.kills == 2698 and g.hp == 250, "same result as web simulation")
	check(m.modal == "result", "report dialog")
	check(not g.trophy and not app.dialogs.get_node("Report/Reward").visible, "breaching boss drops no item")
	check(m.profile.slots.get("campaign") == g, "save the campaign result")
	await frames(15)
	await shot("basin-end")
	tap(app.dialogs.get_node("Report/Footer/Levels"))
	await frames(3)
	check(m.levels and m.in_menu and not m.modal, "return to levels")
