## A ruin is still owned and repairable, but has no collision or active systems.
extends "res://tests/arsenal.gd"
const Terrain := preload("res://sim/terrain.gd")
const Supply := preload("res://tests/supply_rig.gd")


func knock_down(g, b):
	Hull.shock(g, D.xs[b.i], D.zs[b.i], 0.1, b.maxHp)
	expect(b.hp == 0 and g.status(b) == "wreck", "destroy " + b.type)


func corridors():
	var i := D.cell(-2, 0)
	var source := D.cell(-3, 0)
	for kind in ["wall", "gun", "ammo", "power", "foundry", "mine", "repair", "beacon", "depot"]:
		var g = arena()
		var b = place(g, kind, -2, 0)
		var detour = g.field[source]
		expect(g.field[i] == -1 and detour > 2, "intact obstacle " + kind)
		Hull.shock(g, -2, 0, .1, 99)
		expect(b.hp == 1 and g.field[source] == detour and g.status(b) != "wreck", "damage " + kind)
		knock_down(g, b)
		expect(g.field[i] == 1 and g.field[source] == 2, "shortest path opens through " + kind)
		expect(Terrain.next_tile(source, g.field) == i, "next movement enters wreck " + kind)
		expect(g.preview(i, "wall").has("error"), "ruin retains its site " + kind)
		b.hp = b.maxHp - 1
		Hull.step(g, D.TICK)
		expect(g.field[i] == 1 and g.status(b) == "wreck", "no early collision " + kind)
		b.hp = b.maxHp
		Hull.step(g, D.TICK)
		expect(g.field[i] == -1 and g.field[source] == detour, "full repair blocks " + kind)
		expect(g.status(b) != "wreck", "full repair revives " + kind)
		expect(g.events.filter(func(ev): return ev.kind == "restored").size() == 1, "one event " + kind)


func traffic():
	var g = arena()
	var b = place(g, "wall", -2, 0)
	knock_down(g, b)
	var start := D.cell(-3, 0)
	if g.field[b.i] < 0:
		expect(false, "missing breach")
		return
	g.spawn({"type": "crawler", "source": start, "offset": 0., "v": 1.0})
	var e = g.enemies[0]
	expect(e.to == b.i, "enter breach")
	b.hp = b.maxHp
	Hull.step(g, D.TICK)
	expect(g.status(b) == "wreck" and g.field[b.i] > 0, "reserved next cell stays clear")
	var restored = reload_state(g)
	expect(restored and restored.field[b.i] > 0 and restored.status(restored.buildings[b.i]) == "wreck",
		"save during occupied repair")
	for j in 25:
		g.step()
	expect(e.from == b.i and e.to in D.CORE and g.field[b.i] > 0, "leave by the original edge")
	for j in 25:
		g.step()
	expect(g.lost == 1 and g.enemies.is_empty() and g.field[b.i] == -1, "no trapping, automatic closure")
	expect(g.events.filter(func(ev): return ev.kind == "restored").size() == 1, "single reopening")


func service():
	var g = arena()
	var b = place(g, "gun", -2, 0)
	var station = place(g, "repair", -2, 1)
	var victim = target(g, "crawler", -3, 0)
	victim.to = D.cell(-3, 1)
	knock_down(g, b)
	for second in 6:
		Hull.step(g, 1.)
		expect(b.hp == 15 * (second + 1) and g.status(b) == "wreck", "three drones at " + str(second + 1))
		Weapons.engage(g, .1)
		expect(victim.hp == victim.max and b.cd == 0 and g.field[b.i] == 1, "no shot while repairing")
		expect(g.upgrade(b.i) != "" and g.set_priority(b.i, "strong") != "", "no commands while wrecked")
		if second == 1:
			var copy = reload_state(g)
			expect(copy and copy.buildings[b.i].hp == 30 and copy.status(copy.buildings[b.i]) == "wreck"
				and copy.field[b.i] == 1, "repair persists through reload")
	Hull.step(g, 1.)
	Weapons.engage(g, .1)
	expect(b.hp == 100 and victim.hp < victim.max and g.field[b.i] < 0, "can shoot again at full")
	knock_down(g, station)
	station.hp = 99
	b.hp = 25
	Hull.step(g, 1.)
	expect(b.hp == 25 and not station.drones, "disabled workshop cannot launch drones")
	station.hp = station.maxHp
	Hull.step(g, 1.)
	expect(b.hp == 40, "workshop back in service")


