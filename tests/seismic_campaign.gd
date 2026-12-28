## Legal, timed campaign inputs, no grants. Four quake towers replace the
## mortars. Replay through the boss and eight JSON reloads, seven mid-pulse.
extends "res://tests/campaign.gd"

var signals = {"quake": 0, "magma": 0, "tunnel": 0, "aftershock": 0, "shatter": 0}
var tick := 0
var g
var assists := 0


func advance():
	g.step()
	tick += 1
	for event in g.drain():
		if event.kind == "shot" and event.type == "quake":
			signals.quake += 1
			if event.ignite:
				signals.magma += 1
		elif event.kind in signals:
			signals[event.kind] += 1


func same_pulses(previous: Array) -> bool:
	if previous.size() != g.quakes.size():
		return false
	for j in previous.size():
		var live = g.quakes[j]
		if live.size() != previous[j].size():
			return false
		for key in previous[j]:
			if not live.has(key):
				return false
			var prior = previous[j][key]
			if prior is float or prior is int:
				if absf(live[key] - prior) > 1e-8:
					return false
			elif live[key] != prior:
				return false
	return true


func _init():
	var moments := 0
	var restores := 0
	var orders = D.load_json("res://tests/seismic_orders.json")
	g = Battle.new(712, "campaign", {"towers": ["gun", "rail", "arc", "quake"]}, true)
	for order in orders:
		while tick < order[0]:
			advance()
		if order[1] == "reload":
			if g.quakes:
				moments += 1
			var old = g.save()
			g = Battle.restore(D.numbers(JSON.parse_string(JSON.stringify(old, "", false, true))))
			restores += 1
			if not g or not same_pulses(old.get("quakes", [])):
				push_error("Failed quake round trip at %d" % tick)
				quit(1)
				return
		else:
			var error = issue_order(g, order)
			if error:
				push_error("Rejected %s %s" % [order, error])
				quit(1)
				return
	while not g.ended and tick < 44000:
		advance()
	for b in g.guns:
		assists += b.kills
	var full = g.guns.filter(func(b): return b.type == "quake" and b.level == 10 and b.skills.size() == 3)
	var ok = (
		orders.size() == 399
		and restores == 8
		and moments == 7
		and full.size() == 4
		and not g.gm
		and g.phase == "victory"
		and g.hp == 930
		and g.wave == 15
		and g.kills == 2698
		and assists > g.kills
	)
	for key in signals:
		if signals[key] <= 0:
			ok = false
	print(
		"PASS " if ok else "FAIL ",
		orders.size(),
		" inputs, ",
		moments,
		" active pulse reloads, ",
		tick,
		" ticks, ",
		g.kills,
		" kills and ",
		assists,
		" tower credits, HP ",
		g.hp,
		", events ",
		signals
	)
	quit(int(not ok))
