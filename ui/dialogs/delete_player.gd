extends "res://ui/control_panel.gd"


func present(m):
	var number: int = m.page.number
	$Question.text = "删除 %02d 号存档？" % number
	$Player.text = m.page.callsign
	var playing: bool = not m.in_menu and m.profile.number == number
	$Detail.text = ("该玩家的关卡进度、手动存档、图鉴和设置将永久删除。\n" + ("当前战局将结束，" if playing else "") + "其他玩家的存档不受影响。")
	$Footer/Cancel.grab_focus()
