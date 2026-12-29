## Finite storage, production, batch reservations and network throughput.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Pipes := preload("res://sim/pipes.gd")
const Lesson := preload("res://sim/lesson.gd")


## Keep the same one-time rounding of combined warehouse capacity in the
## inspector. A preview never redistributes ore bins or reserves a packet.
static func warehouse(g, plant = null, level := 0, buffers = null) -> Dictionary:
	var bank: Dictionary = D.data.capacity.duplicate()
	var metal = D.data.stages[g.mode].metal
	bank.metal = maxi(bank.metal, Lesson.intake() if metal == null else metal)
	for i in g.buildings:
		var b = g.buildings[i]
		var input = D.types[b.type].get("input")
		if input:
			if buffers != null:
				buffers[input].append(b)
			var recipe = D.recipes[b.type]
			var target = level if plant != null and b.i == plant.i else b.level
			bank[recipe.output] += recipe.capacity * target
			if b.has("legacyStorage"):
				var previous: int = {"ammo": 84, "power": 140, "foundry": 30}[b.type]
				bank[recipe.output] += maxi(0, previous - recipe.capacity) * b.legacyStorage
		if b.type == "depot" and D.data.depotSpace.has(b.get("cargo")):
			bank[b.cargo] += D.data.depotSpace[b.cargo] * b.get("legacyBins", 1)
	for key in bank:
		bank[key] = D.expand(bank[key], g.core_level)
	return bank


static func projected_storage(g, b, level: int) -> int:
	var amount = warehouse(g, b, level)[b.output]
	return maxi(amount, D.GM_STOCK) if g.gm else amount


static func capacity(g) -> Dictionary:
	var buffers := {}
	for key in D.ORE:
		buffers[key] = []
	var bank := warehouse(g, null, 0, buffers)
	var incoming := {}
	for p in g.packets:
		if p.key in D.ORE and p.get("path") and p.n > 0:
			var dest = p.path[-1]
			incoming[dest] = D.precise(incoming.get(dest, 0) + p.n)
	for key in D.ORE:
		var plants = buffers[key]
		var recipe = D.recipes[D.data.processors[key]]
		# Allocate whole storage slots regardless of fractional batch consumption.
		var required: int = recipe.required
		var available: int = bank[key]
		var assigned := 0
		var valid := true
		for b in plants:
			bank[key] += Pipes.input_storage(b, g.core_level)
			if not b.get("extra") is int or b.extra < 0 or b.extra % required != 0:
				valid = false
			else:
				assigned += b.extra
		if valid and assigned == available:
			continue
		# Existing goods stay in their original bin. Redistribute free slots only.
		for b in plants:
			var base := Pipes.input_storage(b, g.core_level)
			var used = D.precise(b.get("buffer", 0) + incoming.get(b.i, 0))
			b.extra = mini(available, maxi(0, required * ceili(float(used - base) / required)))
			available -= b.extra
		for j in plants.size():
			var share := mini(available, required * ceili(float(available) / required / (plants.size() - j)))
			plants[j].extra += share
			available -= share
	if g.gm:
		for key in bank:
			bank[key] = maxi(bank[key], D.GM_STOCK)
	return bank


static func set_cargo(g, i, key) -> String:
	var b = g.buildings.get(i)
	if g.ended or not b or b.type != "depot" or key not in D.data.depotSpace:
		return "请选择仓库和储存物资"
	if not D.standing(b):
		return "仓库已被摧毁，请先维修"
	if b.get("cargo") == key:
		return ""
	b.cargo = key
	g.cap = capacity(g)
	Pipes.rebuild(g)
	g.revision += 1
	g.publish(
		"cargo",
		{
			"i": i,
			"key": key,
			"amount": D.expand(D.data.depotSpace[key] * b.get("legacyBins", 1), g.core_level)
		}
	)
	return ""


## Pipes are undirected and end at the core. All mines of one ore in a
## connected component therefore see the same set of receiving plants.
## A refit preview includes paid jobs on the entire line, but no stored ore.
static func _lines(g, preview = null, target := 0) -> Array:
	var groups := {}
	for mine in g.plants:
		if mine.type != "mine" or not mine.linked or mine.off or not D.standing(mine):
			continue
		if preview == null and mine.get("upgrade"):
			continue
		if preview != null and mine.output != D.recipes[preview.type].input:
			continue
		var receivers := []
		var id := D.MAX_TILES
		for path in mine.routes:
			var plant = g.buildings[path[-1]]
			if plant.route and (preview != null or not plant.get("upgrade")):
				receivers.append(plant)
				id = mini(id, plant.i)
		if not receivers:
			continue
		if not groups.has(id):
			var demand := 0.0
			for b in receivers:
				var level: int = b.level
				if preview != null:
					level = target if b.i == preview.i else D.planned_level(b)
				demand += D.ore_cost(b.type, level) / b.cycle
			groups[id] = {"receivers": receivers, "input": 0.0, "demand": demand}
		var amount: float = mine.amount
		if preview != null:
			amount = Pipes.production_amount(g, mine, D.planned_level(mine))
		groups[id].input += amount / mine.cycle
	return groups.values()


