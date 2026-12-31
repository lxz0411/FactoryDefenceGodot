## Shared display values. No UI creation, order processing or simulation work.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Industry := preload("res://sim/industry.gd")
const Build := preload("res://sim/construction.gd")
const Lesson := preload("res://sim/lesson.gd")


static func number(value, decimals := 2) -> String:
	return String.num(value, decimals).trim_suffix(".0")


static func output_text(amount: float) -> String:
	# Round only for display. The packets retain fractional core bonuses.
	return "%.1f" % (floorf(amount * 10.0 + 0.5 + D.EPS) / 10.0)


static func thumb(id: String) -> Texture2D:
	return load("res://assets/hud/thumb/" + id + ".png")


static func icon(id: String) -> Texture2D:
	return load("res://assets/hud/icons/" + id + ".png")


static func stock(id: String) -> Texture2D:
	return load("res://assets/hud/stock/" + id + ".png")


static func supply(g) -> Dictionary:
	var rates := {}
	var waiting := {}
	var data := {}
	if Industry.salvaging(g):
		rates.metal = D.rules.salvageRate
	for plant in g.plants:
		var state = g.status(plant)
		if state == "full":
			waiting[plant.output] = true
		if state == "running":
			rates[plant.output] = rates.get(plant.output, 0) + plant.amount / float(plant.cycle)
	for key in D.data.stock:
		var amount = floori(g.stock[key])
		var cap = g.cap[key]
		var full = cap > 0 and amount >= cap
		var blocked = waiting.has(key) and not rates.get(key)
		var hint = ""
		if full:
			hint = "满仓"
		elif blocked:
			hint = "待腾仓"
		elif rates.get(key):
			hint = "+" + number(rates[key], 1) + "/s"
		data[key] = {
			"amount": amount,
			"cap": cap,
			"fill": clampf(amount / float(cap), 0, 1) if cap else 0.0,
			"warning": full or blocked,
			"rate": hint
		}
	return data


## Give one actionable explanation only when the surviving enemy and stock
## support it. The last shot may have already removed some or all armor.
static func breach(g, event) -> String:
	var hits := {}
	var armed := {}
	var dry := {}
	for b in g.guns:
		var key = D.types[b.type].resource
		if b.i in event.attackers:
			hits[key] = true
		if not D.standing(b) or b.off or b.get("upgrade"):
			continue
		if g.stock[key] < D.shot_cost(b):
			dry[key] = true
		else:
			armed[key] = true
	for item in ["ammo", "power"]:
		if dry.has(item) and not armed.has(item):
			return "ammoLow" if item == "ammo" else "powerLow"
	if event.armor >= 100 and hits.has("ammo") and not hits.has("power"):
		return "highArmor"
	if event.magic >= 100 and hits.has("power") and not hits.has("ammo"):
		return "highMagicResist"
	return "extendRoute" if armed else "hitCore"


static func seconds(g) -> int:
	return maxi(0, ceili(g.next_in - 0.0000001)) if g.next_in != null else 0


static func wave(g) -> Dictionary:
	var combat = g.phase == "combat"
	if g.guided and not combat:
		return {}
	var plan = g.plan
	var secs := seconds(g)
	var names = plan.mix.keys()
	var who = "混合虫群"
	if names.size() == 1:
		who = D.bugs[names[0]].name
	else:
		for key in ["devourer", "boss", "worm", "queen"]:
			if plan.mix.get(key):
				who = {"devourer": "沙暴虫潮", "boss": "终局虫潮", "worm": "沙虫波次", "queen": "巢母波次"}[key]
				break
	if g.polar:
		if "leviathan" in names:
			who = "首领来袭"
		elif "siren" in names:
			who = "海妖来袭"
		elif names.any(func(id): return id in D.MARINE):
			who = "海陆夹击"
	var sides = plan.sources.map(func(n): return n.dir)
	var direction = "四面来袭"
	match sides.size():
		1:
			direction = sides[0] + "侧来袭"
		2:
			direction = "、".join(sides) + "两侧"
		3:
			direction = "三面来袭"
	var limit = 0 if g.endless else (D.data.exercises[g.mode].size() if g.teaching else D.data.waves.size())
	var left = plan.count - g.spawned + g.enemies.size()
	var fraction: float = (
		left / float(plan.count)
		if combat
		else (g.next_in if g.next_in != null else 0) / float(D.rules.prep if g.wave else D.rules.firstPrep)
	)
	return {
		"combat": combat,
		"count": plan.count,
		"who": who,
		"direction": direction,
		"left": left,
		"wave": plan.wave,
		"limit": limit,
		"urgent": not combat and not g.teaching and secs <= D.rules.alertTime,
		"phase": "交战中" if combat else ("自由布防" if g.teaching else "入侵倒计时"),
		"clock": "不限时" if g.teaching else "%02d:%02d" % [floori(secs / 60.0), secs % 60],
		"bonus": 0 if combat or g.teaching else minf(D.early(g.next_in), g.free_space("metal")),
		"fraction": 1.0 if not combat and g.teaching else clampf(fraction, 0, 1)
	}


