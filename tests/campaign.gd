## Replay timestamped player actions, including mid-boss save & restore.
## Check the start, midpoint and completion of each of the fifteen waves.
extends SceneTree
const Battle := preload("res://sim/battle.gd")
const D := preload("res://sim/catalog.gd")
const Build := preload("res://sim/construction.gd")
const Weapons := preload("res://sim/weapons.gd")
const CHECKPOINTS := 2 * 15 * 3
var failures := 0
var checks := 0


# Decimal quantities can move by one binary ULP when a JSON fixture is
# parsed. Compare at the same eight decimals used by the simulation.
func same_value(a, b) -> bool:
	if a is float or b is float:
		return D.precise(a) == D.precise(b)
	return a == b


func readout(g) -> Array:
	var row := [
		g.phase,
		g.wave,
		g.hp,
		g.kills,
		g.spawned,
		g.enemies.size(),
		g.packets.size(),
		g.buildings.size(),
		g.core_level
	]
	for key in D.data.stock:
		row.append(g.stock[key])
	return row


func issue_order(g, action) -> String:
	var issue = ""
	match action[1]:
		"build":
			issue = g.build(action[2], action[3])
		"sell":
			issue = g.sell(action[2])
		"collect":
			if not Build.collect(g, action[2]):
				issue = "cache"
		"upgrade":
			issue = g.upgrade(action[2])
		"chooseSkill":
			issue = g.choose(action[2], action[3])
		"setPriority":
			issue = g.set_priority(action[2], action[3])
		"layPipe":
			issue = g.lay_pipe(action[2]).error
		"startWave":
			if not g.start_wave():
				issue = "wave"
		"strike":
			issue = Weapons.strike(g, action[2])
		_:
			return "invalid command"
	return issue


func run(mode, actions):
	var g = Battle.new(2137, "dunes") if mode == "dunes" else Battle.new(712, "campaign", null, true)
	var tick := 0
	var shocks := 0
	var repairs := 0
	for action in actions:
		while tick < action[0]:
			g.step()
			for event in g.drain():
				if event.kind == "shock":
					shocks += 1
			if g.stations.any(func(s): return not s.get("drones", []).is_empty()):
				repairs += 1
			tick += 1
		var issue = ""
		match action[1]:
			"reload":
				g = Battle.restore(D.numbers(JSON.parse_string(JSON.stringify(g.save(), "", false, true))))
			"check":
				var actual := readout(g)
				for j in actual.size():
					if not same_value(actual[j], action[2][j]):
						issue = str(actual)
				checks += 1
			_:
				issue = issue_order(g, action)
		if issue:
			push_error("%s tick %s %s got %s" % [mode, tick, str(action), issue])
			failures += 1
			return
	print(mode, " at ", tick, " ticks: ", readout(g), " shocks ", shocks, " repairing ticks ", repairs)
	if (
		g.phase != "victory"
		or g.hp != 1000
		or g.kills != 2699
		or (mode == "dunes" and (shocks == 0 or repairs == 0))
	):
		failures += 1
	g.continue_endless()
	if not g.start_wave() or g.plan.count <= 640 or g.wave != 16:
		failures += 1


func _init():
	var start := Time.get_ticks_msec()
	var batches = D.load_json("res://tests/orders.json")
	for mode in batches:
		run(mode, batches[mode])
	print(
		"PASS Campaigns: " if not failures and checks == CHECKPOINTS else "FAIL Campaigns: ",
		checks,
		" observations, ",
		failures,
		" failures, ",
		Time.get_ticks_msec() - start,
		" ms"
	)
	quit(1 if failures or checks != CHECKPOINTS else 0)
