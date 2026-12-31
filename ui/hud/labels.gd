## Only variable, world-anchored labels are pooled. Each is an instance of
## one of the editable scene templates in scenes/hud/markers.
extends "res://ui/control_panel.gd"
const REFIT := preload("res://scenes/hud/markers/refit.tscn")
const PLATE := preload("res://scenes/hud/markers/nameplate.tscn")
const Health := preload("res://ui/hud/health.gd")
const Kind = Health.Kind
const GAUGE := preload("res://scenes/hud/markers/health.tscn")
const SIGNAL_SCENE := preload("res://scenes/hud/markers/status.tscn")
const SHORTAGE := preload("res://assets/hud/badges/shortage.svg")
const HEIGHTS := {
	"repair": 1.02,
	"wall": 0.54,
	"mine": 1.06,
	"ammo": 1.25,
	"foundry": 1.26,
	"power": 1.16,
	"beacon": 1.38,
	"gun": 0.94,
	"mortar": 1.12,
	"arc": 1.34,
	"rail": 1.2,
	"cryo": 1.24,
	"depot": 0.9,
	"cache": 0.83
}
var occupied := []
var first_seen := {}
var previous
var plate_count := 0
var refit_count := 0
var bar_count := 0
var signal_count := 0
var rig
var top := 100.0
var pixel := 1.0


func _pool(parent, index: int, scene: PackedScene):
	if parent.get_child_count() == index:
		var item = scene.instantiate()
		parent.add_child(item)
		if scene == SIGNAL_SCENE:
			item.get_node("Select").pressed.connect(_activate.bind(item))
	var record = parent.get_child(index)
	record.show()
	return record


func _activate(marker):
	if marker.visible:
		action.emit(marker.get_meta("order"))


func _retire(parent, count: int):
	for j in range(count, parent.get_child_count()):
		if not parent.get_child(j).visible:
			break
		parent.get_child(j).hide()


static func altitude(b) -> float:
	var h: float = HEIGHTS.get(b.type, 1) + b.get("skills", []).size() * 0.066
	return h + (0.47 if D.standing(b.get("wall")) else 0.0)


func _signal(b, m):
	var g = m.game
	if not g.seen[b.i] or b.type == "wall" or not rig.on_screen(D.xs[b.i], D.zs[b.i], 1):
		return
	if g.teaching and g.wave < 3 and b.type == "foundry":
		return
	var names := Read.signals_for(g, b)
	if not names:
		return
	var full = names[0] == "full"
	var cell: float = rig.pixels
	var rise := cell * sin(rig.pitch)
	var n := clampf(0.29 * cell, 13, 19) if full else clampf(32 * sqrt(rig.zoom), 20, 36)
	var has_shortage := names.has("ammo") or names.has("power")
	if has_shortage and names.size() == 1:
		# At minimum zoom a phone can show less than 20 logical pixels per cell.
		n = minf(n, maxf(15.0, floorf(cell) - 1))
	var point: Vector2 = rig.project(D.pos(b.i, altitude(b)))
	point.x += 0.37 * cell if full else 0
	point.y -= 0.35 * rise + 2 if full else minf(27, 0.26 * rise) + n * 0.5 + 4
	if point.x < 0 or point.x > size.x or point.y < n * 0.5 or point.y > size.y + n * 0.5:
		return
	var step := ceilf(n) if has_shortage else n * 0.83
	var width := names.size() * step
	var bounds := Vector2(width, n + (0 if full else 10))
	occupied.append(Rect2(point - bounds * 0.5, bounds))
	for j in names.size():
		var item = _pool($Indicators, signal_count, SIGNAL_SCENE)
		signal_count += 1
		var key = names[j]
		var clickable = key in ["treasure", "choice"]
		item.size = Vector2.ONE * n
		item.position = (
			(point + Vector2((j - (names.size() - 1) * 0.5) * step, 0) - item.size * 0.5).round()
		)
		var button = item.get_node("Select")
		button.visible = clickable
		button.disabled = true if m.tool or m.underground or g.ended else false
		item.set_meta("order", ("cache/" if key == "treasure" else "choice/") + str(b.i))
		button.set_meta("hint", "treasure" if key == "treasure" else "choice")
		if item.get_meta("symbol", "") != key:
			var missing: bool = key in ["ammo", "power"]
			var stock = item.get_node("Stock")
			stock.visible = missing
			stock.texture = Read.stock(key) if missing else null
			item.get_node("Icon").texture = (
				SHORTAGE if missing else load("res://assets/hud/badges/" + key + ".svg")
			)
			item.set_meta("symbol", key)
		var floating: bool = key != "full" and not m.prefs.reduced
		if not item.has_meta("floating") or item.get_meta("floating") != floating:
			var amplitude := 5.0 if floating else 0.0
			item.get_node("Icon").set_instance_shader_parameter("amplitude", amplitude)
			item.get_node("Stock").set_instance_shader_parameter("amplitude", amplitude)
			item.set_meta("floating", floating)


