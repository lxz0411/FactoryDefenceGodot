## v14 persistence boundary. Only the save uses historical property spelling.
## Never serialise routing caches, scene objects, pending input or credentials.
extends RefCounted
const Validation := preload("res://sim/save_validation.gd")
const D := preload("res://sim/catalog.gd")
const Terrain := preload("res://sim/terrain.gd")
const Waves := preload("res://sim/waves.gd")
const Damage := preload("res://sim/damage.gd")
const Seismic := preload("res://sim/seismograph.gd")
const Hull := preload("res://sim/maintenance.gd")
const Pipes := preload("res://sim/pipes.gd")
const Construction := preload("res://sim/construction.gd")

const FIELDS := {
	"time": "time",
	"wave": "wave",
	"hp": "hp",
	"phase": "phase",
	"endless": "endless",
	"kills": "kills",
	"stock": "stock",
	"enemies": "enemies",
	"shells": "shells",
	"packets": "packets",
	"collected": "collected",
	"elapsed": "elapsed",
	"spawned": "spawned",
	"startedWith": "started_with",
	"lost": "lost",
	"eid": "eid",
	"strikeCD": "strike_cd",
	"nextIn": "next_in",
	"chain": "chain",
	"lastKill": "last_kill",
	"bestStreak": "best_streak",
	"waveStreak": "wave_streak",
	"repairs": "repairs",
	"repairCD": "repair_cd",
	"coreLevel": "core_level",
	"cleared": "cleared",
	"sightings": "sightings",
	"lesson": "lesson"
}
const SKIP := ["route", "routes", "incoming", "linked", "fed", "cycle", "amount", "output"]
const OLD_LEVELS := [0, 1, 2, 2, 2, 3, 4, 4, 5, 5, 6, 7, 8, 8, 9, 10]


static func capture(g, with_checkpoint: bool) -> Dictionary:
	var structures := []
	for site in g.buildings.values():
		var b = site.duplicate()
		for key in SKIP:
			b.erase(key)
		structures.append(b)
	var caches := []
	for i in g.terrain.size():
		if g.terrain[i] == "cache":
			caches.append(i)
	var state := {
		"version": 14,
		"mode": g.mode,
		"seed": g.seed_value,
		"classic": g.classic,
		"loadout": g.loadout,
		"buildings": structures,
		"known": g.known.keys(),
		"pipes": g.pipes.keys(),
		"cacheSites": caches
	}
	for key in FIELDS:
		state[key] = g.get(FIELDS[key])
	if g.teaching:
		state.guideRead = g.guide_read
		state.guidePending = g.guide_pending
	if g.trophy:
		state.trophy = g.trophy
	if g.polar:
		var melting := []
		for i in g.ice:
			if g.ice[i] > g.time:
				melting.append({"i": i, "until": g.ice[i]})
		if melting:
			state.melting = melting
	if g.quakes:
		state.quakes = g.quakes
	if g.gm:
		state.gm = g.gm
	if with_checkpoint:
		state.checkpoint = g.checkpoint
	return state.duplicate(true)


static func valid(s) -> bool:
	return Validation.valid(s)


static func unique_ids(raw, size: int, limit: int, exclude := []) -> Array:
	var out := []
	for i in raw:
		if out.size() >= limit:
			break
		if i is int and i >= 0 and i < size and i not in out and i not in exclude:
			out.append(i)
	return out


static func starter(s) -> bool:
	if (
		s.version >= 5
		or s.wave
		or s.phase != "prep"
		or s.get("pipes")
		or s.collected
		or s.buildings.size() != 2
	):
		return false
	for b in s.buildings:
		if b.level != 1 or b.get("off") or b.get("done"):
			return false
		if not (
			(b.type == "mine" and b.i == D.cell(5, -2)) or (b.type == "foundry" and b.i == D.cell(3, -2))
		):
			return false
	return true


