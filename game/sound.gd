## The scene contains 25 effects and three looping stereo renders of the
## editable MIDI scores in pipeline/music. Mixing is independent of game speed.
extends Node

const FADE_SECONDS := 0.92
const MENU := &"Menu"
const BRIEFING := &"Briefing"
const BATTLE := &"Battle"

var prefs := {}
var timers := {}
var inactive := false
var current := MENU
var energy := {MENU: 1.0, BRIEFING: 0.0, BATTLE: 0.0}
var before_fade := {}
var progress := 1.0
var attenuation := 1.0


func apply(settings):
	prefs = settings
	var level: float = prefs.sfx / 100.0 if prefs.sound and not inactive else 0.0
	for player in $Effects.get_children():
		player.volume_linear = level
	_mix_music()


func update(cue: StringName, quiet: bool, dt: float):
	# Interpolate power instead of amplitude. Snapshot all three weights to
	# keep the output continuous even if a second transition interrupts one.
	if cue != current:
		assert(cue in energy)
		current = cue
		before_fade = energy.duplicate()
		progress = 0.0
	var target := 0.46 if quiet else 1.0
	if progress >= 1.0 and attenuation == target:
		return
	attenuation = move_toward(attenuation, target, dt * 2.5)
	if progress < 1.0:
		progress = minf(1.0, progress + dt / FADE_SECONDS)
		var t := smoothstep(0.0, 1.0, progress)
		for key in energy:
			energy[key] = lerpf(before_fade[key], 1.0 if key == current else 0.0, t)
	_mix_music()


func _mix_music():
	var level: float = prefs.music * 0.01 * attenuation if prefs.sound and not inactive else 0.0
	for player: AudioStreamPlayer in $Score.get_children():
		var gain: float = level * sqrt(maxf(0.0, energy[player.name]))
		player.volume_linear = gain
		if gain > 0.00001:
			if player.stream_paused:
				player.stream_paused = false
			if not player.playing:
				player.play()
		elif player.playing:
			player.stream_paused = true


func _play(section: Node, key: String):
	var player: AudioStreamPlayer = section.get_node_or_null(key)
	if player and player.volume_linear > 0:
		player.play()


func _cue(name: String, group := "", timeout := 0):
	if not prefs or not prefs.sound or inactive:
		return
	if timeout > 0:
		var now := Time.get_ticks_msec()
		if timers.get(group, 0) > now:
			return
		timers[group] = now + timeout
	_play($Effects, name)


func click(low := false):
	_cue("click_low" if low else "click", "ui", 44)


func notice(warning := false):
	_cue("notice_low" if warning else "notice", "notice", 165)


func play(e):
	match e.kind:
		"shot":
			_cue(e.type, e.type, 34 if e.type == "gun" else 97)
		"demolish", "blast", "hitCore":
			_cue("orbital" if e.get("orbital") else "blast", "boom", 79)
		"aftershock", "tunnel", "shatter", "siren", "iceBreak", "thaw":
			_cue(e.kind, e.kind, 122)
		"kill":
			_cue("kill", "death", 97)
		"build", "construction", "upgrade", "repair":
			_cue("build", "built", 80)
		"sell":
			click(true)
		"pipe", "warning", "defeat":
			_cue(e.kind)
		"detected", "start":
			_cue("detected")
		"specialize", "clear", "collect", "discover", "blueprint":
			_cue("specialize")


func stop():
	inactive = true
	for section in [$Effects, $Score]:
		for player in section.get_children():
			player.stop()


func finish():
	# The audio driver retires stream references asynchronously. The clock
	# here also works during fast-forward, paused games and fixed-fps tests.
	stop()
	var until := Time.get_ticks_msec() + 90
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
