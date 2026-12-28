extends "res://ui/control_panel.gd"


func present(m):
	$Header/Tier.text = D.data.ranks[m.page] + "单位"
	$Record.present(m.page, false, m.prefs)
