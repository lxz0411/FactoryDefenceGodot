extends "res://ui/control_panel.gd"
const Lesson := preload("res://sim/lesson.gd")
@onready var groups = $Tray/Groups
@onready var lineup = $Tray/Groups/Frontline
@onready
var sections := [$Tray/Groups/Industry, $Tray/Groups/Frontline/Defense, $Tray/Groups/Frontline/Support]
const SHORT_LESSONS := {
	"academy": ["gun", "mine", "ammo", "pipe", "foundry", "beacon", "wall"],
	"range": ["mine", "ammo", "power", "pipe", "gun", "arc", "mortar", "rail"]
}
var cards := {}
var compact := false
var tall := false
const SLIDE_SECONDS := 0.26
var hidden_dock := false
var travel := -1.0
var floor_y := 0.0


func _ready():
	for section in sections:
		for card in section.get_node("Cards").get_children():
			cards[card.get_meta("tool")] = card
			card.mouse_entered.connect(_hover.bind(card, true))
			card.mouse_exited.connect(_hover.bind(card, false))


func _hover(card: Button, inside: bool):
	card.get_node("Base").material.set_shader_parameter("hover", inside)
	card.get_node("Model").position.y = (7 if tall else (6 if compact else 12)) - (3 if inside else 0)


# One reversible timeline for the tray and handle. Repeated layout passes,
# changing tool selection and window resizes must never restart this motion.
func advance_slide(dt: float) -> bool:
	if travel < 0.0:
		return false
	var next := move_toward(travel, 1.0 if hidden_dock else 0.0, dt / SLIDE_SECONDS)
	if next == travel:
		return false
	travel = next
	_place()
	return true


func _place():
	position.y = floor_y - size.y * (1.0 - smoothstep(0.0, 1.0, travel))
	$Tray.visible = travel < 1.0 or not hidden_dock


func arrange(screen: Vector2, hidden: bool, reduced: bool):
	var portrait := screen.x < 795
	tall = portrait or screen.aspect() < 0.95
	compact = screen.y < 784 or (portrait and screen.y < 1152)
	hidden_dock = hidden
	var stacked = tall and not single_line
	if travel < 0.0 or reduced:
		travel = 1.0 if hidden else 0.0
	floor_y = screen.y
	var h := 106.0 if compact else 163.0
	var width := minf(screen.x - (440 if screen.x < 1408 else 495), 1190)
	if tall:
		width = minf(screen.x - 20, 894)
		h = 128 if single_line else 236
	elif screen.x < 1162:
		width = screen.x - 38
	$Handle/Toggle/Label.text = "展开设施" if hidden else "收起设施"
	$Handle/Toggle/Icon.texture = Read.icon("up" if hidden else "down")
	size = Vector2(width, h)
	position.x = roundf((screen.x - width) * 0.5)
	_place()
	groups.vertical = stacked
	groups.offset_top = 8 if tall else 0
	groups.offset_bottom = -8 if tall else -10
	groups.offset_left = 8 if tall else 12
	groups.offset_right = -groups.offset_left
	var gap := 5 if tall else (6 if screen.x < 1240 else 14)
	groups.add_theme_constant_override("separation", gap)
	lineup.add_theme_constant_override("separation", gap)
	$Handle.scale = Vector2.ONE * (1.24 if tall else 1.0)
	$Handle.position.x = (size.x - $Handle.size.x * $Handle.scale.x) * 0.5
	$Handle.position.y = -42 if tall else -30
	for section in sections:
		var row = section.get_node("Cards")
		var head_height := 0 if tall else (22 if compact else 32)
		for item in ["Strip", "Rim", "Icon", "Title", "Line"]:
			section.get_node(item).visible = not tall
		section.get_node("Strip").offset_bottom = head_height
		section.get_node("Title").size.y = head_height
		section.get_node("Icon").position.y = (head_height - 18) * 0.5
		section.get_node("Line").offset_top = head_height * 0.5
		section.get_node("Line").offset_bottom = head_height * 0.5 + 1
		row.offset_top = head_height
		for card in row.get_children():
			var label = card.get_node("Name")
			var art = card.get_node("Model")
			var tiny := compact or width < 839
			font_size(label, 13 if tiny else 14)
			var y := 56 if tall else (39 if compact else 72)
			art.offset_top = 7 if tall else (6 if compact else 12)
			art.offset_bottom = art.offset_top + (52 if tall else (37 if compact else 56))
			label.position.y = y
			card.get_node("Cost").position.y = y + 20
			card.get_node("Metal").position.y = y + 25
			card.get_node("Key").visible = true


var single_line := false


func refresh(m):
	var g = m.game
	var goal = Lesson.goal(g) if g.teaching else {}
	var active = goal.get("tool") if g.teaching and not g.guide_pending else null
	var screen := get_viewport_rect().size
	single_line = g.teaching and screen.x < 795 and screen.y < 1152
	var stacked = (screen.x < 795 or screen.aspect() < 0.95) and not single_line
	var front := 0
	for section in sections:
		var units := 0
		for card in section.get_node("Cards").get_children():
			var key = card.get_meta("tool")
			var pipe = key == "pipe"
			card.visible = (pipe or g.equipped(key)) and (not single_line or key in SHORT_LESSONS[g.mode])
			if not card.visible:
				continue
			units += 1
			var chosen = m.underground if pipe else m.tool == key
			var locked = g.teaching and active != key and not (pipe and m.underground)
			var recommended = g.teaching and not m.tool and not m.underground and active == key
			var price = D.rules.pipePrice if pipe else D.types[key].cost
			card.get_node("Base").material.set_shader_parameter("active", chosen)
			card.get_node("Base").material.set_shader_parameter("recommended", recommended)
			card.get_node("Star").visible = recommended
			card.modulate.a = 0.54 if locked else 1.0
			card.get_node("Model").self_modulate = Color("8c9aa4") if price > g.stock.metal else Color.WHITE
			price_ink(card.get_node("Cost"), g.stock.metal >= price, "c4dcea")
			ink(card.get_node("Name"), "74edfc" if chosen else "edf6ff")
		section.visible = units > 0
		if section != sections[0]:
			front += units
		var ratio := 1.0 if stacked and section == sections[0] else float(maxi(1, units))
		if section.size_flags_stretch_ratio != ratio:
			section.size_flags_stretch_ratio = ratio
	lineup.size_flags_stretch_ratio = 1.0 if stacked else float(maxi(1, front))
	$Handle/Surface.visible = m.underground
	$Handle/Toggle.position.x = 138 if m.underground else 73.5
	$Handle/Surface.position.x = 9
