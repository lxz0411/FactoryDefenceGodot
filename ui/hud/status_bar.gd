extends "res://ui/control_panel.gd"
const GAIN_DURATION := 1.12
@onready var items := $Inventory.get_children()
var gains := []
var gain_time := 0.0
var gain_game := 0


func _ready():
	resized.connect(_layout)
	_layout()
	for chip in items:
		if chip.has_node("Meter/Fill"):
			chip.set_meta("resource_color", chip.get_node("Meter/Fill").color)


func _clear_gains():
	for label in gains:
		label.hide()
	gains.clear()


func show_gains(m, amounts: Dictionary):
	_clear_gains()
	if amounts.is_empty():
		return
	# The counter and its delta reflect the same simulation tick. Animation
	# then runs on the dashboard clock, independently of the economy refresh.
	refresh(m)
	gain_time = 0.
	gain_game = m.game.get_instance_id()
	for chip in items:
		var item = chip.get_meta("item")
		if not amounts.has(item):
			continue
		var label: Label = chip.get_node("Gain")
		label.text = "+%d" % amounts[item]
		_position_gain(chip, label)
		label.show()
		gains.append(label)
	advance_gains(m.game, 0.)


func _position_gain(chip, label: Label):
	var title: Label = chip.get_node("Title")
	var rate: Label = chip.get_node("Rate")
	var left := title.position.x + title.get_theme_font("font").get_string_size(
		title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title.get_theme_font_size("font_size")
	).x
	var right: float = chip.size.x - 4
	if rate.visible and rate.text:
		right -= rate.get_theme_font("font").get_string_size(
			rate.text, HORIZONTAL_ALIGNMENT_LEFT, -1, rate.get_theme_font_size("font_size")
		).x
	font_size(label, 15 if right - left >= 44 else (12 if right - left >= 26 else 11))
	label.reset_size()
	# In a compact strip the labels almost touch. Start just above their gap.
	var compact := right - left < label.size.x + 2
	var x := (left + right - label.size.x) * .5
	label.position.x = roundf(clampf(x, 1, maxf(1., chip.size.x - label.size.x - 1)))
	label.set_meta("rise_from", 0.0 if compact else title.get_rect().get_center().y - label.size.y * .5)
	label.set_meta("width", chip.size.x)


func advance_gains(g, dt: float):
	if gains.is_empty():
		return
	gain_time += dt
	if gain_time >= GAIN_DURATION or gain_game != g.get_instance_id():
		_clear_gains()
		return
	var t := gain_time / GAIN_DURATION
	for label in gains:
		var chip = label.get_parent()
		if chip.size.x != label.get_meta("width"):
			_position_gain(chip, label)
		var start: float = label.get_meta("rise_from")
		label.position.y = lerpf(start, -label.size.y * .7, t)
		label.modulate.a = 1.0 - t * t


func _layout():
	var mobile := size.x < 795
	var narrow := size.x < 1200
	var controls := $Actions
	var inventory := $Inventory
	$Sector.visible = not narrow or mobile
	$Sector.scale = Vector2.ONE * (0.84 if size.x < 670 else 1.0)
	controls.position.x = size.x - (268 if narrow else 285)
	inventory.offset_left = 16 if mobile else (4 if narrow else 220)
	inventory.offset_right = -16 if mobile else (-276 if narrow else -299)
	if not mobile and controls.get_node("GM").visible:
		inventory.offset_right -= 52
	inventory.offset_top = 65 if mobile else 0
	inventory.offset_bottom = 130 if mobile else 73
	var condensed: bool = inventory.size.x < 1060
	var stacked: bool = mobile or inventory.size.x < 702
	$Inventory/Matrix/Title.text = "矩阵" if stacked else "矩阵核心"
	$Inventory/Matrix.size_flags_stretch_ratio = 1 if stacked else 0.85
	for chip in items:
		chip.get_node("Image").position = (
			Vector2(5, 5) if stacked else (Vector2(3, 20) if condensed else Vector2(8, 16))
		)
		chip.get_node("Image").size = Vector2(25, 25) if condensed else Vector2(36, 36)
		chip.get_node("Title").offset_left = 29 if stacked else (31 if condensed else 52)
		chip.get_node("Title").offset_top = 6 if stacked else 10
		chip.get_node("Title").offset_bottom = 28 if stacked else 32
		chip.get_node("Figure").offset_left = 2 if stacked else (30 if condensed else 52)
		chip.get_node("Figure").alignment = (
			BoxContainer.ALIGNMENT_CENTER if stacked else BoxContainer.ALIGNMENT_BEGIN
		)
		chip.get_node("Figure").add_theme_constant_override("separation", 1 if stacked else 4)
		chip.get_node("Rate").visible = not stacked and inventory.size.x >= 842
		font_size(chip.get_node("Title"), 13 if mobile else (11 if condensed else 12))


func refresh(m):
	var g = m.game
	if $Actions/GM.visible != m.prefs.gm:
		$Actions/GM.visible = m.prefs.gm
		_layout()
	$Actions/GM/Indicator.visible = g.instant_refits
	var stage = D.data.stages[g.mode]
	$Sector/Title.text = stage.name
	$Sector/Chapter.text = stage.no
	var summary := Read.supply(g)
	for chip in items:
		var id = chip.get_meta("item")
		if id == "matrix":
			chip.get_node("Figure/Value").text = str(g.matrices)
			var available: bool = g.matrices > 0 and g.stock.metal >= g.core_cost
			var digits = str(g.matrices).length()
			var room = chip.size.x - chip.get_node("Figure").offset_left
			var marker = chip.get_node("Upgrade")
			font_size(chip.get_node("Figure/Value"), 17 if digits >= 4 else 23)
			marker.visible = available and room > (digits * (10 if digits >= 4 else 13) + 34)
			chip.get_node("Ready").visible = available
			continue
		var line = summary[id]
		var narrow: bool = chip.size.x < 120
		var long_count = line.amount >= 1000 or line.cap >= 1000
		var stacked: bool = chip.get_node("Figure").alignment == BoxContainer.ALIGNMENT_CENTER
		var number: Label = chip.get_node("Figure/Value")
		var cap: Label = chip.get_node("Figure/Cap")
		var rate: Label = chip.get_node("Rate")
		number.text = str(line.amount)
		font_size(
			number, (15 if narrow else 18) if long_count else (18 if stacked else (19 if narrow else 23))
		)
		cap.visible = not (long_count and chip.size.x < (86 if stacked else 137))
		cap.text = "/ " + str(line.cap)
		font_size(cap, 12 if stacked else (11 if narrow else (12 if long_count else 14)))
		ink(cap, "ffcc85" if line.warning else "9eb8ca")
		rate.text = line.rate
		rate.visible = not stacked and chip.size.x > 122
		font_size(rate, 10 if line.warning else 11)
		ink(rate, "ffbc67" if line.warning else "68efbb")
		var gauge: ColorRect = chip.get_node("Meter/Fill")
		gauge.scale.x = line.fill
		gauge.color = Color("ffc363") if line.warning else chip.get_meta("resource_color")
	$Actions/Pause/Icon.texture = Read.icon("play" if m.paused else "pause")
	$Actions/Speed/Value.text = "%d×" % m.speed
	$Actions/Speed/Line.color = Color("65e5ff" if m.speed > 1 else "315f74")
	$Actions/Sound/Icon.texture = Read.icon("audio" if m.prefs.sound else "mute")