func _place_label(point: Vector2, base: float, half: float, priority := false) -> Rect2:
	var x := clampf(point.x, half + 3, size.x - half - 3)
	var y: float = base
	var height := 17.0 if priority else 24.0
	for j in 7 if priority else 3:
		var bumped := false
		for other in occupied:
			if other.grow(3).intersects(Rect2(x - half, y - height - 2, half * 2, height + 2)):
				# Keep a construction timer near its roof when only the corner
				# of a larger readout (such as core HP) is in its way.
				if priority:
					var beside: float = (
						other.position.x - half - 5 if x < other.get_center().x else other.end.x + half + 5
					)
					if absf(beside - point.x) < half - 5 and beside >= half and beside <= size.x - half:
						x = beside
						bumped = true
						break
				y = other.position.y - 5
				bumped = true
				break
		if not bumped:
			break
	if y < top or base - y > (135 if priority else 74) or y > size.y:
		return Rect2()
	var rect := Rect2(x - half, y - height, half * 2, height)
	occupied.append(rect)
	return rect


func _refit(b):
	if not rig.on_screen(D.xs[b.i], D.zs[b.i], 1):
		return
	var point: Vector2 = rig.project(D.pos(b.i, altitude(b)))
	if point.x < 0 or point.x > size.x:
		return
	var queued: int = b.get("upgradeQueue", []).size()
	var half := 44.0 if queued else 33.0
	var rect := _place_label(point, point.y - 18.0, half, true)
	if not rect.has_area():
		return
	var marker = _pool($Refits, refit_count, REFIT)
	refit_count += 1
	marker.position = rect.position.round()
	marker.size = rect.size
	marker.get_node("Time").text = Read.countdown(b.upgrade)
	marker.get_node("Time").offset_right = -23 if queued else 0
	marker.get_node("Queued").visible = queued > 0
	marker.get_node("Queued").text = "+%d" % queued
	marker.get_node("Track/Fill").scale.x = Read.time_left(b.upgrade)
	marker.get_node("Pointer").position.x = clampf(point.x - rect.position.x, 6, rect.size.x - 6)


func _pin(i, height: float, title: String, paint: String, warn := false):
	if not rig.on_screen(D.xs[i], D.zs[i], 1):
		return
	var point: Vector2 = rig.project(D.pos(i, height))
	if point.x < 0 or point.x > size.x:
		return
	var half := 16 + title.length() * 6.5
	var base: float = point.y - 13 - maxf(0, 0.61 - height * rig.up.y) * rig.pixels
	var rect := _place_label(point, base, half)
	if not rect.has_area():
		return
	var x := rect.get_center().x
	var y := rect.end.y
	var node = _pool($Names, plate_count, PLATE)
	plate_count += 1
	node.position = rect.position.round()
	node.size = rect.size
	node.get_node("Title").text = title
	if node.get_meta("hue", "") != paint:
		node.get_node("Body").color = Color("28161eea" if warn else "061521e0")
		node.get_node("Edge").color = Color(paint)
		ink(node.get_node("Point"), paint)
		node.get_node("Lead").color = Color(Color(paint), 0.68)
		node.set_meta("hue", paint)
	node.get_node("Lead").position.x = half + clampf(point.x - x, 8 - half, half - 8)
	node.get_node("Lead").size.y = minf(42, base - y + 9)


func _bar(p: Vector3, ratio: float, kind: int, paint := Color.WHITE, marks := 0):
	var pt: Vector2 = rig.project(p)
	pt.y -= 8 if kind == Kind.STRUCTURE else 4
	if pt.y < 93 or pt.y > size.y or pt.x < 0 or pt.x > size.x:
		return
	var node = _pool($Gauges, bar_count, GAUGE)
	bar_count += 1
	node.update_health(kind, ratio, pixel, paint, marks)
	node.position = (pt - Vector2(node.size.x * 0.5, node.size.y)).round()


func _core(g, m):
	var point: Vector2 = rig.project(Vector3(0, 3.54, 0))
	point.y -= 9 + maxf(0, 1.84 - 3.54 * rig.up.y) * rig.pixels
	var show_core = (
		not g.teaching
		and rig.zoom >= 0.71
		and not m.tool
		and m.selected != D.HOME
		and size.x >= 795
		and not m.underground
	)
	$Core.visible = (
		show_core
		and (g.wave or size.y >= 699)
		and point.x >= 0
		and point.x <= size.x
		and point.y >= 91
		and point.y <= size.y
	)
	if $Core.visible:
		$Core.position = Vector2(clampf(point.x, 102, size.x - 102) - 100, point.y - 42).round()
		$Core/Health.text = "%d / %d" % [g.hp, D.rules.coreHP]
		$Core/Level.text = "Lv.%d" % g.core_level
		$Core/Meter.material.set_shader_parameter("ratio", g.hp / float(D.rules.coreHP))
		occupied.append($Core.get_rect().grow(3))


