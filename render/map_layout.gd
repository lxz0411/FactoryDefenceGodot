## Bridge from editable map scenes to the simulation's integer board.
## A static landmark can be moved in the editor without editing game logic.
extends RefCounted
const D := preload("res://sim/catalog.gd")
var stages: Dictionary = {}
var active: Dictionary = {}
var active_relics: Dictionary = {}
var hits: Array = []


func _init(maps: Node):
	for map in maps.get_children():
		var mode = map.get_meta("mode")
		var training = mode == "academy"
		var anchors: Dictionary = {}
		var relics: Dictionary = {}
		var sites = []
		var posts = {"ridge": []} if training else {}
		if training:
			for target in map.get_node("Exercises").get_children():
				posts[String(target.name)] = [roundi(target.position.x), roundi(target.position.z)]
		for anchor in map.get_node("Sites").get_children() + map.get_node("Spawns").get_children():
			var x := roundi(anchor.position.x)
			var z := roundi(anchor.position.z)
			var i := D.cell(x, z)
			assert(i >= 0, "Map landmark beyond boundary")
			var kind = anchor.get_meta("terrain")
			if kind in ["nest", "whirlpool"]:
				for nest in D.nests[mode]:
					if nest.code == String(anchor.name):
						nest.x = x
						nest.z = z
						nest.i = i
			elif training:
				if kind == "ridge":
					posts.ridge.append([x, z])
				else:
					posts[kind] = [x, z]
			else:
				sites.append({"x": x, "z": z, "type": kind, "keep": anchor.get_meta("keep", false)})
			if anchor.has_node("Model"):
				var model = anchor.get_node("Model")
				model.get_node("Silhouette").show()
				anchors[i] = anchor
				if anchor.has_meta("relic"):
					relics[i] = [anchor.get_meta("relic"), model.rotation.y]
		if training:
			D.data.posts[mode] = posts
			for key in posts:
				if key != "ridge":
					D.posts[mode][key] = D.cell(posts[key][0], posts[key][1])
		else:
			D.data.sites[mode] = sites
		stages[mode] = {"root": map, "anchors": anchors, "relics": relics}


func show_map(mode: String):
	for key in stages:
		stages[key].root.visible = key == mode
	active = stages[mode].anchors
	active_relics = stages[mode].relics


func begin():
	hits.clear()
	for node in active.values():
		node.visible = false


func place(batches, i, kind, key, yaw, extent, selectable, training):
	var anchor = active.get(i)
	if anchor and anchor.get_meta("terrain") == kind:
		anchor.visible = true
		var model = anchor.get_node("Model")
		if not training and not anchor.has_meta("relic"):
			model.mesh = batches.buffers[key].mesh.mesh
			model.get_node("Silhouette").mesh = model.mesh
			model.rotation.y = yaw
			model.scale = Vector3.ONE * extent
		if selectable:
			hits.append([i, model.mesh, anchor.transform * model.transform])
	elif selectable:
		batches.selectable(i, key, D.pos(i), yaw, extent)
	else:
		batches.add(key, D.pos(i), yaw, extent)
