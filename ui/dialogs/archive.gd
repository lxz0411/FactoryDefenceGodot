## The six player rows, name editor and both load actions are authored in
## archive.tscn. No simulation is deserialized just to draw a preview.
extends "res://ui/control_panel.gd"
const Players := preload("res://game/player_slots.gd")
@onready var cards = $Grid.get_children()
@onready var editor: LineEdit = $Details/Name
var selected := 1
var active := 1
var entries := []
var in_game := false


func present(m):
	in_game = not m.in_menu
	active = m.profile.number
	entries.clear()
	var total := 0
	for card in cards:
		var number: int = card.get_index() + 1
		var entry: Dictionary = m.players.overview(number)
		entries.append(entry)
		var used := not entry.is_empty()
		if used:
			total += 1
		card.get_node("Index").text = "%02d" % number
		card.get_node("Callsign").text = _name(number) if used else "空存档"
		card.get_node("Status").text = "当前玩家" if number == active else ("已创建" if used else "+")
		ink(card.get_node("Status"), "65f1ce" if number == active else "7da0b6")
		ink(card.get_node("Callsign"), "f4f9ff" if used else "aec7d8")
		var status = entry.get("status")
		card.get_node("Detail").text = _progress(status) if used else "创建新玩家"
		card.get_node("Date").text = str(entry.get("updated", ""))
		for j in D.STAGES.size():
			var completed: bool = entry.get("cleared") is int and entry.cleared > j
			card.get_node("Segment" + str(j)).color = Color("60ecca" if completed else "375367")
	$Count.text = "%02d / 06" % total
	_select(active if Players.valid(active) else selected)


func _progress(data) -> String:
	if not data is Dictionary or data.get("mode") not in D.STAGES:
		return "尚未出击"
	var stage = D.data.stages[data.mode].name
	match data.get("phase"):
		"victory":
			return stage + "　·　已通关"
		"defeat":
			return stage + "　·　防线失守"
	if data.get("wave") is int:
		return stage + "　·　第 %d 波" % data.wave
	return stage


func _name(number: int) -> String:
	var label = entries[number - 1].get("callsign")
	return label.left(10) if label is String and label else "玩家 %02d" % number


func requested_name() -> String:
	return editor.text


## Only the persisted name identifies the player in a deletion warning.
func deletion_request() -> Dictionary:
	if entries[selected - 1].is_empty():
		return {}
	return {"number": selected, "callsign": _name(selected), "draft": editor.text}


func restore_selection(number: int, draft = null):
	_select(number)
	if draft != null:
		editor.text = draft
	else:
		$Details/Tip.text = "已删除 %02d 号存档，可以在此创建新玩家。" % number
		ink($Details/Tip, "65f1ce")
	cards[number - 1].grab_focus()


func _select(number: int):
	selected = number
	var entry = entries[number - 1]
	var empty: bool = entry.is_empty()
	$Details/Delete.disabled = empty
	for card in cards:
		var current: bool = card.get_index() == selected - 1
		card.set_pressed_no_signal(current)
		card.get_node("Accent").visible = current
		ink(card.get_node("Index"), "76ecff" if current else "668fa8")
	editor.text = _name(number)
	var info = entry.get("bookmark")
	var manual: bool = info is Dictionary and info.get("mode") in D.STAGES
	$Details/Manual.disabled = not manual
	$Details/Info.text = (_progress(info) + "　" + str(info.get("updated", "")) if manual else "暂无手动存档")
	var primary := "继续游戏" if entry.get("can_resume", entry.get("last_stage") in D.STAGES) else "进入关卡"
	if in_game and number == active:
		primary = "返回游戏"
	$Details/Continue.text = "创建玩家" if empty else primary
	var tip := "进入游戏后，可在系统设置中手动存档。"
	if empty:
		tip = "新玩家从北境隘口开始，其他玩家的进度会保留。"
	elif manual:
		tip = "读取手动存档会回到保存时的战场，其他关卡不受影响。"
	elif in_game and number != active:
		tip = "已自动保存当前战局，可以随时切回。"
	$Details/Tip.text = tip
	ink($Details/Tip, "9cb9cc")


func show_error(reason: String):
	$Details/Tip.text = reason
	ink($Details/Tip, "ff9274")


func _submit_name(_value: String):
	$Details/Continue.grab_focus()


func _confirm(manual: bool):
	if manual and $Details/Manual.disabled:
		return
	action.emit(("manualSave/" if manual else "player/") + str(selected))


func navigate(key: int, focus) -> bool:
	if focus and focus not in cards:
		return false
	var direction: int = -1 if key in [KEY_UP, KEY_LEFT] else 1
	var step: int = $Grid.columns if key in [KEY_UP, KEY_DOWN] else 1
	_select(posmod(selected - 1 + direction * step, Players.LIMIT) + 1)
	cards[selected - 1].grab_focus()
	return true


func arrange(screen: Vector2):
	var tall := screen.aspect() < 0.95
	size = Vector2(540, 1034) if tall else Vector2(872, 656)
	$Grid.columns = 1 if tall else 2
	$Grid.size.y = 684 if tall else 336
	$Details.position.y = 809 if tall else 464
	$Details/Name.size.x = 241 if tall else 221
	$Details/Delete.position = Vector2(342, 15) if tall else Vector2(152, 110)
	$Details/Delete.size = Vector2(138, 44) if tall else Vector2(154, 52)
	$Details/Info.offset_left = 0 if tall else 330
	$Details/Info.position.y = 60 if tall else 15
	$Details/Info.horizontal_alignment = (HORIZONTAL_ALIGNMENT_LEFT if tall else HORIZONTAL_ALIGNMENT_RIGHT)
	$Details/Tip.position.y = 97 if tall else 65
	$Details/Back.size.x = 95 if tall else 138
	$Details/Manual.offset_left = -374 if tall else -459
	$Details/Manual.offset_right = -187 if tall else -246
	$Details/Continue.offset_left = -177 if tall else -232
	for button in [$Details/Back, $Details/Manual, $Details/Continue]:
		button.position.y = 142 if tall else 110
