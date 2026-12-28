extends SceneTree
const D := preload("res://sim/catalog.gd")
const Battle := preload("res://sim/battle.gd")


func _init():
	call_deferred("start")


func start():
	var stage = load("res://tests/world.tscn").instantiate()
	root.add_child(stage)
	var w = stage.get_node("Battlefield")
	var args = OS.get_cmdline_user_args()
	var errors := 0
	for key in args.slice(1):
		var g = (
			Battle.restore(D.load_json("res://tests/late_basin.json"))
			if key in ["drill", "pipes"]
			else Battle.new(712, key)
		)
		if key in ["drill", "pipes"]:
			g.start_wave()
			for n in 260:
				g.step()
				if n < 251:
					g.drain()
		w.t = 0.0
		var ui = {
			"paths": key in ["drill", "pipes"],
			"grid": true,
			"underground": key == "pipes",
			"ui_delta": 1.0 / 60
		}
		w.reset(g)
		w.add_effects(g.drain())
		if key == "drill":
			w.rig.overview()
		elif key == "pipes":
			w.rig.layer_change(true, true)
		for i in 15:
			w.render(g, 1.0 / 60, ui)
			await process_frame
		var hit = w.surface_at(w.rig.project(Vector3(0, 1, 0)))
		if hit != D.HOME:
			push_error("No core hit " + str(hit))
			errors += 1
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var image = root.get_texture().get_image()
			print("FRAME ", key, " ", image.get_size(), " ", image.save_png(args[0] + "/w-" + key + ".png"))
	print("PASS world scenes, errors ", errors)
	quit(errors)
