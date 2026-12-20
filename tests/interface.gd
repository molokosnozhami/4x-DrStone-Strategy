extends SceneTree

func _init() -> void:
	run.call_deferred()

func run() -> void:
	print("Starting atlas scene")
	var scene = load("res://scenes/atlas.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	snapshot("MENU")
	click_button(scene.ui,"Новая игра")
	await process_frame
	await process_frame
	snapshot("SETUP")
	click_button(scene.ui,"Открыть атлас   →")
	await process_frame
	var first: int = scene.game.me.pos
	assert(scene.map.pick(scene.map.camera.unproject_position(scene.game.grid.point(first)))==first)
	click_button(scene.ui,"Основать поселение")
	click_button(scene.ui,"Хозяйство    B")
	scene.order("saw",false)
	scene.resume()
	click_button(scene.ui,"Наука    N")
	await process_frame
	await process_frame
	click_button(scene.page,"Парус")
	assert(scene.game.me.target=="sail")
	scene.order("fire",true)
	scene.diplomacy()
	scene.command.diplomacy(1)
	scene.command.army()
	scene.command.warehouses()
	scene.command.specialist(scene.game.s.heroes[0])
	await process_frame
	await process_frame
	snapshot("HERO")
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
	await process_frame
	await process_frame
	snapshot("DISCOVERY")
	scene.load_game(0)
	assert(scene.game.s.turn==4)
	scene.map.camera.size=36
	scene.map.position_camera()
	scene.map.camera.size=15
	scene.map.position_camera()
	await process_frame
	await process_frame
	assert(scene.game.me.target=="sail")
	snapshot("VIEW")
	scene.menu()
	scene.queue_free()
	await process_frame
	print("ATLAS_UI_OK")
	quit()

func click_button(root_node: Control, title: String) -> void:
	for node in root_node.find_children("*","Button",true,false):
		if node.text==title and node.is_visible_in_tree() and not node.disabled:
			node.pressed.emit()
			return
	assert(false,"Missing button "+title)

func snapshot(tag: String) -> void:
	if DisplayServer.get_name()!="headless":
		var picture = root.get_texture().get_image()
		picture.resize(1104,690)
		var jpg := Marshalls.raw_to_base64(picture.save_jpg_to_buffer(.87))
		for i in range(0,jpg.length(),3200): print(tag," ",jpg.substr(i,3200))
