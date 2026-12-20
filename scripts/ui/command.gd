extends RefCounted

var ui: CanvasLayer
var g: RefCounted
var c: Dictionary
var e: RefCounted
var rules: RefCounted

func connect_session(host: CanvasLayer) -> void:
	ui=host
	g=host.game
	c=g.me
	e=g.eco
	rules=g.strategy

func message(text: String) -> void:
	ui.label(ui.page,text,17,ui.OCHRE,true)

func army() -> void:
	ui.open_book("Экспедиционный корпус")
	var page: Control=ui.page
	ui.label(page,"Выберите действующий отряд. У каждого собственный запас хода и здоровья.",17,ui.INK,true)
	for u in [c]+c.units:
		var line: Control=ui.row(ui.panel(page,Color("19364b")))
		ui.grow(ui.label(line,"%s №%d · %d ОЗ · ход %d · опыт %d"%[rules.ROLES[u.role],u.uid+1,u.hp,u.mp,u.xp],17))
		ui.button(line,"На карте" if u.uid==c.uid else "Выбрать",select_unit.bind(u.uid),u.uid==c.uid)
	ui.label(page,"Набор у поселения   /   %d из 5"%[1+c.units.size()],20,ui.GREEN)
	for role in rules.ROLES:
		var price: Dictionary=e.rules.unit_cost[role]
		var line: Control=ui.row(page)
		ui.grow(ui.label(line,rules.ROLES[role]+"  ·  "+e.describe(price),17))
		ui.button(line,"Сформировать",train.bind(role),false,"Флотилии требуется парус и выход к воде",e.enough(c,price) and c.units.size()<4 and not c.cities.is_empty() and (role!="ship" or "sail" in c.known))
	ui.button(page,"Занять оборону до перемещения",guard,false,"Получаемый урон уменьшается на 45%",c.mp>0)
	ui.button(page,"Отступить к ближайшему городу",retreat,false,"Использует доступный маршрут этого хода",c.mp>0 and not c.cities.is_empty())
	ui.label(page,"Во время войны атакуйте соседнюю цель. Чтобы взять столицу, войдите на её клетку дружиной и отдайте приказ захвата. Пленных освобождает мирный договор.",16,ui.BLUE,true)

func select_unit(uid: int) -> void:
	rules.swap(c,uid)
	g.observe(c)
	ui.map.glyphs.route.clear()
	ui.map.glyphs.actor_tracks.erase(c.id)
	ui.map.refresh()
	ui.map.glyphs.actor_tracks.erase(c.id)
	ui.center()

func train(role: String) -> void:
	if rules.train(g,c,role):
		ui.map.refresh()
		army()
	else: message("Не найдено свободное место рядом с поселением.")

func guard() -> void:
	c.mp=0
	c.guard=true
	ui.map.glyphs.effect("guard")
	ui.hud()

func retreat() -> void:
	var best: int=c.pos
	var distance := 99999
	for town in c.cities: distance=mini(distance,g.grid.dist(c.pos,town))
	for p in g.paths(c):
		for town in c.cities:
			if g.grid.dist(p,town)<distance:
				best=p
				distance=g.grid.dist(p,town)
	if best==c.pos: message("Приблизиться к городу за этот ход нельзя.")
	else:
		ui.map.glyphs.effect("retreat")
		ui.select(best,true)

func combat(body: Control) -> void:
	for p in g.grid.near(c.pos):
		var enemy: Dictionary=rules.occupant(g,p)
		if enemy.is_empty() or enemy.nation.id==c.id: continue
		var war: bool=rules.tie(g,c.id,enemy.nation.id).pact=="Война"
		ui.button(body,"Атака · %d ОЗ"%enemy.unit.hp if war else "Переговоры",duel.bind(p) if war else diplomacy.bind(enemy.nation.id),true,"",not war or c.mp>0)
	for other in g.s.nations:
		if other.id!=c.id and other.cities and other.cities[0]==c.pos and rules.tie(g,c.id,other.id).pact=="Война":
			ui.button(body,"Захватить столицу",capture,true,"Нужна дружина",c.role=="warrior" and c.mp>0)

