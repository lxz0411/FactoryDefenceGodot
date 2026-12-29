## Bake the same vector mark for Windows and Android launchers.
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
	var background := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	background.fill(Color("0a2138"))
	var foreground := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	var mark := Image.new()
	if mark.load_svg_from_string(icon, 1.0) != OK:
		quit(1)
		return
	foreground.blit_rect(mark, Rect2i(0, 0, 256, 256), Vector2i(88, 88))
	var legacy := Image.create(192, 192, false, Image.FORMAT_RGBA8)
	legacy.fill(Color("0a2138"))
	mark.resize(164, 164, Image.INTERPOLATE_LANCZOS)
	legacy.blend_rect(mark, Rect2i(0, 0, 164, 164), Vector2i(14, 14))
	var monochrome := foreground.duplicate() as Image
	for y in monochrome.get_height():
		for x in monochrome.get_width():
			monochrome.set_pixel(x, y, Color(1., 1., 1., monochrome.get_pixel(x, y).a))
	var layers = {
		"icon": legacy, "background": background, "foreground": foreground, "monochrome": monochrome
	}
	for name in layers:
		if layers[name].save_png("res://pipeline/android_" + name + ".png") != OK:
			push_error("Failed to pack Android icon " + name)
			quit(1)
			return
	print("Packed Android launcher icons")
	quit()
