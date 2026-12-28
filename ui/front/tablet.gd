## Landscape and portrait share controls, art, signals and equipment state.
extends Control
signal action(command: String)
signal choose(key: String)
signal preview(key: String)
const D := preload("res://sim/catalog.gd")
@onready var columns := $Kit/Towers/Cards.get_child_count()
@onready var cards := $Kit/Towers/Cards.get_children() + $Kit/Tactics/Cards.get_children()


func _ready():
	var slots = $Footer/Towers/Slots.get_children() + $Footer/Tactics/Slots.get_children()
	for button in cards + slots:
		button.gui_input.connect(_release_pointer_focus.bind(button))
	for slot in slots:
		slot.pressed.connect(_remove.bind(slot))
		slot.mouse_entered.connect(_inspect_slot.bind(slot))
		slot.mouse_exited.connect(_describe.bind(""))


## Mouse selection is complete on release. Only keyboard navigation should
## leave Enter bound to a card instead of launching the equipped loadout.
func _release_pointer_focus(event: InputEvent, button: Button):
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		# Let BaseButton emit pressed before dropping focus.
		button.release_focus.call_deferred()


func _remove(slot):
	if not slot.disabled:
		choose.emit(slot.unit)
		preview.emit("")


func _inspect_slot(slot):
	preview.emit(slot.unit)


func present(stage: String, metal: int, required: Array, reduced: bool, previews: Texture2D):
	var j := D.STAGES.find(stage)
	var info = D.data.stages[stage]
	var is_lesson := stage == "academy"
	var art_index := 0 if is_lesson else j + 1
	var side = D.GRID if stage == "dunes" else 37
	$Header/Intro.text = "初始合金　%d" % metal
	$Intel/Art.texture = load("res://assets/hud/landscape%d.jpg" % art_index)
	$Intel/Relief.texture = load("res://assets/hud/relief%d.png" % art_index)
	$Intel/Tag.text = info.no
	$Intel/Title.text = info.name
	$Intel/Code.text = info.code
	$Intel/Size.text = "9 × 17" if is_lesson else "%d × %d" % [side, side]
	$Intel/Waves.text = "%d 波" % (D.data.exercises[stage].size() if is_lesson else D.data.waves.size())
	$Intel/Brief.text = info.brief
	$Intel/Coordinates.text = "%02d  /  %02d" % [j + 1, D.STAGES.size()]
	$Header/Mode.text = "教学任务" if is_lesson else "出击准备"
	$Footer/Launch/Title.text = "开始教学" if is_lesson else "开始战役"
	$Footer/Launch.modulate = Color.WHITE
	var compact = size.x < 900
	for art in [$Intel/Art, $Intel/Relief, $Intel/Scan, $Screen, $Reflections]:
		art.material.set_shader_parameter("motion", not reduced)
	$Intel/Art.material.set_shader_parameter("compact", compact)
	for card in cards:
		var key = card.get_meta("unit")
		var u = D.types[key]
		var model = card.get_node("Model").material
		var pod = card.get_node("Background").material
		pod.set_shader_parameter("compact", compact)
		pod.set_shader_parameter("motion", not reduced)
		model.set_shader_parameter("motion", not reduced)
		model.set_shader_parameter("table", previews)
		model.set_shader_parameter("live", true)
		var detail = ""
		if u.has("resource"):
			detail = (
				("法术" if u.resource == "power" else "物理")
				+ (" · 半径 " if key == "quake" else " · 射程 ")
				+ str(u.range)
			)
		else:
			detail = {
				"wall": "引导路线",
				"beacon": "视野 %s 格" % D.types.beacon.range,
				"depot": "物资扩容",
				"charge": "清除地形",
				"repair": "维修 %s 格" % D.types.repair.range
			}[key]
		card.get_node("Details").text = "教学必备" if key in required and key in D.towers else detail


func refresh(sockets: Dictionary, required: Array):
	for group in ["towers", "tactics"]:
		var section = $Kit.get_node(group.capitalize())
		var ids = sockets[group]
		var n = ids.size() - ids.count("")
		var row = $Footer.get_node(group.capitalize() + "/Slots")
		for slot in row.get_children():
			var key = ids[slot.get_index()]
			slot.equip(key, key in required, size.x < 900, group == "tactics")
		section.get_node("Count").text = str(n)
		for i in ids.size():
			section.get_node("Digit" + str(i)).modulate.a = 1.0 if i < n else 0.18
		for card in section.get_node("Cards").get_children():
			var key = card.get_meta("unit")
			var active = key in ids
			var locked = key in required
			card.get_node("Lock").visible = locked
			card.mouse_default_cursor_shape = CURSOR_ARROW if locked else CURSOR_POINTING_HAND
			card.get_node("Background").material.set_shader_parameter("locked", locked)
			card.get_node("Background").material.set_shader_parameter("active", active)
			card.get_node("Model").material.set_shader_parameter("active", active)
			card.get_node("Name").self_modulate = Color.WHITE if active else Color("88a5b5")


func describe(id):
	$Kit/Hint.text = "点击设施装入下方槽位，点击槽内设施可撤下。" if id == "" else D.types[id].name + "　" + D.types[id].desc
	$Kit/Hint.self_modulate = Color.WHITE
	for card in cards:
		var key = card.get_meta("unit")
		var highlighted: bool = id == key and not card.get_node("Lock").visible
		card.get_node("Background").material.set_shader_parameter("hover", highlighted)
		var art = card.get_node("Model")
		art.material.set_shader_parameter("hover", highlighted)


func _on_action(id: String):
	action.emit(id)


func _describe(key: String):
	preview.emit(key)


func _toggle(key: String):
	choose.emit(key)
