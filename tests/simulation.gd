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
	test_strategy()
	test_upgrade()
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
			game.shield(false)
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
		for workshop in ["kiln","mill","array"]:
			if workshop in c.built and workshop not in c.staff: game.eco.logistics.assign(c,workshop)
		if c.revived<4: game.eco.revive(c,"Учёный")
		if turn==0:
			for h in game.s.heroes:
				if game.paths(c).has(h.pos) and h.wake==1:
					game.move(c,h.pos)
					game.recruit(c,h,true)
					break
		if turn<6:
			for i in game.paths(c):
				if game.grid.sites.get(i)=="statue":
					game.move(c,i)
					break
		game.ability(c)
		game.next_turn()
	print("ATLAS victory test · ",game.s.turn," · ",game.s.end)
	assert(game.s.end.begins_with("Победа") and "moon" in c.known)

func test_strategy() -> void:
	const Session=preload("res://scripts/core/session.gd")
	var g:=Session.new()
	var options: Dictionary=Session.DEFAULTS.duplicate()
	options.people=3
	g.start(options)
	var c:=g.me
	var b: Dictionary=g.s.nations[1]
	var rules:=g.strategy
	assert(g.found(c) and g.found(b))
	assert(g.s.heroes.size()==13 and g.s.forts.has(g.s.island))
	assert(rules.train(g,c,"warrior"))
	assert(rules.swap(c,3) and c.role=="warrior")
	assert(rules.accord(g,c,1,"Караван"))
	assert(rules.accord(g,c,1,"Война") and not g.trade(1))
	b.pos=g.grid.near(c.pos)[0]
	b.hp=1
	c.mp=4
	g.contacts.join(g,b,g.s.heroes[0])
	assert(rules.duel(g,c,b.pos))
	assert(b.defeated and g.s.prison.size()==1)
	rules.release(g,0,1)
	assert(g.s.prison.is_empty())
	var dest: int=g.grid.near(c.cities[0])[3]
	c.cities.append(dest)
	g.eco.change(c,{"stone":30,"wood":30})
	g.eco.tick(c,g.grid)
	assert(c.stores[dest].food>0)
	assert(g.eco.logistics.link(c,dest,g.grid,g.eco))
	assert(c.links.size()==1)
	c.stock.wood=0
	c.stock.plank=5
	c.alternate=true
	assert(g.eco.order(c,"fire",true) and c.stock.plank==3)
	for goal in [4,5,6]:
		g.s.finished=false
		g.s.end=""
		g.s.options.victory=goal
		for rival in g.s.nations.slice(1):
			rival.defeated=goal==5
			rules.tie(g,c.id,rival.id).pact="Союз"
		c.links[99]=[]
		c.known=["radio"]
		c.built=["array"]
		c.stock.chip=30
		c.stock.parts=30
		rules.objectives(g,c)
		assert(g.s.end.begins_with("Победа"))
	print("ATLAS_STRATEGY_OK")

func test_upgrade() -> void:
	const Session=preload("res://scripts/core/session.gd")
	var s:=Session.new()
	var options: Dictionary=Session.DEFAULTS.duplicate()
	s.start(options)
	s.found(s.me)
	s.s.options.erase("learn")
	s.s.forts.erase(s.s.island)
	for key in ["island","next_uid","prison","medusa","ties","feedback"]: s.s.erase(key)
	for c in s.s.nations:
		for key in ["role","uid","units","roads","links","stores","guard","alternate","staff","strategy","goal","replan","contacts","capitals","peace_turn","statues"]:
			c.erase(key)
	for h in s.s.heroes:
		for key in ["history","friends","captor"]: h.erase(key)
	var world:=s.grid.snapshot()
	world.erase("rivers")
	var saves:=preload("res://scripts/core/saves.gd").new()
	var path:=saves.path(98)
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_var({"version":1,"seed":3700,"turn":1,"name":"Atlas","time":"legacy"})
	file.store_var({"world":world,"session":s.s,"state":s.rng.state})
	file.close()
	var imported=saves.restore(98)
	assert(imported.me.pos==s.me.pos and imported.s.island==-1 and imported.me.stock==s.me.stock)
	imported.next_turn()
	assert(imported.s.turn==2 and saves.save(imported,98))
	assert(saves.restore(98).s==imported.s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("ATLAS_SAVE_UPGRADE_OK")
