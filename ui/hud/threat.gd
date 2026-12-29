extends "res://ui/control_panel.gd"

@export var combat_material: ShaderMaterial
@onready var ready_material := $Body.material as Material


func refresh(m):
	var wave := Read.wave(m.game)
	visible = not wave.is_empty()
	if not visible:
		return
	var col := "ff8054" if wave.combat or wave.urgent else "73efca"
	$Index.text = "%02d" % wave.wave
	$Limit.text = "/ " + (str(wave.limit) if wave.limit else "∞")
	$Limit.offset_left = 151 if wave.wave > 99 else 134
	$State.text = "● " + wave.phase
	ink($State, col)
	$Edge.color = Color(col)
	$Preview/Side.text = wave.direction
	$Preview/Name.text = wave.who
	$Preview/Count.text = ("共 " if m.game.plan.mix.size() > 1 else "× ") + str(wave.count)
	$Preview.disabled = m.game.guided
	$Preparation.visible = not wave.combat
	$Preparation/Clock.text = wave.clock
	ink($Preparation/Clock, col)
	$Preparation/Meter.scale.x = wave.fraction
	$Preparation/Meter.color = Color(col)
	$Preparation/Launch.disabled = m.paused
	$Preparation/Launch.modulate = (
		Color("888888")
		if m.paused
		else (Color(1.13, 1.13, 1.13) if $Preparation/Launch.is_hovered() else Color.WHITE)
	)
	$Preparation/Launch/Title.text = "立刻出怪" if m.game.teaching else D.data.controls.startWave.name
	$Preparation/Launch/Title.position.x = 34 if m.game.teaching else 12
	$Preparation/Launch/Bonus.visible = not m.game.teaching
	$Preparation/Launch/Metal.visible = not m.game.teaching
	$Preparation/Launch/Bonus.text = "+" + Read.number(wave.bonus)
	$Combat.visible = wave.combat
	$Body.material = combat_material if wave.combat else ready_material
	size.y = 139 if wave.combat else 149
	$Combat/Bar.material.set_shader_parameter("ratio", wave.fraction)
	$Combat/Left.text = "剩余敌人　%d / %d" % [wave.left, wave.count]
	$Sequence.visible = wave.limit > 0
	for segment in $Sequence.get_children():
		var n = segment.get_index() + 1
		segment.visible = n <= wave.limit
		segment.color = Color(col if n == wave.wave else ("5792a8" if n < wave.wave else "284258"))
