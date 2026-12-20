extends SceneTree
const State = preload("res://scripts/core/game_state.gd")

func _initialize() -> void:
	var turns := 0
	var won_seen := false
	var lost_seen := false
	for i in range(12):
		var country := i % 3
		var game := State.new()
		game.start_game(21731 * i + 41, country)
		if i % 2 == 0:
			if not game.found_settlement(game.units[0].id):
				push_error("Cannot establish a starting settlement")
				quit(1)
				return
		var guard := 0
		while game.phase == "playing" and guard < 100:
			guard += 1
			game.end_turn()
		turns += guard
		won_seen = won_seen or game.phase == "won"
		lost_seen = lost_seen or game.phase == "lost"
		if game.phase == "playing" or guard == 0 or game.turn != guard + 1:
			push_error("Campaign did not resolve correctly")
			quit(1)
			return
	var favorable := State.new()
	favorable.start_game(41, 0)
	favorable.found_settlement(favorable.units[0].id)
	while favorable.phase == "playing":
		favorable.end_turn()
	won_seen = won_seen or favorable.phase == "won"
	if not won_seen or not lost_seen or turns < 100:
		push_error("Not enough coverage of campaign outcomes")
		quit(1)
		return
	print("Long regression: %d completed turns across 12 seeded games; victory and defeat." % turns)
	quit()
