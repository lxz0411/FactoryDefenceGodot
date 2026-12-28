## The reference chapters are editable scene instances, including all recipe
## illustrations and skill descriptions. Switching tabs retains the 3D viewer.
extends "res://ui/control_panel.gd"
@onready var tabs = $Tabs.get_children()
@onready var pages = $Pages.get_children()
var compact := false


func _ready():
	for page in pages:
		if page is ScrollContainer:
			var scroll = page.get_v_scroll_bar()
			scroll.add_theme_stylebox_override("scroll", preload("res://ui/theme/scroll_track.tres"))
			for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
				scroll.add_theme_stylebox_override(state, preload("res://ui/theme/scroll_thumb.tres"))


func present(m):
	var current: int = clampi(m.page, 0, 4)
	for j in tabs.size():
		var active = j == current
		var tab = tabs[j]
		var tint := "70eaff" if active else "94b0c5"
		tab.get_node("Bar").visible = active
		tab.get_node("Active").visible = active
		tab.get_node("Symbol").self_modulate = Color(tint)
		ink(tab.get_node("Text"), tint)
		pages[j].visible = active
		if active and pages[j] is ScrollContainer:
			pages[j].scroll_vertical = 0
	match current:
		2:
			$Pages/Defense.present(m.profile.slots.get("campaign") if m.in_menu else m.game)
		3:
			select_enemy(m)


func select_enemy(m):
	$Pages/Atlas.select_enemy(m)


func cycle(m, step: int, vertical: bool, focus) -> bool:
	if m.page == 3 and (focus not in tabs or vertical):
		var n := posmod(D.bugs.keys().find(m.atlas) + step, D.bugs.size())
		action.emit("atlas/" + D.bugs.keys()[n])
		$Pages/Atlas.roster[n].grab_focus()
		return true
	if vertical:
		return false
	var j := posmod(m.page + step, tabs.size())
	action.emit("manual/" + str(j))
	tabs[j].grab_focus()
	return true


func arrange(screen: Vector2):
	compact = screen.x < 900
	size = (
		Vector2(clampf(screen.x - 28, 548, 908), clampf(screen.y * 0.92, 828, 1072))
		if compact
		else Vector2(908, clampf(screen.y * 0.94, 606, 716))
	)
	$Nav.offset_bottom = 134 if compact else 111
	$Tabs.offset_bottom = $Nav.offset_bottom
	$Pages.offset_top = $Nav.offset_bottom
	for tab in tabs:
		var text = tab.get_node("Text")
		var glyph = tab.get_node("Symbol")
		var x := -46 if tab.get_index() != 4 else -30
		font_size(text, 17 if compact else 16)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if compact else HORIZONTAL_ALIGNMENT_LEFT
		text.offset_left = -46 if compact else x + 27
		text.offset_right = text.offset_left + 92
		text.offset_top = -2 if compact else -17
		text.offset_bottom = text.offset_top + 34
		glyph.offset_left = -9 if compact else x
		glyph.offset_right = glyph.offset_left + 18
		glyph.offset_top = -24 if compact else -9
		glyph.offset_bottom = glyph.offset_top + 18
	$Pages/Quick.arrange(compact)
	$Pages/Shortcuts/Padding/Rows/Sections.columns = 1 if compact else 2
	$Pages/Atlas.arrange(compact)
	_chapters()


func _chapters():
	var block = $Pages/Logistics/Padding/Rows/Ores
	block.custom_minimum_size.y = 221 if compact else 137
	for cell in block.get_children():
		cell.offset_bottom = 210 if compact else 131
		for j in range(8):
			var row = cell.get_child(j + 2)
			var l = [3, 124, 124, 124, 146, 164, 185, 208][j]
			var t = [10, 13, 45, 80, 74, 81, 80, 74][j]
			var w = [116, 147, 147, 18, 24, 16, 18, 74][j]
			var h = [102, 31, 25, 18, 29, 16, 18, 29][j]
			row.anchor_left = 0.5 if compact else 0
			row.anchor_right = row.anchor_left
			row.offset_left = ([-58, -73, -73, -64, -44, -26, -7, 14][j] if compact else l)
			row.offset_right = row.offset_left + w
			row.offset_top = ([5, 103, 129, 169, 163, 170, 169, 163][j] if compact else t)
			row.offset_bottom = row.offset_top + h
			if j in [1, 2]:
				row.horizontal_alignment = (
					HORIZONTAL_ALIGNMENT_CENTER if compact else HORIZONTAL_ALIGNMENT_LEFT
				)
	for page in [$Pages/Logistics, $Pages/Defense]:
		for article in page.get_node("Padding/Rows").get_children():
			if not article.has_meta("article"):
				continue
			var text = article.get_node("Words/Text").text
			font_size(article.get_node("Words/Text"), 16 if compact else 14)
			var rows := ceili(text.length() * (16.5 if compact else 14.8) / (size.x - 193))
			article.custom_minimum_size.y = maxf(97, 61 + rows * 25)
