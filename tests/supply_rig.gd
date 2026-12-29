## A controlled input line. Hold plant, ore travel and warehouse capacity
## constant while comparing a normal deposit, a rich one and a second feeder.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Battle := preload("res://sim/battle.gd")
const Industry := preload("res://sim/industry.gd")
const Pipes := preload("res://sim/pipes.gd")
const Hull := preload("res://sim/maintenance.gd")


static func _install(g, i, type, level):
	var b = Hull.building(i, type)
	b.level = level
	Hull.sync(b, g.core_level)
	g.buildings[i] = b


static func _link(g, a, b):
	var path := Pipes.path_between(a, b)
	for j in range(1, path.size()):
		g.pipes[Pipes.edge(path[j - 1], path[j])] = true


static func make(plant, tier, source, distance := 1):
	var g = Battle.new(712)
	g.core_level = maxi(1, tier - D.rules.factoryLimit)
	var site = D.cell(-3, 2)
	g.terrain[site] = null
	_install(g, site, plant, tier)
	_link(g, site, D.HOME)
	var deposits = [D.cell(-3 - distance, 2)]
	if source == "pair":
		deposits.append(D.cell(-3, 3))
	for i in deposits:
		g.terrain[i] = D.recipes[plant].input
		if source in ["rich", "rich_shared", "basic_rich"]:
			g.rich[i] = true
		else:
			g.rich.erase(i)
		_install(g, i, "mine", 1 if source in ["shared", "rich_shared", "basic", "basic_rich"] else tier)
		_link(g, i, site)
	if source in ["shared", "rich_shared", "auxiliary"]:
		var second = D.cell(-3, 3)
		g.terrain[second] = null
		_install(g, second, plant, 1 if source == "auxiliary" else tier)
		_link(g, second, site)
	if source == "parallel":
		var other = D.cell(3, -2)
		var feed = D.cell(3 + distance, -2)
		g.terrain[other] = null
		g.terrain[feed] = D.recipes[plant].input
		g.rich.erase(feed)
		_install(g, other, plant, tier)
		_install(g, feed, "mine", tier)
		_link(g, feed, other)
		_link(g, other, D.HOME)
	g.update_world()
	return g


static func fill(g, seconds):
	for j in roundi(seconds / D.TICK):
		Industry.step(g, D.TICK)


static func replay(frames: Array, key: String, tier: int, supply: String) -> Dictionary:
	var g = make(key, tier, "rich" if supply == "rich_depot" else supply)
	if supply in ["rich_depot", "plain_depot"]:
		var i := D.cell(-2, -2)
		_install(g, i, "depot", 1)
		g.buildings[i].cargo = key
		g.update_world()
	fill(g, 150.0)
	var missed := 0
	var total := 0
	var lowest = g.stock[key]
	var low_wave := 0
	for sample in frames:
		for needed in sample[key].ticks:
			Industry.step(g, D.TICK)
			total += needed
			var amount := mini(needed, floori(g.stock[key]))
			missed += needed - amount
			g.stock[key] -= amount
			if g.stock[key] < lowest:
				lowest = g.stock[key]
				low_wave = sample.wave
		fill(g, D.rules.prep)
	return {"supply": supply, "key": key, "tier": tier, "miss": missed, "total": total, "low": lowest, "wave": low_wave}