static func restore_site(b, version: int, level: int) -> int:
	var refund := 0
	if b.type == "depot" and not D.data.depotSpace.has(b.get("cargo")):
		b.erase("cargo")
	var defaults := Hull.building(b.i, b.type, level)
	defaults.erase("hp")
	defaults.erase("maxHp")
	b.merge(defaults)
	if b.type in D.towers:
		if version < 8:
			b.level = OLD_LEVELS[clampi(b.level, 1, 15)]
		b.level = clampi(b.level, 1, D.data.tiers[-1])
		b.skills = b.skills.filter(func(id): return D.data.skills.has(id))
	if b.type == "beacon" and version < 6:
		if b.get("upgrade"):
			var cost := Validation.saved_price(b)
			refund += cost
			b.spent -= cost
			b.erase("upgrade")
		if b.level > 1:
			b.legacyRange = D.types.beacon.range + (b.level - 1) * 1.75
		b.level = 1
	if D.types[b.type].group == 2 and version < 11:
		if b.get("upgrade"):
			var cost := Validation.saved_price(b)
			refund += cost
			b.spent = maxi(D.types[b.type].cost, b.spent - cost)
			b.erase("upgrade")
		if b.type == "depot" and b.level > 1:
			b.legacyBins = b.level
		if b.type == "beacon":
			if D.dist2(b.i, D.HOME) <= 7.5 ** 2:
				b.legacyLink = true
			if b.level > 1:
				b.legacyRange = b.get("legacyRange", D.types.beacon.range) + 0.5 * (b.level - 1)
		b.level = 1
	if b.type not in D.towers:
		var limit := D.max_level(b, level)
		b.level = clampi(b.level, 1, limit)
		if b.level == limit:
			b.erase("upgrade")
	# Preserve installed bins and in-flight contents of older factories. New
	# construction and subsequent upgrades use the current per-level capacities.
	if version < 13 and b.get("loaded") and D.recipes.has(b.type):
		# The old two-ore batch has been paid for, including its second unit.
		b.prepaid = true
	if version < 12 and D.recipes.has(b.type):
		b.legacyStorage = b.level
	# Older queues could be parked at a skill tier without an active timer.
	Hull.resume_refits(b)
	# Keep existing damage when migrating the old +10 HP industrial curve.
	# A ruin at zero HP or under repair must never gain a free restoration.
	var migrate_hull: bool = version < 14 and D.types[b.type].group == 0
	Hull.sync(b, level, version >= 11 and not migrate_hull)
	if b.type == "repair" and b.get("drones"):
		b.drones = b.drones.slice(0, 3)
	return refund


## A destroyed mine used to allow travel across the ore underneath. Keep
## legal edges intact. Only relocate enemies caught on an obsolete route.
static func reroute_mines(g):
	for e in g.enemies:
		if g.field[e.from] >= 0 and g.field[e.to] >= 0:
			continue
		var start: int = e.from if g.field[e.from] > 0 else e.to
		if g.field[start] <= 0:
			var nearest := INF
			for i in g.field.size():
				if g.field[i] > 0 and D.dist2(i, e.from) < nearest:
					start = i
					nearest = D.dist2(i, e.from)
		if e.from != start:
			e.erase("trail")
		e.from = start
		e.to = Terrain.next_tile(start, g.field, -1, g.terrain)
		e.progress = 0.
		Seismic.position_on_path(e)


