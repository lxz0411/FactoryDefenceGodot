## The old training boards have incompatible paths and ports. Rebuild the
## nearest safe briefing on the new map, never replay orders against new tiles.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Hull := preload("res://sim/maintenance.gd")
const Pipes := preload("res://sim/pipes.gd")
const Waves := preload("res://sim/waves.gd")
const Lesson := preload("res://sim/lesson.gd")


static func _site(g, key, type):
	var i = D.posts.academy[key]
	g.buildings[i] = Hull.building(i, type)
	return g.buildings[i]


static func _line(g, plant):
	var p = D.posts.academy
	var ore = D.recipes[plant].input
	_site(g, ore, "mine")
	if not g.buildings.has(p[plant]):
		_site(g, plant, plant)
	for path in [Pipes.path_between(p[ore], p[plant]), Pipes.path_between(p[plant], D.HOME)]:
		for j in range(1, path.size()):
			g.pipes[Pipes.edge(path[j - 1], path[j])] = true


static func _checkpoint(state) -> int:
	if state.lesson == "complete":
		return Lesson.READY.size()
	var cleared = state.wave - int(state.phase in ["combat", "defeat"])
	if state.mode == "range":
		# Revisit the armor comparison before the electrical line, then the
		# independent defense for players who had already built that line.
		return 3 + clampi(cleared, 0, 2)
	return clampi(cleared, 0, 2)


static func resume(g, state):
	var wave = _checkpoint(state)
	g.wave = wave
	g.plan = Waves.plan(g.mode, g.seed_value, wave + 1)
	g.lesson = ["opening", "scout", "munitions", "counter", "armor", "front", "complete"][wave]
	if wave or state.lesson != "opening":
		var gun = _site(g, "gun", "gun")
		g.stock.metal -= D.types.gun.cost
		if wave == 0:
			g.lesson = "ready"
		if wave >= 3:
			for j in 2:
				gun.spent += D.cost(gun)
				Hull.promote(gun)
			var choice := "burst"
			for b in state.buildings:
				if b.type == "gun" and "pierce" in b.get("skills", []):
					choice = "pierce"
			gun.skills = [choice]
	for j in wave:
		g.kills += Waves.plan(g.mode, g.seed_value, j + 1).count
	g.eid = g.kills
	if wave == 1:
		g.stock.ammo = 26
	if wave >= 2:
		_site(g, "beacon", "beacon")
		_site(g, "gapA", "wall")
		_site(g, "gapB", "wall")
		g.stock.metal = Lesson.reward(2) + g.kills
		g.stock.ammo = 1
	if wave >= 3:
		_line(g, "ammo")
		_line(g, "foundry")
		# Match the usable stock of the new briefings. The rebuilt production
		# lines start cold, without any ore in their bins or in transit.
		g.stock.ammo = 107 if wave == 3 else 97
		g.stock.metal = 10 if wave == 3 else Lesson.reward(4) + 46
	if wave >= 5:
		_line(g, "power")
		_site(g, "arc", "arc")
		g.stock.ammo = 100
		g.stock.power = 150
		g.stock.metal = 105
		g.open_flank()
	g.update_world(true)
	if state.get("gm"):
		g.grant_supply()
		if not state.gm.instant:
			g.end_instant_refits()
	g.events.clear()
