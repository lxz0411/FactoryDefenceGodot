## One reusable track. Unit classes use the sizes and colours of the HUD
## reference. Preserve at least one device pixel when an enemy is still alive.
extends Control

enum Kind { ORDINARY, ELITE, BOSS, STRUCTURE }
enum Debuff { ARMOR_DOWN = 1, RESISTANCE_DOWN = 2 }
@export var dimensions: Array[Vector2]
@export var minimum_heights: PackedFloat32Array
@export var boss_ramp: Texture2D
@export var flat_ramp: Texture2D

@onready var normal_ramp: Texture2D = $Fill.texture
@onready var fill: TextureRect = $Fill
@onready var edge: ColorRect = $Edge
@onready var track: ColorRect = $Body
@onready var debuffs: HBoxContainer = $Debuffs
var kind := -1
var effects := -1
var badge_size := 0.


## One bit per status, independently of how many weapons have applied it.
## Add future icons to the same row using a matching debuff metadata bit.
static func status_bits(enemy) -> int:
	var flags := Debuff.ARMOR_DOWN if enemy.get("armorBreak", 0) > 0 else 0
	if enemy.get("acid"):
		flags |= Debuff.ARMOR_DOWN | Debuff.RESISTANCE_DOWN
	return flags


func update_health(style: int, ratio: float, pixel: float, paint: Color, marks := 0):
	var side := maxf(15., 13. * pixel)
	if effects != marks or (marks and badge_size != side):
		effects = marks
		debuffs.visible = marks != 0
		if marks:
			badge_size = side
			for badge in debuffs.get_children():
				badge.visible = (marks & int(badge.get_meta("debuff"))) != 0
				badge.custom_minimum_size = Vector2.ONE * side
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
