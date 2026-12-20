extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		printerr(why)

func _run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	if scene == null:
		quit(1)
		return
	var game = scene.instantiate()
	game.autosave_path = "user://integration_test_auto.save"
	root.add_child(game)
	await process_frame
	check(game.page == "menu", "Main menu did not open")
	game._show_setup()
	check(game.page == "setup", "Cannot open setup")
	for faction in range(3):
		game.begin(9207 + faction, faction)
		await process_frame
		check(game.page == "game" and game.state.world.size() == 384, "World not playable")
		check(game.state.selected_faction == faction and game.state.units.size() == 6, "Wrong initial factions")
	var cell: Vector2i = game.state.units[0].cell
	game._click_cell(cell, false)
	game._found()
	check(game.state.settlements.size() == 1, "Could not found a settlement from UI")
	game._recruit()
	check(game.state.units.any(func(u): return u.owner == 0 and u.kind == "settler"), "Recruit failed")
	game._end_turn()
	check(game.state.turn == 2, "Turn button did not advance")
	check(game.state.settlements.any(func(s): return s.owner != 0), "No rival settlement")
	var path := "user://integration_test.save"
	game._save(path)
	game._load(path)
	await process_frame
	check(game.state.turn == 2 and game.state.settlements.size() >= 3, "Full scene save/load failed")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(game.autosave_path)
	game._show_menu()
	await process_frame
	check(game.page == "menu", "Cannot return to menu")
	game.queue_free()
	await process_frame
	if failures == 0:
		print("Playable entry point: menu, three factions, world, new settlement, recruitment, rival turn, save/load.")
	quit(1 if failures else 0)