func capture() -> void:
	rules.capture(g,c)
	ui.map.refresh()
	ui.hud()

func duel(p: int) -> void:
	if rules.duel(g,c,p): ui.map.glyphs.effect("attack")
	ui.map.refresh()
	ui.hud()

func warehouses() -> void:
	ui.open_book("Города и снабжение")
	var page: Control=ui.page
	if c.cities.is_empty(): message("Основайте первое поселение.")
	for town in c.cities:
		var box: Control=ui.col(ui.panel(page,Color("153147")))
		var line: Control=ui.row(box)
		var capital: bool=town==c.cities[0]
		ui.grow(ui.label(line,("Столица" if capital else "Поселение")+"  ·  %d / %d"%[town%g.grid.width,town/g.grid.width],20,ui.GREEN))
		ui.button(line,"На карте",ui.locate.bind(town))
		if capital:
			ui.label(box,"Базовый склад · "+e.describe(c.stock),16,ui.INK,true)
			continue
		ui.label(box,"Местный склад · "+e.describe(c.stores[town]),16,ui.INK,true)
		if c.links.has(town): ui.label(box,"Маршрут · %d клеток · до 6 единиц каждого товара за ход"%c.links[town].size(),16,ui.GREEN,true)
		else: ui.button(box,"Проложить путь · "+e.describe(e.rules.road),road.bind(town),true,"По открытым клеткам. Для переправ нужен парус.")
		if c.pos==town:
			for k in c.stores[town]:
				if c.stores[town][k]>0: ui.button(box,"Отправить · "+e.resources[k],ship_goods.bind(town,k))
	ui.label(page,"В остальных городах сырьё копится до отправки. Соберите его отрядом или проложите постоянный путь до столицы.",17,ui.BLUE,true)

func ship_goods(town: int,key: String) -> void:
	if e.logistics.transfer(c,town,key,e): warehouses()
	else: message("Склад столицы полон.")

func road(town: int) -> void:
	if e.logistics.link(c,town,g.grid,e):
		ui.map.refresh()
		warehouses()
	else: message("Проверьте запасы и непрерывность разведанного пути.")

func agreement(id: int,mode: String) -> void:
	if rules.accord(g,c,id,mode): diplomacy(id)
	else: message("Условия соглашения пока не выполнены.")

func diplomacy(id: int) -> void:
	var other: Dictionary=g.s.nations[id]
	var t: Dictionary=rules.tie(g,c.id,id)
	ui.open_book(e.civs[id].leader)
	var line: Control=ui.row(ui.page)
	var face: Control=ui.portrait(line,id,267,3 if t.pact=="Война" else (1 if t.pact=="Союз" else 4))
	face.custom_minimum_size.x=270
	var box: Control=ui.col(line)
	ui.grow(box)
	ui.label(box,t.pact+" · доверие %d"%t.trust,22,ui.GREEN)
	var quote: String=["Общие результаты стоят больше, чем тайные записи.","Предложите обмен. Мне нужны точные условия.","Я хочу знать, кто будет отвечать за безопасность наших людей."][id]
	if t.pact=="Война": quote="Вернём пленных и прекратим сражения. Но сначала нужны припасы."
	ui.label(box,quote,19,ui.INK,true)
	ui.label(box,"Караваны обменивают 6 пищи на 4 дерева и 4 камня раз в 5 ходов. Для союза нужно 25 доверия. Союз приносит по 2 науки за ход. Для дипломатической победы нужны оба союза и радиосвязь.",16,ui.BLUE,true)
	if other.defeated: message("Сторона выбыла из игры."); return
	if t.pact=="Война":
		ui.button(ui.page,"Заключить мир · 10 пищи и обмен пленными",agreement.bind(id,"Мир"),true,"",c.stock.food>=10)
	else:
		ui.button(ui.page,"Передать провиант · 8 пищи за 8 доверия",agreement.bind(id,"Дар"),false,"",t.last!=g.s.turn and c.stock.food>=8)
		ui.button(ui.page,"Караван действует" if t.route else "Открыть караван · 5 дерева",agreement.bind(id,"Караван"),false,"У обеих сторон должны быть города",not t.route and c.stock.wood>=5 and c.cities.size()>0 and other.cities.size()>0)
		ui.button(ui.page,"Заключить союз",agreement.bind(id,"Союз"),true,"",t.trust>=25 and t.pact=="Мир")
		ui.button(ui.page,"Объявить войну",agreement.bind(id,"Война"),false,"Прекращает торговлю",t.proposal<=g.s.turn)
	for pr in g.s.prison:
		if pr.from==id or pr.to==id: message("В плену · "+e.people[pr.id].name)

