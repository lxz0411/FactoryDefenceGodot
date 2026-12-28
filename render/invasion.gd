## The same directed edge is drawn once even where several nests share a
## route. A bearing can cross the fog boundary but must not reveal a turn.
extends RefCounted
const D := preload("res://sim/catalog.gd")
var tracks := []
var last_paths: Array = []
var last_revision := -1
var edges := {}
var degree := {}


func _take(a: int, b: int) -> bool:
	var key := a * D.MAX_TILES + b
	if edges.has(key):
		return false
	edges[key] = true
	degree[a] = degree.get(a, 0) + 1
	degree[b] = degree.get(b, 0) + 1
	return true


func update(paths: Array, g):
	if is_same(last_paths, paths) and last_revision == g.vision_revision:
		return
	last_paths = paths
	last_revision = g.vision_revision
	tracks.clear()
	edges.clear()
	degree.clear()
	for lane in paths.size():
		var path = paths[lane]
		var k := 0
		while k < path.size():
			if not g.seen[path[k]]:
				k += 1
				continue
			var offset := k
			while k < path.size() and g.seen[path[k]]:
				k += 1
			if k - offset < 2:
				continue
			var run = path.slice(offset, k)
			var origin: bool = offset == 0 and g.nests.any(func(source): return source.i == path[0])
			var approach := {}
			if offset and _take(path[offset - 1], run[0]):
				var start := D.pos(run[0], 0.105)
				var step := start - D.pos(path[offset - 1], 0.105)
				var length := 0.5
				for j in range(1, 4):
					var pos := start - step * j
					if (
						not D.inside(roundi(pos.x), roundi(pos.z), g.radius)
						or g.seen[D.cell(roundi(pos.x), roundi(pos.z))]
					):
						break
					length += 1
				approach = {"p": start, "step": step, "length": minf(2.88, minf(length, offset - 0.12))}
			var draw := []
			for i in range(1, run.size()):
				draw.append(_take(run[i - 1], run[i]))
			tracks.append(
				{
					"run": run,
					"length": path.size() - 1,
					"offset": offset,
					"lane": lane,
					"origin": origin,
					"approach": approach,
					"draw": draw,
					"joint": []
				}
			)
	for track in tracks:
		var run = track.run
		for j in run.size():
			var turn = degree.get(run[j], 0) > 2
			if j and j + 1 < run.size():
				turn = turn or D.pos(run[j]) * 2 != D.pos(run[j + 1]) + D.pos(run[j - 1])
			track.joint.append(turn)


static func point(run, distance: float, side := 0.0) -> Vector3:
	var u := clampf(distance, 0, run.size() - 1)
	var j := mini(floori(u), run.size() - 2)
	var p := D.pos(run[j], 0.094)
	var d := D.pos(run[j + 1], 0.094) - p
	return p + d * (u - j) + Vector3(d.z, 0, -d.x) * side


static func bearing(trail, entry, c, alpha, wide, shift, pulse):
	var length: float = entry.length
	var start: Vector3 = entry.p
	var step: Vector3 = entry.step
	var u := 0.0
	while u > -length:
		var a := start + step * maxf(-length, u - 0.249)
		var b := start + step * u
		var bright = alpha * maxf(0, 1 + u / length) ** 0.7
		trail.line(a, b, wide * 3.8, c, bright * 0.19)
		trail.line(a, b, wide * 1.75, c, bright * 0.83)
		u -= 0.39
	u = shift - 2.46
	while u > -length:
		var head := start + step * (u + 0.113)
		for side in [-1, 1]:
			var tail: Vector3 = start + step * (u - 0.098) + Vector3(step.z, 0, -step.x) * 0.138 * side
			var fade = alpha * maxf(0, 1 + u / length)
			trail.line(tail, head, 0.076, c, fade)
			trail.line(tail, head, 0.028, 0xffb49a, fade * 0.85)
		u -= 2.46
	if pulse < 0 and pulse > -length:
		var a = start + step * pulse
		var v = alpha * maxf(0, 1 + pulse / length)
		trail.line(a - step * 0.4, a, wide * 2.4, 0xff7158, v * 0.89)
		trail.glow(a, 0.75, c, v * 1.2)


