## Root of the playable project. All stages, instruments, overlays and audio
## players live in main.tscn. This script coordinates their lifetimes.
extends Node

const D := preload("res://sim/catalog.gd")
const Battle := preload("res://sim/battle.gd")
const Players := preload("res://game/player_slots.gd")
const Session := preload("res://game/session.gd")
const Orders := preload("res://game/orders.gd")
const Commands := preload("res://game/commands.gd")
const Events := preload("res://game/events.gd")
const SAVE_INTERVAL := 5.8

@export var save_directory := "user://defense"
@onready var world = $Battlefield
@onready var title = $Title
@onready var levels = $LevelSelect
@onready var deployment = $Deployment
@onready var hud = $HUD
@onready var controls = $Controls
@onready var sound = $Sound
@onready var dialogs = $Dialogs
var players
var profile
var model
var orders
var events := Events.new()
var vista
var accumulator := 0.0
var since_save := 0.0
var camera_adjusted := false
var deploying := false
var launched := false
var closing := false
var background := false
var suspended := false
var previous_window_mode := Window.MODE_WINDOWED
var physical_size := Vector2i.ZERO


func _ready():
	get_tree().auto_accept_quit = false
	if OS.has_feature("android"):
		get_tree().quit_on_go_back = false
		Engine.max_fps = 60
	players = Players.new(save_directory)
	profile = players.current
	model = Session.new(profile)
	model.players = players
	vista = model.game
	orders = Orders.new(self)
	controls.bind(self)
	_set_display()
	get_window().size_changed.connect(_on_resize)
	# Keyboard and mouse activation share the same click sound, including
	# loadout toggles and GM controls which have no global command.
	_bind_clicks(self)
	apply_preferences()
	_show_screen()
	for key in profile.invalid:
		if key in ["academy", "range"]:
			hud.notice("courseCorrupt", {"stage": D.data.stages.academy.name})
		else:
			hud.notice("saveCorrupt")
	if not profile.available:
		hud.notice("saveDisabled")
	if profile.invalid or not profile.available:
		_show_storage_notice()


func _bind_clicks(node: Node):
	if node is BaseButton:
		node.button_down.connect(sound.click)
		# Shortcut badges are children of their actual buttons. The keyboard
		# reference in the manual remains available for an external keyboard.
		if OS.has_feature("mobile") and node.has_node("Key"):
			node.get_node("Key").hide()
	for child in node.get_children():
		_bind_clicks(child)


func _show_storage_notice():
	var feedback = hud.get_node("Feedback")
	hud.show()
	hud.get_node("Dashboard").hide()
	hud.get_node("Watch").hide()
	feedback.show()
	feedback.get_node("Pointer").hide()
	feedback.get_node("Tooltip").hide()


func _set_display():
	var window := get_window()
	if DisplayServer.get_name() == "headless":
		physical_size = window.size
		return
	var screen := Vector2(window.size)
	if screen.x <= 0 or screen.y <= 0:
		return
	physical_size = window.size
	if OS.has_feature("mobile"):
		var logical_mobile := handheld_size(screen)
		if window.content_scale_size != logical_mobile:
			window.content_scale_size = logical_mobile
		return
	var w := screen.x
	var h := screen.y
	var unit := minf(1.3, minf(w / 1400.0, h / 832.0))
	if unit < 0.83:
		unit = maxf(0.75, minf(0.93, minf(w / 1145.0, h / 760.0)))
	if w < 860:
		unit = clampf(w / 870.0, 0.68, 0.9)
	if w < 700 and w / h < 1.08:
		unit = clampf(w / 572.0, 0.568, 0.93)
	# Keep the live guide and its objectives on separate rows in square windows.
	if w / h >= .88 and w / h < 1.08:
		unit = minf(unit, minf(w / 872.0, h / 834.0))
	if w / h >= 1.08 and (w < 1050 or h < 585):
		unit = minf(w / 1160.0, h / 615.0)
	# The reference canvas was authored at 1440 x 900.
	var logical := Vector2i((screen * (1440.0 / 1400.0) / unit).round())
	if window.content_scale_size != logical:
		window.content_scale_size = logical


