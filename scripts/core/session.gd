extends RefCounted

const Grid = preload("res://scripts/world/grid.gd")
const Economy = preload("res://scripts/core/economy.gd")
const Director = preload("res://scripts/core/director.gd")
const DEFAULTS := {"learn":1,"seed":3700,"size_id":0,"kind":0,"player":0,"difficulty":1,
	"speed":1,"raids":1,"people":1,"events":1,"victory":0}
var grid := Grid.new()
var eco := Economy.new()
var rng := RandomNumberGenerator.new()
var strategy := preload("res://scripts/core/strategy.gd").new()
var contacts := preload("res://scripts/core/contacts.gd").new()
var director := Director.new()
var s: Dictionary
var me: Dictionary
var revealed := {}

func start(opts: Dictionary) -> void:
	rng.seed = opts.seed
	eco.speed = [0.65,1.0,1.5][opts.speed]
	grid.generate(opts,rng)
	s = {"options":opts.duplicate(),"turn":1,"nations":[],"heroes":[],"forts":{},
		"news":[],"event":-1,"end":"","finished":false,"relations":[0,0,0],"traded":[0,0,0]}
	for i in 3:
		s.nations.append(eco.nation(i,grid.starts[i]))
	me = s.nations[opts.player]
	for p in grid.camps:
		s.forts[p] = int(eco.rules.camp_hp)
	var shift := rng.randi_range(0,2)
	for i in (13 if opts.people==3 else (opts.people+1)*3):
		var origin: int = grid.starts[(i+shift)%3]
		var candidates := grid.disk(origin,3).filter(func(p): return grid.dist(origin,p)==2+i/3%2)
		var pos: int = candidates[rng.randi_range(0,candidates.size()-1)]
		s.heroes.append({"id":i,"pos":pos,"owner":-1,"wake":1+(i/3)*9,"loyalty":65,"asked":[0,0,0]})
	strategy.initialize(self)
	for c in s.nations:
		observe(c)
	notify("Основать поселение можно на стартовой клетке. Стоимость первого основания нулевая.")

func notify(message: String) -> void:
	s.news.push_front("%d   %s" % [s.turn,message])
	if s.news.size() > 25: s.news.pop_back()

func observe(c: Dictionary) -> void:
	c.visible.clear()
	var radius: int = eco.rules.sight + c.bonus.get("vision",0) + int("optics" in c.known) + int("radio" in c.known)
	var origins: Array=c.cities+[c.pos]
	for unit in c.units: origins.append(unit.pos)
	for origin in origins:
		for j in grid.disk(origin,radius if origin==c.pos else 3):
			c.visible[j] = true
			var memory: String = grid.sites.get(j,"")
			if s.forts.has(j): memory = "camp"
			for other in s.nations:
				if j in other.cities: memory = "city%d" % other.id
			if c.id==me.id and not c.seen.has(j): revealed[j]=true
			c.seen[j] = memory

func paths(c: Dictionary) -> Dictionary:
	var costs: Array = eco.rules.movement.duplicate()
	if "sail" in c.known: costs[0] = 2
	if c.id == 2: costs[2] = 1
	if c.role=="ship": costs=[1,0,0,0,0,0,0,0,0,0]
	var blocked := {}
	for p in s.forts:
		if c.visible.has(p): blocked[p] = true
	for other in s.nations:
		if other.defeated: continue
		if other.id != c.id and c.visible.has(other.pos): blocked[other.pos] = true
		for unit in other.units:
			if c.visible.has(unit.pos): blocked[unit.pos]=true
	return grid.reachable(c.pos,c.mp,costs,c.seen,blocked)

func move(c: Dictionary, dest: int) -> bool:
	var available := paths(c)
	if not available.has(dest): return false
	for p in available[dest].route:
		c.guard=false
		c.pos = p
		observe(c)
	c.mp -= available[dest].cost
	if grid.sites.has(dest):
		var statue: bool = grid.sites[dest]=="statue"
		eco.change(c,{"statue":2} if statue else {"wood":5,"stone":4,"glass":2})
		grid.sites.erase(dest)
		if c.id == me.id: notify("Найдены две статуи" if statue else "В руинах найдены дерево, камень и стекло")
	observe(c)
	return true

