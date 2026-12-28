## Offline directional projection of the actual outcrop triangles. The upper
## layer's live shadow map only covers the part of the board where units move.
extends RefCounted
const RESOLUTION := 2048
const SCALE := RESOLUTION / 80.0
const LIGHT := Vector2(.82, -.10) / 1.08
var image := Image.create(RESOLUTION, RESOLUTION, false, Image.FORMAT_R8)
var arrays := {}


func stamp(mesh: ArrayMesh, transform: Transform3D):
	if not arrays.has(mesh):
		arrays[mesh] = mesh.surface_get_arrays(0)
	var surface: Array = arrays[mesh]
	var positions: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
	var uv := PackedVector2Array()
	uv.resize(positions.size())
	for i in uv.size():
		var vertex := transform * positions[i]
		uv[i] = (
			(Vector2(vertex.x, vertex.z) + LIGHT * maxf(0, vertex.y)) * SCALE
			+ Vector2.ONE * (RESOLUTION * .5)
		)
	for j in range(0, indices.size(), 3):
		_triangle(uv[indices[j]], uv[indices[j + 1]], uv[indices[j + 2]])


func _triangle(a: Vector2, b: Vector2, c: Vector2):
	if a.y > b.y:
		var tmp := a
		a = b
		b = tmp
	if b.y > c.y:
		var tmp := b
		b = c
		c = tmp
	if a.y > b.y:
		var tmp := a
		a = b
		b = tmp
	if c.y - a.y < .0001:
		return
	var stretch := (c.x - a.x) / (c.y - a.y)
	for y in range(maxi(0, ceili(a.y - .5)), mini(RESOLUTION, ceili(c.y - .5))):
		var scan := y + .5
		var p := a if scan < b.y else b
		var q := b if scan < b.y else c
		if q.y == p.y:
			continue
		var x0 := a.x + stretch * (scan - a.y)
		var x1 := p.x + (q.x - p.x) * (scan - p.y) / (q.y - p.y)
		for x in range(maxi(0, ceili(minf(x0, x1) - .5)), mini(RESOLUTION, ceili(maxf(x0, x1) - .5))):
			image.set_pixel(x, y, Color.WHITE)


func store(title: String) -> Error:
	image.generate_mipmaps()
	var shadow := ImageTexture.create_from_image(image)
	return ResourceSaver.save(
		shadow, "res://assets/data/shadow_" + title.to_lower() + ".res", ResourceSaver.FLAG_COMPRESS
	)
