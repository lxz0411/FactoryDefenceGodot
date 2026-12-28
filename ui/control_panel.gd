## Common boundary between authored controls and the command dispatcher.
extends Control
signal action(command: String)
const D := preload("res://sim/catalog.gd")
const Read := preload("res://ui/readout.gd")


func _on_action(id: String):
	action.emit(id)


static func ink(label: Control, hex: String):
	var color := Color(hex)
	if label.get_theme_color("font_color") != color:
		label.add_theme_color_override("font_color", color)


## Mark each missing resource independently of the state of the button.
static func price_ink(label: Control, sufficient: bool, normal := "edf6ff"):
	ink(label, normal if sufficient else "ff6066")


static func font_size(label: Control, points: int):
	if label.get_theme_font_size("font_size") != points:
		label.add_theme_font_size_override("font_size", points)
