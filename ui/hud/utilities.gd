extends "res://ui/control_panel.gd"
const Weapons := preload("res://sim/weapons.gd")
@export var charged_material: ShaderMaterial
@onready var waiting_material := $Orbital/Back.material as Material


func _ready():
	for card in $Lower.get_children():
		card.mouse_entered.connect(_hover.bind(card, true))
		card.mouse_exited.connect(_hover.bind(card, false))


func _hover(card, over):
	card.get_node("Base").material.set_shader_parameter("hover", over)


func select_card(id, active: bool):
	var b = $Lower.get_node(id)
	b.get_node("Base").material.set_shader_parameter("active", active)
	b.get_node("Icon").self_modulate = Color("70eaff" if active else "cfecff")
	ink(b.get_node("Label"), "70eaff" if active else "c6dce7")


func refresh(m, w):
	var g = m.game
	var pipe = m.underground
	$Orbital.visible = not pipe and not g.teaching
	$Lower/Routes.visible = not pipe
	$Lower/Dismantle.visible = not pipe and not g.teaching
	$Lower/Bend.visible = pipe
	$Lower/Erase.visible = pipe and not g.teaching
	$Lower/Top/Label.text = "还原" if w.rig.top_view else "俯视"
	select_card("Top", w.rig.top_view)
	select_card("Routes", m.prefs.paths)
	select_card("Dismantle", m.tool == "sell")
	select_card("Bend", m.vertical)
	select_card("Erase", m.erasing)
	$Lower/Bend/Icon.flip_v = m.vertical
	$Lower.offset_left = 70 if g.teaching else 0
	var ready_to_fire := Weapons.strike_issue(g).is_empty()
	var charge := 1.0 - clampf(g.strike_cd / float(D.data.weapons.pulse.cooldown), 0, 1)
	$Orbital/Back.material = charged_material if ready_to_fire else waiting_material
	$Orbital/Scope.self_modulate = Color("70eaff" if ready_to_fire else "7ba7be")
	$Orbital/Charge.material.set_shader_parameter("charge", charge)
	$Orbital/Charge.material.set_shader_parameter("available", ready_to_fire)
	$Orbital/Back.modulate = (
		Color(1.17, 1.28, 1.35) if m.tool == "pulse" or $Orbital.is_hovered() else Color.WHITE
	)
	$Orbital/Cooldown.visible = g.strike_cd > 0
	$Orbital/Cooldown.text = "冷却 %d 秒" % ceili(g.strike_cd)
	for key in ["ammo", "power"]:
		$Orbital.get_node(key + "Art").visible = g.strike_cd <= 0
		$Orbital.get_node(key + "Value").visible = g.strike_cd <= 0
		price_ink($Orbital.get_node(key + "Value"), g.stock[key] >= D.data.weapons.pulse[key], "ccf6ff")
