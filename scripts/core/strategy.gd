extends RefCounted

const ROLES := {"scout":"Разведчики","warrior":"Дружина","ship":"Флотилия"}
const ACTIVE := ["pos","hp","mp","role","uid","xp","guard"]
const PLANS := ["Экспедиция","Индустрия","Завоевание"]
const VICTORIES := ["Все цели","Очки за 150 ходов","Научная","Возрождение","Мировой союз","Военная","Промышленная"]

func initialize(g: RefCounted, legacy := false) -> void:
	var s: Dictionary=g.s
	s.merge({"ties":{},"island":-1,"prison":[],"next_uid":3,"medusa":0,"feedback":[]})
	for c in s.nations:
		g.eco.logistics.setup(c)
		c.merge({"units":[],"role":"scout","uid":c.id,"guard":false,"strategy":PLANS[c.id],
			"goal":-1,"replan":1,"capitals":[],"contacts":{},"peace_turn":0,"statues":0})
		for other in s.nations:
			if c.id>=other.id: continue
			var key:=pair(c.id,other.id)
			if not s.ties.has(key):
				var relation: int=s.relations[other.id] if c.id==g.me.id else (s.relations[c.id] if other.id==g.me.id else 0)
				s.ties[key]={"trust":relation,"pact":"Мир","route":false,"last":0,"proposal":0}
	for h in s.heroes:
		h.merge({"friends":[],"captor":-1,"history":[0,0,0]})
	if not legacy and s.island<0:
		var isle: int=g.grid.cell(g.grid.width/2,2)
		s.island=isle
		g.grid.tiles[isle]=3
		g.grid.sites.erase(isle)
		for p in g.grid.near(isle):
			g.grid.tiles[p]=0
			g.grid.sites.erase(p)
		s.forts[isle]=int(g.eco.rules.camp_hp)*2

func pair(a: int,b: int) -> int:
	return mini(a,b)*3+maxi(a,b)

func tie(g: RefCounted,a: int,b: int) -> Dictionary:
	return g.s.ties[pair(a,b)]

func accord(g: RefCounted,c: Dictionary,id: int,mode: String) -> bool:
	if c.id==id or c.defeated or g.s.nations[id].defeated: return false
	var t:=tie(g,c.id,id)
	var other: Dictionary=g.s.nations[id]
	match mode:
		"Война":
			if t.pact=="Война" or t.proposal>g.s.turn: return false
			t.pact=mode
			t.route=false
			t.trust=-25
		"Мир":
			if t.pact!="Война" or c.stock.food<10: return false
			g.eco.change(c,{"food":10},-1)
			g.eco.change(other,{"food":10})
			t.pact=mode
			t.proposal=g.s.turn+8
			release(g,id,c.id)
			release(g,c.id,id)
		"Союз":
			if t.trust<g.eco.rules.alliance or t.pact!="Мир": return false
			t.pact=mode
		"Караван":
			if t.pact=="Война" or t.route or c.stock.wood<5 or c.cities.is_empty() or other.cities.is_empty(): return false
			c.stock.wood-=5
			t.route=true
			t.source=c.id
			t.last=g.s.turn
		"Дар":
			if t.pact=="Война" or c.stock.food<8 or t.last==g.s.turn: return false
			g.eco.change(c,{"food":8},-1)
			g.eco.change(other,{"food":8})
			t.trust=mini(100,t.trust+8)
			t.last=g.s.turn
		_: return false
	if g.me.id in [c.id,id]:
		g.notify("%s · %s — %s"%[mode,g.eco.civs[c.id].leader,g.eco.civs[id].leader])
	return true

func exchanges(g: RefCounted) -> void:
	for a in 3:
		for b in range(a+1,3):
			var t:=tie(g,a,b)
			var c: Dictionary=g.s.nations[a]
			var other: Dictionary=g.s.nations[b]
			if c.defeated or other.defeated: continue
			if t.pact=="Союз":
				for party in [c,other]:
					if party.research: party.points+=2.
			if not t.route or g.s.turn-t.last<int(g.eco.rules.convoy): continue
			var sender: Dictionary=g.s.nations[t.source]
			var partner: Dictionary=g.s.nations[a if t.source==b else b]
			if sender.stock.food<6 or partner.stock.stone<4 or partner.stock.wood<4: continue
			g.eco.change(sender,{"food":-6,"wood":4,"stone":4})
			g.eco.change(partner,{"food":6,"wood":-4,"stone":-4})
			t.last=g.s.turn
			t.trust=mini(100,t.trust+5)

