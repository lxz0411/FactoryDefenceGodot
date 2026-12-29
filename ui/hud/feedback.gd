## Pooled notifications, contextual stock/tool details and cursor feedback.
extends "res://ui/control_panel.gd"
const Construction := preload("res://sim/construction.gd")
const Pipes := preload("res://sim/pipes.gd")
const HINTS := {
	"pause": "暂停 / 继续",
	"gmGrant": "本关全部资源补至 9999，立即完成当前和后续升级。",
	"speed": "切换游戏速度",
	"sound": "切换音效",
	"help": "指挥手册",
	"settings": "系统设置",
	"foe": "查看本波情报",
	"startWave": "提前迎敌，施工、生产和冷却同步推进。每提前 60 秒奖励 50 合金，按剩余时间折算。",
	"home": "返回核心视角",
	"cinema": "观战模式 · 隐藏界面",
	"surface": "关闭地下管线视图",
	"dockToggle": "切换设施栏",
	"topView": "垂直俯视 / 恢复倾角",
	"paths": "标记虫群入侵路线",
	"pipeBend": "切换管线拐角",
	"pipeRemove": "沿已有管线选取两端拆管",
	"choice": "选择特化",
	"treasure": "回收矩阵核心、75 合金和 30 弹药",
	"stock/matrix": "矩阵核心 · 点击管理核心基地"
}
var queue := []
var notice_height := 0.0
var tip_id := ""
var tip_until := 0


func notify(message: String, kind := "info", duration := 2300):
	if not message:
		return
	queue.push_front({"text": message, "kind": kind, "end": Time.get_ticks_msec() + duration})
	if queue.size() > 4:
		queue.pop_back()
	_notices(Time.get_ticks_msec())


func _notices(now):
	for j in range(queue.size() - 1, -1, -1):
		if queue[j].end <= now:
			queue.remove_at(j)
	notice_height = 0
	for card in $Notices.get_children():
		var j = card.get_index()
		card.visible = j < queue.size()
		if not card.visible:
			continue
		var entry = queue[j]
		var loss: bool = entry.kind == "loss"
		card.get_node("Base").visible = not loss
		card.get_node("Loss").visible = loss
		card.get_node("Warning").visible = loss
		var c = {"warn": "ffb769", "error": "ff7c63", "success": "63eaba", "loss": "ffe6e5"}.get(
			entry.kind, "78eaff"
		)
		card.get_node("Edge").color = Color("ff444d" if loss else c)
		var label: Label = card.get_node("Text")
		label.offset_left = 43 if loss else 12
		label.text = entry.text
		ink(label, c)
		var padding := 63 if loss else 42
		var width := clampf(padding + entry.text.length() * 14.3, 172, minf(size.x * 0.92, 594))
		card.size.x = width
		card.size.y = maxf(39 if loss else 35, label.get_minimum_size().y + 10)
		card.position = Vector2(($Notices.size.x - width) * 0.5, notice_height)
		notice_height += card.size.y + 4
		card.modulate.a = clampf((entry.end - now) / 180.0, 0, 1)


