## One playable battle. No scene, audio, input or file-system dependencies.
## Rendering observes revisions and consumes an ordered queue of domain events.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Terrain := preload("res://sim/terrain.gd")
const Shelf := preload("res://sim/ice_shelf.gd")
const Waves := preload("res://sim/waves.gd")
const Lesson := preload("res://sim/lesson.gd")
const Hull := preload("res://sim/maintenance.gd")
const Pipes := preload("res://sim/pipes.gd")
const Industry := preload("res://sim/industry.gd")
const Construction := preload("res://sim/construction.gd")
const Cryo := preload("res://sim/cryogenics.gd")
const Weapons := preload("res://sim/weapons.gd")
const Seismic := preload("res://sim/seismograph.gd")
const ArcLinks := preload("res://sim/arc_links.gd")
const Save := preload("res://sim/snapshot.gd")
const LegacyLesson := preload("res://sim/training_archive.gd")

var mode: String
var seed_value: int
var classic: bool
var teaching: bool
var lesson_since := 0.0
var free_training: bool:
	get:
		return teaching and (lesson == "field" or (lesson == "battle" and wave == Lesson.READY.size()))
var guided: bool:
	get:
		return teaching and not free_training
var desert: bool
var polar: bool
var ice := {}
var ice_revision := 0
var melt_at := INF
var radius: int
var field_bounds: Rect2
var loadout: Dictionary
var terrain: Array
var rich := {}
var nests: Array
var terrain_info: Dictionary
var time := 0.0
var wave := 0
var hp: int
var core_level := 1
var repair_cd := 0.0
var repairs := 0
var phase := "prep"
var lesson = null
var guide_read = null
var guide_pending = null
var endless := false
var kills := 0
var chain := 0
var last_kill := -1.0
var best_streak := 0
var wave_streak := 0
var stock := {}
# Optional per-battle grant. Ordinary sessions still use only physical storage.
var gm := {}
var instant_refits: bool:
	get:
		return gm.get("instant", false)

var transit := {}
var cap := {}
var buildings := {}
var pipes := {}
var junctions := {}
var enemies := []
var shells := []
var quakes := []
var record_paths := false
var packets := []
var plants := []
var guns := []
var superconducting := {}
var trophy := ""
var stations := []
var damaged := []
var smelting := false
var known := {}
var collected := []
var cleared := []
var sightings := {}
var elapsed := 0.0
var spawned := 0
var started_with := 0
var lost := 0
var eid := 0
var strike_cd := 0.0
var events := []
var revision := 0
var arc_links := ArcLinks.new()
var vision_revision := 0
var next_in = null
var plan: Dictionary
var checkpoint = null
var seen := PackedByteArray()
var field := PackedInt32Array()

var ended: bool:
	get:
		return phase == "defeat" or phase == "victory"
var matrices: int:
	get:
		return collected.size() + gm.get("matrixGrant", 0) - (core_level - 1)
var core_cost: int:
	get:
		return D.upgrade_price("core", core_level)
var repair_cost: int:
	get:
		return D.rules.repairBase + repairs * D.rules.repairIncrement
var core_multiplier: float:
	get:
		return 1.0 + (core_level - 1) * D.rules.coreBonus / 100.0
var streak: int:
	get:
		return chain if phase == "combat" and time - last_kill < D.rules.chainTime else 0


func _init(world_seed := 712, stage := "campaign", kit = null, legacy := false, restoring := false):
	mode = stage if stage in D.STAGES else "campaign"
	seed_value = world_seed
	classic = legacy and mode == "campaign"
	teaching = mode == "academy"
	desert = mode == "dunes"
	polar = mode == "polar"
	radius = D.DUNE_R if desert or polar else D.R
	field_bounds = Terrain.playable_rect(self)
	loadout = D.kit_for(mode, kit)
	if restoring and not teaching:
		# Snapshot.apply regenerates the board with its original occupied and claimed cells.
		terrain.resize(D.MAX_TILES if desert or polar else D.TOTAL)
	else:
		terrain = Terrain.generate(mode, seed_value, {"classic": classic})
	nests = D.nests[mode].slice(0, 1) if teaching else D.nests[mode]
	terrain_info = D.data.desertTerrain if desert else D.data.terrain
	if polar:
		terrain_info = D.data.polarTerrain
	hp = D.rules.coreHP
	if teaching:
		lesson = "opening"
	else:
		next_in = D.rules.firstPrep
	for key in D.data.stock:
		stock[key] = 0
		transit[key] = 0
	stock.metal = D.data.stages[mode].metal
	if stock.metal == null:
		stock.metal = Lesson.intake()
	if teaching:
		stock.ammo = D.rules.trainingAmmo
	plan = Waves.plan(mode, seed_value, 1)
	if not restoring:
		if teaching:
			var foundry = D.posts.academy.foundry
			buildings[foundry] = Hull.building(foundry, "foundry")
		else:
			rich = Terrain.rich_deposits(terrain, seed_value)
		update_world(true)


