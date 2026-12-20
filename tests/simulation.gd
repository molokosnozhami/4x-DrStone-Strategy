extends SceneTree

const Grid = preload("res://scripts/world/grid.gd")

func _init() -> void:
	var rng := RandomNumberGenerator.new()
	var grid := Grid.new()
	for size_id in 4:
		var options := {"size_id":size_id,"kind":size_id}
		rng.seed = 3700
		grid.generate(options,rng)
		var copy := grid.tiles.duplicate()
		rng.seed = 3700
		grid.generate(options,rng)
		assert(copy == grid.tiles)
		for i in grid.tiles.size():
			assert(grid.offset(grid.axial(i)) == i)
			for j in grid.near(i):
				assert(grid.dist(i,j) == 1 and grid.near(j).has(i))
		var start: int = grid.starts[0]
		var seen := {}
		for j in grid.disk(start,3): seen[j] = true
		var paths := grid.reachable(start,3,[0,1,2,2,0,1,1,2,2,2],seen,{start+1:true})
		assert(not paths.has(start+1) and paths.size() > 5)
		for k in paths:
			assert(paths[k].cost <= 3 and paths[k].route.back() == k)
	test_economy(grid)
	test_session()
	test_winning_campaign()
	print("ATLAS_SIM_OK")
	quit()

func test_economy(grid: RefCounted) -> void:
	var eco = preload("res://scripts/core/economy.gd").new()
	for id in 3:
		var c: Dictionary = eco.nation(id,grid.starts[id])
		c.cities.append(c.pos)
		assert(not eco.order(c,"moon",true))
		for turn in 160:
			for k in eco.civs[id].plan:
				if c.queue.is_empty() and eco.order(c,k,false): break
			for k in eco.tech:
				if eco.order(c,k,true): break
			eco.tick(c,grid)
			if c.revived == 0: eco.revive(c,"Фермер")
		assert(c.revived == 1)
		assert("moon" in c.known)
		assert(c.built.size() == eco.buildings.size())

func test_session() -> void:
	var saves := preload("res://scripts/core/saves.gd").new()
	const Session = preload("res://scripts/core/session.gd")
	for i in 3:
		var game = Session.new()
		var opts: Dictionary = Session.DEFAULTS.duplicate()
		opts.player = i
		opts.victory = 1
		opts.seed += i
		game.start(opts)
		assert(game.found(game.me))
		assert(not game.found(game.me))
		var scout = game.s.heroes.filter(func(h): return game.grid.dist(h.pos,game.me.pos)==2 and h.wake==1)[0]
		assert(game.move(game.me,scout.pos))
		game.me.stability = 100
		scout.id = i
		assert(game.recruit(game.me,scout,true) and not game.recruit(game.me,scout,false))
		assert(saves.save(game,99))
		var clone = saves.restore(99)
		assert(clone.s==game.s and clone.grid.snapshot()==game.grid.snapshot() and clone.rng.state==game.rng.state)
		for n in 150:
			game.resolve(false)
			game.next_turn()
			if n<5:
				clone.next_turn()
				assert(game.s==clone.s and game.rng.state==clone.rng.state)
		assert(game.s.turn==151 and game.s.end.begins_with("Поражение"))
		for c in game.s.nations:
			if c.id!=i: assert(c.cities.size()>=1 and c.built.size()>=4)
		assert(game.s.heroes.any(func(h): return h.owner>=0 and h.owner!=i))
		print("ATLAS 150 turns · ",i," · ", game.s.end)
		game.s.end = ""
		game.me.pos = game.grid.near(game.grid.camps[0])[0]
		for n in 3:
			game.me.mp = 4
			if game.s.forts.has(game.grid.camps[0]): assert(game.strike(game.me,game.grid.camps[0]))
		assert(not game.s.forts.has(game.grid.camps[0]))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.path(99)))

func test_winning_campaign() -> void:
	const Session = preload("res://scripts/core/session.gd")
	var game := Session.new()
	var options: Dictionary = Session.DEFAULTS.duplicate()
	options.difficulty = 0
	options.events = 0
	options.victory = 2
	options.speed = 0
	options.raids = 0
	game.start(options)
	var c := game.me
	assert(game.found(c))
	for turn in 160:
		if game.s.finished: break
		for k in game.eco.civs[0].plan:
			if c.queue.is_empty() and game.eco.order(c,k,false): break
		for k in game.eco.tech:
			if game.eco.order(c,k,true): break
		if c.revived<2: game.eco.revive(c,"Учёный")
		game.ability(c)
		game.next_turn()
	print("ATLAS victory test · ",game.s.turn," · ",game.s.end)
	assert(game.s.end.begins_with("Победа") and "moon" in c.known)
