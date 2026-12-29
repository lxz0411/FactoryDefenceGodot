## Terrain, line of sight and reverse breadth-first path field.
## Seed draws and neighbour order are part of the saved game format.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Shelf := preload("res://sim/ice_shelf.gd")
const WATER := ["water", "whirlpool"]
const CACHE_COUNT := 14


static func generate(mode: String, seed_value: int, options := {}) -> Array:
	if mode == "academy":
		return training(mode)
	if mode == "polar":
		return polar(seed_value, options)
	return dunes(seed_value, options) if mode == "dunes" else basin(seed_value, options)


## The half-cell boundary is shared by picking, ground, fog and pipe overlays.
static func playable_rect(g) -> Rect2:
	if g.teaching:
		var limits = D.data["pass"]
		return Rect2(
			limits.left - .5, limits.top - .5, limits.right - limits.left + 1, limits.bottom - limits.top + 1
		)
	var half: float = g.radius + .5
	return Rect2(-half, -half, 2 * half, 2 * half)


static func in_pass(i: int) -> bool:
	var area = D.data["pass"]
	return D.xs[i] >= area.left and D.xs[i] <= area.right and D.zs[i] >= area.top and D.zs[i] <= area.bottom


static func training(mode: String) -> Array:
	var terrain := []
	terrain.resize(D.TOTAL)
	for i in D.TOTAL:
		if not in_pass(i):
			terrain[i] = "outside"
	terrain[D.nests[mode][0].i] = "nest"
	var layout = D.data.posts[mode]
	for key in D.ORE:
		if key in layout:
			terrain[D.posts[mode][key]] = key
	for p in layout.ridge:
		terrain[D.cell(p[0], p[1])] = "ridge"
	return terrain


## Grade overlays existing deposits, so adding it never shifts a route, cache
## or byte of the original random sequence. Pick widely separated approaches.
static func rich_deposits(terrain: Array, seed_value: int) -> Dictionary:
	var rng := D.Sequence.new(seed_value ^ 0x47314e)
	var roads := flow(terrain, {})
	var result := {}
	var scores := {}
	for i in terrain.size():
		if terrain[i] not in D.ORE or D.dist2(i, D.HOME) < D.rules.richMinDistance ** 2:
			continue
		var usable := 0
		for j in D.near[i]:
			if j < roads.size() and roads[j] >= 0 and terrain[j] in [null, "cache"] and j not in D.CORE:
				usable += 1
		if usable:
			scores[i] = rng.next() + minf(usable, 2) * 0.4
	for nth in D.rules.richCount:
		for kind in D.ORE:
			var best := -1
			var score := -INF
			for i in scores:
				if terrain[i] != kind or result.has(i):
					continue
				var nearest := 16.0
				for j in result:
					nearest = minf(nearest, sqrt(D.dist2(i, j)) / (2.0 if terrain[j] == kind else 1.0))
				var value: float = scores[i] + nearest * 0.17
				if value > score:
					best = i
					score = value
			if best != -1:
				result[best] = true
	return result


static func too_close(i: int, nests: Array, limit: int) -> bool:
	for n in nests:
		if D.dist2(i, n.i) < limit:
			return true
	return false


static func scatter(terrain: Array, seed_value: int, mode: String):
	var rng := D.Sequence.new(seed_value ^ 0x4ac78179)
	var region = D.data.maps[mode]
	var sites := []
	var placed := []
	var vision2 = D.rules.vision ** 2
	for i in terrain.size():
		var d := D.dist2(i, D.HOME)
		if d > vision2:
			continue
		if terrain[i] in D.ORE:
			terrain[i] = null
		if not terrain[i] and d >= region.inner ** 2 and d <= region.outer ** 2:
			sites.append(i)
	for j in range(sites.size() - 1, 0, -1):
		var k := floori(rng.next() * (j + 1))
		var value = sites[k]
		sites[k] = sites[j]
		sites[j] = value
	for kind in region.deposits:
		for i in sites:
			if terrain[i] or placed.any(func(j): return D.dist2(i, j) < 8):
				continue
			var openings := 0
			for j in D.near[i]:
				if not terrain[j] and D.dist2(j, D.HOME) <= vision2:
					openings += 1
			if openings < 3:
				continue
			var field := flow(terrain, {}, i)
			if D.nests[mode].all(func(n): return field[n.i] >= 0):
				terrain[i] = kind
				placed.append(i)
				break
	assert(placed.size() == region.deposits.size(), "起始矿区空间不足")


