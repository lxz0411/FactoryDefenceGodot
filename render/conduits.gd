## Lower deck. A directed run is split only at a branch, a blind cell or
## a change in duplex traffic. Quarter turns keep arrow speed continuous.
extends Node3D
const D := preload("res://sim/catalog.gd")
const Batches := preload("res://render/instances.gd")
const Pipes := preload("res://sim/pipes.gd")
const Lesson := preload("res://sim/lesson.gd")
const DEPTH := -1.075
const BEND := 0.23
const MOVERS := ["pipe-transfer", "pipe-plumb", "pipe-arrow", "pipe-cargo", "pipe-preview", "pipe-marker"]
@onready var batches = Batches.new(self)
var streams := []
var goal := {}


func _update_group(dynamic: bool):
	for buf in batches.active:
		if (buf.key in MOVERS) == dynamic:
			buf.n = 0


func orientation(a: int, b: int) -> float:
	return atan2(D.xs[b] - D.xs[a], D.zs[b] - D.zs[a])


func _port(i: int, c: Color, extent := 1.0):
	batches.add("pipe-shaft", D.pos(i), 0, 1, 0, 0, c)
	batches.add("pipe-port", D.pos(i, DEPTH), 0, extent)
	batches.add("pipe-socket", D.pos(i, DEPTH), 0, extent, 0, 0, c)


func refresh(g):
	streams = routes(g)
	_update_group(false)
	var placed := {}
	for edge in g.pipes:
		var pair := Pipes.ends(edge)
		var a: int = pair[0]
		var b: int = pair[1]
		if g.seen[a] and g.seen[b]:
			batches.add("pipe-conduit", (D.pos(a, DEPTH) + D.pos(b, DEPTH)) * 0.5, orientation(a, b))
			placed[a] = true
			placed[b] = true
	for i in g.junctions:
		if not g.seen[i] or i in D.CORE:
			continue
		var b = g.buildings.get(i)
		if not b or D.types[b.type].group != 0:
			batches.add("pipe-coupling", D.pos(i, DEPTH))
	for i in D.CORE:
		if i != D.HOME and g.junctions.has(i):
			_port(i, Color("64eeff"), 0.97)
			placed[i] = true
	for b in g.plants:
		if not g.seen[b.i]:
			continue
		var c = Color(D.data.ores[g.terrain[b.i]].color if b.type == "mine" else D.types[b.type].color)
		_port(b.i, Color("405365") if not D.standing(b) or b.off or b.get("upgrade") else c)
		placed[b.i] = true
	for i in placed:
		batches.add("pipe-bed", D.pos(i, DEPTH))
	goal = Lesson.goal(g)
	batches.commit()


static func routes(g) -> Array:
	var edges := {}
	var runs := []
	for b in g.plants:
		if not D.standing(b) or b.off or b.get("upgrade"):
			continue
		for path in b.routes:
			if g.buildings.get(path[-1], {}).get("upgrade"):
				continue
			for i in range(1, path.size()):
				var a = path[i - 1]
				var z = path[i]
				var id = a * D.MAX_TILES + z
				if g.seen[a] and g.seen[z] and not edges.has(id):
					edges[id] = {"a": a, "z": z, "route": path, "at": i, "key": b.output}
	var last = null
	var run
	for e in edges.values():
		var duplex = edges.has(e.z * D.MAX_TILES + e.a)
		if not last or not is_same(last.route, e.route) or last.at + 1 != e.at or run.duplex != duplex:
			run = {"path": [e.a], "key": e.key, "duplex": duplex}
			runs.append(run)
		run.path.append(e.z)
		last = e
	for r in runs:
		_curve(r)
	return runs


static func _curve(run):
	var path = run.path
	var pieces := []
	var length := 0.0
	var trim := 0.0
	for j in range(1, path.size()):
		var a := D.pos(path[j - 1])
		var b := D.pos(path[j])
		var d := b - a
		var yaw := atan2(d.x, d.z)
		var n := D.pos(path[j + 1]) - b if j + 1 < path.size() else d
		var bend := n != d
		length += 1 - trim - (BEND if bend else 0.0)
		pieces.append({"p": a + trim * d, "d": d, "yaw": yaw, "end": length})
		trim = BEND if bend else 0.0
		if bend:
			length += BEND * PI * 0.5
			pieces.append(
				{"p": b - BEND * d, "d": d, "n": n, "yaw": yaw, "sign": d.z * n.x - d.x * n.z, "end": length}
			)
	run.pieces = pieces
	run.length = length