## Keep the same touch targets across phone densities. Portrait uses the
## stacked loadout and two-row dock even on 1440-pixel displays.
static func handheld_size(screen: Vector2) -> Vector2i:
	var aspect := screen.aspect()
	var scale: float
	if aspect < 0.88:
		scale = maxf(600.0 / screen.x, 992.0 / screen.y)
		scale = minf(scale, 762.0 / screen.x)
	elif aspect < 1.1:
		scale = maxf(872.0 / screen.x, 884.0 / screen.y)
	else:
		scale = maxf(1250.0 / screen.x, 714.0 / screen.y)
	return Vector2i((screen * scale).round())


func _on_resize():
	if get_window().size != physical_size:
		_set_display()
	_update_layout.call_deferred()


func _update_layout():
	if not is_inside_tree() or not model:
		return
	_scale_board()
	world.rig.update_camera()
	if not model.in_menu:
		if launched:
			hud.refresh(model, world, 0, true)
			hud.frame_start(model, world)
			deployment.set_destination(world)
		elif (
			model.game.teaching and not camera_adjusted and not model.underground and not world.rig.transition
		):
			world.rig.pass_view()
		refresh()


func _notification(what):
	if not is_node_ready() or not model:
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if deploying:
			deployment_action("skipEntry" if launched else "back")
		elif model.in_menu and not model.modal:
			command("back" if model.levels else "settings")
		else:
			command("escape")
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_shutdown()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		save_game()
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_RESUMED]:
		suspended = what == NOTIFICATION_APPLICATION_PAUSED
		_set_background(suspended)


func _shutdown():
	if closing:
		return
	closing = true
	save_game()
	set_process(false)
	controls.set_process_input(false)
	controls.set_process_unhandled_input(false)
	await sound.finish()
	get_tree().quit()


func _exit_tree():
	if model and is_node_ready() and not closing:
		save_game()


func _set_background(value: bool):
	if background == value:
		return
	background = value
	sound.inactive = value
	sound.apply(model.prefs)
	if value:
		controls.reset()
		save_game()


func save_game() -> bool:
	if not model or model.in_menu:
		return true
	since_save = 0.0
	if model.save():
		return true
	hud.notice("saveFailed")
	return false


func save_manual():
	if model.in_menu or model.modal != "settings":
		return
	if profile.pin(model.game):
		since_save = 0.0
		sound.notice(false)
		dialogs.get_node("Settings").manual_saved = true
	else:
		hud.notice("saveFailed")
		dialogs.get_node("Settings").manual_saved = false


func open_archive():
	if model.modal not in ["", "settings"]:
		return
	if not save_game():
		return
	dialog("archive", model.modal)


func request_delete_player():
	if model.modal != "archive":
		return
	var request: Dictionary = dialogs.get_node("Archive").deletion_request()
	if request.is_empty() or not players.exists(request.number):
		return
	request.origin = model.page
	dialog("deletePlayer", request)


func finish_delete_player(confirmed: bool):
	if model.modal != "deletePlayer":
		return
	var request: Dictionary = model.page
	var error := ""
	var origin: String = request.origin
	if confirmed:
		error = players.delete_player(request.number)
		if error.is_empty() and profile.number == request.number:
			# Discard the old battle without open_menu(), which autosaves it.
			_bind_player(false)
			replace(vista, true)
			origin = ""
	dialog("archive", origin)
	var archive = dialogs.get_node("Archive")
	archive.restore_selection(request.number, null if confirmed and error.is_empty() else request.draft)
	if not error.is_empty():
		archive.show_error(error)


func _bind_player(to_levels: bool):
	orders.cancel()
	controls.reset()
	model.restore_dock()
	dialog("")
	profile = players.current
	model.profile = profile
	model.prefs = profile.prefs
	model.restart_mode = ""
	model.atlas = D.bugs.keys()[0]
	model.levels = to_levels
	levels.open(profile)
	apply_preferences()


func load_player(number: int, from_pin: bool):
	if model.modal != "archive" or not Players.valid(number):
		return
	var archive = dialogs.get_node("Archive")
	var result = players.select_player(number, from_pin, archive.requested_name())
	if result.has("error"):
		archive.show_error(result.error)
		return
	# The outgoing game was saved and frozen before this dialog opened.
	# Never write that game after the player reference has been changed.
	if players.current == profile and not from_pin and not model.in_menu:
		dialog("")
		return
	_bind_player(true)
	var g = result.game
	if g:
		_resume_battle(g)
		if from_pin:
			hud.notify("已读取手动存档　·　" + profile.display_name())
	else:
		replace(vista, true)
		if profile.invalid:
			hud.notice("saveCorrupt")
			_show_storage_notice()


