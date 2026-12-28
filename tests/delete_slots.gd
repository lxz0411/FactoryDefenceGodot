## Delete only files owned by a single player. Each run uses its own user:// root.
extends SceneTree
const Players := preload("res://game/player_slots.gd")
const Battle := preload("res://sim/battle.gd")
const D := preload("res://sim/catalog.gd")
var failed := 0
var checks := 0


func expect(ok: bool, reason: String):
	checks += 1
	if not ok:
		failed += 1
		push_error(reason)


func _init():
	var folder := "user://remove_test_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.dir_exists_absolute(folder):
		quit(2)
		return
	var slots = Players.new(folder)
	expect(slots.has_method("delete_player"), "player storage supports deleting a single player")
	if not failed:
		exercise(slots, folder)
	for number in range(2, 7):
		var path := folder.path_join("players").path_join(str(number))
		if DirAccess.dir_exists_absolute(path):
			for name in DirAccess.get_files_at(path):
				DirAccess.remove_absolute(path.path_join(name))
			DirAccess.remove_absolute(path)
	if DirAccess.dir_exists_absolute(folder.path_join("players")):
		DirAccess.remove_absolute(folder.path_join("players"))
	for name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)
	print("FAIL" if failed else "PASS", " ", checks, " deletion checks, ", failed, " failures")
	quit(1 if failed else 0)


func files(path: String) -> Dictionary:
	var sums := {}
	for f in DirAccess.get_files_at(path):
		sums[f] = FileAccess.get_sha256(path.path_join(f))
	return sums


func exercise(slots, folder: String):
	var before := {}
	var directories := {}
	for n in range(1, 7):
		var result = slots.select_player(n, false, "旧玩家 %02d" % n)
		expect(not result.has("error"), "seed player " + str(n))
		var p = slots.current
		p.grant("campaign")
		p.encounter("crawler", 10 + n)
		p.prefs.music = 30 + n
		expect(p.save_preferences(), "unique preferences")
		for mode in D.STAGES:
			var g = Battle.new(400 + n, mode)
			g.stock.metal = 90 + n
			expect(p.save(g), "stage " + mode)
		expect(p.pin(p.resume("campaign")), "manual snapshot")
		directories[n] = p.directory
	# A document from outside the game and abandoned writes must not be confused.
	var owner = folder.path_join("notes.json")
	var f = FileAccess.open(owner, FileAccess.WRITE)
	f.store_string("untouched")
	f.close()
	f = FileAccess.open(folder.path_join("progress.json.tmp"), FileAccess.WRITE)
	f.store_string("unfinished")
	f.close()
	for n in directories:
		before[n] = files(directories[n])
	for n in [-1, 0, 7, 50]:
		expect(not slots.delete_player(n).is_empty(), "reject invalid slot " + str(n))
	expect(slots.current.number == 6 and files(folder) == before[1], "invalid IDs are harmless")
	# The first slot shares the root with the other five players and players.json.
	expect(slots.delete_player(1).is_empty(), "delete root player")
	expect(not slots.exists(1) and slots.overview(1).is_empty(), "clear cached player one")
	expect(
		files(folder).size() == 2 and FileAccess.get_file_as_string(owner) == "untouched",
		"only owner files removed"
	)
	expect(files(folder)["players.json"] == before[1]["players.json"], "keep active index")
	expect(not slots.delete_player(1).is_empty(), "double deletion refused")
	slots = Players.new(folder)
	expect(not slots.exists(1) and slots.current.number == 6, "empty slot one across restart")
	for n in range(2, 7):
		expect(files(directories[n]) == before[n], "all other files byte-identical")
	expect(slots.delete_player(3).is_empty(), "delete unopened profile")
	expect(
		not slots.exists(3) and files(directories[3]).is_empty(), "remove preferences, manual and all stages"
	)
	slots.select_player(5, false, "旧玩家 05")
	expect(not slots.exists(1), "saving the active index must not recreate player one")
	var active = slots.current
	expect(slots.delete_player(5).is_empty(), "delete active profile")
	expect(slots.current.number == 0 and not slots.exists(5), "no implicit switch to another player")
	expect(files(directories[5]).is_empty(), "no residual active profile")
	# An old reference may still be held by a dialog or an in-flight notification.
	active.save_preferences()
	expect(not slots.exists(5), "retired profile cannot be written back")
	slots = Players.new(folder)
	expect(
		slots.current.number == 0 and not slots.exists(1) and not slots.exists(5), "deletion survives restart"
	)
	for n in [2, 4, 6]:
		expect(files(directories[n]) == before[n], "untouched player " + str(n))
	var new_player = slots.select_player(5, false, "霜原")
	var fresh = slots.current
	expect(
		not new_player.has("error") and not new_player.game and fresh.display_name() == "霜原",
		"reuse exact slot"
	)
	expect(
		(
			fresh.cleared == 0
			and not fresh.contacts
			and not fresh.slots
			and not fresh.bookmark
			and not fresh.pinned_battle()
		),
		"no inherited campaign state"
	)
	expect(fresh.prefs.music == 25, "new player default settings")
	slots = Players.new(folder)
	expect(slots.current.number == 5 and slots.current.display_name() == "霜原", "new name persists")
	# A blocked index update must not wipe the active player's save.
	var blocker = folder.path_join("players.json.tmp")
	DirAccess.make_dir_absolute(blocker)
	var kept = files(directories[5])
	expect(not slots.delete_player(5).is_empty(), "failed disk operation reported")
	expect(
		slots.current.number == 5 and files(directories[5]) == kept,
		"restore files if shared index cannot be saved"
	)
	DirAccess.remove_absolute(blocker)
	for n in [2, 4, 6, 5]:
		expect(slots.delete_player(n).is_empty(), "delete through last " + str(n))
	slots = Players.new(folder)
	expect(slots.current.number == 0, "empty selection persisted")
	for i in range(1, 7):
		expect(not slots.exists(i), "vacant slot " + str(i))
	slots.select_player(1, false, "重新出发")
	expect(Players.new(folder).current.display_name() == "重新出发", "slot one is reusable")
