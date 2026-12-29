## The seismograph is an omnidirectional pulse with delayed and persistent
## effects. Numerical expectations use the base physical/magic resistance rule.
extends "res://tests/arsenal.gd"


func _init():
	expect("quake" in D.towers and D.towers.size() == 6, "seismograph in loadout pool")
	if "quake" in D.towers:
		basics()
		perimeter()
		stunning()
		wavelet()
		ground_fire()
		corrosion()
		execution()
		quantum()
		charges()
		tremors()
		repair_rates()
		tunnel_visibility()
		loadouts()
		bad_saves()
	print("FAIL" if failures else "PASS", " ", checks, " seismic checks, ", failures, " failures")
	quit(int(failures > 0))


func basics():
	var g = arena()
	var b = place(g, "quake", -2, 0)
	var a = target(g, "crawler", 1.25, 0)
	var c = target(g, "crawler", -5.25, 0)
	var d = target(g, "brute", -2, -3.25)
	var outside = target(g, "crawler", -2, 3.251)
	g.stock.ammo = 7
	Weapons.engage(g, D.TICK)
	expect(b.done == 0 and g.stock.ammo == 7 and a.hp == a.max, "no partial opening pulse")
	g.stock.ammo = 16
	Weapons.engage(g, D.TICK)
	expect(b.done == 1 and g.stock.ammo == 8, "one payment for entire pulse")
	expect(g.damage_of(b) == 25 and D.reach(b) == 3.25 and D.types.quake.cost == 85, "base stats")
	close(b.cd, 4, "four seconds between waves")
	close(a.hp, 49975, "east edge")
	close(c.hp, 49975, "west edge")
	close(d.hp, 49997.5, "armored target")
	close(outside.hp, 50000, "outside unaffected")
	for k in 119:
		Hull.step(g, D.TICK)
		Weapons.engage(g, D.TICK)
	expect(b.done == 1, "no early second shot")
	Hull.step(g, D.TICK)
	Weapons.engage(g, D.TICK)
	expect(b.done == 2 and g.stock.ammo == 0, "attack every four seconds")


func perimeter():
	var g = arena()
	var b = place(g, "quake", -5, 1, 6, ["aftershock", "magma"])
	b.faultCount = 3
	var e = target(g, "crawler", -8, 1)
	e.from = D.cell(-8, 1)
	e.to = D.cell(-7, 1)
	expect(not g.visible(e), "outside ordinary tower sight")
	var damage = g.damage_of(b)
	Weapons.engage(g, D.TICK)
	close(e.max - e.hp, damage, "radial pulse reaches every live enemy within 3.25")
	for frame in 6:
		Weapons.engage(g, D.TICK)
	close(e.max - e.hp, damage * 1.54, "echo and fault share the radius")
	expect(not g.visible(e), "no artificial vision")


func stunning():
	var g = arena()
	var b = place(g, "quake", -2, 0, 3, ["resonance"])
	var e = target(g, "worm", -3, 0, 1.)
	e.speed = 1.
	e.pulseIn = .05
	var expected := D.js_round(25 * (1 + .95 * (.16 * 4 + .008 * 16)) * 1.1)
	shoot(g, b, e)
	close(g.damage_of(b), expected, "3A base bonus")
	close(e.max - e.hp, expected, "3A physical")
	close(e.get("stun", 0), .5, "stun on strike")
	for j in 15:
		g.move(D.TICK)
	close(e.progress, 0, "half second of stun")
	close(e.pulseIn, .05, "no sand attack while stunned")
	g.move(D.TICK)
	close(e.progress, D.bugs.worm.speed * D.TICK, "movement resumes")
	expect(not e.has("stun"), "expired stun removed")


