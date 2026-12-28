## Run this script by absolute path with --main-pack <Windows EXE>. A real
## pack mount has no loose project files on res:// to hide missing resources.
extends SceneTree

const TYPES := [
	"tscn", "res", "tres", "gd", "gdshader", "gdshaderinc", "png", "svg", "jpg", "wav", "ogg", "json"
]
var counts := {}
var errors := 0
var total := 0
var source := ""


func _init():
	var args := OS.get_cmdline_user_args()
	if (
		args.size() != 1
		or not args[0].is_absolute_path()
		or not FileAccess.file_exists(args[0].path_join("project.godot"))
	):
		push_error("Pass the absolute source project directory after --")
		quit(1)
		return
	if (
		not ProjectSettings.globalize_path("res://").is_empty()
		or DirAccess.dir_exists_absolute("res://tests")
	):
		push_error("Expected an isolated release pack, not a loose checkout")
		quit(1)
		return
	source = args[0]
	var config := ConfigFile.new()
	if (
		config.load(source.path_join("project.godot")) != OK
		or (
			ProjectSettings.get_setting("application/config/version")
			!= config.get_value("application", "config/version")
		)
	):
		fail("Packed version does not match the source project")
	if ProjectSettings.get_setting("application/run/main_scene") != "res://scenes/main.tscn":
		fail("Unexpected entry scene")
	for folder in ["assets", "game", "render", "scenes", "sim", "ui"]:
		compare_folder(folder)
	for path in ["mark.svg", "default_bus_layout.tres"]:
		compare_file(path)
	for folder in ["pipeline", "tests", "docs", "node_modules"]:
		if DirAccess.dir_exists_absolute("res://" + folder):
			fail("Unexpected production directory: " + folder)
	print("Checked ", counts)
	print("PASS" if not errors else "FAIL", " release pack ", total, " files, ", errors, " errors")
	quit(1 if errors else 0)


func fail(message):
	errors += 1
	push_error(message)


func compare_folder(folder):
	var disk := source.path_join(folder)
	if not DirAccess.dir_exists_absolute(disk):
		fail("Missing source folder " + disk)
		return
	for child in DirAccess.get_directories_at(disk):
		compare_folder(folder.path_join(child))
	for file in DirAccess.get_files_at(disk):
		if file.get_extension() in TYPES:
			compare_file(folder.path_join(file))


# During export an integer assigned to a float uniform can quietly disappear.
# Loading the scene still succeeds, so check the affected materials directly.
func verify_uniform(material: ShaderMaterial, key: String, expected: float, path: String):
	var actual = material.get_shader_parameter(key)
	if not actual is float or not is_equal_approx(actual, expected):
		fail("Incorrect %s in %s, expected %s, got %s" % [key, path, expected, actual])


func compare_file(relative: String):
	var disk := source.path_join(relative)
	var path := "res://" + relative
	var ext := path.get_extension()
	total += 1
	counts[ext] = counts.get(ext, 0) + 1
	if ext == "json":
		if (
			not FileAccess.file_exists(path)
			or FileAccess.get_file_as_bytes(path) != FileAccess.get_file_as_bytes(disk)
		):
			fail("Missing or changed game data " + path)
		return
	if not ResourceLoader.exists(path):
		fail("Resource not exported " + path)
		return
	var packed = load(path)
	if not packed:
		fail("Cannot load " + path)
		return
	match ext:
		"tscn":
			var node = packed.instantiate()
			if node:
				if relative == "scenes/hud/dashboard.tscn":
					verify_uniform(node.get_node("Paused/Body").material, "edge", 1.0, path)
				if relative == "scenes/front/tablet.tscn":
					verify_uniform(node.get_node("Footer/Launch/Background").material, "cut", 12.0, path)
				node.free()
			else:
				fail("Cannot instantiate " + path)
		"tres":
			if relative == "render/materials/high_mist.tres":
				verify_uniform(packed, "highBand", 1.0, path)
		"gd":
			if not packed.can_instantiate():
				fail("Cannot execute " + path)
		"res":
			if FileAccess.get_file_as_bytes(path) != FileAccess.get_file_as_bytes(disk):
				fail("Binary resource changed " + path)
		"wav":
			var raw := FileAccess.get_file_as_bytes(disk)
			if not packed is AudioStreamWAV or packed.data != raw.slice(44):
				fail("Waveform mismatch " + path)
		"ogg":
			if not packed is AudioStreamOggVorbis or not packed.loop or packed.get_length() < 85:
				fail("Invalid music loop " + path)
		"jpg", "png", "svg":
			if not packed is Texture2D or packed.get_width() <= 0 or packed.get_height() <= 0:
				fail("Invalid texture " + path)