func _detail(m, id):
	var g = m.game
	var info = {
		"title": HINTS.get(id, ""),
		"key": D.data.controls.get(id, {}).get("label", ""),
		"desc": "",
		"extra": "",
		"image": null
	}
	if id.begins_with("priority/"):
		info.title = D.data.priorities[id.get_slice("/", 1)][1]
	elif id.begins_with("info/"):
		var skill = D.data.skills[id.get_slice("/", 1)]
		info.title = skill.name
		info.desc = skill.desc
	elif id == "upgrade":
		if m.selected == D.HOME:
			info.title = (
				"在遗落补给箱中寻找矩阵核心"
				if not g.matrices
				else ("升级核心基地" if g.stock.metal >= g.core_cost else "需要更多合金")
			)
		else:
			var b = g.buildings.get(m.selected, {})
			if g.instant_refits:
				info.title = "立即完成升级，正常消耗合金"
			elif b.get("upgrade"):
				info.title = "点击追加一级，立即扣费。特化可稍后选择，不影响施工。" if b.type in D.towers else "点击追加一级，立即扣费。各级按顺序施工。"
			else:
				info.title = "施工期间停止射击，可跨波次继续" if b.get("type") in D.towers else "施工期间暂停生产，保留加工进度和库存"
	elif id == "startWave" and g.free_training:
		info.title = "准备时间不限，点击迎击最后一波"
	elif id == "repair":
		info.title = "冷却 %d 秒，每次修复后费用增加 %d 合金" % [D.rules.repairCooldown, D.rules.repairIncrement]
	elif id == "dismiss":
		info.title = "关闭"
		info.key = "Esc"
	if id == "stock/matrix" and g.matrices and g.stock.metal >= g.core_cost:
		info.title = "核心可升级 · 点击查看"
	if id.begins_with("stock/") and id != "stock/matrix":
		var key = id.get_slice("/", 1)
		info.image = Read.stock(key)
		info.title = D.data.stock[key].name
		info.desc = D.data.stock[key].info
		info.extra = "库存 %d / %d　·　在途 %d　·　点击查看物流" % [floori(g.stock[key]), g.cap[key], g.transit[key]]
	elif id.begins_with("enemy/"):
		info.title = "新敌人 · " + D.bugs[id.get_slice("/", 1)].name + "　查看属性"
	elif id.begins_with("tool/"):
		var key = id.get_slice("/", 1)
		info.key = D.data.keys.get(
			key,
			(
				{
					"pipe": D.data.controls.pipeLayer.label,
					"sell": D.data.controls.sell.label,
					"pulse": D.data.controls.pulse.label
				}
				. get(key, "")
			)
		)
		match key:
			"pipe":
				info.title = "地下管线"
				info.image = Read.icon("pipe")
				info.desc = "进入地下层，点选两端或拖动铺设。连接采矿机、工厂再到核心。可穿过地表障碍，不影响敌人通行。"
				info.extra = "每段 %d 合金　·　有空位时拆管全额返还" % D.rules.pipePrice
			"sell":
				info.title = "拆除建筑"
				info.image = Read.icon("sell")
				info.desc = "点击建筑回收 %d%% 合金，防护墙全额返还，受仓储上限限制。按住拖动可连续拆墙。" % D.js_round(D.rules.refund * 100)
			"pulse":
				var pulse = D.data.weapons.pulse
				info.title = pulse.name
				info.image = Read.icon("bolt")
				info.desc = (
					"消耗 %d 弹药和 %d 电能，对半径 %s 格内的敌人造成 %d 点伤害。"
					% [pulse.ammo, pulse.power, pulse.radius, pulse.damage]
				)
				info.extra = "冷却 %d 秒　·　无视双抗" % pulse.cooldown
			_:
				var u = D.types[key]
				info.title = "%s　 %d 合金" % [u.name, u.cost]
				info.image = Read.thumb(key)
				info.desc = u.desc
				info.extra = u.detail
				if u.get("input"):
					var amount := Pipes.production_amount(g, {"type": key}, 1)
					info.extra = "每次　%s %s → %s %s" % [
						Read.number(D.ore_cost(key, 1)), D.data.stock[u.input].name,
						Read.output_text(amount), D.data.stock[u.output].name
					]
				elif u.get("resource"):
					var b = {"type": key, "level": 1}
					var burst = D.burst_size(b)
					info.desc = ("物理伤害　" if u.resource == "ammo" else "法术伤害　") + info.desc
					info.extra = (
						"单发 %s%s　　 射程 %s 格\n每轮 %s 秒　　 每发 %d %s"
						% [
							Read.number(g.damage_of(b)),
							" × %d" % burst if burst > 1 else "",
							u.range,
							Read.number(D.volley_time(b)),
							u.consume,
							D.data.stock[u.resource].name
						]
					)
	return info


