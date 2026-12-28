## Contact geometry and integration, using the public movement step.
extends "res://tests/arsenal.gd"


func link_arena(left: Array, right: Array, z := 2):
	var g = arena()
	place(g, "arc", -3, -1, 3 if left else 1, left)
	place(g, "arc", -3, z, 3 if right else 1, right)
	return g


func test_contact():
	for pair in [[["frost"], []], [[], ["frost"]], [["frost"], ["chain"]], [["frost"], ["frost"]]]:
		var g = link_arena(pair[0], pair[1])
		var e = target(g, "crawler", -3, 0, 1.0)
		var sum_attack = g.damage_of(g.guns[0]) + g.damage_of(g.guns[1])
		g.move(.1)
		close(e.progress, .05, "60 percent slow once " + str(pair))
		close(e.max - e.hp, sum_attack * .02, "one link per pair " + str(pair))
		g.toggle(g.guns[0].i)
		g.move(.1)
		close(e.progress, .175, "no residual slow when disabled")
		close(e.max - e.hp, sum_attack * .02, "disabled endpoint")
		g.toggle(g.guns[0].i)
		expect(not g.upgrade(g.guns[1].i), "start refit")
		g.move(.1)
		close(e.progress, .3, "upgrading endpoint")
		expect(not g.sell(g.guns[1].i), "sell endpoint")
		g.move(.1)
		close(e.progress, .425, "no orphaned link")
	var g = link_arena(["chain"], [])
	var e = target(g, "crawler", -3, 0, 1.0)
	# Walk along the segment to remain inside its 0.3-tile radius for the repair.
	e.to = D.cell(-3, 1)
	g.move(.1)
	close(e.progress, .125, "no 3A owner")
	close(e.hp, e.max, "no passive damage on basic towers")
	expect(g.choose(g.guns[1].i, "frost") != "", "level check")
	g.guns[1].level = 3
	expect(g.choose(g.guns[1].i, "frost") == "", "activate dynamically")
	g.move(.1)
	close(e.progress, .175, "selecting the skill connects existing towers")
	g.guns[0].hp = 0
	Hull.step(g, D.TICK)
	g.move(.1)
	close(e.progress, .3, "wreck")
	g.guns[0].hp = 10
	Hull.step(g, D.TICK)
	g.move(.1)
	close(e.progress, .425, "incomplete repair leaves link disabled")
	g.guns[0].hp = g.guns[0].maxHp
	Hull.step(g, D.TICK)
	g.move(.1)
	close(e.progress, .475, "full repair reconnects")


func geometry():
	var g = link_arena(["frost"], [])
	for point in [
		[-3.3, 0, true],
		[-2.7, 0, true],
		[-3.301, 0, false],
		[-2.699, 0, false],
		[-3, -1.001, false],
		[-3, 2.001, false],
		[-3, -1.0, true],
		[-3, 2.0, true]
	]:
		var e = target(g, "crawler", point[0], point[1])
		g.move(D.TICK)
		expect((e.hp < e.max) == point[2], "cylinder includes only its span and .3 radius " + str(point))
		g.enemies.clear()
	g = link_arena(["frost"], [], 3)
	var far = target(g, "crawler", -3, 0)
	g.move(D.TICK)
	close(far.hp, far.max, "no link out of range")
	g = arena()
	place(g, "arc", -3, -1, 3, ["frost"])
	place(g, "arc", -1, -3, 1)
	var inside = target(g, "crawler", -2.21, -2.21)
	var outside = target(g, "crawler", -2.213, -2.213)
	g.move(D.TICK)
	expect(inside.hp < inside.max and outside.hp == outside.max, "diagonal distance, not axis-aligned box")
	g = arena()
	place(g, "arc", -3, -1, 3, ["frost"])
	place(g, "rail", -3, 2, 1)
	var rail = target(g, "crawler", -3, 0)
	g.move(D.TICK)
	expect(rail.hp == rail.max, "no link to a railgun")


func damage():
	var g = link_arena(["frost"], [])
	g.core_level = 3
	var e = target(g, "swift", -3, 0)
	var amount = (g.damage_of(g.guns[0]) + g.damage_of(g.guns[1])) * .2 * .1
	for tick in 30:
		g.move(D.TICK)
	close(e.max - e.hp, amount, "full second, both ends, core buff and magic resistance")
	g = link_arena(["frost"], [])
	e = target(g, "crawler", -3, 0, 1.0)
	g.move(.1)
	g = reload_state(g)
	expect(g != null, "saved during contact")
	if not g:
		return
	e = g.enemies[0]
	g.move(.1)
	close(e.progress, .1, "contact resumes from world position")
	e.x = -2.59
	e.progress = .41
	var hp = e.hp
	g.move(.1)
	close(e.progress, .535, "leaving line removes slow immediately")
	close(hp, e.hp, "no damage outside")
	g = link_arena(["frost"], [])
	e = target(g, "crawler", -3, 0)
	e.hp = .01
	g.stock.metal = 100
	var credit = g.stock.metal
	g.move(.1)
	g.move(.1)
	expect(
		e.hp <= 0 and g.kills == 1 and g.guns[0].kills == 1 and g.guns[1].kills == 1,
		"one global kill, credit to both link endpoints"
	)
	close(g.stock.metal - credit, D.bugs.crawler.reward, "one reward")
	g = link_arena(["frost", "reach"], ["frost", "reach"])
	for tower in g.guns:
		tower.level = 6
	e = target(g, "crawler", -3, 0)
	g.move(.1)
	close(e.max - e.hp, 2 * g.damage_of(g.guns[0]) * .02 * 1.2, "voltage field boosted once")
	g = link_arena(["frost"], [])
	var left = place(g, "arc", -4, 0, 3, ["frost"])
	var right = place(g, "arc", -2, 0)
	e = target(g, "crawler", -3, 0, 1.0)
	var total = 0.0
	for a in g.guns:
		total += g.damage_of(a)
	g.move(.1)
	close(e.max - e.hp, total * .02, "two distinct crossing links deal independent damage")
	close(e.progress, .05, "crossing links do not multiply slows")


func _init():
	test_contact()
	geometry()
	damage()
	print("FAIL" if failures else "PASS", " ", checks, " link checks, ", failures, " failures")
	quit(1 if failures else 0)
