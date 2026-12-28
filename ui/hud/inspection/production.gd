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
	var input := $Recipe/Source/Input
	var gain := $Recipe/Product/Gain
	$Recipe/Source/Raw.visible = factory
	$Recipe/Product/Current/Output.texture = Read.stock(b.output)
	$Recipe/Product/Current/Amount.text = "%s %s" % [Read.output_text(current), item]
	$Recipe/Cycle.text = Read.output_text(b.cycle) + " 秒"
	gain.visible = preview
	if preview:
		gain.text = "→ %s %s" % [Read.output_text(Pipes.production_amount(g, b, target)), item]
	$Reserve.visible = factory
	$Need.hide()
	if factory:
		$Recipe/Source/Raw.texture = Read.stock(ore)
		input.text = "%d %s" % [D.recipes[b.type].required, D.data.stock[ore].name]
		price_ink(input, Industry.has_input(g, b))
		if preview:
			$Reserve/Title.text = "原料仓上限"
			value($Reserve, Pipes.storage(b, g.core_level, level), str(Pipes.storage(b, g.core_level, target)))
		else:
			$Reserve/Title.text = "厂内" + D.data.stock[ore].name
			value($Reserve, "%s / %d　·　在途 %s" % [
				Read.number(b.buffer, 1), Pipes.storage(b, g.core_level), Read.number(b.incoming, 1)
			])
			if g.status(b) == "full":
				var need = ceili(b.amount - g.free_space(b.output) - D.EPS)
				$Need.visible = need > 0
				$Need.text = "下一批还需腾出 %d 格仓位" % need
	else:
		input.text = "单次产出"
		price_ink(input, true)
	$Progress/Rail/Fill.scale.x = clampf(b.progress, 0, 1)
