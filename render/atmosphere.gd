## The density field is evaluated on the GPU at 10 texels per cell. Shadow,
## exploration and volume passes update independently of the display clock.
extends Node3D

const D := preload("res://sim/catalog.gd")
const Shelf := preload("res://sim/ice_shelf.gd")
# Plain non-playable cells around the same survey. Extra space allows
# the blur kernel and the lit perimeter to fade before the texture ends.
const PADDING := 12
const SAMPLES_PER_TILE := 10
const Quality := preload("res://render/quality.gd")
const SOLID := preload("res://render/materials/solid.tres")
const OUTSKIRTS := preload("res://render/materials/outskirts.tres")
const GHOST := preload("res://render/materials/hologram.tres")
const METAL := preload("res://render/materials/pipe_metal.tres")
const FLOOR_MAT := preload("res://render/materials/bedrock.tres")
const GLASS := preload("res://render/materials/glass.tres")
const OUTER_SHADOWS := {
	"pass": preload("res://assets/data/shadow_pass.res"),
	"basin": preload("res://assets/data/shadow_basin.res"),
	"dunes": preload("res://assets/data/shadow_dunes.res")
}
const SKY := Vector3(-0.82, 1.08, 0.1)
@onready var ground: ShaderMaterial = $Ground.material_override
@onready var mist: ShaderMaterial = $Volume/Field.material
@onready var wind: ShaderMaterial = $Wind.material_override
var cells: ImageTexture
var perimeter: ImageTexture
var ice_mask: ImageTexture
var coast: Image
var ice_revision := -1
var graphics := Quality.new()
var reduced := false
var previous_eye := -1
var last_time := -1.0
var vision := -1
var layer := false
var grid := -1.0
var dirty := false


func _ready():
	visibility_changed.connect(_update_capture)
	$Shadow/Sun.position = SKY.normalized() * 46
	$Shadow/Sun.look_at(Vector3.ZERO)
	for mat in [ground, $Shelf.material_override, SOLID, GHOST, OUTSKIRTS, wind, mist, FLOOR_MAT, GLASS]:
		mat.set_shader_parameter("survey", $Survey.get_texture())
	for mat in [ground, $Shelf.material_override, SOLID, GHOST]:
		mat.set_shader_parameter("sun_depth", $Shadow.get_texture())
	for mat in [FLOOR_MAT, GLASS]:
		mat.set_shader_parameter("upper", $Surface.get_texture())
	for child in [$LowMist, $HighMist]:
		child.material_override.set_shader_parameter("volume", $Volume.get_texture())
	$LowMist.material_override.render_priority = 5
	$HighMist.material_override.render_priority = 6
	wind.render_priority = 1


# A SubViewport set to UPDATE_ALWAYS keeps rendering even under a hidden
# Node3D parent. Capture the upper layer only while looking through the deck.
func _update_capture():
	$Surface.render_target_update_mode = (
		SubViewport.UPDATE_ALWAYS if layer and is_visible_in_tree() else SubViewport.UPDATE_DISABLED
	)


func reset(g, prefs):
	vision = -1
	previous_eye = -1
	var bounds: Rect2 = g.field_bounds
	var perimeter_rect := Vector4(bounds.position.x, bounds.position.y, bounds.end.x, bounds.end.y)
	$Ground.visible = not g.polar
	$Shelf.visible = g.polar
	ground = $Shelf.material_override if g.polar else $Ground.material_override
	grid = -1.
	if g.polar:
		_init_shelf(g)
	mist.set_shader_parameter("marine", g.polar)
	for band in [$LowMist, $HighMist]:
		band.material_override.set_shader_parameter("marine", g.polar)
	$LowMist.position.y = .38 if g.polar else .62
	$HighMist.position.y = 1.12 if g.polar else 1.964
	$Outskirts/Pass.visible = g.teaching
	$Outskirts/Basin.visible = not g.teaching and not g.desert and not g.polar
	$Outskirts/Dunes.visible = g.desert
	var landscape := "pass" if g.teaching else ("dunes" if g.desert else "basin")
	$Ground.material_override.set_shader_parameter("scenery_shadow", OUTER_SHADOWS[landscape])
	for mat in [$Ground.material_override, $LowMist.material_override, $HighMist.material_override]:
		mat.set_shader_parameter("desert", float(g.desert))
	for mat in [
		ground,
		OUTSKIRTS,
		mist,
		wind,
		$LowMist.material_override,
		$HighMist.material_override,
		FLOOR_MAT,
		GLASS
	]:
		mat.set_shader_parameter("board_rect", perimeter_rect)
	quality(prefs)


