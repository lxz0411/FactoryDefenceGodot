extends "res://ui/hud/inspection/panel.gd"
const Industry := preload("res://sim/industry.gd")
const Pipes := preload("res://sim/pipes.gd")


func refresh(g, b, target: int, height: float):
	var preview := target > 0
	var level: int = target - 1 if preview else b.level
	var cycle: float = Pipes.production_cycle(g, b, level) if preview else b.cycle
	var next := Pipes.production_cycle(g, b, target) if preview else cycle
	var tight := preview and height < 302
	$Recipe.visible = not preview or height >= 282
	for row in [$Efficiency, $Cycle, $Rate, $Usage, $Reserve, $Stored]:
		row.custom_minimum_size.y = 22 if preview and height < 245 else 27
	for row in [$Progress, $Destination]:
		row.visible = not tight
	var ore = D.types[b.type].get("input")
	var output = b.output
	var foundry = ore != null
	$Recipe/Raw.visible = foundry
	$Recipe/Arrow.visible = foundry
	$Reserve.visible = foundry
	$Stored.visible = foundry
	$Boost.visible = foundry and not tight
	$Usage.visible = foundry
	$Need.hide()
	$Recipe/Output.texture = Read.stock(output)
	$Recipe/Amount.text = "%d %s" % [b.amount, D.data.stock[output].name]
	if foundry:
		$Recipe/Raw.texture = Read.stock(ore)
		price_ink($Recipe/Input, Industry.has_input(g, b))
		$Recipe/Input.text = "%d %s" % [D.recipes[b.type].required, D.data.stock[ore].name]
		if preview:
			$Reserve/Title.text = "原料仓上限"
			$Stored/Title.text = "核心" + D.data.stock[output].name + "上限"
			value(
				$Reserve, Pipes.storage(b, g.core_level, level), str(Pipes.storage(b, g.core_level, target))
			)
			var current = Industry.projected_storage(g, b, level)
			var future = Industry.projected_storage(g, b, target)
			value($Stored, current, str(future) if future != current else "")
		else:
			$Reserve/Title.text = "厂内" + D.data.stock[ore].name
			value($Reserve, "%d / %d　·　在途 %d" % [b.buffer, Pipes.storage(b, g.core_level), b.incoming])
			$Stored/Title.text = "核心" + D.data.stock[output].name
			value($Stored, "%d / %d　·　在途 %d" % [floori(g.stock[output]), g.cap[output], g.transit[output]])
		var spend: float = D.recipes[b.type].required * 60.0
		value($Usage, D.js_round(spend / cycle), str(D.js_round(spend / next)) if preview else "")
		if not preview and g.status(b) == "full":
			var need = ceili(g.stock[output] + g.transit[output] + b.amount - g.cap[output])
			$Need.visible = need > 0
			$Need.text = "下一批还需腾出 %d 格仓位" % need
		value($Boost, "已激活 +%d%%" % D.rules.boostPercent if b.boost else "原料管线需 ≤ %d 段" % D.rules.shortLength)
	else:
		$Recipe/Input.text = "单次产出"
		price_ink($Recipe/Input, true)
	value(
		$Efficiency,
		Read.number(D.production(level)) + " 倍",
		Read.number(D.production(target)) + " 倍" if preview else ""
	)
	var interval = "%.2f 秒" % cycle
	var future_interval = "%.2f 秒" % next
	if preview and interval == future_interval:
		interval = "%.3f 秒" % cycle
		future_interval = "%.3f 秒" % next
	value($Cycle, interval, future_interval if preview and interval != future_interval else "")
	value(
		$Rate, D.js_round(b.amount * 60.0 / cycle), str(D.js_round(b.amount * 60.0 / next)) if preview else ""
	)
	var destination = "核心基地" if foundry else D.types[D.data.processors[output]].name
	var path = (
		"待铺管"
		if not b.route
		else ("%d 座" % b.routes.size() if b.routes.size() > 1 else "%d 段" % (b.route.size() - 1))
	)
	value($Destination, destination + " · " + path)
	$Progress/Rail/Fill.scale.x = clampf(b.progress, 0, 1)
