extends "res://ui/hud/inspection/panel.gd"


func refresh(g, target: int, height: float):
	var preview := target > 0
	var tight := preview and height < 237
	for control in [$Core, $Hull, $Health, $Rail, $Stats, $Divider]:
		control.visible = not tight
	var rows = [$Bonus0, $Bonus1, $Bonus2, $Bonus3, $Durability, $Limit]
	for n in rows.size():
		rows[n].position.y = n * 25 if tight else 68 + n * 25
	for control in [$Loot, $Count, $Coverage]:
		control.visible = not tight
	var lv = g.core_level
	$Health.text = "%d / %d" % [g.hp, D.rules.coreHP]
	$Rail/Fill.scale.x = clampf(g.hp / float(D.rules.coreHP), 0, 1)
	$Stats.text = "歼敌 %d　最高连击 %d" % [g.kills, g.best_streak]
	value($Bonus0, "Lv." + str(lv), "Lv." + str(target) if preview else "")
	for row in [$Bonus1, $Bonus2, $Bonus3]:
		var step = D.rules.coreCapacity if row == $Bonus1 else D.rules.coreBonus
		value(row, "+%d%%" % [(lv - 1) * step], "+%d%%" % [lv * step] if preview else "")
	var hp := D.max_hp(1, "wall", lv)
	var next := D.max_hp(1, "wall", lv + 1)
	value($Durability, hp, str(next) if preview and hp < next else "")
	value(
		$Limit,
		"Lv." + str(lv + D.rules.factoryLimit),
		"Lv." + str(target + D.rules.factoryLimit) if preview else ""
	)
	$Loot/Amount.text = "矩阵核心 × %d" % g.matrices
	$Count.text = "已建设施 " + str(g.buildings.size())
	$Coverage.text = "视野覆盖 %d%%" % D.js_round(g.seen.count(1) * 100.0 / g.seen.size())