static func supply_fraction(g, plant, target: int) -> float:
	for line in _lines(g, plant, target):
		for b in line.receivers:
			if b.i == plant.i:
				return minf(1.0, line.input / line.demand)
	return 0.0


static func rates(g) -> Dictionary:
	var result := {}
	for key in ["ammo", "power"]:
		result[key] = {"output": 0.0, "capacity": 0.0, "input": 0.0, "required": 0.0, "usage": 0.0}
	for b in g.plants:
		if b.off or not D.standing(b) or b.get("upgrade") or not b.route or b.output not in result:
			continue
		var rate = result[b.output]
		rate.capacity += b.amount / b.cycle
		rate.required += D.ore_cost(b.type, b.level) / b.cycle
	for line in _lines(g):
		var rate = result.get(line.receivers[0].output)
		if not rate:
			continue
		rate.input += line.input
		var fraction := minf(1.0, line.input / line.demand)
		for b in line.receivers:
			rate.output += b.amount / b.cycle * fraction
	for b in g.guns:
		if b.off or not D.standing(b) or b.get("upgrade"):
			continue
		var t = D.types[b.type]
		result[t.resource].usage += D.shot_cost(b) * D.burst_size(b) / D.volley_time(b)
	return result


static func salvaging(g) -> bool:
	if g.teaching or g.smelting or g.stock.metal >= D.types.mine.cost or g.phase != "prep":
		return false
	for b in g.plants:
		if D.standing(b) and b.get("upgrade") and (b.output == D.recipes.foundry.input or b.type == "foundry"):
			return false
	return true


static func has_input(g, b) -> bool:
	if b.get("loaded", false):
		return true
	var available: float = b.buffer
	if g.gm:
		available += g.gm.reserve[D.recipes[b.type].input]
	return D.precise(available) >= D.ore_cost(b.type, b.level)


static func batch_output(g, b) -> float:
	if b.has("batchLevel"):
		return Pipes.production_amount(g, b, b.batchLevel)
	return b.amount


static func status(g, b) -> String:
	if not D.standing(b):
		return "wreck"
	if b.get("upgrade"):
		return "upgrading"
	if b.off:
		return "off"
	var t = D.types[b.type]
	if b.type == "depot" and not b.get("cargo"):
		return "unassigned"
	if t.group == 0:
		if not b.route:
			return "return" if t.get("input") else "unlinked"
		if not t.get("input"):
			if Pipes.can_ship(g, b):
				return "running"
			for path in b.routes:
				if not g.buildings[path[-1]].get("upgrade"):
					return "full"
			return "waiting"
		if batch_output(g, b) > g.free_space(b.output) + D.EPS:
			return "full"
		if not has_input(g, b):
			return "starved"
		return "running"
	if t.get("resource"):
		if g.stock[t.resource] < D.shot_cost(b):
			return "empty"
		return "cool" if b.cd > 0 else "ready"
	return "online"


static func step(g, dt: float):
	if salvaging(g):
		g.credit("metal", minf(dt * D.rules.salvageRate, D.types.mine.cost - g.stock.metal))
	for k in range(g.packets.size() - 1, -1, -1):
		var p = g.packets[k]
		p.d += dt * D.rules.pipeSpeed
		if p.d >= p.path.size() - 1:
			g.transit[p.key] = D.precise(g.transit[p.key] - p.n)
			if p.key in D.ORE:
				var target = g.buildings[p.path[-1]]
				target.incoming = D.precise(target.incoming - p.n)
				target.buffer = D.precise(target.buffer + p.n)
			g.credit(p.key, p.n)
			g.packets.remove_at(k)
	for b in g.plants:
		var work: float = dt / b.cycle
		var parts := ceili(work)
		var input = D.types[b.type].get("input")
		for j in parts:
			if status(g, b) != "running":
				break
			if input and not b.get("loaded", false):
				var required := D.ore_cost(b.type, b.level)
				var local = minf(b.buffer, required)
				b.buffer = D.precise(b.buffer - local)
				if g.gm and local < required:
					g.gm.reserve[input] = D.precise(g.gm.reserve[input] - (required - local))
				g.stock[input] = D.precise(g.stock[input] - required)
				b.loaded = true
			b.progress += work / parts
			if b.progress + 1e-8 < 1:
				continue
			b.progress = maxf(0, b.progress - 1)
			ship(g, b, input != null)
			if input:
				# Pre-v13 factories could have charged two units for an unfinished job.
				b.loaded = b.get("prepaid", false)
				if b.loaded:
					b.erase("prepaid")
				else:
					b.erase("batchLevel")


static func ship(g, b, processed: bool):
	if processed:
		_dispatch(g, b, b.route, batch_output(g, b))
		return
	for packet in Pipes.distribute(g, b):
		var dest = g.buildings[packet.path[-1]]
		dest.incoming = D.precise(dest.incoming + packet.n)
		_dispatch(g, b, packet.path, packet.n)


static func _dispatch(g, b, path: Array, cargo: float):
	b.done = D.precise(b.done + cargo)
	g.transit[b.output] = D.precise(g.transit[b.output] + cargo)
	g.packets.append({"key": b.output, "path": path, "d": 0.0, "n": cargo})
