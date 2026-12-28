## Inject actual viewport input into the authored game in an isolated session.
extends SceneTree
const D := preload("res://sim/catalog.gd")
const Battle := preload("res://sim/battle.gd")
const Lesson := preload("res://sim/lesson.gd")
var app
var m
var w
var shots := ""
var suffix := ""
var checks := 0
var failures := 0


func _init():
	call_deferred("_begin")


func _begin():
	var args = OS.get_cmdline_user_args()
	if args and DisplayServer.get_name() != "headless":
		shots = args[0]
		if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(shots)) != OK:
			push_error("Unable to prepare capture folder " + shots)
			quit(1)
			return
		if "--full-hd" in args:
			root.borderless = true
			root.size = Vector2i(1920, 1080)
			await frames(3)
			check(root.size == Vector2i(1920, 1080), "full HD backbuffer")
		if root.size != Vector2i(1440, 900):
			suffix = "-%dx%d" % [root.size.x, root.size.y]
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1440, 900)
	app = load("res://scenes/main.tscn").instantiate()
	app.save_directory = ""
	root.add_child(app)
	root.notify_mouse_entered()
	m = app.model
	w = app.world
	await frames(3)
	await run()
	app.set_process(false)
	await app.sound.finish()
	print("PASS" if not failures else "FAIL", " ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)


func run():
	await process_frame


func frames(n: int):
	for j in n:
		await process_frame


func check(ok: bool, context: String):
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL " + context)


func shot(id: String):
	if not shots:
		return
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	var result = image.save_png(shots.path_join(id + suffix + ".png"))
	if result != OK:
		check(false, "Capture failed for %s, %s" % [id, error_string(result)])
	print("FRAME ", id, " ", image.get_size(), " ", result)


func key(code: Key, shift := false):
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.shift_pressed = shift
		e.pressed = down
		root.push_input(e, true)


func move(point: Vector2):
	var e := InputEventMouseMotion.new()
	e.position = point
	e.global_position = point
	root.push_input(e, true)


func button(point: Vector2, pressed: bool, index := MOUSE_BUTTON_LEFT, shift := false):
	var e := InputEventMouseButton.new()
	e.button_index = index
	e.position = point
	e.global_position = point
	e.button_mask = (1 << (index - 1)) if pressed and index <= MOUSE_BUTTON_MIDDLE else 0
	e.pressed = pressed
	e.shift_pressed = shift
	root.push_input(e, true)


func click(point: Vector2, index := MOUSE_BUTTON_LEFT, shift := false):
	move(point)
	button(point, true, index, shift)
	button(point, false, index, shift)


func tap(control):
	if not control is Control or not control.is_visible_in_tree():
		check(false, "No visible control " + str(control))
		return
	click(control.get_global_rect().get_center())


func cell(i: int) -> Vector2:
	return w.rig.project(D.pos(i, -0.859 if m.underground else 0.0))
