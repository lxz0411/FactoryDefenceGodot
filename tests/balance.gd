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


func targeting():
	var g = Battle.new(712)
	g.terrain.fill(null)
	g.update_world(true)
	var wall := []
	for z in range(-2, 3):
		wall.append(D.cell(-2, z))
	expect(Build.lay_walls(g, wall).filled.size() == 5, "continuous wall west of the core")
	for i in [D.cell(-3, 0), D.cell(-2, -3), D.cell(-4, 0)]:
		g.spawn({"type": "crawler", "source": i, "offset": 0, "v": 1})
	var blocked = g.enemies[0]
	var leader = g.enemies[1]
	var fast = g.enemies[2]
	blocked.hp = 4000
	fast.speed = 9.0
	expect(g.field[blocked.from] == 7 and g.field[leader.from] == 3, "wall forces a real detour")
	expect(D.dist2(blocked.from, D.HOME) < D.dist2(leader.from, D.HOME), "geometric order inverted")
	for type in D.towers:
		if type == "quake":
			continue
		var b = Hull.building(D.cell(-4, -2), type)
		# The three comparison points sit just outside the base cryostat's reach.
		if type == "cryo":
			expect(Weapons.target(g, b, -4, -2, D.reach(b)).id == fast.id, "cryo base range")
			b.skills = ["supercool"]
		var r = D.reach(b)
		expect(Weapons.target(g, b, -4, -2, r).id == leader.id, type + " takes shorter route")
		b.priority = "strong"
		expect(Weapons.target(g, b, -4, -2, r).id == blocked.id, type + " strength override")
		b.priority = "swift"
		expect(Weapons.target(g, b, -4, -2, r).id == fast.id, type + " speed override")
		b.priority = "pack"
		# A .5-cell blast cannot catch both neighbours one cell apart.
		var packed = leader if type == "cryo" else blocked
		expect(Weapons.target(g, b, -4, -2, r).id == packed.id, type + " density and tie break")
		b.priority = "auto"
		leader.hp = 0
		expect(Weapons.target(g, b, -4, -2, r).id == blocked.id, type + " ignores dead targets")
		leader.hp = 27
		g.seen[leader.from] = 0
		expect(Weapons.target(g, b, -4, -2, r).id == blocked.id, type + " ignores hidden targets")
		g.seen[leader.from] = 1
		expect(Weapons.target(g, b, -4, -2, r).id == leader.id, type + " back to auto")
	var gun = Hull.building(D.cell(-4, -2), "gun")
	expect(Weapons.target(g, gun, -4, -2, 2.1).id == fast.id, "ignores targets beyond firing range")
	g.spawn({"type": "crawler", "source": leader.from, "offset": 0, "v": 1})
	var ahead = g.enemies.back()
	ahead.progress = 0.35
	leader.progress = 0.2
	expect(Weapons.target(g, gun, -4, -2, D.reach(gun)).id == ahead.id, "compare fractional progress")
	# Opening a gap behind an enemy changes its onward path. It still has
	# to finish the step it has already started before it can turn around.
	blocked.progress = 0.5
	expect(not g.sell(D.cell(-2, 0)), "open shortcut during movement")
	expect(g.field[blocked.from] == 2 and g.field[blocked.to] == 3, "live route reversed")
	expect(Weapons.target(g, gun, -4, -2, D.reach(gun)).id == ahead.id, "finish committed step first")


func _init():
	targeting()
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
	expect(Terrain.generate("academy", 712).count("cache") == 0, "tutorial has no random loot")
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
