## Translate pointer gestures and toolbar orders into validated simulation calls.
## The hover plan is only a preview. The simulation rechecks the current board
## when a press is released, including while the camera or enemies are moving.
extends RefCounted

const D := preload("res://sim/catalog.gd")
const Pipes := preload("res://sim/pipes.gd")
const Lesson := preload("res://sim/lesson.gd")
const Build := preload("res://sim/construction.gd")
const Weapons := preload("res://sim/weapons.gd")
const Read := preload("res://ui/readout.gd")

var app
var m
var w
var hud
var preview_key := []
var last_preview := -1000


func _init(host):
	app = host
	m = app.model
	w = app.world
	hud = app.hud


func cancel():
	if m.underground:
		exit_deck()
	if m.drag.has("wall_path"):
		m.drag = {}
	m.selected = null
	m.panel = ""
	m.tool = null
	m.preview = {}
	preview_key = []


func enter_deck(port = null):
	if m.game.guided and Lesson.goal(m.game).get("tool") != "pipe":
		return
	m.watch = false
	cancel()
	m.underground = true
	w.rig.layer_change(true, m.prefs.reduced)
	m.pipe_anchor = port
	m.erasing = false
	m.vertical = false
	m.drag = {}
	m.pointer = null
	m.hover = null


func exit_deck():
	m.underground = false
	w.rig.layer_change(false, m.prefs.reduced)
	m.drag = {}
	m.pipe_anchor = null
	m.pointer = null
	m.hover = null
	m.preview = {}
	preview_key = []


func cancel_pipe():
	m.drag = {}
	if m.pipe_anchor == null:
		exit_deck()
	else:
		m.pipe_anchor = null
	refresh_hover(true)


func edit_pipe(a, b):
	var g = m.game
	if a == null or b == null or not g.seen[a] or not g.seen[b]:
		app.warn("请在已探索区域选择管线端点")
		return
	if g.guided:
		var goal := Lesson.goal(g)
		if goal.get("tool") != "pipe":
			return
		if a == b and a != goal.from and a != goal.to and not (goal.to == D.HOME and a in D.CORE):
			app.warn("请先点选高亮的接口")
			return
	if a == b:
		m.pipe_anchor = null if m.pipe_anchor == a else a
		return
	var result = g.lay_pipe(Pipes.gesture(g, a, b, m.vertical, m.erasing), m.erasing)
	if result.error:
		app.warn(result.error)
		return
	var count = result.changes.size()
	if not count:
		m.pipe_anchor = null
		hud.notice("emptyRoute" if m.erasing else "existingRoute")
		return
	var station = g.buildings.get(b, {})
	var unserved = null
	for end in [g.buildings.get(a, {}), station]:
		if end.get("type") == "mine" and not end.routes:
			unserved = end
			break
	# Keep the processor selected for the outgoing half of a two-leg route.
	m.pipe_anchor = b if not m.erasing and station.get("fed") and not station.route else null
	if not m.erasing and unserved and (a in D.CORE or b in D.CORE):
		hud.notice("rawRoute", {"plant": D.types[D.data.processors[unserved.output]].name})
	elif not g.guided or m.erasing:
		if m.pipe_anchor != null:
			hud.notice("feedRoute")
		else:
			hud.notice(
				"pipeRemoved" if m.erasing else "pipeBuilt",
				{"length": count, "amount": Read.number(absf(result.price))}
			)
	app.save_game()
	app.consume()


func set_tool(key):
	var g = m.game
	if g.guide_pending:
		return
	if key == "pipe":
		app.command("pipeLayer")
		return
	if key == "sell" and g.guided:
		return
	if key in D.types and not g.equipped(key):
		app.warn("本次作战未携带" + D.types[key].name)
		return
	if g.guided:
		var goal := Lesson.goal(g)
		if key != goal.get("tool"):
			app.warn("请按指引操作　·　" + goal.title)
			return
	m.watch = false
	var previous = m.tool
	cancel()
	if previous != key:
		if key == "pulse":
			var issue := Weapons.strike_issue(g)
			if issue:
				app.warn(issue)
				return
		m.tool = key


func select(i):
	cancel()
	m.selected = i


func activate_wave():
	if m.paused:
		app.warn("请先继续游戏")
		return
	if m.game.guided or not m.game.start_wave():
		return
	m.paused = false
	app.accumulator = 0
	if not m.underground:
		cancel()
	# The start event persists the final state, including any completed refits.


func placed(i, type, keep := false):
	var error = m.game.build(i, type)
	if error:
		app.warn(error)
		return false
	if (not keep or m.game.guided) and type != "wall":
		cancel()
	if not m.game.guided:
		if type == "beacon":
			hud.notice("beacon")
		if type == "depot":
			select(i)
	app.consume()
	app.save_game()
	return true


