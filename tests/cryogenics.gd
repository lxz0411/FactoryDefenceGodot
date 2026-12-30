extends "res://tests/arsenal.gd"
const Cryo := preload("res://sim/cryogenics.gd")
const Seismic := preload("res://sim/seismograph.gd")


func _init():
	frost()
	supercool()
	burst_and_hail()
	divers()
	siren()
	leviathan()
	print("FAIL" if failures else "PASS", " ", checks, " cryogenic checks, ", failures, " failures")
	quit(int(failures > 0))


func frost():
	var g = arena()
	var b = place(g, "cryo", -2, 0)
	var a = target(g, "crawler", -4, 0)
	var edge = target(g, "brute", -4, .5)
	var outside = target(g, "crawler", -4, .501)
	a.speed = 1
	expect(D.types.cryo.cost == 65 and D.reach(b) == 2 and D.shot_cost(b) == 4, "kit and cost")
	expect(D.damage_kind("cryo") == "magic", "spell")
	g.stock.power = 3
	Weapons.engage(g, D.TICK)
	expect(b.done == 0, "no partial shots")
	g.stock.power = 20
	Weapons.engage(g, D.TICK)
	expect(b.done == 1 and g.stock.power == 16, "one payment per blast")
	close(b.cd, 1.8, "base interval")
	close(a.hp, a.max - 10, "main damage")
	close(edge.hp, edge.max - 10, "spell at radius")
	close(outside.hp, outside.max, "outside")
	close(Weapons.speed(a, g), .70, "30 percent slow")
	for j in 41:
		Cryo.expire(a, D.TICK)
	close(Weapons.speed(a, g), .70, "41 ticks still chilled")
	Cryo.expire(a, D.TICK)
	close(Weapons.speed(a, g), 1., "1.4 seconds")
	b.level = 3
	b.skills = ["permafrost"]
	shoot(g, b, a)
	close(Weapons.speed(a, g), .5, "high efficiency")
	b.skills = ["brittle", "nitrogen"]
	b.level = 6
	g.stock.power = 100
	for j in 3:
		shoot(g, b, a)
		expect(a.has("frozen") == (j == 2), "third shot only")
	close(a.frozen, 1.5, "liquid nitrogen")
	close(Weapons.speed(a, g), 0., "immobile")
	var before: float = edge.hp
	Weapons.hit(g, edge, 100, null, 0., "physical")
	close(before - edge.hp, 11.5, "physical boost after armor")
	before = edge.hp
	Weapons.hit(g, edge, 100, null, 0., "magic")
	close(before - edge.hp, 100, "no spell boost")
	var copy = reload_state(g)
	expect(copy and copy.enemies[0].frozen == 1.5 and copy.enemies[1].brittle == 1.4, "effect timers")
	for j in 45:
		Cryo.expire(a, D.TICK)
	expect(not a.has("frozen") and not a.has("brittle") and not a.has("chill"), "ice expired")


func supercool():
	var g = arena()
	var first = place(g, "cryo", -2, 0, 6, ["brittle", "supercool"])
	var second = place(g, "cryo", -3, 0, 6, ["permafrost", "supercool"])
	var near = place(g, "gun", -2, -3)
	var far = place(g, "gun", -2, -4)
	close(D.reach(first), 3, "range")
	close(g.interval_factor(first), .90, "own emitter does not stack")
	close(g.interval_factor(near), .90, "outer edge")
	close(g.interval_factor(far), 1., "outside")
	first.cd = 1.8
	for j in 48:
		Hull.step(g, D.TICK)
	expect(first.cd > 0, "no early shot")
	Hull.step(g, D.TICK)
	close(first.cd, 0., "49 ticks of cooldown")
	g.toggle(second.i)
	g.stock.metal = 1000
	g.upgrade(first.i)
	close(g.interval_factor(near), 1., "refit disables aura")
	Hull.complete_queue(g, first)
	close(g.interval_factor(near), .9, "refit restores aura")


func burst_and_hail():
	var g = arena()
	var b = place(g, "cryo", -2, 0, 10, ["brittle", "supercool", "diamond"])
	var a = target(g, "crawler", -5, 0)
	var far = target(g, "crawler", -2, -3)
	var out = target(g, "crawler", -2, -3.01)
	var expected: float = D.js_round(10 * 1.35 * D.damage_scale({"type": "cryo", "level": 10}))
	close(g.damage_of(b), expected, "attack times 135 percent")
	shoot(g, b, a)
	close(b.cd, 2.4, "ice crystal interval before aura")
	close(a.hp, a.max - expected, "first edge")
	close(far.hp, far.max - expected, "other edge")
	close(out.hp, out.max, "range cutoff")
	g = arena()
	b = place(g, "cryo", -2, 0, 10, ["permafrost", "nitrogen", "hail"])
	g.stock.power = 500
	a = target(g, "crawler", -3, 0)
	far = target(g, "crawler", -3, .7)
	out = target(g, "crawler", -3, .701)
	for j in 18:
		target(g, "crawler", -3, -.3)
	for j in 3:
		shoot(g, b, a)
	expect(b.hailCharge == 19, "same targets count once")
	target(g, "crawler", -3, .2)
	shoot(g, b, a)
	expect(b.hailCharge == 20 and far.hp == far.max, "bank until next shot")
	var h = reload_state(g)
	expect(h and h.buildings[b.i].hailSeen.size() == 20, "unique target history survives save")
	Weapons.engage(g, D.TICK)
	expect(b.done == 4 and b.hailCharge == 20, "cannot shoot while cooling")
	shoot(g, b, a)
	close(far.hp, far.max - g.damage_of(b) * 2.2, "hail damage and radius")
	close(out.hp, out.max, "hail boundary")
	expect(b.hailCharge == 1 and b.done == 5, "one new victim")
	shoot(g, b, a)
	expect(not g.events.back().hail, "one ball per charge")
	# A dense hit may bank several thresholds. They are spent on separate,
	# fully paid shots even when the next threshold is already available.
	b.hailCharge = 40
	var supply: float = g.stock.power
	shoot(g, b, a)
	expect(g.events.back().hail and b.hailCharge == 20, "first banked hail")
	Weapons.engage(g, D.TICK)
	expect(b.hailCharge == 20 and b.cd > 0., "no bonus attack on the next tick")
	shoot(g, b, a)
	expect(g.events.back().hail and b.hailCharge == 0, "second banked hail")
	close(supply - g.stock.power, 2 * D.shot_cost(b), "one payment per projectile")


