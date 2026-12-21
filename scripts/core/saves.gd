extends RefCounted

const VERSION := 2
const SLOTS := ["Авто","Быстрое","Запись I","Запись II","Запись III"]

func path(slot: int) -> String:
	return "user://atlas_%d.sav" % slot

func save(game: RefCounted, slot: int) -> bool:
	var tmp := path(slot)+".tmp"
	var stream := FileAccess.open(tmp,FileAccess.WRITE)
	if stream==null: return false
	var meta := {"version":VERSION,"turn":game.s.turn,"name":game.eco.civs[game.me.id].name,
		"time":Time.get_datetime_string_from_system(false,true),"seed":game.s.options.seed}
	stream.store_var(meta)
	stream.store_var({"world":game.grid.snapshot(),"session":game.s,"state":game.rng.state})
	stream.flush()
	var ok := stream.get_error()==OK
	stream.close()
	return ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(path(slot)))==OK

func preview(slot: int) -> Dictionary:
	if not FileAccess.file_exists(path(slot)): return {}
	var stream := FileAccess.open(path(slot),FileAccess.READ)
	if not stream: return {}
	var meta = stream.get_var(false)
	if meta is Dictionary and meta.get("version") in [1,VERSION] and meta.has_all(["turn","name","time","seed"]): return meta
	return {}

func restore(slot: int) -> RefCounted:
	if preview(slot).is_empty(): return null
	var stream := FileAccess.open(path(slot),FileAccess.READ)
	stream.get_var(false)
	var data = stream.get_var(false)
	if not data is Dictionary or not data.has_all(["world","session","state"]): return null
	var game := preload("res://scripts/core/session.gd").new()
	game.grid.restore(data.world)
	game.s = data.session
	game.me = game.s.nations[game.s.options.player]
	game.strategy.initialize(game,true)
	game.eco.speed = [0.65,1.0,1.5][game.s.options.speed]
	game.rng.seed = game.s.options.seed
	game.rng.state = data.state
	return game
