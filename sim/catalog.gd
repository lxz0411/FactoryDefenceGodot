## Read-only balance tables and the historical v11 tile address space.
## The original 37×37 square stays contiguous inside the larger 43×43 map.
extends RefCounted

const GM_STOCK := 9999
const TICK := 1.0 / 30.0
const EPS := 1.0e-8
const R := 18
const DUNE_R := 21
const GRID := 43
const TOTAL := 1369
const MAX_TILES := 1849
const HOME := 684
const CORE := [646, 647, 648, 683, 684, 685, 720, 721, 722]
const STAGES := ["academy", "campaign", "dunes", "polar"]
const MARINE := ["skimmer", "shellback", "specter", "siren", "leviathan"]
const BLUEPRINTS := {"campaign": "quake", "dunes": "cryo"}
const INGOTS := ["metal", "ammo", "power"]
const ORE := ["iron", "crystal", "titanium"]

static var data: Dictionary
static var rules: Dictionary
static var types: Dictionary
static var effects: Dictionary
static var bugs: Dictionary
static var recipes: Dictionary
static var towers: Array = []
static var tactics: Array = []
static var xs := PackedInt32Array()
static var zs := PackedInt32Array()
static var ids := PackedInt32Array()
static var near: Array = []
static var posts: Dictionary = {}
static var nests: Dictionary = {}


# JSON.parse converts integers to doubles. Restore exact dictionary keys,
# counts and packed-array indices when loading both tables and saved positions.
static func numbers(value):
	if value is float and is_finite(value) and value == floor(value):
		return int(value)
	if value is Array:
		for j in value.size():
			value[j] = numbers(value[j])
	elif value is Dictionary:
		for key in value:
			value[key] = numbers(value[key])
	return value


static func load_json(path: String):
	return numbers(JSON.parse_string(FileAccess.get_file_as_string(path)))


static func _static_init():
	data = load_json("res://assets/data/catalog.json")
	rules = data.rules
	types = data.units
	effects = data.effects
	bugs = data.enemies
	recipes = data.recipes
	xs.resize(MAX_TILES)
	zs.resize(MAX_TILES)
	ids.resize(MAX_TILES)
	var extra := TOTAL
	for z in range(-DUNE_R, DUNE_R + 1):
		for x in range(-DUNE_R, DUNE_R + 1):
			var i := (z + R) * 37 + x + R
			if not inside(x, z):
				i = extra
				extra += 1
			ids[(z + DUNE_R) * GRID + x + DUNE_R] = i
			xs[i] = x
			zs[i] = z
	for i in MAX_TILES:
		var ring := PackedInt32Array()
		for v in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var j := cell(xs[i] + v.x, zs[i] + v.y)
			if j >= 0:
				ring.append(j)
		near.append(ring)
	for key in types:
		if types[key].group == 1:
			towers.append(key)
		elif types[key].group == 2:
			tactics.append(key)
	posts.academy = {}
	for title in data.posts.academy:
		if title != "ridge":
			var p = data.posts.academy[title]
			posts.academy[title] = cell(p[0], p[1])
	for key in STAGES:
		nests[key] = (data.gates if key == "academy" else data.nests[key]).duplicate(true)
		for n in nests[key]:
			n.i = cell(n.x, n.z)


class Sequence:
	var state: int

	func _init(value: int):
		state = value & 0xffffffff

	func next() -> float:
		state = (state * 1664525 + 1013904223) & 0xffffffff
		return state / 4294967296.0


static func inside(x: int, z: int, radius := R) -> bool:
	return absi(x) <= radius and absi(z) <= radius


static func cell(x: int, z: int) -> int:
	if not inside(x, z, DUNE_R):
		return -1
	return ids[(z + DUNE_R) * GRID + x + DUNE_R]


static func pos(i: int, y := 0.0) -> Vector3:
	return Vector3(xs[i], y, zs[i])


static func dist2(a: int, b: int) -> int:
	var dx := xs[a] - xs[b]
	var dz := zs[a] - zs[b]
	return dx * dx + dz * dz


static func js_round(v: float) -> int:
	return floori(v + 0.5)


static func precise(v: float) -> float:
	return floor(v * 1e8 + 0.5) / 1e8


static func boss(key: String) -> bool:
	return data.ranks.get(key) == "首领"


static func elite(key: String) -> bool:
	return data.ranks.get(key) == "精英"


static func kit_for(mode, picks = null) -> Dictionary:
	var stage = data.stages[mode]
	var result := {}
	for name in ["towers", "tactics"]:
		var pool := towers if name == "towers" else tactics
		var limit = rules.towerSlots if name == "towers" else rules.tacticSlots
		var selected = picks.get(name) if picks is Dictionary else null
		var chosen := []
		for key in stage.required + (selected if selected is Array else stage[name]):
			if key in pool and key not in chosen and chosen.size() < limit:
				chosen.append(key)
		result[name] = chosen
	return result


static func early(seconds) -> int:
	return floori(maxf(0, seconds if seconds != null else 0) * rules.earlyPerMinute / 60.0 + 1e-9)


static func expand(amount, level: int) -> int:
	return js_round(amount * (100 + (level - 1) * rules.coreCapacity) / 100.0)


static func drone_heal(core_level: int) -> int:
	return rules.droneHeal + (core_level - 1) * rules.droneGrowth


static func tunnel_limit(type: String) -> int:
	return effects.tunnel.eliteLimit if elite(type) or boss(type) else effects.tunnel.limit