func draw(under, light, trail, w, g, t, preview):
	update(preview.get("routes", w.routes), g)
	var alpha := 0.57 if g.phase == "combat" else 1.0
	var c := 0xff853c if preview.get("detour") else 0xff2538
	var wide := clampf(1.6 / w.rig.pixels, 0.024, 0.081)
	var joints := {}
	for track in tracks:
		var run = track.run
		var end: int = run.size() - 1
		var speed := clampf(track.length / 2.08, 3.85, 7.4)
		var d: float = (
			end * 0.58
			if w.reduced
			else fmod(t * speed + track.lane * 1.73 + 0.217, track.length + 2.36) - track.offset
		)
		var shift := fposmod(
			(0.672 if w.reduced else t * 1.16 + track.lane * 0.504 + 0.72) - track.offset, 2.46
		)
		var start := point(run, 0)
		var cycle := 0.33 if w.reduced else fmod(t * 0.735 + track.lane * 0.32, 1)
		if track.approach and w.rig.on_screen(start.x, start.z, 3.5):
			bearing(trail, track.approach, c, alpha, wide, shift, d)
		if track.origin and w.rig.on_screen(start.x, start.z, 1):
			light.ring(D.pos(run[0], 0.105), 0.165 + cycle * 0.383, 0.026, c, (1 - cycle) * alpha * 0.96, 32)
			light.glow(start, 0.81, c, 0.89 * alpha)
			under.flat(D.pos(run[0], 0.078), 0.202, 0.202, c, 0.9 * alpha)
		for j in end:
			if not track.draw[j] or not w.rig.on_screen(D.xs[run[j]], D.zs[run[j]], 1.24):
				continue
			var a := point(run, j)
			var b := point(run, j + 1)
			under.line(a, b, wide * 3.6, 0x7f0923, 0.47 * alpha)
			under.line(a, b, wide * 1.88, c, 0.944 * alpha)
			light.line(a, b, wide, c, 0.812 * alpha)
			if not joints.has(run[j]):
				joints[run[j]] = true
				if j or track.origin:
					light.flat(D.pos(run[j], 0.081), 0.723, 0.723, c, 0.32 * alpha, 1)
				if track.joint[j]:
					under.flat(D.pos(run[j], 0.098), 0.126, 0.126, c, alpha)
					light.glow(a, 0.415, c, 0.86 * alpha)
			var u := maxf(j, d - 2.4)
			var hi := minf(j + 1, d)
			while u < hi:
				var next := minf(hi, u + 0.174)
				var intensity: float = maxf(0, 1 - (d - next) / 2.4) ** 1.74
				var v1 := point(run, u)
				var v2 := point(run, next)
				light.line(v1, v2, wide * (2.7 + intensity * 2.8), c, alpha * intensity * 0.71)
				light.line(v1, v2, wide * (0.96 + intensity * 0.58), 0xffab86, alpha * intensity * 1.74)
				light.glow(v2, 0.54, c, alpha * 0.423 * intensity)
				u += 0.173
		var distance := shift
		while distance < end - 0.29:
			var u := distance
			distance += 2.46
			var j := floori(u)
			if not track.draw[j]:
				continue
			var clearance := minf(u - j if track.joint[j] else 1, j + 1 - u if track.joint[j + 1] else 1)
			if clearance < 0.18:
				continue
			var fade := (
				clampf(minf(u + track.offset, end - u) * 2.3, 0, 1)
				* alpha
				* clampf((clearance - 0.18) * 5, 0, 1)
			)
			var head := point(run, u + 0.113)
			for signum in [-1, 1]:
				var tail := point(run, u - 0.098, signum * 0.138)
				under.line(tail, head, 0.078, c, 0.97 * fade)
				light.line(tail, head, 0.036, 0xff6851, 1.06 * fade)
		if d >= 0 and d < end - 0.04 and track.draw[floori(d)]:
			var p := point(run, d)
			var glow := alpha * clampf((end - d) * 2.5, 0.2, 1)
			light.glow(p, 1.12, c, glow * 1.31)
			light.glow(p, 0.354, 0xffdbad, glow * 1.77)
			light.line(point(run, maxf(floor(d), d - 0.21)), p, 0.054, 0xffefc1, glow * 1.42)
