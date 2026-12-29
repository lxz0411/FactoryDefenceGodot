extends "res://ui/control_panel.gd"
signal setting(key: String, value)
const QUALITY := ["auto", "high", "low"]
var manual_saved := false


func present(m):
	manual_saved = false
	size.y = 719 if m.in_menu else 779
	$Saves.visible = not m.in_menu
	$Commands/Restart.visible = not m.in_menu
	$Commands/Restart/Caption.text = "重玩教学关" if m.game.teaching else "重新开局"
	$Footer/Title.visible = not m.in_menu
	$Footer/Resume.position.x = 25 if m.in_menu else 306
	$Footer/Resume.size.x = 582 if m.in_menu else 301
	$Footer/Resume/Text.text = "关闭设置" if m.in_menu else "返回游戏"
	refresh_settings(m)


func refresh_settings(m):
	$Commands/Fullscreen.visible = not OS.has_feature("mobile")
	var full = get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	$Commands/Fullscreen/Caption.text = "退出全屏" if full else "进入全屏"
	$Commands/Fullscreen/Symbol.texture = Read.icon("shrink" if full else "expand")
	$Quality.select(QUALITY.find(m.prefs.quality))
	for row in [$Grid, $Labels, $Reduced, $Sound, $GM]:
		var active = m.prefs[row.get_meta("key")]
		row.set_pressed_no_signal(active)
		row.get_node("Border").color = Color("469aad" if active else "324759")
		row.get_node("Inside").color = Color("175467" if active else "08141f")
		row.get_node("Thumb").position.x = 534 if active else 508
		row.get_node("Thumb").color = Color("7aeaff" if active else "658094")
	for key in ["music", "sfx"]:
		var row = get_node(key.capitalize())
		row.get_node("Slider").set_value_no_signal(m.prefs[key])
		row.get_node("Amount").text = str(m.prefs[key]) + "%"
	var status := "各关进度独立保存。"
	if not m.in_menu:
		if manual_saved:
			status = "已手动保存　·　" + m.profile.updated
		elif m.profile.bookmark:
			status = "上次手动保存　" + str(m.profile.bookmark.get("updated", ""))
		else:
			status = "自动保存已开启，手动存档可单独读取。"
	$Status.text = m.profile.display_name() + "　/　" + status if m.profile.available else "本地存储不可用，关闭游戏会丢失进度。"
	ink($Status, ("77f3c4" if manual_saved else "91adbf") if m.profile.available else "ffb68a")


func _select_quality(index: int):
	setting.emit("quality", QUALITY[index])


func _toggle(toggled: bool, key: String):
	setting.emit(key, toggled)


func _volume(amount: float, key: String):
	setting.emit(key, roundi(amount))