static func apply(g, state: Dictionary) -> bool:
	var s := state.duplicate(true)
	if not g.teaching:
		s.lesson = null
		if s.phase == "tutorial":
			s.phase = "prep"
		if s.phase == "prep" and s.get("nextIn") == null:
			s.nextIn = D.rules.prep if s.wave else D.rules.firstPrep
	var count: int = 0 if g.teaching else Terrain.CACHE_COUNT
	# Pre-quota seeds could have more than 14 caches. Retain every legitimate
	# site, including ones already claimed, without creating extra rewards.
	if (
		not g.teaching
		and (not s.has("cacheSites") or s.cacheSites.size() + s.get("collected", []).size() > count)
	):
		count = Terrain.generate(g.mode, g.seed_value, {"classic": g.classic, "historical": true}).count(
			"cache"
		)
	s.collected = unique_ids(s.get("collected", []), g.terrain.size(), count)
	if s.has("cacheSites"):
		s.cacheSites = unique_ids(s.cacheSites, g.terrain.size(), count - s.collected.size(), s.collected)
	g.gm = s.get("gm", {})
	g.trophy = s.get("trophy", "")
	g.quakes = s.get("quakes", [])
	if (
		not s.get("coreLevel") is int
		or s.coreLevel <= 0
		or s.coreLevel > s.collected.size() + 1 + g.gm.get("matrixGrant", 0)
	):
		s.coreLevel = 1
	if starter(s):
		g.terrain = Terrain.generate(g.mode, g.seed_value, {"classic": g.classic, "historical": true})
		g.rich = Terrain.rich_deposits(g.terrain, g.seed_value)
		g.update_world(true)
		return true
	var retrofit := 0
	var obsolete := []
	for b in s.buildings:
		# Invalid or duplicate cache ids can reduce the effective core level.
		if b.has("upgradeQueue") and D.planned_level(b) > D.max_level(b, s.coreLevel):
			return false
		var refund := restore_site(b, s.version, s.coreLevel)
		g.buildings[b.i] = b
		# v14 ruins under repair can have positive HP. Never revive them.
		for part in [b.get("wall"), b]:
			if not part:
				continue
			if part.hp <= 0 or part.get("wreck", false):
				obsolete.append(part)
			else:
				part.erase("wreck")
				if part.type == b.type:
					retrofit += refund
	s.stock.merge(g.stock)
	for key in FIELDS:
		if s.has(key):
			g.set(FIELDS[key], s[key])
	if obsolete:
		Hull.detach(g, obsolete)
	if s.version < 13:
		# Keep the elapsed fraction of old 10/20 s pulses. The second, local
		# devourer attack starts with its own full interval on first update.
		for e in g.enemies:
			if e.has("pulseIn"):
				var old_period := 20.0 if e.type == "devourer" else 10.0
				e.pulseIn = clampf(e.pulseIn / old_period, 0., 1.) * D.bugs[e.type].pulse.interval
			if e.has("stun"):
				e.stun = minf(e.stun, D.effects.resonance.stun)
			if e.has("quantum"):
				e.tunnelCount = 1
	g.checkpoint = s.get("checkpoint") if s.get("checkpoint") is Dictionary else null
	if g.teaching:
		if s.wave > 5 or (s.wave == 5 and s.phase == "prep"):
			g.open_flank()
		g.lesson_since = g.time
		g.guide_read = s.get("guideRead")
		g.guide_pending = s.get("guidePending")
		g.cleared = unique_ids(g.cleared, g.terrain.size(), g.terrain.size()).filter(
			func(i): return g.terrain[i] in D.data.clearable
		)
	else:
		var opts := {
			"classic": g.classic,
			"cacheSites": s.get("cacheSites"),
			"occupied": g.buildings,
			"collected": s.collected
		}
		if not s.has("cacheSites"):
			opts.seen = Terrain.vision(g.buildings, D.R)
			opts.historical = true
		g.terrain = Terrain.generate(g.mode, g.seed_value, opts)
		g.rich = Terrain.rich_deposits(g.terrain, g.seed_value)
		g.cleared = unique_ids(g.cleared, g.terrain.size(), g.terrain.size()).filter(
			func(i): return g.terrain[i] in D.data.clearable
		)
	for i in g.cleared:
		g.terrain[i] = null
	for i in unique_ids(s.get("known", []), g.terrain.size(), g.terrain.size()):
		g.known[i] = true
	if g.teaching and g.wave < 2 and not g.buildings.has(D.posts.academy.beacon):
		g.known.erase(g.nests[0].i)
		if g.lesson in ["gaps", "detour", "located"]:
			g.lesson = "scout"
	for key in s.get("pipes", []):
		if Pipes.valid(key) and Pipes.ends(key)[1] < g.terrain.size():
			g.pipes[key] = true
	for i in s.collected:
		if g.polar and g.terrain[i] in ["water", "whirlpool", "nest"]:
			return false
		g.terrain[i] = null
	for item in s.get("melting", []):
		if g.terrain[item.i] != "water" or g.ice.has(item.i):
			return false
		g.ice[item.i] = item.until
	for b in g.buildings.values():
		if b.type == "mine" and g.terrain[b.i] not in D.ORE:
			return false
	if s.version == 3:
		g.stock.titanium = 0
		g.packets = []
		if g.phase == "prep":
			g.next_in = D.rules.firstPrep
		for b in g.buildings.values():
			var input = D.types[b.type].get("input")
			if input:
				b.buffer = mini(g.stock[input], Pipes.storage(b, g.core_level))
				g.stock[input] -= b.buffer
		var smelter := D.cell(3, -2)
		if (
			not g.buildings.has(smelter)
			and not Construction.preview(g, smelter, "foundry", g.buildings, INF).get("error")
		):
			g.buildings[smelter] = Hull.building(smelter, "foundry")
			g.buildings[smelter].legacyStorage = 1
		retrofit += 60
	g.update_world(true)
	if g.polar:
		for i in g.buildings:
			if g.terrain[i] in Terrain.WATER and not g.ice.has(i):
				return false
		for e in g.enemies:
			if e.type not in D.MARINE and (g.terrain[e.from] in Terrain.WATER or g.terrain[e.to] in Terrain.WATER):
				return false
		for n in g.nests:
			if g.field[n.i] < 0:
				return false
	if obsolete.any(func(b): return b.type == "mine"):
		reroute_mines(g)
	for gun in g.guns:
		while gun.level < D.data.tiers[-1] and gun.xp >= D.curve(gun.level).xp:
			Damage.promote_earned(g, gun)
	if retrofit:
		g.credit("metal", retrofit)
	g.plan = Waves.plan(
		g.mode, g.seed_value, maxi(1, g.wave if g.phase in ["combat", "defeat"] else g.wave + 1)
	)
	if s.version < 8 and g.wave == D.data.waves.size() and g.phase == "combat":
		var changed := false
		for e in g.enemies:
			if e.type != "queen":
				continue
			var fraction: float = float(e.hp) / e.max
			if not changed:
				var k = e.id - (g.eid - g.spawned) - 1
				e.gate = g.plan.sources[(k + g.wave - 1) % g.plan.sources.size()].i
			e.type = "brute" if changed else "boss"
			var spec = D.bugs[e.type]
			e.max = D.js_round(spec.hp * g.plan.hpFactor)
			e.hp = e.max * fraction
			e.speed = spec.speed
			changed = true
	if s.version < 11 and g.phase == "combat":
		for e in g.enemies:
			var limit := D.js_round(D.bugs[e.type].hp * g.plan.hpFactor)
			if e.max != limit and e.max > 0:
				e.hp = D.precise(limit * float(e.hp) / e.max)
				e.max = limit
	g.events = []
	return true
