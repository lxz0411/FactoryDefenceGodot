## Actual simulation events and the same pooled renderer as the game.
extends "res://tests/firepower.gd"
const Quake := preload("res://sim/seismograph.gd")


func setup(skills, zoom := 1.67):
	arena("quake", skills, zoom)
	w.rig.pan_to(Vector2(-3.79, -.02))
	w.rig.pitch = .94
	w.rig.yaw = -.40
	w.rig.pan_to(Vector2(-3.73, -.02))
	for row in [["crawler", -3, 2], ["brute", -3, -2], ["swift", -2, 2], ["crawler", -2, -2]]:
		var item = contact(fight, row[0], row[1], row[2])
		item.yaw = PI * .6
	fight.drain()
	await draw_ticks(3)


func simulate(frames_count: int):
	for f in frames_count:
		if f % 2 == 0:
			fight.step()
			w.add_effects(fight.drain())
		w.render(fight, 1. / 60., ui)
		await process_frame


func draw_portals():
	main.cd = 3.
	main.tunnelCD = D.TICK
	for enemy in fight.enemies:
		var a = D.xs[enemy.from]
		var z = D.zs[enemy.from]
		var trail: Array = []
		for x in range(maxi(-9, a - 3), a):
			trail.append(D.cell(x, z))
		enemy.trail = trail
	Weapons.engage(fight, D.TICK)
	w.add_effects(fight.drain())
	check(fx.combat.anim.any(func(e): return e.kind == "tunnel"), "portal received")
	await draw_ticks(9)
	check(fx.plasma.n >= 2 and not fx.departures.active.is_empty(), "departure planes and dissolving models")
	await shot("seismic-up")
	await draw_ticks(19)
	check(fx.plasma.n >= 2 and fx.departures.active.is_empty(), "arrival planes and no stale ghosts")
	await shot("seismic-down")
	await draw_ticks(17)
	check(fx.combat.anim.is_empty(), "portals expire")


func run():
	app.set_process(false)
	seed(1003)
	await setup(["resonance", "magma", "tunnel"])
	var initial := get_node_count()
	check(fx.faults.n == 0, "no imprint while idle")
	await shot("seismic-machine")
	main.faultCount = 3
	attack()
	check(w.kick.has(main.i), "piston recoil assigned")
	await simulate(8)
	check(fx.faults.n == 2 and fx.shards.n > 0 and fx.pyro.n > 0, "active front over fault and debris")
	check(victim.get("stun", 0.) > 0. and fx.plasma.n > 1, "stun orbit")
	await shot("seismic-front")
	await simulate(12)
	await shot("seismic-impact")
	await simulate(26)
	check(fx.faults.n == 1 and not w.kick.has(main.i), "piston settles, only heat persists")
	check(fx.combat.anim.is_empty(), "all short effects have finished")
	await shot("seismic-lava")
	var snapshot = fight.save()
	await draw_ticks(4)
	check(snapshot == fight.save(), "render never deals damage or consumes time")
	Quake.advance(fight, 4.)
	await draw_ticks(2)
	check(fx.faults.n == 0, "no stale ground imprint")
	await setup(["aftershock", "acid", "reaper"])
	attack()
	await simulate(9)
	check(fx.faults.n == 1 and victim.has("acid"), "spray")
	await shot("seismic-acid")
	await simulate(8)
	check(fx.faults.n == 2, "overlapping delayed wave")
	await shot("seismic-echo")
	await simulate(32)
	check(fx.faults.n == 0, "shock dissipated")
	await setup(["resonance", "acid", "reaper"], 2.04)
	victim.hp = victim.max * .12 + 1.
	attack()
	check(fx.combat.anim.any(func(e): return e.kind == "shatter"), "execution")
	await simulate(6)
	check(fx.pyro.n > 0, "dark mist")
	await shot("seismic-mist")
	await simulate(14)
	check(not fx.combat.anim.any(func(e): return e.kind == "shatter"), "fast dispersal")
	await setup(["aftershock", "acid", "tunnel"], 1.31)
	w.rig.pan_to(Vector2(-5.23, 0))
	await draw_portals()
	w.reduced = true
	attack()
	await simulate(18)
	check(fx.shards.n == 0 and fx.faults.n > 0, "reduced motion preserves area and omits debris")
	check(get_node_count() == initial, "no node allocation per shot")
