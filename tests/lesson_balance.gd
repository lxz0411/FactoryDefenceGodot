## Price, routing, resistance and save invariants of the new North Pass.
## Compare identical waves with and without the two suggested wall sections.
extends SceneTree
const D := preload("res://sim/catalog.gd")
const Lesson := preload("res://sim/lesson.gd")
const Battle := preload("res://sim/battle.gd")
const Build := preload("res://sim/construction.gd")
const Pipes := preload("res://sim/pipes.gd")
const Read := preload("res://ui/readout.gd")
var checks := 0
var failures := 0


func check(ok, why):
	checks += 1
	if not ok:
		failures += 1
		push_error(why)


func restored(g):
	var saved = D.numbers(JSON.parse_string(JSON.stringify(g.save(), "", false, true)))
	var copy = Battle.restore(saved)
	check(copy and copy.lesson == g.lesson and copy.wave == g.wave, "restore " + g.lesson)
	if copy:
		check(copy.routes() == g.routes(), "routes preserved at " + g.lesson)
		check(copy.nests.size() == g.nests.size(), "nest count at " + g.lesson)
	return copy


func play(g):
	check(g.start_wave(), "start " + g.lesson)
	for j in 2500:
		g.step()
		if g.phase != "combat":
			break
	check(g.phase == "prep", "end wave")


func first_bend(g, reverse):
	var p = D.posts.academy
	var trial = restored(g)
	trial.lesson = "detour"
	play(trial)
	var direct = g.routes()
	var plan = Build.wall_plan(g, [p.gapA, p.gapB])
	var rerouted = g.routes(plan.field)
	print("Second wave: losses without the walls ", trial.lost)
	check(trial.lost > 0 and rerouted != direct, "the first bend matters")
	check(p.gapA not in rerouted[0] and p.gapB not in rerouted[0], "preview respects both walls")
	check(plan.detour > 0 and plan.price == 10 and plan.filled.size() == 2, "affordable short maze")
	if reverse:
		check(not g.build(p.gapB, "wall"), "reverse first wall")
		check(Lesson.goal(g).at == p.gapA, "guide remaining gap")
		check(not g.build(p.gapA, "wall"), "reverse second wall")
	else:
		check(not Build.lay_walls(g, [p.gapA, p.gapB]).error, "draw the whole bend")


func independent(g, skill):
	var p = D.posts.academy
	check(g.hp == D.rules.coreHP and g.wave == 5 and g.lost == 0, "guided waves without damage")
	check(g.phase == "prep" and g.next_in == null and g.free_training, "unlimited preparation")
	check(g.nests.size() == 2 and g.plan.sources.size() == 2, "both sides")
	check(g.guns.size() == 2 and g.count("wall") == 2, "initial challenge")
	var wallet = g.stock.metal
	check(wallet >= D.types.arc.cost, "enough spare alloy to choose a tower instead of a detour")
	var direct = restored(g)
	play(direct)
	check(direct.lost == 3 and direct.lesson == "review", "opportunity to retry")
	var result = restored(direct)
	var retry = Battle.restore(result.checkpoint)
	check(retry and retry.stock.metal == wallet and retry.lost == 0, "restart at last briefing")
	var extra = restored(g)
	var issue = extra.build(D.cell(3, -5), "arc")
	check(not issue, "other deployments allowed %s, budget %s" % [issue, wallet])
	check(not extra.sell(D.cell(3, -5)) and extra.stock.metal == wallet, "try and undo")
	check(not extra.upgrade(p.gun) and not extra.upgrade(p.gun), "queue available in free play")
	check(restored(extra).buildings[p.gun].has("upgradeQueue"), "keep free-play queue")
	var plan = Build.lay_walls(g, [D.cell(3, -2), D.cell(4, -1)])
	check(plan.price == 10 and plan.detour > 0 and g.guns.size() == 2, "wall-only solution")
	check(g.start_wave(), "second attempt")
	for j in 75:
		g.step()
	g = restored(g)
	for j in 2000:
		if g.phase != "combat":
			break
		g.step()
	print("Last wave ", skill, " / no walls ", direct.lost, " / two walls ", g.lost)
	check(g.lesson == "complete" and g.hp == 1000 and g.kills == 59, "perfect defense " + skill)
	check(restored(g).lesson == "complete", "graduation retained")
	check(not g.start_wave(), "no seventh wave")


