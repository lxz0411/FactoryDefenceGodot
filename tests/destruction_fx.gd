## Exercise real impact events before the surface refresh. The second pool
## must never affect picking, pathfinding, construction or the next mission.
extends "res://tests/driver.gd"

const Hull := preload("res://sim/maintenance.gd")
const Breakup := preload("res://render/breakup.gd")
var pieces
var g
var ui := {"grid": true, "paths": false, "underground": false, "ui_delta": 1. / 60.}


func place(kind: String, x: int, z: int):
	var i := D.cell(x, z)
	g.terrain[i] = "iron" if kind == "mine" else null
	var b = Hull.building(i, kind)
	g.buildings[i] = b
	return b


func draw(dt: float):
	w.render(g, dt, ui)


func stage():
	g.update_world(true)
	g.drain()
	app.replace(g)
	app.hud.hide()
	w.rig.pitch = .84
	w.rig.yaw = -.48
	w.rig.zoom = 3.12
	w.rig.pan_to(Vector2(-4., -.21))
	draw(0.)


func hit(x, z, damage, radius := .1):
	Hull.shock(g, x, z, radius, damage)
	w.add_effects(g.drain())
	draw(0.)


func model_data():
	var tex = Breakup.PIVOTS
	var offsets: Dictionary = tex.get_meta("offsets")
	var info: Image = tex.get_image()
	check(info != null and info.get_format() == Image.FORMAT_RGBAH, "rigid part atlas")
	var keys := offsets.keys()
	keys.sort()
	var cursor := 0
	for key in keys:
		var pool: MultiMesh = pieces.pools[key]
		var mesh: ArrayMesh = pool.mesh
		check(cursor == offsets[key] and pool.use_custom_data, "atlas offset " + key)
		check(mesh.resource_name == key, "original mesh " + key)
		var data_set := mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = data_set[Mesh.ARRAY_VERTEX]
		var triangles: PackedInt32Array = data_set[Mesh.ARRAY_INDEX]
		# The shader budgets half the box diagonal around each pivot to
		# contain even a rotated barrel. Allow for RGBAH quantisation.
		var margin := 0.
		for j in vertices.size():
			var id := cursor + j
			var hub := info.get_pixel(id % info.get_width(), floori(float(id) / info.get_width()))
			var extent := vertices[j].distance_to(Vector3(hub.r, hub.g, hub.b))
			margin = maxf(margin, extent - .5 * hub.a)
		check(margin < .002, "all rotating vertices fit the cell budget " + key)
		var first := Color()
		for j in triangles.size():
			var id: int = cursor + triangles[j]
			var data = info.get_pixel(id % info.get_width(), floori(float(id) / info.get_width()))
			if j % 3 == 0:
				first = data
			elif data != first:
				check(false, "triangle torn across hinges " + key)
				break
		cursor += mesh.surface_get_array_len(0)
	check(cursor <= info.get_width() * info.get_height(), "all hinges in bounds")


func sequence():
	g = Battle.new(712, "dunes")
	var b = place("rail", -4, 0)
	b.level = 10
	b.skills = ["wide", "hunter", "fork"]
	b.yaw = -.82
	Hull.sync(b, 1)
	place("wall", -6, -1)
	place("wall", -6, 0)
	place("wall", -6, 1)
	place("arc", -3, -2)
	place("gun", -3, 2)
	stage()
	await frames(4)
	await shot("break-before")
	var count := get_node_count()
	var old: Transform3D = w.machinery.buffers["rail-top"].transforms[0]
	hit(-4, 0, b.maxHp)
	check(not g.buildings.has(b.i) and g.field[b.i] > 0, "immediate removal")
	check(not w.yaws.has(b.i) and w.machinery.buffers["rail-top"].n == 0, "original detached")
	check(not w.surface.facilities.hits.any(func(r): return r[0] == b.i), "no pickable debris")
	for key in ["rail", "rail-top", "mod-fork", "mod-hunter", "mod-wide", "grade10"]:
		check(pieces.active.has(key) and pieces.pools[key].visible_instance_count == 1, "copied " + key)
	if not pieces.active.has("rail-top"):
		return
	check(pieces.active["rail-top"][0].pose == old, "precise last turret pose")
	var elapsed := 0.
	for frame in [[.11, "launch"], [.28, "burst"], [.58, "land"], [.93, "fade"], [1.33, "gone"]]:
		draw(frame[0] - elapsed)
		elapsed = frame[0]
		draw(0.)
		if pieces.active.has("rail-top"):
			check(is_equal_approx(pieces.active["rail-top"][0].age, elapsed), "pause freezes debris")
		await frames(2)
		await shot("break-" + frame[1])
	check(not pieces.active and pieces.pools.rail.visible_instance_count == 0, "faded and recycled")
	check(get_node_count() == count, "no spawned scene nodes")


