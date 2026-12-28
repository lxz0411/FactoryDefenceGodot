## Exercise real shot, contact and detonation events in the production renderer.
## Rendering never advances the simulation, mutates a shot or writes a profile.
extends "res://tests/pulse_ui.gd"
var fx
var fight
var main
var victim
var ui = {"grid": true, "paths": false, "underground": false, "ui_delta": 1. / 60.}


func arena(kind: String, skills: Array, zoom := 1.97):
	fight = Battle.new(712)
	for x in range(-9, -1):
		for z in range(-5, 6):
			fight.terrain[D.cell(x, z)] = null
	main = tower(fight, kind, -3, 0, 10, skills)
	if "frost" in skills:
		main.i = D.cell(-4, -2)
		fight.buildings.erase(D.cell(-3, 0))
		fight.buildings[main.i] = main
		tower(fight, "arc", -4, 1, 3, ["chain"])
	if "fork" in skills:
		var site = Hull.building(D.cell(-4, 0), "wall")
		fight.buildings[site.i] = site
	fight.update_world(true)
	fight.start_wave()
	fight.spawned = fight.plan.count
	fight.seen.fill(1)
	fight.vision_revision += 1
	fight.revision += 1
	fight.stock.power = 999
	fight.stock.ammo = 999
	victim = contact(fight, "brute", -5, 0)
	victim.max = 8000
	victim.hp = 7000
	for row in [
		["swift", -5, 1],
		["crawler", -6, -1],
		["swarm", -6, 0],
		["crawler", -5, -1],
		["brute", -6, 1],
		["swift", -4, 0]
	]:
		if row[1] == -4 and "fork" in skills:
			continue
		var e = contact(fight, row[0], row[1], row[2])
		e.max = 8000
		e.hp = 7000
	for e in fight.enemies:
		e.yaw = PI / 2.
		e.speed = 0.
		e.hurt = 0.
	fight.move(D.TICK)
	fight.drain()
	app.replace(fight)
	app.hud.hide()
	w.rig.pitch = .86
	w.rig.yaw = -.38
	w.rig.zoom = zoom
	w.rig.pan_to(Vector2(-4.62, -.23))
	fx = w.get_node("Effects")
	w.t = .17


func attack():
	main.cd = 0.
	var cost = D.shot_cost(main)
	var key = D.types[main.type].resource
	var before = fight.stock[key]
	Weapons.fire(fight, main, victim, D.xs[main.i], D.zs[main.i])
	check(fight.stock[key] == before - cost, "one payment " + main.type)
	w.add_effects(fight.drain())


func detonate():
	var shell = fight.shells.pop_front()
	Weapons.detonate(fight, shell)
	w.add_effects(fight.drain())


func draw_ticks(n: int):
	for frame in n:
		w.render(fight, 1. / 60., ui)
		await process_frame


