## Verify that statically wired PCM samples survive the Godot importer exactly.
## The dummy audio driver also exercises the sound controls without device I/O.
extends "res://tests/driver.gd"


func run():
	app.set_process(false)
	var sound = app.sound
	var fx = sound.get_node("Effects")
	var score = sound.get_node("Score")
	var bytes := 0
	var clips := {}
	check(AudioServer.get_bus_effect(0, 0) is AudioEffectCompressor, "master compressor")
	for group in [fx, score]:
		check(AudioServer.get_bus_index(group.name) > 0, "mix bus " + group.name)
	for player in fx.get_children():
		var stream = player.stream as AudioStreamWAV
		check(stream != null and player.bus == fx.name, "route " + player.name)
		if not stream:
			continue
		var path: String = stream.resource_path
		check(not clips.has(path), "unique sample " + path)
		clips[path] = true
		check(
			stream.mix_rate == 44100 and stream.format == AudioStreamWAV.FORMAT_16_BITS and not stream.stereo,
			"PCM " + path
		)
		var source := FileAccess.get_file_as_bytes(path)
		var payload := source.slice(44)
		check(
			source.slice(36, 40).get_string_from_ascii() == "data" and payload == stream.data,
			"sample data " + path
		)
		bytes += payload.size()

	check(fx.get_child_count() == 21 and score.get_child_count() == 3, "21 effects, 3 scores")
	var durations := [96.0, 85.7142, 96.0]
	var bpms := [90, 112, 140]
	var channels := [9, 9, 10]
	for i in 3:
		var p = score.get_child(i)
		var stream = p.stream as AudioStreamOggVorbis
		check(stream != null and p.bus == &"Score", "streamed music " + p.name)
		if not stream:
			continue
		check(stream.loop and stream.loop_offset == 0, "whole loop " + p.name)
		check(absf(stream.get_length() - durations[i]) < 0.03, "full duration " + p.name)
		check(int(stream.bpm) == bpms[i], "tempo " + p.name)
		var src = FileAccess.open("res://pipeline/music/" + p.name.to_lower() + ".mid", FileAccess.READ)
		check(src != null, "MIDI source " + p.name)
		if src:
			src.big_endian = true
			check(
				(
					src.get_buffer(4).get_string_from_ascii() == "MThd"
					and src.get_32() == 6
					and src.get_16() == 1
				),
				"MIDI type 1"
			)
			check(src.get_16() == channels[i] + 1 and src.get_16() == 480, "instrument count, PPQ")
			src.close()
	var shot_fx = fx.get_node("gun")
	var menu = score.get_node("Menu")
	var prepare = score.get_node("Briefing")
	var fight = score.get_node("Battle")
	check(
		is_equal_approx(shot_fx.volume_linear, .56) and is_equal_approx(menu.volume_linear, .25),
		"initial gain"
	)
	check(menu.playing and not prepare.playing and not fight.playing, "menu starts before first input")
	sound.play({"kind": "shot", "type": "gun"})
	check(shot_fx.playing and sound.timers.has("gun"), "shot and limiter")
	key(KEY_ENTER)
	app._process(.2)
	check(sound.current == sound.MENU, "level selection uses menu cue")
	key(KEY_ENTER)
	app._process(.25)
	check(sound.current == sound.BRIEFING and prepare.playing and menu.playing, "tablet crossfade")
	check(prepare.volume_linear > 0 and menu.volume_linear > prepare.volume_linear, "two partial gains")
	var previous = prepare.volume_linear
	key(KEY_ESCAPE)
	app._process(.0)
	check(is_equal_approx(prepare.volume_linear, previous), "interrupt at same amplitude")
	app._process(.1)
	check(prepare.volume_linear < previous, "reverse fade")
	key(KEY_ENTER)
	for j in 4:
		app._process(.26)
	check(menu.stream_paused and is_equal_approx(prepare.volume_linear, .25), "only briefing plays")
	key(KEY_ENTER)
	app._process(.18)
	check(app.launched and sound.current == sound.BATTLE and fight.playing, "battle at launch")
	key(KEY_ESCAPE)
	for j in 5:
		app._process(.22)
	check(prepare.stream_paused and is_equal_approx(fight.volume_linear, .25), "battle reaches full level")
	var playback = fight.get_stream_playback()
	key(KEY_SPACE)
	app._process(.32)
	check(m.paused and is_equal_approx(fight.volume_linear, .25 * .46), "lower music under pause")
	key(KEY_SPACE)
	app._process(.32)
	check(fight.get_stream_playback() == playback, "resume without rewind")
	app.preference("music", 42)
	app.preference("sfx", 64)
	check(
		is_equal_approx(shot_fx.volume_linear, .64) and is_equal_approx(fight.volume_linear, .42),
		"separate gain"
	)
	key(KEY_M)
	check(not m.prefs.sound and shot_fx.volume_linear < .0001 and fight.stream_paused, "mute both buses")
	key(KEY_M)
	check(m.prefs.sound and is_equal_approx(fight.volume_linear, .42) and not fight.stream_paused, "unmute")
	check(fight.get_stream_playback() == playback, "same playhead after mute")
	app._set_background(true)
	check(fight.stream_paused, "suspend")
	app._set_background(false)
	check(fight.get_stream_playback() == playback and not fight.stream_paused, "resume")
	app.open_menu()
	for j in 4:
		app._process(.25)
	check(sound.current == sound.MENU and menu.playing and fight.stream_paused, "return to menu")
	sound.stop()
	check(not shot_fx.playing and not menu.playing and not fight.playing, "shutdown")
	print("Verified ", clips.size(), " effects with ", bytes, " PCM bytes and 3 MIDI-derived loops")
