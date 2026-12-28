## Standalone checks on the authored board, including an in-memory edit.
## No scenes are written to disk by this test.
extends SceneTree
const D := preload("res://sim/catalog.gd")
const Battle := preload("res://sim/battle.gd")
const Layout := preload("res://render/map_layout.gd")
const Terrain := preload("res://sim/terrain.gd")
const BOARD := preload("res://scenes/world/battlefield.tscn")
var checks := 0
var failures := 0


func check(ok: bool, context: String):
	checks += 1
	if not ok:
		failures += 1
		push_error(context)


func _init():
	var stage = BOARD.instantiate()
	var maps = stage.get_node("Maps")
	var posts_before = D.posts.duplicate(true)
	var nests_before = D.nests.duplicate(true)
	var expected := {}
	for mode in D.STAGES:
		expected[mode] = Terrain.generate(mode, 712)
		var map = maps.get_node(mode.capitalize())
		check(map.get_meta("mode") == mode, "map metadata " + mode)
		for anchor in map.get_node("Sites").get_children() + map.get_node("Spawns").get_children():
			var p = anchor.position
			var tile = D.cell(roundi(p.x), roundi(p.z))
			check(
				tile >= 0 and tile < expected[mode].size() and p.is_equal_approx(D.pos(tile)),
				"aligned " + str(anchor.name)
			)
			if anchor.has_node("Model"):
				check(
					anchor.get_node("Model").mesh == anchor.get_node("Model/Silhouette").mesh,
					"sun geometry " + str(anchor.name)
				)
	var layout = Layout.new(maps)
	for mode in D.STAGES:
		check(
			expected[mode] == Terrain.generate(mode, 712), "scene landmarks reproduce source terrain " + mode
		)
		check(D.nests[mode] == nests_before[mode], "spawn positions " + mode)
		layout.show_map(mode)
		for map in maps.get_children():
			check(map.visible == (map.get_meta("mode") == mode), "only one active map")
		if mode == "campaign":
			check(layout.active_relics.size() == 9, "nine fixed wrecks")
	check(D.posts == posts_before, "tutorial markers")
	var edited = D.cell(0, -12)
	maps.get_node("Academy/Spawns/N").position = D.pos(edited)
	layout = Layout.new(maps)
	var altered = Battle.new(712, "academy")
	check(altered.nests[0].i == edited and altered.terrain[edited] == "nest", "new gate from scene")
	check(altered.plan.list[0].source == edited, "wave follows edited gate")
	check(altered.nests.size() == 1, "no early east gate")
	altered.open_flank()
	check(altered.nests[1].i == nests_before.academy[1].i, "independent lesson gates")
	stage.free()
	print("PASS" if not failures else "FAIL", " ", checks, " landmark checks, ", failures, " failures")
	quit(1 if failures else 0)
