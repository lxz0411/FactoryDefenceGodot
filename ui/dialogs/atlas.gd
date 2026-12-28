extends "res://ui/control_panel.gd"
@onready var roster = $Roster.get_children()


func select_enemy(m):
	for card in roster:
		var chosen = card.get_meta("species") == m.atlas
		for node in ["Edge", "Active", "Arrow"]:
			card.get_node(node).visible = chosen
		ink(card.get_node("Index"), "70eaff" if chosen else "7296aa")
		ink(card.get_node("Name"), "70eaff" if chosen else "edf6ff")
	$Record.present(m.atlas, true, m.prefs)


func arrange(compact: bool):
	$Roster.columns = 4 if compact else 1
	$Roster.anchor_right = 1 if compact else 0
	$Roster.anchor_bottom = 0 if compact else 1
	$Roster.offset_bottom = 187 if compact else -54
	$Roster.offset_right = -9 if compact else 298
	$Shade.visible = not compact
	$Record.offset_left = 0 if compact else 309
	$Record.offset_top = 198 if compact else 0
	for card in roster:
		card.get_node("Guards").visible = not compact
		card.get_node("Index").visible = not compact
		card.get_node("Arrow").modulate.a = 0.0 if compact else 1.0
		var name_label = card.get_node("Name")
		name_label.horizontal_alignment = (
			HORIZONTAL_ALIGNMENT_CENTER if compact else HORIZONTAL_ALIGNMENT_LEFT
		)
		name_label.anchor_right = 1 if compact else 0
		name_label.offset_left = 0 if compact else 110
		name_label.offset_right = 0 if compact else 206
		name_label.offset_top = 54 if compact else 0
		var art = card.get_node("Model")
		art.anchor_left = 0.5 if compact else 0
		art.anchor_right = art.anchor_left
		art.offset_left = -36 if compact else 32
		art.offset_right = 36 if compact else 104
		art.offset_bottom = -27 if compact else -2
