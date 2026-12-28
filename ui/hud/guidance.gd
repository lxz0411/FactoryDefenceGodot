## A line has a stable identifier so the same order can still be read after
## a delivery, a wave or a save/load cycle. Targets refer to authored controls.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Lesson := preload("res://sim/lesson.gd")
const READING := {
	"opening": "loadingAmmo",
	"munitions": "loadingAmmo",
	"energy": "loadingPower",
	"alloy": "loadingMetal",
	"upgrade": "refitting",
	"elite": "refitting"
}


static func cue(id, target = null, values := {}, advance := false) -> Dictionary:
	var message = D.data.tutorial[id]
	return {
		"id": id,
		"target": target,
		"caption": message.caption.format(values),
		"text": message.text.format(values),
		"advance": advance,
		"alert": message.alert,
		"title": message.title.format(values)
	}


static func previous(g, key, b):
	var part = key.split(":")
	var id = (
		(("rangeWave" if g.mode == "range" else "passWave") + part[1])
		if part[0] == "battle"
		else READING[part[0]]
	)
	var contact = id == "rangeWave1"
	var values := {}
	if id == "loadingMetal":
		values = D.recipes.foundry.merged({"cost": D.cost(b)})
	var line := cue(id, "contacts" if contact else null, values, not contact)
	line.read_key = key
	return line


static func pipeline(m, goal):
	var recipe = D.recipes[goal.plant]
	var values = {
		"ore": D.data.stock[recipe.input].name,
		"plant": D.types[goal.plant].name,
		"item": D.data.stock[recipe.output].name
	}
	if not m.underground:
		return cue("pipe", "card-pipe", values)
	if m.anchor == null:
		return cue(goal.script, goal.from, values)
	if m.anchor == goal.from:
		return cue("returnEnd" if goal.to == D.HOME else "feedEnd", goal.to, values)
	return cue("reverse", goal.from)


static func refit(m, goal, b):
	var reached = b.level == D.data.tiers[0]
	if m.selected != D.posts.academy.gun:
		return cue("reselect" if reached else goal.script, D.posts.academy.gun, {"tier": D.data.tiers[0]})
	if reached:
		return cue(
			"specialize",
			"skillOptions",
			{"burst": D.data.skills.burst.name, "pierce": D.data.skills.pierce.name}
		)
	return cue("price" if goal.script == "estimate" else "upgradeButton", "upgrade", {"next": b.level + 1})


static func current(m) -> Dictionary:
	var g = m.game
	if not g.teaching:
		return {}
	var goal := Lesson.goal(g)
	var b = g.guns[0] if g.guns else null
	if m.underground and goal.get("tool") != "pipe":
		return cue("surface", "surface")
	var timed = (
		g.lesson == "battle"
		or (b and b.get("upgrade"))
		or (not goal.get("tool") and g.lesson in ["opening", "munitions", "energy", "alloy"])
	)
	if m.paused and (timed or g.lesson in ["ready", "detour", "last"]):
		return cue("resume", "pauseNote")
	if g.guide_pending:
		return previous(g, g.guide_pending, b)
	if timed:
		return {}
	match g.lesson:
		"supply", "forged":
			return cue(goal.script, "stock-ammo" if g.lesson == "supply" else "stock-metal", {}, true)
		"shortage":
			return cue(goal.script, "stock-metal", {"cost": D.cost(b), "stock": g.stock.metal}, true)
		"estimate", "upgrade", "elite":
			return refit(m, goal, b)
		"located":
			return cue(goal.script, goal.at, {"count": g.plan.count}, true)
		"detour":
			return cue(
				goal.script, null, {"direct": absi(g.nests[0].z) - 1, "detour": g.field[g.nests[0].i]}, true
			)
	if not goal.get("tool"):
		return cue(goal.script, null, {}, true)
	if m.prefs.dockHidden and m.tool != goal.tool and not m.underground:
		return cue("expand", "dockToggle")
	if goal.tool == "pipe":
		return pipeline(m, goal)
	var placing = m.tool == goal.tool
	var line := cue(
		goal.script + "Place" if placing else goal.script,
		goal.at if placing else "card-" + goal.tool,
		{"unit": D.types[goal.tool].name}
	)
	line.title = goal.title
	return line
