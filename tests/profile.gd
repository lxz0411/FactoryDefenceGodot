## File-backed test. Each run uses a fresh directory, never the player profile.
extends SceneTree
const D := preload("res://sim/catalog.gd")
const Battle := preload("res://sim/battle.gd")
const Profile := preload("res://game/profile.gd")
const Session := preload("res://game/session.gd")
var checks := 0
var failures := 0


func check(ok: bool, context: String):
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL " + context)


func _init():
	var dir := "user://slot_test_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.dir_exists_absolute(dir):
		quit(2)
		return
	exercise(dir)
	var files := DirAccess.get_files_at(dir)
	for filename in files:
		DirAccess.remove_absolute(dir.path_join(filename))
	DirAccess.remove_absolute(dir)
	print("PASS" if not failures else "FAIL", " ", checks, " persistence checks, ", failures, " failures")
	quit(mini(failures, 1))


func exercise(dir: String):
	var repo = Profile.new(dir)
	check(repo.available and repo.cleared == 0, "first run")
	check(repo.allowed("academy") and not repo.allowed("campaign"), "lock order")
	repo.prefs.music = 7
	repo.prefs.grid = false
	repo.prefs.dockHidden = true
	repo.prefs.quality = "high"
	check(repo.save_preferences(), "save settings")
	var session = Session.new(repo)
	session.prepare_lesson()
	session.prefs.music = 9
	check(session.save_preferences(), "replace settings")
	var p = Profile.new(dir)
	check(
		p.prefs.dockHidden and p.prefs.music == 9 and not p.prefs.grid and p.prefs.quality == "high",
		"temporary UI overrides stay in memory"
	)
	var a = Battle.new(712, "academy")
	check(a.build(D.posts.academy.gun, "gun") == "", "intro tower")
	check(repo.save(a), "lesson write")
	var loaded = Profile.new(dir).resume("academy")
	check(
		loaded != null and loaded.count("gun") == 1 and loaded.stock.metal == a.stock.metal, "lesson resume"
	)
	a.wave = 6
	a.lesson = "complete"
	check(repo.save(a) and repo.cleared == 1, "finish first lesson")
	check(
		not repo.overview().can_resume and repo.overview().status.phase == "victory",
		"completed lessons open levels"
	)
	check(repo.allowed("campaign"), "completed training unlocks campaign")
	repo.encounter("crawler", 36)
	repo.encounter("boss", 100)
	repo.contacts.crawler.read = true
	check(repo.save_progress(), "remember read flag")
	var b = Battle.new(712, "academy")
	b.build(D.posts.academy.gun, "gun")
	b.start_wave()
	for j in 145:
		b.step()
	b.guide_pending = "battle:1"
	check(repo.save(b), "save during sighting")
	var drill = Battle.restore(D.load_json("res://tests/late_basin.json"))
	check(drill.start_wave(), "last wave")
	for j in 1080:
		drill.step()
	check(repo.save(drill), "mid-combat write")
	for j in 75:
		drill.step()
	check(repo.save(drill), "replace mid-combat save")
	var desert = Battle.new(32, "dunes", {"towers": ["arc"], "tactics": ["repair"]})
	desert.step()
	check(repo.save(desert), "second campaign slot")
	p = Profile.new(dir)
	check(p.invalid.is_empty(), "all saves readable")
	check(p.cleared == 1 and p.contacts.size() == 1 and p.contacts.crawler.read, "global progress")
	check(
		p.resume("academy").guide_pending == "battle:1", "replayed lesson keeps the pending briefing"
	)
	var other = p.resume("dunes")
	check(
		other.seed_value == 32 and other.loadout == desert.loadout and other.terrain == desert.terrain,
		"seed, terrain and loadout"
	)
	var copy = p.resume("campaign")
	check(
		copy.wave == drill.wave and copy.hp == drill.hp and copy.enemies.size() == drill.enemies.size(),
		"live wave data"
	)
	check(
		copy.buildings.size() == drill.buildings.size() and copy.packets.size() == drill.packets.size(),
		"buildings and cargo"
	)
	check(copy.checkpoint and Battle.restore(copy.checkpoint).phase == "prep", "checkpoint persisted")
	for j in 300:
		copy.step()
		drill.step()
	check(
		(
			copy.kills == drill.kills
			and copy.hp == drill.hp
			and copy.stock.size() == drill.stock.size()
			and drill.stock.keys().all(func(key): return copy.stock.get(key) == drill.stock[key])
			and copy.enemies.size() == drill.enemies.size()
		),
		"loaded simulation still matches"
	)
	check(repo.write("campaign", {"version": 99}), "simulate bad file")
	p = Profile.new(dir)
	check(
		not p.resume("campaign") and p.resume("dunes") != null and p.invalid == ["campaign"],
		"quarantine only broken stage"
	)
	var save = desert.save()
	for version in range(3, 14):
		var old = Battle.new(105, "campaign").save()
		old.version = version
		check(Battle.restore(old) != null, "migration v" + str(version))
	check(
		repo.write("dunes", save) and Profile.new(dir).resume("dunes") != null,
		"replacement after multiple writes"
	)
	var damaged = save.duplicate(true)
	damaged.stock.metal = "损坏"
	check(Battle.restore(damaged) == null, "invalid stock")
	damaged = save.duplicate(true)
	damaged.packets = [{"key": "ammo", "path": [-1, 0], "d": 1, "n": 1}]
	check(Battle.restore(damaged) == null, "invalid packet")
	damaged = save.duplicate(true)
	damaged.enemies = [{"type": "crawler", "from": 53, "to": 54}]
	check(Battle.restore(damaged) == null, "incomplete enemy")
	damaged = save.duplicate(true)
	damaged.buildings = [{"type": "gun", "i": 611, "level": 3, "upgrade": {"duration": "?"}}]
	check(Battle.restore(damaged) == null, "malformed refit")
	damaged = save.duplicate(true)
	damaged.shells = [
		{
			"type": "mortar",
			"i": null,
			"x": 0,
			"z": 1,
			"tx": 1,
			"tz": 3,
			"dmg": 10,
			"duration": 1.2,
			"remaining": 0.3
		}
	]
	check(Battle.restore(damaged) != null, "in-flight shell outlives dismantled launcher")
	check(repo.write("progress", {"cleared": 2, "contacts": 123}), "simulate outdated contacts")
	p = Profile.new(dir)
	check(p.cleared == 1 and p.contacts.is_empty(), "independent progression survives damaged contacts")
	legacy_progress(dir, repo)


