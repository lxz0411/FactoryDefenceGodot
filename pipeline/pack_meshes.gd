## Offline conversion. Use godot --headless --path . --script pipeline/pack_meshes.gd
extends SceneTree

const SOURCE := "res://pipeline/tmp/"
const TARGET := "res://assets/models/"


func _init() -> void:
	var audit = JSON.parse_string(FileAccess.get_file_as_string("res://pipeline/geometry_audit.json"))
	DirAccess.make_dir_recursive_absolute(TARGET)
	var triangles := 0
	var error := 0.0
	for key in audit:
		var stream := FileAccess.open(SOURCE + key + ".meshbin", FileAccess.READ)
		var n := stream.get_32()
		var m := stream.get_32()
		var positions := stream.get_buffer(n * 12).to_vector3_array()
		var normals := stream.get_buffer(n * 12).to_vector3_array()
		var colors := stream.get_buffer(n * 12).to_vector3_array()
		var energy := stream.get_buffer(n * 4).to_float32_array()
		var indices := stream.get_buffer(m * 4).to_int32_array()
		var surface := []
		surface.resize(Mesh.ARRAY_MAX)
		# USER0 retains original normal and signed emissivity. Packed Godot
		# normals remain available for editor lighting and material overrides.
		var custom := PackedFloat32Array()
		custom.resize(n * 4)
		var paint := PackedColorArray()
		paint.resize(n)
		for j in n:
			paint[j] = Color(colors[j].x, colors[j].y, colors[j].z, 1)
			custom[4 * j] = normals[j].x
			custom[4 * j + 1] = normals[j].y
			custom[4 * j + 2] = normals[j].z
			custom[4 * j + 3] = energy[j]
		surface[Mesh.ARRAY_VERTEX] = positions
		surface[Mesh.ARRAY_NORMAL] = normals
		surface[Mesh.ARRAY_COLOR] = paint
		surface[Mesh.ARRAY_CUSTOM0] = custom
		surface[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.resource_name = key
		mesh.add_surface_from_arrays(
			Mesh.PRIMITIVE_TRIANGLES,
			surface,
			[],
			{},
			Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		)
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		mesh.surface_set_material(0, material)
		var path: String = TARGET + key + ".res"
		if ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS) != OK:
			push_error("Failed to save " + key)
			quit(1)
			return
		var saved := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
		var check := saved.surface_get_arrays(0)
		if (
			check[Mesh.ARRAY_VERTEX] != positions
			or check[Mesh.ARRAY_INDEX] != indices
			or check[Mesh.ARRAY_CUSTOM0] != surface[Mesh.ARRAY_CUSTOM0]
		):
			push_error("ArrayMesh precision check failed for " + key)
			quit(1)
			return
		for j in n:
			var a: Color = check[Mesh.ARRAY_COLOR][j]
			var b := paint[j]
			error = max(error, absf(a.r - b.r), absf(a.g - b.g), absf(a.b - b.b))
		triangles += m / 3
	var geo := Image.create_from_data(
		512, 512, false, Image.FORMAT_RGBA8, FileAccess.get_file_as_bytes(SOURCE + "geology.raw")
	)
	geo.generate_mipmaps()
	var texture := ImageTexture.create_from_image(geo)
	ResourceSaver.save(texture, "res://assets/data/geology.res", ResourceSaver.FLAG_COMPRESS)
	print("Verified ", audit.size(), " meshes, ", triangles, " triangles. Max colour delta ", error)
	quit(0 if error < 0.000001 else 1)
