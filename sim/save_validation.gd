## Validate the JSON boundary before any tile indexing, simulation or rendering.
## Missing optional fields are handled by the corresponding version migration.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Lesson := preload("res://sim/lesson.gd")
const PHASES := ["tutorial", "prep", "combat", "victory", "defeat"]
const LEGACY_PASS := [
	"opening",
	"supply",
	"estimate",
	"shortage",
	"alloy",
	"forged",
	"upgrade",
	"ready",
	"scout",
	"located",
	"gaps",
	"detour",
	"elite",
	"last",
	"battle",
	"complete"
]
const LEGACY_RANGE := [
	"munitions",
	"ballistics",
	"ready",
	"armor",
	"energy",
	"electric",
	"detour",
	"types",
	"salvo",
	"last",
	"battle",
	"complete"
]
const NUMERIC := [
	"time",
	"hp",
	"kills",
	"elapsed",
	"spawned",
	"startedWith",
	"lost",
	"eid",
	"strikeCD",
	"repairCD",
	"chain",
	"lastKill",
	"bestStreak",
	"waveStreak",
	"repairs"
]
const HULL := [
	"hp",
	"level",
	"maxHp",
	"progress",
	"spent",
	"cd",
	"burst",
	"done",
	"kills",
	"yaw",
	"xp",
	"buffer",
	"legacyBins",
	"legacyRange",
	"repairClock"
]


static func number(n) -> bool:
	return n is int or (n is float and is_finite(n))


static func numbers(record: Dictionary, fields: Array, optional := false) -> bool:
	for key in fields:
		if optional and not record.has(key):
			continue
		if not number(record.get(key)):
			return false
	return true


static func tile(id, limit: int) -> bool:
	return id is int and id >= 0 and id < limit


## Pre-curve factories and tactical sites did not record the active fee.
## Use the historical formula only for those orders. All new jobs store cost.
static func saved_price(b) -> int:
	if b.upgrade.has("cost"):
		return b.upgrade.cost
	if b.type in D.towers:
		return D.cost(b)
	var factor := (85 + 45 * (int(b.level) - 1)) / 100.0
	return ceili(D.types[b.type].cost * factor / 5.0) * 5


static func valid_queue(b, core: int) -> bool:
	var queue = b.upgradeQueue
	if not queue is Array or queue.is_empty() or not b.get("level") is int or b.level < 1:
		return false
	var t = D.types[b.type]
	if t.group == 2 or D.planned_level(b) > D.max_level(b, core):
		return false
	if b.type in D.towers:
		if not b.has("skills") or b.skills.size() > D.data.tiers.size():
			return false
		for j in b.skills.size():
			if b.level < D.data.tiers[j] or b.skills[j] not in D.data.branches[b.type][j]:
				return false
	# A missing timer is valid only for older orders parked at a skill tier.
	var active := b.get("upgrade") != null
	if not active and D.choices(b).is_empty():
		return false
	var budget: float = b.get("spent", 0) - t.cost
	if active:
		if (
			not is_equal_approx(b.upgrade.duration, D.build_time(b))
			or b.upgrade.remaining > b.upgrade.duration + D.EPS
		):
			return false
		if b.upgrade.has("cost") and not b.upgrade.cost is int:
			return false
		var reserved := saved_price(b)
		if reserved <= 0:
			return false
		budget -= reserved
	for fee in queue:
		if not fee is int or fee <= 0 or fee > budget:
			return false
		budget -= fee
	return true


