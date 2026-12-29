## Orthographic survey camera. Screen coordinates are logical canvas pixels,
## including when Godot stretches a smaller window or runs at high DPI.
extends Camera3D

const D := preload("res://sim/catalog.gd")
const PIPE_PLANE := -0.859
var focus := Vector2.ZERO
var yaw := 0.54
var pitch := 0.936
var zoom := 1.0
var last_tilt := 0.936
var radius := 18
var field_bounds := Rect2(-18.5, -18.5, 37.0, 37.0)
var screen := Vector2(1440, 900)
var pixels := 70.0
var right := Vector3.RIGHT
var up := Vector3.UP
var eye := Vector3.BACK
var revision := 0
var before := {}
var transition := {}
var top_view: bool:
	get:
		return pitch == PI / 2
## The button and a second press follow the destination, even mid-flight.
var aiming_top: bool:
	get:
		return transition.to.pitch == PI / 2 if transition else top_view


func _ready():
	get_viewport().size_changed.connect(update_camera)
	update_camera()


func update_camera():
	screen = get_viewport().get_visible_rect().size.max(Vector2.ONE)
	pixels = minf(screen.x / (13.25 if screen.aspect() < 0.89 else 18.6), screen.y / 12.72) * zoom
	size = screen.y / pixels
	var ca := cos(yaw)
	var sa := sin(yaw)
	var cp := cos(pitch)
	var sp := sin(pitch)
	right = Vector3(ca, 0, -sa)
	up = Vector3(-sa * sp, cp, -ca * sp)
	eye = Vector3(sa * cp, sp, ca * cp)
	# A fixed world-up vector would lose the heading at the pole.
	transform = Transform3D(Basis(right, up, eye), eye * 60 + Vector3(focus.x, 0, focus.y))
	revision += 1


func project(p: Vector3) -> Vector2:
	var q := p - Vector3(focus.x, 0, focus.y)
	return screen * 0.5 + Vector2(q.dot(right), -q.dot(up)) * pixels


func displacement(offset: Vector2) -> Vector2:
	var v := offset.y / eye.y
	return Vector2(right.x * offset.x - right.z * v, right.z * offset.x + right.x * v) / pixels


func unproject(pos: Vector2) -> Vector2:
	return focus + displacement(pos - screen * 0.5)


func on_screen(x: float, z: float, margin := 0.0) -> bool:
	var dx := x - focus.x
	var dz := z - focus.y
	return (
		absf(dx * right.x + dz * right.z) <= screen.x / (2 * pixels) + margin
		and absf(dx * up.x + dz * up.z) <= screen.y / (2 * pixels) + margin
	)


func tile_at(pos: Vector2, height := 0.0):
	var point := unproject(pos + Vector2(0, height * up.y * pixels))
	var x := D.js_round(point.x)
	var z := D.js_round(point.y)
	return D.cell(x, z) if field_bounds.has_point(point) and D.inside(x, z, radius) else null


func pipe_at(point: Vector2, g):
	var lower = tile_at(point, PIPE_PLANE)
	var best := 0.405 ** 2
	var hit = lower
	for i in [lower, tile_at(point), tile_at(point, PIPE_PLANE * 0.5)]:
		if i == null:
			continue
		var plant = g.buildings.has(i) and D.types[g.buildings[i].type].group == 0
		if i != D.HOME and not plant and not (i in D.CORE and g.junctions.has(i)):
			continue
		var q := (point - project(D.pos(i))) / pixels
		var h := -PIPE_PLANE * up.y
		var score := q.x * q.x + minf(q.y * q.y, (q.y - h) ** 2)
		if absf(q.x) < 0.185 and q.y > 0 and q.y < h:
			score = minf(score, q.x * q.x + 0.026)
		if score < best:
			best = score
			hit = i
	return hit


func pan_to(at: Vector2):
	focus = at.clampf(-radius, radius)
	update_camera()


func pan(delta: Vector2):
	pan_to(focus + displacement(delta))


