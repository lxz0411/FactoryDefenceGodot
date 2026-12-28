## Row helpers shared by the seven authored inspection sub-scenes.
extends "res://ui/control_panel.gd"


static func value(row, text, gain := ""):
	row.get_node("Right/Value").text = str(text)
	var next = row.get_node_or_null("Right/Gain")
	if next:
		next.visible = gain != ""
		next.text = "→ " + gain


static func option(b: Button, selected: bool, tint := "70eaff"):
	b.get_node("Bar").visible = selected
	b.add_theme_color_override("font_color", Color(tint if selected else "a9c0d1"))
	b.add_theme_color_override("font_hover_color", Color("d6f7ff"))


static func coordinates(i: int):
	return "X %d　Z %d" % [D.xs[i], D.zs[i]]
