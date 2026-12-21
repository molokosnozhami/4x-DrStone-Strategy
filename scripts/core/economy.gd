extends RefCounted

var rules: Dictionary = read("rules")
var civs: Array = read("civilizations")
var people: Array = read("characters")
var tech: Dictionary = read("technologies")
var buildings: Dictionary = read("buildings")
var resources: Dictionary = read("resources")
var logistics := preload("res://scripts/core/logistics.gd").new()
var speed := 1.0

func read(file: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file))

func nation(id: int, pos: int) -> Dictionary:
	var nation_state := {"id":id,"pos":pos,"mp":int(rules.march),"hp":100,"xp":0,
		"stock":rules.start.duplicate(),"cities":[],"built":[],"queue":[],"work":0.0,
		"known":[],"research":"","points":0.0,"target":"moon","stability":85,
		"jobs":{"Рабочий":4,"Учёный":1,"Инженер":1,"Фермер":0},"revived":0,
		"bonus":{},"cool":0,"seen":{},"visible":{},"auto":false,"defeated":false}
	logistics.setup(nation_state)
	return nation_state

func pop(c: Dictionary) -> int:
	return 6 + c.revived

func beds(c: Dictionary) -> int:
	return 8*c.cities.size() + (6 if "housing" in c.built else 0)

func labor(c: Dictionary) -> float:
	return (c.jobs["Рабочий"] - c.staff.size() + c.jobs["Инженер"] + c.bonus.get("work",0) + (2 if "mill" in c.built else 0))*civs[c.id].work

func science(c: Dictionary) -> float:
	var base: int = 1 + c.jobs["Учёный"]*2 + c.bonus.get("science",0)
	if "lab" in c.built: base += 3
	if "plant" in c.built: base += 3
	if "computer" in c.known: base += 4
	return base*civs[c.id].science

func enough(c: Dictionary, cost: Dictionary) -> bool:
	for k in cost:
		if c.stock[k] < cost[k]: return false
	return true

func change(c: Dictionary, amounts: Dictionary, sign_value := 1) -> void:
	for k in amounts:
		c.stock[k] = clampi(int(c.stock[k] + sign_value*amounts[k]),0,int(rules.capacity)*maxi(1,c.cities.size()))

func describe(cost: Dictionary, c: Dictionary = {}) -> String:
	var parts := PackedStringArray()
	for k in cost:
		if c.is_empty() or cost[k] > c.stock[k]:
			parts.append("%s ×%d" % [resources[k], cost[k] if c.is_empty() else cost[k]-c.stock[k]])
	return "  ".join(parts)

func price(c: Dictionary, item: Dictionary) -> Dictionary:
	var cost: Dictionary=item.cost.duplicate()
	if not c.alternate: return cost
	for k in item.cost:
		if c.stock[k]>=cost[k] or not rules.exchange.has(k): continue
		var alt: Array=rules.exchange[k]
		var units: int=cost[k]-c.stock[k]
		cost[k]-=units
		if cost[k]==0: cost.erase(k)
		cost[alt[0]]=cost.get(alt[0],0)+units*alt[1]
	return cost

func missing(c: Dictionary, key: String, is_tech: bool) -> String:
	var item: Dictionary = tech[key] if is_tech else buildings[key]
	var needs := PackedStringArray()
	if c.cities.is_empty(): needs.append("Поселение")
	if is_tech:
		for p in item.prev:
			if p not in c.known: needs.append(tech[p].name)
		if item.building and item.building not in c.built: needs.append(buildings[item.building].name)
		if item.has("job") and c.jobs[item.job] < 1: needs.append(item.job)
	else:
		if item.tech and item.tech not in c.known: needs.append(tech[item.tech].name)
		if c.queue.size() >= rules.max_queue: needs.append("Место в очереди")
	var pay := price(c,item)
	if not enough(c,pay): needs.append(describe(pay,c))
	return ", ".join(needs)

func order(c: Dictionary, key: String, is_tech: bool) -> bool:
	if is_tech and (c.research != "" or key in c.known): return false
	if not is_tech and (key in c.built or key in c.queue): return false
	if missing(c,key,is_tech) != "": return false
	change(c,price(c,tech[key] if is_tech else buildings[key]),-1)
	if is_tech:
		c.research = key
	else:
		c.queue.append(key)
	return true

func revive(c: Dictionary, job: String) -> bool:
	if "revival" not in c.known or pop(c) >= beds(c) or not c.jobs.has(job): return false
	var cost := {"food":5,"serum":1,"statue":1}
	if not enough(c,cost): return false
	change(c,cost,-1)
	c.jobs[job] += 1
	c.revived += 1
	return true

func tick(c: Dictionary, grid: RefCounted) -> Array:
	var news := []
	c.cool = maxi(0,c.cool-1)
	if c.cities.is_empty(): return news
	logistics.collect(c,grid,self)
	change(c,{"food":c.jobs["Фермер"]*4 + c.bonus.get("food",0)})
	for key in c.built:
		var b: Dictionary = buildings[key]
		if key == "lab" and "revival" not in c.known: continue
		if b.out.is_empty() or not enough(c,b["in"]): continue
		if c.stock[b.out.keys()[0]] >= rules.capacity*c.cities.size(): continue
		change(c,b["in"],-1)
		change(c,b.out,2 if key in c.staff else 1)
	c.stock.food = maxi(0,c.stock.food-pop(c))
	c.stability = clampi(c.stability + (1 if c.stock.food > 0 else -6),0,100)
	if not c.queue.is_empty():
		c.work += labor(c)
		var b: Dictionary = buildings[c.queue.front()]
		if c.work >= ceilf(b.time*speed):
			c.built.append(c.queue.pop_front())
			c.work = 0.0
			news.append("Построено · " + b.name)
	if c.research != "":
		var item: Dictionary = tech[c.research]
		c.points += science(c)
		if c.points >= ceilf(item.points*speed):
			c.known.append(c.research)
			c.points = 0.0
			c.research = ""
			news.append("Открытие · " + item.name + " — " + item.effect)
	return news

func chain(key: String, into: Array) -> void:
	for parent in tech[key].prev: chain(parent,into)
	if not key in into: into.append(key)