func wavelet():
	var g = arena()
	var b = place(g, "quake", -2, 0, 3, ["aftershock"])
	var a = target(g, "crawler", -3, 0)
	var c = target(g, "crawler", -6, 0)
	var damage = g.damage_of(b)
	shoot(g, b, a)
	a.x = -6
	c.x = -3
	for k in 5:
		Weapons.engage(g, D.TICK)
	close(c.hp, c.max, "no early ripple")
	g = reload_state(g)
	expect(g != null, "delayed pulse from save")
	if not g:
		return
	a = g.enemies[0]
	c = g.enemies[1]
	Weapons.engage(g, D.TICK)
	close(c.max - c.hp, damage * .5, "new arrival hit at 0.2 seconds")
	close(a.max - a.hp, damage, "escaped original target")
	expect(g.stock.ammo == 28 and g.guns[0].done == 1, "no secondary ammo or shot")
	Weapons.engage(g, D.TICK)
	close(c.max - c.hp, damage * .5, "single echo")


func ground_fire():
	var g = arena()
	place(g, "ammo", 0, -3)
	g.stock.ammo = 48
	var b = place(g, "quake", -2, 0, 6, ["aftershock", "magma"])
	var e = target(g, "crawler", -4, 0)
	var damage = g.damage_of(b)
	for k in 3:
		shoot(g, b, e)
		for f in 10:
			Weapons.engage(g, D.TICK)
		close(e.max - e.hp, damage * 1.5 * (k + 1), "no flame on first three")
	g = reload_state(g)
	if not g:
		expect(false, "save third shot")
		return
	b = g.guns[0]
	e = g.enemies[0]
	shoot(g, b, e)
	var h = e.hp
	for k in 30:
		Weapons.engage(g, D.TICK)
	close(h - e.hp, damage * .7, "fourth pulse half echo and one second fire")
	var runner = target(g, "swift", -3, 0)
	for k in 15:
		Weapons.engage(g, D.TICK)
	close(runner.max - runner.hp, damage * .1 * .1, "magic burn against 900 resist")
	runner.x = 2
	var hp = runner.hp
	for k in 15:
		Weapons.engage(g, D.TICK)
	close(hp, runner.hp, "leaving fire")
	g = reload_state(g)
	expect(g != null, "save active ground fire")
	if not g:
		return
	e = g.enemies[0]
	for k in 68:
		Weapons.engage(g, D.TICK)
	close(h - e.hp, damage * 1.3, "burn stops after four seconds")
	expect(g.stock.ammo == 0 and g.guns[0].done == 4, "exactly four primary attacks")


func corrosion():
	var g = arena()
	var b = place(g, "quake", -2, 0, 6, ["resonance", "acid"])
	var e = target(g, "queen", -3, 0)
	for k in 3:
		shoot(g, b, e)
	g = reload_state(g)
	expect(g != null, "acid persists")
	if not g:
		return
	e = g.enemies[0]
	close(D.armor(e), 80., "acid permanent nonstack physical")
	var before = e.hp
	Weapons.hit(g, e, 100, null, 0., "magic")
	close(before - e.hp, 10000. / 120., "acid permanent nonstack magic")
	e.armorBreak = 2
	close(D.armor(e), 73.6, "hunter combines with acid")
	e.armorBreak = 25
	close(D.armor(e), 0., "armor stays non-negative")


func execution():
	var g = arena()
	var b = place(g, "quake", -2, 0, 10, ["resonance", "magma", "reaper"])
	var damage = g.damage_of(b)
	close(damage, D.js_round(25 * (1 + .95 * (.16 * 14 + .008 * 14 * 14)) * 1.1 * 1.2), "3A and 10A damage")
	var c = target(g, "crawler", -3, 0)
	var safe = target(g, "crawler", -3, 0)
	var queen = target(g, "queen", -4, 0)
	var boss = target(g, "boss", -4, 0)
	c.hp = damage + c.max * .12 - .01
	safe.hp = damage + safe.max * .12
	queen.hp = boss.max * .11
	boss.hp = boss.max * .11
	shoot(g, b, c)
	expect(c.hp == 0 and g.kills == 1 and b.kills == 1, "execute after damage")
	close(safe.hp, safe.max * .12, "strictly below threshold")
	expect(queen.hp > 0 and boss.hp > 0, "elite and boss exempt")
	expect(g.events.filter(func(ev): return ev.kind == "shatter").size() == 1, "one black mist")
	expect(not g.events.any(func(ev): return ev.kind == "kill"), "no duplicate death effect")


