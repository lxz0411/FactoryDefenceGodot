## The lesson advances on committed orders and actual deliveries, not UI clicks.
extends RefCounted
const D := preload("res://sim/catalog.gd")


static func line_price(plant):
	var p = D.posts.academy
	var ore = p[D.recipes[plant].input]
	var target = p[plant]
	var forward = absi(D.xs[ore] - D.xs[target]) + absi(D.zs[ore] - D.zs[target])
	var back = maxi(0, absi(D.xs[target]) - 1) + maxi(0, absi(D.zs[target]) - 1)
	return (forward + back) * D.rules.pipePrice


static func reserve():
	return clampi(D.rules.trainingReserve, 0, D.cost({"type": "gun", "level": 1}) - 1)


static func intake():
	return D.types.gun.cost + D.types.mine.cost + D.types.ammo.cost + line_price("ammo") + reserve()


static func materials():
	return D.types.mine.cost + D.types.foundry.cost + maxi(0, line_price("foundry") - reserve())


static func can_refit(g, i):
	return i == D.posts.academy.gun and g.lesson in ["estimate", "upgrade", "elite"]


static func info(id, at = null, tool = null) -> Dictionary:
	return {"script": id, "title": D.data.tutorial[id].title, "at": at, "tool": tool}


static func connection(start, end, plant) -> Dictionary:
	var recipe = D.recipes[plant]
	var id := "return" if end == D.HOME else "feed"
	var title: String = D.data.tutorial[id].title.format(
		{
			"ore": D.data.stock[recipe.input].name,
			"item": D.data.stock[recipe.output].name,
			"plant": D.types[plant].name
		}
	)
	return {
		"script": id, "tool": "pipe", "from": start, "to": end, "title": title, "plant": plant, "at": null
	}


static func line(buildings, cells, plant, mine_order, plant_order, delivery) -> Dictionary:
	var ore = D.recipes[plant].input
	if not buildings.has(cells[ore]):
		return info(mine_order, cells[ore], "mine")
	var machine = buildings.get(cells[plant])
	if not machine:
		return info(plant_order, cells[plant], plant)
	if not machine.fed:
		return connection(cells[ore], cells[plant], plant)
	if machine.route.is_empty():
		return connection(cells[plant], D.HOME, plant)
	return info(delivery)


static func goal(g, sites = null) -> Dictionary:
	if not g.teaching:
		return {}
	var buildings = g.buildings if sites == null else sites
	var p = D.posts.academy
	var q = D.posts["range"]
	if g.lesson == "battle":
		return info(("rangeWave" if g.mode == "range" else "passWave") + str(g.wave))
	if g.mode == "range":
		match g.lesson:
			"munitions":
				return line(buildings, q, "ammo", "rangeIron", "rangeAmmo", "loadingAmmo")
			"energy":
				return line(buildings, q, "power", "rangeCrystal", "rangePower", "loadingPower")
			"ballistics":
				return info("rangeGun", q.gun, "gun")
			"electric":
				return info("rangeArc", q.arc, "arc")
			"salvo":
				return (
					info("rangeRail", q.rail, "rail")
					if buildings.has(q.mortar)
					else info("rangeMortar", q.mortar, "mortar")
				)
			"ready":
				return info("rangeReady")
			"armor", "types":
				return info(g.lesson)
			"detour":
				return info("rangeDetour")
			"last":
				return info("rangeLast")
			"complete":
				return info("rangeComplete")
	var b = buildings.get(p.gun, {})
	match g.lesson:
		"opening":
			if not b:
				return info("passGun", p.gun, "gun")
			return line(buildings, p, "ammo", "passIron", "passAmmo", "loadingAmmo")
		"supply", "shortage", "forged":
			return info(g.lesson)
		"estimate":
			return info("estimate", p.gun)
		"alloy":
			return line(buildings, p, "foundry", "passTitanium", "passFoundry", "loadingMetal")
		"upgrade":
			return info("refitting" if b.get("upgrade") else "upgrade", p.gun)
		"ready":
			return info("passReady")
		"scout":
			return info("passBeacon", p.beacon, "beacon")
		"located":
			return info(["located", "locatedOne", "locatedBoth"][mini(2, g.count("wall"))], g.nests[0].i)
		"gaps":
			return (
				info("passWallTwo", p.gapB, "wall")
				if buildings.has(p.gapA)
				else info("passWall", p.gapA, "wall")
			)
		"detour":
			return info("passDetour")
		"elite":
			var id := "specialize" if b.get("level") == D.data.tiers[0] else "elite"
			return info("refitting" if b.get("upgrade") else id, p.gun)
		"last":
			return info("passLast")
		"complete":
			return info("passComplete")
	return {}


