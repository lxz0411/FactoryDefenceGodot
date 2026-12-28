extends "res://ui/control_panel.gd"


func present(m):
	var lesson = m.restart_mode in ["academy", "range"]
	$Question.text = "重玩" + D.data.stages[m.restart_mode].name + "？" if lesson else "重新开始远征？"
	$Detail.text = "将重新开始本关，保留已解锁关卡和其他存档。" if lesson else "开始战役后将覆盖本关存档，重新生成矿藏与外围地形。"
	$Footer/Confirm/Text.text = "重玩教学关" if lesson else "重新开局"
