## A line has a stable identifier so the same order can still be read after
## a delivery, a wave or a save/load cycle. Targets refer to authored controls.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Lesson := preload("res://sim/lesson.gd")
const READING := {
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


static func previous(key):
	var part = key.split(":")
	var id = "passWave" + part[1] if part[0] == "battle" else READING[part[0]]
	var contact = id == "passWave4"
	var values = D.recipes.foundry if id == "loadingMetal" else {}
	var line := cue(id, "contacts" if contact else null, values, not contact)
	line.read_key = key
	return line


static func independent(m):
	var g = m.game
	if m.selected != null or m.panel or m.tool or m.underground:
		return {}
	if g.phase == "combat":
		return cue("passWave6") if g.elapsed < 5.0 else {}
	var wait = g.time - g.lesson_since
	if wait < 7.0:
		return cue("field")
	# Stop prompting as soon as the player reroutes the eastern attack.
	if wait < 20.0 or g.field[g.nests[1].i] > 5:
		return {}
	return cue("fieldHint" if wait < 40.0 else "fieldHelp")


static func pipeline(m, goal):
	if goal.plant != "ammo" and m.game.time - m.game.lesson_since < 10.0:
		return cue("forgePipe" if goal.plant == "foundry" else "powerPipe")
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
	return cue("upgradeButton", "upgrade", {"next": b.level + 1})


static func current(m) -> Dictionary:
	var g = m.game
	if not g.teaching:
		return {}
	if g.free_training:
		return independent(m)
	var goal := Lesson.goal(g)
	var b = g.buildings.get(D.posts.academy.gun)
	if m.underground and goal.get("tool") != "pipe":
		return cue("surface", "surface")
	var timed = (
		g.lesson == "battle"
		or (g.lesson in ["elite", "upgrade"] and b and b.get("upgrade"))
		or (not goal.get("tool") and g.lesson in Lesson.DELIVERIES)
	)
	if m.paused and (timed or g.lesson in Lesson.READY):
		return cue("resume", "pauseNote")
	if g.guide_pending:
		return previous(g.guide_pending)
	if timed:
		return {}
	match g.lesson:
		"complete":
			return cue(goal.script, null, {"richBonus": D.rules.richBonus}, true)
		"supply", "forged":
			return cue(goal.script, "stock-ammo" if g.lesson == "supply" else "stock-metal", {}, true)
		"upgrade", "elite":
			return refit(m, goal, b)
		"located":
			return cue(goal.script, goal.at, {"count": g.plan.count}, true)
		"armor":
			var armor: float = D.bugs.brute.physical
			var reduction := roundi(100.0 * armor / (armor + D.rules.resistK))
			return cue(goal.script, null, {"reduction": reduction}, true)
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
		{"unit": D.types[goal.tool].name, "ammo": D.rules.trainingAmmo}
	)
	line.title = goal.title
	return line
