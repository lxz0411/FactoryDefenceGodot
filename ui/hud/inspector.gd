## Persistent detail panels. Only the selected readout is visible. Their
## shared header and command tray stay fixed while the data scrolls.
extends "res://ui/hud/inspection/panel.gd"

# Reserve enough vertical space for the longer choice cards. The panel
# grows upward from a common action row instead of moving actions with it.
const TOWER_HEIGHT := 471.0
const Build := preload("res://sim/construction.gd")
const Lesson := preload("res://sim/lesson.gd")
const ALERTS := ["off", "full", "unassigned", "unlinked", "return", "waiting", "starved", "empty"]
@onready var header = $Panel/Header
@onready var body = $Panel/Scroll/Padding/Contents
@onready var footer = $Panel/Footer
@onready var upgrade = $Panel/Footer/Upgrade
@onready var enqueue = $Panel/Footer/Continue
@onready var progress = $Panel/Footer/Work
var mode := ""
var choosing := false
var teaching := false
var previous := []
var max_height := 425.0
var foot_height := 0.0
var tower_tray := false
var panel_top := 0.0
var compact := false
var preview_level := 0
var preview_phase := 0.0
var saved_scroll := 0
@onready var preview_frames := body.find_children("Frame", "Panel", true, false)


func _ready():
	$Panel/Scroll/Padding.minimum_size_changed.connect(_fit)
	var bar = $Panel/Scroll.get_v_scroll_bar()
	bar.add_theme_stylebox_override("scroll", preload("res://ui/theme/scroll_track.tres"))
	bar.add_theme_stylebox_override("grabber", preload("res://ui/theme/scroll_thumb.tres"))
	bar.add_theme_stylebox_override("grabber_highlight", preload("res://ui/theme/scroll_thumb.tres"))
	bar.add_theme_stylebox_override("grabber_pressed", preload("res://ui/theme/scroll_thumb.tres"))


func target_control(id: String):
	return upgrade if id == "upgrade" else body.get_node("Battery/Options")


func box() -> Rect2:
	return $Panel.get_global_rect()


func arrange(screen: Vector2, dock_y: float, nav: float):
	if not visible:
		return
	var small := screen.x < 1210
	var portrait := screen.x < 795
	compact = screen.x < 1162 or screen.y < 784
	var machine := mode in ["core", "unit"]
	var width := 356.0 if tower_tray or choosing else (319.0 if machine else 302.0)
	if portrait:
		width = minf(324.0, screen.x - 28)
	var y := nav + (13 if teaching else (9 if compact else 187))
	var side := 14 if small else 27
	var limit := dock_y - 19 if machine else dock_y - 24
	if compact or teaching:
		limit = dock_y - 9
	# The dock handle sits in the middle, clear of the side panel.
	max_height = maxf(204, limit - y)
	$Panel.size.x = width
	panel_top = y
	$Panel.position.x = screen.x - width - side
	_fit()


func _fit():
	if not visible or not is_node_ready():
		return
	var height: float = $Panel/Scroll/Padding.get_combined_minimum_size().y
	var limit := minf(max_height, TOWER_HEIGHT) if tower_tray else max_height
	var total := minf(limit, height + 48 + foot_height)
	# Revealing stats above pending choices, or compacting a short readout,
	# must not move the command tray under the pointer.
	if preview_level:
		total = minf(limit, $Panel.size.y)
	$Panel.size.y = maxf(48 + foot_height + 44, total)
	$Panel.position.y = panel_top + (maxf(0., limit - $Panel.size.y) if tower_tray else 0.)
	$Panel/Scroll.offset_bottom = -foot_height
	footer.offset_top = -foot_height
	footer.visible = foot_height > 0


