## Verify the boundary against both input planes and sample the volumetric
## fog texture itself. The backdrop never becomes extra buildable terrain.
extends "res://tests/driver.gd"
const Atmosphere := preload("res://render/atmosphere.gd")
const Hull := preload("res://sim/maintenance.gd")


func coverage(mask: Image, point: Vector2) -> float:
	var middle := mask.get_size() / 2
	return mask.get_pixelv(Vector2i(point.round()) + middle).r


# Exercise the same visibility cell data on headless builds, without requiring
# a framebuffer. Test each face, each corner and a migrated tower range.
func check_footprint(stage: String):
	var g = Battle.new(724, stage)
	for direction in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		for corner in [false, true]:
			var center = (direction + (direction.orthogonal() if corner else Vector2.ZERO)) * g.radius
			var i = D.cell(center.x, center.y)
			var b = Hull.building(i, "beacon")
			g.buildings[i] = b
			var probe = center + direction * 4
			check(coverage(Atmosphere.survey_cells(g), probe) == 0, "isolated beacon blocked")
			g.seen[i] = 1
			var mask = Atmosphere.survey_cells(g)
			check(coverage(mask, probe) > .95, "live tower disk")
			check(coverage(mask, center + direction * 7) < .5, "past the reach of this tower")
			check(coverage(mask, probe + direction.orthogonal() * 6) < .5, "outside circular cap")
			check(coverage(mask, center + direction * 6) > .95, "last whole cell inside")
			b.legacyRange = 8.25
			mask = Atmosphere.survey_cells(g)
			check(coverage(mask, center + direction * 7) > .95, "migrated beacon keeps own reach")
			check(coverage(mask, center + direction * 9) < .5, "migrated tower ends at legacy reach")
			b.hp = 0
			check(coverage(Atmosphere.survey_cells(g), probe) == 0, "destroyed beacon blocked")
			g.buildings.erase(i)
			g.seen[i] = 0


func run():
	app.set_process(false)
	for stage in ["academy", "range", "campaign", "dunes"]:
		var g = Battle.new(712, stage)
		app.replace(g)
		app.hud.hide()
		var side: int = g.radius * 2 + 1
		var field := Rect2(-4.5, -14.5, 9, 17) if g.teaching else Rect2(-side * .5, -side * .5, side, side)
		var rig = w.rig
		var atlas = w.get_node("Atmosphere")
		var saved = g.save()
		for edge in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
			var center = field.get_center() + field.size * edge * .5
			var p = center + edge
			var external = Vector3(p.x, 0, p.y)
			check(rig.tile_at(rig.project(external)) == null, "outside is not a tile " + stage)
			check(
				rig.pipe_at(rig.project(external + Vector3.DOWN * .859), g) == null,
				"outside is not a pipe site"
			)
			var internal = center - edge * .5
			check(
				rig.tile_at(rig.project(Vector3(internal.x, 0, internal.y))) != null, "last cell is playable"
			)
		check(g.save() == saved, "decoration leaves game unchanged")
		if not g.teaching:
			rig.pitch = .86
			rig.zoom = .51
			rig.yaw = -.34
			rig.pan_to(Vector2(g.radius - 3.0, 4.0 - g.radius))
		app.advance_battle(0)
		await frames(5)
		await shot("edge-" + stage)
		if shots:
			await check_mist(atlas, rig, field, "hidden")
			check(coverage(atlas.cells.get_image(), field.end + Vector2(1, 1)) == 0, "no starting exterior")
		if g.teaching:
			continue
		check_footprint(stage)
		rig.pitch = PI / 2
		rig.yaw = 0
		rig.zoom = .36
		rig.pan_to(Vector2.ZERO)
		app.advance_battle(0)
		await frames(4)
		await shot("edge-" + stage + "-map")
		if shots:
			await check_mist(atlas, rig, field, "hidden")
		# A linked tower at x = 15 touches the final column of the desert,
		# but its 6.5-tile disk ends exactly at that map's outer boundary.
		for x in [5, 10, 15]:
			var i = D.cell(x, 0)
			g.terrain[i] = null
			check(g.build(i, "beacon") == "", "build linked vision tower " + str(x))
		check(g.seen[D.cell(g.radius, 0)] and not g.seen[D.cell(-g.radius, 0)], "one edge visible")
		rig.zoom = .70
		rig.pan_to(Vector2(g.radius, 0))
		await inspect_edge(atlas, rig, g, field, "reach", [Vector2(15, 0)])
		# Two intersecting disks. Their union must not reveal the gaps or
		# the rest of the strip. Dismantling one leaves the other intact.
		var sites = [Vector2(g.radius - 1, 0), Vector2(g.radius, 5)]
		for p in sites:
			var pos = D.cell(p.x, p.y)
			g.terrain[pos] = null
			check(not g.build(pos, "beacon"), "extend sight near edge")
			if p == sites[0]:
				await inspect_edge(atlas, rig, g, field, "survey", [p])
		await inspect_edge(atlas, rig, g, field, "overlap", sites)
		check(not g.sell(D.cell(sites[1].x, sites[1].y)), "remove overlapping beacon")
		await inspect_edge(atlas, rig, g, field, "remaining", [sites[0]])
		check(not g.sell(D.cell(sites[0].x, sites[0].y)), "remove outer beacon")
		check(not g.sell(D.cell(15, 0)), "remove last beacon")
		check(not g.seen[D.cell(g.radius, 0)], "edge visibility revoked")
		await inspect_edge(atlas, rig, g, field, "lost", [])
		# A distant tower touching both axes must reveal a circular cap
		# around the corner, with mist along both remaining sides.
		var corner = Vector2(g.radius, -g.radius)
		var beacon = Hull.building(D.cell(corner.x, corner.y), "beacon")
		g.buildings[beacon.i] = beacon
		beacon.legacyLink = true
		g.update_world(true)
		rig.yaw = .48
		rig.pan_to(corner)
		await inspect_edge(atlas, rig, g, field, "corner", [corner])
		if shots:
			compare_soft_edge(atlas, corner, stage)
		rig.pitch = .85
		app.advance_battle(.016)
		await frames(4)
		await shot("edge-" + stage + "-corner-angle")
		g.buildings.erase(beacon.i)
		g.update_world(true)
		# Even full visibility of the playable grid must not reveal a
		# distant corner when no tower covers its exterior.
		g.seen.fill(1)
		g.vision_revision += 1
		g.revision += 1
		rig.pitch = .87
		rig.yaw = .46
		rig.zoom = .88
		rig.pan_to(Vector2(g.radius - 2, g.radius - 3))
		app.advance_battle(0.02)
		await frames(4)
		await shot("edge-" + stage + "-clear")
		if shots:
			await check_mist(atlas, rig, field, "grid")
		app.orders.enter_deck()
		app.advance_battle(.32)
		app.advance_battle(.32)
		await frames(5)
		await shot("edge-" + stage + "-pipes")