func swimmer(g, type, x = 5):
	g.spawn({"type": type, "source": D.cell(x, 0), "offset": 0., "v": 1.})
	var e = g.enemies.back()
	e.hp = 1000
	e.max = 1000
	return e


func divers():
	var g = Battle.new(0, "polar")
	var b = place(g, "quake", 2, 0, 10, ["resonance", "acid", "tunnel"])
	var e = swimmer(g, "shellback")
	expect(g.visible(e) and not g.targetable(e), "visible wake, no lock")
	expect(not Weapons.target(g, b, 2, 0, 4), "no primary target")
	expect(not Seismic.contains_enemy(g, 2, 0, 4), "no quake")
	Weapons.blast(g, 5, 0, 2, 90, null, true, 0., 12.)
	Weapons.hit(g, e, 300, b)
	Seismic.tunnel(g, b, 21.)
	Seismic.fire(g, b, 30, {"x": 2, "z": 0})
	expect(e.hp == e.max and not e.has("burn") and not e.has("acid"), "no hits below water")
	expect(not e.has("tunnelCount") and not e.has("stun"), "no underwater control")
	var outer = swimmer(g, "skimmer", 6)
	expect(not g.targetable(outer), "swimmer submerged three tiles from shore")
	place(g, "cryo", 3, 0)
	expect(g.targetable(e) and g.targetable(outer), "new ice exposes swimmers through the outer row")
	Weapons.hit(g, e, 10, b, 0., "magic")
	close(e.hp, e.max - 10, "now vulnerable")
	g.sell(D.cell(3, 0))
	for j in 150:
		g.step()
	expect(not g.targetable(e), "submerge on thaw")
	e.from = D.cell(4, 0)
	e.to = D.cell(3, 0)
	e.progress = .5
	expect(g.targetable(e), "first natural ice tile")


func siren():
	var g = Battle.new(0, "polar")
	var a = place(g, "gun", 2, 0)
	var c = place(g, "cryo", 2, 1)
	var far = place(g, "wall", 2, 2)
	var e = swimmer(g, "siren", 3)
	for j in 149:
		Hull.pulse_attack(g, e, D.TICK)
	expect(a.hp == 100, "no early pulse")
	Hull.pulse_attack(g, e, D.TICK)
	expect(a.hp == 70 and c.hp == 70 and far.hp == 100, "1.5 cells, 30 damage")
	close(g.interval_factor(c), 1., "freezer exempt from drag")
	close(g.interval_factor(a), 1.15, "15 percent delay")
	g.time = 2.
	Hull.pulse_attack(g, e, 5.)
	close(a.dragUntil, 7., "refresh duration")
	close(g.interval_factor(a), 1.15, "no stacking")
	a.cd = 1.
	for j in 34:
		g.step()
	expect(a.cd > 0, "maintains delay")
	g.step()
	close(a.cd, 0., "1.15 seconds rounded up")
	for j in 115:
		g.step()
	close(g.interval_factor(a), 1., "back to normal after five seconds")


func leviathan():
	var g = Battle.new(0, "polar")
	var e = swimmer(g, "leviathan")
	expect(g.submerged(e) and g.targetable(e), "exposed over the waves")
	expect(D.armor(e) == 100 and D.resistance(e, "magic") == 100, "tier 2 both")
	for k in 899:
		Cryo.armor(g, e, D.TICK)
	expect(not e.has("shellHP"), "not armored before 30")
	Cryo.armor(g, e, D.TICK)
	close(e.shellHP, 200., "20 percent max health")
	Weapons.hit(g, e, 1000., null, 0., "magic")
	close(e.shellHP, 200., "spell immune")
	Weapons.hit(g, e, 80., null, 0., "physical")
	close(e.shellHP, 100., "2.5x physical")
	Weapons.hit(g, e, 50., null, 0., "burn")
	close(e.shellHP, 50., "2x burn through magic immunity")
	var copy = reload_state(g)
	expect(copy and copy.enemies[0].shellHP == 50, "shell restored")
	Weapons.hit(g, e, 60., null, 0., "physical")
	expect(not e.has("shellHP") and e.iceLock == 4, "broken armor")
	close(e.hp, 990., "overkill limited to unspent health damage")
	close(Weapons.speed(e, g), 0., "immobilized")
	for k in 120:
		Cryo.expire(e, D.TICK)
	expect(Weapons.speed(e, g) > 0, "moves again")
	e.from = D.cell(3, 0)
	for k in 1199:
		Cryo.armor(g, e, D.TICK)
	expect(not e.has("shellHP"), "no early land armor")
	Cryo.armor(g, e, D.TICK)
	close(e.shellHP, 200., "forty seconds on land")
