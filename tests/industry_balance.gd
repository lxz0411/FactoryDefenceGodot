## Balance contracts independent of the campaign replay. All throughput
## measurements use packets, recipes, finite bins and the real fixed tick.
extends SceneTree
const D := preload("res://sim/catalog.gd")
const Battle := preload("res://sim/battle.gd")
const Terrain := preload("res://sim/terrain.gd")
const Industry := preload("res://sim/industry.gd")
const Pipes := preload("res://sim/pipes.gd")
const Rig := preload("res://tests/supply_rig.gd")
var checks := 0
var failures := 0


func check(ok, label):
	checks += 1
	if not ok:
		failures += 1
		if failures < 12:
			push_error(label)


func deposits(mode, world_seed):
	var g = Battle.new(world_seed, mode)
	var where = mode + " " + str(world_seed)
	var counts = {}
	var reachable = Terrain.flow(g.terrain, {})
	for i in g.rich:
		var kind = g.terrain[i]
		counts[kind] = counts.get(kind, 0) + 1
		check(D.dist2(i, D.HOME) >= 100 and not g.seen[i], "remote rich mine " + where)
		var access = false
		for j in D.near[i]:
			if j < reachable.size() and reachable[j] >= 0 and g.terrain[j] in [null, "cache"]:
				access = true
		check(access and kind in D.ORE, "reachable mine " + where)
		check(g.ore_name(i).ends_with("富矿") and g.mining_bonus(i) == 1.5, "grade " + where)
	check(counts == {"iron": 2, "titanium": 2, "crystal": 2}, "grade counts " + where)
	var state = g.save()
	state.collected = state.cacheSites
	state.cacheSites = []
	var copy = Battle.restore(state)
	check(copy and copy.rich == g.rich, "caches do not move rich mines " + where)
	if copy:
		var second = Battle.restore(copy.save())
		check(second and second.rich == copy.rich, "grade persisted " + where)


func throughput(plant, tier, source, distance := 1, mine_level := 0):
	var g = Rig.make(plant, tier, source, distance)
	if mine_level:
		for b in g.plants:
			if b.type == "mine":
				b.level = mine_level
		g.update_world()
	var key = D.recipes[plant].output
	var site = g.buildings[D.cell(-3, 2)]
	var rates = 0.0
	for b in g.plants:
		if b.type == "mine":
			rates += b.amount / b.cycle
	var count = g.count(plant)
	var required := D.ore_cost(plant, tier)
	var potential = minf(count * site.amount / site.cycle, rates * site.amount / required)
	var fraction = Industry.supply_fraction(g, site, tier)
	check(is_equal_approx(fraction * count * site.amount / site.cycle, potential), "sustained output " + plant)
	if key != "metal":
		var reported = Industry.rates(g)[key]
		check(is_equal_approx(reported.required, count * required / site.cycle), "per-level demand " + plant)
		check(absf(reported.output - potential) < 0.0001, "panel agrees with output " + plant)
	check(not site.has("boost") and site.cycle == 1., "duration independent of distance")
	var delivered := 0.0
	for j in roundi(100.0 / D.TICK):
		g.stock[key] = 0
		Industry.step(g, D.TICK)
		if j >= roundi(10.0 / D.TICK):
			delivered += g.stock[key]
	var actual = delivered / 90.0
	check(absf(actual - potential) <= count * site.amount / 90.0 + 0.001, "packets " + plant + str(tier) + source)
	return actual


