extends SceneTree
const D := preload("res://sim/catalog.gd")
const Battle := preload("res://sim/battle.gd")
const Profile := preload("res://game/profile.gd")
const Session := preload("res://game/session.gd")


func _init():
	call_deferred("start")


func start():
	var stage = load("res://tests/hud.tscn").instantiate()
	root.add_child(stage)
	var w = stage.get_node("Stage/Battlefield")
	var hud = stage.get_node("HUD")
	var args = OS.get_cmdline_user_args()
	var m = Session.new(Profile.new(""))
	for key in args.slice(1):
		var drill = key in ["drill", "pipes", "gun", "depot", "plant", "wave", "inventory", "tower", "skills"]
		var g = Battle.restore(D.load_json("res://tests/late_basin.json")) if drill else Battle.new(712, key)
		m.enter(g)
		m.tool = null
		m.selected = null
		m.panel = ""
		m.underground = key == "pipes"
		m.prefs.sound = false
		if key == "drill":
			g.sightings = {}
			g.start_wave()
			for k in 32:
				g.step()
			for id in g.sightings:
				m.profile.encounter(id, 10)
		if key == "mine":
			m.tool = "mine"
		if key == "core":
			m.selected = D.HOME
		w.reset(g)
		hud.refresh(m, w, 0, true)
		hud.frame_start(m, w)
		if key == "drill":
			w.rig.overview()
		elif key == "pipes":
			w.rig.layer_change(true, true)
		for j in 10:
			w.render(g, 1.0 / 60, m.world_state(1.0 / 60))
			hud.refresh(m, w, 1.0 / 60, j == 0)
			await process_frame
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var image = root.get_texture().get_image()
			print("FRAME ", key, " ", image.get_size(), " ", image.save_png(args[0] + "/hud-" + key + ".png"))
	print("PASS hud inspection")
	quit()
