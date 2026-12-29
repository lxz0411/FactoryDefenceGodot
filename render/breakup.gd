## Mirror only the last visible transforms into the authored debris pools.
## The vertex shader moves rigid components, with no colliders or pick records.
extends Node3D

const PIVOTS := preload("res://assets/data/breakup.res")
const LIFETIME := 1.28
@export var material: ShaderMaterial
@export var shadow: ShaderMaterial
var pools := {}
var active := {}


func _ready():
	var offsets: Dictionary = PIVOTS.get_meta("offsets")
	for branch in [$Bodies/Models, $Heads/Models]:
		for item in branch.get_children():
			var key := String(item.name)
			if not offsets.has(key):
				continue
			item.material_override = material
			item.set_instance_shader_parameter("first_vertex", offsets[key])
			item.multimesh.use_custom_data = true
			pools[key] = item.multimesh
			# The authored occluder shares the instance buffer. Its projection
			# only runs when battlefield shadows are enabled.
			var projection := branch.get_parent().get_node_or_null("Occluders/" + key) as MultiMeshInstance3D
			if not projection: # Decorative bands do not cast a shadow.
				continue
			projection.layers = 1
			projection.material_override = shadow
			projection.set_instance_shader_parameter("first_vertex", offsets[key])


func shadows(enabled: bool):
	$Bodies/Occluders.visible = enabled
	$Heads/Occluders.visible = enabled


func reset():
	for key in active:
		pools[key].visible_instance_count = 0
	active.clear()


func burst(w, e):
	# All mount pivots are inside the owning tile, even at full recoil.
	# Include the non-pickable level bands, scaffolding and cargo as well.
	for layer in [w.surface.facilities, w.machinery]:
		for batch in layer.active:
			var key: String = batch.key
			if not pools.has(key) or (key == "wall") != (e.type == "wall"):
				continue
			for index in batch.n:
				var pose: Transform3D = batch.transforms[index]
				if roundi(pose.origin.x) != e.x or roundi(pose.origin.z) != e.z:
					continue
				if not active.has(key):
					active[key] = []
				active[key].append({
					"pose": pose, "age": 0., "seed": randf(), "motion": .24 if w.reduced else 1.,
					"sink": 1. if e.get("sunk") else 0.
				})


func advance(dt: float):
	if active.is_empty():
		return
	for key in active.keys():
		var pieces: Array = active[key]
		var pool: MultiMesh = pools[key]
		for j in range(pieces.size() - 1, -1, -1):
			pieces[j].age += dt
			if pieces[j].age >= LIFETIME:
				pieces.remove_at(j)
		if pieces.size() > pool.instance_count:
			pool.instance_count = nearest_po2(pieces.size())
		pool.visible_instance_count = pieces.size()
		if not pieces:
			active.erase(key)
			continue
		for j in pieces.size():
			var item = pieces[j]
			pool.set_instance_transform(j, item.pose)
			pool.set_instance_custom_data(j, Color(item.age, item.seed, item.motion, item.sink))
