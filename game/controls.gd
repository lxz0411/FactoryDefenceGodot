## Keyboard dispatch, mouse capture and touch gestures. Only the viewport's
## unhandled presses start a board gesture, so UI events do not click through.
extends Node
const D := preload("res://sim/catalog.gd")
const MOVEMENT := [KEY_W, KEY_A, KEY_S, KEY_D, KEY_Q, KEY_E, KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]
const DIRECTIONS := {KEY_UP: -1, KEY_LEFT: -1, KEY_DOWN: 1, KEY_RIGHT: 1}
const ACCEPT := [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
var app
var m
var rig
var orders
var held := {}
var bindings := {}
var pointers := {}
var pinch := {}
var camera_drag := false


func bind(host):
	app = host
	m = app.model
	rig = app.world.rig
	orders = app.orders
	for id in D.data.controls:
		bindings[D.data.controls[id].key] = id
	for id in D.data.keys:
		bindings[D.data.keys[id]] = "tool/" + id


func reset():
	held.clear()
	camera_drag = false
	pointers.clear()
	pinch = {}
	if m:
		m.drag = {}
		m.pointer = null
		m.mouse_position = Vector2.INF
		m.hover = null
		m.preview = {}


func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		reset()
	elif what == NOTIFICATION_WM_MOUSE_EXIT and m:
		m.mouse_position = Vector2.INF
		if not m.drag:
			m.pointer = null


func _input(e):
	if not app:
		return
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		m.touch_input = true
		m.mouse_position = Vector2.INF
	elif e is InputEventMouse and e.device != InputEvent.DEVICE_ID_EMULATION:
		m.touch_input = false
		m.mouse_position = e.position
	if e is InputEventKey:
		if _key(e):
			get_viewport().set_input_as_handled()
		return
	if app.deploying or m.in_menu or m.modal or m.game.ended:
		return
	if e is InputEventMouseMotion:
		if pointers.has(-1):
			_move(-1, e.position)
			get_viewport().set_input_as_handled()
		elif not pointers:
			m.pointer = null
	elif e is InputEventMouseButton:
		if not e.pressed and pointers.has(-1) and m.drag.get("button") == e.button_index:
			_up(-1, e.position, e.shift_pressed, e.canceled)
			get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag and pointers.has(e.index):
		_move(e.index, e.position)
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenTouch and not e.pressed and pointers.has(e.index):
		_up(e.index, e.position, false, e.canceled)
		get_viewport().set_input_as_handled()


func _unhandled_input(e):
	if not app or app.deploying or m.in_menu or m.modal or m.game.ended:
		return
	if e is InputEventMouse:
		if e.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if e is InputEventMouseMotion:
			if not pointers:
				_move(-1, e.position)
		elif e is InputEventMouseButton and e.pressed:
			var button = e.button_index
			if button in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				var delta := clampf((100 if button == MOUSE_BUTTON_WHEEL_UP else -100) * e.factor, -340, 340)
				adjust()
				rig.zoom_by(exp(delta * 0.00124), e.position)
				orders.refresh_hover(true)
			elif button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE] and not pointers:
				_down(-1, e.position, button)
	elif e is InputEventScreenTouch and e.pressed:
		_down(e.index, e.position, MOUSE_BUTTON_LEFT)
	elif e is InputEventMagnifyGesture:
		adjust()
		rig.zoom_by(e.factor, e.position)
	elif e is InputEventPanGesture:
		adjust()
		rig.pan(e.delta * 28)
	else:
		return
	get_viewport().set_input_as_handled()


func _focus_cycle(items: Array, focus, step: int):
	var enabled = items.filter(func(b): return b.is_visible_in_tree() and not b.disabled)
	if not enabled:
		return
	var at := enabled.find(focus)
	var next := posmod(at + step, enabled.size()) if at >= 0 else (0 if step > 0 else enabled.size() - 1)
	enabled[next].grab_focus()