func workshops():
	var g = arena()
	var station = place(g, "repair", -2, 0)
	var i = station.i
	station.wall = Hull.building(i, "wall")
	station.hp = 20
	Hull.shock(g, -2, 0, .1, 20)
	expect(g.field[i] < 0 and station.wall.hp == 80, "wall below destroyed station blocks")
	knock_down(g, station)
	expect(g.field[i] > 0, "both layers destroyed")
	station.hp = 50
	station.wall.hp = 40
	Hull.step(g, D.TICK)
	expect(g.field[i] > 0 and not station.drones, "both layers under repair")
	station.hp = 100
	Hull.step(g, D.TICK)
	expect(g.field[i] < 0 and station.wall.wreck, "live station still blocks")
	expect(g.sell(i) == "" and g.field[i] > 0, "removing live station reveals broken wall")
	expect(g.buildings[i].type == "wall" and g.buildings[i].hp == 40, "underlying wall retained")


## Two approaches to the core share an entrance. A collapsed wall in the
## shorter lane must never authorize closing the longer one.
func lane_map(extra := false):
	var g = Battle.new(712, "campaign", {"towers": ["gun", "arc"], "tactics": ["repair", "depot"]})
	g.terrain.fill("ridge")
	for i in D.CORE:
		g.terrain[i] = null
	var source := D.cell(-5, 0)
	g.nests = [{"i": source}]
	g.terrain[source] = "nest"
	g.plan.sources = g.nests
	for x in range(-4, -1):
		for z in range(-1 if extra else 0, 2):
			g.terrain[D.cell(x, z)] = null
	g.update_world(true)
	g.stock.metal = 450
	return g


func reserve_lanes():
	var g = lane_map()
	var entry = g.nests[0].i
	var middle := D.cell(-2, 0)
	var exit := D.cell(-2, 1)
	expect(not g.build(middle, "wall"), "first lane may close")
	var wall = g.buildings[middle]
	var detour = g.field[entry]
	expect(g.preview(exit, "wall").get("error", "").contains("封死"), "last gap protected before hit")
	knock_down(g, wall)
	expect(g.field[entry] < detour and middle in g.routes()[0], "shorter lane is used now")
	for hp in [0, 1, 99]:
		wall.hp = hp
		Hull.step(g, D.TICK)
		var balance = g.stock.metal
		for kind in ["wall", "gun", "power", "repair"]:
			expect(g.preview(exit, kind).get("error", "").contains("封死"), "preview protects gap " + kind)
			expect(g.build(exit, kind).contains("封死"), "command protects gap " + kind)
		var result = Battle.Construction.lay_walls(g, [exit])
		expect(result.filled == [] and result.skipped == [exit], "drag cannot close the last gap")
		expect(not g.buildings.has(exit) and balance == g.stock.metal, "no cost for rejected construction")
	wall.hp = wall.maxHp
	Hull.step(g, D.TICK)
	expect(g.field[entry] == detour and exit in g.routes()[0], "normal detour returns")
	g = lane_map(true)
	expect(not g.build(middle, "wall"), "center wall in three lanes")
	wall = g.buildings[middle]
	knock_down(g, wall)
	var top := D.cell(-2, -1)
	expect(not g.preview(top, "wall").get("error") and not g.preview(exit, "wall").get("error"),
		"either outer lane allowed alone")
	var batch = Battle.Construction.lay_walls(g, [top, middle, exit])
	expect(batch.filled == [top] and batch.price == D.types.wall.cost and exit in batch.skipped,
		"drag checks all previous candidates together")
	expect(not g.preview(D.cell(-3, -1), "gun").get("error"), "unrelated construction still works")
	wall.hp = wall.maxHp
	Hull.step(g, D.TICK)
	expect(exit in g.routes()[0], "third lane remains after repairs")


