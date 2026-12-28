## Training reacts to actual orders, deliveries, refits and enemy sightings.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const MERGED_SINCE := 12
const READY := ["ready", "detour", "supply", "counter", "types", "field"]
const STEPS := [
	["opening", "ready"],
	["scout", "located", "gaps", "detour"],
	["munitions", "supply"],
	["alloy", "forged", "upgrade", "elite", "counter"],
	["armor", "energy", "electric", "types"],
	["front", "field"],
	["review", "complete"]
]
const DELIVERIES := {"munitions": "ammo", "alloy": "foundry", "energy": "power"}


static func line_price(plant):
	var p = D.posts.academy
	var ore = p[D.recipes[plant].input]
	var target = p[plant]
	var forward = absi(D.xs[ore] - D.xs[target]) + absi(D.zs[ore] - D.zs[target])
	var back = maxi(0, absi(D.xs[target]) - 1) + maxi(0, absi(D.zs[target]) - 1)
	return (forward + back) * D.rules.pipePrice


static func intake():
	return D.types.gun.cost + D.types.beacon.cost + D.types.wall.cost * 2


static func reward(wave, metal := 0.0):
	match wave:
		2:
			return D.types.mine.cost + D.types.ammo.cost + line_price("ammo")
		3:
			# Salvaged parts cover most of the first two upgrades. The first
			# delivery still matters without making the player wait for nine.
			var gun := {"type": "gun", "level": 1}
			var refits = D.cost(gun) + D.cost(gun, 2)
			var salvage = maxf(0, refits - metal - D.recipes.foundry.amount)
			return D.types.mine.cost + line_price("foundry") + salvage
		4:
			return D.types.mine.cost + D.types.power.cost + line_price("power") + D.types.arc.cost
	return 0


static func can_refit(g, i):
	return can_select(g, i) and g.buildings[i].level < D.data.tiers[0]


static func can_select(g, i):
	return i == D.posts.academy.gun and g.lesson in ["upgrade", "elite"]


static func can_start(g) -> bool:
	return g.wave < READY.size() and g.lesson == READY[g.wave] and not g.guide_pending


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
	match g.lesson:
		"opening":
			return info("passGun", p.gun, "gun")
		"ready":
			return info("passReady")
		"scout":
			return info("passBeacon", p.beacon, "beacon")
		"located":
			return info("located", g.nests[0].i)
		"gaps":
			if buildings.has(p.gapA):
				return info("passWallTwo", p.gapB, "wall")
			return info("passWallTwo" if buildings.has(p.gapB) else "passWall", p.gapA, "wall")
		"detour":
			return info("passDetour")
		"munitions":
			return line(buildings, p, "ammo", "passIron", "passAmmo", "loadingAmmo")
		"alloy":
			return line(buildings, p, "foundry", "passTitanium", "", "loadingMetal")
		"upgrade", "elite":
			var b = buildings[p.gun]
			var id = "specialize" if b.level == D.data.tiers[0] else g.lesson
			return info("refitting" if b.get("upgrade") else id, p.gun)
		"energy":
			return line(buildings, p, "power", "passCrystal", "passPower", "loadingPower")
		"electric":
			return info("passArc", p.arc, "arc")
		"battle":
			return info("passWave" + str(g.wave))
		"complete":
			return info("passComplete")
		_:
			return info(g.lesson)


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
	g.lesson_since = g.time
	g.revision += 1
	g.publish("order", {"lesson": order})


static func advance(g):
	match g.lesson:
		"located":
			change(g, "gaps")
		"forged":
			change(g, "upgrade")
		"armor":
			change(g, "energy")
		"front":
			change(g, "field")
			# A retry must restore the player's options, including unspent alloy.
			g.checkpoint = g.save(false)
		_:
			if can_start(g):
				g.start_wave()


static func check(g):
	if not DELIVERIES.has(g.lesson):
		return
	var plant = DELIVERIES[g.lesson]
	var machine = g.buildings.get(D.posts.academy[plant])
	if not machine or not machine.fed or not machine.route:
		return
	# Raw material sent or a batch still travelling does not count as delivery.
	if not g.gm and machine.done <= g.transit[machine.output]:
		return
	match g.lesson:
		"munitions":
			change(g, "supply")
		"energy":
			change(g, "electric")
		"alloy":
			var gun = g.buildings[D.posts.academy.gun]
			if g.stock.metal >= D.cost(gun) + D.cost(gun, 2):
				change(g, "forged")


static func after_build(g):
	g.lesson_since = g.time
	var p = D.posts.academy
	if g.lesson == "opening" and g.buildings.has(p.gun):
		change(g, "ready")
	elif g.lesson == "scout" and g.seen[g.nests[0].i]:
		change(g, "located")
	elif g.lesson == "gaps" and g.buildings.has(p.gapA) and g.buildings.has(p.gapB):
		change(g, "detour")
	elif g.lesson == "electric" and g.buildings.has(p.arc):
		change(g, "types")


static func after_wave(g):
	if g.wave == 5:
		g.open_flank()
		g.update_world(true)
	if g.wave == READY.size():
		change(g, "review" if g.checkpoint and g.lost > g.checkpoint.lost else "complete")
	else:
		change(g, STEPS[g.wave][0])


static func remember(g):
	if not g.guided or g.guide_pending:
		return
	var key := "%s:%d" % [g.lesson, g.wave]
	if g.guide_read == key:
		return
	if g.lesson == "battle":
		if g.wave != 4 or g.sightings.has("brute"):
			g.guide_pending = key
	elif g.lesson in ["upgrade", "elite"] and g.buildings[D.posts.academy.gun].get("upgrade"):
		g.guide_pending = key
	elif g.lesson in DELIVERIES and not goal(g).get("tool"):
		g.guide_pending = key


static func needs_contact(g) -> bool:
	return g.teaching and g.sightings.has("brute") and (
		g.guide_pending == "battle:4" or (g.lesson == "battle" and g.wave == 4 and g.guide_read != "battle:4")
	)