func _header(title: String, icon: Texture2D, subtitle := "", color := "70eaff", site := false):
	header.get_node("Icon").texture = icon
	header.get_node("Icon").position = Vector2(8, 4) if site else Vector2(14, 14)
	header.get_node("Icon").size = Vector2(50, 39) if site else Vector2(19, 19)
	header.get_node("Icon").self_modulate = Color.WHITE if site else Color(color)
	header.get_node("Title").text = title
	header.get_node("Title").position.x = 66 if site else 43
	header.get_node("Subtitle").text = subtitle
	header.get_node("Subtitle").offset_left = (66 if site else 43) + 20 * title.length() + 8
	ink(header.get_node("Subtitle"), color)
	header.get_node("Tint").color = Color(color, 0.68)
	header.get_node("Plate").color = Color("0a1b2a").lerp(Color(color), 0.08)


func _core(g):
	_header("核心基地", Read.icon("shield"), "LV. " + str(g.core_level))
	body.get_node("Reactor").refresh(g, preview_level, $Panel/Scroll.size.y)
	if not g.guided:
		_upgrade(g.core_level, g.core_cost, g.stock.metal >= g.core_cost, 0.0, g.matrices)
	var repair = footer.get_node("Repair")
	if g.hp < D.rules.coreHP or g.repair_cd > 0:
		repair.show()
		repair.position.y = 61 if upgrade.visible else 11
		repair.disabled = g.repair_cd > 0
		repair.text = (
			"维修冷却 %d 秒" % ceili(g.repair_cd) if repair.disabled else "修复 %d 耐久" % D.rules.repairAmount
		)
		repair.get_node("Meter").scale.x = clampf(1 - g.repair_cd / D.rules.repairCooldown, 0, 1)
		repair.get_node("Cost").text = str(g.repair_cost)
		price_ink(repair.get_node("Cost"), g.stock.metal >= g.repair_cost)
	foot_height = (66 if upgrade.visible else 0) + (50 if repair.visible else 0)


func _upgrade(level: int, cost: int, affordable: bool, seconds: float, matrices := -1):
	var core := matrices >= 0
	var ready := affordable and (not core or matrices > 0)
	upgrade.show()
	upgrade.theme_type_variation = "Primary" if ready else "Button"
	var tint := "071a29" if ready else "80e8ff"
	upgrade.get_node("Title").text = "升至 Lv.%d" % (level + 1)
	upgrade.get_node("Icon").self_modulate = Color(tint)
	ink(upgrade.get_node("Title"), tint)
	upgrade.get_node("Cost").text = str(cost)
	price_ink(upgrade.get_node("Cost"), affordable, "071a29" if ready else "e9f5ff")
	upgrade.get_node("Time").text = "立即完成" if seconds == 0 else "停机 %s 秒" % Read.number(seconds)
	ink(upgrade.get_node("Time"), "0a3146" if ready else "ffce8e")
	upgrade.get_node("Time").visible = not core
	upgrade.get_node("Matrix").visible = core
	upgrade.get_node("Count").visible = core
	price_ink(upgrade.get_node("Count"), matrices > 0, tint)
	var x := -115 if core else -59
	upgrade.get_node("Metal").offset_left = x
	upgrade.get_node("Metal").offset_right = x + 21
	upgrade.get_node("Cost").offset_left = x + 25
	upgrade.get_node("Cost").offset_right = x + 59


func _hover_level(m, b) -> int:
	if m.modal or m.in_menu or m.game.ended or m.touch_input or m.drag:
		return 0
	if mode == "unit" and (not b or not D.standing(b) or D.types[b.type].group == 2):
		return 0
	var button = enqueue if enqueue.visible else upgrade
	# The first click replaces Upgrade with Work and Continue. Godot drops
	# its hover owner until the next mouse event when the old button hides.
	if (
		button.disabled or not button.is_visible_in_tree()
		or not button.get_global_rect().has_point(m.mouse_position)
	):
		return 0
	var hovered = get_viewport().gui_get_hovered_control()
	if hovered and hovered != button:
		return 0
	if mode == "core":
		return m.game.core_level + 1
	var level = D.planned_level(b) + 1
	return level if level <= D.max_level(b, m.game.core_level) else 0


