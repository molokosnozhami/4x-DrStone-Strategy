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
	click_button(scene.ui,"Империя силы")
	assert(scene.opts.player==2)
	click_button(scene.ui,"Американская наука")
	assert(scene.opts.player==1)
	click_button(scene.ui,"Царство науки")
	assert(scene.opts.player==0)
	click_button(scene.ui,"Открыть атлас   →")
	await process_frame
	var first: int = scene.game.me.pos
	await create_timer(.55).timeout
	await process_frame
	snapshot("CLOSE")
	assert(scene.compact)
	check_projection(scene)
	var contact: Dictionary=scene.game.s.heroes.filter(func(h): return h.wake==1 and scene.game.me.visible.has(h.pos))[0]
	scene.select(contact.pos,false)
	click_button(scene.ui,scene.game.eco.people[contact.id].name)
	assert(scene.modal!=null)
	scene.center()
	var mini=scene.ui.find_children("*","Control",true,false).filter(func(node): return node.get_script()==preload("res://scripts/ui/minimap.gd"))[0]
	assert(mini.local)
	var touch:=InputEventMouseButton.new()
	touch.button_index=MOUSE_BUTTON_RIGHT
	touch.pressed=true
	mini._gui_input(touch)
	assert(not mini.local)
	await process_frame
	mini._gui_input(touch)
	assert(mini.local)
	var canvas: Image=scene.map.terrain
	assert(canvas.get_pixel(0,0).r==0.0)
	assert(canvas.get_pixel(first%scene.game.grid.width,first/scene.game.grid.width).r==1.0)
	click_button(scene.ui,"[G]  Сетка")
	assert(scene.map.show_grid)
	await process_frame
	scene.toggle_grid()
	click_button(scene.ui,"[Tab]  Панели")
	assert(not scene.compact)
	click_button(scene.ui,"Свернуть")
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
	scene.command.train("warrior")
	assert(scene.game.me.units.size()==1)
	scene.command.select_unit(scene.game.me.units[0].uid)
	assert(scene.game.me.role=="warrior")
	scene.command.select_unit(0)
	assert(scene.game.me.role=="scout")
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
	scene.map.camera.size=7.6
	scene.map.position_camera()
	await process_frame
	await process_frame
	assert(scene.game.me.target=="sail")
	await create_timer(.75).timeout
	await process_frame
	snapshot("VIEW")
	test_different_modes(scene)
	await process_frame
	await process_frame
	scene.menu()
	scene.soundtrack.silence()
	await create_timer(.4).timeout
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
	if DisplayServer.get_name()=="headless": return
	var picture: Image=root.get_texture().get_image()
	assert(not picture.is_empty() and picture.get_width()>=800)
	if OS.get_environment("ATLAS_CAPTURES")!="":
		picture.save_png(OS.get_environment("ATLAS_CAPTURES").path_join(tag+".png"))

func check_projection(scene: Node) -> void:
	var world: Node3D=scene.map
	var heading: float=world.yaw
	for angle in [0.,1.5,3.8]:
		world.yaw=angle
		world.position_camera()
		for i in scene.game.grid.disk(scene.game.me.pos,1):
			var center: Vector3=scene.game.grid.point(i)
			if world.ascii: center.y=0.
			assert(world.pick(world.camera.unproject_position(center))==i)
	world.yaw=heading
	world.position_camera()

func test_different_modes(scene: Node) -> void:
	var profile: Dictionary=scene.prefs.duplicate()
	scene.prefs.lite=1
	scene.prefs.motion=0
	scene.prefs.style=1
	scene.apply_look()
	assert(not scene.map.surface.visible)
	check_projection(scene)
	scene.prefs=profile
	scene.apply_look()
	assert(scene.map.surface.visible)
	check_projection(scene)
	var shop: RefCounted=scene.map.glyphs.shop
	for key in shop.PATTERNS:
		var texture: Texture2D=shop.stamp(key,0,0)
		assert(texture.get_height()>=64 and texture==shop.stamp(key,0,0))
	scene.science()
	scene.chart_scale(.25)
	scene.resume()
	var paths: Dictionary=scene.game.paths(scene.game.me)
	for target in paths:
		if paths[target].route.size()>1:
			scene.select(target,true)
			assert(scene.game.me.pos==target and scene.map.glyphs.route.size()>2)
			break
	scene.game.s.medusa=1
	scene.hud()
	scene.command.protect(false)
	assert(scene.game.me.mp==0)
	for id in 17:
		var picture:=scene.portrait(scene.ui,id,240,id%7) as Control
		picture.bake()
		assert(picture.cells.size()>220)
		picture.queue_free()
	scene.opts.size_id=3
	var test_game=preload("res://scripts/core/session.gd").new()
	test_game.start(scene.opts)
	scene.enter(test_game)
	assert(scene.map.terrain.get_width()*scene.map.terrain.get_height()==19200)
	var start:=Time.get_ticks_usec()
	for i in 20: scene.map.refresh()
	print("ATLAS 19200 cells · mean refresh (us) ",(Time.get_ticks_usec()-start)/20)