func open_flank():
	nests = D.nests.academy
	terrain[nests[1].i] = "nest"


func ore_name(i: int) -> String:
	var label: String = D.data.ores[terrain[i]].name
	return label.trim_suffix("矿") + "富矿" if rich.has(i) else label


func mining_bonus(i: int) -> float:
	return 1.0 + D.rules.richBonus / 100.0 if rich.has(i) else 1.0


func equipped(type) -> bool:
	return D.types.get(type, {}).get("group") == 0 or type in loadout.towers or type in loadout.tactics


func publish(kind: String, info := {}):
	info.kind = kind
	events.append(info)


func drain() -> Array:
	var result := events
	events = []
	return result


func count(type) -> int:
	var n := 0
	for i in buildings:
		if buildings[i].type == type:
			n += 1
	return n


func routes(using_field = null) -> Array:
	var result := []
	for n in plan.sources:
		result.append(Terrain.approach(n.i, field if using_field == null else using_field, terrain))
	return result


func damage_of(b) -> float:
	var damage: float = D.types[b.type].damage * D.damage_scale(b) * core_multiplier
	return damage if b.level == 1 else D.js_round(damage)


func grant_supply():
	if ended:
		return
	var reserve := {}
	for key in D.ORE:
		reserve[key] = D.GM_STOCK
	for b in plants:
		var key = D.types[b.type].get("input")
		if key:
			reserve[key] = D.precise(maxf(0, reserve[key] - b.buffer))
	gm = {"instant": true, "matrixGrant": D.GM_STOCK - collected.size() + core_level - 1, "reserve": reserve}
	for key in D.INGOTS:
		stock[key] = D.GM_STOCK
	for b in buildings.values():
		if D.standing(b):
			Hull.complete_queue(self, b, true)
	update_world()


func end_instant_refits():
	if instant_refits:
		gm.instant = false
		revision += 1


func free_space(key) -> float:
	return maxf(0, D.precise(cap[key] - transit[key] - stock[key]))


func credit(key, n) -> float:
	var accepted := minf(n, free_space(key))
	stock[key] = D.precise(minf(cap[key] - transit[key], stock[key] + accepted))
	return accepted


func update_world(visibility := false):
	field = Terrain.flow(terrain, buildings)
	if visibility:
		seen = Terrain.vision(buildings, radius, teaching)
		vision_revision += 1
		for n in nests:
			if seen[n.i] and not known.has(n.i):
				known[n.i] = true
				publish("discover", {"i": n.i, "nest": n})
	cap = Industry.capacity(self)
	plants = []
	guns = []
	stations = []
	record_paths = "quake" in loadout.towers
	for i in buildings:
		var b = buildings[i]
		var t = D.types[b.type]
		if t.group == 0:
			plants.append(b)
		if t.has("resource"):
			guns.append(b)
			if b.type == "quake":
				record_paths = true
		if b.type == "repair":
			stations.append(b)
	refresh_cooling()
	if polar:
		Shelf.refresh(self)
	Pipes.rebuild(self)
	revision += 1


## Recompute only when the set of emitters or their operational state changes.
## Cooldowns are stored in unmodified seconds so mid-cycle changes are smooth.
func refresh_cooling():
	superconducting.clear()
	for b in guns:
		if b.type != "cryo" or not D.has(b, "supercool") or b.off or b.get("upgrade") or not D.standing(b):
			continue
		var radius2 := D.reach(b) ** 2
		for gun in guns:
			if D.dist2(b.i, gun.i) <= radius2:
				superconducting[gun.i] = true


func interval_factor(b) -> float:
	var value: float = D.effects.supercool.interval if superconducting.has(b.i) else 1.
	if b.get("dragUntil", 0.) > time + D.EPS and b.type != "cryo":
		value *= D.rules.sirenDrag
	return value


func toggle(i):
	var b = buildings.get(i)
	if not b or not D.standing(b) or D.types[b.type].group == 2 or ended or b.get("upgrade") or guided:
		return
	b.off = not b.off
	update_world()


