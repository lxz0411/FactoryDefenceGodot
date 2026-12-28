## A change signal catches even a one-event highlight on the first menu item.
extends "res://tests/driver.gd"

var items: Array
var resets := 0


func _track_first():
	if items[0].get_node("Shine").visible:
		resets += 1


func selected(index: int) -> bool:
	for j in items.size():
		var row = items[j]
		if row.get_node("Shine").visible != (index == j) or row.get_node("Arrow").visible != (index == j):
			return false
	return true


func run():
	items = app.title.get_node("Operations").get_children()
	check(selected(0), "first item on startup")
	move(items[1].get_global_rect().get_center())
	await frames(2)
	check(selected(1), "hover atlas")
	items[0].get_node("Shine").visibility_changed.connect(_track_first)
	for j in [2, 3]:
		var previous: Rect2 = items[j - 1].get_global_rect()
		var target: Rect2 = items[j].get_global_rect()
		var gap := Vector2(target.get_center().x, (previous.end.y + target.position.y) / 2)
		move(gap)
		await frames(2)
		check(selected(j - 1), "keep previous row in gap before " + str(items[j].name))
		move(target.get_center())
		await frames(2)
		check(selected(j), "hover " + str(items[j].name))
		check(
			items[j].get_node("Pointer").color.r > .95 and items[0].get_node("Pointer").color.r < .8,
			"chevron follows selection"
		)
		check(items[j].get_global_rect() == target, "hit rectangle stays fixed")
		for n in 3:
			move(Vector2(target.position.x + 2, target.get_center().y + n))
			await frames(1)
			check(selected(j), "left edge is stable")
		app.refresh()
		check(selected(j), "refresh does not reset the row")
		await shot("title-" + str(items[j].name).to_lower())
	check(resets == 0, "no mouse flash, first row activated %d times" % resets)
	resets = 0
	items[1].grab_focus()
	for j in [2, 3, 2]:
		key(KEY_UP if j == 2 and items[3].has_focus() else KEY_DOWN)
		await frames(1)
		check(selected(j) and items[j].has_focus(), "arrow moves focus to " + str(items[j].name))
	check(resets == 0, "no focus flash, first row activated %d times" % resets)
	resets = 0
	key(KEY_ENTER)
	await frames(14)
	check(m.modal == "archive" and selected(2), "opening archive keeps load highlighted")
	key(KEY_ESCAPE)
	await frames(2)
	check(not m.modal and selected(2), "return to load without a jump")
	check(resets == 0, "no flash through dialog round trip")
	key(KEY_DOWN)
	await frames(2)
	check(selected(3) and items[3].has_focus(), "directional input continues from the archive row")
	move(items[1].get_global_rect().get_center())
	await frames(2)
	key(KEY_DOWN)
	await frames(1)
	check(selected(2) and items[2].has_focus(), "keyboard follows hovered row after device change")
	check(resets == 0, "mixed input does not reset to first item")
	# A pointer can select an item while there's no keyboard focus at all.
	root.gui_release_focus()
	move(items[1].get_global_rect().get_center())
	move(items[2].get_global_rect().get_center())
	await frames(1)
	check(not root.gui_get_focus_owner() and selected(2), "pointer-only selection on load")
	key(KEY_ENTER)
	await frames(14)
	check(m.modal == "archive" and not m.levels, "Enter activates the highlighted load button")
	key(KEY_ESCAPE)
	await frames(2)
	check(not m.modal and selected(2) and resets == 0, "return to pointer-only selection")
	key(KEY_KP_ENTER)
	await frames(14)
	check(m.modal == "archive" and resets == 0, "keypad Enter reopens the same selected item")
