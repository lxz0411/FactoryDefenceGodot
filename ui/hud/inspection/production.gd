extends "res://ui/hud/inspection/panel.gd"
const Industry := preload("res://sim/industry.gd")
const Pipes := preload("res://sim/pipes.gd")


func refresh(g, b, target: int):
	var preview := target > 0
	var level: int = target - 1 if preview else b.level
	var ore = D.types[b.type].get("input")
	var factory := ore != null
	var item: String = D.data.stock[b.output].name
	var current := Pipes.production_amount(g, b, level) if preview else float(b.amount)
	var input := $Recipe/Source/Current/Input
	var cost := $Recipe/Source/Gain
	cost.visible = factory and preview
	var gain := $Recipe/Product/Gain
	$Recipe/Source/Current/Raw.visible = factory
	$Recipe/Product/Current/Output.texture = Read.stock(b.output)
	$Recipe/Product/Current/Amount.text = "%s %s" % [Read.output_text(current), item]
	$Recipe/Cycle.text = Read.output_text(b.cycle) + " 秒"
	gain.visible = preview
	if preview:
		gain.text = "→ %s %s" % [Read.output_text(Pipes.production_amount(g, b, target)), item]
	$Reserve.visible = factory
	$Need.hide()
	if factory:
		$Recipe/Source/Current/Raw.texture = Read.stock(ore)
		var ore_name: String = D.data.stock[ore].name
		input.text = "%s %s" % [Read.number(D.ore_cost(b.type, level)), ore_name]
		price_ink(input, Industry.has_input(g, b))
		if preview:
			cost.text = "→ %s %s" % [Read.number(D.ore_cost(b.type, target)), ore_name]
			$Reserve/Title.text = "原料仓上限"
			value($Reserve, Pipes.storage(b, g.core_level, level), str(Pipes.storage(b, g.core_level, target)))
		else:
			$Reserve/Title.text = "厂内" + ore_name
			value($Reserve, "%s / %d　·　在途 %s" % [
				Read.number(b.buffer, 1), Pipes.storage(b, g.core_level), Read.number(b.incoming, 1)
			])
			if g.status(b) == "full":
				var need = ceili(Industry.batch_output(g, b) - g.free_space(b.output) - D.EPS)
				$Need.visible = need > 0
				$Need.text = "下一批还需腾出 %d 格仓位" % need
		if not $Need.visible and (preview or not b.get("upgrade")):
			_supply_warning(g, b, target if preview else b.level)
	else:
		input.text = "开采"
		price_ink(input, true)
	# Keep the buttons at the same height when a forecast replaces the bar.
	$Progress.visible = not (preview and $Need.visible)
	$Progress/Rail/Fill.scale.x = clampf(b.progress, 0, 1)


func _supply_warning(g, b, level: int):
	if not b.route or b.off or not D.standing(b):
		return
	var ore: String = D.recipes[b.type].input
	if g.gm and g.gm.reserve[ore] >= D.ore_cost(b.type, level):
		return
	var fraction := Industry.supply_fraction(g, b, level)
	if fraction >= 1.0 - D.EPS:
		return
	$Need.show()
	if fraction <= 0:
		$Need.text = "原料供应不足，请检查" + D.data.stock[ore].name + "机"
	else:
		$Need.text = "原料供应不足，预计发挥 %d%% 产能" % clampi(roundi(fraction * 100), 1, 99)
