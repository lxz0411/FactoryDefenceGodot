## Authoritative placement preview and command validation. Never commit cached
## previews, since the wave may have moved while a wall was being drawn.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Lesson := preload("res://sim/lesson.gd")
const Terrain := preload("res://sim/terrain.gd")
const Hull := preload("res://sim/maintenance.gd")
const Pipes := preload("res://sim/pipes.gd")
const Industry := preload("res://sim/industry.gd")


static func preview(g, i, type, sites = null, available = null) -> Dictionary:
	var t = D.types.get(type)
	if not t or not i is int or i < 0 or i >= g.terrain.size():
		return {"error": "超出地图范围"}
	if g.ended:
		return {"error": "战役已结束"}
	if not g.seen[i]:
		return {"error": "战争迷雾中，请先部署视野塔"}
	if not g.equipped(type):
		return {"error": "本次作战未携带" + t.name}
	if sites == null:
		sites = g.buildings
	if available == null:
		available = g.stock.metal
	var mounted: bool = type == "repair" and sites.get(i, {}).get("type") == "wall"
	if i in D.CORE or (sites.has(i) and not mounted):
		return {"error": "该地块已有建筑"}
	var kind = g.terrain[i]
	if g.guided:
		var order := Lesson.goal(g, sites)
		if type != order.tool or order.at == null:
			return {"error": order.title}
		var gap: bool = type == "wall" and i in [D.posts.academy.gapA, D.posts.academy.gapB]
		if i != order.at and not gap:
			return {"error": "请在高亮的地块部署" + t.name}
	var shortfall := "合金不足，还需要 " + str(ceili(t.cost - available)) if available < t.cost else ""
	if mounted:
		if shortfall or D.standing(sites[i]):
			return {"error": shortfall, "field": g.field, "mounted": true}
		# Covering a broken wall would close a live route.
		var check := Terrain.placement(g, sites, i)
		check.mounted = true
		return check
	if type == "charge":
		if kind not in D.data.clearable:
			return {"error": "只能清除岩石、废墟或水域"}
		if shortfall:
			return {"error": shortfall}
		var ground = g.terrain.duplicate()
		ground[i] = null
		return {"field": Terrain.flow(ground, sites), "clearing": i}
	if type == "mine" and not D.data.ores.has(kind):
		return {"error": "采矿机只能放在矿脉上"}
	if type != "mine" and kind:
		if D.data.ores.has(kind):
			return {"error": "这里是矿脉，请使用采矿机"}
		return {"error": "先回收补给箱" if kind == "cache" else "地形不可建造"}
	if shortfall:
		return {"error": shortfall, "shortage": true}
	if type == "mine":
		return {"field": g.field}
	return Terrain.placement(g, sites, i)


static func detour(g, field) -> int:
	var longest := 0
	for n in g.plan.sources:
		longest = maxi(longest, field[n.i] - g.field[n.i])
	return longest


static func wall_plan(g, path) -> Dictionary:
	var sites = g.buildings.duplicate()
	var filled := []
	var skipped := []
	var visited := {}
	var price := 0
	var field = g.field
	var reason := ""
	var shortage := false
	for i in path:
		if i == null or visited.has(i):
			continue
		visited[i] = true
		var check := preview(g, i, "wall", sites, g.stock.metal - price)
		if check.get("error"):
			skipped.append(i)
			shortage = shortage or check.get("shortage", false)
			if not reason or "封死" in check.error or check.get("shortage", false):
				reason = check.error
			continue
		price += D.types.wall.cost
		field = check.field
		filled.append(i)
		sites[i] = {"i": i, "type": "wall"}
	return {
		"filled": filled,
		"skipped": skipped,
		"shortage": shortage,
		"price": price,
		"field": field,
		"reason": reason,
		"detour": detour(g, field),
		"error": "" if filled else reason
	}


static func lay_walls(g, path) -> Dictionary:
	var plan := wall_plan(g, path)
	for i in plan.filled:
		g.buildings[i] = Hull.building(i, "wall", g.core_level)
		g.publish("build", {"i": i, "type": "wall"})
	if plan.filled:
		g.stock.metal -= plan.price
		g.update_world()
		if g.guided:
			Lesson.after_build(g)
	return plan


static func build(g, i, type) -> String:
	var check := preview(g, i, type)
	if check.get("error"):
		return check.error
	if type == "charge":
		g.stock.metal -= D.types.charge.cost
		var kind = g.terrain[i]
		g.terrain[i] = null
		g.cleared.append(i)
		g.update_world(true)
		g.publish("demolish", {"i": i, "terrain": kind, "x": D.xs[i], "z": D.zs[i], "r": 0.85})
		return ""
	var b := Hull.building(i, type, g.core_level)
	if type == "repair" and g.buildings.has(i):
		b.wall = g.buildings[i]
	b.yaw = 0.0 if type == "quake" else atan2(D.xs[i], D.zs[i])
	g.stock.metal -= b.spent
	g.buildings[i] = b
	g.update_world(type == "beacon")
	if g.guided:
		Lesson.after_build(g)
	g.publish("build", {"i": i, "type": type})
	return ""


static func refund(g, b) -> int:
	if g.teaching or b.type == "wall":
		return b.spent
	var pending := 0
	for price in b.get("upgradeQueue", []):
		pending += price
	return pending + ceili((b.spent - pending) * D.rules.refund)