func run():
	app.set_process(false)
	seed(2929)
	arena("arc", ["frost", "reach", "twin"], 1.64)
	var initial := get_node_count()
	await draw_ticks(7)
	check(fx.plasma.n > 5 and fight.arc_links.shocked, "arcs, field and contact")
	await shot("storm-intercept")
	attack()
	main.laserTarget = victim.id
	await draw_ticks(5)
	await shot("storm-voltage")
	arena("arc", ["chain", "surge", "nova"], 1.57)
	attack()
	await draw_ticks(6)
	await shot("storm-chain")
	await draw_ticks(48)
	main.charge = 3
	attack()
	await draw_ticks(9)
	await shot("storm-overload")
	arena("mortar", ["fuse", "stasis", "cluster"])
	attack()
	fight.shells[0].remaining *= .54
	await draw_ticks(6)
	check(fx.brass.n == 2 and fx.plasma.n > 0, "shell body, tip and hot trail")
	await shot("storm-shell")
	detonate()
	check(fight.enemies.all(func(e): return e.get("burn") != null), "ignited targets")
	var saved = fight.save()
	await draw_ticks(9)
	check(fx.pyro.n >= 10 and fx.shards.n > 0, "fire, smoke and debris")
	await shot("storm-blast")
	await draw_ticks(20)
	await shot("storm-embers")
	await draw_ticks(59)
	check(saved == fight.save(), "visuals never mutate the battle")
	await shot("storm-fire")
	arena("mortar", ["chamber", "echo", "siege"])
	attack()
	detonate()
	check(fight.shells[0].delayed, "echo waiting")
	fight.shells[0].remaining *= .42
	await draw_ticks(24)
	await shot("storm-echo")
	detonate()
	await draw_ticks(10)
	await shot("storm-siege")
	arena("gun", ["burst", "ricochet", "grenade"], 2.36)
	attack()
	await draw_ticks(5)
	check(fx.brass.n and fx.plasma.n, "spent casing and tracer")
	await shot("storm-gun")
	arena("gun", ["pierce", "rotor", "execute"], 2.34)
	victim.hp = 1200
	attack()
	await draw_ticks(4)
	await shot("storm-ap")
	arena("rail", ["wide", "hunter", "fork"], 1.89)
	attack()
	await draw_ticks(6)
	await shot("storm-rail")
	arena("rail", ["optic", "charger", "impact"], 1.63)
	attack()
	await draw_ticks(8)
	await shot("storm-impact")
	await draw_ticks(40)
	check(not Weapons.strike(fight, D.cell(-5, 0)), "orbital paid")
	w.add_effects(fight.drain())
	await draw_ticks(12)
	await shot("storm-orbital")
	await draw_ticks(88)
	Hull.shock(fight, -5, 0, 2., 20, true)
	w.add_effects(fight.drain())
	await draw_ticks(14)
	await shot("storm-quake")
	await draw_ticks(65)
	check(not fx.combat.anim and not fx.shards.n and not fx.brass.n, "retire transient effects")
	test_paused_contacts()
	await test_crossfire()
	check(get_node_count() == initial, "fixed node count across battles")


func test_paused_contacts():
	arena("arc", ["frost", "surge", "twin"])
	var endpoint = D.cell(-4, 1)
	var enemy = fight.enemies.back()
	var hp = enemy.hp
	w.render(fight, 0., ui)
	check(fight.arc_links.shocked.has(enemy.id) and fx.plasma.n > 0, "active paused contact")
	fight.toggle(endpoint)
	w.render(fight, 0., ui)
	check(not fight.arc_links.pairs and not fx.plasma.n, "no contact sparks after paused shutdown")
	fight.toggle(endpoint)
	w.render(fight, 0., ui)
	check(fight.arc_links.pairs.size() == 1 and fx.plasma.n > 0, "reconnect while paused")
	check(not fight.sell(endpoint), "remove last endpoint")
	w.render(fight, 0., ui)
	check(not fight.arc_links.pairs and not fx.plasma.n, "no contact sparks after paused sale")
	check(enemy.hp == hp, "paused visual refresh does not deal damage")


func test_crossfire():
	arena("rail", ["optic", "charger", "impact"], 1.43)
	var blast = {"kind": "blast", "x": -5.0, "z": 0.0, "r": 1.5, "source": "impact", "plasma": true}
	var other = blast.merged({"z": 5.0}, true)
	for j in 8:
		fx.add(blast.merged({"x": -5.0 + cos(j * 2.4) * .5, "z": sin(j * 2.4) * .62}, true))
	fx.add(other)
	var baseline = fight.save()
	await draw_ticks(9)
	await shot("storm-crossfire")
	var anim = fx.combat.anim
	check(anim.size() == 9 and fx.plasma.n > 9, "keep every effect even when overlapping")
	var gain = anim[0].get("exposure", 1.0)
	check(gain > .20 and gain < .83, "tone down a group of overlapping impacts")
	check(anim.back().get("exposure", 1.) == 1., "distant impact is independent")
	check(not blast.has("exposure") and not other.has("exposure"), "simulation events unchanged")
	fx.add(blast)
	await draw_ticks(2)
	check(anim[0].get("exposure", 1.) == gain, "new arrivals cannot flicker an active event")
	check(baseline == fight.save(), "local exposure never affects gameplay")
	await draw_ticks(50)
	fx.add(blast)
	await draw_ticks(2)
	check(anim.size() == 1 and anim[0].get("exposure", 1.) == 1., "retired flashes leave no afterimage")