func _ports(g, m, cue):
	for b in g.plants:
		if (
			g.guided
			or not g.seen[b.i]
			or b.get("upgrade")
			or is_same(cue.get("target"), b.i)
		):
			continue
		var active = b.i == m.pipe_anchor or b.i == m.hover
		if not active and rig.zoom < 0.58:
			continue
		var mine = b.type == "mine"
		var title = g.ore_name(b.i) + "机" if mine else D.types[b.type].name
		var ok = b.linked if mine else (b.route and b.fed)
		var state = "已接通"
		if b.off:
			state = "停机"
		elif not ok:
			state = ("已供料" if b.route else "待接厂") if mine else ("待供料" if b.route else "待回传")
		var hue = "7dffbf" if ok or (mine and b.route) else "ffca80"
		_pin(
			b.i,
			1.27,
			title + (" · " + state if active else ""),
			"9cb7c9" if b.off else hue
		)
	if not g.teaching and not is_same(cue.get("target"), D.HOME):
		_pin(D.HOME, 3.23, "核心基地", "83efff")


func refresh(m, w, cue, panel := Rect2()):
	var g = m.game
	rig = w.rig
	pixel = get_viewport_rect().size.x / maxi(1, get_window().size.x)
	if previous != g:
		first_seen.clear()
		previous = g
	top = 161 if size.x < 795 else 102
	occupied.clear()
	# Keep the whole countdown, including its queued-level suffix, clear of
	# the expanded skill panel. Both layers share the dashboard coordinate space.
	if panel.has_area():
		occupied.append(panel)
	plate_count = 0
	refit_count = 0
	signal_count = 0
	bar_count = 0
	_core(g, m)
	for b in g.buildings.values():
		_signal(b, m)
	if not m.underground:
		for source in w.surface.sources:
			if source.type == "cache":
				_signal(source, m)
	var selected = g.buildings.get(m.selected)
	if selected and D.standing(selected) and selected.get("upgrade") and g.seen[selected.i]:
		_refit(selected)
	for b in g.buildings.values():
		if b.i != m.selected and D.standing(b) and b.get("upgrade") and g.seen[b.i]:
			_refit(b)
	if m.underground:
		_ports(g, m, cue)
	else:
		if g.polar and g.melt_at != INF:
			for i in g.ice:
				if g.ice[i] > g.time and g.seen[i] and g.buildings.has(i):
					var label := "融冰 %d 秒" % ceili(g.ice[i] - g.time)
					_pin(i, altitude(g.buildings[i]) + .28, label, "ff9259", true)
		if rig.zoom > 0.64:
			for src in w.surface.sources:
				var i = src.i
				if i == m.selected or is_same(i, cue.get("target")):
					continue
				if src.type in ["nest", "whirlpool"]:
					for nest in g.nests:
						if nest.i == i:
							if src.type == "whirlpool":
								_pin(i, .56, "海兽巢穴 " + nest.code, "ff806e", true)
							else:
								_pin(i, 1.47, "虫巢 " + nest.code, "ff6346", true)
				if (
					src.type in D.ORE
					and (m.tool == "mine" or (m.prefs.labels and not m.tool and g.phase != "combat"))
				):
					var ore = D.data.ores[src.type]
					_pin(i, 1.21 if src.type == "iron" else 1.514, g.ore_name(i), ore.color)
		for b in g.buildings.values():
			var part = b if b.hp < b.maxHp else b.get("wall")
			if part and part.hp < part.maxHp and g.seen[b.i] and rig.on_screen(D.xs[b.i], D.zs[b.i]):
				var fraction: float = part.hp / float(part.maxHp)
				var hue := "ff735a" if fraction < 0.3 else ("ffcd58" if fraction < 0.6 else "64ffb5")
				_bar(D.pos(b.i, altitude(b)), fraction, Kind.STRUCTURE, Color(hue))
	for e in g.enemies:
		if not g.visible(e) or not rig.on_screen(e.x, e.z):
			continue
		# No target-style overlays on the swimming silhouettes.
		if g.submerged(e) and e.type != "leviathan":
			continue
		var elite := D.elite(e.type)
		var boss := D.boss(e.type)
		var marks := Health.status_bits(e)
		if not g.teaching and e.hp >= e.max and not elite and not boss and not marks:
			if not first_seen.has(e.id):
				first_seen[e.id] = g.time
			if g.time - first_seen[e.id] > 1:
				continue
		var h: float = (0.79 if boss else 0.536) * D.bugs[e.type].size
		if e.type == "leviathan":
			h = (1.01 if g.submerged(e) else 1.34) * D.bugs[e.type].size
		var kind := Kind.BOSS if boss else (Kind.ELITE if elite else Kind.ORDINARY)
		_bar(Vector3(e.x, h, e.z), e.hp / float(e.max), kind, Color.WHITE, marks)
	if g.phase != "combat":
		first_seen.clear()
	_retire($Names, plate_count)
	_retire($Refits, refit_count)
	_retire($Gauges, bar_count)
	_retire($Indicators, signal_count)