func _flow(run, t, reduced):
	var count := ceili(run.length / 0.84)
	var space: float = run.length / count
	var offset := space * 0.5 if reduced else fmod(t * 1.12, space)
	var side := 0.092 if run.duplex else 0.0
	var c := Color(D.data.stock[run.key].color)
	var i := 0
	for j in count:
		var d := offset + j * space
		while i < run.pieces.size() - 1 and d > run.pieces[i].end:
			i += 1
		var piece = run.pieces[i]
		var u: float = d - (run.pieces[i - 1].end if i else 0)
		var pos: Vector3 = piece.p
		var yaw: float = piece.yaw
		if piece.has("n"):
			var angle := u / BEND
			pos += piece.d * BEND * sin(angle) + piece.n * BEND * (1 - cos(angle))
			yaw += piece.sign * angle
		else:
			pos += piece.d * u
		var v := minf(1, minf(d, run.length - d) / 0.29)
		var extent := v * v * (3 - 2 * v) * (0.7 if run.duplex else 1.0)
		if extent > 0.005:
			batches.add(
				"pipe-arrow",
				pos + Vector3(side * cos(yaw), DEPTH + 0.269, -side * sin(yaw)),
				yaw,
				extent,
				0,
				0,
				c
			)


func _mark(g, i, c, extent := 1.0):
	if i != null and i >= 0 and g.seen[i]:
		batches.add("pipe-marker", D.pos(i, DEPTH + 0.251 * (1 - extent)), 0, extent, 0, 0, Color(c))


func _highlight(g, i, t):
	_mark(g, i, "3dffb7", (3.07 if i == D.HOME else 1.1) + sin(t * 4) * 0.056)


func animate(g, ui, t, reduced):
	_update_group(true)
	for run in streams:
		_flow(run, t, reduced)
	if not reduced:
		for b in g.plants:
			if not g.seen[b.i] or g.status(b) != "running" or b.progress < 0.63:
				continue
			var y: float = -0.144 - (b.progress - 0.63) / 0.37 * 0.685
			batches.add("pipe-transfer", D.pos(b.i, y), 0, 1, 0, 0, Color(D.data.stock[b.output].color))
	for p in g.packets:
		var k := floori(p.d)
		var a = p.path[k]
		var b = p.path[k + 1]
		var f: float = p.d - k
		if not g.seen[a] or not g.seen[b]:
			continue
		var c := Color(D.data.stock[p.key].color)
		if not reduced and k == p.path.size() - 2 and f > 0.26:
			batches.add("pipe-transfer", D.pos(b, -0.815 + (f - 0.26) * 0.892), 0, 1, 0, 0, c)
		batches.add(
			"pipe-cargo",
			D.pos(a, DEPTH + 0.276).lerp(D.pos(b, DEPTH + 0.276), f),
			orientation(a, b),
			1,
			0,
			0,
			c
		)
	var preview = ui.get("preview") if ui.get("preview") else {}
	var anchor = ui.get("anchor")
	var hover = ui.get("hover")
	var erasing = ui.get("erasing", false)
	var danger = preview.get("error") or erasing
	var accent := Color("ff4c2c" if danger else "42ffc9")
	var path = preview.get("path", [])
	for j in range(1, path.size()):
		var a = path[j - 1]
		var b = path[j]
		if g.seen[a] and g.seen[b]:
			batches.add(
				"pipe-preview",
				(D.pos(a, DEPTH + 0.156) + D.pos(b, DEPTH + 0.156)) * 0.5,
				orientation(a, b),
				1,
				0,
				0,
				accent
			)
	var source = g.buildings.get(anchor)
	if not erasing:
		if source and source.type == "mine":
			for b in g.plants:
				if D.standing(b) and not b.off and b.type == D.data.processors[source.output]:
					_highlight(g, b.i, t)
		elif source and D.types[source.type].get("input"):
			_highlight(g, D.HOME, t)
		elif anchor == null and goal.get("tool") == "pipe":
			_highlight(g, goal.from, t)
			_highlight(g, goal.to, t)
	if hover != null and g.seen[hover] and hover not in D.CORE:
		if not g.buildings.has(hover) or D.types[g.buildings[hover].type].group != 0:
			batches.add("pipe-plumb", D.pos(hover), 0, 1, 0, 0, Color("ff5335" if danger else "71eaff"))
	_mark(g, anchor, "ffb242")
	if anchor != hover:
		_mark(g, hover, "ff5639" if danger else "7ffbff")
	batches.commit()
