## Validate all native scripts and authored scenes, including hidden menus.
extends SceneTree
var count := 0
var errors := 0


func _init():
	for sub in ["game", "sim", "ui", "render", "scenes"]:
		check("res://" + sub)
	print("PASS" if not errors else "FAIL", " resources loaded ", count, ", failed ", errors)
	quit(errors)


func check(path):
	var dir = DirAccess.open(path)
	for folder in dir.get_directories():
		check(path.path_join(folder))
	for file in dir.get_files():
		if file.get_extension() not in ["gd", "tscn", "tres", "gdshader", "gdshaderinc"]:
			continue
		var source = path.path_join(file)
		var resource = load(source)
		if not resource or (resource is GDScript and not resource.can_instantiate()):
			errors += 1
			push_error("Resource failed: " + source)
		elif resource is PackedScene:
			var scene = resource.instantiate()
			if scene:
				scene.free()
			else:
				errors += 1
		count += 1
