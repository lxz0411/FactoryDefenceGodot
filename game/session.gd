## Lessons temporarily override the dock without changing stored player preferences.
extends RefCounted
const D := preload("res://sim/catalog.gd")
const Lesson := preload("res://sim/lesson.gd")
const Battle := preload("res://sim/battle.gd")

var profile
var prefs: Dictionary
var game
var in_menu := true
var levels := false
var modal := ""
var page = 0
var restart_mode := ""
var atlas := "crawler"
var players
var course_prefs := {}
var speed := 1
var paused := false
var watch := false
var selected = null
var panel := ""
var tool = null
var pointer = null
var mouse_position := Vector2.INF
var touch_input := OS.has_feature("mobile")
var hover = null
var preview := {}
var drag := {}
var last_motion := 0
var underground := false
var pipe_anchor = null
var erasing := false
var vertical := false
var anchor:
	get:
		return pipe_anchor if pipe_anchor != null else drag.get("pipe_start")


func _init(data):
	profile = data
	prefs = profile.prefs
	game = Battle.new()
	atlas = D.bugs.keys()[0]


func enter(g, menu := false, resume := false):
	game = g
	if not prefs.gm:
		g.end_instant_refits()
	watch = false
	in_menu = menu
	if not menu:
		levels = false
	paused = resume and g.phase == "combat"
	speed = 1
	hover = null
	pointer = null
	mouse_position = Vector2.INF
	last_motion = Time.get_ticks_msec()
	Lesson.remember(g)


func save_preferences():
	return profile.save_preferences(course_prefs)


func save():
	if in_menu:
		return true
	return profile.save(game)


func restore_dock():
	prefs.merge(course_prefs, true)
	course_prefs = {}


func prepare_lesson():
	if not course_prefs:
		course_prefs = {"dockHidden": prefs.dockHidden, "paths": prefs.paths}
	prefs.dockHidden = false
	prefs.paths = true


func acknowledge(key):
	if not key or key != game.guide_pending:
		return false
	game.guide_read = key
	game.guide_pending = null
	return true


func world_state(delta: float) -> Dictionary:
	var goal := Lesson.goal(game) if game.teaching and not watch and not underground and tool else {}
	return {
		"hover": hover,
		"selected": selected,
		"tool": tool,
		"preview": preview,
		"underground": underground,
		"anchor": anchor,
		"erasing": erasing,
		"grid": underground or (not watch and prefs.grid),
		"paths": not watch and not underground and prefs.paths,
		"ui_delta": delta,
		"logistics": panel == "inventory",
		"guide_tile": goal.get("at") if goal.get("tool") == tool else null
	}