## After the last CSV row keep its slope, including cores above level 5.
static func production(level: int, type: String) -> float:
	var values: Array = data.curves.get(type, data.curves.plant)
	if level <= values.size():
		return values[level - 1] / 100.0
	return (values[-1] + (values[-1] - values[-2]) * (level - values.size())) / 100.0


## Smelters process proportionally larger batches. Ammo and power plants
## also improve yield per ore. Core bonuses only affect the finished cargo.
static func ore_cost(type: String, level: int) -> float:
	var curve := "foundry" if type == "foundry" else "intake"
	return precise(recipes[type].required * production(level, curve))


static func max_level(b, core_level: int) -> int:
	var t = types[b.type]
	return 1 if t.group == 2 else t.get("maxLevel", core_level + rules.factoryLimit)


static func curve(level: int) -> Dictionary:
	return data.levels[clampi(level, 1, data.levels.size()) - 1]


static func choices(b) -> Array:
	if not b or not data.branches.has(b.type):
		return []
	var n: int = b.skills.size()
	if n >= data.tiers.size() or b.level < data.tiers[n]:
		return []
	return data.branches[b.type][n]


static func has(b, id: String) -> bool:
	return b != null and id in b.get("skills", [])


## The active refit and all paid future levels count towards the level cap.
static func planned_level(b) -> int:
	return b.level + int(b.get("upgrade") != null) + b.get("upgradeQueue", []).size()


## Prices use the level already purchased, including outstanding jobs.
## Core and industry can outgrow the nine tower refits. Extend their last step.
static func upgrade_price(type: String, level: int) -> int:
	var fees: Array = data.upgrades[type]
	if level <= fees.size():
		return fees[level - 1]
	return fees[-1] + (fees[-1] - fees[-2]) * (level - fees.size())


static func cost(b, from_level := 0) -> int:
	return upgrade_price(b.type, from_level if from_level else b.level)


static func reach(b) -> float:
	var base = types[b.type].get("range", 0)
	if b.type == "beacon":
		return b.get("legacyRange", base)
	if has(b, "supercool"):
		return base + effects.supercool.range
	return base + (effects.optic.range if has(b, "optic") else 0)


static func build_time(b, from_level := 0) -> float:
	var level: int = from_level if from_level else b.level
	if b.type in towers:
		return curve(level).seconds
	return rules.factorySeconds * level if types[b.type].group == 0 else 0


static func interval(b) -> float:
	if has(b, "diamond"):
		return effects.diamond.cycle / types.cryo.cycle
	if has(b, "pierce"):
		return effects.pierce.interval
	if has(b, "fuse"):
		return effects.fuse.interval
	return effects.charger.interval if has(b, "charger") else 1.0


## Shot cost follows completed levels, including unclaimed specializations.
## A preview supplies its target level without changing the real tower.
static func shot_cost(b, at_level := 0) -> int:
	var t = types[b.type]
	var level: int = at_level if at_level > 0 else b.level
	var tiers: int = data.tiers.bsearch(level, false)
	if t.resource == "ammo":
		return data.ammoCost[b.type][tiers]
	return t.consume + tiers * rules.powerPerTier


static func burst_size(b) -> int:
	if b.type != "gun":
		return 1
	return effects.burst.shots if has(b, "burst") else rules.baseBurst


static func fire_rate(b) -> float:
	return types[b.type].cycle * interval(b)


static func burst_gap(b) -> float:
	return rules.burstGap * interval(b)


static func volley_time(b) -> float:
	return (
		TICK * (ceili((fire_rate(b) - EPS) / TICK) + (burst_size(b) - 1) * ceili((burst_gap(b) - EPS) / TICK))
	)


static func blast_radius(b) -> float:
	return effects.fuse.radius if has(b, "fuse") else rules.blastRadius


static func damage_scale(b) -> float:
	var n = curve(b.level).steps
	var growth = rules.towerGrowth * n + rules.towerCurve * n * n
	if b.type in ["gun", "arc"]:
		growth *= rules.singleTargetGrowth
	elif b.type == "quake":
		growth *= rules.quakeGrowth
	var result = 1.0 + growth
	for id in ["chamber", "siege", "twin", "wide", "resonance", "reaper", "diamond"]:
		if has(b, id):
			result *= effects[id].damage
	return result


static func damage_kind(key) -> String:
	return "magic" if types.get(key, {}).get("resource") == "power" else "physical"


static func armor(e) -> float:
	# Count hits rather than repeatedly multiplying already reduced armor.
	var fraction: float = e.get("armorBreak", 0) * effects.hunter.shred
	return bugs[e.type].physical * maxf(0.0, 1.0 - fraction) * acid_factor(e)


static func acid_factor(e) -> float:
	return 1.0 - effects.acid.shred if e.get("acid") else 1.0


static func resistance(e, kind: String) -> float:
	return armor(e) if kind == "physical" else bugs[e.type][kind] * acid_factor(e)


static func standing(b) -> bool:
	return b != null and b.get("hp", 1) > 0


## A workshop and its supporting wall occupy one tile independently.
static func blocks_tile(b) -> bool:
	return standing(b) or standing(b.get("wall"))


static func max_hp(level, type, core_level) -> int:
	match int(types[type].group):
		2:
			return mini(rules.tacticCap, rules.tacticHP * core_level)
		1:
			return rules.towerHP * level
	return rules.factoryHP + rules.factoryGrowth * (level - 1)
