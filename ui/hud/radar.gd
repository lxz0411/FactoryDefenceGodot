extends "res://ui/control_panel.gd"
signal navigate(point: Vector2)
var dragging := false
var yaw := 0.0
var phase := 0.0


func refresh(m, w, dt):
	yaw = w.rig.yaw
	if not m.prefs.reduced:
		phase = fmod(phase + dt * 1.45, TAU)
	$Bezel.material.set_shader_parameter("phase", phase)
	$Bezel.material.set_shader_parameter("yaw", yaw)
	$Bezel.material.set_shader_parameter("reduced", m.prefs.reduced)
	$Map.update_scope(m, w)
	var i = m.hover
	var pos = Vector2(D.xs[i], D.zs[i]) if i != null else w.rig.focus
	$Coordinates.text = "X  %d　Z  %d" % [D.js_round(pos.x), D.js_round(pos.y)]


func _map_input(event):
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
	elif event is InputEventScreenTouch:
		dragging = event.pressed
	elif not (event is InputEventMouseMotion or event is InputEventScreenDrag):
		return
	if dragging:
		var relative = (event.position / $Map.size - Vector2.ONE * 0.5) * 220.0 / 3.54
		navigate.emit(relative.rotated(-yaw))
		$Map.accept_event()