func multiple_breaches():
	var g = lane_map(true)
	var upper = D.cell(-2, -1)
	var middle = D.cell(-2, 0)
	var lower = D.cell(-2, 1)
	g.build(upper, "wall")
	g.build(middle, "gun")
	Hull.shock(g, -2, 0, 1., 100)
	expect(g.field[middle] > 0 and g.field[upper] > 0, "both gaps open together")
	expect(g.build(lower, "wall").contains("封死"), "all destroyed sites reserved at once")
	g.spawn({"type": "crawler", "source": D.cell(-3, 0), "offset": 0., "v": 1.})
	var enemy = g.enemies[0]
	enemy.from = D.cell(-3, -1)
	enemy.to = upper
	expect(g.build(upper, "repair").contains("正在经过"), "cannot mount over an occupied broken wall")
	expect(not g.preview(D.cell(-4, -1), "gun").get("error"), "a crossing enemy allows unrelated builds")
	g.buildings[upper].hp = 100
	g.buildings[middle].hp = 100
	Hull.step(g, D.TICK)
	expect(g.field[middle] < 0 and g.field[upper] > 0, "only the occupied site waits")
	g.enemies.clear()
	Hull.step(g, D.TICK)
	expect(g.field[upper] < 0 and lower in g.routes()[0], "second repair safely closes")
	g = lane_map()
	var mine = place(g, "mine", -2, 0)
	knock_down(g, mine)
	g.spawn({"type": "crawler", "source": D.cell(-3, 0), "offset": 0., "v": 1.})
	expect(g.sell(middle).contains("正在经过") and g.buildings.has(middle), "cannot expose ore under a unit")
	g.enemies.clear()
	expect(g.sell(middle) == "" and g.field[middle] < 0 and not g.buildings.has(middle), "uncovered ore blocks")


func industry_hulls():
	for kind in ["mine", "ammo", "power", "foundry"]:
		var g = Battle.new(712)
		var i = g.terrain.find("iron") if kind == "mine" else D.cell(-2, 0)
		var b = Hull.building(i, kind)
		g.buildings[i] = b
		g.update_world()
		expect(b.hp == 100 and b.maxHp == 100, "base 100 " + kind)
		b.hp = 80
		Hull.promote(b)
		expect(b.hp == 180 and b.maxHp == 200, "upgrade retains damage " + kind)
		Hull.promote(b)
		expect(b.hp == 280 and b.maxHp == 300, "next level adds another 100 " + kind)
		for hp in [120, 94, 0]:
			var save = g.save()
			save.version = 13
			save.buildings[0].hp = hp
			save.buildings[0].maxHp = 120
			var restored = Battle.restore(save)
			expect(restored != null, "old save for " + kind)
			if not restored:
				continue
			var migrated = restored.buildings[i]
			expect(migrated.maxHp == 300 and migrated.hp == (hp + 180 if hp else 0), "preserve lost HP " + kind)
			var again = reload_state(restored)
			expect(again and again.buildings[i].hp == migrated.hp, "no repeated bonus " + kind)

func damaged_networks():
	for kind in ["ammo", "power", "foundry"]:
		var g = Supply.make(kind, 2, "plain")
		var factory = g.buildings[D.cell(-3, 2)]
		var mine = g.buildings[D.cell(-4, 2)]
		factory.buffer = 2.
		g.update_world()
		knock_down(g, factory)
		factory.hp = 199
		Hull.step(g, 1.)
		Industry.step(g, 3.)
		expect(not mine.linked and not mine.routes and factory.buffer == 2., "no ore sent to wreck " + kind)
		expect(factory.done == 0 and factory.progress == 0, "no stalled output " + kind)
		factory.hp = 200
		Hull.step(g, 1.)
		Industry.step(g, 1.)
		expect(mine.linked and factory.done > 0, "line resumes on full repair " + kind)
		knock_down(g, mine)
		mine.hp = 1
		Hull.step(g, 1.)
		Industry.step(g, 2.)
		expect(not factory.fed and mine.done == 0, "damaged mine stays offline " + kind)
		mine.hp = 200
		Hull.step(g, 1.)
		Industry.step(g, 2.)
		expect(factory.fed and mine.done > 0, "mine reconnects " + kind)