func layers():
	for pair in [[10, 80], [80, 10], [10, 10]]:
		g = Battle.new(712, "dunes")
		var b = place("repair", -4, 0)
		b.wall = Hull.building(b.i, "wall")
		b.wall.hp = pair[0]
		b.hp = pair[1]
		stage()
		hit(-4, 0, 10)
		check(pieces.active.has("wall") == (pair[0] == 10), "only lost support flies")
		check(pieces.active.has("repair") == (pair[1] == 10), "only lost station flies")
		if pair[1] == 10:
			check(pieces.active.repair[0].pose.origin.y > .4, "use mounted launch height")
		check(g.buildings.has(b.i) == (pair[0] + pair[1] > 20), "surviving layer")


func reuse():
	g = Battle.new(712)
	place("gun", -4, 0)
	place("gun", -5, 0)
	place("mine", -4, 1)
	stage()
	w.reduced = true
	hit(-4, 0, 100, 1.1)
	check(pieces.active.gun.size() == 2 and pieces.active.gun[0].motion < 1., "multiple and reduced")
	check(pieces.active.has("mine-iron-top") and g.field[D.cell(-4, 1)] < 0, "ore-specific rotor")
	draw(.27)
	place("gun", -4, 0)
	g.update_world()
	draw(0.)
	check(w.surface.facilities.buffers.gun.n == 1, "can build during collapse")
	hit(-4, 0, 100)
	check(pieces.active.gun.size() == 3, "overlapping lifetimes")
	draw(1.05)
	check(pieces.active.gun.size() == 1, "independent expiry")
	w.reset(g)
	check(not pieces.active and pieces.pools.gun.visible_instance_count == 0, "reset clears remnants")
	place("gun", -4, 0)
	g.update_world()
	draw(0.)
	check(not g.sell(D.cell(-4, 0)), "manual sale")
	w.add_effects(g.drain())
	draw(.1)
	check(not pieces.active, "sale keeps distinct effect")


func report():
	g = Battle.new(712, "dunes")
	var b = place("quake", -4, 0)
	b.level = 10
	b.skills = ["resonance", "magma", "tunnel"]
	Hull.sync(b, 1)
	place("wall", -4, 1)
	place("wall", -5, 1)
	place("gun", -3, 0)
	place("mortar", -3, 1)
	place("power", -5, 0)
	stage()
	app.hud.show()
	app.refresh()
	await frames(4)
	var feedback = app.hud.get_node("Feedback")
	var card = feedback.get_node("Notices/Toast0")
	var icon = card.get_node("Warning")
	Hull.shock(g, -4, 0, .1, 80)
	app.consume()
	check(not feedback.queue, "ordinary damage is quiet")
	Hull.shock(g, -4, 0, .1, b.hp)
	app.consume()
	draw(.24)
	app.refresh()
	await frames(3)
	check(feedback.queue.size() == 1 and feedback.queue[0].kind == "loss", "one red alert")
	check(card.visible and card.get_node("Text").text == "地震仪已被摧毁", "destroyed unit identified")
	check(card.get_node("Loss").visible and not card.get_node("Base").visible, "red frame")
	check(icon.visible and icon.modulate.r > icon.modulate.g * 2 and icon.texture != null, "red warning")
	check(card.mouse_filter == Control.MOUSE_FILTER_IGNORE and icon.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"loss report is click-through")
	await shot("loss-single")
	app.hud.notify("测试", "success", 1200)
	check(not icon.visible and not card.get_node("Loss").visible, "pooled card reset")
	check(feedback.get_node("Notices/Toast1/Warning").visible, "icon follows the loss report")
	feedback._notices(Time.get_ticks_msec() + 4000)
	check(not card.visible and not feedback.queue, "loss report expires")
	draw(1.3)
	Hull.shock(g, -4.5, 1, .6, 100)
	app.consume()
	draw(.26)
	app.refresh()
	await frames(2)
	check(feedback.queue.size() == 1 and card.get_node("Text").text.contains("2 段防护墙"), "grouped row")
	Hull.shock(g, -4, 0, 1.5, 100)
	app.consume()
	draw(.21)
	app.refresh()
	await frames(2)
	check(feedback.queue.size() == 2 and card.get_node("Text").text.contains("机枪塔"), "one per batch")
	check(card.get_node("Text").text.contains("榴弹炮"), "different units included")
	check(card.get_global_rect().size.x <= feedback.size.x, "fits viewport")
	await shot("loss-row")
	var summary = app.events.loss_summary({"gun": 2, "rail": 1, "mine": 1, "wall": 3})
	check(summary.contains("7 处设施") and summary.length() < 24, "summarize a large breach")
	app.replace(Battle.new(712))
	check(not feedback.queue and not card.visible, "new mission clears alert")


func run():
	app.set_process(false)
	seed(1347)
	pieces = w.get_node("Effects/Breakup")
	model_data()
	await sequence()
	layers()
	reuse()
	await report()
