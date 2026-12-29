## Run legal campaign plays and record the actual demand of each combat tick.
## The optional line comparison replays that demand through isolated factories,
## without changing kills, availability of targets or the original player orders.
extends "res://tests/campaign.gd"
const Industry := preload("res://sim/industry.gd")
const Rig := preload("res://tests/supply_rig.gd")
const KEYS := ["ammo", "power"]
var g
var tick := 0
var sample := {}
var mode: String
var observations := []
var impulse := {}
var earned := 0


func measure():
	var rates = Industry.rates(g)
	sample = {"wave": g.wave, "duration": 0, "core": g.core_level}
	for key in KEYS:
		sample[key] = {
			"initial": g.stock[key], "low": g.stock[key], "cost": 0, "ticks": [],
			"rate": snappedf(rates[key].output, 0.01), "limit": g.cap[key],
			"peak": snappedf(rates[key].usage, 0.01)
		}


func advance():
	var combat = g.phase == "combat"
	if combat:
		sample.duration += 1
		for key in KEYS:
			var r = sample[key]
			var amount = impulse.get(key, 0)
			r.ticks.append(amount)
			r.cost += amount
			r.low = minf(r.low, g.stock[key])
		impulse.clear()
	g.step()
	for event in g.drain():
		if event.kind == "upgrade" and event.get("automatic", false):
			earned += 1
		if event.kind == "shot":
			# A kill can raise the tower's level on the same tick as this shot.
			var r = sample[D.types[event.type].resource]
			var amount = D.shot_cost(event)
			r.ticks[-1] += amount
			r.cost += amount
		if event.kind == "start":
			measure()
	tick += 1
	if not combat:
		return
	for key in KEYS:
		sample[key].low = minf(sample[key].low, g.stock[key])
	if g.phase == "combat":
		return
	# Measure completed levels only. Prepaid jobs are not usable firepower.
	sample.levels = g.guns.map(func(b): return b.level)
	sample.levels.sort()
	sample.levels.reverse()
	observations.append(sample)
	print(mode, " wave ", g.wave, " levels ", sample.levels, " earned so far ", earned)
	var cells = [mode, "wave", g.wave, "core", sample.core, "hp", g.hp, "seconds", snappedf(sample.duration * D.TICK, 0.1)]
	for key in KEYS:
		var r = sample[key]
		cells.append_array([key, r.rate, r.peak, r.initial, r.cost, r.low])
	print(" ".join(cells))


func require(ok, detail):
	if not ok:
		push_error(mode + " " + detail)
		failures += 1


## Expectations apply only to these recorded inputs. No wave or tactic
## influences the price, the promotion threshold or the legal tower cap.
func compare_progress():
	for record in observations:
		require(not record.levels.is_empty(), "no guns in wave %d" % record.wave)
		if record.levels.is_empty():
			return
	require(earned > 0, "towers never earned a level")
	var tenth: Array = observations[9].levels
	var full := tenth.count(10)
	var middle := tenth.filter(func(lv): return lv >= 5 and lv <= 7).size()
	var remaining := tenth.size() - full
	var final: Array = observations[-1].levels
	print("PACE ", mode, " wave 10 maxed ", full, "/", tenth.size(),
		" other towers L5-7 ", middle, "/", remaining,
		" wave 15 maxed ", final.count(10), "/", final.size())
	require(observations[5].levels[0] < 10, "opening already maxed")
	require(final.count(10) > full and final.count(10) < final.size(), "late progression")
	# Both current maps use a pair of priority towers and a wider support line.
	if mode in ["frontier", "dunes"]:
		require(full >= 2 and full <= 4, "wave 10 lead towers")
		require(2 * middle > remaining, "wave 10 support levels")


