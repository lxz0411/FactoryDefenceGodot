## Boss identity, defenses and health. No game state is changed here.
extends "res://ui/control_panel.gd"

const LAG_SECONDS := 0.48
var target := 1.0
var previous := 1.0
var delay_from := 1.0
var elapsed := 0.0


func arrange(width: float, top: float, stacked: bool):
	var span := width if stacked else minf(630, width - 622)
	size = Vector2(span, 55 if stacked else 68)
	position = Vector2((width - span) * 0.5, top)
	$Body.material.set_shader_parameter("stacked", stacked)
	$Enemy.position = Vector2(10, 2) if stacked else Vector2(6, 2)
	$Enemy.size = Vector2(66, 50) if stacked else Vector2(84, 63)
	$Stats.offset_left = 86 if stacked else 96
	$Stats.offset_right = -13 if stacked else -22
	$Stats.offset_top = 9 if stacked else 13
	$Stats.offset_bottom = -10 if stacked else -14
	var tight := span < 630
	$Stats/Row.add_theme_constant_override("separation", 6 if tight else 10)
	$Stats/Row/Badge.visible = span >= 565
	$Stats/Row/Bearing.visible = span >= 520
	font_size($Stats/Row/Name, 16 if tight else 17)
	font_size($Stats/Row/Value, 14 if tight else 16)
	$Stats/Track.custom_minimum_size.y = 9 if stacked else 12
	$Stats.add_theme_constant_override("separation", 4 if stacked else 6)


func refresh(g):
	var b := Read.boss(g)
	var was_open := visible
	visible = not b.is_empty()
	if not visible:
		return
	var info = D.bugs[b.type]
	$Enemy.texture = Read.thumb(b.type)
	$Stats/Row/Name.text = info.name
	$Stats/Track/Frost.visible = b.shell > 0
	$Stats/Track/Frost.scale.x = clampf(b.shell / (b.max * D.rules.shellRatio), 0., 1.)
	var note = b.bearing
	if b.shell:
		note = "霜甲 %d" % b.shell
	elif b.ice_lock:
		note = "破甲停滞 %ds" % b.ice_lock
	$Stats/Row/Bearing.text = note
	ink($Stats/Row/Bearing, "98f5ff" if b.shell else ("e5faff" if b.ice_lock else "ffb285"))
	$Stats/Row/Value.text = "%d / %d" % [b.hp, b.max]
	$Stats/Row/Percent.text = str(ceili(100 * b.ratio)) + "%"
	for defense in ["physical", "magic"]:
		var rank = D.data.resistance.find(info[defense])
		if defense == "physical" and info.physical > 0:
			rank = ceili(rank * b.armor / float(info.physical))
		for shield in $Stats/Row/Resistance.get_node(defense.capitalize()).get_children():
			shield.visible = shield.get_index() < rank
	if not was_open or b.ratio != target:
		target = b.ratio
		previous = target if not was_open else maxf(target, previous)
		delay_from = previous
		elapsed = 0
		$Stats/Track.material.set_shader_parameter("ratio", target)
		$Stats/Track.material.set_shader_parameter("previous", previous)


func animate(dt: float, reduced: bool):
	if not visible or previous == target:
		return
	elapsed = LAG_SECONDS if reduced else minf(elapsed + dt, LAG_SECONDS)
	var t := elapsed / LAG_SECONDS
	previous = target + (delay_from - target) * pow(1.0 - t, 1.8)
	$Stats/Track.material.set_shader_parameter("previous", previous)
