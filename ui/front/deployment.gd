## The loadout is private to this screen until the player launches.
extends Control
signal action(command: String)
const D := preload("res://sim/catalog.gd")
const Lesson := preload("res://sim/lesson.gd")
var mode: String
var sockets := {}
var locked := {}
var kit: Dictionary:
	get:
		var result := {}
		for group in sockets:
			result[group] = sockets[group].filter(func(id): return id != "")
		return result
var required: Array
var reduced := false
var interactive := false
var elapsed := 0.0
var destination := {}
@onready var tablet = $Tablet
var cards: Array:
	get:
		return tablet.cards


func _ready():
	resized.connect(_layout)
	_layout()


func _layout():
	var vertical := size.aspect() < 0.88
	var sheet = $Portrait if vertical else $Tablet
	var changed = sheet != tablet
	var shown = tablet.visible
	tablet = sheet
	$Tablet.visible = not vertical and shown
	$Portrait.visible = vertical and shown
	if vertical:
		tablet.size.y = clampf(624 * 0.95 / (size.aspect() * 0.96), 948, 1220)
		tablet.pivot_offset = tablet.size * 0.5
		tablet.scale = Vector2.ONE * minf(size.x * 0.96 / 624.0, size.y * 0.95 / tablet.size.y)
	else:
		tablet.scale = Vector2.ONE * minf(size.x * 0.944 / 1360.0, size.y * 0.942 / 842.0)
	tablet.position = (size - tablet.size) * 0.5
	$Entry/Dissolve.scale = tablet.scale * tablet.size / $Entry/Dissolve.size
	if changed and interactive:
		_describe("")
		_refresh()


func _process(dt):
	if visible and interactive and not reduced:
		$Armory.turn(dt)
		tablet.get_node("Footer/Launch").modulate = (
			Color(1.23, 1.23, 1.23) if tablet.get_node("Footer/Launch").is_hovered() else Color.WHITE
		)


func open(stage: String, profile):
	mode = stage
	locked.clear()
	for key in D.BLUEPRINTS:
		var id = D.BLUEPRINTS[key]
		if not profile.owns(id):
			locked[id] = "击败「%s」的%s，获得%s的蓝图。" % [
				D.data.stages[key].name, D.bugs[D.data.stages[key].boss].name, D.types[id].name
			]
	var info = D.data.stages[mode]
	var metal = info.metal if info.metal != null else Lesson.intake()
	required = info.required
	sockets = profile.kit_for(mode)
	for group in sockets:
		var count = D.rules.towerSlots if group == "towers" else D.rules.tacticSlots
		while sockets[group].size() < count:
			sockets[group].append("")
	$Armory.display()
	$Shade.material.set_shader_parameter("motion", not reduced)
	for page in [$Tablet, $Portrait]:
		page.present(stage, metal, reduced, $Armory.get_texture())
	interactive = true
	tablet.show()
	_layout()
	_describe("")
	_refresh()


func _refresh():
	tablet.refresh(sockets, required, locked)


func _describe(id):
	if interactive:
		$Armory.inspect(id if not reduced else "")
		tablet.describe(id, locked.get(id, ""))


func _toggle(key):
	if not interactive or key == "":
		return
	var tower = key in D.towers
	var list = sockets.towers if tower else sockets.tactics
	_describe(key)
	if key in required or locked.has(key):
		return
	if key in list:
		list[list.find(key)] = ""
	elif "" in list:
		list[list.find("")] = key
	else:
		tablet.get_node("Kit/Hint").text = ("防御火力" if tower else "战术设施") + "已选满，请先从下方槽位撤下一项。"
		tablet.get_node("Kit/Hint").self_modulate = Color("ffd170")
	_refresh()


func _on_action(command):
	if interactive or command == "skipEntry":
		action.emit(command)


func set_destination(world):
	destination = world.rig.pose()


func launch(world, g):
	elapsed = 0.0
	$Armory.clear_focus_model()
	set_destination(world)
	$Entry.show()
	$Backdrop.show()
	$Clouds.show()
	$Entry/Guide/Stage.text = D.data.stages[g.mode].name
	$Clouds.material.set_shader_parameter("dunes", g.desert)
	$Clouds.material.set_shader_parameter("polar", g.polar)
	_animate(0.0)


func _animate(t: float):
	$Clouds.visible = t < 3.28
	$Clouds.material.set_shader_parameter("t", t)
	$Entry/Guide.modulate.a = smoothstep(0.48, 0.92, t) * (1 - smoothstep(2.38, 3.24, t))
	$Entry/Skip.modulate.a = smoothstep(0.04, 0.85, t)
	$Shade.modulate.a = 1 - smoothstep(0.0, 0.51, t)
	tablet.visible = t < 0.73
	$Backdrop.visible = t < 0.73
	$Entry/Dissolve.visible = t < 0.73
	if t < 0.73:
		$Entry/Dissolve.material.set_shader_parameter("phase", t / 0.73)
		$Entry/Dissolve/Debris.material.set_shader_parameter("phase", t / 0.73)


func advance(world, m, delta) -> bool:
	elapsed += delta
	if elapsed >= 3.9:
		return true
	var rig = world.rig
	var p := smoothstep(0.48, 3.86, elapsed)
	var drift := 1 - p
	rig.zoom = destination.zoom * exp(-1.51 * drift)
	rig.pitch = lerpf(1.5, destination.pitch, p)
	rig.yaw = destination.yaw - 0.41 * drift
	rig.pan_to(destination.focus - Vector2(3.5, 5.3) * drift)
	if elapsed > 0.64:
		var state = m.world_state(0)
		state.paths = false
		world.render(m.game, delta, state)
	_animate(elapsed)
	return false


func land(world):
	if destination:
		world.rig.restore(destination)
	destination = {}
	$Shade.modulate.a = 1
	$Entry.hide()
	$Backdrop.hide()
	$Clouds.hide()
	tablet.show()
