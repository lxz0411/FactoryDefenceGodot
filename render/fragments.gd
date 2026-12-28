## Pre-authored prisms for spall and cylinders for rounds and spent brass.
extends MultiMeshInstance3D
@export var capacity := 1024
var n := 0


func _ready():
	multimesh.instance_count = capacity
	multimesh.visible_instance_count = 0


func begin(_rig):
	n = 0


func emit(p: Vector3, axis: Vector3, size: Vector3, spin: float, ink: int, heat: float):
	if n >= capacity or size.y < .0001:
		return
	var y := axis.normalized()
	var helper := Vector3.RIGHT if absf(y.y) > .95 else Vector3.UP
	var x := helper.cross(y).normalized().rotated(y, spin)
	var z := x.cross(y)
	var frame := Basis(x * size.x, y * size.y, z * size.z)
	multimesh.set_instance_transform(n, Transform3D(frame, p))
	multimesh.set_instance_color(n, Color.hex((ink << 8) | 255))
	multimesh.set_instance_custom_data(n, Color(heat, 0., 0., 0.))
	n += 1


func finish():
	multimesh.visible_instance_count = n
	visible = n > 0
