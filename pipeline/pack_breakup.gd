## Offline pass over the original Blender meshes. No runtime mesh readback.
## One RGBAH texel per vertex stores the rigid part's local hinge and size.
## godot --headless --path . --script pipeline/pack_breakup.gd
extends SceneTree
const OUTPUT := "res://assets/data/breakup.res"
const WIDTH := 512


func root(parent: PackedInt32Array, i: int) -> int:
	while i != parent[i]:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


func parts(mesh: ArrayMesh, atlas: Image, offset: int) -> int:
	var data := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var faces: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	# Split normals and paint seams duplicate vertices. Weld only within a
	# model and never across the moving mount, its base or skill modules.
	var parent := PackedInt32Array()
	var corners := {}
	for p in verts:
		var key := Vector3i((p * 100000.).round())
		if not corners.has(key):
			corners[key] = parent.size()
		parent.append(corners[key])
	for j in range(0, faces.size(), 3):
		var a := root(parent, faces[j])
		parent[root(parent, faces[j + 1])] = a
		parent[root(parent, faces[j + 2])] = a
	var bounds := {}
	for i in verts.size():
		var part := root(parent, i)
		bounds[part] = bounds.get(part, AABB(verts[i], Vector3.ZERO)).expand(verts[i])
	for i in verts.size():
		var box: AABB = bounds[root(parent, i)]
		var c := box.get_center()
		var index := offset + i
		atlas.set_pixel(index % WIDTH, floori(float(index) / WIDTH), Color(c.x, c.y, c.z, box.size.length()))
	return bounds.size()


func _init():
	var meshes := {}
	for scene in ["facilities", "machinery"]:
		var branch = load("res://scenes/world/" + scene + ".tscn").instantiate()
		for n in branch.get_node("Models").get_children():
			var key := String(n.name)
			if key.begins_with("wreck-") or key in ["charge", "matrixSocket", "medic"]:
				continue
			meshes[key] = n.multimesh.mesh
		branch.free()
	var keys := meshes.keys()
	keys.sort()
	var offsets := {}
	var count := 0
	for key in keys:
		offsets[key] = count
		count += meshes[key].surface_get_array_len(0)
	var atlas := Image.create(WIDTH, ceili(float(count) / WIDTH), false, Image.FORMAT_RGBAH)
	var total := 0
	for key in keys:
		var groups := parts(meshes[key], atlas, offsets[key])
		print(key, " ", groups)
		total += groups
	var texture := ImageTexture.create_from_image(atlas)
	texture.set_meta("offsets", offsets)
	var result := ResourceSaver.save(texture, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	print("Breakup: ", keys.size(), " models, ", count, " vertices, ", total, " components")
	quit(result)
