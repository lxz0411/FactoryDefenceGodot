## Destruction permanently removes the structure. Only surviving buildings
## and the original terrain participate in placement and movement.
extends "res://tests/arsenal.gd"
const Terrain := preload("res://sim/terrain.gd")
const Supply := preload("res://tests/supply_rig.gd")


func knock_down(g, b):
	Hull.shock(g, D.xs[b.i], D.zs[b.i], .1, b.maxHp)
	expect(b.hp == 0 and not g.buildings.has(b.i), "remove " + b.type)


func corridors():
	var i := D.cell(-2, 0)
	var source := D.cell(-3, 0)
	for kind in D.towers + ["wall", "ammo", "power", "foundry", "mine", "repair", "beacon", "depot"]:
		var g = arena()
		g.terrain[i] = null
		var b = place(g, kind, -2, 0)
		var detour = g.field[source]
		var metal = g.stock.metal
		expect(g.field[i] == -1 and detour > 2, "intact obstacle " + kind)
		Hull.shock(g, -2, 0, .1, 99)
		expect(b.hp == 1 and g.field[source] == detour and g.buildings.has(i), "survives at 1 HP " + kind)
		knock_down(g, b)
		expect(g.stock.metal == metal and g.hp == D.rules.coreHP, "no refund or core damage " + kind)
		expect(not g.guns and not g.plants and not g.stations, "active lists cleared " + kind)
		expect(g.sell(i) != "" and g.upgrade(i) != "", "missing site rejects commands " + kind)
		if kind == "mine":
			expect(g.terrain[i] == "iron" and g.field[i] == -1, "deposit remains impassable")
			expect(g.field[source] == detour and g.build(i, "wall") != "", "no shortcut over ore")
			expect(not g.build(i, "mine"), "mine can be rebuilt on deposit")
		else:
			expect(g.field[i] == 1 and g.field[source] == 2, "gap opens through " + kind)
			expect(Terrain.next_tile(source, g.field) == i, "enemy enters former site " + kind)
			expect(not g.build(i, "wall"), "reuse cleared site " + kind)
		expect(g.field[i] == -1 and g.field[source] == detour, "new building blocks " + kind)


func traffic():
	var g = arena()
	var b = place(g, "gun", -2, 0)
	knock_down(g, b)
	var start := D.cell(-3, 0)
	g.spawn({"type": "crawler", "source": start, "offset": 0., "v": 1.})
	var e = g.enemies[0]
	expect(e.to == b.i and g.build(b.i, "wall").contains("正在经过"), "reserved next tile stays clear")
	for j in 25:
		g.step()
	expect(e.from == b.i and e.to in D.CORE, "enemy walks through the gap")
	expect(g.build(b.i, "gun").contains("正在经过"), "current tile stays clear")
	for j in 25:
		g.step()
	expect(g.lost == 1 and not g.enemies and g.field[b.i] == 1, "no automatic closure")
	expect(not g.build(b.i, "gun"), "rebuild after traffic")


func service():
	var g = arena()
	var b = place(g, "gun", -2, 0)
	var station = place(g, "repair", -2, 1)
	Hull.shock(g, -2, 0, .1, 99)
	Hull.step(g, 1.)
	expect(b.hp == 16 and station.drones == [b.i, b.i, b.i], "survivor repaired by all drones")
	knock_down(g, b)
	expect(station.drones.is_empty() and not g.damaged, "cancel active repair immediately")
	for j in 10:
		Hull.step(g, 1.)
	expect(not g.buildings.has(b.i) and g.field[b.i] == 1, "no resurrection after ten seconds")
	expect(not g.build(b.i, "gun"), "replace at normal price")
	var fresh = g.buildings[b.i]
	fresh.hp = 80
	Hull.step(g, .5)
	knock_down(g, station)
	Hull.step(g, 2.)
	expect(fresh.hp == 80 and not g.stations, "lost workshop cannot finish its dispatch")


