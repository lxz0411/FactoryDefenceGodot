extends "res://ui/control_panel.gd"


func present(m):
	var battle = m.profile.unfinished(m.page)
	$Stage.text = D.data.stages[m.page].name
	$Status.text = "第 %d 波　·　%s" % [battle.plan.wave, "战斗中" if battle.phase == "combat" else "备战中"]
	$Footer/Continue.grab_focus()


func navigate(direction: int):
	var button = $Footer/Restart if direction < 0 else $Footer/Continue
	button.grab_focus()
