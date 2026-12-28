extends "res://ui/control_panel.gd"
signal navigate(point: Vector2)
@onready var dashboard = $Dashboard
var cue: Dictionary:
	get:
		return dashboard.cue
var map_focus: Dictionary:
	get:
		return dashboard.get_node("Guide").map_focus if dashboard.get_node("Guide").visible else {}


func _ready():
	dashboard.navigate.connect(navigate.emit)


func notify(message: String, kind := "info", duration := 2300):
	$Feedback.notify(message, kind, duration)


func notice(id: String, values := {}):
	var item = D.data.notices[id]
	notify(item.text.format(values), item.kind, item.duration)


func reset_arrival():
	dashboard.arrival.finish()
	$Feedback.modulate.a = 1.0


func refresh(m, w, dt, force := false):
	dashboard.visible = not m.watch
	var quiet: bool = m.watch and Time.get_ticks_msec() - m.last_motion > 2650
	$Watch.visible = m.watch and not quiet
	$Feedback.visible = not m.watch
	if m.watch:
		if dashboard.arrival.active:
			reset_arrival()
		$Watch/Pause/Icon.texture = Read.icon("play" if m.paused else "pause")
		$Watch/Speed.text = "%d×" % m.speed
		$Watch/Health.text = "%d / %d" % [m.game.hp, D.rules.coreHP]
		$Watch/Wave.text = Read.watch(m)
		return
	dashboard.refresh(m, w, dt, force)
	$Feedback.modulate.a = dashboard.arrival.opacity
	$Feedback.refresh(m, w, dashboard)


func frame_start(m, w):
	var rig = w.rig
	var g = m.game
	if g.teaching:
		rig.pass_view()
		return
	rig.center()
	if g.classic or g.wave or g.buildings:
		return
	var deposits := []
	for i in g.terrain.size():
		if g.seen[i] and g.terrain[i] in D.ORE:
			deposits.append(rig.project(D.pos(i)))
	var threat: Rect2 = $Dashboard/Threat.get_global_rect()
	var ceiling: float = (162 if size.x < 795 else 102) if m.prefs.labels else $Dashboard/StatusBar.size.y
	var lower := []
	for box in [$Dashboard/Dock/Tray, $Dashboard/Dock/Handle/Toggle, $Dashboard/Utilities, $Dashboard/Radar]:
		if box.visible:
			lower.append(box.get_global_rect())
	var center := size * 0.5
	for j in 21:
		var zoom := 1 - j * 0.02
		var pitch: float = rig.pixels * zoom
		var margin := 0.51 * pitch
		var low := -0.23 * center.y
		var high := 0.23 * center.y
		for p in deposits:
			var pos: Vector2 = center + (p - center) * zoom
			var top := (
				threat.end.y
				if pos.x + margin > threat.position.x and pos.x - margin < threat.end.x
				else ceiling
			)
			low = maxf(low, top + pitch * 0.91 + 13.37 - pos.y)
			for box in lower:
				if pos.x + margin > box.position.x and pos.x - margin < box.end.x:
					high = minf(high, box.position.y - margin - pos.y)
		if low <= high:
			rig.zoom = zoom
			rig.update_camera()
			rig.pan(Vector2(0, -clampf(0, low, high)))
			break