func quantum():
	var g = arena()
	var b = place(g, "quake", -2, 0, 10, ["resonance", "acid", "tunnel"])
	# Follow a real spawn through several bends, step exactly 16.625 cells.
	g.spawn({"type": "queen", "source": g.nests[3].i, "offset": 0., "v": 1.})
	var e = g.enemies[0]
	e.speed = 3.75
	e.max = 50000
	e.hp = e.max
	for j in 133:
		g.move(D.TICK)
	e.speed = 0.
	var path = e.get("trail", []).duplicate()
	expect(path.size() == 16 and e.from == D.cell(-1, 3), "record real path from gate D")
	if path.size() != 16:
		return
	g.stock.ammo = 0
	for n in 599:
		Weapons.engage(g, D.TICK)
	expect(e.from == D.cell(-1, 3) and not e.has("quantum"), "does not fire early")
	g = reload_state(g)
	expect(g != null, "save tunnel countdown and path")
	if not g:
		return
	e = g.enemies[0]
	var near = target(g, "crawler", -3, 0)
	near.progress = .3
	near.trail = [D.cell(-4, 0)]
	var outside = target(g, "crawler", 3, 0)
	Weapons.engage(g, D.TICK)
	expect(e.from == path[6] and e.to == path[7] and e.trail == path.slice(0, 6), "ten tiles around bend")
	close(e.progress, .625, "preserve fractional step")
	close(e.x, lerpf(D.xs[path[6]], D.xs[path[7]], .625), "return to exact original segment")
	close(e.z, lerpf(D.zs[path[6]], D.zs[path[7]], .625), "return along original route")
	expect(near.from == D.cell(-4, 0) and near.progress == 0 and near.trail.is_empty(), "clamp to spawn")
	expect(not outside.has("quantum"), "outside unaffected")
	close(e.get("quantum", 0.), 5.0, "vulnerability duration")
	expect(
		g.events.any(func(ev): return ev.kind == "tunnel" and ev.paths.size() == 2),
		"paired departure & arrival"
	)
	var before = e.hp
	Weapons.hit(g, e, 100, null)
	close(before - e.hp, 60., "vulnerability after armor")
	before = e.hp
	Weapons.hit(g, e, 100, null, 0., "magic")
	close(before - e.hp, 96., "vulnerability after magic resistance")
	g = reload_state(g)
	expect(g != null, "restore recalled enemies")
	if not g:
		return
	e = g.enemies[0]
	for k in 150:
		g.move(D.TICK)
	expect(not e.has("quantum"), "expires after five seconds")
	before = e.hp
	Weapons.hit(g, e, 100, null)
	close(before - e.hp, 50., "normal armor restored")


func charges():
	var g = arena()
	g.stock.ammo = 0
	for x in [-2, -3, -4, -5]:
		place(g, "quake", x, 1, 10, ["aftershock", "acid", "tunnel"])
	for j in 1250:
		Weapons.engage(g, D.TICK)
	expect(g.guns.all(func(b): return b.tunnelCD == 0), "idle charges banked beyond two cycles")
	g = reload_state(g)
	var unit = target(g, "crawler", -3, 0)
	var elite = target(g, "queen", -3, 0)
	var boss = target(g, "boss", -3, 0)
	Weapons.engage(g, D.TICK)
	expect(unit.tunnelCount == 1, "normal limit shared across stations")
	expect(quarter_ready(g) and elite.tunnelCount == 3 and boss.tunnelCount == 3, "elite and boss cap")
	g = reload_state(g)
	Weapons.engage(g, D.TICK)
	expect(quarter_ready(g) and g.enemies[1].tunnelCount == 3, "spent enemies do not consume a charge")
	var arrival = target(g, "swift", -3, 0)
	Weapons.engage(g, D.TICK)
	expect(arrival.tunnelCount == 1 and g.guns[3].tunnelCD == 20, "arrival releases stored charge")
	expect(not g.events.any(func(ev): return ev.kind == "tunnel" and ev.paths.size() != 1), "eligible only")
	var old = g.save()
	old.version = 12
	old.enemies[0].erase("tunnelCount")
	old.enemies[0].stun = .89
	var converted = Battle.restore(old)
	expect(converted and converted.enemies[0].stun == .5 and converted.enemies[0].tunnelCount == 1,
		"older active effects migrate safely")
	for n in [-1, 1.5, 2, "bad"]:
		var invalid = g.save()
		invalid.enemies[0].tunnelCount = n
		expect(not Battle.restore(invalid), "malformed counter")


