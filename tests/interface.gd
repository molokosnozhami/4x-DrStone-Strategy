extends SceneTree

func _init() -> void:
	run.call_deferred()

func run() -> void:
	print("Starting atlas scene")
	var scene = load("res://scenes/atlas.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.setup_run()
	await process_frame
	scene.new_game()
	await process_frame
	var first: int = scene.game.me.pos
	assert(scene.map.pick(scene.map.camera.unproject_position(scene.game.grid.point(first)))==first)
	scene.found()
	scene.economy()
	scene.order("saw",false)
	scene.science()
	scene.order("fire",true)
	scene.diplomacy()
	scene.guide()
	scene.pause()
	scene.slots()
	scene.settings()
	scene.about()
	scene.resume()
	scene.end_turn()
	scene.end_turn()
	scene.end_turn()
	assert(scene.game.me.built.has("saw") and scene.game.me.known.has("fire"))
	scene.load_game(0)
	assert(scene.game.s.turn==4)
	scene.map.camera.size=36
	scene.map.position_camera()
	scene.map.camera.size=15
	scene.map.position_camera()
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":
		var picture = root.get_texture().get_image()
		picture.resize(960,600)
		var jpg := Marshalls.raw_to_base64(picture.save_jpg_to_buffer(.82))
		for i in range(0,jpg.length(),3200): print("VIEW ",jpg.substr(i,3200))
	scene.menu()
	scene.queue_free()
	await process_frame
	print("ATLAS_UI_OK")
	quit()