func recipes():
	for plant in ["ammo", "power", "foundry"]:
		for tier in [1, 3, 6]:
			var normal = throughput(plant, tier, "plain")
			var enriched = throughput(plant, tier, "rich")
			var twin = throughput(plant, tier, "pair")
			var distant = throughput(plant, tier, "plain", 5)
			print(plant, " L", tier, " /s ordinary, rich, pair, long ", [normal, enriched, twin, distant])
			check(absf(enriched - normal) < .001 and absf(normal - distant) < .001, "same full-load output")
			check(absf(twin - normal) < .001, "full processor cannot outrun its recipe")
			if tier == 6:
				var shared = throughput(plant, tier, "shared")
				var rich_shared = throughput(plant, tier, "rich_shared")
				print(plant, " L6 pair, one basic feeder ordinary/rich ", [shared, rich_shared])
				check(rich_shared > shared * 1.2, "ore grade matters with two processors")
				var basic = throughput(plant, tier, "plain", 1, 1)
				var rich_basic = throughput(plant, tier, "rich", 1, 1)
				var upgraded = throughput(plant, tier, "rich", 1, 2)
				print(plant, " L6 single, basic ordinary/rich, L2 rich ", [basic, rich_basic, upgraded])
				check(rich_shared < normal * 2 and rich_basic < normal, "insufficient basic mine " + plant)
				check(rich_basic > basic * 1.4, "rich deposit helps a single line " + plant)
				check(is_equal_approx(upgraded, normal), "upgraded rich mine saturates one plant " + plant)
		var g = Rig.make(plant, 3, "plain")
		Rig.fill(g, 90.0)
		var site = g.buildings[D.cell(-3, 2)]
		var recipe = D.recipes[plant]
		check(g.status(site) == "full" and site.buffer == 24 and g.packets.is_empty(), "finite bins")
		check(g.stock[recipe.output] <= g.cap[recipe.output], "finite output")


func inherited_storage():
	# One old plant is full above the new limit. No ore, finished stock or
	# allocated space should disappear at migration or on the next reload.
	for type in ["ammo", "power", "foundry"]:
		var live = Battle.new(712, "campaign", null, true)
		var site = D.cell(-2, 0)
		var recipe = D.recipes[type]
		var item = recipe.output
		var original = {"ammo": 84, "power": 140, "foundry": 30}[type]
		check(live.build(site, type) == "", "legacy setup " + type)
		var state = live.save()
		state.version = 11
		state.buildings[0].buffer = 40
		state.stock[recipe.input] = 40
		state.stock[item] = D.data.capacity[item] + original
		var saved = state.stock.duplicate()
		var g = Battle.restore(state)
		# Serialized whole numbers may be read back as ints while a
		# fractional-capable bin is represented as a float.
		check(g and g.stock.size() == saved.size() and saved.keys().all(func(k): return g.stock[k] == saved[k]),
			"preserve full plant " + type)
		if not g:
			continue
		var plant = g.buildings[site]
		check(g.cap[item] == saved[item] and plant.buffer == 40, "grandfathered space " + type)
		check(Industry.projected_storage(g, plant, 2) == g.cap[item] + recipe.capacity, "forecast " + type)
		check(g.upgrade(site) == "", "upgrade inherited plant " + type)
		for j in 180:
			g.step()
		check(plant.level == 2 and g.cap[item] == saved[item] + recipe.capacity, "new capacity " + type)
		check(Pipes.storage(plant, 1) == 40 + recipe.buffer, "new input bin " + type)
		var second = Battle.restore(g.save())
		check(second and second.cap == g.cap and second.stock == g.stock, "no double bonus " + type)


func yields_and_transit():
	var g = Battle.new(712, "campaign", null, true)
	check(not g.build(615, "mine") and not g.build(613, "foundry"), "real titanium source")
	check(not g.lay_pipe([615, 614, 613]).error and not g.lay_pipe([613, 612, 611, 648]).error, "foundry path")
	var mine = g.buildings[615]
	var factory = g.buildings[613]
	mine.level = 2
	factory.level = 3
	g.update_world()
	check(mine.amount == 3.1 and mine.cycle == 1.3, "2 times 1.55 in a fixed cycle")
	check(factory.amount == 2.25 and D.ore_cost("foundry", 3) == 1.5, "1.5 titanium yields 2.25")
	Rig.fill(g, 1.4)
	check(g.transit.titanium == 3.1 and factory.incoming == 3.1, "fractional ore in flight")
	var copy = Battle.restore(D.numbers(JSON.parse_string(JSON.stringify(g.save(), "", false, true))))
	check(copy and copy.transit.titanium == 3.1 and copy.buildings[613].incoming == 3.1,
		"fractional reservation after JSON save")
	if not copy:
		return
	Rig.fill(copy, 1.7)
	check(copy.transit.metal == 2.25 and copy.stock.titanium == 0.1, "fractional cargo and two inputs")
	var before = copy.stock.metal
	copy.update_world()
	Rig.fill(copy, .9)
	check(is_equal_approx(copy.stock.metal - before, 2.25), "material credited once across pipe rebuild")
	g.rich[mine.i] = true
	g.core_level = 4
	g.update_world()
	check(mine.amount == 4.7895 and factory.amount == 2.3175, "core, level and grade applied once")
	factory.buffer = 2.3
	g.update_world()
	g.grant_supply()
	check(g.stock.titanium == 9999 and g.gm.reserve.titanium == 9996.7, "grant with fractional ore")
	var granted = Battle.restore(D.numbers(JSON.parse_string(JSON.stringify(g.save(), "", false, true))))
	check(granted and granted.stock.titanium == 9999, "fractional GM reserve reload")
	var high = Rig.make("ammo", 7, "rich")
	var processor = high.buildings[D.cell(-3, 2)]
	processor.level = 1
	high.update_world()
	Rig.fill(high, 15.)
	check(processor.done > 0 and processor.buffer + processor.incoming <= Pipes.storage(processor, high.core_level),
		"large batches never block a small bin")