func _tip(m, dashboard, now):
	var control = get_viewport().gui_get_hovered_control()
	if not control and dashboard.inspector.preview_level:
		control = (
			dashboard.inspector.enqueue
			if dashboard.inspector.enqueue.visible
			else dashboard.inspector.upgrade
		)
	var id = control.get_meta("hint", "") if control else ""
	if (
		not id
		or id == "tool/" + str(m.tool)
		or (m.underground and id == "tool/pipe")
		or (size.x < 795 and m.game.teaching)
		or (dashboard.cue and dashboard.target_control(str(dashboard.cue.get("target"))) == control)
	):
		$Tooltip.hide()
		tip_id = ""
		return
	var key: String = id
	if id == "upgrade":
		key += "/" + str(m.selected) + "/" + str(dashboard.inspector.enqueue.visible)
	if tip_id != key or now > tip_until:
		tip_id = key
		tip_until = now + 180
		var info = _detail(m, id)
		var detail = true if info.desc else false
		$Tooltip.visible = not info.title.is_empty()
		$Tooltip/Title.text = info.title
		$Tooltip/Title.offset_left = 45 if info.image else 14
		$Tooltip/Image.visible = info.image != null
		$Tooltip/Image.texture = info.image
		$Tooltip/Key.visible = not info.key.is_empty()
		$Tooltip/Key/Text.text = info.key
		$Tooltip/Desc.text = info.desc
		$Tooltip/Desc.visible = detail
		$Tooltip/Facts.text = info.extra
		$Tooltip/Facts.visible = true if info.extra else false
		font_size($Tooltip/Title, 16 if detail else 14)
		$Tooltip.size.x = minf(
			size.x - 20,
			341 if detail else clampf(50 + info.title.length() * 14 + (33 if info.key else 0), 118, 550)
		)
		var copy_height := maxf(52, $Tooltip/Desc.get_combined_minimum_size().y) if detail else 0.0
		$Tooltip/Desc.size.y = copy_height
		$Tooltip.size.y = (copy_height + (98 if info.extra else 63)) if detail else 44
	var rect = control.get_global_rect()
	# Refitting highlights numbers above the command tray. Leave the entire
	# comparison readable, even with the longer queue tooltip.
	if id == "upgrade" and dashboard.inspector.preview_level:
		var panel: Rect2 = dashboard.inspector.box()
		if panel.position.x >= $Tooltip.size.x + 22:
			$Tooltip.position = Vector2(
				panel.position.x - $Tooltip.size.x - 12, rect.get_center().y - $Tooltip.size.y * .5
			)
		else:
			var y = panel.end.y + 8
			if y + $Tooltip.size.y > size.y - 6:
				y = panel.position.y - $Tooltip.size.y - 8
			$Tooltip.position = Vector2(size.x - $Tooltip.size.x - 10, maxf(4, y))
		return
	var below = rect.position.y - $Tooltip.size.y - 12 < 50
	$Tooltip.position = Vector2(
		clampf(rect.get_center().x - $Tooltip.size.x * 0.5, 10, size.x - $Tooltip.size.x - 10),
		rect.end.y + 10 if below else rect.position.y - $Tooltip.size.y - 12
	)


