extends RefCounted

const SOURCE := "res://data/factions.json"

static func load_all() -> Array:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	if data is Array and data.size() == 3:
		return data
	# Keep the game startable when a local mod has malformed data.
	return [{"name":"Царство науки", "leader":"Сэнку Исигами", "summary":"",
		"science_bonus":1, "wood_bonus":0, "scout_bonus":0},
		{"name":"Американская научная цивилизация", "leader":"Доктор Ксено", "summary":"",
		"science_bonus":0, "wood_bonus":1, "scout_bonus":0},
		{"name":"Империя силы", "leader":"Цукаса Сисио", "summary":"",
		"science_bonus":0, "wood_bonus":0, "scout_bonus":1}]
