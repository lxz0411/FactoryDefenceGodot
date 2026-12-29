extends Control
signal action(command: String)
signal selected(stage: String)
const D := preload("res://sim/catalog.gd")
const LOCK := preload("res://assets/hud/icons/lock.png")
const PASS := preload("res://assets/hud/icons/check.png")
var profile
var gm := false
var highlighted := -1
@onready var cards := $Board/Stages.get_children()


func _ready():
	resized.connect(_layout)
	_layout()


func _layout():
	var tall := size.aspect() < 1.1 or size.x < 830
	$Board/Stages.columns = 1 if tall else D.STAGES.size()
	var inset := 0.04 if tall else maxf(0.07, (size.x - size.y * 1.51) / (size.x * 2))
	$Board.anchor_left = inset
	$Board.anchor_right = 1 - inset
	$Board.anchor_top = 0.045 if tall else 0.06
	$Board.anchor_bottom = 1 - $Board.anchor_top
	var title_size := clampi(roundi(size.x * 0.05), 27, 40) if tall else 35
	$Board/Heading.add_theme_font_size_override("font_size", title_size)
	$Board/Heading.position.x = 81 if tall else 92
	$Board/Rule.visible = size.x > 702 or (tall and size.x > 551)
	$Board/Rule.offset_left = 225 if tall else 268
	$Board/Rule.offset_right = -211 if tall or size.x <= 840 else -341
	$Board/Stages.offset_top = 53 + roundf(size.y * 0.028)
	$Board/Stages.offset_bottom = -46 - roundf(size.y * 0.028)
	for i in D.STAGES.size():
		$Board/Progress.get_child(i).visible = not tall and size.x > 840
	for b in cards:
		var card = b.get_node("Choose")
		var base := 0.68
		if tall:
			base = 0.54
		for key in ["Title", "Subtitle"]:
			var label = card.get_node(key)
			label.anchor_top = base
			label.anchor_bottom = base
		card.get_node("Title").add_theme_font_size_override("font_size", title_size if tall else 43)
		card.get_node("Subtitle").add_theme_font_size_override(
			"font_size", 15 if tall and size.x < 660 else 17
		)
		card.get_node("Subtitle").offset_top = 20 if tall else 30
		card.get_node("Subtitle").offset_bottom = 51 if tall else 64
		for key in ["Group", "Index", "Badge"]:
			var mark = card.get_node(key)
			mark.pivot_offset.y = mark.size.y * 0.5
			mark.scale = Vector2.ONE * (0.8 if tall else 1.0)
		card.get_node("Index").position.x = card.get_node("Group").position.x + (40 if tall else 51)
		for key in ["State", "StateIcon"]:
			card.get_node(key).anchor_top = 0.084 if tall else 0.13
			card.get_node(key).anchor_bottom = 0.084 if tall else 0.13
		b.get_node("Grant").offset_left = -130 if tall else -144
		b.get_node("Grant").offset_right = -10 if tall else -24
	if profile:
		refresh()


func open(data):
	profile = data
	highlighted = -1
	gm = false
	$Board/Progress/GM.set_pressed_no_signal(false)
	refresh()


func refresh():
	if not profile:
		return
	$Board/Progress/GM.visible = profile.prefs.gm
	if not profile.prefs.gm:
		gm = false
		$Board/Progress/GM.set_pressed_no_signal(false)
	$Board/Progress/GM/Badge/State.text = "开" if gm else "关"
	$Board/Progress/GM/Badge.color = Color("ffc062" if gm else "22394b")
	$Board/Progress/GM/Badge/State.add_theme_color_override("font_color", Color("261506" if gm else "90adbf"))
	$Board/Progress/GM/Title.add_theme_color_override("font_color", Color("ffb452" if gm else "90adbf"))
	$Board/Progress/Count.text = "已完成　%d / %d" % [profile.cleared, D.STAGES.size()]
	$Board/Footer/Hint.text = "同时通过前置关卡，保留原存档" if gm else "各关进度独立保存"
	for j in D.STAGES.size():
		$Board/Progress.get_child(j).color = Color("70eaff" if j < profile.cleared else "324858")
		var mode = D.STAGES[j]
		var slot = profile.unfinished(mode)
		var unlocked: bool = profile.allowed(mode)
		var passed: bool = profile.cleared > j
		var card: Button = cards[j].get_node("Choose")
		card.disabled = not unlocked
		card.get_node("Art").material.set_shader_parameter("locked", not unlocked)
		card.get_node("State").visible = passed or (not unlocked and not gm)
		card.get_node("StateIcon").visible = card.get_node("State").visible
		card.get_node("StateIcon").texture = PASS if passed else LOCK
		card.get_node("State").text = "已通过" if passed else "未解锁"
		card.get_node("State").add_theme_color_override("font_color", Color("76f2c0" if passed else "c5d7e4"))
		card.get_node("Title").add_theme_color_override(
			"font_color", Color("edf6ff" if unlocked else "cbd9df")
		)
		cards[j].get_node("Grant").visible = gm and not passed
		if mode in D.BLUEPRINTS:
			card.get_node("Reward").visible = unlocked and not gm and not profile.owns(D.BLUEPRINTS[mode])
		var progress: Label = card.get_node("Progress")
		progress.text = "%02d 波" % (D.data.exercises[mode].size() if mode == "academy" else D.data.waves.size())
		if not unlocked:
			progress.text = "需通过" + D.data.stages[D.STAGES[j - 1]].name
		elif slot:
			progress.text = "第 %d 波" % slot.plan.wave
	_paint_selection()


## The recommendation is the fallback when no card has the pointer or focus.
## Keep only one border lit, including when returning from a modal or tablet.
func current_stage() -> String:
	return D.STAGES[highlighted] if highlighted >= 0 else profile.recommended()


func _paint_selection():
	var selected := current_stage()
	for j in cards.size():
		var art = cards[j].get_node("Choose/Art").material
		art.set_shader_parameter("active", highlighted < 0 and D.STAGES[j] == selected)
		art.set_shader_parameter("hover", highlighted == j)


func _highlight(j: int, active: bool):
	if not is_node_ready() or not profile:
		return
	var card: Button = cards[j].get_node("Choose")
	if active and not card.disabled:
		var prior = cards[highlighted].get_node("Choose") if highlighted >= 0 else null
		highlighted = j
		if prior and prior != card and prior.has_focus():
			card.grab_focus()
	elif j == highlighted and not card.has_focus() and not card.is_hovered():
		highlighted = -1
	_paint_selection()


func focus_stage(mode: String):
	var index := D.STAGES.find(mode)
	if is_visible_in_tree() and index >= 0:
		cards[index].get_node("Choose").grab_focus()


func _choose(j: int):
	var mode = D.STAGES[j]
	if profile.allowed(mode):
		selected.emit(mode)


func _pass_stage(j: int):
	if profile.prefs.gm and gm:
		profile.grant(D.STAGES[j])
		refresh()


func _on_action(command):
	if command == "gm":
		gm = profile.prefs.gm and not gm
		refresh()
	else:
		action.emit(command)
