## Moving contacts and plate data only. The bezel, sweep and controls
## are already present in radar.tscn.
extends Control
const D := preload("res://sim/catalog.gd")
const STEP := 3.54
const SIZE := 110.0
const FONT := preload("res://ui/theme/digits.tres")
var g
var rig
var paths := []
var previous_revision := -1
var previous_camera := -1
var previous_wave := -1
var previous_time := -1.0
var show_paths := false
var plate: ImageTexture
var circle := PackedVector2Array()


func _ready():
	for k in 96:
		circle.append(Vector2.RIGHT.rotated(TAU * k / 96) * 89)


func update_scope(m, w):
	rig = w.rig
	var dirty = (
		g != m.game
		or previous_revision != m.game.revision
		or previous_wave != m.game.plan.wave
		or show_paths != m.prefs.paths
	)
	g = m.game
	show_paths = m.prefs.paths
	paths = w.routes if show_paths else []
	if dirty:
		previous_revision = g.revision
		previous_wave = g.plan.wave
		var surface := Image.create(43, 43, false, Image.FORMAT_RGBA8)
		surface.fill(Color.TRANSPARENT)
		for i in g.seen.size():
			if g.seen[i]:
				var color := "98704d" if g.desert else "3e6676"
				if g.terrain[i] == "pool":
					color = "237c7f"
				elif g.terrain[i] in ["ridge", "ruins"]:
					color = "674737" if g.desert else "25404f"
				if g.polar:
					color = "92b4c8"
					if g.terrain[i] in ["water", "whirlpool"]:
						color = "75e3ec" if g.ice.has(i) else "123b62"
					elif g.terrain[i] in ["ridge", "ruins"]:
						color = "415e77"
				surface.set_pixel(D.xs[i] + 21, D.zs[i] + 21, Color(color))
		if not plate:
			plate = ImageTexture.create_from_image(surface)
		else:
			plate.update(surface)
	if dirty or previous_camera != rig.revision or (g.phase == "combat" and previous_time != g.time):
		previous_time = g.time
		previous_camera = rig.revision
		queue_redraw()


func where(i):
	return Vector2(D.xs[i], D.zs[i]) * STEP


func _draw():
	if not rig:
		return
	var center := size * 0.5
	var factor := size / (SIZE * 2)
	draw_set_transform(center, rig.yaw, factor)
	var side := 43 * STEP * Vector2.ONE
	draw_texture_rect(plate, Rect2(-side * 0.5, side), false)
	for path in paths:
		for k in range(1, path.size()):
			if g.seen[path[k - 1]] and g.seen[path[k]]:
				draw_line(where(path[k - 1]), where(path[k]), Color("ff8666"), 1.3, true)
	for i in g.seen.size():
		if not g.seen[i]:
			continue
		var type = g.terrain[i]
		if type in D.ORE or type == "cache":
			var p = where(i)
			if g.rich.has(i):
				draw_circle(p, 3.45, Color(D.data.ores[type].color), false, 0.95, true)
			draw_circle(p, 2.3, Color("0e2632"))
			draw_circle(
				p, 1.78, Color("85ffc1" if type == "cache" else D.data.ores[type].color), true, -1, true
			)
	for b in g.buildings.values():
		var c := Color("adb9c1" if b.type == "wall" else ("4effc5" if b.type == "beacon" else "e6f9ff"))
		draw_rect(Rect2(where(b.i) - Vector2(1.4, 1.4), Vector2(2.86, 2.86)), c)
	for n in g.nests:
		if g.seen[n.i]:
			draw_circle(where(n.i), 4, Color("351622"))
			draw_circle(where(n.i), 2.8, Color("ff4758"), true, -1, true)
	for e in g.enemies:
		if not g.visible(e):
			continue
		var p := Vector2(e.x, e.z) * STEP
		if D.boss(e.type):
			draw_circle(p, 6, Color("351218"))
			draw_circle(p, 5, Color("ffb639"))
			draw_circle(p, 3, Color("ee2f27"))
		elif g.submerged(e):
			draw_circle(p, 2.14, Color("65e5fa"), false, 1.03, true)
		elif D.elite(e.type):
			draw_circle(p, 3, Color("ff44ce"))
		else:
			draw_circle(p, 2, Color("ff5347"))
	draw_set_transform(center, 0, factor)
	var focus: Vector2 = rig.focus.rotated(rig.yaw) * STEP
	var area: Vector2 = rig.screen / rig.pixels * STEP
	area.y /= sin(rig.pitch)
	var rect := Rect2(focus - area * 0.5, area)
	var edges := PackedVector2Array(
		[
			rect.position,
			Vector2(rect.end.x, rect.position.y),
			rect.end,
			Vector2(rect.position.x, rect.end.y),
			rect.position
		]
	)
	for polygon in Geometry2D.intersect_polygons(edges, circle):
		if polygon.size() >= 3:
			draw_colored_polygon(polygon, Color("8ddfff17"))
	for line in Geometry2D.intersect_polyline_with_polygon(edges, circle):
		draw_polyline(line, Color("9eeeffbd"), 1.21, true)
	draw_circle(Vector2.ZERO, 6.5, Color("0c3246"))
	draw_circle(Vector2.ZERO, 5, Color("b5f7ff"), false, 1.3, true)
	draw_circle(Vector2.ZERO, 2.5, Color("65eaff"))
	var north := Vector2.UP.rotated(rig.yaw)
	draw_circle(north * 99, 8, Color("0d2231"))
	draw_string(FONT, north * 99 + Vector2(-4, 4), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("d5f7ff"))
	draw_set_transform(center + north * 86 * factor, rig.yaw, factor)
	draw_colored_polygon(
		PackedVector2Array([Vector2(0, -4.6), Vector2(-3.6, 3.5), Vector2(3.6, 3.5)]), Color("ff9858")
	)