func _pointer(m, dashboard, now):
	var g = m.game
	var i = m.hover
	var t = m.tool
	var p = m.preview
	$Pointer.hide()
	if (
		m.underground
		or i == null
		or not m.pointer
		or m.pointer.touch
		or (m.drag and not m.drag.has("wall_path"))
	):
		return
	if (
		(g.guided and (not p.get("error") or is_same(i, dashboard.cue.get("target"))))
		or (not t and now - m.last_motion > 1900)
	):
		return
	var hint := ""
	var tint := "c4dceb"
	var b = g.buildings.get(i)
	var ground = g.terrain[i]
	if t:
		if p.get("error") or i in p.get("skipped", []):
			hint = p.error if p.get("error") else p.get("reason", "")
			tint = "ff896a"
		elif t == "wall":
			hint = "松开铺设 %d 格 · %d 合金" % [p.filled.size(), p.price] if p.has("filled") else "拖动连续布墙"
			if p.get("detour") and not g.teaching:
				hint += " · 绕行 +%d 格" % p.detour
				tint = "6fffd2"
		elif t == "sell" and b:
			hint = "拆除 %s　最多 +%d 合金" % [D.types[b.type].name, Construction.refund(g, b)]
		elif t == "charge" and g.terrain_info.has(ground):
			hint = "清理%s　−%d 合金" % [g.terrain_info[ground].name, D.types.charge.cost]
			tint = "6fffd2"
		elif t == "mine" and ground in D.ORE:
			hint = g.ore_name(i) + " → " + D.types[D.data.processors[ground]].name
			tint = "6fffd2"
		elif D.types.get(t, {}).get("input"):
			hint = "建成后按 %s 铺管 · 矿机 → 工厂 → 核心" % D.data.controls.pipeLayer.label
	elif not g.seen[i]:
		hint = "战争迷雾"
	elif i != m.selected:
		if b:
			var action_text = (
				"点击管理" if g.status(b) in ["running", "ready", "cool", "online"] else Read.status(g, b)
			)
			if D.standing(b) and b.get("cargo"):
				action_text = (
					D.data.stock[b.cargo].name
					+ " +"
					+ str(D.expand(D.data.depotSpace[b.cargo], g.core_level))
				)
			elif D.standing(b) and D.choices(b):
				action_text = "选择特化"
			hint = (
				D.types[b.type].name
				+ ("" if D.types[b.type].group == 2 else "  Lv." + str(b.level))
				+ "　·　"
				+ action_text
			)
		elif ground in D.ORE:
			hint = g.ore_name(i) + ("　+%d%%" % D.rules.richBonus if g.rich.has(i) else "") + "　·　点击开采"
		elif ground == "cache":
			hint = "遗落补给箱　·　回收矩阵核心、合金和弹药"
		elif ground:
			hint = g.terrain_info.get(ground, {}).get("name", "")
		elif i in D.CORE:
			hint = "核心基地 Lv.%d　·　升级与修复" % g.core_level
	if hint:
		$Pointer/Text.text = hint
		ink($Pointer/Text, tint)
		$Pointer.size.x = clampf(25 + hint.length() * 13, 68, size.x - 16)
		$Pointer.position = (m.pointer.pos + Vector2(17, 21)).clamp(
			Vector2(8, 8), size - $Pointer.size - Vector2(12, 8)
		)
		$Pointer.show()


func refresh(m, _w, dashboard):
	var now := Time.get_ticks_msec()
	if queue:
		_notices(now)
	var nav := 134 if size.x < 795 else 74
	$Notices.position.y = (
		nav
		+ (167 if size.x < 1162 else 17)
		+ (82 if dashboard.get_node("Boss").visible else 0)
		+ (55 if m.paused else 0)
	)
	$Notices.visible = not (size.x < 795 and dashboard.inspector.choosing and m.game.teaching)
	if size.x < 795 and dashboard.inspector.visible:
		# Anchor the stack above the dock so it cannot cover specialization choices.
		var reserve := 188 if m.prefs.dockHidden else 333
		var space: float = size.y - reserve - dashboard.inspector.box().end.y - 8
		# Retain the most recent action when short windows cannot fit all four.
		for i in range(queue.size() - 1, 0, -1):
			if notice_height <= space:
				break
			var note = $Notices.get_child(i)
			note.hide()
			notice_height = note.position.y
		$Notices.position.y = size.y - reserve - notice_height
	elif m.game.teaching and size.x < 1162:
		$Notices.position.y = nav + (62 if m.paused else 11)
	if m.modal or m.watch or m.touch_input:
		$Tooltip.hide()
		$Pointer.hide()
		tip_id = ""
		return
	_tip(m, dashboard, now)
	_pointer(m, dashboard, now)