func inspect_edge(atlas, rig, g, field, state: String, towers: Array):
	app.advance_battle(0)
	await frames(5)
	await shot("edge-" + g.mode + "-" + state)
	if shots:
		await check_mist(atlas, rig, field, state, towers)


func check_mist(atlas, rig, field: Rect2, state: String, towers := []):
	await RenderingServer.frame_post_draw
	var tex: Image = atlas.get_node("Volume").get_texture().get_image()
	print("Survey ", state, " ", towers, " field ", field)
	var covered := 0
	var clear_samples := 0
	var distant := 0
	var leaks := 0
	var outside := 0
	var haze := 0
	var interior := 0
	for y in range(1, tex.get_height(), 4):
		for x in range(1, tex.get_width(), 4):
			var p: Vector2 = rig.unproject(
				(Vector2(x, y) + Vector2(.5, .5)) * rig.screen / Vector2(tex.get_size())
			)
			var c = tex.get_pixel(x, y)
			if towers and not field.grow(.12).has_point(p):
				var distance := INF
				for t: Vector2 in towers:
					distance = minf(distance, t.distance_to(p))
				if distance < D.types.beacon.range - 1.45:
					covered += 1
					if c.g < .01 and c.a < .01:
						clear_samples += 1
				elif distance > D.types.beacon.range + 1.45:
					distant += 1
					if c.g < .004 and c.a < .004:
						leaks += 1
			if not field.grow(1.2).has_point(p):
				outside += 1
				if c.g > .003 or c.a > .003:
					haze += 1
			elif c.g > .1 or c.a > .1:
				interior += 1
	print("Edge | outside ", outside, " | fog outside ", haze, " | fog inside ", interior)
	if towers:
		print(
			"Radius | inside ",
			covered,
			" | clear ",
			clear_samples,
			" | outside ",
			distant,
			" | leaks ",
			leaks
		)
		if state == "reach" and field.end.x == 21.5:
			check(covered == 0, "tangent tower has no exterior area")
		else:
			check(covered > 15, "tower reaches the exterior")
		check(clear_samples == covered, "disk interior clear " + state)
		check(distant > 150 and leaks == 0, "fog beyond real radius " + state)
	else:
		check(outside > 100 and haze >= .98 * outside, "mist hides external scenery")
		if state != "grid":
			check(interior > 100, "unexplored interior retains fog")


## Mirror the same isolated tower across the diagonal. The two halves must
## use the same 10 texels per tile falloff even when the grid ends at a corner.
func compare_soft_edge(atlas, corner: Vector2, stage: String):
	var map: Image = atlas.get_node("Survey").get_texture().get_image()
	var center = map.get_size() / 2 + Vector2i(corner * 10.)
	var feather := 0
	var maximum := 0.
	var equal := 0
	var samples := 0
	for dz in 72:
		for dx in 72:
			var outer = map.get_pixel(center.x + dx, center.y - dz - 1).r
			var inner = map.get_pixel(center.x - dx - 1, center.y + dz).r
			maximum = maxf(maximum, absf(outer - inner))
			if outer > .05 and outer < .95:
				feather += 1
			if absf(outer - inner) < .005:
				equal += 1
			samples += 1
	print(
		"SOFT ", stage, " samples ", samples, " equal ", equal, " feather ", feather, " max delta ", maximum
	)
	check(feather > 900, "wide feather across exterior cells")
	check(maximum < .009 and equal >= .998 * samples, "identical interior and exterior transition")
