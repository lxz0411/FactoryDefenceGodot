## Passive electric links. Rebuild the spatial index only when the base changes.
## The save stores tower choices and positions, never derived links or slow flags.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Damage := preload("res://sim/damage.gd")


class Link:
	var a: Dictionary
	var b: Dictionary
	var x: int
	var z: int
	var dx: int
	var dz: int
	var length_sq: int
	var threshold: float

	func _init(source, peer, radius: float):
		a = source
		b = peer
		x = D.xs[a.i]
		z = D.zs[a.i]
		dx = D.xs[b.i] - x
		dz = D.zs[b.i] - z
		length_sq = dx * dx + dz * dz
		threshold = radius * radius * length_sq

	## The battlefield is planar. A finite cylinder has flat ends and a
	## constant cross section even when the two towers sit on a diagonal.
	func contains(px: float, pz: float) -> bool:
		px -= x
		pz -= z
		var dot := px * dx + pz * dz
		if dot < 0 or dot > length_sq:
			return false
		var cross := px * dz - pz * dx
		return cross * cross <= threshold + D.EPS


var pairs: Array[Link] = []
var shocked := {}
var by_cell := {}
var revision := -1


static func online(tower: Dictionary) -> bool:
	return D.standing(tower) and not tower.off and not tower.get("upgrade")


func sync(g):
	if revision == g.revision:
		return
	revision = g.revision
	pairs.clear()
	by_cell.clear()
	var radius: float = D.effects.frost.diameter * 0.5
	for a in g.guns:
		if "frost" not in a.skills or a.type != "arc" or not online(a):
			continue
		var reach := D.reach(a)
		var span := floori(reach)
		for dx in range(-span, span + 1):
			for dz in range(-span, span + 1):
				var d2: int = dx * dx + dz * dz
				if not d2 or d2 > reach * reach:
					continue
				var b = g.buildings.get(D.cell(D.xs[a.i] + dx, D.zs[a.i] + dz))
				if not b or b.type != "arc" or not online(b):
					continue
				# A single source is enough. When both can initiate, keep
				# one segment for damage. Both endpoints count as attackers.
				if a.i > b.i and "frost" in b.skills and d2 <= D.reach(b) ** 2:
					continue
				var link := Link.new(a, b, radius)
				pairs.append(link)
				index_link(link, radius)


func index_link(link: Link, radius: float):
	var x0 := floori(link.x + mini(link.dx, 0) - radius)
	var x1 := floori(link.x + maxi(link.dx, 0) + radius)
	var z0 := floori(link.z + mini(link.dz, 0) - radius)
	var z1 := floori(link.z + maxi(link.dz, 0) + radius)
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			var key := Vector2i(x, z)
			if not by_cell.has(key):
				by_cell[key] = []
			by_cell[key].append(link)


func begin_step(g):
	shocked.clear()
	sync(g)


## Rendering samples the present layout, even if the simulation is paused.
## Never change damage, slow or mortar prediction while drawing a frame.
func contact_at(x: float, z: float) -> Link:
	var candidates = by_cell.get(Vector2i(floori(x), floori(z)))
	if candidates:
		for link: Link in candidates:
			if link.contains(x, z) and online(link.a) and online(link.b):
				return link
	return null


func affect(g, e, dt: float):
	var cell := Vector2i(floori(e.x), floori(e.z))
	if not by_cell.has(cell) or not g.targetable(e):
		return
	for link: Link in by_cell[cell]:
		if not link.contains(e.x, e.z) or not online(link.a) or not online(link.b):
			continue
		shocked[e.id] = true
		var damage: float = (g.damage_of(link.a) + g.damage_of(link.b)) * D.effects.frost.damage
		Damage.assist(e, link.b)
		Damage.hit(g, e, damage * dt, link.a, 0.0, "magic", 1.0, false)
		if e.hp <= 0:
			break
