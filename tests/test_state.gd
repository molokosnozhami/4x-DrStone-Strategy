extends SceneTree

const State = preload("res://scripts/core/game_state.gd")
var failures := 0

func check(result: bool, message: String) -> void:
	if not result:
		failures += 1
		push_error(message)

func _initialize() -> void:
	var game := State.new()
	var copy := State.new()
	game.start_game(31, 1)
	copy.start_game(31, 1)
	check(game.world == copy.world and game.units == copy.units, "World and starting forces must be deterministic")
	check(game.world.size() == 24 * 16 and game.discovered.size() < game.world.size(), "Map footprint and initial fog")
	var scout: Dictionary = game.units[1]
	var settler: Dictionary = game.units[0]
	check(not game.move_unit(scout.id, settler.cell), "Occupied space must not be enterable")
	var scout_id: int = scout.id
	var moved := false
	for delta in game.HEX:
		var target: Vector2i = scout.cell + delta
		if game.move_unit(scout_id, target):
			moved = true
			break
	check(moved and scout.moves < 3, "Scout movement consumes movement points")
	check(game.found_settlement(settler.id), "Colonist founds the first settlement")
	check(game.recruit_settler(), "Resources recruit a colonist")
	game.end_turn()
	check(game.turn == 2 and game.settlements.size() == 3 and game.resources.science == 1, "Rivals act and settlement produces next turn")
	var path := "user://test_state_save.dat"
	check(game.save_game(path), "Save succeeds")
	check(game.save_game(path), "Replacing save succeeds")
	check(copy.load_game(path), "Load succeeds")
	check(copy.units == game.units and copy.resources == game.resources and copy.discovered == game.discovered and copy.world == game.world, "Save restores state and fog")
	game.end_turn()
	copy.end_turn()
	check(copy.units == game.units and copy.settlements == game.settlements, "Rival turn after reload remains deterministic")
	DirAccess.remove_absolute(path)
	if failures == 0:
		print("Core state checks passed")
	quit(failures)