func swap(c: Dictionary,uid: int) -> bool:
	for u in c.units:
		if u.uid==uid:
			for field in ACTIVE:
				var previous=c[field]
				c[field]=u[field]
				u[field]=previous
			return true
	return false

func train(g: RefCounted,c: Dictionary,role: String) -> bool:
	if c.cities.is_empty() or c.units.size()>=4 or not ROLES.has(role): return false
	if role=="ship" and "sail" not in c.known: return false
	var cost: Dictionary=g.eco.rules.unit_cost[role]
	if not g.eco.enough(c,cost): return false
	for town in c.cities:
		for p in g.grid.near(town):
			if (g.grid.tiles[p]==0)!=(role=="ship") or g.grid.tiles[p]==4 or g.s.forts.has(p) or occupant(g,p): continue
			g.eco.change(c,cost,-1)
			c.units.append({"uid":g.s.next_uid,"role":role,"pos":p,"hp":100,"mp":0,"xp":0,"guard":false})
			g.s.next_uid+=1
			g.observe(c)
			return true
	return false

func occupant(g: RefCounted,p: int) -> Dictionary:
	for c in g.s.nations:
		if c.defeated: continue
		for u in [c]+c.units:
			if u.pos==p: return {"nation":c,"unit":u}
	return {}

func imprison(g: RefCounted,winner: Dictionary,loser: Dictionary) -> void:
	for h in g.s.heroes:
		if h.owner==loser.id:
			var p: Dictionary=g.eco.people[h.id]
			loser.bonus[p.stat]-=p.value
			h.owner=-1
			h.captor=winner.id
			h.pos=winner.pos
			g.s.prison.append({"id":h.id,"from":loser.id,"to":winner.id})
			g.notify(p.name+" в плену")
			break

func release(g: RefCounted,captor: int,id: int) -> void:
	for pr in g.s.prison.duplicate():
		if pr.to!=captor or pr.from!=id: continue
		var h: Dictionary=g.s.heroes[pr.id]
		var p: Dictionary=g.eco.people[pr.id]
		var home: Dictionary=g.s.nations[id]
		h.captor=-1
		h.owner=id if not home.defeated else -1
		h.pos=home.pos
		if h.owner>=0: home.bonus[p.stat]=home.bonus.get(p.stat,0)+p.value
		g.s.prison.erase(pr)
		g.notify(p.name+" освобождён")

func duel(g: RefCounted,c: Dictionary,p: int) -> bool:
	var target:=occupant(g,p)
	if target.is_empty() or target.nation.id==c.id or c.mp<=0 or g.grid.dist(c.pos,p)!=1: return false
	var enemy: Dictionary=target.nation
	if tie(g,c.id,enemy.id).pact!="Война": return false
	var u: Dictionary=target.unit
	var power: int=roundi(g.eco.rules.power[c.role]*g.eco.civs[c.id].attack)+int(c.xp)+int(c.bonus.get("attack",0))
	if "forge" in c.built: power+=6
	if g.grid.tiles[c.pos]==3: power+=4
	u.hp-=roundi(power*(.55 if u.guard else 1.))
	c.mp=0
	c.guard=false
	if u.hp<=0:
		c.xp+=4
		imprison(g,c,enemy)
		if u.uid==enemy.uid: g.check_health(enemy)
		else: enemy.units.erase(u)
	else:
		c.hp-=int(g.eco.rules.power[u.role]*.38)
		g.check_health(c)
	if g.me.id in [c.id,enemy.id]: g.notify("Столкновение · %s · %d ОЗ у цели"%[ROLES[c.role],maxi(0,u.hp)])
	return true

