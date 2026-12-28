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
			bank[recipe.output] += recipe.capacity * (level if plant != null and b.i == plant.i else b.level)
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
			incoming[dest] = incoming.get(dest, 0) + p.n
	for key in D.ORE:
		var plants = buffers[key]
		var recipe = D.recipes[D.data.processors[key]]
		var required: int = recipe.required
		var available: int = bank[key]
		var assigned := 0
		var valid := true
		for b in plants:
			bank[key] += D.expand(recipe.buffer * b.level, g.core_level)
			if not b.get("extra") is int or b.extra < 0 or b.extra % required != 0:
				valid = false
			else:
				assigned += b.extra
		if valid and assigned == available:
			continue
		# Existing goods stay in their original bin. Redistribute free slots only.
		for b in plants:
			var base := D.expand(recipe.buffer * b.level, g.core_level)
			var used = b.get("buffer", 0) + incoming.get(b.i, 0)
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
	if b.hp <= 0:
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


static func rates(g) -> Dictionary:
	var groups := {}
	var result := {}
	for key in ["ammo", "power"]:
		result[key] = {"output": 0.0, "capacity": 0.0, "input": 0.0, "required": 0.0, "usage": 0.0}
	for b in g.plants:
		if b.off or b.hp <= 0 or b.get("upgrade"):
			continue
		if b.type != "mine":
			var rate = result.get(b.output)
			if rate and b.route:
				rate.capacity += b.amount / b.cycle
				rate.required += D.recipes[b.type].required / b.cycle
			continue
		if not b.linked or b.output == D.recipes.foundry.input:
			continue
		var receivers := []
		var id := D.MAX_TILES
		for path in b.routes:
			var f = g.buildings[path[-1]]
			if not f.get("upgrade") and f.route:
				receivers.append(f)
				id = mini(id, f.i)
		if not receivers:
			continue
		if not groups.has(id):
			groups[id] = {"receivers": receivers, "input": 0.0}
		groups[id].input += b.amount / b.cycle
	for group in groups.values():
		var f = group.receivers[0]
		var rate = result[f.output]
		rate.input += group.input
		var output := 0.0
		for b in group.receivers:
			output += b.amount / b.cycle
		rate.output += minf(output, group.input * f.amount / D.recipes[f.type].required)
	for b in g.guns:
		if b.off or b.hp <= 0 or b.get("upgrade"):
			continue
		var t = D.types[b.type]
		result[t.resource].usage += D.shot_cost(b) * D.burst_size(b) / D.volley_time(b)
	return result


static func salvaging(g) -> bool:
	if g.teaching or g.smelting or g.stock.metal >= D.types.mine.cost or g.phase != "prep":
		return false
	for b in g.plants:
		if b.get("upgrade") and (b.output == D.recipes.foundry.input or b.type == "foundry"):
			return false
	return true


static func has_input(g, b) -> bool:
	var recipe = D.recipes[b.type]
	return b.get("loaded", false) or b.buffer + (g.gm.reserve[recipe.input] if g.gm else 0) >= recipe.required


static func status(g, b) -> String:
	if b.hp <= 0:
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
			if Pipes.shipment(g, b):
				return "running"
			for path in b.routes:
				if not g.buildings[path[-1]].get("upgrade"):
					return "full"
			return "waiting"
		if b.amount > g.free_space(b.output):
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
			g.transit[p.key] -= p.n
			if p.key in D.ORE:
				var target = g.buildings[p.path[-1]]
				target.incoming -= p.n
				target.buffer += p.n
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
				var required = D.recipes[b.type].required
				var local = mini(b.buffer, required)
				b.buffer -= local
				if local < required:
					g.gm.reserve[input] -= required - local
				g.stock[input] -= required
				b.loaded = true
			b.progress += work / parts
			if b.progress + 1e-8 < 1:
				continue
			b.progress = maxf(0, b.progress - 1)
			b.loaded = false
			b.done += b.amount
			var path := Pipes.shipment(g, b)
			g.transit[b.output] += b.amount
			if not input:
				g.buildings[path[-1]].incoming += b.amount
			g.packets.append({"key": b.output, "path": path, "d": 0.0, "n": b.amount})
