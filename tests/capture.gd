extends SceneTree


func _init():
	call_deferred("start")


func start():
	var args = OS.get_cmdline_user_args()
	var stage = load("res://" + args[0]).instantiate()
	root.add_child(stage)
	if args.size() > 2 and args[0] == "tests/front.tscn":
		var profile = preload("res://game/profile.gd").new("")
		stage.get_node("Title").refresh(profile)
		stage.get_node("Title").visible = args[2] == "title"
		if args[2] == "levels":
			stage.get_node("LevelSelect").visible = true
			stage.get_node("LevelSelect").open(profile)
		elif args[2] == "deploy":
			stage.get_node("Deployment").visible = true
			stage.get_node("Deployment").open("academy")
	for j in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var img = root.get_texture().get_image()
	print("FRAME ", img.get_size(), " -> ", args[1], " ", img.save_png(args[1]))
	quit()
