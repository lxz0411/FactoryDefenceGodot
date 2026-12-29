## Undirected trenches. Connections terminate at the outer edge of the core.
## An edge has a stable integer ID, compatible with both sizes of web save.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Lesson := preload("res://sim/lesson.gd")
const OUTER := D.TOTAL * D.TOTAL


static func edge(i: int, j: int) -> int:
	var lo := mini(i, j)
	var hi := maxi(i, j)
	return lo * D.TOTAL + hi if hi < D.TOTAL else OUTER + lo * D.MAX_TILES + hi


static func ends(key: int) -> Array:
	if key < OUTER:
		return [floori(key / float(D.TOTAL)), key % D.TOTAL]
	return [floori((key - OUTER) / float(D.MAX_TILES)), (key - OUTER) % D.MAX_TILES]


static func valid(key) -> bool:
	if not key is int or key < 0 or key >= OUTER + D.MAX_TILES * D.MAX_TILES:
		return false
	var pair := ends(key)
	return pair[0] < pair[1] and pair[1] in D.near[pair[0]]


## A cycle has fixed duration. All multipliers affect its cargo exactly
## once. Keep full precision for storage, in-flight cargo and forecasts.
static func production_amount(g, b, level: int) -> float:
	var mining: bool = b.type == "mine"
	var base: float = (
		D.data.ores[g.terrain[b.i]].amount * g.mining_bonus(b.i)
		if mining else D.recipes[b.type].amount
	)
	return D.precise(base * D.production(level, b.type) * g.core_multiplier)


static func input_storage(b, core_level, level := 0) -> int:
	var size: int = D.recipes[b.type].buffer
	var base = size * (level if level else b.level)
	return D.expand(base + maxi(0, 40 - size) * b.get("legacyStorage", 0), core_level)


static func storage(b, core_level, level := 0) -> int:
	return input_storage(b, core_level, level) + b.get("extra", 0)


static func path_between(a, b, vertical := false) -> Array:
	if a == null or b == null or mini(a, b) < 0 or maxi(a, b) >= D.MAX_TILES:
		return []
	if a in D.CORE and b not in D.CORE:
		var backwards := path_between(b, a, not vertical)
		backwards.reverse()
		return backwards
	if b in D.CORE and a not in D.CORE:
		b = D.cell(clampi(D.xs[a], -1, 1), clampi(D.zs[a], -1, 1))
	var x := D.xs[a]
	var z := D.zs[a]
	var path := [a]
	while x != D.xs[b] or z != D.zs[b]:
		if z == D.zs[b] or (not vertical and x != D.xs[b]):
			x += signi(D.xs[b] - x)
		else:
			z += signi(D.zs[b] - z)
		var i := D.cell(x, z)
		path.append(i)
		if i in D.CORE and b in D.CORE:
			break
	return path


static func gesture(g, a, b, flip := false, erase := false) -> Array:
	var x := plan(g, path_between(a, b), erase)
	var z := plan(g, path_between(a, b, true), erase)
	var prefer_z: bool = z.price + (D.TOTAL if z.error else 0) < x.price + (D.TOTAL if x.error else 0)
	return z.path if prefer_z != flip else x.path


static func plan(g, path, erase := false) -> Dictionary:
	var changes := {}
	var result := {"error": "", "price": 0, "path": path, "erase": erase, "changes": []}
	if g.ended:
		result.error = "战役已结束"
	elif not path:
		result.error = "请选择管线起点"
	elif g.guided:
		result.error = Lesson.pipe_issue(g, path, erase)
	if result.error:
		return result
	for k in path.size():
		var i = path[k]
		if not i is int or i < 0 or i >= g.seen.size() or not g.seen[i]:
			result.error = "管线只能铺在已探索区域"
			return result
		if not erase and k > 0 and k < path.size() - 1 and i in D.CORE:
			result.error = "核心是运输终点，请换拐角或分段绕行"
			return result
		if k == 0:
			continue
		var j = path[k - 1]
		if i not in D.near[j]:
			result.error = "请沿相邻格铺设管线"
			return result
		if i in D.CORE and j in D.CORE:
			continue
		var key := edge(i, j)
		if g.pipes.has(key) == erase:
			changes[key] = true
	result.price = changes.size() * D.rules.pipePrice * (-1 if erase else 1)
	result.changes = changes.keys()
	if result.price > g.stock.metal:
		result.error = "合金不足，还需要 " + str(ceili(result.price - g.stock.metal))
	return result


static func lay(g, path, erase := false) -> Dictionary:
	var result := plan(g, path, erase)
	if result.error or not result.changes:
		return result
	if result.price > 0:
		g.stock.metal -= result.price
	for key in result.changes:
		if erase:
			g.pipes.erase(key)
		else:
			g.pipes[key] = true
	rebuild(g)
	if result.price < 0:
		result.price = -g.credit("metal", -result.price)
	g.revision += 1
	g.publish("pipe", {"price": result.price, "i": path[-1]})
	return result