func workshops():
	var i := D.cell(-2, 0)
	for hp in [[20, 100], [100, 20], [20, 20]]:
		var g = arena()
		var station = place(g, "repair", -2, 0)
		station.wall = Hull.building(i, "wall")
		station.hp = hp[0]
		station.wall.hp = hp[1]
		var revision = g.revision
		Hull.shock(g, -2, 0, .1, 20)
		expect(g.revision == revision + 1, "batch updates the world once")
		if hp[0] == hp[1]:
			expect(not g.buildings.has(i) and g.field[i] == 1, "both layers removed")
			continue
		var survivor = g.buildings[i]
		expect(survivor.hp == 80 and not survivor.get("wall") and g.field[i] < 0, "one surviving layer")
		if hp[0] < hp[1]:
			expect(survivor.type == "wall" and not g.stations, "expose intact wall")
		else:
			expect(survivor.type == "repair" and g.stations == [survivor], "workshop drops to ground")
		expect(not g.sell(i) and not g.buildings.has(i) and g.field[i] > 0, "sell only survivor")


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


func reroute():
	var i := D.cell(-2, 0)
	var lower := D.cell(-2, 1)
	var upper := D.cell(-2, -1)
	for kind in ["wall", "gun", "power", "repair"]:
		var g = lane_map()
		expect(not g.build(i, "gun"), "close short lane")
		expect(g.build(lower, kind).contains("封死"), "last lane protected")
		knock_down(g, g.buildings[i])
		var preview = g.preview(lower, kind)
		expect(not preview.get("error") and i in g.routes(preview.field)[0], "preview new lane " + kind)
		expect(not g.build(lower, kind) and i in g.routes()[0], "old lane can be closed " + kind)
		expect(g.build(i, "wall").contains("封死"), "cannot seal the new last lane")
	var g = lane_map(true)
	g.build(upper, "wall")
	g.build(i, "gun")
	Hull.shock(g, -2, 0, 1., 100)
	expect(g.field[i] > 0 and g.field[upper] > 0, "two gaps in one shock")
	var batch = Battle.Construction.lay_walls(g, [upper, lower, i])
	expect(batch.filled == [upper, lower] and batch.skipped == [i], "wall drag keeps one real opening")
	expect(batch.price == 2 * D.types.wall.cost and i in g.routes()[0], "only pay for legal wall segments")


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
			if hp == 0:
				expect(not restored.buildings.has(i), "discard old zero HP " + kind)
				continue
			var migrated = restored.buildings[i]
			expect(migrated.maxHp == 300 and migrated.hp == hp + 180, "preserve lost HP " + kind)
			var again = reload_state(restored)
			expect(again and again.buildings[i].hp == migrated.hp, "no repeated bonus " + kind)


func production():
	for kind in ["ammo", "power", "foundry"]:
		var g = Supply.make(kind, 2, "rich")
		var plant = g.buildings[D.cell(-3, 2)]
		var mine = g.buildings[D.cell(-4, 2)]
		var pipes = g.pipes.duplicate()
		var limit = g.cap[plant.output]
		var ore = g.terrain[mine.i]
		var rate = g.mining_bonus(mine.i)
		Supply.fill(g, 1.3)
		expect(g.packets and g.transit[ore] > 0, "ore in flight " + kind)
		knock_down(g, plant)
		expect(g.pipes == pipes and g.cap[plant.output] < limit, "pipes kept, storage withdrawn " + kind)
		expect(not mine.linked and not mine.routes and not g.packets and g.transit[ore] == 0, "drop orphaned load")
		expect(not g.build(plant.i, kind) and mine.linked, "rebuilt factory reconnects " + kind)
		var fresh = g.buildings[plant.i]
		expect(fresh.level == 1 and not fresh.buffer and not fresh.done, "no inherited contents " + kind)
		knock_down(g, mine)
		expect(not fresh.fed and g.field[mine.i] < 0 and g.terrain[mine.i] == ore, "deposit remains")
		expect(not g.build(mine.i, "mine") and g.mining_bonus(mine.i) == rate, "rich deposit survives")
		Supply.fill(g, 5.)
		expect(fresh.fed and fresh.done > 0, "restart new production " + kind)


