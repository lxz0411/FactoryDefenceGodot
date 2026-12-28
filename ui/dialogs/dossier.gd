## The specimen turntable owns an independent world and only requests a new
## frame on motion. Each model's centered rotation envelope is set in the scene.
extends Control
const D := preload("res://sim/catalog.gd")
const Read := preload("res://ui/readout.gd")
@onready var display = $Bay/Display/Stage
@onready var eye = $Bay/Display/Stage/Eye
@onready var models = $Bay/Display/Stage/Models
var angle := -0.57
var resting := 0.0
var drag := {}
var reduced := false
var interval := 0.0
var species := ""


func _ready():
	visibility_changed.connect(_visibility)
	$Bay.resized.connect(_render)
	_visibility()


func _visibility():
	drag = {}
	set_process(is_visible_in_tree())
	if is_visible_in_tree():
		_render()


func present(type: String, reference: bool, preferences):
	species = type
	reduced = preferences.reduced
	var stats = D.bugs[type]
	for model in models.get_children():
		model.visible = model.get_meta("species") == type
	$Bay/Type.text = D.data.ranks[type]
	$Bay/Index.text = "%02d / %02d" % [D.bugs.keys().find(type) + 1, D.bugs.size()]
	$Facts/Name.text = stats.name
	$Facts/HP.text = str(stats.hp)
	$Facts/Base.visible = reference
	$Facts/HP.visible = reference
	$Facts/Notes.text = stats.desc
	$Facts/Speed.text = "移速  %s  格/秒" % Read.number(stats.speed)
	$Facts/Damage.text = "突破伤害  %d" % stats.hit
	for key in ["physical", "magic"]:
		var rank = D.data.resistance.find(stats[key])
		var cell = $Facts.get_node(key.capitalize())
		cell.get_node("Empty").visible = rank == 0
		cell.get_node("Value").text = "%d 级" % rank
		for i in 3:
			cell.get_node("Guard" + str(i)).visible = i < rank
	angle = -0.57
	resting = 0.45
	interval = 0
	drag = {}
	_render()


func _render():
	if not is_node_ready() or not is_visible_in_tree():
		return
	eye.position = Vector3(sin(angle) * 6, 3.28, cos(angle) * 6)
	eye.look_at(Vector3.ZERO)
	eye.size = maxf(2.0, 2.96 * $Bay.size.y / maxf(1, $Bay.size.x))
	display.render_target_update_mode = SubViewport.UPDATE_ONCE


func _orbit(e):
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		drag = {"from": e.position.x, "angle": angle} if e.pressed else {}
		$Bay.mouse_default_cursor_shape = Control.CURSOR_DRAG if drag else Control.CURSOR_CAN_DROP
	elif e is InputEventMouseMotion and drag:
		angle = drag.angle - (e.position.x - drag.from) * 5 / maxf(1, $Bay.size.x)
		resting = 3.0
		_render()


func _process(delta):
	if reduced or drag:
		return
	if resting > 0:
		resting -= delta
		return
	interval += delta
	if interval >= 0.032:
		angle += minf(interval, 0.06) * 0.34
		interval = 0
		_render()