func quarter_ready(g) -> bool:
	return g.guns.filter(func(b): return b.tunnelCD == 0).size() == 1


func tremors():
	var g = arena()
	var close_wall = place(g, "wall", -4, 0)
	var far_wall = place(g, "wall", -7, 0)
	var gun = place(g, "gun", 2, 0, 4, ["optic"])
	var rim = place(g, "wall", 4, 0)
	var outside = place(g, "wall", 4, 1)
	var worm = target(g, "worm", -5.5, 0)
	for j in 239:
		Hull.pulse_attack(g, worm, D.TICK)
	expect(close_wall.hp == 100, "eight seconds required")
	Hull.pulse_attack(g, worm, D.TICK)
	expect(close_wall.hp == 40 and far_wall.hp == 40, "worm 60 at both 1.5 edges")
	close_wall.hp = 100
	far_wall.hp = 100
	var boss = target(g, "devourer", -5.49, 0)
	for j in 240:
		Hull.pulse_attack(g, boss, D.TICK)
	expect(close_wall.hp == 20 and far_wall.hp == 100, "local devourer 80 and radius")
	expect(boss.lock == gun.i and gun.hp == 400 and rim.hp == 100, "local attack independent of lock")
	g = reload_state(g)
	boss = g.enemies.back()
	close(boss.pulseIn, 7., "saved target attack")
	close(boss.nearPulseIn, 8., "saved local attack")
	var legacy = g.save()
	legacy.version = 12
	legacy.enemies[0].pulseIn = 5.
	legacy.enemies[1].pulseIn = 10.
	legacy.enemies[1].erase("nearPulseIn")
	var migrated = Battle.restore(legacy)
	close(migrated.enemies[0].pulseIn, 4., "old worm phase preserved")
	close(migrated.enemies[1].pulseIn, 7.5, "old lock phase preserved")
	Hull.pulse_attack(migrated, migrated.enemies[1], 1.)
	close(migrated.enemies[1].nearPulseIn, 7., "old boss receives second clock")
	for key in ["pulseIn", "nearPulseIn"]:
		var invalid = g.save()
		invalid.enemies[1][key] = 99
		expect(not Battle.restore(invalid), "reject invalid " + key)
	for j in 210:
		Hull.pulse_attack(g, boss, D.TICK)
	expect(g.buildings[gun.i].hp == 300 and not g.buildings.has(rim.i) and g.buildings[outside.i].hp == 100,
		"15 s locked attack at radius 2")
	for j in 30:
		Hull.pulse_attack(g, boss, D.TICK)
	expect(not g.buildings.has(close_wall.i), "second local attack at 16 s")
	var simple = arena()
	var wall = place(simple, "wall", -3, 0)
	Hull.pulse_attack(simple, target(simple, "devourer", -3, 0), 8.)
	expect(wall.hp == 20, "no towers needed for local attack")


func repair_rates():
	for lv in [1, 2, 5]:
		var g = arena()
		g.core_level = lv
		place(g, "repair", -3, 0)
		for j in [-1, 0, 1]:
			place(g, "wall", -4, j).hp = 10
		for j in 60:
			Hull.step(g, D.TICK)
		for j in [-1, 0, 1]:
			expect(g.buildings[D.cell(-4, j)].hp == 10 + 2 * (lv + 4), "independent drone rate")