func specialist(h: Dictionary, mood := 0, note := "") -> void:
	var p: Dictionary=e.people[h.id]
	ui.open_book(p.name+"   /   "+p.skill)
	var line: Control=ui.row(ui.page)
	var face: Control=ui.portrait(line,h.id+4,325,mood)
	face.custom_minimum_size.x=294
	var box: Control=ui.col(line)
	ui.grow(box)
	ui.label(box,p.bio,19,ui.INK,true)
	ui.label(box,"Близкий человек · "+e.people[int(p.friend)].name,17,ui.BLUE,true)
	ui.label(box,"Симпатия · "+e.civs[int(p.likes)].name,17,ui.GREEN,true)
	ui.label(box,"Верность  %d"%h.loyalty,16)
	ui.meter(box,h.loyalty,100,ui.GREEN)
	if note: message(note)
	if g.available(c,h):
		if h.history[c.id]==0:
			ui.label(ui.page,"Прежде чем решать, расскажите, как устроена жизнь в вашем поселении.",18,ui.INK,true)
			ui.button(ui.page,"Обсудить общие цели",approach.bind(h,false))
			ui.button(ui.page,"Поделиться припасами · 3 пищи",approach.bind(h,true),true,"",c.stock.food>=3)
		else:
			ui.button(ui.page,"Пригласить · %d%%"%g.chance(c,h,false),hire.bind(h,false))
			ui.button(ui.page,"Предложить 5 пищи · %d%%"%g.chance(c,h,true),hire.bind(h,true),true,"",c.stock.food>=5)
	elif h.owner>=0 and h.owner!=c.id:
		ui.button(ui.page,"Переманить · 12 пищи и −10 доверия",persuade.bind(h),true,"",c.stock.food>=12 and h.asked[c.id]<g.s.turn and rules.tie(g,c.id,h.owner).pact!="Война")
	elif h.owner<0 and h.captor<0:
		ui.button(ui.page,"Найти на карте",ui.locate.bind(h.pos))

func approach(h: Dictionary,gift: bool) -> void:
	if g.contacts.approach(g,c,h,gift): specialist(h,2,"Я выслушаю ваше предложение.")

func hire(h: Dictionary,gift: bool) -> void:
	var success: bool=g.recruit(c,h,gift)
	ui.map.refresh()
	specialist(h,1 if success else 6,"Я с вами!" if success else "Мне нужно подумать. Поговорим на следующем ходу.")

func persuade(h: Dictionary) -> void:
	var success: bool=g.contacts.persuade(g,c,h)
	ui.map.refresh()
	specialist(h,5 if success else 6,"Я меняю команду." if success else "Пока я останусь здесь.")

func island() -> void:
	ui.map.controls=false
	ui.dialog("Ибара   /   Сигнал с острова",Callable(),730,627)
	ui.portrait(ui.page,3,294,3)
	ui.label(ui.page,"Приближается волна окаменения. Без экрана отряд потеряет до 24 ОЗ и остаток хода, а порядок снизится на 7.",18,ui.INK,true)
	ui.button(ui.page,"Установить экран · 4 стекла",protect.bind(true),true,"",c.stock.glass>=4)
	ui.button(ui.page,"Принять удар",protect.bind(false))

func protect(yes: bool) -> void:
	g.shield(yes)
	ui.map.glyphs.effect("guard" if yes else "stone")
	ui.hud()
