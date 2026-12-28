## Run after the camera lands. Every offset is measured against this frame's
## finished layout so a resize, an open panel or a moving dock can coexist.
extends Node

@export_range(0.2, 1.0, 0.01) var duration := 0.50
@onready var dashboard: Control = get_parent()
@onready var upper := [$"../StatusBar", $"../Threat", $"../Contacts", $"../Boss", $"../Streak", $"../Paused"]
@onready var lower := [$"../Dock", $"../Radar", $"../Utilities", $"../Guide/Radio", $"../Pipe", $"../Tool"]
@onready var dock: Control = $"../Dock"
var active := false
var elapsed := 0.0
var opacity := 1.0
var rest_y := {}


func begin():
	elapsed = 0.0
	active = true


func restore_layout():
	for item in rest_y:
		item.position.y = rest_y[item]
	rest_y.clear()


func finish():
	restore_layout()
	active = false
	opacity = 1.0
	$"../Labels".modulate.a = 1.0
	$"../Guide".modulate.a = 1.0


func advance(dt: float, reduced: bool):
	if not active:
		return
	elapsed += dt
	if reduced or elapsed >= duration - 1e-6:
		finish()
		return
	var t := elapsed / duration
	var travel := (1.0 - t) * (1.0 - t) * (1.0 + 0.55 * t)
	for item in upper:
		rest_y[item] = item.position.y
		var height: float = item.position.y + item.size.y * item.scale.y + 3.0
		item.position.y -= height * travel
	for item in lower:
		rest_y[item] = item.position.y
		var margin := 54.0 if item == dock else 10.0
		item.position.y += (dashboard.size.y - item.position.y + margin) * travel
	opacity = smoothstep(0.06, 0.88, t)
	$"../Labels".modulate.a = opacity
	$"../Guide".modulate.a = opacity
