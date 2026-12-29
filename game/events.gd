## Effects and audio see the same ordered events as the interface.
## Dismantling a row of walls produces a single total refund.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Lesson := preload("res://sim/lesson.gd")
const Read := preload("res://ui/readout.gd")
var last_hit := -3000
var last_battle := 0
var hints := {}
var hint_wave := -1


func consume(app):
	var m = app.model
	var g = m.game
	if not g.events:
		return
	var hud = app.hud
	Lesson.remember(g)
	var list = g.drain()
	app.world.add_effects(list)
	var refund := 0.0
	var sold := false
	var save_orders := false
	var losses := {}
	var sunk := {}
	var prize := ""
	# Earlier events in this frame can save the battle and claim its trophy.
	# Claim first so the notification survives a simultaneous wave clear.
	if g.trophy and m.profile.award(g.trophy):
		prize = D.types[g.trophy].name
		save_orders = true
	for e in list:
		app.sound.play(e)
		match e.kind:
			"sighting":
				if g.teaching and e.type != "brute":
					continue
				if not m.profile.contacts.has(e.type):
					m.profile.encounter(e.type, e.max)
					app.save_game()
				if g.teaching:
					m.watch = false
					app.refresh()
			"thaw":
				save_orders = true
			"destroyed":
				var report: Dictionary = sunk if e.get("sunk") else losses
				report[e.type] = report.get(e.type, 0) + 1
				save_orders = true
				if m.selected == e.i and not e.support:
					app.orders.cancel()
					app.refresh()
				if m.pipe_anchor == e.i:
					m.pipe_anchor = null
			"sell":
				sold = true
				refund += e.value
			"cargo":
				hud.notice("cargo", {"item": D.data.stock[e.key].name, "amount": Read.number(e.amount)})
			"demolish":
				hud.notice("demolish")
			"order":
				m.watch = false
				if not (m.underground and g.guide_pending):
					app.orders.cancel()
				app.save_game()
				app.refresh()
			"construction":
				hud.notice("construction", {"seconds": Read.number(e.duration)})
			"upgrade":
				if not g.guided and not e.get("batch"):
					var unit = (
						"核心基地"
						if e.i == D.HOME
						else D.types.get(g.buildings.get(e.i, {}).get("type"), {}).get("name", "设施")
					)
					hud.notice(
						"promoted" if e.get("automatic") else "upgraded", {"unit": unit, "level": e.level}
					)
				save_orders = true
			"specialize":
				hud.notice("specialize", {"skill": D.data.skills[e.id].name})
			"discover":
				if not g.teaching:
					hud.notice("vortex" if g.terrain[e.i] == "whirlpool" else "discover", {"dir": e.nest.dir, "code": e.nest.code, "wave": e.nest.start})
			"collect":
				hud.notice("collect", {"metal": Read.number(e.metal), "ammo": Read.number(e.ammo)})
			"warning":
				hud.notice("warning", {"wave": g.plan.wave, "seconds": e.seconds})
			"start":
				save_orders = true
				hud.dashboard.get_node("StatusBar").show_gains(m, e.gains)
				if e.get("reward"):
					hud.notice("early", {"amount": Read.number(e.reward)})
				if g.lesson == "battle":
					app.orders.cancel()
					app.refresh()
				else:
					hud.notice(("tide" if g.polar else "incoming") if g.guns else "undefended", {"wave": e.wave})
			"clear":
				m.speed = 1
				app.accumulator = 0.0
				if not g.teaching:
					hud.notice(
						"perfect" if e.clean else "clear", {"wave": e.wave, "amount": Read.number(e.reward)}
					)
				app.save_game()
				if not g.teaching and g.ended:
					app.dialog("result")
			"defeat":
				app.save_game()
				app.dialog("result")
			"hitCore":
				if last_battle != g.get_instance_id():
					last_battle = g.get_instance_id()
					hints.clear()
					hint_wave = -1
					last_hit = -3000
				var now := Time.get_ticks_msec()
				if now - last_hit > 2300:
					var hint := Read.breach(g, e) if not g.teaching else "hitCore"
					if hint != "hitCore" and g.wave != hint_wave and not hints.has(hint):
						hint_wave = g.wave
						hints[hint] = true
						hud.notice(hint)
					else:
						hud.notice("hitCore")
					last_hit = now
			"repair":
				hud.notice("repair")
	# Multiple jobs can finish in a single early launch. Persist their final state once.
	if save_orders:
		app.save_game()
	if sold:
		hud.notice("sell", {"amount": Read.number(refund)})
	if losses:
		hud.notice("destroyed", {"units": loss_summary(losses)})
	if sunk:
		hud.notice("sunk", {"units": loss_summary(sunk)})
	if prize:
		hud.notice("blueprint", {"unit": prize})


## Show one legible loss report even when a tremor hits a whole row.
static func loss_summary(losses: Dictionary) -> String:
	var names := PackedStringArray()
	var total := 0
	for kind in losses:
		var n: int = losses[kind]
		total += n
		var unit := "段" if kind == "wall" else "座"
		names.append(("%d %s" % [n, unit] if n > 1 else "") + D.types[kind].name)
	if names.size() > 3:
		var kinds := losses.keys()
		return "%s、%s等 %d 处设施" % [D.types[kinds[0]].name, D.types[kinds[1]].name, total]
	return "、".join(names)