func _end_preview():
	if preview_level:
		preview_level = 0
		body.custom_minimum_size.y = 0
		$Panel/Scroll.scroll_vertical = saved_scroll


func advance(m, dt: float):
	if not visible or mode not in ["unit", "core"]:
		return
	var b = m.game.buildings.get(m.selected)
	if not b and mode == "unit":
		return
	var work = b.get("upgrade") if b else null
	if work and progress.visible:
		_update_timer(work)
	var target := _hover_level(m, b)
	if preview_level != target:
		if not target:
			_end_preview()
		else:
			if not preview_level:
				# Keep the original scroll range even if the compact preview
				# hides unchanged rows. Restoring the previous offset is immediate.
				saved_scroll = $Panel/Scroll.scroll_vertical
				body.custom_minimum_size.y = body.get_combined_minimum_size().y
				$Panel/Scroll.scroll_vertical = 0
			preview_level = target
			preview_phase = 0.0
		if mode == "core":
			_core(m.game)
		else:
			_unit(m.game, b)
	if preview_level:
		# Keep numbers steady and pulse only the backing rectangles in UI time.
		preview_phase = fmod(preview_phase + dt * 1.15, 1.0)
		var opacity := 0.9 if m.prefs.reduced else 0.62 + 0.38 * cos(preview_phase * TAU)
		for frame in preview_frames:
			frame.self_modulate.a = opacity


func _queue_button(g, b, planned: int, full: bool):
	enqueue.disabled = full
	enqueue.mouse_default_cursor_shape = Control.CURSOR_ARROW if full else Control.CURSOR_POINTING_HAND
	enqueue.set_meta("hint", "" if full else "upgrade")
	enqueue.get_node("Full").visible = full
	enqueue.get_node("Metal").visible = not full
	enqueue.get_node("Cost").visible = not full
	if full:
		enqueue.theme_type_variation = "Button"
		ink(enqueue.get_node("Title"), "8cb3c4")
		return
	var fee := D.cost(b, planned)
	var affordable: bool = g.stock.metal >= fee
	enqueue.theme_type_variation = "Primary" if affordable else "Button"
	ink(enqueue.get_node("Title"), "071a29" if affordable else "80e8ff")
	enqueue.get_node("Cost").text = str(fee)
	price_ink(enqueue.get_node("Cost"), affordable, "071a29")


func _work_row(b, work, split: bool):
	progress.anchor_right = 0.75 if split else 1.0
	progress.offset_right = -14.5 if split else -13
	var color := "ffb45b" if work else "64f0bc"
	ink(progress.get_node("Title"), color)
	ink(progress.get_node("Time"), color)
	progress.get_node("Track/Fill").color = Color(color)
	if not work:
		progress.get_node("Title").text = "已升至 Lv.%d" % b.level
		progress.get_node("Time").text = "可特化"
		progress.get_node("Track/Fill").scale.x = 1.
	else:
		progress.get_node("Title").text = "升至 Lv.%d" % (b.level + 1)
		_update_timer(work)


func _update_timer(work):
	progress.get_node("Time").text = Read.countdown(work)
	progress.get_node("Track/Fill").scale.x = 1.0 - Read.time_left(work)