func compare_lines():
	for section in [[7, 10, 4], [12, 15, 6 if mode != "dunes" else 7]]:
		var data = observations.slice(section[0] - 1, section[1])
		var tag := "%d-%d" % [section[0], section[1]]
		for key in KEYS:
			var missing := {}
			var used := 0
			for sample_wave in data:
				used += sample_wave[key].cost
			for source in [
				"plain", "rich", "pair", "plain_depot", "rich_depot", "auxiliary", "parallel",
				"basic", "basic_rich"
			]:
				var result = Rig.replay(data, key, section[2], source)
				print(mode, " ", tag, " ", result)
				require(result.total == used, tag + " demand mismatch for " + key)
				missing[source] = result.miss
			require(missing.basic_rich <= missing.basic, tag + " richer starter mine regressed " + key)
			require(missing.plain <= missing.basic, tag + " upgraded mine regressed " + key)
			require(missing.rich <= missing.plain, tag + " rich deposit regressed " + key)
			require(missing.pair <= missing.plain, tag + " second mine regressed " + key)
			require(missing.plain_depot <= missing.plain, tag + " storage regressed " + key)
			require(missing.rich_depot <= missing.rich, tag + " rich storage regressed " + key)
			require(missing.parallel == 0, tag + " two production lines cannot sustain " + key)
			if section[0] == 7:
				# Without a pipe speed multiplier, the heaviest arc load may
				# need a second, basic processor on the original mine.
				require(missing.auxiliary == 0, tag + " midgame shortfall with one extra processor " + key)
				require(missing.plain <= used * .05, tag + " excessive midgame shortfall " + key)
			elif (mode == "dunes" and key == "ammo") or (mode != "dunes" and key == "power"):
				require(missing.plain > missing.auxiliary, tag + " expected a reason to expand " + key)
				require(missing.basic > missing.basic_rich and missing.basic_rich > missing.plain,
					tag + " expected a return on rich ore and miner investment " + key)


func scenario(id):
	mode = id
	tick = 0
	earned = 0
	sample = {}
	observations = []
	impulse.clear()
	var orders: Array
	match id:
		"frontier":
			# New ore generation, two southern defenses moved back one square,
			# a turn on the west approach and a remote crystal mine before wave 12.
			g = Battle.new(519, "campaign")
			orders = D.load_json("res://tests/frontier_orders.json")
		"quake":
			g = Battle.new(712, "campaign", {"towers": ["gun", "arc", "rail", "quake"]}, true)
			orders = D.load_json("res://tests/seismic_orders.json")
		_:
			g = Battle.new(2137, "dunes") if id == "dunes" else Battle.new(712, "campaign", null, true)
			orders = D.load_json("res://tests/orders.json")[id]
	for order in orders:
		while tick < order[0] and not g.ended:
			advance()
		if order[1] == "check":
			var row = readout(g)
			if range(row.size()).any(func(i): return not same_value(row[i], order[2][i])):
				push_error("%s %s inconsistent checkpoint" % [mode, tick])
				failures += 1
				return
		elif order[1] == "reload":
			g = Battle.restore(D.numbers(JSON.parse_string(JSON.stringify(g.save(), "", false, true))))
			if not g:
				push_error("Rejected reload at " + str(tick))
				failures += 1
				return
		else:
			var issue = issue_order(g, order)
			if issue:
				push_error("Rejected %s %s %s %s" % [mode, tick, order, issue])
				failures += 1
				return
			if order[1] == "startWave":
				measure()
				g.drain()
			elif order[1] == "strike":
				for key in KEYS:
					impulse[key] = D.data.weapons.pulse[key]
	while g.phase == "combat" and tick < 60000:
		advance()
	print("RESULT ", mode, " ", g.phase, " kills ", g.kills, " hp ", g.hp)
	if g.phase != "victory" or g.gm or observations.size() != 15:
		failures += 1
		return
	if mode == "frontier":
		var mine = D.cell(12, 6)
		require(not g.classic and g.rich.has(mine), "missing remote crystal deposit")
		require(g.buildings.get(mine, {}).get("done", 0) > 0, "remote mine never delivered")
		require(g.hp == D.rules.coreHP and g.lost == 0, "west turn lost enemies")
	for record in observations.slice(6):
		# Real stocks must leave headroom for a full shot of the costliest weapon.
		for key in KEYS:
			var floor_cost = 0
			for type in D.towers:
				if D.types[type].resource == key:
					floor_cost = maxi(floor_cost, D.shot_cost({"type": type}, D.data.tiers[-1]))
			require(record[key].low >= floor_cost, "wave %s: low %s" % [record.wave, key])
	compare_progress()
	compare_lines()
	checks += observations.size()


func _init():
	var args = OS.get_cmdline_user_args()
	print("Per resource: output/s, full-load/s, starting stock, expenditure, lowest stock")
	for id in ["campaign", "dunes", "quake", "frontier"]:
		if not args or id in args:
			scenario(id)
	print("FAIL " if failures or not checks else "PASS ", checks, " waves, ", failures, " failures")
	quit(int(failures > 0 or not checks))
