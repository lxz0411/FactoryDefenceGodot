## Coordinates and timing match the source SVG and academy.css.
extends Control

const CALM := preload("res://assets/hud/officer.png")
const ALERT := preload("res://assets/hud/officer_alert.png")
const ART := Vector2(170.0, 188.0)
const EYE_PIVOT := Vector2(98.0, 84.0)


func _ready():
	resized.connect(_fit)
	_fit()


func _fit():
	# Only the eye layer deforms. Never stretch the face to fill a narrow display.
	var factor := minf(size.x / ART.x, (size.y - 3.0) / ART.y)
	$Officer.size = ART * factor
	$Officer.position = Vector2((size.x - $Officer.size.x) * 0.5, size.y - $Officer.size.y)
	$Officer/Eyes.pivot_offset = EYE_PIVOT * factor
	$Officer/Lids.scale = Vector2.ONE * factor


func transmit(alert: bool, seconds: float, reduced: bool):
	var base := ALERT if alert else CALM
	if $Officer.texture != base:
		$Officer.texture = base
		$Phosphor.color = Color("ff8155") if alert else Color("58d8ff")
	var phase := fposmod(seconds, 6.5) / 6.5
	var closed := smoothstep(0.42, 0.434, phase) - smoothstep(0.434, 0.45, phase)
	var shut := 0.0 if reduced else closed
	var lashes := smoothstep(0.72, 0.97, shut)
	$Officer/Eyes.scale.y = 1.0 - 0.91 * shut
	$Officer/Eyes.self_modulate.a = 1.0 - lashes
	$Officer/Lids.visible = lashes > 0
	$Officer/Lids.modulate.a = lashes
