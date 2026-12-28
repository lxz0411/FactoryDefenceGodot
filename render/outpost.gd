## The title is a separate perspective stage. All set dressing is in outpost.tscn.
extends Node3D

@onready var camera: Camera3D = $Camera
@onready var sky: ShaderMaterial = $Sky.material_override
@onready var haulers := [$Reactor/TenderA, $Reactor/TenderB]
@onready var embers := $Sparks.get_children()
var reduced := false
var clock := 0.0


func _ready():
	get_viewport().size_changed.connect(frame_camera)
	frame_camera()


func frame_camera():
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(1, size.y)
	var tall := aspect < 0.95
	var drift := 0.0 if reduced else sin(clock * 0.106)
	var distance := maxf(7.73, 6.681 / aspect) if tall else maxf(7.674, 10.22 / aspect)
	camera.position = Vector3(
		drift * 0.382, 2.47 + (0.0 if reduced else 0.058 * sin(0.126 * clock)), distance
	)
	camera.look_at(Vector3(0, 1.17, 0))
	var center := Vector2(0.50, 0.55) if tall else Vector2(0.703, 0.449)
	var height := 2.0 * 0.16 * tan(deg_to_rad(17.5))
	camera.set_frustum(height, (Vector2(0.5, 0.5) - center) * Vector2(aspect, 1.0) * height, 0.16, 52.0)
	sky.set_shader_parameter("screen", Vector3(center.x - drift * 0.006, center.y, aspect))


func _process(delta):
	if not visible or reduced:
		return
	clock += delta
	frame_camera()
	sky.set_shader_parameter("t", clock)
	$Reactor/Orb.rotation.y = -0.53 * clock - 0.41
	var height := 1.86 + 0.047 * sin(clock * 1.382)
	$Reactor/Orb.position.y = height
	$Lights/Halo.position.y = height
	$Lights/Streak.position.y = height
	$Reactor/Rotor.rotation.y = clock * 0.386
	$Garrison/Beacon/Turret.rotation.y = clock * 0.336 - 0.82
	for j in haulers.size():
		var a := clock * 0.241 - 1.32 + j * PI
		var unit: MeshInstance3D = haulers[j]
		unit.position = Vector3(
			sin(a) * 1.91, 1.383 + 0.216 * sin(a * 2.47 + j) + 0.056 * sin(1.952 * clock), cos(a) * 1.74
		)
		unit.rotation = Vector3(0.04 * cos(a), a + PI * 0.5, 0.092 * sin(2.3 * a))
	$Lights/Halo.set_instance_shader_parameter("intensity", 0.58 + 0.064 * sin(clock * 2.0))
	for ember in embers:
		var drift: Vector4 = ember.get_meta("drift")
		var k := fposmod(clock * (0.047 + 0.11 * drift.z) + drift.w, 1.0)
		ember.position = Vector3(
			drift.x + 0.36 * k + 0.072 * sin(17 * drift.w + clock), k * 2.74 - 0.16, drift.y
		)
		ember.set_instance_shader_parameter(
			"intensity", sin(PI * k) * (0.55 + 0.38 * sin(7 * drift.w + clock * 4.0))
		)
