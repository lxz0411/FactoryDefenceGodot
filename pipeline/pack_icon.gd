## Pack the game's vector mark into the Windows resource format.
extends SceneTree
const SIZES := [16, 24, 32, 48, 64, 128, 256]


func _init():
	var icon = FileAccess.get_file_as_string("res://mark.svg")
	var file = FileAccess.open("res://pipeline/ashen_orbit.ico", FileAccess.WRITE)
	file.store_16(0)
	file.store_16(1)
	file.store_16(SIZES.size())
	var offset := 6 + 16 * SIZES.size()
	var images := []
	for px in SIZES:
		var img = Image.new()
		var status = img.load_svg_from_string(icon, px / 256.0)
		if status != OK or img.get_size() != Vector2i(px, px):
			push_error("Invalid application icon")
			quit(1)
			return
		var data = img.save_png_to_buffer()
		images.append(data)
		file.store_8(px % 256)
		file.store_8(px % 256)
		file.store_16(0)
		file.store_16(1)
		file.store_16(32)
		file.store_32(data.size())
		file.store_32(offset)
		offset += data.size()
	for data in images:
		file.store_buffer(data)
	file.close()
	print("Packed Windows mark at ", SIZES)
	quit()