func _key(e: InputEventKey) -> bool:
	var key = e.keycode if e.keycode else e.physical_keycode
	if not e.pressed:
		held.erase(key)
		return false
	if e.ctrl_pressed or e.alt_pressed or e.meta_pressed:
		return false
	m.last_motion = Time.get_ticks_msec()
	var focus = get_viewport().gui_get_focus_owner()
	var focused = focus is BaseButton and focus.is_visible_in_tree() and not focus.disabled
	if app.deploying:
		if key == KEY_ESCAPE and not e.echo:
			app.deployment_action("skipEntry" if app.launched else "back")
			return true
		if app.launched:
			return true
		if key in DIRECTIONS:
			var tablet = app.deployment.tablet
			var step: int = DIRECTIONS[key] * (tablet.columns if key in [KEY_UP, KEY_DOWN] else 1)
			_focus_cycle(tablet.cards, focus, step if focus in tablet.cards else 1)
			return true
		if key in [KEY_ENTER, KEY_KP_ENTER] and not focused:
			if not e.echo:
				app.deployment_action("start")
			return true
		return false
	var symbol := OS.get_keycode_string(key)
	if key >= KEY_KP_0 and key <= KEY_KP_9:
		symbol = str(key - KEY_KP_0)
	if key == KEY_KP_ENTER:
		symbol = "Enter"
	var id = bindings.get(symbol, "")
	if m.in_menu and not m.modal:
		if focused and key in ACCEPT:
			return false
		if key in DIRECTIONS:
			var options: Array = (
				app.level_buttons() if m.levels else app.title.get_node("Operations").get_children()
			)
			if not m.levels and (not focus or focus in options):
				focus = app.title.selected
			_focus_cycle(options, focus, DIRECTIONS[key])
			return true
		if e.echo:
			return false
		if key in [KEY_ENTER, KEY_KP_ENTER]:
			if m.levels:
				app.sortie(app.levels.current_stage())
			else:
				# Pass this same key to the highlighted button, including after a modal closes.
				app.title.selected.grab_focus()
				return false
		elif id in ["help", "sound"]:
			app.command(id)
		elif key == KEY_ESCAPE:
			app.command("back" if m.levels else "settings")
		else:
			return false
		return true
	if key == KEY_ESCAPE:
		if not e.echo:
			app.command("escape")
		return true
	if m.modal:
		return app.modal_key(e, key, id, focus)
	if key in ACCEPT and focused:
		return false
	if key in MOVEMENT:
		held[key] = true
		return true
	if e.echo:
		return id != ""
	if m.underground:
		if id == "pitch":
			id = "pipeBend"
		elif id == "sell":
			id = "pipeRemove"
	if id == "startWave" and m.game.guided:
		return true
	if id == "recycle" and (m.watch or m.game.guided or not m.game.buildings.has(m.selected)):
		return true
	if id:
		app.command("tool/" + id if id in ["sell", "pulse"] else id)
	elif key in [KEY_EQUAL, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT]:
		adjust()
		rig.zoom_by(1.17 if key in [KEY_EQUAL, KEY_KP_ADD] else 1 / 1.17)
	else:
		return false
	return true


func adjust(tilt := false):
	app.camera_adjusted = true
	rig.interact(tilt)


func move_camera(dt: float):
	if not held or m.modal:
		return
	adjust()
	rig.yaw += (int(held.has(KEY_E)) - int(held.has(KEY_Q))) * dt * 1.81
	var dx = int(held.has(KEY_D) or held.has(KEY_RIGHT)) - int(held.has(KEY_A) or held.has(KEY_LEFT))
	var dy = int(held.has(KEY_S) or held.has(KEY_DOWN)) - int(held.has(KEY_W) or held.has(KEY_UP))
	rig.pan(Vector2(dx, dy) * dt * 674)