func orbit(horizontal: float, vertical: float):
	yaw = fmod(yaw + horizontal, TAU)
	pitch = clampf(pitch + vertical, 0.485, PI / 2)
	update_camera()


func toggle_top(reduced := false):
	var target := last_tilt if aiming_top else PI / 2
	if not transition and not top_view:
		last_tilt = pitch
	_tilt_to(target)
	if reduced:
		advance(1.0)


## Only interpolate pitch. Panning and zooming stay interactive in both directions.
func _tilt_to(target: float):
	transition = (
		{} if pitch == target else {"from": pose(), "to": {"pitch": target}, "returning": false, "time": 0.0}
	)


func zoom_by(factor: float, point := screen * 0.5):
	var anchor := unproject(point)
	zoom = clampf(zoom * factor, 0.355, 3.69)
	update_camera()
	pan_to(focus + anchor - unproject(point))


func center():
	zoom = 1
	yaw = 0.54
	pitch = 0.936
	pan_to(Vector2.ZERO)


func pass_view(unit := 1440.0 / 1400):
	var w := screen.x / unit
	var h := screen.y / unit
	var portrait := w < 770
	var narrow := screen.aspect() < 0.95 or screen.x < 1162
	var nav := 133 if portrait else 76
	var dock := (390 if h < 1120 else 500) if portrait else (430 if narrow else (162 if h < 762 else 236))
	var available := maxf(270, h - nav - dock)
	var spacing := minf(available / 13.85, (w - 24 if narrow else maxf(315, w - 848)) / 9.8)
	yaw = 0
	pitch = 0.875
	zoom = 1
	update_camera()
	zoom = clampf(spacing * unit / pixels, 0.355, 2.4)
	update_camera()
	var middle := (nav + available * 0.5) * unit
	pan_to(Vector2(0, -6 + (screen.y * 0.5 - middle) / (pixels * sin(pitch))))


func overview(unit := 1440.0 / 1400):
	var portrait := screen.aspect() < 0.96
	yaw = 0.25 if portrait else 0.46
	pitch = 1.14 if portrait else 0.634
	var space := screen.y - unit * (403 if portrait else 265)
	var spacing := minf(screen.x / (32.8 if portrait else 38.0), space / (29.0 if portrait else 16.72))
	zoom = 1
	update_camera()
	zoom = clampf(spacing / pixels, 0.355, 1)
	var offset := (36 if portrait else 55) * unit / (pixels * zoom * sin(pitch))
	pan_to(Vector2(sin(yaw), cos(yaw)) * offset)


func pose() -> Dictionary:
	return {"focus": focus, "yaw": yaw, "pitch": pitch, "zoom": zoom}


func restore(view: Dictionary):
	for key in view:
		set(key, view[key])
	update_camera()


func reset_motion():
	before = {}
	transition = {}


func layer_change(below: bool, reduced: bool):
	if below:
		if before:
			return
		before = transition.to if transition.get("returning") else pose()
		if transition:
			before.pitch = transition.to.pitch
		if before.pitch != PI / 2:
			last_tilt = before.pitch
		_tilt_to(PI / 2)
	elif before:
		transition = (
			{} if before == pose() else {"from": pose(), "to": before, "returning": true, "time": 0.0}
		)
		before = {}
	if reduced:
		advance(1)


func interact(tilting := true):
	if tilting or transition.get("returning"):
		transition = {}


func advance(dt: float):
	if not transition:
		return
	var m := transition
	m.time += dt
	var t := minf(1, m.time / (0.48 if m.returning else 0.42))
	if t >= 1:
		restore(m.to)
		transition = {}
		return
	var f := t * t * (3 - 2 * t)
	pitch = lerpf(m.from.pitch, m.to.pitch, f)
	if m.returning:
		yaw = lerp_angle(m.from.yaw, m.to.yaw, f)
		zoom = lerpf(m.from.zoom, m.to.zoom, f)
		focus = m.from.focus.lerp(m.to.focus, f)
	update_camera()
