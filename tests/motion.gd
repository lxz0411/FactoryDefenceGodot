## Simulate ordinary/folded and interrupted toolbar motion at render cadence.
extends "res://tests/driver.gd"
const Hull := preload("res://sim/maintenance.gd")


func run():
	app.set_process(false)
	m.prefs.reduced = false
	m.prefs.dockHidden = false
	app.replace(Battle.new(712, "academy"))
	await frames(4)
	var dash = app.hud.dashboard
	var guide = dash.get_node("Guide")
	var radio = guide.get_node("Radio")
	var display = radio.get_node("Portrait")
	var face = display.get_node("Officer")
	var eyes = face.get_node("Eyes")
	check(
		display.visible and radio.get_global_rect().encloses(display.get_global_rect()),
		"radio contains display"
	)
	check(
		display.get_global_rect().grow(0.2).encloses(face.get_global_rect()), "shoulders stay inside display"
	)
	check(absf(face.size.aspect() - 170.0 / 188) < 0.001, "portrait keeps source aspect ratio")
	check(face.texture == display.ALERT and eyes.scale.y == 1, "alert face, eyes open")
	await shot("radio-alert")
	guide.clock = 6.5 * 0.434
	app.refresh()
	check(is_equal_approx(eyes.scale.y, 0.09), "blink at web timing")
	check(face.get_node("Lids").visible and eyes.self_modulate.a < 0.02, "closed eyelids")
	await shot("radio-blink")
	guide.clock += 0.15
	app.refresh()
	check(eyes.scale.y == 1 and not face.get_node("Lids").visible, "blink completes")
	display.transmit(false, guide.clock, false)
	check(face.texture == display.CALM, "smile after alert")
	await shot("radio-calm")
	app.replace(Battle.new(712))
	var dock = dash.get_node("Dock")
	var tray = dock.get_node("Tray")
	var toggle = dock.get_node("Handle/Toggle")
	check(
		not dock.has_node("Keys") and is_equal_approx(tray.get_global_rect().end.y, dash.size.y),
		"flush to screen edge"
	)
	var start: float = dock.position.y
	tap(toggle)
	check(m.prefs.dockHidden and tray.visible and dock.position.y == start, "no snap on collapse")
	var last_y := start
	for j in 7:
		app.advance_battle(1.0 / 60)
		check(dock.position.y > last_y and dock.position.y < dash.size.y, "smooth collapse")
		last_y = dock.position.y
	await shot("dock-half")
	tap(toggle)
	check(not m.prefs.dockHidden and is_equal_approx(dock.position.y, last_y), "reverse without jumping")
	app.advance_battle(0.05)
	check(dock.position.y < last_y and dock.position.y > start, "reversed")
	app.advance_battle(0.28)
	check(is_equal_approx(dock.position.y, start), "reopened after interruption")
	tap(toggle)
	app.advance_battle(0.28)
	check(
		not tray.visible and toggle.get_global_rect().end.y <= dash.size.y + 1, "handle reachable when hidden"
	)
	await shot("dock-fold")
	tap(toggle)
	app.advance_battle(0.11)
	check(tray.visible and dock.position.y > start and dock.position.y < dash.size.y, "smooth expansion")
	app.advance_battle(0.2)
	check(tray.visible and dock.position.y == start, "restored")
	m.prefs.reduced = true
	tap(toggle)
	check(not tray.visible, "reduced motion")
	tap(toggle)
	m.prefs.reduced = false
	await markers(dash)


func markers(dash):
	var g = m.game
	var labels = dash.get_node("Labels")
	g.seen.fill(1)
	g.stock.ammo = g.cap.ammo
	labels.signal_count = 0
	var samples = [
		Hull.building(D.cell(-4, 1), "gun"),
		Hull.building(D.cell(-2, 1), "gun"),
		Hull.building(D.cell(0, 1), "arc"),
		Hull.building(D.cell(2, 1), "ammo"),
		{"i": D.cell(4, 1), "type": "cache"}
	]
	samples[0].level = 3
	samples[1].off = true
	samples[3].merge({"route": [D.HOME], "output": "ammo", "amount": 2})
	var markers = labels.get_node("Indicators")
	var names := ["choice", "idle", "fault", "full", "treasure"]
	for j in samples.size():
		labels._signal(samples[j], m)
		if markers.get_child_count() <= j:
			check(false, "indicator projected " + names[j])
			return
		var item = markers.get_child(j)
		check(item.get_meta("symbol") == names[j], "signal " + names[j])
		check(item.get_meta("floating") == (names[j] != "full"), "motion " + names[j])
		check(item.get_node("Select").visible == (j in [0, 4]), "stationary hitbox " + names[j])
	labels._retire(markers, samples.size())
	await frames(2)
	await shot("signals-start")
	await frames(21)
	await shot("signals-end")
	if shots and suffix.is_empty():
		await verify_cadence(markers)


# Sample the colors of the five icons at render time. Neither simulation ticks
# nor label-pool refreshes run during this sequence.
func verify_cadence(markers: Node):
	var bounds := []
	var series := []
	for i in 5:
		var icon = markers.get_child(i).get_node("Icon")
		bounds.append(Rect2i(icon.get_global_rect().grow_individual(0, 6, 0, 6)))
		series.append([])
	for frame in 100:
		await RenderingServer.frame_post_draw
		var pixels = root.get_texture().get_image()
		for i in 5:
			var b: Rect2i = bounds[i]
			var weight = 0.0
			var total = 0.0
			for y in range(b.position.y, b.end.y):
				for x in range(b.position.x, b.end.x):
					var tint = pixels.get_pixel(x, y)
					var k: float
					match i:
						0:
							k = maxf(0., tint.g - maxf(tint.r, tint.b) - .18)
						1:
							k = maxf(0., minf(tint.r, tint.g) - tint.b - .37)
						2:
							k = maxf(0., tint.r - maxf(tint.g, tint.b) - .41)
						_:
							k = (
								maxf(0., minf(tint.r, tint.g * 1.45) - tint.b - .55)
								if y < b.get_center().y + 16
								else 0.
							)
					weight += k
					total += k * y
			series[i].append(total / maxf(weight, 0.001))
	for i in 5:
		var values = series[i]
		var span = values.max() - values.min()
		var moved = 0
		var step = 0.0
		for j in range(1, values.size()):
			var diff = absf(values[j] - values[j - 1])
			if diff > 0.001:
				moved += 1
			step = maxf(step, diff)
		print("ICON ", i, " span ", span, " max step ", step, " moving ", moved, "/99")
		if i == 3:
			check(span < 0.1, "yellow exclamation is fixed")
		else:
			check(span > 6.5 and moved > 72, "continuous floating " + str(i))
