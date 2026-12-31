## Simulate ordinary/folded and interrupted toolbar motion at render cadence.
extends "res://tests/driver.gd"
const Hull := preload("res://sim/maintenance.gd")
const Read := preload("res://ui/readout.gd")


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
	var names := ["choice", "idle", "power", "full", "treasure"]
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
	supply_markers(labels, markers)
	packed_row(labels, markers)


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


# One pooled marker must follow the current tower and the cost of its next shot.
func supply_markers(labels, markers):
	var g = m.game
	var cell_id := D.cell(0, 1)
	for type in ["gun", "arc", "mortar", "rail", "quake", "cryo"]:
		var tower = Hull.building(cell_id, type)
		var key := "ammo" if type in ["gun", "mortar", "quake"] else "power"
		g.stock[key] = D.shot_cost(tower) - .01
		labels.signal_count = 0
		labels._signal(tower, m)
		var badge = markers.get_child(0)
		check(labels.signal_count == 1 and badge.get_meta("symbol") == key, type + " resource marker")
		check(not badge.get_node("Select").visible, "shortage does not intercept clicks")
		var stock = badge.get_node_or_null("Stock")
		if not stock:
			check(false, "missing resource behind prohibition mark")
			continue
		check(stock.visible and stock.texture == Read.stock(key), "correct HUD asset " + type)
		check(badge.get_node("Icon").texture.resource_path.ends_with("/shortage.svg"), "no exclamation")
		check(stock.mouse_filter == Control.MOUSE_FILTER_IGNORE, "click through resource")
		var ban = badge.get_node("Icon")
		check(stock.get_index() < ban.get_index(), "stock behind red circle")
		check(stock.get_rect().get_center().is_equal_approx(ban.get_rect().get_center()), "concentric")
		check(is_equal_approx(badge.size.x, badge.size.y), "single square footprint")
		check(stock.get_instance_shader_parameter("amplitude") == 5.0, "resource floats with ban")
		g.stock[key] = D.shot_cost(tower)
		labels.signal_count = 0
		labels._signal(tower, m)
		check(labels.signal_count == 0, "one shot in stock clears " + type)
	var image: Image = markers.get_child(0).get_node("Icon").texture.get_image()
	check(image != null and not image.is_empty(), "imported prohibition texture")
	if image and not image.is_empty():
		var center := image.get_size() / 2
		check(image.get_pixel(0, 0).a == 0.0, "transparent corners")
		check(image.get_pixel(center.x, roundi(center.y * .6)).a == 0.0, "clear behind the slash")
		var stroke := image.get_pixelv(center)
		check(stroke.a > .95 and stroke.r > stroke.g * 2, "red slash on top")
	var arc = Hull.building(cell_id, "arc")
	arc.level = 3
	g.stock.power = D.types.arc.consume
	m.prefs.reduced = true
	labels.signal_count = 0
	labels._signal(arc, m)
	var arrow = markers.get_child(0)
	var warning = markers.get_child(1)
	check(labels.signal_count == 2 and arrow.get_meta("symbol") == "choice", "keep upgrade choice")
	check(arrow.get_node("Select").visible and warning.get_meta("symbol") == "power", "tier cost")
	if warning.has_node("Stock"):
		check(not arrow.get_node("Stock").visible, "no stale resource on arrow")
		check(not arrow.get_global_rect().intersects(warning.get_global_rect()), "separate hit area")
		for icon in ["Icon", "Stock"]:
			check(warning.get_node(icon).get_instance_shader_parameter("amplitude") == 0.0, "reduced " + icon)
	m.prefs.reduced = false
	arc.off = true
	check(Read.signals_for(g, arc) == ["choice", "idle"], "manual shutdown takes priority")
	arc.off = false
	Hull.begin_refit(arc, 1)
	check(Read.signals_for(g, arc) == ["choice"], "suppress cost during refit")
	var factory = Hull.building(cell_id, "ammo")
	factory.route = []
	check(Read.signals_for(g, factory) == ["fault"], "unlinked factory still needs attention")


# At the minimum portrait zoom only sixteen logical pixels separate neighbours.
func packed_row(labels, markers):
	var rig = labels.rig
	var yaw: float = rig.yaw
	var zoom: float = rig.zoom
	rig.zoom = .355
	rig.yaw = 0
	rig.update_camera()
	rig.pixels = 16.08
	m.game.stock.power = 0
	m.game.stock.ammo = 0
	labels.signal_count = 0
	labels.occupied.clear()
	var rects: Array[Rect2] = []
	for type in ["gun", "arc", "mortar", "rail", "quake", "cryo"]:
		var i := D.cell(rects.size() - 3, 2)
		labels._signal(Hull.building(i, type), m)
		var badge = markers.get_child(rects.size())
		var body: Rect2 = badge.get_global_rect().grow_individual(0, -2, 0, -2)
		for other in rects:
			check(not body.intersects(other), "neighbouring resource clear " + type)
		rects.append(body)
	rig.yaw = yaw
	rig.zoom = zoom
	rig.update_camera()
