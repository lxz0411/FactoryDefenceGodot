## Browser test inputs and the corresponding result of Game.from().save().
## Two target tests use synthetic units, completed in capture_cases.mjs.
extends SceneTree

const D := preload("res://sim/catalog.gd")
const Battle := preload("res://sim/battle.gd")
const Weapons := preload("res://sim/weapons.gd")
const SOURCE := "res://tests/browser_saves.json.gz"
var versions := {}
var probes := {}
var earned := 0
var migrated := 0
var failed := 0
var index := 0


func compare(actual, expected, path: String) -> String:
	if actual is Dictionary and expected is Dictionary:
		for key in expected:
			if not actual.has(key):
				return path + "." + key + " missing"
			var issue := compare(actual[key], expected[key], path + "." + key)
			if issue:
				return issue
		return ""
	if actual is Array and expected is Array:
		if actual.size() != expected.size():
			return path + " array length"
		if actual == expected:
			return ""
		for j in expected.size():
			var issue := compare(actual[j], expected[j], path + "[%d]" % j)
			if issue:
				return issue
		return ""
	if (actual is int or actual is float) and (expected is int or expected is float):
		if absf(actual - expected) <= 1.0e-8:
			return ""
	elif is_same(actual, expected):
		return ""
	return "%s expected %s, got %s" % [path, str(expected).left(48), str(actual).left(48)]


func target_probe(g, name: String) -> String:
	probes[name] = true
	if name == "pack":
		var target = Weapons.target(g, g.guns[0], -2, 1, 3.65)
		if g.guns[0].priority != "pack" or not target or target.x != -5:
			return "target policy after reload"
	elif name == "echo":
		if g.shells.size() != 1 or not is_equal_approx(g.shells[0].r, 2.35):
			return "stored mortar shell"
		var first = g.enemies[0]
		var second = g.enemies[1]
		var shell = g.shells.pop_back()
		Weapons.detonate(g, shell)
		if not is_equal_approx(first.max - first.hp, shell.dmg * 2.3) or second.hp >= second.max:
			return "cluster damage or edge hit"
		if g.shells.size() != 1 or not is_equal_approx(g.shells[0].remaining, 0.45):
			return "delay after reload"
		Weapons.detonate(g, g.shells.pop_back())
		if g.shells or not is_equal_approx(first.max - first.hp, shell.dmg * 2.9):
			return "echo damage"
	return ""


func replay(record: Dictionary) -> String:
	var v = record.source.version
	versions[v] = versions.get(v, 0) + 1
	var g = Battle.restore(record.source)
	if not g:
		return "failed to restore"
	# Browser kits omitted the wall. Normalize just the two locked positions,
	# keeping the original optional equipment and order.
	var expected: Dictionary = record.state.duplicate(true)
	expected.version = 14
	# Five web snapshots retain destroyed buildings. Live neighbors, inventory
	# and all remaining state are still compared against the web capture.
	for b in expected.buildings:
		if b.hp == 0 and b.type == "power":
			# Web v11 stored 40 ore and 140 energy per plant level. Its
			# remaining live generator keeps its own ore and its incoming load.
			record.capacity.crystal -= D.expand(40 * b.level, expected.coreLevel)
			record.capacity.power -= D.expand(140 * b.level, expected.coreLevel)
			expected.stock.crystal -= b.buffer
			expected.stock.power = mini(expected.stock.power, record.capacity.power)
			if expected.stock.power == record.capacity.power:
				expected.packets = expected.packets.filter(func(p): return p.key != "power")
	expected.buildings = expected.buildings.filter(func(b): return b.hp > 0)
	for e in expected.get("enemies", []):
		if e.has("pulseIn"):
			e.pulseIn *= 0.75 if e.type == "devourer" else 0.8
	var original: Array = expected.loadout.tactics
	expected.loadout.tactics = ["wall", "beacon"] + original.filter(func(key): return key != "beacon")
	# Old browser saves used forty per level. Keep historical hit counts and
	# consume each newly earned threshold once using the saved level.
	for b in expected.buildings:
		if D.types[b.type].group == 0:
			# Keep damage relative to the saved hull, including synthetic
			# snapshots whose level was edited without rebuilding their max HP.
			var source = record.source.buildings.filter(func(site): return site.i == b.i)
			var old_max = source[0].get("maxHp", b.maxHp) if source and v >= 11 else b.maxHp
			b.maxHp = 100 * b.level
			if b.hp > 0:
				b.hp = b.maxHp - maxi(0, old_max - b.hp)
		if b.get("loaded") and b.type in D.recipes:
			b.prepaid = true
		if not b.has("xp"):
			continue
		while b.level < 10 and b.xp >= D.data.levels[b.level - 1].xp:
			b.xp -= D.data.levels[b.level - 1].xp
			b.level += 1
			if b.level == 10:
				b.xp = 0
			b.maxHp += 100
			if b.hp > 0:
				b.hp += 100
			earned += 1
	if expected.mode in ["academy", "range"]:
		migrated += 1
		if g.mode != "academy" or (expected.lesson == "complete") != (g.lesson == "complete"):
			return "merged training progress"
		if not Battle.restore(g.save()) or not g.routes() or not g.routes()[0]:
			return "migrated lesson cannot resume"
		if expected.mode == "range" and g.wave < 3:
			return "second course restarted"
		return ""
	var error := compare(g.save(), expected, "slot")
	if not error:
		error = compare(g.terrain, record.terrain, "terrain")
	if not error:
		error = compare(g.cap, record.capacity, "capacity")
	if not error and record.has("probe"):
		error = target_probe(g, record.probe)
	return error


func _init():
	var bytes := FileAccess.get_file_as_bytes(SOURCE)
	var records = JSON.parse_string(
		bytes.decompress_dynamic(67108864, FileAccess.COMPRESSION_GZIP).get_string_from_utf8()
	)
	if not records is Array or not records:
		push_error("Missing browser fixtures")
		quit(1)
		return
	for raw in records:
		index += 1
		var record = D.numbers(raw)
		var error := replay(record)
		if error:
			if failed < 6:
				push_error("%s #%d v%d %s" % [record.file, index, record.source.version, error])
			failed += 1
	if probes.size() != 2 or versions.size() < 7 or index != 589 or migrated != 148 or earned != 618:
		push_error("Unexpected fixture coverage, %d earned levels" % earned)
		failed += 1
	print(
		"PASS" if failed == 0 else "FAIL",
		" ",
		index,
		" web save cases, ",
		migrated,
		" migrated training records, ",
		probes.size(),
		" target probes, ",
		failed,
		" differences"
	)
	quit(1 if failed else 0)
