extends "res://ui/hud/inspection/panel.gd"
var equipped := []
var candidates := []


func refresh(g, b, preview_level: int, height: float):
	var t = D.types[b.type]
	equipped = b.skills
	candidates = D.choices(b)
	var alive = D.standing(b)
	var choosing = alive and not candidates.is_empty()
	var small = get_viewport_rect().size.y < 784
	# On short windows keep the three changing rows together above the tray.
	var focus := preview_level > 0 and height < 224.
	$Promotion.visible = not focus and alive and not choosing and b.level < t.maxLevel
	$Tokens.visible = not focus and alive and not g.guided and not (small and choosing)
	$Decision.visible = alive and choosing
	$Options.visible = alive and choosing
	$Weapon.visible = not choosing or preview_level > 0
	var area_attack = b.type == "quake" or D.has(b, "diamond")
	$Priorities.visible = not area_attack and alive and not choosing and not g.guided
	$PriorityTitle.visible = $Priorities.visible
	if $Promotion.visible:
		var total = D.curve(b.level).xp
		$Promotion/XP.text = "%d / %d" % [b.xp, total]
		$Promotion/Track/Fill.scale.x = clampf(b.xp / float(total), 0, 1)
		$Promotion/Track.offset_right = -45 - 6 * (str(total).length() - 2)
	if $Tokens.visible:
		for slot in $Tokens.get_children():
			var j = slot.get_index()
			var active = j < equipped.size()
			var skill = D.data.skills[equipped[j]] if active else null
			var tint: Color = (
				Color(skill.color) if active else Color("70eaff" if j == equipped.size() else "90a8b9")
			)
			slot.text = skill.name if active else "Lv.%d 特化" % D.data.tiers[j]
			slot.disabled = not active
			slot.add_theme_color_override("font_color", tint)
			slot.add_theme_color_override("font_disabled_color", tint)
			slot.get_node("Bg").color = Color(tint, 0.13 if j <= equipped.size() else 0.04)
			slot.get_node("Line").color = Color(
				tint, 0.7 if active else (0.4 if j == equipped.size() else 0.12)
			)
			slot.set_meta("hint", "info/" + equipped[j] if active else "")
	if $Options.visible:
		$Decision/Hint.text = "每击 %d %s" % [D.shot_cost(b), D.data.stock[t.resource].name]
		$Decision/Caption.text = "Lv.%d 选择特化" % D.data.tiers[equipped.size()]
		for card in $Options.get_children():
			var id = candidates[card.get_index()]
			var skill = D.data.skills[id]
			card.get_node("Label").text = skill.name
			ink(card.get_node("Label"), skill.color)
			card.get_node("Bar").color = Color(skill.color)
			card.get_node("Model").texture = Read.thumb("-".join(equipped + [id]))
			card.get_node("Details").text = skill.desc
	if $Weapon.visible:
		var shots = D.burst_size(b)
		$Weapon/Damage/Title.text = (
			("物理伤害" if t.resource == "ammo" else "法术伤害") + (" × " + str(shots) if shots > 1 else "")
		)
		# A queued purchase starts at the last paid level. Always use copies
		# for forecasts so unfinished construction never changes combat.
		var start = preview_level - 1 if preview_level else b.level
		var source = b if start == b.level else b.merged({"level": start}, true)
		var damage = g.damage_of(source)
		var future = g.damage_of(b.merged({"level": preview_level}, true)) if preview_level else damage
		value($Weapon/Damage, Read.number(damage, 3), Read.number(future, 3) if future > damage else "")
		var cost = D.shot_cost(b, start)
		var next = D.shot_cost(b, preview_level) if preview_level else cost
		var unit = D.data.stock[t.resource].name
		value($Weapon/Cost, "%d %s" % [cost, unit], "%d %s" % [next, unit] if next > cost else "")
		$Weapon/Cost/Right/Icon.texture = Read.stock(t.resource)
		price_ink($Weapon/Cost/Right/Value, g.stock[t.resource] >= cost)
	for button in $Priorities.get_children():
		option(button, button.get_meta("priority") == b.get("priority", "auto"))


func _fit_option(j: int):
	var card := $Options.get_child(j)
	var copy: Label = card.get_node("Details")
	card.custom_minimum_size.y = maxf(83, 36 + copy.get_combined_minimum_size().y)


func _specialize(j: int):
	if j < candidates.size():
		action.emit("skill/" + candidates[j])
