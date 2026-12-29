## Local profile with an independent, atomically replaced v14 save for each stage.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Battle := preload("res://sim/battle.gd")
const Lesson := preload("res://sim/lesson.gd")
const LAYOUT := 3
const DEFAULTS := {
	"quality": "auto",
	"labels": true,
	"paths": true,
	"grid": true,
	"sound": true,
	"music": 25,
	"sfx": 56,
	"dockHidden": false,
	"reduced": false,
	"gm": false
}
var prefs := DEFAULTS.duplicate()
var cleared := 0
var blueprints := []
var contacts := {}
var slots := {}
var available := true
var invalid := []
var directory: String
var number: int
var callsign := ""
var latest := ""
var updated := ""
var bookmark := {}
var _memory := {}


func _init(path := "user://defense", player_number := 1):
	number = player_number
	directory = path
	if not directory:
		return
	available = DirAccess.make_dir_recursive_absolute(directory) == OK
	var stored = read("preferences")
	if stored is Dictionary:
		for key in prefs:
			if not stored.has(key):
				continue
			var value = stored[key]
			if key in ["music", "sfx"] and (value is float or value is int):
				prefs[key] = clampi(roundi(value), 0, 100)
			elif key == "quality" and value in ["auto", "high", "low"]:
				prefs[key] = value
			elif value is bool and prefs[key] is bool:
				prefs[key] = value
	var progress = read("progress")
	if progress is Dictionary:
		if progress.get("callsign") is String:
			callsign = clean_name(progress.callsign)
		if progress.get("last_stage") in D.STAGES:
			latest = progress.last_stage
		elif progress.get("last_stage") == "range":
			latest = "academy"
		if progress.get("updated") is String:
			updated = progress.updated.left(16)
		if progress.get("bookmark") is Dictionary:
			bookmark = progress.bookmark
		if progress.get("cleared") is int and progress.cleared >= 0 and progress.cleared <= 4:
			cleared = progress.cleared
			if progress.get("layout", 1) == 1 and cleared > 1:
				cleared -= 1
			cleared = mini(cleared, D.STAGES.size())
		var items = progress.get("blueprints", [])
		if items is Array:
			for key in items:
				if key in D.BLUEPRINTS.values() and key not in blueprints:
					blueprints.append(key)
		var records = progress.get("contacts")
		for key in records if records is Dictionary else {}:
			var entry = progress.contacts[key]
			if (
				key in D.bugs
				and not D.boss(key)
				and entry is Dictionary
				and (entry.get("hp") is int or entry.get("hp") is float)
				and entry.hp > 0
			):
				contacts[key] = {"hp": entry.hp, "read": is_same(entry.get("read"), true)}
	var newest := -1
	var fallback := ""
	for mode in D.STAGES:
		var state = read(mode)
		var source = mode
		var modern = state and state.get("version") is int and state.version >= Lesson.MERGED_SINCE
		if mode == "academy" and not modern:
			var other = read("range")
			var recent = progress.get("last_stage", "") if progress else ""
			var newer = recent != "academy" and _modified("range") > _modified(mode)
			if other and (not state or recent == "range" or newer):
				if Battle.Save.valid(other) and other.get("mode") == "range":
					state = other
					source = "range"
				else:
					invalid.append("range")
		if state == null:
			continue
		var g = Battle.restore(state)
		if g and g.mode == mode:
			slots[mode] = g
			var modified := _modified(source)
			if modified >= newest:
				fallback = mode
				newest = modified
			finish(g)
		else:
			invalid.append(mode)

	# Earlier profiles only recorded campaign completion. Grant each
	# historical clear once, including legacy games without progress.json.
	if not progress is Dictionary or not progress.has("blueprints"):
		_grant_prior_blueprints()

	# Old single-player saves had no last-played field.
	if latest not in slots:
		latest = fallback
	if not bookmark and FileAccess.file_exists(directory.path_join("manual.json")):
		var record = read("manual")
		if record and record.get("info") is Dictionary:
			bookmark = record.info
	if bookmark.get("mode") in ["academy", "range"]:
		var pinned = pinned_battle()
		if pinned:
			bookmark = _info(pinned, bookmark.get("updated", updated))


func _modified(key: String) -> int:
	return FileAccess.get_modified_time(directory.path_join(key + ".json"))


static func clean_name(value: String) -> String:
	return value.strip_edges().replace("\n", "").replace("\r", "").replace("\t", " ").left(10)


func display_name() -> String:
	return callsign if callsign else "玩家 %02d" % number