func old_batch():
	var g = Battle.new(712, "campaign", null, true)
	check(not g.build(613, "foundry") and not g.lay_pipe([613, 612, 611, 648]).error, "old site")
	var s = g.save()
	s.version = 12
	s.buildings[0].loaded = true
	g = Battle.restore(s)
	Rig.fill(g, 1.1)
	g = Battle.restore(g.save())
	var before = g.stock.metal
	Rig.fill(g, 3.)
	check(g.stock.metal == before + 3. and g.buildings[613].done == 3., "two ore prepaid, exactly two products")
	check(g.status(g.buildings[613]) == "starved", "no perpetual free input on reload")


func batch_costs():
	for plant in ["ammo", "power", "foundry"]:
		var intake = [1., 1.5, 2., 2.5, 3., 3.5, 4., 4.5]
		if plant == "foundry":
			intake = [1., 1.2, 1.5, 2., 2.4, 2.9, 3.5, 4.1]
		for j in intake.size():
			check(D.ore_cost(plant, j + 1) == intake[j], "batch cost " + plant + str(j + 1))
		# A real map is required for save validation. Isolate a plant from
		# miners so that only the amount put into its own bin is available.
		var g = Battle.new(712, "campaign", null, true)
		var i = D.cell(-2, 0)
		check(not g.build(i, plant) and not g.lay_pipe([i, D.cell(-1, 0)]).error, "test factory")
		check(not g.upgrade(i), "paid batch refit")
		for tick in 100:
			g.step()
		var site = g.buildings[i]
		var key = D.recipes[plant].input
		site.buffer = D.precise(intake[1] - .001)
		g.update_world()
		var before = site.buffer
		Rig.fill(g, 1.5)
		check(g.status(site) == "starved" and site.progress == 0 and site.done == 0, "wait for full batch")
		check(site.buffer == before and g.stock[key] == before, "partial stock remains accessible")
		site.buffer = intake[1]
		g.update_world()
		Rig.fill(g, .5)
		check(site.loaded and site.buffer == 0 and g.stock[key] == 0, "exact batch charged at start")
		var copy = Battle.restore(D.numbers(JSON.parse_string(JSON.stringify(g.save(), "", false, true))))
		check(copy and copy.buildings[site.i].loaded, "paid batch survives save " + plant)
		if copy:
			Rig.fill(copy, 2.)
			var restored = copy.buildings[site.i]
			check(restored.done == site.amount and copy.stock[key] == 0, "no double charge or free batch")


