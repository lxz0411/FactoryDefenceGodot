## Compare native resources against channels read directly from Blender meshes.
## This runs without Node, Python, Blender or any intermediate mesh files.
extends SceneTree

const SOURCE := "res://pipeline/geometry_audit.json"
const MODEL_PATH := "res://assets/models/"
const AUDITED_PARTS := 213
const AUDITED_TRIANGLES := 231704

var errors := 0
var total_triangles := 0
var total_vertices := 0
var models := 0


func digest(channels: Array) -> String:
	var pigment: PackedColorArray = channels[Mesh.ARRAY_COLOR]
	var rgb := PackedByteArray()
	rgb.resize(pigment.size() * 3)
	for j in pigment.size():
		var color := pigment[j]
		rgb[3 * j] = color.r8
		rgb[3 * j + 1] = color.g8
		rgb[3 * j + 2] = color.b8
	var signature := HashingContext.new()
	signature.start(HashingContext.HASH_SHA256)
	signature.update(channels[Mesh.ARRAY_VERTEX].to_byte_array())
	signature.update(channels[Mesh.ARRAY_CUSTOM0].to_byte_array())
	signature.update(rgb)
	signature.update(channels[Mesh.ARRAY_INDEX].to_byte_array())
	return signature.finish().hex_encode()


func verify_mesh(key: String, record: Dictionary) -> String:
	var mesh := load(MODEL_PATH + key + ".res") as ArrayMesh
	if not mesh or mesh.get_surface_count() != 1:
		return "missing or wrong surface count"
	if mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
		return "non-triangle primitive"
	var channels := mesh.surface_get_arrays(0)
	var vertices: int = record.vertices
	var triangles: int = record.triangles
	if channels[Mesh.ARRAY_INDEX].size() != triangles * 3 or channels[Mesh.ARRAY_VERTEX].size() != vertices:
		return "triangle or vertex count mismatch"
	if (
		not channels[Mesh.ARRAY_CUSTOM0] is PackedFloat32Array
		or channels[Mesh.ARRAY_CUSTOM0].size() != 4 * vertices
	):
		return "missing full precision normals and emissivity"
	if digest(channels) != record.mesh_sha256:
		return "mesh data mismatch"
	for channel in record.max_delta:
		if record.max_delta[channel] > 0.000001:
			return "oracle drift: " + channel
	total_triangles += triangles
	total_vertices += vertices
	models += 1
	return ""


func _init():
	var audit = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	if not audit is Dictionary:
		push_error("Missing geometry audit")
		quit(1)
		return
	for key in audit:
		var issue := verify_mesh(key, audit[key])
		if issue:
			errors += 1
			push_error(key + " " + issue)
	var paths := DirAccess.get_files_at(MODEL_PATH)
	var supplied := 0
	for path in paths:
		if path.ends_with(".res"):
			supplied += 1
	if supplied != AUDITED_PARTS or models != AUDITED_PARTS or total_triangles != AUDITED_TRIANGLES:
		push_error("Mismatch between the project and the Blender asset inventory.")
		errors += 1
	print(
		"PASS" if errors == 0 else "FAIL",
		" geometry: ",
		models,
		" models, ",
		total_vertices,
		" vertices, ",
		total_triangles,
		" triangles, ",
		errors,
		" failures"
	)
	quit(1 if errors else 0)
