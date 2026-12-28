extends "res://ui/hud/inspection/panel.gd"
const Industry := preload("res://sim/industry.gd")


func refresh(g):
	for row in get_children():
		if not row.has_meta("resource"):
			continue
		var key = row.get_meta("resource")
		var cap = g.cap[key]
		var held = floori(g.stock[key])
		row.get_node("Fill").scale.x = clampf(g.stock[key] / float(cap), 0, 1) if cap else 0
		row.get_node("Held").text = "%d / %d" % [held, cap]
		row.get_node("Transit").text = Read.number(g.transit[key], 1)
	$Core.text = "矩阵核心 × %d　核心 Lv.%d" % [g.matrices, g.core_level]
	$Pipes.text = "管理地下管线　%d 段" % g.pipes.size()
	var stats := Industry.rates(g)
	for id in ["ammo", "power"]:
		var data = stats[id]
		var col = $Balance.get_node(id.capitalize())
		var short = data.usage - data.output > 0.05
		var reason = (
			"增接" + D.data.stock[D.types[id].input].name + "机"
			if data.output + 0.001 < data.capacity
			else "建议扩建" + D.types[id].name
		)
		var advice = reason if short else ("持续供应充足" if data.usage else "无火力消耗")
		var tint = "ff9261" if short else "64f0bc"
		var ratio = minf(1, data.output / data.usage) if data.usage > 0 else (1 if data.output else 0)
		col.get_node("Advice").text = advice
		col.get_node("Rate").text = "%.1f / %.1f" % [data.output, data.usage]
		col.get_node("Track/Fill").scale.x = ratio
		col.get_node("Track/Fill").color = Color(tint)
		ink(col.get_node("Advice"), tint if short else "9bb5c8")
		ink(col.get_node("Rate"), tint)
		font_size(col.get_node("Rate"), 11 if col.get_node("Rate").text.length() > 11 else 13)