func set_priority(i, key) -> String:
	var b = buildings.get(i)
	if (
		not b
		or not D.standing(b)
		or b.type not in D.towers
		or b.type == "quake"
		or ended
		or not D.data.priorities.has(key)
	):
		return "无法更改目标优先级"
	b.priority = key
	return ""


func status(b) -> String:
	return Industry.status(self, b)


func preview(i, type) -> Dictionary:
	return Construction.preview(self, i, type)


func build(i, type) -> String:
	return Construction.build(self, i, type)


func sell(i) -> String:
	return Construction.sell(self, i)


func upgrade(i) -> String:
	return Construction.upgrade(self, i)


func choose(i, id) -> String:
	return Construction.choose(self, i, id)


func lay_pipe(path, erase := false) -> Dictionary:
	return Pipes.lay(self, path, erase)


func save(with_checkpoint := true) -> Dictionary:
	return Save.capture(self, with_checkpoint)


static func restore(state):
	if not Save.valid(state):
		return null
	if state.version < Lesson.MERGED_SINCE and state.get("mode") in ["academy", "range"]:
		var lesson_game = new(int(state.get("seed", 712)), "academy", state.get("loadout"))
		LegacyLesson.resume(lesson_game, state)
		return lesson_game
	var g = new(
		int(state.get("seed", 712)),
		str(state.get("mode", "campaign")),
		state.get("loadout"),
		state.version < 11 or state.get("classic", false),
		state.version >= 5
	)
	return g if Save.apply(g, state) else null


func start_wave() -> bool:
	if phase != "prep" or (teaching and not Lesson.can_start(self)):
		return false
	if not free_training or not checkpoint:
		checkpoint = save(false)
		checkpoint.nextIn = null if teaching else D.rules.prep
	var skipped := (
		0.0 if teaching or next_in == null else clampf(next_in, 0.0, maxf(D.rules.firstPrep, D.rules.prep))
	)
	var gains := {}
	if skipped > 1e-7:
		var before := stock.duplicate()
		_finish_preparation(skipped)
		# Match the visible integer totals. Exclude ore already consumed in
		# the same interval, packets still in flight and the early-start prize.
		for key in stock:
			var increase := floori(stock[key]) - floori(before[key])
			if increase > 0:
				gains[key] = increase
	var reward := credit("metal", D.early(skipped))
	if teaching:
		lesson = "battle"
	phase = "combat"
	elapsed = 0.0
	chain = 0
	wave_streak = 0
	spawned = 0
	wave += 1
	started_with = hp
	next_in = 0
	publish("start", {"wave": wave, "reward": reward, "gains": gains})
	return true


func spawn(s):
	var cfg = D.bugs[s.type]
	var health := D.js_round(cfg.hp * plan.hpFactor)
	eid += 1
	var e := {
		"id": eid,
		"type": s.type,
		"hp": health,
		"max": health,
		"x": D.xs[s.source],
		"z": D.zs[s.source],
		"from": s.source,
		"to": Terrain.next_tile(s.source, field, -1, terrain),
		"speed": cfg.speed if cfg.get("pulse") else cfg.speed * s.v,
		"progress": 0.0,
		"offset": s.offset,
		"slow": 0.0,
		"hurt": 0.0,
		"yaw": 0.0
	}
	if D.boss(s.type):
		e.gate = s.source
	if cfg.get("pulse"):
		e.pulseIn = cfg.pulse.interval
	if cfg.get("nearPulse"):
		e.nearPulseIn = cfg.nearPulse.interval
	enemies.append(e)


func submerged(e) -> bool:
	if not polar or e.type not in D.MARINE:
		return false
	var i: int = e.from if e.progress < 0.5 else e.to
	return terrain[i] in Terrain.WATER and not ice.has(i)


func attackable(e) -> bool:
	return e.hp > 0 and (e.type == "leviathan" or not submerged(e))


func targetable(e) -> bool:
	return visible(e) and attackable(e)


func visible(e) -> bool:
	return e.hp > 0 and seen[e.from if e.progress < 0.5 else e.to] == 1