func paid_refit():
	var g = Battle.new(712, "campaign", null, true)
	var i = D.cell(-2, 0)
	check(not g.build(i, "ammo") and not g.lay_pipe([i, D.cell(-1, 0)]).error, "paid setup")
	var b = g.buildings[i]
	b.buffer = 3.0
	g.update_world()
	Rig.fill(g, .4)
	check(b.loaded and b.buffer == 2., "level one paid once")
	check(not g.upgrade(i) and not g.upgrade(i), "queue two refits")
	for tick in 272:
		g.step()
	check(b.level == 3 and b.get("batchLevel") == 1 and b.done == 0, "unchanged job until delivery")
	var state = g.save()
	var copy = Battle.restore(D.numbers(JSON.parse_string(JSON.stringify(state, "", false, true))))
	check(copy != null, "load an older paid recipe")
	if copy:
		Rig.fill(copy, 1.7)
		var plant = copy.buildings[i]
		check(plant.done == 6. + 15.9 and plant.buffer == 0., "old output once then new two-ore batch")
		check(not plant.has("batchLevel") and copy.status(plant) == "starved", "finished refit settles")
	state.buildings[0].batchLevel = 4
	check(not Battle.restore(state), "invalid future batch rejected")


func shared_lines():
	for plant in ["ammo", "power", "foundry"]:
		var g = Rig.make(plant, 3, "auxiliary")
		var first = g.buildings[D.cell(-3, 2)]
		var second = g.buildings[D.cell(-3, 3)]
		var mine = g.buildings[D.cell(-4, 2)]
		mine.level = 1
		g.update_world()
		var expected: float = (2.0 / 1.3) / (1.0 + D.ore_cost(plant, 3))
		check(is_equal_approx(Industry.supply_fraction(g, first, 3), expected), "shared feed " + plant)
		for j in roundi(90.0 / D.TICK):
			g.stock[first.output] = 0
			Industry.step(g, D.TICK)
		for site in [first, second]:
			var load: float = site.done / site.amount / 90.0
			check(absf(load - expected) < .03, "no starvation of either branch " + plant + str(load))
		second.off = true
		g.core_level = 2
		g.stock.metal = D.cost(mine)
		g.update_world()
		check(Industry.supply_fraction(g, first, 3) > expected, "offline plant drops out")
		var original = g.save()
		var ratio := Industry.supply_fraction(g, first, 4)
		check(ratio < 1 and g.save() == original, "preview never touches inventory or production")
		check(not g.upgrade(mine.i), "prepay mine")
		check(Industry.supply_fraction(g, first, 4) > ratio, "include pending mine upgrades")
		Battle.Hull.shock(g, D.xs[mine.i], D.zs[mine.i], .1, mine.hp)
		check(Industry.supply_fraction(g, first, 4) == 0, "ignore destroyed mines")
		var other = Rig.make(plant, 3, "parallel")
		var local = other.buildings[first.i]
		other.buildings[mine.i].off = true
		other.update_world()
		check(Industry.supply_fraction(other, local, 3) == 0, "no ore across the core")
		check(Industry.supply_fraction(other, other.buildings[D.cell(3, -2)], 3) == 1, "remote line intact")


func costs():
	var expected = {
		"gun": [1, 1, 2, 3], "mortar": [5, 7, 10, 14], "quake": [8, 8, 12, 16],
		"arc": [6, 8, 10, 12], "rail": [12, 14, 16, 18]
	}
	for type in expected:
		var b = {"type": type, "level": 1, "skills": []}
		for level in range(1, 11):
			var goal = expected[type][[1, 3, 6, 10].bsearch(level, false) - 1]
			check(D.shot_cost(b, level) == goal, "preview " + type + str(level))
			b.level = level
			check(D.shot_cost(b) == goal, "tier independent of skill selection " + type + str(level))


func _init():
	costs()
	batch_costs()
	paid_refit()
	shared_lines()
	yields_and_transit()
	old_batch()
	recipes()
	inherited_storage()
	check(Battle.new(712, "academy").rich.is_empty(), "training has ordinary sources only")
	var seeds := 48
	for arg in OS.get_cmdline_user_args():
		if arg.is_valid_int():
			seeds = maxi(seeds, int(arg))
	for mode in ["campaign", "dunes"]:
		for n in seeds:
			var world_seed = [0, 712, 2137, 4294967295][n] if n < 4 else (n * 1318931 + 0x41d62) & 0xffffffff
			deposits(mode, world_seed)
	print("FAIL " if failures else "PASS ", checks, " industry checks, ", 2 * seeds, " maps, ", failures, " failures")
	quit(int(failures > 0))