func can_found(c: Dictionary) -> bool:
	if grid.tiles[c.pos] in [0,4,9] or c.cities.size() >= 4: return false
	for other in s.nations:
		for city in other.cities:
			if grid.dist(city,c.pos)<5: return false
	return c.cities.is_empty() or eco.enough(c,{"wood":15,"stone":10,"food":10})

func found(c: Dictionary) -> bool:
	if not can_found(c): return false
	if not c.cities.is_empty(): eco.change(c,{"wood":15,"stone":10,"food":10},-1)
	c.cities.append(c.pos)
	eco.logistics.setup(c)
	observe(c)
	if c.id == me.id: notify("Поселение основано. Откройте «Наука» и выберите обжиг.")
	return true

func ability(c: Dictionary) -> bool:
	if c.cool > 0: return false
	match c.id:
		0:
			if c.research=="" or c.stock.glass<1 or c.jobs["Учёный"]<1: return false
			c.stock.glass -= 1
			c.points += eco.science(c)*4
		1:
			if c.queue.is_empty() or c.stability<=10: return false
			c.stability -= 10
			c.work += eco.labor(c)*3
		2:
			if c.mp==eco.rules.march and c.hp==100: return false
			c.mp = int(eco.rules.march)
			c.hp = mini(100,c.hp+30)
	c.cool = int(eco.rules.cooldown)
	return true

func strike(c: Dictionary, p: int) -> bool:
	if not s.forts.has(p) or grid.dist(c.pos,p)!=1 or c.mp<=0: return false
	c.mp = 0
	var power: float = eco.rules.attack*eco.civs[c.id].attack + c.bonus.get("attack",0) + c.xp
	if "forge" in c.built: power += 6
	if c.role in ["ship","warrior"]: power+=10
	if grid.tiles[c.pos]==3: power += 4
	s.forts[p] -= roundi(power)
	if s.forts[p] <= 0:
		s.forts.erase(p)
		eco.change(c,{"statue":3,"food":15,"metal":4})
		c.xp += 3
		if c.id == me.id: notify("Лагерь разгромлен. Освобождены 3 статуи.")
	else:
		c.hp -= int(eco.rules.retaliation) + s.turn/25
	observe(c)
	check_health(c)
	return true

func check_health(c: Dictionary) -> void:
	if c.hp>0 and c.stability>0: return
	if c.hp<=0 and c.stability>0 and c.units:
		strategy.swap(c,c.units[0].uid)
		c.units.pop_front()
		observe(c)
		return
	c.defeated = true
	if c.id==me.id: finish(-1,"Экспедиция потеряна")

func available(c: Dictionary, h: Dictionary) -> bool:
	return h.captor<0 and h.wake<=s.turn and h.owner<0 and grid.dist(h.pos,c.pos)<=1 and h.asked[c.id]<s.turn

func chance(c: Dictionary, h: Dictionary, gift: bool) -> int:
	var friends:=0
	for other in s.heroes:
		if other.owner==c.id and eco.people[h.id].friend==other.id: friends+=10
	return mini(100,30+friends+h.history[c.id]+int(c.bonus.get("trust",0))+c.stability/4+c.known.size()*2+int(eco.people[h.id].likes==c.id)*20+int(gift)*35)

func recruit(c: Dictionary, h: Dictionary, gift: bool) -> bool:
	if not available(c,h) or (gift and c.stock.food<5): return false
	if gift: c.stock.food -= 5
	h.asked[c.id] = s.turn
	var person: Dictionary = eco.people[h.id]
	if rng.randi_range(1,100)>chance(c,h,gift):
		if c.id==me.id: notify(person.name+" пока отклоняет предложение")
		return false
	h.loyalty = 85 if gift else 65
	contacts.join(self,c,h)
	notify(person.name + " присоединяется к лидеру " + eco.civs[c.id].leader)
	return true

