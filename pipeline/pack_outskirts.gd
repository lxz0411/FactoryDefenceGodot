## Offline placement pass. Run with --headless --script pipeline/pack_outskirts.gd
## after rebuilding the rock library. All three sets are baked into one scene.
extends SceneTree
const Shadows := preload("res://pipeline/outskirts_shadows.gd")
const MAT := "res://render/materials/outskirts.tres"
const DEST := "res://scenes/world/outskirts.tscn"
var rng := RandomNumberGenerator.new()
var groups := {}
var models := {}
var shapes := PackedStringArray()
var nodes := PackedStringArray()
var shadow
var tris := 0


func _init():
	nodes.append('[node name="Outskirts" type="Node3D"]')
	landscape("Pass", Rect2(-4.5, -14.5, 9, 17), false, 712)
	landscape("Basin", Rect2(-18.5, -18.5, 37, 37), false, 7043)
	landscape("Dunes", Rect2(-21.5, -21.5, 43, 43), true, 2088)
	var file = FileAccess.open(DEST, FileAccess.WRITE)
	if not file:
		push_error("Could not write " + DEST)
		quit(1)
		return
	file.store_line("[gd_scene format=3]\n")
	file.store_line('[ext_resource type="Material" path="%s" id="surface"]' % MAT)
	for key in models:
		file.store_line(
			(
				'[ext_resource type="ArrayMesh" path="%s" id="%s"]'
				% [models[key].resource_path, key.replace("-", "_")]
			)
		)
	file.store_line("\n" + "\n\n".join(shapes))
	file.store_line("\n" + "\n\n".join(nodes))
	file.close()
	print("PASS baked three editable landscapes")
	quit()


func landscape(title: String, field: Rect2, desert: bool, world_seed: int):
	var ridge := "dune-ridge" if desert else "ridge"
	var litter := "dune-sand" if desert else "debris"
	groups.clear()
	shadow = Shadows.new()
	tris = 0
	rng.seed = world_seed
	# A few discontinuous rock shelves. Keep the first stretch of ground
	# beyond the painted boundary open so no scenery obscures the last tile.
	for normal in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		var step: Vector2 = normal.orthogonal()
		var length: float = absf(step.dot(field.size))
		var origin: Vector2 = field.get_center() + normal * field.size * .5
		var along := -length * .5 - rng.randf_range(3.0, 8.0)
		while along < length * .5 + 6.0:
			var spread := rng.randf_range(1.0, 2.15)
			var away := rng.randf_range(2.9, 8.4)
			var flow := step.rotated(rng.randf_range(-.72, .72))
			var anchor: Vector2 = origin + step * along + normal * away
			for j in rng.randi_range(5, 12):
				var t := rng.randf_range(-1.0, 1.0)
				var p: Vector2 = anchor + flow * t * spread * 1.9 + flow.orthogonal() * rng.randfn(0, .63)
				var size := spread * (1.04 - absf(t) * .74) * rng.randf_range(.75, 1.7)
				var slope := rng.randf_range(.59, 1.11) if desert else rng.randf_range(.78, 1.38)
				stamp(
					ridge,
					field,
					p,
					Vector3(size, size * slope, size * rng.randf_range(.65, 1.04)),
					-.06 * size
				)
			along += rng.randf_range(4.0, 10.8)
	# Chips and gravel form a finer band along the cut bank.
	for j in int(field.size.x + field.size.y) * 5 + 45:
		var normal := (
			[Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT][rng.randi_range(0, 3)] as Vector2
		)
		var step := normal.orthogonal()
		var side := absf(step.dot(field.size)) * .5 + 7.0
		var origin := field.get_center() + normal * field.size * .5
		var p := origin + step * rng.randf_range(-side, side) + normal * rng.randf_range(.4, 10.4)
		if j % 3 == 0:
			var scale := rng.randf_range(.14, .58)
			stamp(ridge, field, p, Vector3.ONE * scale, -.05 * scale)
		else:
			var scale := rng.randf_range(.55, 1.32)
			stamp(litter, field, p, Vector3.ONE * scale, 0)
	nodes.append('[node name="%s" type="Node3D" parent="."]\nvisible = %s' % [title, str(title == "Basin")])
	for key in groups:
		# Serialize rows explicitly: dummy rendering drivers do not retain
		# MultiMesh GPU buffers. No editor or GPU is needed to rebuild.
		var data := PackedStringArray()
		for xf in groups[key]:
			for row in 3:
				for column in 3:
					data.append("%.6f" % xf.basis[column][row])
				data.append("%.6f" % xf.origin[row])
		var id := title + "_" + str(key).replace("-", "m")
		var mesh_name: String = key.get_slice("_", 0).replace("-", "_")
		shapes.append(
			"\n".join(
				[
					'[sub_resource type="MultiMesh" id="%s"]' % id,
					"transform_format = 1",
					"instance_count = %d" % groups[key].size(),
					'mesh = ExtResource("%s")' % mesh_name,
					"buffer = PackedFloat32Array(%s)" % ", ".join(data)
				]
			)
		)
		nodes.append(
			"\n".join(
				[
					'[node name="%s" type="MultiMeshInstance3D" parent="%s"]' % [key, title],
					"cast_shadow = 0",
					'material_override = ExtResource("surface")',
					'multimesh = SubResource("%s")' % id
				]
			)
		)
	var saved: int = shadow.store(title)
	if saved != OK:
		push_error("Shadow bake failed for " + title)
		quit(1)
		return
	print(title, " | batches ", groups.size(), " | triangles ", tris)


func stamp(prefix: String, field: Rect2, p: Vector2, size: Vector3, y: float):
	var key := prefix + str(rng.randi_range(0, 5))
	if not models.has(key):
		models[key] = load("res://assets/models/" + key + ".res")
	var mesh: ArrayMesh = models[key]
	var basis := Basis(Vector3.UP, rng.randf_range(0, TAU)) * Basis.from_scale(size)
	var xform := Transform3D(basis, Vector3(p.x, y, p.y))
	var bounds := xform * mesh.get_aabb()
	var footprint := Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)
	if footprint.intersects(field.grow(maxf(.32, bounds.end.y * 1.75))):
		return
	shadow.stamp(mesh, xform)
	# Region batches cull independently, including when the camera is
	# entirely over the playable interior.
	key += "_%d_%d" % [floori(p.x / 18.0), floori(p.y / 18.0)]
	if not groups.has(key):
		groups[key] = []
	groups[key].append(xform)
	tris += int(mesh.surface_get_array_index_len(0) / 3.)
