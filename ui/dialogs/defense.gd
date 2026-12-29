extends ScrollContainer
const D := preload("res://sim/catalog.gd")
var highest := {}
@onready var rows = $Padding/Rows


func present(games: Array):
	for key in D.towers:
		highest[key] = 0
		for g in games:
			if not g:
				continue
			for b in g.guns:
				if b.type == key:
					highest[key] = maxi(b.level, highest[key])
		var btn = rows.get_node(key.capitalize() + "Skills")
		btn.visible = highest[key] >= D.data.tiers[0]
		btn.set_pressed_no_signal(false)
		_expand(false, key)


func _expand(open: bool, key: String):
	var button = rows.get_node(key.capitalize() + "Skills")
	button.get_node("Arrow").rotation = PI * 0.5 if open else 0.0
	for j in D.data.tiers.size():
		rows.get_node(key.capitalize() + "Tier" + str(j)).visible = open and highest[key] >= D.data.tiers[j]
