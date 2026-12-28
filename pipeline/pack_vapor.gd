## Tileable density and light probes at full 64³ resolution.
extends SceneTree


func _init():
	var file = FileAccess.open("res://pipeline/tmp/vapor.raw", FileAccess.READ)
	var slices: Array[Image] = []
	for z in 64:
		slices.append(Image.create_from_data(64, 64, false, Image.FORMAT_RG8, file.get_buffer(8192)))
	var texture = ImageTexture3D.new()
	var result = texture.create(Image.FORMAT_RG8, 64, 64, 64, false, slices)
	if result == OK and texture.get_data().size() == 64:
		result = ResourceSaver.save(texture, "res://assets/data/vapor.res", ResourceSaver.FLAG_COMPRESS)
	else:
		result = ERR_INVALID_DATA
	print("Fog volume ", result)
	quit(result)