func legacy_progress(dir, repo):
	var old := {
		"version": 11, "mode": "range", "wave": 1, "phase": "prep",
		"lesson": "armor", "buildings": [], "stock": {}
	}
	var former = old.merged({"mode": "academy", "wave": 0, "lesson": "opening"}, true)
	check(repo.write("academy", former) and repo.write("range", old), "both former lessons on disk")
	var info := {"mode": "range", "wave": 2, "phase": "prep", "updated": "2026-01-02 03:04"}
	check(repo.write("manual", {"snapshot": old, "info": info}), "old pinned second lesson")
	for completed in 5:
		var progress := {"cleared": completed, "last_stage": "range", "bookmark": info}
		check(repo.write("progress", progress), "old progression")
		var p = Profile.new(dir)
		check(p.cleared == [0, 1, 1, 2, 3][completed], "legacy chapter mapping %d" % completed)
		check(p.latest == "academy" and p.last_battle().lesson == "armor", "latest old training slot")
		check(p.pinned_battle().wave == 4 and p.bookmark.wave == 5, "manual checkpoint description")
		check(p.bookmark.mode == "academy" and p.bookmark.updated == info.updated, "pin identity")
		check(p.save_progress() and p.read("progress").layout == Profile.LAYOUT, "save new layout")
		check(Profile.new(dir).cleared == p.cleared, "load the new chapter index once")
	check(repo.save(Battle.new(712, "academy")), "new course replaces old autosave")
	var current = Profile.new(dir)
	check(current.last_battle().lesson == "opening", "new lesson takes precedence")
	check(current.pinned_battle().lesson == "armor", "new autosave leaves old pin intact")
	check(current.resume("dunes").seed_value == 32, "desert progress retained")