static func basin(seed_value: int, options: Dictionary) -> Array:
	var terrain := []
	terrain.resize(D.TOTAL)
	var rng := D.Sequence.new(seed_value)
	var config = D.data.maps.campaign
	var nests: Array = D.nests.campaign
	var landmarks := {}
	for site in D.data.sites.campaign:
		var i := D.cell(site.x, site.z)
		terrain[i] = site.type
		if site.keep:
			landmarks[i] = true
	var authored := terrain.duplicate()
	for cluster in config.clusters:
		var x := D.js_round(rng.next() * D.R * 2 - D.R)
		var z := D.js_round(rng.next() * D.R * 2 - D.R)
		if x * x + z * z < 100:
			continue
		var kind := "pool" if rng.next() < 0.23 else ("ridge" if rng.next() < 0.5 else "ruins")
		var count := 2 + floori(rng.next() * 9)
		for n in count:
			var px := x + D.js_round(rng.next() * 3.6 - 1.8)
			var pz := z + D.js_round(rng.next() * 3.6 - 1.8)
			if not D.inside(px, pz) or px * px + pz * pz < 90.25:
				continue
			var i := D.cell(px, pz)
			if terrain[i] or too_close(i, nests, 8):
				continue
			if n == 0 and rng.next() < 0.43:
				terrain[i] = ["iron", "crystal", "titanium", "crystal", "cache"][floori(rng.next() * 5)]
			else:
				terrain[i] = kind
	for n in nests:
		terrain[n.i] = "nest"
	var field := flow(terrain, {})
	var fallback := PackedInt32Array()
	for n in nests:
		if field[n.i] >= 0:
			continue
		if fallback.is_empty():
			fallback = flow(authored, {})
		for i in approach(n.i, fallback):
			if not walkable(terrain[i]) and not authored[i]:
				terrain[i] = null
	var retain := D.Sequence.new(seed_value + 32771)
	for i in D.TOTAL:
		if terrain[i] not in ["ridge", "ruins", "pool"]:
			continue
		if not landmarks.has(i) if authored[i] else retain.next() > config.retain:
			terrain[i] = null
	if not options.get("legacy", false):
		if not options.get("classic", false):
			scatter(terrain, seed_value, "campaign")
		space_caches(terrain, authored, options, "campaign", seed_value)
	return terrain


static func dunes(seed_value: int, options: Dictionary) -> Array:
	var terrain := []
	terrain.resize(D.MAX_TILES)
	var rng := D.Sequence.new(seed_value ^ 0x765141)
	var config = D.data.maps.dunes
	var nests: Array = D.nests.dunes
	for site in D.data.sites.dunes:
		terrain[D.cell(site.x, site.z)] = site.type
	for n in nests:
		terrain[n.i] = "nest"
	var authored := terrain.duplicate()
	var roads := flow(terrain, {})
	var keep := {}
	for n in nests:
		for i in approach(n.i, roads):
			keep[i] = true
	for cluster in config.clusters:
		var x := D.js_round((2 * rng.next() - 1) * D.DUNE_R)
		var z := D.js_round((2 * rng.next() - 1) * D.DUNE_R)
		var draw := rng.next()
		var kind := "pool" if draw < 0.18 else ("ruins" if draw < 0.48 else "ridge")
		var count := 2 + floori(rng.next() * 5)
		var angle := rng.next() * PI
		for n in count:
			var u := x + D.js_round(cos(angle) * n)
			var v := z + D.js_round(sin(angle) * n + sin(n * 0.9))
			var i := D.cell(u, v)
			if i < 0 or terrain[i] or keep.has(i) or u * u + v * v < 100 or too_close(i, nests, 7):
				continue
			terrain[i] = kind
	if config.retain < 1:
		var retain := D.Sequence.new(seed_value + 32771)
		for i in terrain.size():
			if terrain[i] and not authored[i] and retain.next() > config.retain:
				terrain[i] = null
	scatter(terrain, seed_value ^ 0x765141, "dunes")
	if options.get("cacheSites") != null or not options.get("historical", false):
		space_caches(terrain, authored, options, "dunes", seed_value)
	return terrain


