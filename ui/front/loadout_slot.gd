## One authored socket. Empty sockets stay put when adjacent units are removed.
extends Button
const D := preload("res://sim/catalog.gd")
const Read := preload("res://ui/readout.gd")
var unit := ""


func equip(key: String, locked: bool, compact: bool, tactical: bool):
	unit = key
	var occupied := not key.is_empty()
	disabled = not occupied or locked
	mouse_default_cursor_shape = CURSOR_ARROW if disabled else CURSOR_POINTING_HAND
	$Model.texture = Read.thumb(key) if occupied else null
	$Model.offset_bottom = -3 if compact else -24
	$Title.visible = occupied and not compact
	$Title.text = D.types[key].name if occupied else ""
	$Lock.visible = occupied and locked
	$Vacancy.visible = not occupied
	$Plate.material.set_shader_parameter("occupied", occupied)
	$Plate.material.set_shader_parameter("tint", Color("62f4c7" if tactical else "57dbff"))
	_hover(is_hovered())


func _hover(inside: bool):
	$Plate.material.set_shader_parameter("hover", inside and not disabled)
