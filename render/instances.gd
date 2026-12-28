## Reuses the authored MultiMesh nodes. Only transforms, tints and picking
## indices are dynamic. The sun pass reads the very same transform buffer.
extends RefCounted

var buffers: Dictionary = {}
var active: Array = []
var hits: Array = []


class Buffer:
	var mesh: MultiMesh
	var key: String
	var n := 0
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []

	func _init(m: MultiMesh, id: String):
		mesh = m
		key = id

	func add(pose: Transform3D, tint: Color):
		if n == transforms.size():
			transforms.append(pose)
			if mesh.use_colors:
				colors.append(tint)
		else:
			transforms[n] = pose
			if mesh.use_colors:
				colors[n] = tint
		n += 1

	func commit():
		if n > mesh.instance_count:
			mesh.instance_count = nearest_po2(n)
		for i in n:
			mesh.set_instance_transform(i, transforms[i])
			if mesh.use_colors:
				mesh.set_instance_color(i, colors[i])
		mesh.visible_instance_count = n


func _init(root):
	if root.has_node("Occluders"):
		root.get_node("Occluders").show()
	for item in root.get_node("Models").get_children():
		buffers[String(item.name)] = Buffer.new(item.multimesh, item.name)


func begin():
	for buf in active:
		buf.n = 0
	hits.clear()


func add(
	key: String,
	at: Vector3,
	yaw := 0.0,
	extent := 1.0,
	pitch := 0.0,
	roll := 0.0,
	tint := Color.WHITE,
	cell = null
):
	var buf: Buffer = buffers[key]
	if buf.n == 0 and buf not in active:
		active.append(buf)
	var basis := (
		Basis.from_euler(Vector3(pitch, yaw, roll), EULER_ORDER_YXZ)
		if pitch or roll
		else Basis(Vector3.UP, yaw)
	)
	var pose := Transform3D(basis * extent, at)
	buf.add(pose, tint)
	if cell != null:
		hits.append([cell, buf.mesh.mesh, pose])


func selectable(cell: int, key: String, at: Vector3, yaw := 0.0, extent := 1.0, pitch := 0.0):
	add(key, at, yaw, extent, pitch, 0, Color.WHITE, cell)


func commit():
	for k in range(active.size() - 1, -1, -1):
		active[k].commit()
		if not active[k].n:
			active.remove_at(k)
