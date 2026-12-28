## One reusable track. Unit classes use the sizes and colours of the HUD
## reference. Preserve at least one device pixel when an enemy is still alive.
extends Control

enum Kind { ORDINARY, ELITE, BOSS, STRUCTURE }
@export var dimensions: Array[Vector2]
@export var minimum_heights: PackedFloat32Array
@export var boss_ramp: Texture2D
@export var flat_ramp: Texture2D

@onready var normal_ramp: Texture2D = $Fill.texture
@onready var fill: TextureRect = $Fill
@onready var edge: ColorRect = $Edge
@onready var track: ColorRect = $Body
@onready var cracked: TextureRect = $Cracked
var kind := -1


func update_health(style: int, ratio: float, pixel: float, paint: Color, broken := false):
	cracked.visible = broken
	if broken:
		var side := maxf(22, 18 * pixel)
		cracked.offset_left = -side * 0.5
		cracked.offset_right = side * 0.5
		cracked.offset_top = -3 - side
	if kind != style:
		kind = style
		track.color = Color("290e14ea") if kind == Kind.STRUCTURE else Color("230f16")
		edge.color = (
			Color("ffae4caa")
			if kind == Kind.BOSS
			else (Color("071825") if kind == Kind.STRUCTURE else Color("140912df"))
		)
		fill.texture = (
			normal_ramp if kind == Kind.ORDINARY else (boss_ramp if kind == Kind.BOSS else flat_ramp)
		)
	var desired := dimensions[kind]
	desired.y = maxf(desired.y, minimum_heights[kind] * pixel)
	size = desired
	fill.modulate = Color("ff3258") if kind == Kind.ELITE else paint
	var alive := ratio > 0 and kind != Kind.STRUCTURE
	fill.scale.x = clampf(ratio, pixel / size.x if alive else 0.0, 1.0)