func support_systems():
	var g = Battle.new(712)
	var scanner = place(g, "beacon", -5, 0)
	var outer := D.cell(-10, 0)
	g.update_world(true)
	expect(g.seen[outer] == 1, "beacon active")
	knock_down(g, scanner)
	expect(not g.seen[outer], "vision lost immediately")
	Hull.shock(g, -5, 0, .1, 75)
	expect(g.events.filter(func(ev): return ev.kind == "destroyed").size() == 1, "no duplicate destruction")
	var depot = place(g, "depot", -3, 0)
	var baseline = g.cap.ammo
	expect(not Industry.set_cargo(g, depot.i, "ammo") and g.cap.ammo > baseline, "extra storage")
	g.stock.ammo = g.cap.ammo
	knock_down(g, depot)
	expect(g.cap.ammo == baseline and g.stock.ammo == baseline, "lost warehouse no longer contributes")
	var b = place(g, "gun", -2, 0)
	expect(not g.upgrade(b.i) and not g.upgrade(b.i), "queued work")
	var paid = g.stock.metal
	knock_down(g, b)
	expect(g.stock.metal == paid and not g.sell(b.i).is_empty(), "no refund for lost construction")
	g.grant_supply()
	g.start_wave()
	expect(not g.buildings.has(b.i), "neither GM nor skipping preparation resurrects a tower")


func legacy_sites():
	var g = Battle.new(712, "dunes")
	var gun = place(g, "gun", -2, 0)
	var station = place(g, "repair", -2, 1)
	var live = place(g, "arc", -2, -1)
	var wall = Hull.building(station.i, "wall")
	station.wall = wall
	station.drones = [gun.i, gun.i, gun.i]
	live.hp = 1
	var e = target(g, "crawler", -3, 0)
	e.attackers = [gun.i, live.i]
	e.lock = gun.i
	var raw = g.save()
	raw.buildings[0].wreck = "no"
	expect(not Battle.restore(raw), "validate historical wreck flag")
	for hp in [0, 35, 100]:
		var saved = g.save()
		saved.buildings[0].hp = hp
		if hp > 0:
			saved.buildings[0].wreck = true
		saved.buildings[1].wall.wreck = true
		saved.buildings[2].wreck = false
		var restored = Battle.restore(saved)
		expect(restored and not restored.buildings.has(gun.i), "discard old wreck at HP " + str(hp))
		if not restored:
			continue
		expect(restored.field[gun.i] > 0 and restored.buildings[live.i].hp == 1, "live 1 HP tower preserved")
		expect(not restored.stations[0].get("wall") and not restored.stations[0].drones, "clean drone targets")
		expect(not restored.enemies[0].get("lock") and restored.enemies[0].attackers == [live.i], "clean attackers")
		expect(restored.save().buildings.all(func(b): return not b.has("wreck")), "no wreck marker on save")
		var again = reload_state(restored)
		expect(again and not again.buildings.has(gun.i) and again.guns.size() == 1, "migration idempotent")
	var prior = g.save()
	prior.buildings[1].wreck = true
	prior.buildings[1].wall.hp = 18
	var copy = Battle.restore(prior)
	expect(copy and copy.buildings[station.i].type == "wall" and copy.buildings[station.i].hp == 18,
		"old destroyed station exposes surviving wall")


func legacy_mine_crossing():
	var g = Battle.new(712, "dunes")
	var ore: int = g.terrain.find("iron")
	var approach := -1
	for i in D.near[ore]:
		if i < g.field.size() and g.field[i] > 0:
			approach = i
			break
	expect(ore >= 0 and approach >= 0, "fixture has ore and approach")
	if approach < 0:
		return
	var mine = Hull.building(ore, "mine")
	g.buildings[ore] = mine
	for edge in [[ore, approach], [approach, ore]]:
		var e = target(g, "crawler", D.xs[edge[0]], D.zs[edge[0]])
		e.from = edge[0]
		e.to = edge[1]
		e.progress = .45
	var s = g.save()
	s.buildings[0].hp = 0
	var copy = Battle.restore(s)
	expect(copy and not copy.buildings.has(ore) and copy.field[ore] < 0, "old mine leaves ore")
	if copy:
		for e in copy.enemies:
			expect(e.from == approach and copy.field[e.to] == copy.field[approach] - 1,
				"relocate a crossing on both sides of the old mine")
		expect(reload_state(copy) != null, "can resave a corrected crossing")


func _init():
	corridors()
	traffic()
	service()
	workshops()
	reroute()
	industry_hulls()
	production()
	support_systems()
	legacy_sites()
	legacy_mine_crossing()
	print("FAIL" if failures else "PASS", " ", checks, " destruction checks, ", failures, " failures")
	quit(int(failures > 0))
