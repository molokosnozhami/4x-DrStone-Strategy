extends RefCounted

func manage(game: RefCounted, c: Dictionary) -> void:
	if c.cities.is_empty(): game.found(c)
	if game.s.options.difficulty==0 and game.s.turn%3==0: return
	if c.queue.is_empty():
		var plan: Array=game.eco.civs[c.id].plan.duplicate()
		if c.strategy=="Снабжение": plan.push_front("farm")
		if c.strategy=="Индустрия": plan=["mill","plant","array"]+plan
		for k in plan:
			if game.eco.order(c,k,false): break
	if c.research=="":
		for key in game.eco.tech:
			if game.eco.order(c,key,true): break
	if c.stock.food>=18:
		game.eco.revive(c,"Фермер" if c.revived%3==0 else "Учёный")
	for p in game.grid.near(c.pos):
		if c.hp>40 and game.strike(c,p): return
	for hero in game.s.heroes:
		if game.available(c,hero): game.recruit(c,hero,c.stock.food>=12)
	explore(game,c)
	if game.s.options.difficulty==2: game.ability(c)
	if c.stock.wood>=30 and c.stock.food>=22 and game.can_found(c): game.found(c)
	for hero in game.s.heroes:
		if game.available(c,hero): game.recruit(c,hero,c.stock.food>=12)

func explore(game: RefCounted, c: Dictionary) -> void:
	var choices: Dictionary = game.paths(c)
	var best: int = -1
	var value := -INF
	for p in choices:
		var utility: float = game.rng.randf()*1.5
		for j in game.grid.disk(p,3):
			if not c.seen.has(j): utility += 1
		if c.seen[p] in ["statue","ruin"]: utility += 9
		for hero in game.s.heroes:
			if hero.captor>=0 or hero.wake>game.s.turn or hero.owner>=0 or not c.visible.has(hero.pos): continue
			utility += maxf(0,5-game.grid.dist(p,hero.pos))*8
		if c.strategy=="Снабжение" and game.grid.tiles[p]==1: utility+=4
		if c.hp<45 and not c.cities.is_empty(): utility -= 40*game.grid.dist(p,c.cities[0])
		if utility>value:
			value = utility
			best = p
	if best>=0: game.move(c,best)

func wander(game: RefCounted) -> void:
	for h in game.s.heroes:
		if h.captor>=0 or h.wake>game.s.turn: continue
		var person: Dictionary = game.eco.people[h.id]
		if h.owner>=0:
			var owner: Dictionary = game.s.nations[h.owner]
			h.pos = owner.pos
			h.loyalty = clampi(h.loyalty+(1 if owner.stock.food>0 else -8),0,100)
			if h.loyalty==0 or owner.defeated:
				owner.bonus[person.stat] -= person.value
				h.owner = -1
				h.loyalty = 40
				game.notify(person.name+" покидает экспедицию")
			continue
		var best: int = h.pos
		var score := -INF
		for p in game.grid.near(h.pos):
			if game.grid.tiles[p] in [0,4] or game.s.forts.has(p): continue
			var weight: float = game.rng.randf()*3
			if game.grid.tiles[p] in [1,2]: weight += 1
			for c in game.s.nations:
				if c.defeated: continue
				var distance: int = game.grid.dist(p,c.pos)
				if distance<=4: weight += (5-distance)*(2 if c.id==person.likes else 1)
			for camp in game.s.forts:
				if game.grid.dist(p,camp)<3: weight -= 6
			if weight>score:
				score = weight
				best = p
		h.pos = best

func raid(game: RefCounted, c: Dictionary) -> void:
	var interval: int = [0,9,5][game.s.options.raids]
	if interval==0 or game.s.turn%interval!=0: return
	for p in game.s.forts:
		if game.grid.dist(c.pos,p)<=2 and not c.guard:
			c.hp -= 7+game.s.turn/25
			if c.id==game.me.id: game.notify("Засада Ибары. Отряд ранен.")
		for town in c.cities:
			if game.grid.dist(town,p)<=5:
				game.eco.change(c,{"food":8,"wood":4},-1)
				if c.id==game.me.id: game.notify("Набег Ибары. Потеряно до 8 пищи и 4 дерева.")
