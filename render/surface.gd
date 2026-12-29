## Static placements and exact mesh picking. Instances are updated on edits,
## never reconstructed simply because the player panned the camera.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Batches := preload("res://render/instances.gd")
const Layout := preload("res://render/map_layout.gd")
const CLEARABLE := ["ridge", "ruins", "pool"]

var layout
var terrain
var facilities
var rigs: Dictionary = D.load_json("res://assets/data/rigs.json").units
var sources := []
var clearable := []
var drift_ice := []
var animated := []
var geometry := {}
var last_pick := {}


func _init(root):
	layout = Layout.new(root.get_node("Maps"))
	terrain = Batches.new(root.get_node("Terrain"))
	facilities = Batches.new(root.get_node("Facilities"))


func refresh(g):
	last_pick = {}
	layout.show_map(g.mode)
	layout.begin()
	terrain.begin()
	sources.clear()
	clearable.clear()
	drift_ice.clear()
	var rng := D.Sequence.new(g.seed_value + 152)
	for i in g.terrain.size():
		var r := rng.next()
		var angle := rng.next() * TAU
		if not g.seen[i]:
			continue
		var kind = g.terrain[i]
		var n := floori(r * 6)
		var key := ""
		var yaw := angle
		var extent := 1.0
		var selectable := false
		if kind in CLEARABLE:
			clearable.append(i)
		if g.polar and kind in CLEARABLE:
			key = ("plow" if kind == "ruins" else "serac") + str(n % 4)
		elif g.polar and kind == "water" and not g.ice.has(i):
			for j in D.near[i]:
				if g.terrain[j] in ["water", "whirlpool"]:
					continue
				var normal := D.pos(j) - D.pos(i)
				var along := Vector3(normal.z, 0, -normal.x)
				for side in [-1, 0, 1]:
					var point := D.pos(i) + normal * (0.15 + r * .19)
					point += along * (side * .34 + .08 * sin(i + side))
					if side == 1:
						point -= normal * (0.4 + 0.43 * r)
					drift_ice.append({
						"point": point, "angle": angle + side * 2.73,
						"scale": (.31 + r * .54) if side == 0 else .12 + r * .28,
						"key": "floe" + str((i + side + 4) % 4)
					})
				break
		elif g.desert and kind in CLEARABLE:
			key = "dune-" + kind + str(n)
			if kind == "ruins":
				yaw = floor(angle * 2 / PI) * PI / 2
		elif kind == "ridge":
			key = "ridge" + str(n)
			extent = 0.805 + r * 0.105 if g.teaching else 0.96 + r * 0.135
		elif kind == "ruins":
			var relic = layout.active_relics.get(i, [n, floor(angle / PI * 2) * PI * 0.5])
			key = "wreck" + str(relic[0])
			yaw = relic[1]
			extent = 0.949
			if relic[0] in [4, 5]:
				sources.append({"i": i, "type": kind, "phase": angle, "angle": yaw, "kind": relic[0]})
		elif kind == "pool":
			if r < 0.44 or i == D.cell(5, -5):
				sources.append({"i": i, "type": kind, "phase": angle})
		elif kind in D.ORE and not g.buildings.has(i):
			key = "deposit-" + kind
			if g.rich.has(i):
				# Two smaller outcrops share the authored ore mesh and picking tile.
				extent = 1.08
				for side in [-1, 1]:
					var p := D.pos(i) + Vector3(0.29 * side, 0.04, 0.24 * side)
					terrain.selectable(i, key, p, angle + side * 0.9, 0.62)
			selectable = true
		elif kind == "whirlpool":
			sources.append({"i": i, "type": kind, "phase": angle})
		elif kind in ["nest", "cache"]:
			key = kind
			yaw = angle * 0.23
			selectable = true
		if key:
			layout.place(terrain, i, kind, key, yaw, extent, selectable, g.teaching)
		if selectable:
			sources.append({"i": i, "type": kind, "phase": angle, "rich": g.rich.has(i)})
		if not g.polar and D.xs[i] % 3 == 0 and D.zs[i] % 3 == 0:
			terrain.add(("dune-sand" if g.desert else "debris") + str(n), D.pos(i), angle)
	terrain.commit()
	facilities.begin()
	animated.clear()
	for b in g.buildings.values():
		var p := D.pos(b.i)
		var lift := 0.474 if D.standing(b.get("wall")) else 0.0
		if lift:
			facilities.selectable(b.i, "wall", p)
		var key = b.type
		if key == "mine" and g.terrain[b.i] != "titanium":
			key += "-" + g.terrain[b.i]
		facilities.selectable(b.i, key, D.pos(b.i, lift))
		if b.type == "depot" and b.get("cargo"):
			facilities.selectable(b.i, "cargo-" + b.cargo, p)
		if b.get("upgrade"):
			facilities.add("scaffold", p)
		if b.level > 1:
			var grade = ("grade" + str(b.level)) if b.type in D.towers else ("level" + str(mini(3, b.level)))
			facilities.add(grade, p)
		var rig = rigs[b.type]
		if rig.has("offset"):
			var offset = rig.offset
			animated.append(
				{
					"b": b,
					"p": p,
					"rig": rig,
					"head": key + "-top",
					"mount": p + Vector3(offset[0], offset[1], offset[2])
				}
			)
	facilities.commit()


func pick(point: Vector2, rig, reactor, machinery, t):
	if (
		last_pick
		and last_pick.point == point
		and last_pick.revision == rig.revision
		and t - last_pick.time < 0.21
	):
		return last_pick.cell
	var foot: Vector2 = rig.unproject(point)
	var origin: Vector3 = Vector3(foot.x, 0, foot.y) + rig.eye * 60.0
	var direction: Vector3 = -rig.eye
	var core := []
	for piece in reactor.get_children():
		if piece.visible and not piece.name.begins_with("Hauler"):
			core.append([D.HOME, piece.mesh, piece.transform])
	var best := INF
	var cell = null
	for group in [core, layout.hits, terrain.hits, facilities.hits, machinery.hits]:
		for record in group:
			var pose: Transform3D = record[2]
			if point.distance_squared_to(rig.project(pose.origin)) > 16 * rig.pixels * rig.pixels:
				continue
			var mesh: Mesh = record[1]
			var inv := pose.affine_inverse()
			var start := inv * origin
			var ray := inv.basis * direction
			if mesh.get_aabb().intersects_ray(start, ray) == null:
				continue
			if not geometry.has(mesh):
				geometry[mesh] = mesh.generate_triangle_mesh()
			var hit: Dictionary = geometry[mesh].intersect_ray(start, ray)
			if hit:
				var at: Vector3 = pose * hit.position
				var d := origin.distance_squared_to(at)
				if d < best:
					best = d
					cell = record[0]
	last_pick = {"point": point, "revision": rig.revision, "time": t, "cell": cell}
	return cell
