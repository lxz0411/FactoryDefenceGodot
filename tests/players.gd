## Exercise real files in an isolated, freshly created sandbox, including restarts.
extends SceneTree
const Players := preload("res://game/player_slots.gd")
const Profile := preload("res://game/profile.gd")
const Battle := preload("res://sim/battle.gd")
const D := preload("res://sim/catalog.gd")
var checks := 0
var failures := 0


func check(ok: bool, message: String):
	checks += 1
	if not ok:
		push_error(message)
		failures += 1


func _init():
	var root_path := "user://players_test_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.dir_exists_absolute(root_path):
		quit(2)
		return
	exercise(root_path)
	for n in range(2, 7):
		var directory := root_path.path_join("players").path_join(str(n))
		if DirAccess.dir_exists_absolute(directory):
			for file in DirAccess.get_files_at(directory):
				DirAccess.remove_absolute(directory.path_join(file))
			DirAccess.remove_absolute(directory)
	DirAccess.remove_absolute(root_path.path_join("players"))
	for file in DirAccess.get_files_at(root_path):
		DirAccess.remove_absolute(root_path.path_join(file))
	DirAccess.remove_absolute(root_path)
	print("FAIL " if failures else "PASS ", checks, " checks across six players, ", failures, " failures")
	quit(mini(1, failures))


func exercise(directory: String):
	var legacy = Profile.new(directory)
	legacy.grant("academy")
	legacy.prefs.music = 7
	legacy.save_preferences()
	var basin = Battle.new(107)
	basin.start_wave()
	for i in 87:
		basin.step()
	var initial = basin.save()
	legacy.write("campaign", initial)
	legacy.write("progress", {"cleared": 2, "contacts": {"crawler": {"read": true, "hp": 18}}})
	var slots = Players.new(directory)
	check(
		slots.current.number == 1 and absf(slots.current.last_battle().time - basin.time) < 1e-9,
		"migrate last active stage"
	)
	check(
		slots.current.contacts.crawler.read and slots.current.prefs.music == 7,
		"preserve single player profile"
	)
	check(slots.current.pin(basin), "manual save")
	for i in 35:
		basin.step()
	check(slots.current.save(basin), "auto-save advances")
	check(not slots.exists(2) and slots.overview(2).is_empty(), "preview leaves slot empty")
	for n in range(2, 7):
		var fresh = slots.select_player(n, false, "前哨 " + str(n))
		check(not fresh.has("error") and not fresh.game, "fresh player")
		var p = slots.current
		check(p.cleared == 0 and not p.contacts and p.slots.is_empty(), "isolated progression")
		p.prefs.music = n * 10
		p.save_preferences()
		p.grant("academy")
		p.encounter("brute", n * 20)
		var g = Battle.new(130 + n, "academy")
		g.stock.metal = 47 + n
		check(p.pin(g), "independent manual save")
		g.stock.metal = 71 + n
		check(p.save(g), "independent active save")
	slots = Players.new(directory)
	check(
		slots.current.number == 6 and slots.current.display_name() == "前哨 6", "last active player on restart"
	)
	for n in [-1, 0, 7, 12]:
		check(
			slots.select_player(n, false, "invalid").has("error") and slots.current.number == 6,
			"reject invalid player"
		)
	for n in range(2, 7):
		var info = slots.overview(n)
		check(
			info.callsign == "前哨 " + str(n) and info.cleared == 1 and info.bookmark.mode == "academy",
			"lightweight card"
		)
		var result = slots.select_player(n, false, info.callsign)
		check(not result.has("error") and result.game.stock.metal == 71 + n, "continue other player")
		var p = slots.current
		check(
			p.contacts.brute.hp == n * 20 and p.prefs.music == n * 10 and not p.resume("campaign"),
			"no cross-player leaks"
		)
		check(p.pinned_battle().stock.metal == 47 + n, "pin survives later auto-saves")
	var broken = slots.current
	var restored = slots.select_player(1, true, "山岚")
	check(
		not restored.has("error") and absf(restored.game.time - initial.time) < 1e-9,
		"manual restores exact time"
	)
	check(
		restored.game.enemies.size() == initial.enemies.size() and restored.game.checkpoint != null,
		"preserve enemies and wave checkpoint"
	)
	check(
		absf(slots.current.last_battle().time - basin.time) < 1e-9,
		"reading pin alone does not write to autosave"
	)
	check(
		slots.current.prefs.music == 7 and slots.current.contacts.crawler.read, "original settings unaffected"
	)
	broken.write("manual", {"snapshot": {"version": 99}})
	check(
		slots.select_player(6, true, "").has("error") and slots.current.number == 1,
		"corrupt manual does not switch player"
	)
	check(
		Players.new(directory).current.number == 1 and Players.new(directory).current.display_name() == "山岚",
		"name and selection persisted"
	)
	check(slots.select_player(6, false, "前哨 6").game.stock.metal == 77, "bad manual leaves autosave usable")
	check_loadouts(directory)


func check_loadouts(directory: String):
	var slots = Players.new(directory)
	check(not slots.select_player(5, false, "前哨 5").has("error"), "test fifth player")
	var p = slots.current
	p.grant("academy")
	var g = Battle.new(712)
	var i := D.cell(-2, 0)
	check(not g.build(i, "arc"), "deploy for persistent refits")
	for j in 3:
		check(not g.upgrade(i), "three prepaid jobs")
	for j in 30:
		g.step()
	g.next_in = 0
	g.start_wave()
	g.spawned = g.plan.count
	g.spawn({"type": "brute", "source": D.cell(-4, 0), "offset": 0.0, "v": 0.0})
	g.enemies[0].armorBreak = 1
	check(p.pin(g), "pin while first level is building")
	for j in 126:
		g.step()
	check(
		g.buildings[i].level == 3 and g.buildings[i].get("upgrade") and D.choices(g.buildings[i]),
		"paid job and skill coexist"
	)
	g.enemies[0].armorBreak = 2
	check(p.save(g), "save while waiting on skill")
	slots = Players.new(directory)
	var active = slots.current.last_battle()
	var pinned = slots.current.pinned_battle()
	check(active and pinned and active != pinned, "reload two independent on-disk snapshots")
	if not active or not pinned:
		return
	check(
		active.buildings[i].level == 3 and active.enemies[0].armorBreak == 2, "latest level and armor stacks"
	)
	check(pinned.buildings[i].level == 1 and pinned.enemies[0].armorBreak == 1, "earlier pinned armor stacks")
	check(
		(
			is_equal_approx(pinned.buildings[i].upgrade.remaining, 1)
			and pinned.buildings[i].upgradeQueue.size() == 2
		),
		"pinned timer and queue"
	)
	var retry = Battle.restore(active.checkpoint)
	check(
		retry and retry.buildings[i].upgradeQueue == pinned.buildings[i].upgradeQueue,
		"pre-wave jobs in both saves"
	)
	var balance = active.stock.metal
	check(
		not active.choose(i, "frost") and active.buildings[i].upgrade.duration == 4.8,
		"resume prepaid job after restart"
	)
	for j in 144:
		active.step()
	check(active.buildings[i].level == 4 and active.stock.metal == balance, "no replay charge")
	var other = slots.select_player(2, false, "前哨 2")
	check(other.game.stock.metal == 73 and not slots.current.resume("campaign"), "other commander unaffected")
