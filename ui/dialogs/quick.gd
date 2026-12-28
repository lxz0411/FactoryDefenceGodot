extends ScrollContainer


func arrange(compact: bool):
	for row in $Padding/Rows.get_children():
		var text = row.get_node("Copy")
		row.get_node("Steps").visible = not compact
		row.custom_minimum_size.y = 204 if compact else 122
		text.offset_left = 56 if compact else 87
		text.offset_right = 0 if compact else -326
		row.get_node("Index").add_theme_font_size_override("font_size", 29 if compact else 39)
		text.get_node("Title").add_theme_font_size_override("font_size", 19 if compact else 17)
		var copy = text.get_node("Text")
		copy.add_theme_font_size_override("font_size", 17 if compact else 14)
		copy.add_theme_constant_override("line_spacing", 7 if compact else 6)