func _pair() -> Dictionary:
	var pts := pointers.values()
	return {"distance": maxf(1, pts[0].distance_to(pts[1])), "mid": (pts[0] + pts[1]) * 0.5}


func _down(index: int, point: Vector2, button: int):
	m.last_motion = Time.get_ticks_msec()
	m.pointer = {"pos": point, "touch": index >= 0}
	pointers[index] = point
	if pointers.size() >= 2:
		pinch = _pair()
		m.drag = {}
		m.hover = null
		return
	orders.refresh_hover(true)
	var i = m.hover
	var primary := button == MOUSE_BUTTON_LEFT
	var wall: bool = primary and m.tool == "wall"
	var remove: bool = primary and m.tool == "sell" and m.game.buildings.get(i, {}).get("type") == "wall"
	m.drag = {
		"index": index,
		"button": button,
		"down": point,
		"last": point,
		"i": i,
		"moved": false,
		"line": wall or remove,
		"orbit": button == MOUSE_BUTTON_RIGHT,
		"pan": index >= 0 or button == MOUSE_BUTTON_MIDDLE,
		"primary": primary
	}
	if primary and app.hud.cue.get("advance"):
		m.drag.guide_text = app.hud.cue.text
	if m.underground and primary:
		m.drag.pipe_start = m.pipe_anchor if m.pipe_anchor != null else i
	elif wall:
		m.drag.wall_path = [i] if i != null else []
		orders.refresh_hover(true)
	elif remove and i != null:
		m.game.sell(i)


func _move(index: int, point: Vector2):
	m.last_motion = Time.get_ticks_msec()
	if pointers.has(index):
		pointers[index] = point
	if pinch and pointers.size() >= 2:
		adjust()
		var next := _pair()
		rig.pan(pinch.mid - next.mid)
		rig.zoom_by(next.distance / pinch.distance, next.mid)
		pinch = next
		return
	m.pointer = {"pos": point, "touch": index >= 0}
	var d = m.drag
	if d and d.index == index:
		if point.distance_to(d.down) > (9 if index >= 0 else 4):
			d.moved = true
		if d.moved:
			if d.get("pipe_start") != null:
				orders.refresh_hover(true)
			elif d.line:
				var i = orders.pick(point)
				orders.draw_wall(d.i, i)
				d.i = i
			elif d.orbit or d.pan:
				camera_drag = true
				adjust(d.orbit and d.last.y != point.y)
				if d.orbit:
					rig.orbit((d.last.x - point.x) * 0.007, (point.y - d.last.y) * 0.0046)
				else:
					rig.pan(d.last - point)
			d.last = point
	orders.refresh_hover()


func _up(index: int, point: Vector2, shift: bool, aborted: bool):
	var d = m.drag
	pointers.erase(index)
	if pointers.size() < 2:
		pinch = {}
	camera_drag = false
	if not d or d.index != index:
		if not pointers:
			m.pointer = null
		return
	m.drag = {}
	if m.underground:
		if not aborted and not m.modal:
			if d.button == MOUSE_BUTTON_RIGHT and not d.moved:
				orders.cancel_pipe()
			elif d.get("pipe_start") != null:
				orders.edit_pipe(d.pipe_start, orders.pick(point) if d.moved else d.i)
	elif d.has("wall_path"):
		if not aborted and not m.modal and m.tool == "wall":
			orders.finish_wall(d.wall_path)
	elif d.line:
		app.save_game()
	elif not aborted and not d.moved and not m.modal:
		if m.watch:
			m.last_motion = Time.get_ticks_msec()
		elif d.button == MOUSE_BUTTON_RIGHT:
			orders.cancel()
		elif d.primary and app.hud.cue.get("advance"):
			if app.hud.cue.id != "review" and d.get("guide_text") == app.hud.cue.text:
				app.command("guideAdvance")
		elif d.primary:
			orders.select_tile(d.i, shift)
	if index >= 0 or point.x < 0 or point.y < 0:
		m.pointer = null
	app.after_order()