func _resume_battle(g):
	if g.teaching:
		model.prepare_lesson()
	else:
		model.restore_dock()
	replace(g, false, true)
	hud.frame_start(model, world)


func _show_screen():
	var menu = model.in_menu
	RenderingServer.global_shader_parameter_set("board_buffer", not menu)
	$Outpost.visible = menu
	world.visible = not menu
	title.visible = menu and not model.levels and not deploying
	levels.visible = menu and model.levels and not deploying
	hud.visible = not menu and not deploying
	deployment.visible = deploying
	if menu:
		$Outpost.camera.make_current()
		if model.levels:
			levels.refresh()
		else:
			title.refresh(profile)
	else:
		world.rig.make_current()
	dialogs.visible = not model.modal.is_empty() and not deploying


func show_levels(show: bool):
	if show and profile.number == Players.UNSELECTED:
		open_archive()
		return
	model.levels = show
	levels.open(profile)
	_show_screen()


func level_buttons() -> Array:
	return levels.cards.map(func(card): return card.get_node("Choose"))


func replace(g, menu := false, resume := false):
	hud.reset_arrival()
	orders.cancel()
	controls.reset()
	model.enter(g, menu, resume)
	model.modal = "result" if not menu and g.ended else ""
	accumulator = 0.0
	since_save = 0.0
	camera_adjusted = false
	hud.get_node("Feedback").queue.clear()
	for note in hud.get_node("Feedback/Notices").get_children():
		note.hide()
	if not menu:
		world.reset(g, model.prefs)
	_show_screen()
	if not menu:
		hud.refresh(model, world, 0, true)
		world.render(g, 0, model.world_state(0))
		if model.modal:
			dialog(model.modal)
		save_game()


func open_menu(to_levels := false):
	save_game()
	model.restore_dock()
	model.levels = to_levels
	levels.open(profile)
	replace(vista, true)


func sortie(stage: String, fresh := false):
	if deploying or profile.number == Players.UNSELECTED or not profile.allowed(stage):
		return
	if not fresh:
		if model.modal:
			return
		if profile.unfinished(stage):
			dialog("resumeBattle", stage)
			return
	deploying = true
	launched = false
	controls.reset()
	deployment.open(stage, profile)
	_show_screen()


func resolve_stage(continue_game: bool):
	if model.modal != "resumeBattle" or not model.in_menu or not model.levels:
		return
	var stage: String = model.page
	dialog("")
	if not profile.allowed(stage):
		return
	var saved = profile.unfinished(stage) if continue_game else null
	if saved:
		_resume_battle(saved)
	else:
		# Keep the old battle until the player launches from the tablet.
		sortie(stage, true)


func deployment_action(id: String):
	if not deploying:
		return
	get_viewport().gui_release_focus()
	if launched:
		if id == "skipEntry":
			_land()
		return
	if id == "back":
		deploying = false
		deployment.interactive = false
		_show_screen()
		if model.modal == "new":
			close_dialog()
		else:
			levels.focus_stage(deployment.mode)
		return
	if id != "start":
		return
	deployment.interactive = false
	launched = true
	var mode = deployment.mode
	save_game()
	var teaching = mode == "academy"
	if teaching:
		model.prepare_lesson()
	else:
		model.restore_dock()
	var seed_value := 712 if teaching else randi_range(1, 10000000)
	replace(Battle.new(seed_value, mode, profile.kit_for(mode, deployment.kit)))
	hud.frame_start(model, world)
	if model.prefs.reduced:
		_land()
		return
	deployment.launch(world, model.game)


func _land(animate_hud := false):
	deployment.land(world)
	if animate_hud and not model.prefs.reduced:
		hud.dashboard.arrival.begin()
	deploying = false
	launched = false
	accumulator = 0.0
	_show_screen()
	world.render(model.game, 0, model.world_state(0))
	refresh()


func preference(key: String, value = null):
	var prefs = model.prefs
	if not prefs.has(key):
		return
	prefs[key] = value if value != null else not prefs[key]
	if key == "gm" and not prefs.gm and not model.in_menu:
		model.game.end_instant_refits()
		save_game()
	if key in ["quality", "reduced"]:
		apply_preferences()
	elif key in ["sound", "music", "sfx"]:
		sound.apply(model.prefs)
	if not model.save_preferences():
		hud.notice("saveFailed")
	refresh()