## The seeded ridge clusters leave the authored passes and ore aprons clear.
static func polar(seed_value: int, options: Dictionary) -> Array:
	var terrain := []
	terrain.resize(D.MAX_TILES)
	for i in D.MAX_TILES:
		if Shelf.ocean(i):
			terrain[i] = "water"
	var keep := {}
	for s in D.data.sites.polar:
		var i := D.cell(s.x, s.z)
		assert(terrain[i] == null)
		terrain[i] = s.type
		if s.type in D.ORE:
			for j in D.near[i]:
				keep[j] = true
	for n in D.nests.polar:
		terrain[n.i] = "whirlpool" if Shelf.ocean(n.i) else "nest"
	var authored := terrain.duplicate()
	var roads := flow(terrain, {})
	for n in D.nests.polar:
		for i in approach(n.i, roads, terrain):
			keep[i] = true
	var rng := D.Sequence.new(seed_value ^ 0x1976ba)
	for cluster in D.data.maps.polar.clusters:
		var x := floori(-21 + rng.next() * 30)
		var z := floori(-21 + rng.next() * 43)
		var angle := rng.next() * TAU
		var plow := rng.next() < 0.20
		var count := 1 if plow else 2 + floori(rng.next() * 4)
		for step in count:
			var i := D.cell(x + roundi(cos(angle) * step), z + roundi(sin(angle) * step))
			if i < 0 or terrain[i] or keep.has(i) or D.dist2(i, D.HOME) < 72:
				continue
			if not too_close(i, D.nests.polar, 9):
				terrain[i] = "ruins" if plow else "ridge"
	scatter(terrain, seed_value ^ 0x1976ba, "polar")
	space_caches(terrain, authored, options, "polar", seed_value)
	return terrain


## Older saves either contain explicit remaining sites or rely on the historical
## layout. Only a new expedition receives the fixed quota. Caches are walkable.
static func space_caches(terrain, authored, options, mode: String, seed_value: int):
	var keep := []
	var pending := []
	var sites = options.get("cacheSites")
	var occupied = options.get("occupied", {})
	var seen = options.get("seen", [])
	var collected = options.get("collected", [])
	for i in terrain.size():
		if terrain[i] != "cache":
			continue
		terrain[i] = null
		if sites != null:
			continue
		if authored[i] == "cache" or (i < seen.size() and seen[i]) or i in collected:
			keep.append(i)
		else:
			pending.append(i)
	if sites != null:
		for i in sites:
			if i >= 0 and i < terrain.size() and terrain[i] == null and not occupied.has(i):
				terrain[i] = "cache"
		return
	var historical: bool = options.get("historical", false)
	# Random rock rings can seal off an otherwise valid cache. Re-site only
	# new loot, using the same walkable component as the core.
	var reachable := PackedInt32Array() if historical else flow(terrain, {})
	if not historical:
		for i in keep.duplicate():
			if reachable[i] < 0:
				keep.erase(i)
				pending.append(i)
	var quota := keep.size() + pending.size() if historical else CACHE_COUNT
	var move := []
	for i in pending:
		if keep.size() >= quota:
			break
		if (historical or reachable[i] >= 0) and keep.all(func(j): return D.dist2(i, j) >= 49):
			keep.append(i)
		else:
			move.append(i)
	# Use an independent random sequence so neither ore draws nor wave spawns change.
	var rng := D.Sequence.new(seed_value ^ 0x7b3a9d)
	while keep.size() + move.size() < quota:
		move.append(floori(rng.next() * terrain.size()))
	for old in move:
		if keep.size() == quota:
			break
		var best := -1
		var score := -1
		for i in terrain.size():
			if (
				terrain[i]
				or (not historical and reachable[i] < 0)
				or (i < seen.size() and seen[i])
				or occupied.has(i)
				or D.dist2(i, D.HOME) < 90.25
				or too_close(i, D.nests[mode], 8)
			):
				continue
			var gap := 49
			for j in keep:
				gap = mini(gap, D.dist2(i, j))
			if gap == 0:
				continue
			var value: int = gap * terrain.size() * 3 - D.dist2(old, i)
			if value > score:
				score = value
				best = i
		keep.append(old if best < 0 else best)
	assert(keep.size() == quota)
	for i in keep:
		terrain[i] = "cache"


