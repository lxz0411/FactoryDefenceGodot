## A complete 15-wave shelf campaign replayed only through normal player
## actions. Check the live state at the hardest points for JSON resumption.
extends "res://tests/campaign.gd"
const INPUT := "res://tests/polar_orders.json"
var tick := 0
var counts := {}
var reloaded := {}
var sea_hits := 0
var offshore := 0
var high_tide := 0


func check(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL at %d, %s" % [tick, label])


func restore_once(g, name: String):
	if reloaded.has(name):
		return g
	reloaded[name] = g.time
	var raw := JSON.stringify(g.save(), "", false, true)
	var copy = Battle.restore(D.numbers(JSON.parse_string(raw)))
	check(copy != null, "restore during " + name)
	if not copy:
		return g
	check(g.field == copy.field and g.ice == copy.ice and g.seen == copy.seen, "same terrain")
	check(g.superconducting == copy.superconducting, "tower coverage")
	check(copy.enemies.size() == g.enemies.size() and g.kills == copy.kills, "same wave")
	for j in g.enemies.size():
		var a = g.enemies[j]
		var b = copy.enemies[j]
		for key in ["frozen", "chill", "shellHP", "shellClock", "iceLock", "brittle", "pulseIn"]:
			check(
				a.has(key) == b.has(key) and same_value(a.get(key), b.get(key)),
				"enemy %d, %s" % [a.id, key]
			)
	return copy


func _init():
	var g = Battle.new(0, "polar")
	var moves: Array = D.load_json(INPUT)
	var cursor := 0
	var snapshot := ""
	var start := Time.get_ticks_msec()
	while not g.ended and tick < 43000:
		while cursor < moves.size() and moves[cursor][0] == tick:
			var action = moves[cursor]
			var error = Build.repair(g) if action[1] == "repair" else issue_order(g, action)
			check(error == "", str(action) + " " + error)
			cursor += 1
		g.step()
		tick += 1
		for event in g.drain():
			counts[event.kind] = counts.get(event.kind, 0) + 1
			match event.kind:
				"clear":
					print(
						"Wave ",
						g.wave,
						" | HP ",
						g.hp,
						" | kills ",
						g.kills,
						" | towers ",
						g.guns.size(),
						" | ice ",
						g.ice.size()
					)
				"shot":
					if event.get("hail"):
						snapshot = "hail"
					if event.get("crystal"):
						snapshot = "diamond"
					if g.ice.has(event.i):
						offshore += 1
				"iceBreak", "glaciate":
					snapshot = event.kind
				"siren":
					if g.guns.any(func(b): return b.has("dragUntil")):
						snapshot = "siren"
		if g.wave == 15 and tick % 5 == 0:
			for enemy in g.enemies:
				if enemy.type == "leviathan" and g.submerged(enemy) and g.visible(enemy):
					high_tide += 1
					if enemy.hurt > 0.:
						sea_hits += 1
		if not snapshot.is_empty():
			g = restore_once(g, snapshot)
			snapshot = ""
	check(not g.gm and cursor == moves.size(), "complete ordinary player inputs")
	check(g.phase == "victory" and g.wave == 15, "victory through all waves")
	check(g.kills == 2689 and g.lost == 10 and g.hp == 25, "same outcome after reloads")
	check(g.kills + g.lost == 2699 and counts.get("clear") == 15, "every unit accounted for")
	check(high_tide > 0 and sea_hits > 0, "boss damaged while swimming")
	check(offshore > 0, "firing from artificial ice")
	for state in ["diamond", "hail", "siren", "glaciate", "iceBreak"]:
		check(reloaded.has(state), "live round trip during " + state)
	check(counts.get("iceBreak", 0) >= 2, "multiple ice shell breaks")
	print(
		"PASS" if not failures else "FAIL",
		" ",
		checks,
		" checks, ",
		cursor,
		" inputs, ",
		tick,
		" ticks, ",
		offshore,
		" offshore shots, ",
		counts.get("iceBreak", 0),
		" breaks, ",
		reloaded,
		" saves, ",
		Time.get_ticks_msec() - start,
		" ms, ",
		failures,
		" failures"
	)
	quit(mini(failures, 1))