static func sell(g, i) -> String:
	var b = g.buildings.get(i)
	if not b or g.ended:
		return "此处没有可拆除的建筑"
	if g.guided:
		return "请先完成副官指引"
	if b.type == "mine" and not D.standing(b):
		# Removing the wreck exposes the original impassable ore deposit.
		var issue := Terrain.block_issue(g, i, Terrain.flow(g.terrain, g.buildings, i))
		if issue:
			return issue
	if b.type == "beacon":
		var light := Terrain.vision(g.buildings, g.radius, g.teaching, i)
		for j in g.buildings:
			if j != i and g.seen[j] and not light[j]:
				return "此塔仍为其他建筑提供视野"
	if b.type == "quake":
		for q in g.quakes:
			if q.i == i:
				q.i = null
	if b.type == "mortar":
		for shell in g.shells:
			if shell.i == i:
				shell.i = null
	for e in g.enemies:
		if e.has("attackers"):
			e.attackers.erase(i)
			if e.attackers.is_empty():
				e.erase("attackers")
		if e.get("burn", {}).get("i") == i:
			e.burn.i = null
	if b.get("wall"):
		g.buildings[i] = b.wall
	else:
		g.buildings.erase(i)
	for station in g.stations:
		if i in station.get("drones", []) or -i - 1 in station.get("drones", []):
			station.drones = []
	g.update_world(b.type == "beacon")
	var value = g.credit("metal", refund(g, b))
	g.publish("sell", {"i": i, "value": value})
	return ""


static func upgrade(g, i) -> String:
	var b = g.buildings.get(i)
	if g.ended or (not b and i != D.HOME):
		return "无法升级"
	if g.guided and not Lesson.can_refit(g, i):
		return "按当前指令完成部署"
	if i == D.HOME:
		if g.matrices < 1:
			return "请在补给箱中寻找矩阵核心"
		if g.stock.metal < g.core_cost:
			return "合金不足，还需要 " + str(ceili(g.core_cost - g.stock.metal))
		g.stock.metal -= g.core_cost
		g.core_level += 1
		for unit in g.buildings.values():
			if D.types[unit.type].group == 2:
				Hull.sync(unit, g.core_level)
		g.cap = Industry.capacity(g)
		Pipes.rebuild(g)
		g.revision += 1
		g.publish("upgrade", {"i": i, "level": g.core_level})
		return ""
	if D.types[b.type].group == 2:
		return "战术设施与核心共享装甲等级"
	if not D.standing(b):
		return "设施已被摧毁，请先维修"
	if g.guided and b.get("upgrade"):
		return "请等待本次升级完成"
	var planned := D.planned_level(b)
	if planned >= D.max_level(b, g.core_level):
		if b.get("upgrade"):
			return "已排至当前最高等级"
		return "已达到最高等级" if b.type in D.towers else "已达到当前最高等级，请先升级核心"
	var cost := D.cost(b, planned)
	if g.stock.metal < cost:
		return "升级需要 %d 合金" % cost
	g.stock.metal -= cost
	b.spent += cost
	if b.get("upgrade"):
		if not b.has("upgradeQueue"):
			b.upgradeQueue = []
		b.upgradeQueue.append(cost)
		g.revision += 1
		return ""
	Hull.begin_refit(b, cost)
	if g.instant_refits:
		Hull.complete_queue(g, b)
		if b.type not in D.towers:
			g.update_world()
		return ""
	if b.type in D.towers:
		g.revision += 1
	else:
		g.update_world()
	g.publish("construction", {"i": i, "duration": b.upgrade.duration})
	return ""


static func choose(g, i, id) -> String:
	var b = g.buildings.get(i)
	if g.ended or not b or not D.standing(b) or id not in D.choices(b):
		return "该特化能力不可用"
	b.skills.append(id)
	if g.lesson == "elite" and i == D.posts.academy.gun:
		Lesson.change(g, "counter")
	g.revision += 1
	g.publish("specialize", {"i": i, "id": id})
	return ""


static func collect(g, i) -> bool:
	if i == null or i < 0 or i >= g.seen.size() or not g.seen[i] or g.terrain[i] != "cache" or g.ended:
		return false
	g.terrain[i] = null
	g.collected.append(i)
	var metal = g.credit("metal", D.rules.cacheMetal)
	var ammo = g.credit("ammo", D.rules.cacheAmmo)
	g.update_world(true)
	g.publish("collect", {"i": i, "metal": metal, "ammo": ammo})
	return true


static func repair(g) -> String:
	if g.guided:
		return "按当前指令完成部署"
	if g.hp >= D.rules.coreHP or g.ended:
		return "核心完整，无需修复"
	if g.repair_cd > 0:
		return "维修冷却中，还需 %d 秒" % ceili(g.repair_cd)
	if g.stock.metal < g.repair_cost:
		return "修复需要 %d 合金" % g.repair_cost
	g.stock.metal -= g.repair_cost
	g.repairs += 1
	g.repair_cd = D.rules.repairCooldown
	g.hp = mini(D.rules.coreHP, g.hp + D.rules.repairAmount)
	g.publish("repair", {"i": D.HOME})
	return ""
