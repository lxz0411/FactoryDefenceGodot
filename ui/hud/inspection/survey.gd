extends "res://ui/hud/inspection/panel.gd"
const Pipes := preload("res://sim/pipes.gd")


func refresh(g, i):
	var kind = "floe" if g.ice.has(i) else g.terrain[i]
	var ore = D.data.ores.get(kind)
	var site = g.terrain_info.get(kind)
	var nest = {}
	if kind in ["nest", "whirlpool"]:
		for source in g.nests:
			if source.i == i:
				nest = source
	$Deposit.visible = ore != null
	$Position/Title.text = "矿脉坐标" if ore else "地块坐标"
	value($Position, coordinates(i))
	$Wave.visible = not nest.is_empty()
	$Steps.visible = $Wave.visible
	$Mine.visible = ore != null
	price_ink($Mine/Price, g.stock.metal >= D.types.mine.cost)
	price_ink($Charge/Price, g.stock.metal >= D.types.charge.cost)
	$Charge.visible = g.equipped("charge") and kind in D.data.clearable
	if ore:
		$Deposit/Sample.texture = Read.stock(ore.product)
		var amount = Pipes.production_amount(g, {"i": i, "type": "mine"}, 1)
		$Deposit/Rate.text = "%s %s / %s 秒" % [Read.output_text(amount), ore.name, Read.number(ore.cycle)]
		ink($Deposit/Rate, ore.color)
		$Details/Text.text = ore.use + "。矿藏可持续开采。"
	elif site:
		$Details/Text.text = site.desc
		if kind == "floe" and g.ice[i] > 0.:
			$Details/Text.text = "厚冰将在 %.1f 秒后融化。恢复速冻机覆盖可以阻止融化。" % maxf(0., g.ice[i] - g.time)
		if nest:
			value($Wave, "第 %d 波" % nest.start)
			value($Steps, "%d 格" % g.field[i])
