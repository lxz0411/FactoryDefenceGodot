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


func throughput(plant, tier, source, distance := 1):
	var g = Rig.make(plant, tier, source, distance)
	var key = D.recipes[plant].output
	var site = g.buildings[D.cell(-3, 2)]
	var rates = 0.0
	for b in g.plants:
		if b.type == "mine":
			rates += b.amount / b.cycle
	var count = g.count(plant)
	var potential = minf(count * site.amount / site.cycle, rates * site.amount / D.recipes[plant].required)
	if key != "metal":
		var reported = Industry.rates(g)[key]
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
				check(absf(rich_shared - normal * 2) < .01, "one rich deposit supplies both")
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
	check(factory.amount == 3.975 and D.recipes.foundry.required == 1, "3 / 2 times 2.65")
	Rig.fill(g, 1.4)
	check(g.transit.titanium == 3.1 and factory.incoming == 3.1, "fractional ore in flight")
	var copy = Battle.restore(D.numbers(JSON.parse_string(JSON.stringify(g.save(), "", false, true))))
	check(copy and copy.transit.titanium == 3.1 and copy.buildings[613].incoming == 3.1,
		"fractional reservation after JSON save")
	if not copy:
		return
	Rig.fill(copy, 1.7)
	check(copy.transit.metal == 3.975 and copy.stock.titanium == 1.1, "fractional cargo and two inputs")
	var before = copy.stock.metal
	copy.update_world()
	Rig.fill(copy, .9)
	check(is_equal_approx(copy.stock.metal - before, 3.975), "material credited once across pipe rebuild")
	g.rich[mine.i] = true
	g.core_level = 4
	g.update_world()
	check(mine.amount == 4.7895 and factory.amount == 4.09425, "core, level and grade applied once")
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


func costs():
	var expected = {
		"gun": [1, 1, 2, 3], "mortar": [5, 7, 10, 14], "quake": [5, 8, 12, 16],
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
