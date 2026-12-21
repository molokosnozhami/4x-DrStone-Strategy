extends RefCounted

# The capital uses stock. Outposts only send their surplus along a supplied route.
func setup(c: Dictionary) -> void:
	c.merge({"stores":{},"roads":{},"links":{},"staff":[],"alternate":false})
	for town in c.cities.slice(1):
		if not c.stores.has(town): c.stores[town]={"food":0,"wood":0,"stone":0,"sand":0,"ore":0}

func collect(c: Dictionary, grid: RefCounted, eco: RefCounted) -> void:
	setup(c)
	for town in c.cities:
		var goods := {"food":5,"wood":1,"sand":1,"stone":1,"ore":0}
		for i in grid.near(town):
			var k: String = eco.rules.gather[grid.tiles[i]]
			if k!="": goods[k]+=1
			if grid.rivers.has(i): goods.food+=1
			if grid.tiles[i]==3 and "mine" in c.built: goods.ore+=1
		if town==c.cities[0]:
			eco.change(c,goods)
			continue
		var stock: Dictionary=c.stores[town]
		for k in goods: stock[k]=mini(80,stock[k]+goods[k])
		if c.links.has(town):
			for k in stock:
				var count:=mini(mini(stock[k],6),int(eco.rules.capacity*c.cities.size()-c.stock[k]))
				if count>0:
					stock[k]-=count
					eco.change(c,{k:count})

func link(c: Dictionary, town: int, grid: RefCounted, eco: RefCounted) -> bool:
	if not c.stores.has(town) or c.links.has(town): return false
	var source: int=c.cities[0]
	var front: Array=[source]
	var prev: Dictionary={source:-1}
	while front and not prev.has(town):
		var pos: int=front.pop_front()
		for j in grid.near(pos):
			if prev.has(j) or not c.seen.has(j): continue
			if grid.tiles[j]==4 or (grid.tiles[j]==0 and "sail" not in c.known): continue
			prev[j]=pos
			front.append(j)
	if not prev.has(town): return false
	var road: Array=[town]
	while road.back()!=source: road.append(prev[road.back()])
	var cost: Dictionary=eco.rules.road
	if not eco.enough(c,cost): return false
	eco.change(c,cost,-1)
	c.links[town]=road
	for i in range(1,road.size()):
		var p: int=road[i-1]
		if not c.roads.has(p): c.roads[p]=[]
		if road[i] not in c.roads[p]: c.roads[p].append(road[i])
	return true

func assign(c: Dictionary, key: String) -> bool:
	if key in c.staff:
		c.staff.erase(key)
		return true
	if key not in c.built or c.staff.size()>=c.jobs["Рабочий"]-1: return false
	c.staff.append(key)
	return true

func transfer(c: Dictionary, town: int, key: String, eco: RefCounted) -> bool:
	if not c.stores.has(town) or c.pos!=town or not c.stores[town].has(key): return false
	var count := mini(c.stores[town][key],int(eco.rules.capacity*c.cities.size()-c.stock[key]))
	if count<=0: return false
	c.stores[town][key]-=count
	eco.change(c,{key:count})
	return true