static func reveal(seen: PackedByteArray, i: int, r: float, radius: int):
	var bound := ceili(r)
	for x in range(maxi(-radius, D.xs[i] - bound), mini(radius, D.xs[i] + bound) + 1):
		for z in range(maxi(-radius, D.zs[i] - bound), mini(radius, D.zs[i] + bound) + 1):
			var j := D.cell(x, z)
			if D.dist2(i, j) <= r * r:
				seen[j] = 1


static func vision(buildings: Dictionary, radius: int, lesson := false, exclude := -1) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize((2 * radius + 1) * (2 * radius + 1))
	reveal(seen, D.HOME, D.rules.trainingVision if lesson else D.rules.vision, radius)
	var pending := buildings.values().filter(
		func(b): return b.type == "beacon" and b.i != exclude and D.standing(b)
	)
	var previous := -1
	while previous != pending.size():
		previous = pending.size()
		for j in range(previous - 1, -1, -1):
			var b = pending[j]
			if seen[b.i] or b.get("legacyLink", false):
				reveal(seen, b.i, D.reach(b), radius)
				pending.remove_at(j)
	if lesson:
		for i in seen.size():
			if not in_pass(i):
				seen[i] = 0
	return seen


static func walkable(kind) -> bool:
	return not kind or kind == "nest" or kind == "cache" or kind in WATER


static func flow(terrain: Array, buildings: Dictionary, block := -1) -> PackedInt32Array:
	var n := terrain.size()
	var field := PackedInt32Array()
	field.resize(n)
	field.fill(-1)
	var q := PackedInt32Array()
	q.resize(n)
	var tail := 0
	for start in D.CORE:
		field[start] = 0
		q[tail] = start
		tail += 1
	var head := 0
	while head < tail:
		var i := q[head]
		head += 1
		# Reverse search: a swimmer may land, never leave the shelf again.
		var sea: bool = terrain[i] in WATER
		var cost := field[i] + 1
		for j in D.near[i]:
			if j >= n or field[j] >= 0 or j == block:
				continue
			if sea and terrain[j] not in WATER:
				continue
			if buildings.has(j) or not walkable(terrain[j]):
				continue
			field[j] = cost
			q[tail] = j
			tail += 1
	return field


## Only real obstacles count. An enemy already moving between tiles must
## still be able to finish that step and reach the core from either end.
static func placement(g, sites: Dictionary, i: int) -> Dictionary:
	var field := flow(g.terrain, sites, i)
	for n in g.nests:
		if field[n.i] < 0:
			return {"error": "不能封死通路，请为虫群留出缺口"}
	for e in g.enemies:
		if e.hp <= 0:
			continue
		if e.from == i or e.to == i:
			return {"error": "虫群正在经过此处"}
		if field[e.from] < 0 or field[e.to] < 0:
			return {"error": "不能封死通路，请为虫群留出缺口"}
	return {"field": field}


static func next_tile(i: int, field: PackedInt32Array, prev := -1, terrain := []) -> int:
	var value := field[i] - 1
	if value < 0:
		return -1
	var straight := D.cell(2 * D.xs[i] - D.xs[prev], 2 * D.zs[i] - D.zs[prev]) if prev >= 0 else -1
	var next := -1
	var nearest := 99999
	for n in D.near[i]:
		if n >= field.size() or field[n] != value:
			continue
		if terrain and terrain[n] in WATER and terrain[i] not in WATER:
			continue
		if n == straight:
			return n
		var d := D.dist2(n, D.HOME)
		if d < nearest:
			nearest = d
			next = n
	return next


static func approach(i: int, field: PackedInt32Array, terrain := []) -> Array:
	if field[i] < 0:
		return []
	var route := [i]
	while field[i] > 0:
		i = next_tile(i, field, route[-2] if route.size() >= 2 else -1, terrain)
		if i < 0:
			break
		route.append(i)
	return route
