extends Control
signal action(command: String)
const D := preload("res://sim/catalog.gd")
const SOUND_ON := preload("res://assets/hud/icons/audio.png")
const SOUND_OFF := preload("res://assets/hud/icons/mute.png")
@onready var selected: Button = $Operations/Levels
@onready var lit_color: Color = $Operations/Levels/Pointer.color
@onready var idle_color: Color = $Operations/Atlas/Pointer.color


func _ready():
	resized.connect(_layout)
	_layout()


func _layout():
	var tall := size.aspect() < 0.95
	var heading_width := minf(size.x * 0.78, size.y * 0.47) if tall else minf(504, size.x * 0.41)
	$Heading.scale = Vector2.ONE * heading_width / 504.0
	$Heading.position = (
		Vector2((size.x - heading_width) * 0.5, size.y * 0.13)
		if tall
		else Vector2(size.x * 0.0725, size.y * 0.5 - 224)
	)
	var width := minf(size.x * 0.846, size.y * 0.505) if tall else minf(486, size.x * 0.41)
	var unit := width / 486.0
	$Operations.scale = Vector2.ONE * unit
	$Operations.position = (
		Vector2((size.x - width) * 0.5 - 5, size.y * 0.60)
		if tall
		else Vector2(size.x * 0.0653, minf(size.y * 0.5 - 5, size.y * 0.954 - 36 - unit * 283))
	)
	var row := size.y * 0.078 / unit
	for j in $Operations.get_child_count():
		var control = $Operations.get_child(j)
		var h: float = row * (1 if j == 0 else 0.84) if tall else (76.0 if j == 0 else 63.0)
		control.position.y = row * j if tall else [0, 80, 150, 220][j]
		control.size.y = h
		control.get_node("Pointer").position.y = h * 0.5 - 7.5
		control.get_node("Caption").size.y = h
		control.get_node("Hint").size.y = h
		control.get_node("Caption").add_theme_font_size_override("font_size", 29 if tall else 27)
		control.get_node("Hint").add_theme_font_size_override("font_size", 17 if tall else 16)
	$Saving.position = (
		Vector2(size.x * 0.5 - 103, size.y * 0.968 - 21)
		if tall
		else Vector2(size.x * 0.043, size.y * 0.954 - 21)
	)
	$Saving/Caption.add_theme_font_size_override("font_size", 17 if tall else 14)
	$System/Help/Caption.visible = not tall
	$System/Settings/Caption.visible = not tall
	for j in 3:
		var button = $System.get_child(j)
		button.position.x = (108 + 82 * j) if tall else [0, 70, 218][j]
		button.size.x = 55 if tall else (48 if j == 0 else 126)


func refresh(profile):
	if profile.number:
		$Operations/Levels/Hint.text = D.data.stages[profile.recommended()].name
		$Saving/Caption.text = (profile.display_name() + ("　·　自动保存" if profile.available else "　·　存储不可用"))
	else:
		$Operations/Levels/Hint.text = "请先选择玩家"
		$Saving/Caption.text = "未选择玩家"
	$System/Sound/Icon.texture = SOUND_ON if profile.prefs.sound else SOUND_OFF


## Keep the last selection across row gaps, focus transfers and modal refreshes.
## Only change the artwork. Moving a hovered Button can make it exit itself.
func _highlight(index: int):
	var next: Button = $Operations.get_child(index)
	if next.disabled or selected == next:
		return
	var previous = selected
	selected = next
	if previous.has_focus():
		selected.grab_focus()
	for j in $Operations.get_child_count():
		var button = $Operations.get_child(j)
		var active: bool = j == index
		button.get_node("Pointer").color = lit_color if active else idle_color
		button.get_node("Shine").visible = active
		button.get_node("Arrow").visible = active


func _on_action(command):
	action.emit(command)