static func pipe_issue(g, path, erase):
	var order := goal(g)
	if erase or order.get("tool") != "pipe":
		return "按当前指令完成部署"
	var a = order.from
	var b = order.to
	var ends := D.CORE if b == D.HOME else [b]
	if not ((path[0] == a and path[-1] in ends) or (path[-1] == a and path[0] in ends)):
		return "请连接高亮的两个接口"
	if b == D.HOME:
		b = D.cell(clampi(D.xs[a], -1, 1), clampi(D.zs[a], -1, 1))
	if path.size() != 1 + absi(D.xs[a] - D.xs[b]) + absi(D.zs[a] - D.zs[b]):
		return "请直接连接两个接口"
	return ""


static func change(g, order):
	if g.lesson == order:
		return
	g.lesson = order
	g.revision += 1
	g.publish("order", {"lesson": order})


static func advance(g):
	match g.lesson:
		"armor":
			change(g, "energy")
		"types":
			change(g, "salvo")
		"supply":
			change(g, "estimate")
		"shortage":
			g.credit("metal", materials())
			change(g, "alloy")
		"forged":
			change(g, "upgrade")
		"located":
			change(g, "detour" if g.count("wall") == 2 else "gaps")
		"ready", "detour", "last":
			g.start_wave()


static func check(g):
	# A grant can fill the bank before the lesson's first mine exists.
	if g.gm and g.lesson in ["opening", "munitions", "energy", "alloy"] and goal(g).get("tool"):
		return
	if g.mode == "range":
		if g.lesson == "munitions" and g.stock.ammo >= D.types.ammo.amount:
			change(g, "ballistics")
		if g.lesson == "energy" and g.stock.power >= D.types.power.amount:
			change(g, "electric")
		return
	if g.lesson == "opening" and g.stock.ammo >= D.types.ammo.amount:
		change(g, "supply")
	if g.lesson == "alloy" and g.smelting and g.stock.metal >= D.cost(g.guns[0]):
		change(g, "forged")


static func after_build(g):
	if g.mode == "range":
		var p = D.posts["range"]
		if g.lesson == "ballistics" and g.buildings.has(p.gun):
			change(g, "ready")
		if g.lesson == "electric" and g.buildings.has(p.arc):
			change(g, "detour")
		if g.lesson == "salvo" and g.buildings.has(p.rail):
			change(g, "last")
		return
	if g.lesson == "scout" and g.seen[g.nests[0].i]:
		change(g, "located")
	if g.lesson == "gaps" and g.count("wall") == 2:
		change(g, "detour")


static func after_wave(g):
	var orders = (
		["", "armor", "types", "complete"] if g.mode == "range" else ["", "scout", "elite", "complete"]
	)
	change(g, orders[g.wave])


static func remember(g):
	if not g.teaching or g.guide_pending:
		return
	var key := "%s:%d" % [g.lesson, g.wave]
	if g.guide_read == key:
		return
	if g.lesson == "battle":
		if g.mode == "academy" or g.sightings.has(["", "crawler", "brute", "swift"][g.wave]):
			g.guide_pending = key
	elif g.guns.size() > 0 and g.guns[0].get("upgrade"):
		g.guide_pending = key
	elif g.lesson in ["opening", "munitions", "energy", "alloy"] and not goal(g).get("tool"):
		g.guide_pending = key


static func needs_contact(g) -> bool:
	return (
		g.mode == "range"
		and g.wave == 1
		and g.sightings.has("crawler")
		and g.guide_read != "battle:1"
		and (g.lesson == "battle" or g.guide_pending == "battle:1")
	)
