## Independent invariants for the new campaign rules and old map migration.
extends SceneTree
const D := preload("res://sim/catalog.gd")
const Battle := preload("res://sim/battle.gd")
const Terrain := preload("res://sim/terrain.gd")
const Weapons := preload("res://sim/weapons.gd")
const Build := preload("res://sim/construction.gd")
const Hull := preload("res://sim/maintenance.gd")
var failed := 0
var checks := 0


func expect(ok: bool, reason: String):
	checks += 1
	if not ok:
		push_error(reason)
		failed += 1


func _init():
	var g = Battle.new(712)
	for i in [D.cell(-4, 0), D.cell(-2, 2), D.cell(-5, 0)]:
		g.spawn({"type": "crawler", "source": i, "offset": 0, "v": 1})
	var close = g.enemies[1]
	g.enemies[0].hp = 4000
	g.enemies[2].speed = 9.0
	g.field[close.from] = 50
	for type in D.towers:
		var b = Hull.building(D.cell(-2, 0), type)
		expect(
			Weapons.target(g, b, -2, 0, 6).id == close.id,
			type + " uses straight distance, even along a long detour"
		)
		b.priority = "strong"
		expect(Weapons.target(g, b, -2, 0, 6).hp == 4000, type + " strength override")
		b.priority = "swift"
		expect(Weapons.target(g, b, -2, 0, 6).speed == 9, type + " speed override")
		b.priority = "auto"
		close.hp = 0
		expect(Weapons.target(g, b, -2, 0, 6).hp == 4000, type + " ignores dead targets")
		close.hp = 27
	var mortar = Hull.building(D.cell(-2, 0), "mortar")
	var original = D.fire_rate(mortar)
	mortar.level = 3
	expect(D.choices(mortar)[0] == "fuse", "Lv3 A branch")
	mortar.skills = ["fuse"]
	expect(
		(
			is_equal_approx(D.fire_rate(mortar), original * 0.68)
			and is_equal_approx(D.blast_radius(mortar), 2.35)
		),
		"mortar timing and blast area"
	)
	expect(
		"32%" in D.data.skills.fuse.desc and "2.35" in D.data.skills.fuse.desc, "visible balance description"
	)
	mortar.skills = ["chamber"]
	expect(is_equal_approx(D.fire_rate(mortar), original), "Lv3 B unchanged")
	for stage in ["academy", "range"]:
		expect(Terrain.generate(stage, 712).count("cache") == 0, "tutorial has no random loot")
	for stage in ["campaign", "dunes"]:
		for n in 64:
			var seed_value := (n * 1318931 + 0x41d62) & 0xffffffff
			var grid = Terrain.generate(stage, seed_value)
			expect(grid.count("cache") == 14, "%s %d quota" % [stage, seed_value])
			var field = Terrain.flow(grid, {})
			var accessible := true
			for i in grid.size():
				if grid[i] == "cache" and field[i] < 0:
					accessible = false
			expect(accessible, "%s %d accessible caches" % [stage, seed_value])
		for seed_value in [0, 712, 2137, 4294967295]:
			var board = Battle.new(seed_value, stage)
			var sites = board.save().cacheSites
			var first = sites[0]
			board.seen[first] = 1
			expect(Build.collect(board, first), "claim")
			var copy = Battle.restore(board.save())
			expect(
				(
					copy
					and copy.terrain == board.terrain
					and copy.collected == [first]
					and copy.terrain.count("cache") == 13
				),
				"no respawn after save"
			)
			var legacy = Terrain.generate(stage, seed_value, {"historical": true})
			var raw = Battle.new(seed_value, stage)
			raw.terrain = legacy
			expect(Battle.restore(raw.save()).terrain == legacy, "retain v11 sites")
	print("FAIL " if failed else "PASS ", checks, " rule checks, ", failed, " failures")
	quit(1 if failed else 0)