func trade(id: int) -> bool:
	var other: Dictionary = s.nations[id]
	if id==me.id or strategy.tie(self,me.id,id).pact=="Война" or other.defeated or s.traded[id]>=s.turn: return false
	var cost := {"food":6}
	var goods := {"stone":4,"wood":4}
	if not eco.enough(me,cost) or not eco.enough(other,goods): return false
	eco.change(me,cost,-1)
	eco.change(me,goods)
	eco.change(other,cost)
	eco.change(other,goods,-1)
	s.relations[id] = mini(100,s.relations[id]+5)
	s.traded[id] = s.turn
	var t:=strategy.tie(self,me.id,id)
	t.trust=mini(100,t.trust+5)
	return true

func resolve(accept: bool) -> void:
	if s.event<0: return
	var e: Array = eco.rules.events[s.event]
	if accept:
		if me.stock[e[2]] < e[3]: return
		eco.change(me,{e[2]:e[3]},-1)
		eco.change(me,{e[4]:e[5]})
	else: me.stability = maxi(0,me.stability-4)
	s.event = -1
	check_health(me)

func score(c: Dictionary) -> int:
	if c.defeated: return -1
	var total: int = 20*c.known.size()+8*c.built.size()+25*c.cities.size()+c.seen.size()/8+c.revived*15+c.xp
	for h in s.heroes:
		if h.owner==c.id: total += 15
	return total

func finish(winner: int, reason: String) -> void:
	if s.finished: return
	s.end = ("Победа" if winner==me.id else "Поражение")+" · "+reason
	if winner>=0: s.end += " · " + eco.civs[winner].leader
	s.finished = true

func next_turn() -> void:
	if s.end!="" or s.event>=0 or me.defeated or s.medusa==1: return
	strategy.exchanges(self)
	for c in s.nations:
		if c.defeated: continue
		if c.id!=me.id:
			strategy.plan(self,c)
			director.manage(self,c)
			strategy.troops(self,c)
		elif c.auto: director.explore(self,c)
		for message in eco.tick(c,grid):
			if c.id==me.id: notify(message)
		director.raid(self,c)
		check_health(c)
		if c.defeated: continue
		if c.pos in c.cities: c.hp = mini(100,c.hp+8)
		c.mp = int(eco.rules.march)
		for u in c.units:
			u.mp=int(eco.rules.march)
			if u.pos in c.cities: u.hp=mini(100,u.hp+8)
		strategy.objectives(self,c)
		if s.options.victory in [0,2] and "moon" in c.known: finish(c.id,"Тайна окаменения")
		if s.options.victory in [0,3] and c.revived>=eco.rules.growth and c.stability>=80 and c.stock.food>0:
			finish(c.id,"Возрождение")
	if s.turn==int(eco.rules.turn_limit) and s.options.victory in [0,1]:
		var best: Dictionary = s.nations[0]
		for c in s.nations:
			if score(c)>score(best): best=c
		finish(best.id,"Итог по очкам")
	s.turn += 1
	director.wander(self)
	for c in s.nations: observe(c)
	if s.turn%40==0 and s.forts.has(s.island) and s.options.raids>0 and not s.end:
		s.medusa=1
		notify("Перехвачен сигнал окаменения. Ибара готовит импульс.")
	var interval: int = [0,12,6][s.options.events]
	if interval>0 and s.turn%interval==0 and s.end=="":
		s.event = rng.randi_range(0,eco.rules.events.size()-1)

func shield(use_glass: bool) -> void:
	if s.medusa!=1: return
	if use_glass:
		if me.stock.glass<4: return
		me.stock.glass-=4
		notify("Стеклянный экран защитил отряд")
	else:
		me.hp=maxi(1,me.hp-24)
		me.mp=0
		me.stock.statue+=1
		me.stability=maxi(0,me.stability-7)
		notify("Импульс остановил отряд до следующего хода")
		check_health(me)
	s.medusa=0
