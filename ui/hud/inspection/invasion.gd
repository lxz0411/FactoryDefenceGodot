extends "res://ui/hud/inspection/panel.gd"
var types := []


func refresh(g):
	types = g.plan.mix.keys()
	for j in D.bugs.size():
		var row = get_node("Enemy" + str(j))
		row.visible = j < types.size()
		if not row.visible:
			continue
		var type = types[j]
		var entry = D.bugs[type]
		row.get_node("Portrait").texture = Read.thumb(type)
		row.get_node("Name").text = "%s × %d" % [entry.name, g.plan.mix[type]]
		row.get_node("Health").text = "生命 " + str(D.js_round(entry.hp * g.plan.hpFactor))
		var plain = not entry.physical and not entry.magic
		row.get_node("None").visible = plain
		for k in ["physical", "magic"]:
			var rank = D.data.resistance.find(entry[k])
			var guards = row.get_node(k.capitalize())
			guards.visible = not plain
			guards.get_node("None").visible = rank == 0
			for n in 3:
				var shield = guards.get_node("Guard" + str(n))
				shield.visible = n < rank
				shield.position.x = (3 - rank) * 6 + 12 * n
	for j in 4:
		var source = get_node("Source" + str(j))
		source.visible = j < g.plan.sources.size()
		if source.visible:
			var nest = g.plan.sources[j]
			source.get_node("Direction").text = nest.dir + ("部海兽巢穴" if g.terrain[nest.i] == "whirlpool" else "部虫巢")
			source.get_node("Located").text = "已定位" if g.seen[nest.i] else "未探明"
			ink(source.get_node("Located"), "64f0bc" if g.seen[nest.i] else "9bb5c8")


func _report(index: int):
	if index < types.size():
		action.emit("enemy/" + types[index])
