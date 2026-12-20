extends RefCounted

const RULES = preload("res://scripts/core/faction_rules.gd")
const WIDTH := 24
const HEIGHT := 16
const HEX := [Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1)]
const STARTS := [Vector2i(4, 8), Vector2i(13, 4), Vector2i(19, 11)]
const SAVE_VERSION := 1
const SCIENCE_TO_WIN := 30
var world: Dictionary = {}
var units: Array = []
var settlements: Array = []
var discovered: Dictionary = {}
var visible: Dictionary = {}
var resources: Dictionary = {}
var selected_faction: int = 0
var seed_value: int = 0
var turn: int = 1
var phase: String = "playing"
var _factions: Array = RULES.load_all()
var _next_id: int = 1
var _scores: Array = [0, 0, 0]

func start_game(map_seed: int, faction: int) -> void:
	seed_value = map_seed
	selected_faction = clampi(faction, 0, 2)
	turn = 1
	phase = "playing"
	_next_id = 1
	_scores = [0, 0, 0]
	world.clear()
	units.clear()
	settlements.clear()
	discovered.clear()
	visible.clear()
	resources = {"food": 12, "wood": 8, "stone": 4, "science": 0}
	_generate()
	for owner in range(3):
		var spawn: Vector2i = STARTS[(selected_faction + owner) % 3]
		_spawn(owner, spawn, "settler")
		_spawn(owner, spawn + HEX[0], "scout")
	_update_fog()

func _generate() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = int(seed_value & 0x7fffffff)
	noise.frequency = 0.145
	for y in range(HEIGHT):
		for x in range(WIDTH):
			var cell := Vector2i(x, y)
			var shore := minf(minf(x / 4.0, (WIDTH - 1 - x) / 4.0), minf(y / 3.0, (HEIGHT - 1 - y) / 3.0))
			var elevation := clampf(0.52 + noise.get_noise_2d(x, y) * 0.52 - maxf(0.0, 1.0 - shore) * 0.52, 0.0, 1.0)
			var moisture := noise.get_noise_2d(y + 389.0, x + 191.0)
			var biome: String = "water" if elevation < 0.29 else ("mountains" if elevation > 0.70 else ("hills" if elevation > 0.57 else ("forest" if moisture > 0.035 else "plains")))
			for start in STARTS:
				if distance(cell, start) <= 1:
					biome = "plains" if biome == "water" or biome == "mountains" else biome
					elevation = clampf(elevation, 0.32, 0.62)
			var resource: String = {"plains": "food", "forest": "wood", "hills": "stone", "mountains": "stone"}.get(biome, "")
			world[cell] = {"biome": biome, "elevation": elevation, "resource": resource}

static func distance(a: Vector2i, b: Vector2i) -> int:
	var delta := a - b
	return maxi(maxi(absi(delta.x), absi(delta.y)), absi(delta.x + delta.y))

func _spawn(owner: int, cell: Vector2i, kind: String) -> void:
	units.append({"id": _next_id, "owner": owner, "cell": cell, "kind": kind, "moves": _max_moves(kind, owner)})
	_next_id += 1

func _bonus(owner: int, field: String) -> int:
	var faction: Dictionary = _factions[(selected_faction + owner) % 3]
	return int(faction.get(field, 0))

func _max_moves(kind: String, owner: int) -> int:
	return 3 + _bonus(owner, "scout_bonus") if kind == "scout" else 2

func _unit(id: int) -> Dictionary:
	for unit in units:
		if unit.id == id:
			return unit
	return {}

func _occupied(cell: Vector2i, unit_id: int) -> bool:
	for unit in units:
		if unit.cell == cell and unit.id != unit_id:
			return true
	return false

func _passable(cell: Vector2i, unit: Dictionary) -> bool:
	if not world.has(cell) or world[cell].biome in ["water", "mountains"] or _occupied(cell, unit.id):
		return false
	for settlement in settlements:
		if settlement.cell == cell and settlement.owner != unit.owner:
			return false
	return true

func _reachable(unit: Dictionary, known_only: bool) -> Dictionary:
	var origin: Vector2i = unit.cell
	var queue: Array[Vector2i] = [origin]
	var cost := {origin: 0}
	var head := 0
	while head < queue.size():
		var at: Vector2i = queue[head]
		head += 1
		for delta in HEX:
			var next: Vector2i = at + delta
			if not _passable(next, unit) or (known_only and not discovered.has(next)):
				continue
			var step := 2 if world[next].biome in ["forest", "hills"] else 1
			var total: int = cost[at] + step
			if total <= unit.moves and total < cost.get(next, 999):
				cost[next] = total
				queue.append(next)
	return cost

func move_unit(id: int, target: Vector2i) -> bool:
	var unit := _unit(id)
	if phase != "playing" or unit.is_empty() or unit.owner != 0 or unit.cell == target:
		return false
	var reach := _reachable(unit, true)
	if not reach.has(target):
		return false
	unit.cell = target
	unit.moves -= reach[target]
	_update_fog()
	return true

func _settlement_site(cell: Vector2i) -> bool:
	if not world.has(cell) or world[cell].biome in ["water", "mountains"]:
		return false
	for settlement in settlements:
		if distance(settlement.cell, cell) < 3:
			return false
	return true

func _found(unit: Dictionary) -> void:
	var count := 1
	for site in settlements:
		if site.owner == unit.owner:
			count += 1
	settlements.append({"owner": unit.owner, "cell": unit.cell,
		"name": "Поселение %d" % count if unit.owner == 0 else "Лагерь %d-%d" % [unit.owner, count]})
	units.erase(unit)

