## Tutorial radio, focus mask and target edge indicator.
extends "res://ui/control_panel.gd"
var map_focus := {}
var last_text := ""
var tracked_control: Control
var last_box := Rect2()
var clock := 0.0
@onready var radio = $Radio
@onready var body = $Radio/Text
@onready var content: RichTextLabel = $Radio/Text/Content


func _ready():
	# A newly visible inspector or toolbar is sized by its containers after
	# the game tick. Keep the focus ring on its final position on that frame.
	RenderingServer.frame_pre_draw.connect(_follow_control)


func _follow_control():
	if not tracked_control or not $Focus.is_visible_in_tree():
		return
	var box := tracked_control.get_global_rect().grow(5)
	if box == last_box:
		return
	last_box = box
	$Focus.material.set_shader_parameter("center", box.get_center() / size)
	$Focus.material.set_shader_parameter("extent", box.size * 0.5 / size)
	if $Indicator.visible:
		$Indicator.position = Vector2(box.get_center().x, box.position.y - 7 + sin(clock * 4) * 3)


func arrange(screen: Vector2, _hidden: bool, dock_y: float):
	var portrait := screen.x < 795
	var short := screen.y < 784
	var tall := screen.aspect() < 0.95 or screen.x < 1162
	var width := minf(480, screen.x * 0.5 - 194)
	var inset := 157
	var height := 189 if not short else 165
	if width < 416:
		inset = 119
	if tall:
		width = minf(665, screen.x - 32)
		inset = 154 if width >= 493 else 121
		height = 181
	$Radio/Portrait.offset_right = inset - 15
	radio.size = Vector2(width, height)
	radio.position.x = (screen.x - width) * 0.5 if tall else 26
	follow_dock(screen, dock_y)
	body.offset_left = inset
	body.offset_right = -17
	$Radio/Text/Wave.visible = body.size.x > 234
	for j in 3:
		var step = body.get_node("Step" + str(j))
		step.position.x = body.size.x - 117 + j * 16
		step.visible = body.size.x > 265
	var points := 17 if body.size.x >= 286 and not short else 14
	if portrait and body.size.x > 342:
		points = 17
	content.add_theme_font_size_override("normal_font_size", points)
	content.add_theme_font_size_override("bold_font_size", points)
	content.add_theme_constant_override("line_separation", 3 if body.size.x >= 280 and not short else 1)
	content.offset_top = 52 if not short else 42
	content.offset_bottom = -37


func follow_dock(screen: Vector2, dock_y: float):
	var clearance := 96 if screen.aspect() < .95 or screen.x < 1162 else 58
	radio.position.y = maxf(136, dock_y - clearance - radio.size.y)


func _target_box(target, m, hud, w) -> Rect2:
	if target is String:
		var control = hud.target_control(target)
		if not control or not control.is_visible_in_tree():
			return Rect2()
		tracked_control = control
		return control.get_global_rect().grow(5)
	var core = target == D.HOME
	var nest = target == m.game.nests[0].i
	var pipe = m.underground
	var occupied = m.game.buildings.has(target) or m.game.terrain[target]
	var height = 2.18 if core else (0.7 if nest else (1.05 if occupied else 0.0))
	var base = -0.859 if pipe else 0.0
	var top = 0.0 if pipe else height
	var point = w.rig.project(D.pos(target, (base + top) * 0.5))
	var width = (3.0 if core else (2.35 if nest else (0.98 if pipe else 1.24))) * w.rig.pixels
	var span = (
		(3.0 if core else (2.1 if nest else (0.94 if pipe else 1.13))) * sin(w.rig.pitch)
		+ (top - base) * w.rig.up.y
	)
	var extent := Vector2(maxf(44, width + 7), maxf(40, span * w.rig.pixels + 7))
	return Rect2(point - extent * 0.5, extent)


func highlight(m, w, hud, line):
	map_focus = {}
	tracked_control = null
	$Focus.hide()
	$Target.hide()
	$Offscreen.hide()
	$Indicator.hide()
	var target = line.get("target")
	if target == null or m.modal or m.watch or m.panel:
		return
	var box := _target_box(target, m, hud, w)
	last_box = box
	if not box.has_area():
		return
	var point := box.get_center()
	var map = target is int
	if map and (hud.occluded(point) or not Rect2(Vector2.ZERO, size).has_point(point)):
		$Offscreen.show()
		$Offscreen/Arrow.rotation = (point - size * Vector2(0.5, 0.42)).angle()
		var verb = "双指拖动地图" if m.touch_input else "按住中键拖动地图"
		$Offscreen/Message.text = line.caption + "　·　" + verb
		return
	$Focus.show()
	var mat: ShaderMaterial = $Focus.material
	mat.set_shader_parameter("center", point / size)
	mat.set_shader_parameter("extent", box.size * 0.5 / size)
	mat.set_shader_parameter("map_point", map)
	mat.set_shader_parameter("mark", Color("8dfff2" if map else "ffda77"))
	mat.set_shader_parameter("pulse", 0.91 + 0.09 * sin(clock * 2.75))
	var bob := sin(clock * 4) * 3
	if map:
		map_focus = {"target": target, "box": box}
		$Target.show()
		$Target/Caption.text = line.caption
		$Target.size.x = clampf(22 + line.caption.length() * 16, 94, 380)
		var below = box.position.y < (180 if size.x < 795 else 120)
		$Target.position.x = clampf(point.x - $Target.size.x * 0.5, 8, size.x - $Target.size.x - 8)
		$Target.position.y = box.end.y + 19 + bob if below else box.position.y - 53 + bob
		$Target/Tip.position = Vector2($Target.size.x * 0.5, 0 if below else 34)
		$Target/Tip.scale.y = -1 if below else 1
	elif String(target).begins_with("card-"):
		$Indicator.show()
		$Indicator.position = Vector2(point.x, box.position.y - 7 + bob)


func refresh(m, w, hud, dt: float):
	var line = hud.cue
	visible = not line.is_empty()
	if not visible:
		map_focus = {}
		return
	if not m.prefs.reduced:
		clock += dt
	var tint := "ffad76" if line.alert else "70ebff"
	var color := Color(tint)
	$Radio/Line.color = color
	$Radio/Portrait.transmit(line.alert, clock, m.prefs.reduced)
	ink($Radio/Text/Callsign, tint)
	$Radio/Text/Wave.text = "第 %d / 3 波" % m.game.plan.wave
	for j in 3:
		body.get_node("Step" + str(j)).color = color if j < m.game.plan.wave else Color("2b4050")
	for j in 5:
		var bar = body.get_node("Sound" + str(j))
		bar.color = color
		bar.scale.y = 0.72 + 0.28 * sin(clock * 8 + j * 2.6)
	if last_text != line.text:
		last_text = line.text
		content.text = _emphasize(line.text)
		var points = content.get_theme_font_size("normal_font_size")
		while content.get_content_height() > content.size.y + 1 and points > 12:
			points -= 1
			content.add_theme_font_size_override("normal_font_size", points)
			content.add_theme_font_size_override("bold_font_size", points)
	$Radio/Text/Advance.visible = line.advance
	$Radio/Text/Order.visible = not line.advance
	$Radio/Text/Order.text = "◇ " + line.title
	ink($Radio/Text/Order, tint)
	highlight(m, w, hud, line)


func _emphasize(text: String) -> String:
	var result := ""
	var marked := false
	for c in text:
		if c == "「":
			marked = true
			result += "[color=#ffdb7d][b]"
		elif c == "」":
			marked = false
			result += "[/b][/color]"
		else:
			if marked and not result.ends_with("[b]"):
				result += "\u2060"
			result += c
	return result
