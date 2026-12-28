## One authored QuadMesh instance buffer per blend/depth order. Camera-facing
## ribbons, flames and ground marks share this layer without spawning nodes.
extends MultiMeshInstance3D
# Unusually dense endless waves can outgrow the original WebGL budgets.
# Keep all stamps already submitted this frame, including their color and warp.
const MAX_STAMPS := 65536
var n := 0
var intensity := 1.0
var allocated := 0
@export var capacity := 1024
var right: Vector3
var up: Vector3
var eye: Vector3
static var palette := {}


func _ready():
	allocated = capacity
	multimesh.instance_count = allocated
	multimesh.visible_instance_count = 0


func begin(rig):
	intensity = 1.0
	right = rig.right
	up = rig.up
	eye = rig.eye
	n = 0


func finish():
	multimesh.visible_instance_count = n
	visible = n > 0


func stamp(p: Vector3, x: Vector3, y: Vector3, ink: int, alpha: float, mode := 0.0, warp := Vector3.ZERO):
	if alpha < 0.002 or n >= MAX_STAMPS:
		return
	if n == allocated:
		var storage = multimesh.buffer
		var stride := storage.size() / allocated
		allocated = mini(allocated * 2, MAX_STAMPS)
		multimesh.instance_count = allocated
		if stride > 0:
			storage.resize(stride * allocated)
			multimesh.buffer = storage
	if not palette.has(ink):
		palette[ink] = Color.hex((ink << 8) | 255)
	var tint: Color = palette[ink]
	tint.a = alpha * intensity
	multimesh.set_instance_transform(n, Transform3D(Basis(x, y, x.cross(y).normalized()), p))
	multimesh.set_instance_color(n, tint)
	multimesh.set_instance_custom_data(n, Color(warp.x, warp.y, warp.z, mode))
	n += 1


func sprite(p: Vector3, width: float, height: float, ink: int, alpha: float, mode := 1.0, angle := 0.0):
	var r := right
	var u := up
	if angle:
		r = right * cos(angle) + up * sin(angle)
		u = up * cos(angle) - right * sin(angle)
	stamp(p, r * width, u * height, ink, alpha, mode)


func glow(p: Vector3, diameter: float, ink: int, alpha := 1.0):
	stamp(p, right * diameter, up * diameter, ink, alpha, 1)


func flat(p: Vector3, width: float, depth: float, ink: int, alpha: float, mode := 0.0):
	stamp(p, Vector3.RIGHT * width, Vector3.BACK * depth, ink, alpha, mode)


func line(a: Vector3, b: Vector3, width: float, ink: int, alpha := 1.0):
	var delta := b - a
	var x := eye.cross(delta)
	if x.length_squared() < 1.0e-12:
		return
	stamp((a + b) * 0.5, x.normalized() * width, delta, ink, alpha)


func ring(
	p: Vector3, r: float, width: float, ink: int, alpha := 1.0, steps := 64, dashed := false, offset := 0.0
):
	if alpha <= 0.002 or width <= 0:
		return
	var sweep := TAU * (0.68 if dashed else 1.0) / steps
	var radius := r - width * 0.5
	for j in steps:
		var a := offset + TAU * j / steps
		var b := a + sweep
		var u := Vector3(sin(a), 0, cos(a))
		var v := Vector3(sin(b), 0, cos(b))
		var mid := (u + v) * 0.5
		stamp(p + mid * radius, (v - u) * radius, -mid * width, ink, alpha, 0, (u - v) * (width * 0.25))
