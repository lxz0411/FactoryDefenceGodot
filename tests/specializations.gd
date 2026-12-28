## Combat snapshots from the browser reference with revised balance and targeting. Each of the 32 complete
## specializations is exercised with four policies and two JSON round trips.
extends SceneTree
const D := preload("res://sim/catalog.gd")
const Battle := preload("res://sim/battle.gd")
var failed := 0
var checks := 0
var numbers := 0
var peak_delta := 0.0


func _init():
	var fixture = D.load_json("res://tests/specializations.json")
	var combinations := {}
	for sample in fixture.tests:
		var scenario = "%s %s %s" % [sample.type, "/".join(sample.skills), sample.priority]
		combinations[scenario] = true
		var issue := simulate(sample, fixture.targets)
		if issue:
			if failed < 4:
				push_error(scenario + " " + issue)
			failed += 1
	if combinations.size() != 128 or checks != 640:
		failed += 1
	print(
		"PASS" if not failed else "FAIL",
		" ",
		combinations.size(),
		" loadouts and policies, ",
		checks,
		" observations, ",
		numbers,
		" values, max delta ",
		peak_delta,
		", ",
		failed,
		" failures"
	)
	quit(1 if failed else 0)


func simulate(sample, targets: Array) -> String:
	var g = Battle.new(712)
	var issue: String = g.build(D.cell(-2, 0), sample.type)
	if issue:
		return issue
	var b = g.guns[0]
	b.level = 10
	b.skills = sample.skills.duplicate()
	b.priority = sample.priority
	# Keep the same number of available shots as the browser trial. The
	# disconnected plant contributes storage only, with zero production.
	var cost: int = {"gun": 3, "mortar": 14}.get(sample.type, 1)
	var previous: int = 5 if sample.type == "mortar" else 1
	if cost > 1 and g.build(D.cell(2, 0), "ammo"):
		return "cannot expand trial storage"
	g.start_wave()
	g.spawned = g.plan.count
	g.stock.ammo = 36 * cost / float(previous)
	g.stock.power = g.cap.power
	for j in targets.size():
		var marker = targets[j]
		g.spawn({"type": marker[0], "source": D.cell(marker[1], marker[2]), "offset": 0, "v": 0.14})
		var e = g.enemies.back()
		e.max = 30000
		e.hp = 12000 + 900 * j
	var tick := 0
	for expected in sample.observations:
		while tick < expected[0]:
			g.step()
			tick += 1
			if tick in [24, 91]:
				g = Battle.restore(D.numbers(JSON.parse_string(JSON.stringify(g.save(), "", false, true))))
				if not g:
					return "failed reload"
				b = g.guns[0]
		var lock = b.get("laserTarget")
		var row := [
			tick,
			b.done,
			b.burst,
			b.get("charge", 0),
			lock if lock != null else -1,
			g.stock.ammo,
			g.stock.power,
			g.shells.size()
		]
		for e in g.enemies:
			row.append_array(
				[e.id, e.hp, e.slow, e.get("burn", {}).get("remaining", 0), e.get("armorBreak", 0)]
			)
		checks += 1
		if row.size() != expected.size():
			return "enemy count at %d, actual %d vs expected %d" % [tick, row.size(), expected.size()]
		for j in row.size():
			var reference = expected[j] * cost / float(previous) if j == 5 else expected[j]
			var delta := absf(row[j] - reference)
			numbers += 1
			peak_delta = maxf(delta, peak_delta)
			if delta > 0.000001:
				return "tick %d index %d observed %.9f expected %.9f" % [tick, j, row[j], reference]
	return ""
