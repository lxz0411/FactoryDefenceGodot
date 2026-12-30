## Exercise both the changing ice surface and the permanent path network.
extends "res://tests/arsenal.gd"
const Terrain := preload("res://sim/terrain.gd")
const Shelf := preload("res://sim/ice_shelf.gd")


func _init():
	landscape()
	spawns()
	coverage()
	platforms()
	lost_power()
	rescue()
	overlap()
	print("FAIL" if failures else "PASS", " ", checks, " ice shelf checks, ", failures, " failures")
	quit(int(failures > 0))


func landscape():
	for seed_value in [0, 1, 17, 712, 3128, 1234567, 2147483647]:
		var g = Battle.new(seed_value, "polar")
		expect(g.radius == 21 and g.terrain.size() == D.MAX_TILES, "full north to south expanse")
		expect(g.rich.size() == 6 and g.terrain.count("cache") == 14, "resources")
		expect(g.terrain.count("nest") == 2 and g.terrain.count("whirlpool") == 2, "two nest pairs")
		for i in g.terrain.size():
			expect(Shelf.ocean(i) == (g.terrain[i] in Terrain.WATER), "water clear of deposits and obstacles")
		for n in g.nests:
			var route := Terrain.approach(n.i, g.field, g.terrain)
			expect(route and route[-1] in D.CORE, "pass from " + n.code)
			var landed := false
			for i in route:
				if not Shelf.ocean(i):
					landed = true
				else:
					expect(not landed and n.x > 0, "no diving back into the sea")
		var copy = reload_state(g)
		expect(copy and copy.terrain == g.terrain and copy.field == g.field, "map persistence")


func spawns():
	var all := {}
	for wave in range(1, 19):
		var p := Battle.Waves.plan("polar", 157, wave)
		expect(p.list.size() == p.count, "schedule length")
		expect(p.mix.get("leviathan", 0) == int(wave == 15), "single final boss")
		for unit in p.list:
			expect((unit.type in D.MARINE) == Shelf.ocean(unit.source), "correct shore " + unit.type)
			all[unit.type] = true
	for kind in D.MARINE:
		expect(all.has(kind), "scheduled " + kind)


func coverage():
	var g = Battle.new(0, "polar")
	var widths := [3, 5, 7, 7, 7, 5, 3]
	var cells := Shelf.footprint(g, D.cell(10, 0))
	expect(cells.size() == 37, "open sea includes the generator's own cell")
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			var inside: bool = 2 * absi(dx) < widths[dz + 3]
			expect(cells.has(D.cell(10 + dx, dz)) == inside, "freeze mask at %d, %d" % [dx, dz])
	var border := Shelf.footprint(g, D.cell(g.radius, 0))
	expect(border.size() == 22 and not border.has(-1), "no wrapping at the east edge")


func platforms():
	var g = Battle.new(0, "polar")
	var coast := D.cell(3, 0)
	var sea := D.cell(5, 0)
	var dock := D.cell(6, 0)
	expect(g.build(sea, "cryo") != "", "cannot build on water")
	expect(g.build(coast, "cryo") == "" and g.ice.size() == 15, "shoreline clips the seven rows")
	expect(g.ice.has(D.cell(6, 1)) and not g.ice.has(D.cell(6, 2)), "diagonal edges")
	expect(g.build(sea, "cryo") == "", "extend across the sea")
	expect(g.build(dock, "wall") == "" and g.build(dock, "repair") == "", "wall with workshop")
	expect(g.sell(coast) == "", "remove first generator")
	for k in 165:
		g.step()
	expect(g.buildings.has(dock) and g.ice.has(sea) and g.ice[sea] == 0, "independent support")
	expect(g.ice.size() == 29 and g.ice.has(D.cell(8, 1)), "offshore generator keeps its full reach")
	g.lay_pipe([sea, dock, D.cell(6, 1)])
	var edges: Dictionary = g.pipes.duplicate()
	expect(edges.size() == 2, "pipe across sea")
	g.sell(sea)
	for k in 60:
		g.step()
	var saved: Dictionary = g.save()
	var h = reload_state(g)
	expect(h != null and h.ice.size() == 29, "restore countdown")
	if not h:
		return
	for k in 89:
		h.step()
	expect(h.buildings.has(dock), "remains until five seconds")
	h.step()
	expect(h.ice.is_empty() and not h.buildings.has(dock), "loss of both mounted layers")
	expect(h.events.filter(func(ev): return ev.kind == "destroyed" and ev.sunk).size() == 2, "sinking events")
	expect(h.pipes == edges, "submerged pipe survives")
	saved.melting.front().until = saved.time + 8
	expect(Battle.restore(saved) == null, "invalid deadline")


func lost_power():
	var g = Battle.new(0, "polar")
	var bank := D.cell(3, 0)
	expect(g.build(bank, "cryo") == "", "shore facility")
	g.toggle(bank)
	expect(g.ice.size() == 15 and g.melt_at == INF, "disabled facility still freezes")
	g.toggle(bank)
	g.upgrade(bank)
	g.update_world()
	expect(g.ice.size() == 15 and g.melt_at == INF, "refit does not thaw")
	Hull.shock(g, 3, 0, .2, 1000)
	expect(g.ice.size() == 15 and g.melt_at == 5, "destruction starts clock")
	g.start_wave()
	expect(g.ice.is_empty(), "skipping prep advances the thaw")


func rescue():
	var g = Battle.new(0, "polar")
	var bank := D.cell(3, 0)
	var sea := D.cell(6, 1)
	g.build(bank, "cryo")
	g.build(sea, "gun")
	g.sell(bank)
	for k in 120:
		g.step()
	g.build(bank, "cryo")
	for k in 60:
		g.step()
	expect(g.melt_at == INF and g.buildings.has(sea), "re-freezing cancels deadline")


func overlap():
	var g = Battle.new(0, "polar")
	var north := D.cell(3, 0)
	var south := D.cell(3, 2)
	var edge := D.cell(4, -3)
	var shared := D.cell(6, 1)
	expect(not g.build(north, "cryo") and not g.build(south, "cryo"), "two adjacent footprints")
	expect(not g.build(edge, "gun") and not g.build(shared, "gun"), "two batteries")
	g.sell(north)
	expect(g.ice[edge] == 5. and g.ice[shared] == 0., "overlap retains complete support")
	for tick in 90:
		g.step()
	Hull.shock(g, 3, 2, .25, 1000)
	close(g.ice[edge], 5., "loss of a neighbour never extends an old deadline")
	close(g.ice[shared], 8., "last support starts a fresh five seconds")
	var h = reload_state(g)
	expect(h != null, "two pending deadlines survive a save")
	if not h:
		return
	for tick in 60:
		h.step()
	expect(not h.buildings.has(edge) and h.buildings.has(shared), "first footprint gone")
	for tick in 90:
		h.step()
	expect(not h.buildings.has(shared) and not h.ice, "second footprint gone")
	var vortex: int = g.nests[1].i
	expect(vortex not in Shelf.footprint(g, vortex), "whirlpools stay open")