func quality(prefs):
	graphics = Quality.new(prefs.get("quality", "auto"))
	$Shadow.size = Vector2i.ONE * (1536 if graphics.software or graphics.handheld else 3072)
	if graphics.handheld:
		$Surface.msaa_3d = Viewport.MSAA_DISABLED
	reduced = prefs.get("reduced", false)
	for mat in [ground, $Shelf.material_override, SOLID, GHOST]:
		mat.set_shader_parameter("shadowOn", float(graphics.shadows))
	$ContactShadows.visible = graphics.high
	$"../Effects/Breakup".shadows(graphics.shadows)
	mist.set_shader_parameter("samples", graphics.steps)
	previous_eye = -1
	dirty = true


## The camera sees more ground than the simulation can address. Put this
## padding in the ordinary visibility grid so the falloff, noise and volume
## shaders have no map boundary to handle. Only the real board holds objects.
static func survey_cells(g) -> Image:
	var pad := PADDING
	for b in g.buildings.values():
		if b.type == "beacon" and b.has("legacyRange"):
			pad = maxi(pad, clampi(ceili(D.reach(b)) + 5, PADDING, D.GRID))
	var side := D.GRID + 2 * pad
	var center := D.DUNE_R + pad
	var pixels := PackedByteArray()
	pixels.resize(side * side * 4)
	for i in g.seen.size():
		if not g.seen[i]:
			continue
		var j: int = ((D.zs[i] + center) * side + D.xs[i] + center) * 4
		pixels[j] = 255
		var kind = g.terrain[i]
		if kind in ["ridge", "ruins", "nest", "cache"] or kind in D.ORE:
			pixels[j + 1] = 255
		if kind == "pool":
			pixels[j + 2] = 255
		if g.buildings.has(i):
			pixels[j + 3] = 255
		elif kind == "ruins" and not g.desert and not g.polar:
			pixels[j + 3] = 128
	for b in g.buildings.values():
		if b.type != "beacon" or not D.standing(b) or not g.seen[b.i]:
			continue
		var r := D.reach(b)
		var n := mini(pad - 3, floori(r))
		var x := D.xs[b.i]
		var z := D.zs[b.i]
		for dz in range(-n, n + 1):
			for dx in range(-n, n + 1):
				if dx * dx + dz * dz <= r * r:
					pixels[((z + dz + center) * side + x + dx + center) * 4] = 255
	return Image.create_from_data(side, side, false, Image.FORMAT_RGBA8, pixels)


## Distance from the nearest visible cell for the illuminated mist rim.
static func mist_rim(im: Image) -> Image:
	var side := im.get_width()
	var cells_data := im.get_data()
	var rim := PackedByteArray()
	rim.resize(side * side)
	var queue := PackedInt32Array()
	var neighbors := [-1, 1, -side, side]
	for j in range(side, side * (side - 1)):
		if not cells_data[j * 4]:
			continue
		for offset in neighbors:
			if not cells_data[(j + offset) * 4]:
				rim[j] = 255
				queue.append(j)
				break
	var index := 0
	while index < queue.size():
		var j := queue[index]
		index += 1
		if rim[j] <= 54:
			continue
		for offset in neighbors:
			var n: int = j + offset
			if n < 0 or n >= rim.size() or rim[n] or cells_data[n * 4]:
				continue
			rim[n] = rim[j] - 54
			queue.append(n)
	return Image.create_from_data(side, side, false, Image.FORMAT_R8, rim)


## Natural depth uses a single distance transform when the map loads.
## Only coverage and deadlines are uploaded again as the ice changes.
func _init_shelf(g):
	var whirlpools := []
	for n in g.nests:
		if g.terrain[n.i] == "whirlpool":
			whirlpools.append(n)
	var a = whirlpools[0]
	var b = whirlpools[1]
	ground.set_shader_parameter("gates", Vector4(a.x, a.z, b.x, b.z))
	ground.set_shader_parameter("thaw_length", D.rules.iceMelt)
	ground.set_shader_parameter("freeze_radius_sq", float(Shelf.FREEZE_RADIUS_SQ))
	coast = Image.create(D.GRID, D.GRID, false, Image.FORMAT_RGBAF)
	var depth := PackedInt32Array()
	depth.resize(D.MAX_TILES)
	depth.fill(-1)
	var q := PackedInt32Array()
	for i in D.MAX_TILES:
		if g.terrain[i] not in ["water", "whirlpool"]:
			q.append(i)
			depth[i] = 0
	var head := 0
	while head < q.size():
		var i := q[head]
		head += 1
		for j in D.near[i]:
			if depth[j] < 0:
				depth[j] = depth[i] + 1
				q.append(j)
	for i in D.MAX_TILES:
		coast.set_pixel(D.xs[i] + D.DUNE_R, D.zs[i] + D.DUNE_R, Color(float(depth[i] > 0), 0, 0, depth[i]))
	ice_revision = -1
	ice_mask = ImageTexture.create_from_image(coast)
	ground.set_shader_parameter("coast", ice_mask)