func complete(error: String, close := false):
	if error:
		app.warn(error)
		return false
	if close:
		cancel()
	app.consume()
	app.save_game()
	return true


func select_tile(i, keep := false):
	var g = m.game
	var tool = m.tool
	if i == null:
		cancel()
	elif tool == "pulse":
		if m.paused:
			app.warn("恢复战斗后可发射")
		else:
			complete(Weapons.strike(g, i), true)
	elif tool == "sell":
		complete(g.sell(i))
	elif tool:
		placed(i, tool, keep)
	elif not g.seen[i]:
		cancel()
		hud.notice("fog")
	elif g.guided and not Lesson.can_select(g, i):
		if m.selected != null:
			cancel()
	elif Build.collect(g, i):
		cancel()
		app.consume()
		app.save_game()
	else:
		if i in D.CORE:
			i = D.HOME
		if i == m.selected:
			cancel()
		else:
			select(i if g.buildings.has(i) or g.terrain[i] or i == D.HOME else null)


func pick(point: Vector2):
	var g = m.game
	var focus = hud.map_focus
	if g.guided and not m.watch and focus and focus.box.has_point(point):
		return focus.target
	if m.underground:
		return w.rig.pipe_at(point, g)
	var i = w.rig.tile_at(point)
	if m.tool and m.tool not in ["mine", "sell"]:
		return i
	if m.tool == "mine" and i != null and g.terrain[i] in D.ORE and g.seen[i] and not g.buildings.has(i):
		return i
	if m.drag.get("line") and m.tool == "sell" and g.buildings.get(i, {}).get("type") == "wall":
		return i
	var surface = w.surface_at(point)
	return i if surface == null else surface


func refresh_hover(force := false):
	var g = m.game
	var tool = m.tool
	var i = null
	if m.pointer != null and not m.modal and not m.watch and not app.controls.camera_drag and not m.in_menu:
		i = pick(m.pointer.pos)
	if m.underground:
		m.hover = i
		var a = m.anchor
		m.preview = (
			Pipes.plan(g, Pipes.gesture(g, a, i, m.vertical, m.erasing), m.erasing)
			if a != null and i != null and i != a
			else {}
		)
		return
	var path = m.drag.get("wall_path")
	var affordable = (
		floori(g.stock.metal / D.types.wall.cost)
		if path != null
		else (tool in D.types and D.types[tool].cost <= g.stock.metal)
	)
	var key = [i, tool, g.revision, affordable, path.size() if path != null else -1]
	var now := Time.get_ticks_msec()
	if not force and preview_key == key and (not tool or g.phase != "combat" or now - last_preview < 130):
		return
	preview_key = key
	last_preview = now
	m.hover = i
	m.preview = {}
	if not tool or (i == null and path == null):
		return
	if tool == "sell":
		if not g.buildings.has(i):
			m.preview = {"error": "请选择可拆除的建筑"}
	elif tool == "pulse":
		if not g.seen[i]:
			m.preview = {"error": "目标位于战争迷雾中"}
	else:
		var check = Build.wall_plan(g, path) if path != null else g.preview(i, tool)
		if check.has("field"):
			check.routes = g.routes(check.field)
			if not check.has("detour"):
				check.detour = Build.detour(g, check.field)
		m.preview = check


func draw_wall(a, b):
	if a == null or b == null or a == b:
		return
	var x := D.xs[a]
	var z := D.zs[a]
	var dx := D.xs[b] - x
	var dz := D.zs[b] - z
	var steps := absi(dx) + absi(dz)
	for k in range(1, steps + 1):
		var q := D.js_round(k * absi(dx) / float(steps))
		if absi(x - D.xs[a]) < q:
			x += signi(dx)
		else:
			z += signi(dz)
		var i := D.cell(x, z)
		if m.tool == "sell":
			if m.game.buildings.get(i, {}).get("type") == "wall":
				m.game.sell(i)
		elif m.drag.has("wall_path") and i not in m.drag.wall_path:
			m.drag.wall_path.append(i)


func finish_wall(path):
	var plan := Build.lay_walls(m.game, path)
	if not plan.filled and plan.reason:
		app.warn(plan.reason)
	elif not m.game.guided:
		if plan.skipped:
			hud.notice("skipped", {"count": plan.skipped.size(), "reason": plan.reason})
		elif plan.detour and not m.game.teaching:
			hud.notice("detour", {"steps": plan.detour})
	app.consume()
	app.save_game()