static func connections(origin, neighbors, buildings) -> Array:
	var mine: bool = origin.type == "mine"
	var prior := {}
	prior[origin.i] = -1
	var queue := [origin.i]
	var routes := []
	var k := 0
	while k < queue.size():
		var i = queue[k]
		k += 1
		for j in neighbors.get(i, []):
			if prior.has(j):
				continue
			prior[j] = i
			var core: bool = j in D.CORE
			if not core:
				queue.append(j)
			var b = buildings.get(j)
			if mine:
				if not b or b.off or not D.standing(b) or D.types[b.type].get("input") != origin.output:
					continue
			elif not core:
				continue
			var path := [j]
			while path[-1] != origin.i:
				path.append(prior[path[-1]])
			path.reverse()
			routes.append(path)
			if not mine:
				return routes
	return routes


static func rebuild(g):
	var neighbors := {}
	for key in g.pipes:
		var pair := ends(key)
		for i in pair:
			if not neighbors.has(i):
				neighbors[i] = []
			neighbors[i].append(pair[1] if i == pair[0] else pair[0])
	g.junctions = neighbors
	g.smelting = false
	for key in D.INGOTS:
		g.stock[key] = clamp(g.stock.get(key, 0), 0, g.cap[key])
	for key in D.ORE:
		g.stock[key] = g.gm.reserve[key] if g.gm else 0
	for b in g.plants:
		var t = D.types[b.type]
		var ore = D.data.ores.get(g.terrain[b.i], {})
		b.amount = production_amount(g, b, b.level)
		b.cycle = ore.cycle if b.type == "mine" else D.recipes[b.type].cycle
		b.output = t.get("output", ore.get("product"))
		b.fed = false
		b.incoming = 0
		if t.get("input"):
			b.buffer = clamp(b.get("buffer", 0), 0, storage(b, g.core_level))
			g.stock[t.input] = D.precise(g.stock[t.input] + b.buffer)
		b.routes = connections(b, neighbors, g.buildings)
		b.route = b.routes[0] if b.routes else []
	for b in g.plants:
		if b.type != "mine":
			continue
		b.linked = false
		var working := false
		for route in b.routes:
			var f = g.buildings[route[-1]]
			if not b.off and D.standing(b):
				f.fed = true
			if f.route:
				b.linked = true
				if not f.get("upgrade"):
					working = true
		if not b.off and D.standing(b) and not b.get("upgrade") and working and b.output == "titanium":
			g.smelting = true
	for key in g.transit:
		g.transit[key] = 0
	var survivors := []
	for p in g.packets:
		if reserve(g, p):
			survivors.append(p)
	g.packets = survivors


static func reserve(g, p) -> bool:
	if (
		not p.get("path")
		or not g.buildings.has(p.path[0])
		or p.n <= 0
		or not g.cap.has(p.key)
	):
		return false
	for j in range(1, p.path.size()):
		if not g.pipes.has(edge(p.path[j], p.path[j - 1])):
			return false
	var dest = p.path[-1]
	p.n = minf(p.n, g.free_space(p.key))
	if p.key in D.ORE:
		var b = g.buildings.get(dest)
		if not b or D.types[b.type].get("input") != p.key:
			return false
		p.n = minf(p.n, D.precise(storage(b, g.core_level) - b.buffer - b.incoming))
		if p.n <= 0:
			return false
		b.incoming = D.precise(b.incoming + p.n)
	elif dest not in D.CORE:
		return false
	if p.n <= 0:
		return false
	g.transit[p.key] = D.precise(g.transit[p.key] + p.n)
	return true


static func ore_space(g, plant) -> float:
	if plant.get("upgrade"):
		return 0.0
	return D.precise(storage(plant, g.core_level) - plant.buffer - plant.incoming)


static func can_ship(g, mine) -> bool:
	if g.free_space(mine.output) <= 0:
		return false
	for path in mine.routes:
		if ore_space(g, g.buildings[path[-1]]) > 0:
			return true
	return false


## A whole packet can repeatedly go to the nearest empty plant and starve
## its neighbor. Split by ore/second, filling the tightest bins first so
## their unused shares reach the remaining plants in the same shipment.
static func distribute(g, mine) -> Array:
	var live := []
	var spare := []
	for path in mine.routes:
		var plant = g.buildings[path[-1]]
		var room := ore_space(g, plant)
		if room <= 0:
			continue
		var demand: float = D.ore_cost(plant.type, plant.level) / plant.cycle
		var group := live if plant.route else spare
		group.append({"path": path, "room": room, "rate": demand})
	var remaining := minf(mine.amount, g.free_space(mine.output))
	var packets := []
	# Store excess ore in bins without a return line only after working plants.
	for group in [live, spare]:
		var total := 0.0
		for bin in group:
			total += bin.rate
		group.sort_custom(func(a, b): return a.room / a.rate < b.room / b.rate)
		for bin in group:
			var share := minf(bin.room, D.precise(remaining * bin.rate / total))
			total -= bin.rate
			if share <= 0:
				continue
			packets.append({"path": bin.path, "n": share})
			remaining = D.precise(remaining - share)
			if remaining <= 0:
				return packets
	return packets