func read(key: String):
	if not directory:
		return _memory[key].duplicate(true) if _memory.has(key) else null
	var path = directory.path_join(key + ".json")
	if not FileAccess.file_exists(path):
		return null
	var json := JSON.new()
	var data = D.numbers(json.data) if json.parse(FileAccess.get_file_as_string(path)) == OK else null
	if not data is Dictionary:
		invalid.append(key)
		return null
	return data


func write(key: String, data: Dictionary) -> bool:
	if not directory:
		_memory[key] = data.duplicate(true)
		return true
	if write_json(directory.path_join(key + ".json"), data):
		return true
	available = false
	return false


static func write_json(path: String, data: Dictionary) -> bool:
	var file = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "", false, true))
		file.flush()
		var error = file.get_error()
		file.close()
		if error == OK and DirAccess.rename_absolute(path + ".tmp", path) == OK:
			return true
	return false


func _info(g, timestamp: String) -> Dictionary:
	var phase = "victory" if g.teaching and g.lesson == "complete" else g.phase
	return {"mode": g.mode, "wave": g.plan.wave, "phase": phase, "updated": timestamp}


func overview() -> Dictionary:
	var g = slots.get(latest)
	return {
		"layout": LAYOUT,
		"callsign": callsign,
		"cleared": cleared,
		"blueprints": blueprints.duplicate(),
		"last_stage": latest,
		"can_resume": last_battle() != null,
		"updated": updated,
		"status": _info(g, updated) if g else {},
		"bookmark": bookmark.duplicate()
	}


func save_progress() -> bool:
	var data := overview()
	data.contacts = contacts
	return write("progress", data)


func save_preferences(overrides := {}):
	return write("preferences", prefs.merged(overrides, true))


func allowed(mode) -> bool:
	var j := D.STAGES.find(mode)
	return j >= 0 and j <= cleared


func _grant_prior_blueprints():
	for stage in D.BLUEPRINTS:
		if D.STAGES.find(stage) < cleared:
			award(D.BLUEPRINTS[stage])


func award(id: String) -> bool:
	if id not in D.BLUEPRINTS.values() or id in blueprints:
		return false
	blueprints.append(id)
	return true


func owns(id: String) -> bool:
	return id not in D.BLUEPRINTS.values() or id in blueprints


func kit_for(stage: String, selected = null) -> Dictionary:
	var result := D.kit_for(stage, selected)
	result.towers = result.towers.filter(owns)
	if selected == null:
		for key in D.towers:
			if result.towers.size() == D.rules.towerSlots:
				break
			if owns(key) and key not in result.towers:
				result.towers.append(key)
	return result


func grant(mode):
	var n := D.STAGES.find(mode) + 1
	if n > cleared:
		cleared = n
		_grant_prior_blueprints()
		save_progress()


func finish(g):
	if g.trophy:
		award(g.trophy)
	if cleared >= D.STAGES.size() or D.STAGES[cleared] != g.mode:
		return
	if (g.teaching and g.lesson == "complete") or (not g.teaching and (g.phase == "victory" or g.endless)):
		cleared += 1


func save(g) -> bool:
	slots[g.mode] = g
	if not write(g.mode, g.save()):
		return false
	latest = g.mode
	updated = Time.get_datetime_string_from_system(false, true).left(16)
	finish(g)
	return save_progress()


## Each player owns one pinned manual save. Periodic saves and later stages
## never replace it. Loading one rolls back only the recorded battlefield.
func pin(g) -> bool:
	if not save(g):
		return false
	var info := _info(g, updated)
	if not write("manual", {"info": info, "snapshot": g.save()}):
		return false
	bookmark = info
	return save_progress()


func pinned_battle():
	var record = read("manual")
	if not record or not record.get("snapshot") is Dictionary:
		return null
	return Battle.restore(record.snapshot)


func last_battle():
	var recent = resume(latest)
	if recent and allowed(latest):
		return recent
	return null


func resume(mode):
	var g = slots.get(mode)
	if g and (not g.teaching or g.lesson != "complete" or g.guide_pending):
		return g
	return null


## Stage selection offers only playable, unfinished battles. Archive access
## can also restore a result screen or the last teaching debrief.
func unfinished(mode):
	var g = slots.get(mode)
	if not g or g.ended or (g.teaching and g.lesson == "complete"):
		return null
	return g


func recommended():
	return D.STAGES[mini(cleared, D.STAGES.size() - 1)]


func encounter(key, hp):
	if D.boss(key) or key not in D.bugs or contacts.has(key):
		return
	contacts[key] = {"hp": hp, "read": false}
	save_progress()


func pending(g) -> Array:
	if g.teaching:
		return ["brute"] if Lesson.needs_contact(g) else []
	return g.sightings.keys().filter(func(key): return contacts.has(key) and not contacts[key].read)