func tunnel_visibility():
	var g = arena()
	var tower = place(g, "quake", -5, -1, 10, ["aftershock", "acid", "tunnel"])
	var disappearing = target(g, "crawler", -4, 0)
	var emerging = target(g, "crawler", -7, 1)
	disappearing.from = D.cell(-4, 0)
	disappearing.to = D.cell(-3, 0)
	disappearing.trail = [D.cell(-7, 0), D.cell(-6, 0), D.cell(-5, 0)]
	emerging.from = D.cell(-7, 1)
	emerging.to = D.cell(-8, 1)
	emerging.trail = [D.cell(-4, 1), D.cell(-5, 1), D.cell(-6, 1)]
	for z in [0, 1]:
		for x in range(-7, -3):
			g.seen[D.cell(x, z)] = int(x >= -5)
			g.field[D.cell(x, z)] = -x
	g.field[D.cell(-7, 0)] = -1
	tower.cd = 1.
	tower.tunnelCD = D.TICK
	Weapons.engage(g, D.TICK)
	var jumps = g.events.filter(func(ev): return ev.kind == "tunnel")
	expect(jumps.size() == 1 and jumps[0].paths.size() == 2, "one portal pair per enemy")
	if jumps.size() != 1 or jumps[0].paths.size() != 2:
		return
	var paths = jumps[0].paths
	expect(disappearing.from == D.cell(-6, 0), "blocked return tile skips to reachable segment")
	expect(paths[0].departure != null and paths[0].arrival == null, "arrival hidden by fog")
	expect(paths[1].departure == null and paths[1].arrival != null, "departure hidden by fog")
	expect(emerging.has("quantum") and disappearing.has("quantum"), "visibility affects only the portals")


func loadouts():
	for first in ["resonance", "aftershock"]:
		for second in ["magma", "acid"]:
			for third in ["reaper", "tunnel"]:
				var g = Battle.new(712, "campaign", {"towers": ["quake", "mortar", "arc", "gun"]})
				var i = D.cell(-2, 0)
				expect(g.equipped("quake") and not g.equipped("rail"), "four tower slots")
				expect(g.build(i, "quake") == "" and g.stock.metal == 330, "85-alloy build")
				g.grant_supply()
				var b = g.buildings[i]
				for k in 9:
					expect(g.upgrade(i) == "", "instant refit")
				var fees = D.data.upgrades.quake.reduce(func(a, fee): return a + fee, 0)
				expect(g.stock.metal == D.GM_STOCK - fees, "nine seismic refits")
				for skill in [first, second, third]:
					expect(g.choose(i, skill) == "", "skill " + skill)
				g = reload_state(g)
				expect(g and g.guns[0].skills == [first, second, third], "all variants survive save")


func bad_saves():
	var g = arena()
	var b = place(g, "quake", -2, 0, 10, ["aftershock", "magma", "tunnel"])
	place(g, "ammo", 0, -3)
	g.stock.ammo = 64
	var e = target(g, "crawler", -3, 0)
	for j in 4:
		shoot(g, b, e)
	for field in ["acid", "stun", "quantum", "attackers", "trail"]:
		var s = g.save()
		s.enemies[0][field] = "not a status"
		expect(Battle.restore(s) == null, "invalid enemy " + field)
	for list in [[-1], [D.MAX_TILES], [D.cell(3, 4)]]:
		var s = g.save()
		s.enemies[0].trail = list
		expect(Battle.restore(s) == null, "broken trail")
	var s = g.save()
	s.enemies[0].attackers = [b.i, b.i]
	expect(Battle.restore(s) == null, "duplicate credit invalid")
	s = g.save()
	s.quakes[0].i = D.MAX_TILES
	expect(Battle.restore(s) == null, "invalid source")
	s = g.save()
	s.quakes[0].execute = 12
	expect(Battle.restore(s) == null, "invalid flags")
	s = g.save()
	s.buildings[0].tunnelCD = 35
	expect(Battle.restore(s) == null, "invalid cooldown")
	expect(g.sell(b.i) == "", "sell launcher")
	g = reload_state(g)
	expect(g != null and g.quakes.size() == 5, "detached events restore")
	if g:
		var before = g.enemies[0].hp
		for j in 6:
			Weapons.engage(g, D.TICK)
		expect(g.enemies[0].hp < before and g.quakes.size() == 1, "detached waves settle")
