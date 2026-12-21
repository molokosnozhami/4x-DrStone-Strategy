extends RefCounted

func approach(g: RefCounted,c: Dictionary,h: Dictionary,generous: bool) -> bool:
	if not g.available(c,h) or h.history[c.id]>0: return false
	if generous:
		if c.stock.food<3: return false
		c.stock.food-=3
	h.history[c.id]=15 if generous else 5
	return true

func join(g: RefCounted,c: Dictionary,h: Dictionary) -> void:
	var person: Dictionary=g.eco.people[h.id]
	h.owner=c.id
	c.bonus[person.stat]=c.bonus.get(person.stat,0)+person.value
	for other in g.s.heroes:
		if other.owner==c.id and (other.id==person.friend or g.eco.people[other.id].friend==h.id):
			if other.id not in h.friends: h.friends.append(other.id)
			if h.id not in other.friends: other.friends.append(h.id)
			other.loyalty=mini(100,other.loyalty+10)
			h.loyalty=mini(100,h.loyalty+10)
	g.observe(c)

func persuade(g: RefCounted,c: Dictionary,h: Dictionary) -> bool:
	if h.owner<0 or h.owner==c.id or h.asked[c.id]>=g.s.turn or c.stock.food<12: return false
	var t: Dictionary=g.strategy.tie(g,c.id,h.owner)
	if t.pact=="Война": return false
	var old: Dictionary=g.s.nations[h.owner]
	var person: Dictionary=g.eco.people[h.id]
	var chance:=clampi(80-h.loyalty+20*int(person.likes==c.id)+c.known.size()+int(c.bonus.get("trust",0)),5,85)
	h.asked[c.id]=g.s.turn
	c.stock.food-=12
	t.trust-=10
	if g.rng.randi_range(1,100)>chance:
		h.loyalty=maxi(10,h.loyalty-12)
		return false
	old.bonus[person.stat]-=person.value
	h.loyalty=55
	join(g,c,h)
	g.notify(person.name+" меняет сторону")
	return true