func _unit_actions(g, b, t, work, can_work: bool, maxed: bool):
	var extra = footer.get_node("Actions")
	var note = footer.get_node("Info")
	note.anchor_right = 0.5 if work else 1.0
	note.offset_right = -4 if work else -13
	note.position.y = 59 if work else 11
	var planned := D.planned_level(b)
	# Repeated queue clicks keep the same live button. Temporarily hiding it
	# would also discard Godot's hover until the mouse moves again.
	var full := planned >= D.max_level(b, g.core_level)
	var can_start: bool = not work and can_work and (not g.guided or Lesson.can_refit(g, b.i))
	# Keep the split row even between orders while a specialization is open.
	var idle_choice := choosing and can_start
	var split: bool = idle_choice or (work != null and not g.guided and (tower_tray or not full))
	enqueue.visible = split
	upgrade.visible = can_start and not idle_choice
	progress.visible = work != null or idle_choice
	if split:
		_queue_button(g, b, planned, full)
	var parts := 0
	if progress.visible:
		_work_row(b, work, split)
		if work and not g.guided:
			note.show()
			note.text = (
				"已排至 Lv.%d" % planned if b.get("upgradeQueue") else ("升级期间停火" if t.group == 1 else "升级期间停产")
			)
	elif can_start:
		_upgrade(b.level, D.cost(b), g.stock.metal >= D.cost(b), 0.0 if g.instant_refits else D.build_time(b))
	elif maxed and t.group == 1:
		# This row also absorbs repeated presses after the final purchase.
		note.show()
		var remaining: int = D.data.tiers.size() - b.skills.size()
		note.text = "✓  已满级 · " + (
			"%d 项特化待选" % remaining if choosing else "%d 项特化已激活" % b.skills.size()
		)
	elif maxed and t.group == 0 and not g.guided:
		note.show()
		note.text = "升级核心可提高设施等级上限"
	if progress.visible or note.visible or upgrade.visible:
		parts += 50
	if not g.guided:
		extra.show()
		parts += 38
		var toggle = extra.get_node("Power")
		var show_both = t.group != 2
		toggle.visible = show_both and not work
		toggle.text = "　启用" if b.off else "　停机"
		toggle.get_node("Icon").texture = Read.icon("play" if b.off else "pause")
		var recycle = extra.get_node("Recycle")
		recycle.anchor_left = 0.5 if show_both else 0
		recycle.offset_left = -3 if show_both else 0
		recycle.text = "　拆除最多 +%d" % Build.refund(g, b)
	foot_height = parts + 24 if parts else 0
	if g.guided and parts:
		foot_height = 65


func _unit(g, b):
	var t = D.types[b.type]
	var work = b.get("upgrade")
	var limit = D.max_level(b, g.core_level)
	var maxed = b.level >= limit
	var available = D.standing(b) and not maxed and (not g.guided or not choosing)
	var preview = available and preview_level > 0
	var queued_preview = preview_level > 0 and work != null
	var time = work.remaining if work else (0.0 if g.instant_refits else D.build_time(b))
	var crossing = (
		ceili(time - g.next_in - 0.0000001)
		if (
			available
			and (work or preview)
			and g.next_in != null
			and g.phase == "prep"
			and time > g.next_in + 0.001
		)
		else 0
	)
	var machine = b.type if not b.get("skills") else "-".join(b.skills)
	_header(
		g.ore_name(b.i) + "机" if b.type == "mine" else t.name,
		Read.thumb(machine),
		"战术设施" if t.group == 2 else "LV. %d / %d" % [b.level, limit],
		t.color,
		true
	)
	var code = g.status(b)
	var status = body.get_node("Status")
	status.visible = queued_preview or not (choosing and (g.guided or size.y < 784))
	status.get_node("Text").text = "● " + Read.status(g, b)
	ink(status.get_node("Text"), "ffb75d" if code in ALERTS else ("74dfff" if work else "64f0bc"))
	var facts = status.get_node("Facts")
	if queued_preview:
		var label := "排队 %d 级 · 预览" % b.upgradeQueue.size() if b.get("upgradeQueue") else "排队预览"
		facts.text = "%s  Lv.%d → %d" % [label, preview_level - 1, preview_level]
	elif work and b.get("upgradeQueue"):
		facts.text = "排队 %d 级　·　至 Lv.%d" % [b.upgradeQueue.size(), D.planned_level(b)]
	elif crossing:
		facts.text = ("开战后还需施工 " if work else "现在升级将跨波 ") + "%d 秒" % crossing
	else:
		facts.text = ""
	facts.visible = not facts.text.is_empty()
	ink(facts, "93eaff" if queued_preview else ("ff966b" if crossing else "98b3c4"))
	var hull = body.get_node("Hull")
	hull.visible = not choosing or preview_level > 0
	var target = preview_level if preview_level else b.level + 1
	var gain = str(D.max_hp(target, b.type, 1)) if preview else ""
	var current = "%d / %d" % [b.hp, b.maxHp]
	hull.get_node("HP/Title").text = "生命上限" if queued_preview else "生命值"
	if queued_preview:
		current = str(D.max_hp(target - 1, b.type, 1))
	hull.get_node("HP/Right/Gain/Frame").visible = preview_level > 0
	value(hull.get_node("HP"), current, gain)
	var ratio = clampf(b.hp / float(b.maxHp), 0, 1)
	hull.get_node("Track/Fill").scale.x = ratio
	hull.get_node("Track/Fill").color = Color("ff674c" if ratio < 0.35 else "78e8f9")
	match int(t.group):
		0:
			body.get_node("Production").show()
			body.get_node("Production").refresh(g, b, preview_level)
		1:
			body.get_node("Battery").show()
			body.get_node("Battery").refresh(g, b, preview_level, $Panel/Scroll.size.y)
		2:
			body.get_node("Utility").show()
			body.get_node("Utility").refresh(g, b)
	body.get_node("Description").visible = t.group == 2 and b.type != "depot" and not preview
	if body.get_node("Description").visible:
		body.get_node("Description/Text").text = t.desc
		body.get_node("Description").custom_minimum_size.y = 28 if t.desc.length() < 22 else 53
	_unit_actions(g, b, t, work, available, maxed)


