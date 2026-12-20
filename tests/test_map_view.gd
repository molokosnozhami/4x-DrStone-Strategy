extends SceneTree

const VIEW = preload("res://scripts/world/map_view.gd")
const STATE = preload("res://scripts/core/game_state.gd")


func _initialize() -> void:
	call_deferred("_exercise")


func _exercise() -> void:
	var model = STATE.new()
	model.start_game(74,0)
	var view = VIEW.new()
	root.add_child(view)
	await process_frame
	var first: Vector2i = model.units[0].cell
	view.refresh(model,first)
	await process_frame
	assert(view._terrain.mesh != null)
	var surface = view._terrain.mesh.surface_get_arrays(0)
	assert(surface[Mesh.ARRAY_VERTEX].size() == model.world.size()*18)
	assert(view._markers.get_child_count() == 2)
	var centre: Vector3 = view._at(first,view._height(first))
	assert(view._at(first+Vector2i(1,-1)).distance_to(view._at(first)) < 1.361)
	assert(view._at(first+Vector2i(1,-1)).distance_to(view._at(first)) > 1.359)
	view.focus_cell(first)
	var projected: Vector2 = view._camera.unproject_position(centre)
	assert(view._pick(projected) == first)
	var reported: Array = []
	view.cell_clicked.connect(func(cell: Vector2i, alternate: bool) -> void:
		reported.append([cell,alternate]))
	for pressed in [true,false]:
		var click = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_RIGHT
		click.pressed = pressed
		click.position = projected
		view._unhandled_input(click)
	assert(reported == [[first,true]])
	var old_zoom: float = view._camera.size
	var wheel = InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	view._unhandled_input(wheel)
	assert(view._camera.size < old_zoom)
	var old_mesh = view._terrain.mesh
	view.refresh(model,first)
	assert(view._terrain.mesh == old_mesh)
	assert(view._select.visible)
	var hidden: Vector2i = Vector2i(0,0)
	assert(not view._is_known(hidden))
	view.refresh(model,hidden)
	assert(not view._select.visible)
	assert(model.found_settlement(model.units[0].id))
	view.refresh(model,first)
	assert(view._markers.get_child_count() == 2)
	print("map_view: axial geometry, fog, marker update, picking, zoom, focus and cache OK")
	view.queue_free()
	await process_frame
	quit()