func move(dt: float):
	while spawned < plan.count and plan.list[spawned].t <= elapsed:
		spawn(plan.list[spawned])
		spawned += 1
	var frenzy := desert and enemies.any(func(e): return e.type == "devourer" and e.hp > 0)
	arc_links.begin_step(self)
	for e in enemies:
		if e.hp <= 0:
			continue
		if e.type == "worm":
			e.speed = D.bugs.worm.speed * (1 + D.rules.frenzyPercent / 100.0 if frenzy else 1.0)
		e.hurt = maxf(0, e.hurt - dt)
		if e.type == "leviathan":
			Cryo.armor(self, e, dt)
		if e.get("burn"):
			var burn = e.burn
			Weapons.hit(self, e, burn.dps * minf(dt, burn.remaining), buildings.get(burn.i), 0.0, "burn")
			burn.remaining -= dt
			if burn.remaining <= D.EPS:
				e.erase("burn")
			if e.hp <= 0:
				continue
		if not arc_links.pairs.is_empty():
			arc_links.affect(self, e, dt)
			if e.hp <= 0:
				continue
		if e.has("quantum"):
			e.quantum -= dt
			if e.quantum <= D.EPS:
				e.erase("quantum")
		var immobilized: bool = e.has("stun") or e.has("iceLock") or e.has("frozen")
		var movement := Weapons.speed(e, self) * dt
		if e.has("chill") or e.has("frozen") or e.has("iceLock"):
			Cryo.expire(e, dt)
		if e.has("stun"):
			e.stun -= dt
			if e.stun <= D.EPS:
				e.erase("stun")
		if immobilized:
			e.slow = maxf(0., e.slow - dt)
			continue
		e.progress += movement
		e.slow = 0.0 if e.slow <= dt + D.EPS else e.slow - dt
		if e.progress >= 1:
			e.progress -= 1
			var prev = e.from
			if record_paths:
				if not e.has("trail"):
					e.trail = []
				e.trail.append(prev)
			e.from = e.to
			if field[e.from] == 0:
				e.hp = 0
				hp = maxi(0, hp - D.bugs[e.type].hit)
				lost += 1
				publish("hitCore", {
					"i": e.from, "loss": D.bugs[e.type].hit, "attackers": e.get("attackers", []),
					"armor": D.armor(e), "magic": D.resistance(e, "magic")
				})
				continue
			e.to = Terrain.next_tile(e.from, field, prev, terrain)
		Seismic.position_on_path(e)
		if D.bugs[e.type].get("pulse"):
			Hull.pulse_attack(self, e, dt)
		if not D.boss(e.type) and not sightings.has(e.type) and visible(e):
			sightings[e.type] = e.max
			publish("sighting", {"type": e.type, "max": e.max})


func combat(dt: float):
	elapsed += dt
	move(dt)
	Weapons.engage(self, dt)
	enemies = enemies.filter(func(e): return e.hp > 0)
	if hp <= 0:
		phase = "defeat"
		publish("defeat")
	elif enemies.is_empty() and spawned == plan.count:
		for b in guns:
			b.erase("hailSeen")
		arc_links.shocked.clear()
		shells = []
		quakes = []
		var bonus = (
			Lesson.reward(wave, stock.metal) if teaching else D.rules.waveReward + wave * D.rules.waveIncrement
		)
		var reward := credit("metal", bonus)
		phase = "victory" if wave == D.data.waves.size() and not endless else "prep"
		if teaching:
			Lesson.after_wave(self)
		next_in = null if teaching else D.rules.prep
		plan = Waves.plan(mode, seed_value, wave + 1)
		publish("clear", {"wave": wave, "reward": reward, "clean": started_with == hp})


## Normal and skipped preparation use the same fixed-step logistics and work
## clocks. Never advance the spawn plan, emit a warning or start a second wave.
func _finish_preparation(seconds: float):
	var ticks := floori((seconds + 1e-7) / D.TICK)
	var sites := Hull.preparing_sites(self)
	for j in ticks:
		_advance_operations(D.TICK, sites)
	var remainder := seconds - ticks * D.TICK
	if remainder > 1e-7:
		_advance_operations(remainder, sites)


func _advance_operations(dt: float, sites = null):
	time += dt
	if time + D.EPS >= melt_at:
		Shelf.thaw(self)
	Industry.step(self, dt)
	strike_cd = 0.0 if strike_cd <= dt + D.EPS else strike_cd - dt
	repair_cd = 0.0 if repair_cd <= dt + D.EPS else repair_cd - dt
	Hull.step(self, dt, sites)


func step(dt: float = D.TICK):
	if ended:
		return
	_advance_operations(dt)
	if phase == "combat":
		combat(dt)
	elif teaching:
		Lesson.check(self)
	elif phase == "prep" and next_in != null:
		var before = next_in
		next_in -= dt
		if next_in <= 1e-7:
			start_wave()
		elif before > D.rules.alertTime + 1e-7 and next_in <= D.rules.alertTime + 1e-7:
			publish("warning", {"seconds": D.rules.alertTime})
	if events.size() > 1600:
		events = events.slice(800)


func continue_endless():
	if phase == "victory":
		phase = "prep"
		endless = true
		next_in = D.rules.prep
