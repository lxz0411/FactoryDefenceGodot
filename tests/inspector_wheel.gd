## Exercise viewport dispatch, including the ends of the scroll range.
extends "res://tests/driver.gd"

var panel
var scroll


func wheel(position: Vector2, direction: int):
	move(position)
	button(position, true, direction)
	button(position, false, direction)


func run():
	app.set_process(false)
	var g = Battle.new(712)
	app.replace(g)
	m.paused = true
	var tower := D.cell(-3, 0)
	check(g.build(tower, "gun").is_empty(), "inspected tower built")
	w.rig.center()
	w.rig.orbit(PI / 2 - w.rig.yaw, 0)
	app.after_order()
	await frames(4)
	var tag = app.hud.dashboard.get_node("Labels/Core")
	var tag_point = tag.get_global_rect().get_center()
	check(tag.is_visible_in_tree() and app.orders.pick(tag_point) == tower, "tag above the tower")
	move(tag_point)
	button(tag_point, true)
	check(m.drag.get("i") == tower, "press reaches the tile under the core readout")
	button(tag_point, false)
	check(m.selected == tower, "click through the core readout selects the tower")
	click(cell(D.HOME))
	check(m.selected == D.HOME, "the core model still opens its inspector")
	app.orders.select(tower)
	app.after_order()
	await frames(6)
	panel = app.hud.dashboard.inspector
	scroll = panel.get_node("Panel/Scroll")
	# A short window forces overflow also on large desktops.
	panel.max_height = 315
	panel._fit()
	await frames(5)
	check(panel.visible and scroll.get_v_scroll_bar().visible, "test has scrolling content")
	var p = scroll.get_global_rect().get_center()
	var original = w.rig.pose()
	for k in 4:
		wheel(p, MOUSE_BUTTON_WHEEL_UP)
	check(w.rig.pose() == original and scroll.scroll_vertical == 0, "no zoom above first line")
	wheel(p, MOUSE_BUTTON_WHEEL_DOWN)
	await frames(2)
	check(scroll.scroll_vertical > 0, "details consume the wheel")
	for k in 38:
		wheel(p, MOUSE_BUTTON_WHEEL_DOWN)
	await frames(2)
	check(scroll.scroll_vertical > 0 and w.rig.pose() == original, "no zoom below last line")
	for node in [
		panel.header, panel.upgrade, panel.footer.get_node("Actions/Power"), scroll.get_v_scroll_bar()
	]:
		var point = node.get_global_rect().get_center()
		wheel(point, MOUSE_BUTTON_WHEEL_DOWN)
		check(w.rig.pose() == original, "no zoom over " + str(node.name))
	for k in 38:
		wheel(p, MOUSE_BUTTON_WHEEL_UP)
	check(scroll.scroll_vertical == 0 and w.rig.pose() == original, "back to first line without zoom")
	var selected = m.selected
	click(panel.header.get_global_rect().get_center())
	check(m.selected == selected and not m.drag, "no click through header")
	panel.max_height = 1024
	panel._fit()
	await frames(5)
	check(not scroll.get_v_scroll_bar().visible, "short content fits")
	wheel(scroll.get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_DOWN)
	check(w.rig.pose() == original, "no zoom when content fits")
	wheel(Vector2(22, app.hud.size.y * 0.52), MOUSE_BUTTON_WHEEL_UP)
	check(w.rig.zoom > original.zoom, "wheel still zooms over board")