func support_systems():
	var g = Battle.new(712)
	var i := D.cell(-5, 0)
	var outer := D.cell(-10, 0)
	var scanner = Hull.building(i, "beacon")
	g.buildings[i] = scanner
	g.update_world(true)
	expect(g.seen[outer] == 1, "beacon active")
	knock_down(g, scanner)
	scanner.hp = 50
	Hull.step(g, D.TICK)
	expect(not g.seen[outer], "partial repair cannot reveal fog")
	Hull.shock(g, -5, 0, .1, 75)
	expect(g.events.filter(func(ev): return ev.kind == "wreck").size() == 1, "no duplicate destruction")
	scanner.hp = 100
	Hull.step(g, D.TICK)
	expect(g.seen[outer] == 1, "beacon back at full health")
	var depot = place(g, "depot", -3, 0)
	knock_down(g, depot)
	depot.hp = 1
	Hull.step(g, D.TICK)
	expect(Industry.set_cargo(g, depot.i, "ammo") != "", "no warehouse orders while repairing")
	var b = place(g, "gun", -2, 0)
	expect(not g.upgrade(b.i), "queue before damage")
	knock_down(g, b)
	b.hp = 99
	g.grant_supply()
	expect(b.level == 1 and b.upgrade.remaining == 2., "grant does not revive ruins")
	b.hp = 100
	Hull.step(g, D.TICK)
	expect(b.level == 2 and b.hp == 200, "instant order finishes once restored")
	var invalid = g.save()
	invalid.buildings[0].wreck = "no"
	expect(Battle.restore(invalid) == null, "validate persisted wreck state")


func skipped_repairs():
	for seconds in [6.5, 7.5, 9.5]:
		var g = Battle.new(712, "dunes")
		var b = place(g, "gun", -2, 0)
		place(g, "repair", -2, 2)
		expect(g.upgrade(b.i) == "", "paid before damage")
		knock_down(g, b)
		g.next_in = seconds
		var other = reload_state(g)
		g.start_wave()
		for j in roundi(seconds / D.TICK):
			other.step()
		var real = other.buildings[b.i]
		expect(real.hp == b.hp and real.get("wreck") == b.get("wreck"), "skip gives same HP")
		expect(real.level == b.level and real.has("upgrade") == b.has("upgrade"), "same job after skip")
		if b.has("upgrade") and real.has("upgrade"):
			close(real.upgrade.remaining, b.upgrade.remaining, "skip gives same timer")
			close(real.upgrade.duration, b.upgrade.duration, "same paid duration")
		expect(g.field == other.field, "skip keeps the same route")
		if seconds < 7:
			expect(b.hp == 90 and b.upgrade.remaining == 2. and g.field[b.i] > 0, "still destroyed")
		elif seconds < 9:
			expect(b.hp == 100 and g.field[b.i] < 0, "blocks again")
			close(b.upgrade.remaining, 1.5, "only time after full repair advances work")
		else:
			expect(b.level == 2 and b.hp == 200, "work completes after seven plus two seconds")


func _init():
	corridors()
	traffic()
	service()
	workshops()
	reserve_lanes()
	multiple_breaches()
	industry_hulls()
	damaged_networks()
	support_systems()
	skipped_repairs()
	print("FAIL" if failures else "PASS", " ", checks, " wreck checks, ", failures, " failures")
	quit(1 if failures else 0)