func found_settlement(id: int) -> bool:
	var unit := _unit(id)
	if phase != "playing" or unit.is_empty() or unit.owner != 0 or unit.kind != "settler" or not _settlement_site(unit.cell):
		return false
	_found(unit)
	_update_fog()
	return true

func _reveal(origin: Vector2i, span: int) -> void:
	for x in range(-span, span + 1):
		for y in range(-span, span + 1):
			var cell := origin + Vector2i(x, y)
			if distance(origin, cell) <= span and world.has(cell):
				visible[cell] = true
				discovered[cell] = true

func _update_fog() -> void:
	visible.clear()
	for unit in units:
		if unit.owner == 0:
			_reveal(unit.cell, 3 if unit.kind == "scout" else 2)
	for settlement in settlements:
		if settlement.owner == 0:
			_reveal(settlement.cell, 2)

func _rival_turn(owner: int) -> void:
	for unit in units.duplicate():
		if unit.owner != owner:
			continue
		unit.moves = _max_moves(unit.kind, unit.owner)
		if unit.kind == "settler" and _settlement_site(unit.cell):
			_found(unit)
			continue
		var preferred: Vector2i = Vector2i(WIDTH - 1, HEIGHT - 1) - STARTS[(selected_faction + owner) % 3]
		var best: Vector2i = unit.cell
		var best_value := -INF
		var reach := _reachable(unit, false)
		for cell in reach:
			if cell == unit.cell:
				continue
			var value: float = -distance(cell, preferred)
			if unit.kind == "settler" and _settlement_site(cell):
				value += 30.0
			value += float(posmod(cell.x * 17 + cell.y * 13 + turn * 3 + unit.id, 11)) * .097
			if value > best_value:
				best_value = value
				best = cell
		unit.cell = best
		unit.moves -= reach[best]
		if unit.kind == "settler" and _settlement_site(best):
			_found(unit)
	if turn % 7 == 0:
		for site in settlements:
			if site.owner == owner and not _occupied(site.cell, -1):
				_spawn(owner, site.cell, "settler")
				break

func recruit_settler() -> bool:
	if phase != "playing" or resources.food < 12 or resources.wood < 5:
		return false
	for site in settlements:
		if site.owner == 0 and not _occupied(site.cell, -1):
			resources.food -= 12
			resources.wood -= 5
			_spawn(0, site.cell, "settler")
			_update_fog()
			return true
	return false

func end_turn() -> void:
	if phase != "playing":
		return
	_rival_turn(1)
	_rival_turn(2)
	for site in settlements:
		var knowledge := 1 + _bonus(site.owner, "science_bonus")
		_scores[site.owner] += knowledge
		if site.owner == 0:
			resources.food += 2
			resources.wood += 1 + _bonus(0, "wood_bonus")
			resources.science += knowledge
			var key: String = world[site.cell].resource
			if resources.has(key):
				resources[key] += 2
	for unit in units:
		if unit.owner == 0:
			unit.moves = _max_moves(unit.kind, unit.owner)
	turn += 1
	_update_fog()
	if _scores[0] >= SCIENCE_TO_WIN:
		phase = "won"
	elif _scores[1] >= SCIENCE_TO_WIN or _scores[2] >= SCIENCE_TO_WIN:
		phase = "lost"

func save_game(path: String) -> bool:
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_var({"version": SAVE_VERSION, "seed": seed_value, "faction": selected_faction,
		"turn": turn, "phase": phase, "next_id": _next_id, "scores": _scores, "units": units,
		"settlements": settlements, "discovered": discovered, "resources": resources}, false)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if not ok:
		return false
	return DirAccess.rename_absolute(temp, path) == OK

func load_game(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 2_000_000:
		return false
	var data: Variant = file.get_var(false)
	file.close()
	if not data is Dictionary or data.get("version") != SAVE_VERSION:
		return false
	for field in ["seed", "faction", "turn", "next_id"]:
		if not data.get(field) is int:
			return false
	if data.faction < 0 or data.faction > 2 or data.turn < 1 or data.next_id < 1:
		return false
	if not data.get("units") is Array or not data.get("settlements") is Array or not data.get("scores") is Array or data.scores.size() != 3:
		return false
	if not data.get("discovered") is Dictionary or not data.get("resources") is Dictionary or data.get("phase") not in ["playing", "won", "lost"]:
		return false
	for key in ["food", "wood", "stone", "science"]:
		if not data.resources.get(key) is int or data.resources[key] < 0:
			return false
	for score in data.scores:
		if not score is int or score < 0:
			return false
	for entries in [data.units, data.settlements]:
		for item in entries:
			if not item is Dictionary or not item.get("cell") is Vector2i or not item.get("owner") is int or item.owner not in [0, 1, 2]:
				return false
			if item.cell.x < 0 or item.cell.y < 0 or item.cell.x >= WIDTH or item.cell.y >= HEIGHT:
				return false
	for unit in data.units:
		if not unit.get("id") is int or not unit.get("moves") is int or unit.get("kind") not in ["scout", "settler"]:
			return false
	for site in data.settlements:
		if not site.get("name") is String:
			return false
	start_game(data.seed, data.faction)
	turn = data.turn
	phase = data.phase
	_next_id = data.next_id
	_scores = data.scores
	units = data.units
	settlements = data.settlements
	resources = data.resources
	discovered = data.discovered
	_update_fog()
	return true