func _upload_ice(g):
	ice_revision = g.ice_revision
	var board := coast.duplicate() as Image
	for i in g.ice:
		board.set_pixel(D.xs[i] + D.DUNE_R, D.zs[i] + D.DUNE_R, Color(1, 1, g.ice[i], 0))
	ice_mask.update(board)


func refresh(g):
	if g.polar and g.ice_revision != ice_revision:
		_upload_ice(g)
	var im := survey_cells(g)
	var resized: bool = not cells or cells.get_width() != im.get_width()
	if resized:
		cells = ImageTexture.create_from_image(im)
		$Survey.size = im.get_size() * SAMPLES_PER_TILE
		$Survey/Field.material.set_shader_parameter("cells", cells)
	else:
		cells.update(im)
	$Survey.render_target_update_mode = SubViewport.UPDATE_ONCE
	if resized or vision != g.vision_revision:
		var mask := mist_rim(im)
		if resized or not perimeter:
			perimeter = ImageTexture.create_from_image(mask)
			mist.set_shader_parameter("perimeter", perimeter)
		else:
			perimeter.update(mask)
		vision = g.vision_revision
		previous_eye = -1
	dirty = true


func render(rig, g, t: float, ui: Dictionary):
	var under: bool = ui.get("underground", false)
	if layer != under or rig.cull_mask != (4 if under else 1):
		layer = under
		rig.cull_mask = 4 if under else 1
		_update_capture()
		get_node("../Subsurface").visible = under
		previous_eye = -1
	if dirty and graphics.shadows:
		$Shadow.render_target_update_mode = SubViewport.UPDATE_ONCE
	dirty = false
	var strength := 1.91 if ui.get("tool") else (1.0 if ui.get("grid", true) else 0.0)
	if grid != strength:
		ground.set_shader_parameter("gridStrength", strength)
		grid = strength
	for material in [ground, SOLID, GHOST, wind, METAL]:
		material.set_shader_parameter("tm", t)
	if g.polar:
		ground.set_shader_parameter("battle_seconds", g.time)
		var tile = ui.get("hover")
		var preview := Vector2(-100, -100)
		if ui.get("tool") == "cryo" and tile != null and g.seen[tile] and not ui.get("preview", {}).get("error"):
			preview = Vector2(D.xs[tile], D.zs[tile])
		ground.set_shader_parameter("preview_tile", preview)
		if reduced:
			ground.set_shader_parameter("tm", 0.)
	$Wind.visible = g.desert and not under and not reduced and fmod(t + 3, 16) < 10
	var moved: bool = previous_eye != rig.revision
	if moved:
		for material in [ground, SOLID, GHOST, OUTSKIRTS, mist, FLOOR_MAT, METAL]:
			material.set_shader_parameter("eye", rig.eye)
		var resolution := Vector2(get_window().size)
		resolution *= graphics.resolution_scale(resolution)
		if under:
			$Surface.size = Vector2i(resolution.max(Vector2(2, 2)))
			$Surface/Capture.transform = rig.transform
			$Surface/Capture.size = rig.size
		$Volume.size = Vector2i((resolution * graphics.mist_ratio).ceil().max(Vector2(2, 2)))
		var across: Vector2 = rig.displacement(Vector2(rig.screen.x, 0))
		var down: Vector2 = rig.displacement(Vector2(0, rig.screen.y))
		mist.set_shader_parameter("center", rig.focus)
		mist.set_shader_parameter("across", across)
		mist.set_shader_parameter("down", down)
		previous_eye = rig.revision
	var clock := 0.0 if reduced else t
	if moved or absf(clock - last_time) >= graphics.interval - 0.00001:
		last_time = clock
		mist.set_shader_parameter("wind", clock)
		$Volume.render_target_update_mode = SubViewport.UPDATE_ONCE