static func structure(b, limit: int, core: int) -> bool:
	if not b is Dictionary or b.get("type") not in D.types or not tile(b.get("i"), limit):
		return false
	if not numbers(b, HULL, true) or not b.get("skills", []) is Array or not b.get("drones", []) is Array:
		return false
	if b.has("wreck") and not b.wreck is bool:
		return false
	if b.has("prepaid") and (b.type not in D.recipes or not b.prepaid is bool or not b.get("loaded")):
		return false
	if b.has("batchLevel") and (
		b.type not in D.recipes or not b.get("loaded") or not b.batchLevel is int
		or b.batchLevel < 1 or b.batchLevel >= b.get("level", 1)
	):
		return false
	if b.get("wall") != null:
		var wall = b.wall
		if (
			not wall is Dictionary
			or wall.get("type") != "wall"
			or wall.get("i") != b.i
			or wall.get("wall")
			or (wall.has("wreck") and not wall.wreck is bool)
			or not numbers(wall, HULL, true)
		):
			return false
	if b.get("upgrade") != null:
		var task = b.upgrade
		if not task is Dictionary or not numbers(task, ["duration", "remaining"]) or task.duration <= 0:
			return false
		if not number(task.get("cost", 0)):
			return false
	if b.has("upgradeQueue") and not valid_queue(b, core):
		return false
	if (
		b.has("faultCount")
		and (
			b.type != "quake"
			or not b.faultCount is int
			or b.faultCount < 0
			or b.faultCount >= D.effects.magma.shots
		)
	):
		return false
	if (
		b.has("tunnelCD")
		and (
			b.type != "quake"
			or not number(b.tunnelCD)
			or b.tunnelCD < 0
			or b.tunnelCD > D.effects.tunnel.interval + D.EPS
		)
	):
		return false
	if b.has("dragUntil") and (not number(b.dragUntil) or b.type not in D.towers or b.type == "cryo"):
		return false
	if b.has("nitrogenCount") and (
		b.type != "cryo" or not b.nitrogenCount is int
		or b.nitrogenCount < 0 or b.nitrogenCount >= D.effects.nitrogen.shots
	):
		return false
	if b.has("hailCharge") and (b.type != "cryo" or not b.hailCharge is int or b.hailCharge < 0):
		return false
	if b.has("hailSeen"):
		if b.type != "cryo" or not b.hailSeen is Array or b.hailSeen.size() > D.rules.endlessLimit:
			return false
		var counted := {}
		for id in b.hailSeen:
			if not id is int or id < 1 or counted.has(id):
				return false
			counted[id] = true
	if b.has("charge") and (not b.charge is int or b.charge < 0 or b.charge >= D.effects.surge.shots):
		return false
	return true


static func legacy_teaching(s: Dictionary, sites: Dictionary) -> bool:
	var first = s.mode == "academy"
	var orders = LEGACY_PASS if first else LEGACY_RANGE
	if s.wave > 3 or s.get("lesson") not in orders:
		return false
	if s.lesson == "battle" and s.wave == 0:
		return false
	if first and s.lesson != "opening" and sites.get(D.cell(1, -5)) != "gun":
		return false
	var key = s.get("guidePending")
	if not key:
		return true
	if not key is String or key.count(":") != 1:
		return false
	var parts = key.split(":")
	if parts[0] == "battle":
		return parts[1] in ["1", "2", "3"]
	return (
		parts[0] in ["opening", "munitions", "energy", "alloy", "upgrade", "elite"]
		and parts[1] in ["0", "1", "2", "3"]
	)


static func teaching(s: Dictionary, sites: Dictionary) -> bool:
	if s.version < Lesson.MERGED_SINCE:
		return legacy_teaching(s, sites)
	if s.mode != "academy" or s.wave >= Lesson.STEPS.size():
		return false
	if s.get("lesson") == "battle":
		if s.wave < 1 or s.phase not in ["combat", "defeat"]:
			return false
	elif s.phase != "prep" or s.get("lesson") not in Lesson.STEPS[s.wave]:
		return false
	var guided = s.wave < 5 or s.lesson == "front" or (s.wave == 5 and s.lesson == "battle")
	if guided:
		var p = D.posts.academy
		if sites.get(p.foundry) != "foundry" or (s.lesson != "opening" and sites.get(p.gun) != "gun"):
			return false
		if s.wave >= 2 and sites.get(p.beacon) != "beacon":
			return false
	var pending = s.get("guidePending")
	if pending == null:
		return true
	if pending == "battle:4" and not s.get("sightings", {}).has("brute"):
		return false
	return pending in [
		"battle:1", "battle:2", "battle:3", "battle:4", "battle:5",
		"munitions:2", "alloy:3", "upgrade:3", "elite:3", "energy:4"
	]


