extends SceneTree
const D := preload("res://sim/catalog.gd")
const Terrain := preload("res://sim/terrain.gd")
const Waves := preload("res://sim/waves.gd")
var problems := 0


func verify(ok: bool, reason: String):
	if not ok:
		problems += 1
		push_error(reason)


func _init():
	var fixtures = D.load_json("res://tests/geography.json")
	var waves := 0
	for f in fixtures:
		var label := "%s %d " % [f.mode, f.seed]
		var terrain := Terrain.generate(f.mode, f.seed)
		var field := Terrain.flow(terrain, {})
		var seen := Terrain.vision({}, 21 if f.mode == "dunes" else 18, f.mode in ["academy", "range"])
		var map_codes := ""
		var seen_codes := ""
		for i in terrain.size():
			map_codes += terrain[i][0] if terrain[i] else "."
			seen_codes += str(seen[i])
		verify(map_codes == f.map, label + "terrain")
		verify(seen_codes == f.seen, label + "vision")
		for k in f.routes.size():
			verify(Terrain.approach(D.nests[f.mode][k].i, field) == f.routes[k], label + "path")
		for expect in f.plans:
			waves += 1
			var plan := Waves.plan(f.mode, f.seed, expect.wave)
			var codes := ""
			var boss = null
			for item in plan.list:
				codes += str(expect.ids.find(item.type))
				if D.boss(item.type):
					boss = item.source
			var last = plan.list.back()
			var key := label + "wave %d " % expect.wave
			verify(plan.mix == expect.mix and codes == expect.types, key + "mix")
			verify(
				is_equal_approx(plan.hpFactor, expect.hp) and boss == expect.get("boss"), key + "challenge"
			)
			for attr in ["t", "offset", "v", "source"]:
				verify(is_equal_approx(last[attr], expect.tail[attr]), key + attr)
	verify(fixtures.size() == 30 and waves == 286, "map and schedule coverage")
	print(
		"FAIL " if problems else "PASS ",
		(
			"Compared %d maps and %d schedules against web fixtures, %d failures."
			% [fixtures.size(), waves, problems]
		)
	)
	quit(1 if problems else 0)