func refresh(m, _world, _force: bool):
	var g = m.game
	var i = m.selected
	var b = g.buildings.get(i)
	var terrain = "floe" if g.ice.has(i) else (g.terrain[i] if i != null else null)
	var ore = D.data.ores.get(terrain)
	var ground = g.terrain_info.get(terrain)
	choosing = D.standing(b) and not D.choices(b).is_empty()
	teaching = g.teaching
	mode = m.panel
	if not mode:
		if i == D.HOME:
			mode = "core"
		elif b and not (choosing and g.guide_pending):
			mode = "unit"
		elif not b and (ore or ground):
			mode = "survey"
	tower_tray = mode == "unit" and not g.guided and b and b.type in D.towers
	visible = mode != ""
	if not visible:
		previous = []
		_end_preview()
		return
	var key = [
		mode,
		i,
		choosing,
		g.mode,
		b.type if b else null,
		D.standing(b) if b else true,
		b.level if b else 0,
		b.get("skills", []).size() if b else 0,
		b.has("upgrade") if b else false,
		D.planned_level(b) if b else 0,
		g.core_level,
		g.hp < D.rules.coreHP or g.repair_cd > 0
	]
	if key != previous:
		_end_preview()
		if key.slice(0, 5) != previous.slice(0, 5):
			$Panel/Scroll.scroll_vertical = 0
		previous = key
		for item in body.get_children():
			item.visible = item.name == &"Hull" and not choosing and mode == "unit"
		if mode != "unit":
			upgrade.hide()
			enqueue.hide()
		for item in [
			footer.get_node("Repair"),
			footer.get_node("Actions"),
			footer.get_node("Work"),
			footer.get_node("Info")
		]:
			item.hide()
	foot_height = 0
	match mode:
		"core":
			body.get_node("Reactor").show()
			_core(g)
		"unit":
			_unit(g, b)
		"inventory":
			_header("物流总览", Read.icon("factory"))
			body.get_node("Supply").show()
			body.get_node("Supply").refresh(g)
		"wave":
			_header("入侵情报", Read.icon("bug"), "第 %d 波" % g.plan.wave)
			body.get_node("Invasion").show()
			body.get_node("Invasion").refresh(g)
		"survey":
			_header(
				g.ore_name(i) if ore else ground.name,
				Read.icon("factory" if ore else ("bug" if terrain in ["nest", "whirlpool"] else "info"))
			)
			body.get_node("Survey").show()
			body.get_node("Survey").refresh(g, i)
	_fit()
