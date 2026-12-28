extends "res://ui/control_panel.gd"
const WINGS := preload("res://assets/hud/badges/victory.svg")
const BREACH := preload("res://assets/hud/badges/loss.svg")


func present(m):
	var g = m.game
	var win = g.phase == "victory"
	var glow = "63edfa" if win else "ff724f"
	$Stage.text = D.data.stages[g.mode].name
	ink($Stage, glow)
	$Pin.self_modulate = Color(glow)
	$Edge.color = Color(glow)
	$Beam0.color = Color(glow, 0.5)
	$Beam1.color = Color(glow, 0.5)
	$Badge.texture = WINGS if win else BREACH
	$Glow.material.set_shader_parameter("victory", win)
	var rows := []
	$Title.text = "防线坚守成功" if win else "核心已失守"
	$Info.text = (
		"已击退 %d 波虫潮，前哨基地恢复通讯。" % g.wave
		if win
		else "第 %d 波突破了防线。" % g.wave + ("可返回本波开始前重新布防。" if g.checkpoint else "")
	)
	rows = [
		["已守波次", maxi(0, g.wave - (0 if win else 1))],
		["累计歼敌", g.kills],
		["发现虫巢", "%d / %d" % [g.known.size(), g.nests.size()]]
	]
	for i in 3:
		var cell = get_node("Result" + str(i))
		cell.get_node("Label").text = rows[i][0]
		cell.get_node("Value").text = str(rows[i][1])
	$Footer/Endless.visible = win
	$Footer/Retry.visible = not win and g.checkpoint != null
	var width = 188 if g.checkpoint or win else 297
	$Footer/Levels.size.x = width
	$Footer/Restart.size.x = width
	$Footer/Restart.position.x = width + 35