func capture(g: RefCounted,c: Dictionary) -> bool:
	if c.mp<=0 or c.role!="warrior": return false
	for enemy in g.s.nations:
		if enemy.id==c.id or enemy.cities.is_empty() or c.pos!=enemy.cities[0] or enemy.id in c.capitals: continue
		if tie(g,c.id,enemy.id).pact!="Война": continue
		c.capitals.append(enemy.id)
		c.mp=0
		enemy.defeated=true
		imprison(g,c,enemy)
		g.notify("Столица захвачена · "+g.eco.civs[enemy.id].name)
		if enemy.id==g.me.id: g.finish(c.id,"Падение столицы")
		return true
	return false

func objectives(g: RefCounted,c: Dictionary) -> void:
	var mode: int=g.s.options.victory
	var allies:=0
	var vanquished:=0
	for other in g.s.nations:
		if other.id==c.id: continue
		if tie(g,c.id,other.id).pact=="Союз" and not other.defeated: allies+=1
		if other.defeated: vanquished+=1
	if mode in [0,4] and allies==2 and "radio" in c.known: g.finish(c.id,"Мировой союз")
	if mode in [0,5] and vanquished==2: g.finish(c.id,"Военное превосходство")
	if mode in [0,6] and "array" in c.built and c.links.size()>=2 and c.stock.chip>=30 and c.stock.parts>=30:
		g.finish(c.id,"Промышленная независимость")

func plan(g: RefCounted,c: Dictionary) -> void:
	if c.replan>g.s.turn: return
	c.replan=g.s.turn+6
	var mode: int=g.s.options.victory
	c.strategy=PLANS[c.id]
	if mode==4: c.strategy="Дипломатия"
	if mode==5: c.strategy="Завоевание"
	if mode==6: c.strategy="Индустрия"
	if c.stock.food<10 or c.stability<55: c.strategy="Снабжение"
	c.goal=-1
	for other in g.s.nations:
		if c.id==other.id or other.defeated: continue
		var t:=tie(g,c.id,other.id)
		if t.pact=="Война":
			c.strategy="Оборона"
			if c.hp<35 and c.stock.food>=10: accord(g,c,other.id,"Мир")
		elif c.strategy=="Завоевание" and mode in [0,5] and "forge" in c.built and g.s.turn>45 and other.cities and c.seen.get(other.cities[0],"")=="city%d"%other.id:
			accord(g,c,other.id,"Война")
		elif c.strategy in ["Индустрия","Дипломатия","Экспедиция"] and g.s.turn>12 and c.stock.food>24:
			if not t.route: accord(g,c,other.id,"Караван")
			elif c.strategy=="Дипломатия" and other.id!=g.me.id: accord(g,c,other.id,"Союз")
		if t.pact=="Война":
			for pos in c.seen:
				if c.seen[pos]=="city%d"%other.id: c.goal=pos
	for town in c.stores: g.eco.logistics.link(c,town,g.grid,g.eco)
	if c.strategy in ["Завоевание","Оборона"] and c.stock.food>25 and c.units.size()<2:
		train(g,c,"warrior")
	if c.strategy=="Дипломатия" and "lab" in c.built and c.stock.food>24:
		for h in g.s.heroes:
			if h.owner>=0 and h.owner!=c.id and h.loyalty<55:
				g.contacts.persuade(g,c,h)
				break
	if c.strategy=="Индустрия" and "mill" in c.built and "mill" not in c.staff: g.eco.logistics.assign(c,"mill")

func troops(g: RefCounted,c: Dictionary) -> void:
	var original: int=c.uid
	for u in c.units.duplicate():
		if c.defeated: break
		swap(c,u.uid)
		if c.hp<40:
			c.guard=true
			c.hp=mini(100,c.hp+6)
		else:
			for j in g.grid.near(c.pos):
				if duel(g,c,j): break
			if c.mp>0 and c.goal>=0:
				var best: int=c.pos
				for p in g.paths(c):
					if g.grid.dist(p,c.goal)<g.grid.dist(best,c.goal): best=p
				if best!=c.pos: g.move(c,best)
				capture(g,c)
		swap(c,original)
