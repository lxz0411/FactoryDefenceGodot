## One orthographic viewport supplies eleven 384x288 transparent cells. The
## scene uses the original ArrayMesh resources, with rotation envelopes fitted
## offline. Update once on open, and only request more frames during inspection.
extends SubViewport
var inspecting := ""
var angle := 0.0
var prior: Node3D


func display():
	clear_focus_model()
	render_target_update_mode = SubViewport.UPDATE_ONCE


func clear_focus_model():
	if prior:
		prior.rotation.y = 0.0
		render_target_update_mode = SubViewport.UPDATE_ONCE
	prior = null
	inspecting = ""
	angle = 0.0


func inspect(id: String):
	if inspecting == id:
		return
	clear_focus_model()
	if id:
		prior = $Models.get_node_or_null(id.capitalize())
		if prior:
			inspecting = id


func turn(delta: float):
	if not prior:
		return
	angle = fposmod(angle + delta * 0.83, TAU)
	prior.rotation.y = angle
	render_target_update_mode = SubViewport.UPDATE_ONCE
