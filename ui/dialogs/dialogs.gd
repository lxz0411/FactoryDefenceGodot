## Modal focus stays inside the visible card. The cards are static
## scene instances, including every tab and every specimen in the manual.
extends "res://ui/control_panel.gd"
signal setting(key: String, value)
const ARROWS := {KEY_LEFT: -1, KEY_UP: -1, KEY_RIGHT: 1, KEY_DOWN: 1}
@onready var manual = $Manual
@onready var cards = {
	"manual": manual,
	"settings": $Settings,
	"enemy": $Encounter,
	"new": $Confirm,
	"resumeBattle": $ResumeBattle,
	"result": $Report,
	"archive": $Archive,
	"deletePlayer": $DeletePlayer
}
var active
var current
var transition: Tween


func _ready():
	resized.connect(_arrange)


func _gui_input(e):
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		action.emit("dismissModal")


func _arrange():
	if not active:
		return
	if active == manual or active == $Archive:
		active.arrange(size)
	active.pivot_offset = active.size * 0.5
	active.scale = (Vector2.ONE * minf(1, minf((size.x - 28) / active.size.x, size.y * 0.94 / active.size.y)))
	active.position = (size - active.size) * 0.5


func present(m):
	var next = cards.get(m.modal)
	var animate = next != active or not visible
	current = m
	active = next
	visible = active != null
	for card in cards.values():
		card.visible = card == active
	if transition and animate:
		transition.kill()
	if not active:
		return
	active.present(m)
	_arrange()
	if animate:
		active.modulate.a = 1
		if not m.prefs.reduced:
			var origin: Vector2 = active.position
			transition = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			transition.tween_property(active, "modulate:a", 1.0, 0.19).from(0.0)
			transition.tween_property(active, "position", origin, 0.19).from(origin + Vector2(0, 7))


func refresh_settings(m):
	$Settings.refresh_settings(m)


func select_enemy(m):
	manual.select_enemy(m)


func _setting(key: String, value):
	setting.emit(key, value)


func _on_action(id: String):
	action.emit(id)


func _focusables(node, items):
	if node is Control and not node.is_visible_in_tree():
		return
	if node is Control and node.focus_mode != Control.FOCUS_NONE:
		if (node is BaseButton and not node.disabled) or node is Range or node is LineEdit:
			items.append(node)
	if not node is SubViewport:
		for child in node.get_children():
			_focusables(child, items)


func handle_key(m, e, key, focus) -> bool:
	if not active:
		return false
	if key == KEY_TAB:
		var items := []
		_focusables(active, items)
		if items:
			var at = items.find(focus)
			var step = -1 if e.shift_pressed else 1
			items[posmod(at + step, items.size()) if at >= 0 else (-1 if step < 0 else 0)].grab_focus()
		return true
	if active == $ResumeBattle and ARROWS.has(key):
		active.navigate(ARROWS[key])
		return true
	if active == $Archive and ARROWS.has(key) and not focus is LineEdit:
		return active.navigate(key, focus)
	if active == manual and ARROWS.has(key):
		return manual.cycle(m, ARROWS[key], key == KEY_UP or key == KEY_DOWN, focus)
	return false