static func valid_grant(grant, level) -> bool:
	if not grant is Dictionary or not grant.get("instant") is bool or not grant.get("reserve") is Dictionary:
		return false
	if not level is int or level < 1 or level > D.GM_STOCK:
		return false
	var matrices = grant.get("matrixGrant")
	if not matrices is int or matrices < 0 or matrices > D.GM_STOCK + level - 1:
		return false
	for key in D.ORE:
		var n = grant.reserve.get(key)
		if not number(n) or n < 0 or n > D.GM_STOCK:
			return false
	return true


static func valid(s) -> bool:
	if (
		not s is Dictionary
		or s.get("version") not in [3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14]
		or not s.get("buildings") is Array
	):
		return false
	if s.has("gm") and (s.version < 11 or not valid_grant(s.gm, s.get("coreLevel"))):
		return false
	if not s.get("stock") is Dictionary or s.get("phase") not in PHASES:
		return false
	if not s.get("wave") is int or s.wave < 0 or s.wave > 10000000 or not s.get("seed", 712) is int:
		return false
	if not numbers(s, NUMERIC, true) or not numbers(s.stock, s.stock.keys()):
		return false
	if s.get("nextIn") != null and not number(s.nextIn):
		return false
	if not s.get("sightings", {}) is Dictionary or not s.get("endless", false) is bool:
		return false
	var mode = s.get("mode", "campaign")
	var limit := D.MAX_TILES if mode in ["dunes", "polar"] else D.TOTAL
	if s.has("trophy") and (not D.BLUEPRINTS.has(mode) or s.trophy != D.BLUEPRINTS[mode]):
		return false
	if s.has("melting"):
		if mode != "polar" or not s.melting is Array or s.melting.size() > limit or not s.has("time"):
			return false
		for item in s.melting:
			if not item is Dictionary or not tile(item.get("i"), limit) or not number(item.get("until")):
				return false
			if item.until <= s.time or item.until > s.time + D.rules.iceMelt + D.EPS:
				return false
	if s.buildings.size() > limit:
		return false
	var sites := {}
	var core: int = s.coreLevel if s.get("coreLevel") is int else 1
	for b in s.buildings:
		if not structure(b, limit, core) or sites.has(b.i):
			return false
		if b.has("upgradeQueue") and (
			s.version < 11 or (mode in ["academy", "range"] and (s.version < Lesson.MERGED_SINCE or s.wave < 5))
		):
			return false
		if b.has("legacyStorage") and (
			not D.recipes.has(b.type) or not b.legacyStorage is int
			or b.legacyStorage < 0 or b.legacyStorage > b.level
		):
			return false
		sites[b.i] = b.type
	if mode in ["academy", "range"] and not teaching(s, sites):
		return false
	for key in [
		"enemies", "shells", "pipes", "known", "cleared", "packets", "collected", "cacheSites", "quakes"
	]:
		if s.has(key) and not s[key] is Array:
			return false
	for e in s.get("enemies", []):
		if (
			not e is Dictionary
			or e.get("type") not in D.bugs
			or (mode != "polar" and e.type in D.MARINE)
			or not tile(e.get("from"), limit)
			or not tile(e.get("to"), limit)
		):
			return false
		if (
			not numbers(
				e, ["hp", "max", "x", "z", "speed", "id", "progress", "offset", "hurt", "slow", "yaw"]
			)
			or e.max <= 0
		):
			return false
		if (
			e.get("burn")
			and (not e.burn is Dictionary or not numbers(e.burn, ["dps", "remaining"]) or not e.burn.has("i"))
		):
			return false
		if e.has("acid") and not e.acid is bool:
			return false
		if e.has("tunnelCount") and (
			not e.tunnelCount is int or e.tunnelCount < 0 or e.tunnelCount > D.tunnel_limit(e.type)
		):
			return false
		for timer in ["pulseIn", "nearPulseIn"]:
			if not e.has(timer):
				continue
			var effect = D.bugs[e.type].get("pulse" if timer == "pulseIn" else "nearPulse")
			if not effect or not number(e[timer]) or e[timer] < 0:
				return false
			if s.version >= 13 and e[timer] > effect.interval + D.EPS:
				return false
		for mark in ["stun", "quantum"]:
			if not e.has(mark):
				continue
			var duration: float = D.effects.resonance.stun if mark == "stun" else D.effects.tunnel.duration
			if s.version < 13 and mark == "stun":
				duration = 1.0
			if not number(e[mark]) or e[mark] < 0 or e[mark] > duration + D.EPS:
				return false
		for mark in ["chill", "deepChill", "brittle", "frozen", "iceLock", "shellClock", "shellHP"]:
			if not e.has(mark):
				continue
			var limit_time: float = D.rules.chillDuration
			match mark:
				"frozen": limit_time = D.effects.nitrogen.duration
				"iceLock": limit_time = D.rules.shellBreak
				"shellClock": limit_time = D.rules.shellShore
				"shellHP": limit_time = e.max * D.rules.shellRatio
			if mark in ["shellClock", "iceLock", "shellHP"] and e.type != "leviathan":
				return false
			if not number(e[mark]) or e[mark] < 0 or e[mark] > limit_time + D.EPS:
				return false
		if e.get("chill", 0) < maxf(e.get("deepChill", 0), e.get("brittle", 0)):
			return false
		if e.has("trail"):
			if not e.trail is Array:
				return false
			var prior: int = e.from
			for j in range(e.trail.size() - 1, -1, -1):
				var id = e.trail[j]
				if not tile(id, limit) or D.dist2(id, prior) != 1:
					return false
				prior = id
		if e.has("attackers"):
			if not e.attackers is Array or e.attackers.size() > sites.size():
				return false
			var counted := {}
			for i in e.attackers:
				if not tile(i, limit) or sites.get(i) not in D.towers or counted.has(i):
					return false
				counted[i] = true
		if e.has("armorBreak"):
			if (
				not e.armorBreak is int
				or e.armorBreak < 0
				or e.armorBreak > ceili(1.0 / D.effects.hunter.shred)
			):
				return false
			if e.armorBreak and not D.bugs[e.type].physical:
				return false
	for q in s.get("quakes", []):
		if not q is Dictionary or q.get("kind") not in ["aftershock", "magma"] or not q.has("i"):
			return false
		if not numbers(q, ["x", "z", "r", "dmg", "remaining"]) or q.r <= 0 or q.dmg <= 0 or q.remaining <= 0:
			return false
		if (
			q.i != null
			and (not tile(q.i, limit) or sites.get(q.i) != "quake" or D.xs[q.i] != q.x or D.zs[q.i] != q.z)
		):
			return false
		if q.kind == "aftershock":
			if q.remaining > D.effects.aftershock.delay + D.EPS:
				return false
			for key in ["acid", "stun", "execute"]:
				if not q.get(key) is bool:
					return false
		elif q.remaining > D.effects.magma.duration + D.EPS:
			return false
	for p in s.get("packets", []):
		if (
			not p is Dictionary
			or p.get("key") not in D.data.stock
			or not p.get("path") is Array
			or not numbers(p, ["n", "d"])
		):
			return false
		for i in p.path:
			if not tile(i, limit):
				return false
	for shot in s.get("shells", []):
		# A launcher may be sold while its last shell is still airborne.
		if (
			not shot is Dictionary
			or not shot.has("i")
			or not numbers(shot, ["x", "z", "tx", "tz", "duration", "remaining", "dmg"])
			or shot.duration <= 0
		):
			return false
	return true
