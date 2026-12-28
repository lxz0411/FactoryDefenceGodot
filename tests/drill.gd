extends SceneTree
const D := preload("res://sim/catalog.gd")
const Battle := preload("res://sim/battle.gd")
var errors := 0


func read(g):
	var row = [g.phase, g.kills, g.hp, g.spawned, g.enemies.size(), g.shells.size(), g.packets.size()]
	for key in D.data.stock:
		row.append(g.stock[key])
	for key in ["x", "z", "hp"]:
		row.append(g.enemies[0][key] if g.enemies else 0)
	var done := 0
	for b in g.guns:
		done += b.done
	row.append(done)
	return row


func _init():
	var expected = D.load_json("res://tests/drill.json")
	var start = Time.get_ticks_msec()
	var g = Battle.restore(D.load_json("res://tests/late_basin.json"))
	if not g:
		push_error("Invalid drill snapshot")
		quit(1)
		return
	g.start_wave()
	var checks := 0
	for tick in 7200:
		if expected.has(str(tick)):
			checks += 1
			var row = read(g)
			var ref = expected[str(tick)]
			for i in row.size():
				if row[i] == ref[i] or (i > 0 and absf(row[i] - ref[i]) < 0.000001):
					continue
				if errors < 3:
					print("Tick ", tick, " field ", i, " got ", row, " expected ", ref)
				errors += 1
		if g.phase != "combat":
			break
		if tick == 630 or tick == 1330:
			g = Battle.restore(D.numbers(JSON.parse_string(JSON.stringify(g.save(), "", false, true))))
		g.step()
	print(
		"PASS Endgame " if not errors and checks == expected.size() and checks == 30 else "FAIL Endgame ",
		g.phase,
		" | HP ",
		g.hp,
		" | kills ",
		g.kills,
		" | ",
		checks,
		"/",
		expected.size(),
		" comparisons | ",
		errors,
		" differences in ",
		Time.get_ticks_msec() - start,
		" ms"
	)
	quit(1 if errors or checks != expected.size() or checks != 30 else 0)
