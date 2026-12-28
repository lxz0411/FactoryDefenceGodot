## The web graphics profiles use a reduced pixel budget on software renderers
## and in low mode. Keep the full meshes and native UI at every setting.
extends RefCounted

var high := true
var shadows := true
var software := false
var mist_ratio := 0.61
var steps := 18
var interval := 1.0 / 30.0


func _init(mode: String = "auto"):
	var adapter := ""
	if DisplayServer.get_name() != "headless":
		adapter = RenderingServer.get_video_adapter_name().to_lower()
	software = (
		"swiftshader" in adapter
		or "llvmpipe" in adapter
		or "software" in adapter
		or "basic render driver" in adapter
	)
	high = mode == "high" or (mode == "auto" and not software)
	shadows = mode != "low"
	steps = 18 if high else (12 if shadows else 9)
	mist_ratio = (0.43 if high else 0.32) if software else (0.61 if high else 0.39)
	interval = 0.119 if software else 1.0 / 30.0


func resolution_scale(pixels: Vector2) -> float:
	if not shadows:
		return 0.79
	var budget := 3650000.0 if high else 1160000.0
	return clampf(sqrt(budget / maxf(1, pixels.x * pixels.y)), 0.25, 1.0)