func apply_preferences():
	$Outpost.reduced = model.prefs.reduced
	$Outpost.frame_camera()
	deployment.reduced = model.prefs.reduced
	world.quality(model.prefs)
	_scale_board()
	sound.apply(model.prefs)


func _scale_board():
	var graphics = world.get_node("Atmosphere").graphics
	$PostProcessing/ColourGrade.material.set_shader_parameter("high", graphics.high)
	get_viewport().scaling_3d_scale = graphics.resolution_scale(Vector2(get_window().size))


func fullscreen():
	var window := get_window()
	if window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]:
		window.mode = previous_window_mode
	else:
		previous_window_mode = window.mode
		window.mode = Window.MODE_FULLSCREEN
	dialogs.present(model)


func dialog(id: String, page = 0):
	controls.reset()
	get_viewport().gui_release_focus()
	model.modal = id
	model.page = page
	if id == "result":
		model.watch = false
	dialogs.present(model)
	refresh()


func close_dialog():
	if model.modal == "result":
		return
	if model.modal == "resumeBattle":
		var stage: String = model.page
		dialog("")
		levels.focus_stage(stage)
	elif model.modal == "deletePlayer":
		finish_delete_player(false)
	elif model.modal == "archive":
		dialog("settings" if model.page == "settings" else "")
	elif model.modal == "new" and not model.in_menu:
		dialog("result" if model.game.ended else "settings")
	else:
		dialog("")


func modal_key(e, key, id, focus) -> bool:
	if id == "help" and model.modal == "manual":
		if not e.echo:
			close_dialog()
		return true
	return dialogs.handle_key(model, e, key, focus)


func navigate(point: Vector2):
	controls.adjust()
	world.rig.pan_to(point)
	orders.refresh_hover(true)


func command(id: String):
	if deploying:
		return
	get_viewport().gui_release_focus()
	Commands.execute(self, id)
	after_order()


func after_order():
	if not model.in_menu and not deploying:
		consume()
		orders.refresh_hover(true)
	refresh()


func consume():
	events.consume(self)


func warn(message: String):
	hud.notify(message, "warn")
	sound.notice(true)


func refresh():
	if deploying:
		return
	if model.in_menu:
		if model.levels:
			levels.refresh()
		else:
			title.refresh(profile)
	else:
		hud.refresh(model, world, 0, true)
	if model.modal == "settings":
		dialogs.refresh_settings(model)


func advance_battle(dt: float):
	var g = model.game
	var frozen: bool = model.paused or model.modal != ""
	if not model.modal and (not model.drag or controls.camera_drag):
		world.rig.advance(dt)
	controls.move_camera(dt)
	if not frozen:
		accumulator += dt * model.speed
		while accumulator + D.EPS >= D.TICK:
			var fighting: bool = g.phase == "combat"
			g.step()
			accumulator -= D.TICK
			if fighting and g.phase != "combat":
				accumulator = 0.0
				break
		since_save += dt
		if since_save >= SAVE_INTERVAL:
			save_game()
	consume()
	orders.refresh_hover()
	var frame = model.world_state(dt)
	frame.subtick = accumulator
	world.render(g, 0.0 if frozen else dt * sqrt(model.speed), frame)
	hud.refresh(model, world, dt)


func _process(delta):
	_set_background(
		suspended or DisplayServer.get_name() != "headless" and get_window().mode == Window.MODE_MINIMIZED
	)
	if background:
		return
	var dt := clampf(delta, 0.0, 0.32)
	var cue = (
		sound.BRIEFING if deploying and not launched else (sound.MENU if model.in_menu else sound.BATTLE)
	)
	var quiet: bool = not deploying and (model.modal != "" or (not model.in_menu and model.paused))
	sound.update(cue, quiet, dt)
	if deploying:
		if launched and deployment.advance(world, model, minf(dt, 0.2)):
			_land(true)
	elif model.in_menu:
		if hud.visible:
			var feedback = hud.get_node("Feedback")
			feedback._notices(Time.get_ticks_msec())
			if not feedback.queue:
				hud.hide()
	else:
		advance_battle(dt)