static func boss(g) -> Dictionary:
	if g.phase != "combat":
		return {}
	for e in g.enemies:
		if not D.boss(e.type) or e.hp <= 0:
			continue
		var target = g.buildings.get(e.get("lock"))
		var bearing = ""
		if target:
			bearing = "锁定%s · %ds" % [D.types[target.type].name, ceili(e.pulseIn)]
		else:
			for gate in g.nests:
				if gate.i == e.gate:
					bearing = gate.dir + "侧"
			if not g.visible(e):
				bearing += " · 雾区"
		return {
			"type": e.type,
			"hp": ceili(e.hp),
			"max": e.max,
			"ratio": clampf(e.hp / float(e.max), 0, 1),
			"armor": D.armor(e),
			"shell": ceili(e.get("shellHP", 0.)),
			"ice_lock": ceili(e.get("iceLock", 0.)),
			"bearing": bearing
		}
	return {}


static func watch(m) -> String:
	var g = m.game
	if g.teaching and g.phase != "combat":
		return Lesson.goal(g).title
	var rest = (
		"剩余 %d" % (g.plan.count - g.spawned + g.enemies.size())
		if g.phase == "combat"
		else "%d 秒后入侵" % seconds(g)
	)
	return "第 %d 波　%s" % [g.plan.wave, rest]


static func pipe(m) -> Dictionary:
	var p = m.preview
	var start = m.anchor
	var selected = m.game.buildings.get(start)
	var hint := "拆除管线" if m.erasing else "地下管线"
	if p.get("error"):
		hint = p.error
	elif not m.erasing:
		if selected and D.types[selected.type].group == 0:
			var target = D.types[D.data.processors[selected.output]].name if selected.type == "mine" else "核心"
			hint = D.types[selected.type].name + "  →  " + target
		elif start in D.CORE:
			hint = "核心节点"
		elif start != null:
			hint = "管线节点"
	var price = "按空余仓位返还" if m.erasing else "%d 合金 / 段" % D.rules.pipePrice
	if p.get("changes") and (not p.get("error") or p.price > m.game.stock.metal):
		price = (
			"%s %d 段　%s%d 合金"
			% [
				"拆管" if m.erasing else "铺设",
				p.changes.size(),
				"最多 +" if p.price < 0 else ("−" if p.price > 0 else ""),
				abs(p.price)
			]
		)
	return {"hint": hint, "price": price, "invalid": true if p.get("error") else false}


static func order_cost(m) -> String:
	var p = m.preview
	if p.has("filled"):
		var hint = "预铺 %d 格　·　%d 合金" % [p.filled.size(), p.price]
		if p.get("detour") and not m.game.teaching:
			hint += "　·　绕行 +%d 格" % p.detour
		if p.get("skipped"):
			hint += "　·　跳过 %d 格" % p.skipped.size()
		return hint
	if m.tool == "sell":
		var building = m.game.buildings.get(m.hover)
		if building:
			return "最多返还 %d 合金" % Build.refund(m.game, building)
		return "合金余量  %d / %d" % [m.game.stock.metal, m.game.cap.metal]
	if m.tool == "pulse":
		var pulse = D.data.weapons.pulse
		return "%d 弹药    %d 电能" % [pulse.ammo, pulse.power]
	return "%d 合金" % D.types[m.tool].cost if m.tool in D.types else ""


const FAULTS := ["starved", "unlinked", "return", "waiting", "unassigned"]


static func status(g, b) -> String:
	var unit = D.types[b.type]
	var code = g.status(b)
	match code:
		"unlinked":
			var dest = D.data.processors.get(b.get("output"))
			return "未接通" + D.types.get(dest, {}).get("name", "工厂")
		"full":
			return D.data.stock[b.output].name + "仓空间不足" if unit.get("input") else "工厂原料仓已满"
		"starved":
			return "等待" + (D.data.stock[unit.input].name if unit.get("input") else "原料")
		"empty":
			return "缺少弹药" if unit.get("resource") == "ammo" else "电能不足"
	return (
		{
			"unassigned": "未指定物资",
			"return": "缺少回传管线",
			"off": "手动停机",
			"upgrading": "升级停机",
			"waiting": "下游工厂升级中",
			"running": "生产中",
			"cool": "冷却中",
			"ready": "已就绪",
			"online": "运作中"
		}
		. get(code, "")
	)


static func time_left(work) -> float:
	return clampf(work.remaining / work.duration, 0.0, 1.0)


static func countdown(work) -> String:
	return "%.1f 秒" % (ceilf(work.remaining * 10 - 1e-7) * 0.1)


static func signals_for(g, b) -> Array:
	if b.type == "cache":
		return ["treasure"]
	var state = g.status(b)
	if state == "full":
		return ["full"]
	var signals := []
	if D.choices(b):
		signals.append("choice")
	if state == "off":
		signals.append("idle")
	elif state == "empty":
		signals.append(D.types[b.type].resource)
	elif state in FAULTS:
		signals.append("fault")
	return signals