func run(skill):
	var g = Battle.new(712, "academy")
	check(g.stock.ammo == 36 and g.stock.metal == 110, "training kit")
	check(g.terrain[g.nests[0].i] == "nest" and g.nests.size() == 1, "only north")
	check(g.terrain[D.nests.academy[1].i] == null, "east gate dormant")
	check(g.smelting == false and g.count("foundry") == 1, "abandoned foundry")
	check(not g.start_wave(), "cannot bypass objectives")
	finish(g, skill)


func finish(g, skill):
	var p = D.posts.academy
	var reverse = skill == "pierce"
	for step in 80:
		g = restored(g)
		if not g or g.ended:
			return
		var order = Lesson.goal(g)
		var issue = ""
		if order.tool == "pipe":
			var path = Pipes.gesture(g, order.from, order.to)
			if reverse:
				path.reverse()
			issue = g.lay_pipe(path).error
		elif order.tool == "wall":
			first_bend(g, reverse)
		elif order.tool:
			issue = g.build(order.at, order.tool)
		elif order.script in ["upgrade", "elite"]:
			issue = g.upgrade(p.gun)
		elif order.script == "specialize":
			check(g.upgrade(p.gun) != "", "shortcut cannot skip guided first choice")
			issue = g.choose(p.gun, skill)
		elif g.lesson == "field":
			independent(g, skill)
			return
		elif g.lesson == "battle" or order.script in ["loadingAmmo", "loadingPower", "loadingMetal", "refitting"]:
			var previous = g.lesson
			for j in 1800:
				g.step()
				if j == 36:
					g = restored(g)
				if g.lesson != previous or (order.script == "refitting" and not g.buildings[p.gun].get("upgrade")):
					break
				if j == 1799:
					issue = "timed out: " + previous
			if g.lesson == "munitions":
				check(g.stock.ammo == 1 and g.lost == 0, "the initial 35 rounds are spent in combat")
			if g.lesson == "supply":
				check(g.stock.ammo == 7, "delivery gates wave three")
		else:
			Lesson.advance(g)
		if issue:
			check(false, issue)
			return
	check(false, "training loop did not finish")


func alerts():
	var g = Battle.new()
	var i := D.cell(-2, 0)
	var j := D.cell(2, 0)
	g.terrain[i] = null
	g.terrain[j] = null
	g.build(i, "gun")
	g.build(j, "arc")
	var hit := {"attackers": [i], "armor": 900, "magic": 0}
	check(Read.breach(g, hit) == "ammoLow", "ammo shortage")
	g.stock.ammo = 36
	check(Read.breach(g, hit) == "powerLow", "power shortage")
	g.stock.power = 60
	check(Read.breach(g, hit) == "highArmor", "physical resistance")
	hit = {"attackers": [j], "armor": 0, "magic": 900}
	check(Read.breach(g, hit) == "highMagicResist", "magic resistance")
	hit.attackers.append(i)
	check(Read.breach(g, hit) == "extendRoute", "position advice")


func _init():
	for skill in ["burst", "pierce"]:
		run(skill)
	for cleared in 3:
		var former = {
			"version": 11, "mode": "range", "wave": cleared, "phase": "prep",
			"lesson": ["munitions", "armor", "last"][cleared], "buildings": [], "stock": {}
		}
		var migrated = Battle.restore(former)
		check(migrated and migrated.wave == cleared + 3, "resume the right briefing")
		if migrated:
			finish(migrated, "burst")
	alerts()
	print("FAIL " if failures else "PASS ", checks, " lesson checks, ", failures, " failures")
	quit(int(failures > 0))
