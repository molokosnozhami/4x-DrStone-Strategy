extends "res://scripts/ui/kit.gd"

const Session = preload("res://scripts/core/session.gd")
const Atlas = preload("res://scripts/world/atlas.gd")
const Map = preload("res://scripts/ui/minimap.gd")
const Grid = preload("res://scripts/world/grid.gd")
const Saves = preload("res://scripts/core/saves.gd")
var command := preload("res://scripts/ui/command.gd").new()
var soundtrack := preload("res://scripts/core/music.gd").new()
var saves := Saves.new()
var game := Session.new()
var map := Atlas.new()
var opts: Dictionary = Session.DEFAULTS.duplicate()
var playing := false
var compact := true
var zoom_chart := 1.0
var selected := -1
var save_error := ""
var config := ConfigFile.new()

func _ready() -> void:
	setup()
	get_tree().auto_accept_quit=false
	add_child(soundtrack)
	add_child(map)
	add_child(map.glyphs)
	move_child(map.glyphs,0)
	map.picked.connect(select)
	if "--check-campaign" in OS.get_cmdline_user_args():
		# Exercise the packaged data and scene without touching any save slot.
		game.start(opts)
		enter(game)
		found()
		game.eco.order(game.me,"fire",true)
		for step in 3: game.next_turn()
		if "fire" in game.me.known:
			await get_tree().process_frame
			await get_tree().process_frame
			print("ATLAS_LINUX_OK · ",DisplayServer.get_name())
			await quit_game()
		else: get_tree().quit(1)
		return
	config.load("user://settings.cfg")
	for key in prefs: prefs[key]=config.get_value("look",key,prefs[key])
	apply_look()
	scale_ui = config.get_value("video","scale",1.0)
	map.trees = config.get_value("video","trees",true)
	menu()

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree():
		quit_game()

func quit_game() -> void:
	soundtrack.silence()
	await get_tree().create_timer(.36).timeout
	get_tree().quit()

func menu() -> void:
	playing = false
	soundtrack.change(0,prefs.audio>0)
	map.visible = false
	map.glyphs.hide()
	map.controls = false
	reset(true)
	var head := col(ui,0)
	anchor(head,0,.5,90,-348,590,-155)
	label(head,"A T L A S     /     0 2       +       3 7 0 0   Л Е Т",16,GREEN)
	label(head,"DR. STONE",78)
	label(head,"REBIRTH OF CIVILIZATION",25,BLUE)
	var shell := panel(ui,PAPER,21)
	anchor(shell,0,.5,86,-144,565,266)
	var left := col(shell,11)
	var latest := -1
	var stamp := ""
	for i in Saves.SLOTS.size():
		var meta := saves.preview(i)
		if not meta.is_empty() and meta.time>=stamp:
			latest = i
			stamp = meta.time
	button(left,"Новая игра",setup_run,true)
	button(left,"Продолжить",load_game.bind(latest),false,"Последняя запись",latest>=0)
	button(left,"Загрузить игру",slots)
	button(left,"Энциклопедия",guide)
	button(left,"Настройки",settings)
	button(left,"Об игре",about)
	button(left,"Выход",quit_game)
	label(left,"ЗЕМЛЯ     /     23° 26′     /     1 а. е.",15,BLUE)
	if save_error!="": label(left,save_error,16,OCHRE)

func setup_run() -> void:
	dialog("Новая экспедиция",menu,1150,854)
	var cards := row(page,12)
	for index in 3:
		var civ: Dictionary = game.eco.civs[index]
		var current: bool=opts.player==index
		var cell := panel(cards,Color(civ.color).lerp(PAPER,.69 if current else .87))
		grow(cell)
		cell.size_flags_stretch_ratio=1.21 if current else 1.
		var block := col(cell,4)
		var heading := label(block,civ.leader,23,Color(civ.color).lightened(.62))
		heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		portrait(block,index,208 if current else 178,5 if current else 0).scene_card=true
		button(block,["Царство науки","Американская наука","Империя силы"][index],choose_civ.bind(index),current)
		label(block,civ.ability,16,OCHRE)
		if current: label(block,civ.description,15,INK,true)
		if current and prefs.motion:
			cell.pivot_offset=Vector2(185,166)
			cell.scale=Vector2.ONE*.92
			cell.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(cell,"scale",Vector2.ONE,.27)
	var options := {
		"size_id":["Размер",["40 × 30","80 × 60","120 × 90","160 × 120"]],
		"learn":["Подсказки",["Выкл.","Вкл."]],"kind":["Мир",Grid.TYPES],"difficulty":["Сложность",["Легко","Обычно","Трудно"]],
		"speed":["Темп",["Быстрый","Обычный","Медленный"]],
		"raids":["Набеги Ибары",["Без набегов","Раз в 9 ходов","Раз в 5 ходов"]],
		"people":["Независимые специалисты",["3","6","9","13"]],
		"events":["Мировые события",["Нет","Раз в 12 ходов","Раз в 6 ходов"]],
		"victory":["Победа",game.strategy.VICTORIES]}
	var pair := row(page,25)
	var cols := [col(pair),col(pair)]
	for box in cols: grow(box)
	for k in options:
		choice(cols[options.keys().find(k)%2],options[k][0],options[k][1],opts[k],func(i): opts[k]=i)
	var line := row(page)
	grow(label(line,"Зерно мира"))
	var input := LineEdit.new()
	line.add_child(input)
	input.custom_minimum_size.x = 190
	input.text = str(opts.seed)
	input.text_changed.connect(func(t): opts.seed=t.to_int() if t.is_valid_int() else t.hash())
	button(line,"Случайно",func(): opts.seed=randi(); input.text=str(opts.seed))
	button(page,"Открыть атлас   →",new_game,true)

func choose_civ(index: int) -> void:
	opts.player=index
	setup_run()

func apply_look() -> void:
	soundtrack.change(game.me.known.size() if playing else 0,prefs.audio>0)
	map.ascii=prefs.style==0
	map.glyphs.quality=0 if prefs.lite else prefs.quality
	map.density=[.7,1.,1.4][prefs.density]
	map.glyphs.speed=float(prefs.motion)
	if not prefs.motion:
		map.glyphs.route.clear()
		map.glyphs.action=""
		map.glyphs.actor_tracks.clear()
	globe.material.set_shader_parameter("motion",float(prefs.motion))
	if playing:
		map.position_camera()
		map.refresh()

func change_look(value: int, key: String) -> void:
	prefs[key]=value
	config.set_value("look",key,value)
	config.save("user://settings.cfg")
	apply_look()
	settings()

func new_game() -> void:
	var fresh := Session.new()
	fresh.start(opts)
	enter(fresh)
	save_game(0,false)

func enter(session: RefCounted) -> void:
	game = session
	command.connect_session(self)
	soundtrack.change(game.me.known.size(),prefs.audio>0)
	playing = true
	map.visible = true
	map.attach(game)
	selected = game.me.pos
	hud()

func resume() -> void:
	if playing: hud()
	else: menu()

func open_book(title: String) -> void:
	map.controls = false
	dialog(title,resume)

func settings() -> void:
	open_book("Настройки")
	var video := {
		"audio":["Музыка и эффекты",["Нет","Да"]],
		"style":["Карта",["Живой ASCII","Классическая 3D"]],
		"blur":["Размытие стекла",["Нет","Мягкое","Среднее","Глубокое"]],
		"alpha":["Прозрачность",["Низкая","Средняя","Высокая"]],
		"density":["Плотность символов",["Редкая","Обычная","Плотная"]],
		"quality":["Детализация ASCII",["Экономная","Средняя","Высокая"]],
		"motion":["Анимации",["Отключены","Включены"]],
		"lite":["Сниженная нагрузка",["Нет","Да"]]}
	for k in video: choice(page,video[k][0],video[k][1],prefs[k],change_look.bind(k))
	choice(page,"Масштаб текста",["90%","100%","110%"],roundi((scale_ui-.9)*10),func(i):
		scale_ui = .9+.1*i
		config.set_value("video","scale",scale_ui)
		config.save("user://settings.cfg")
		settings())
	choice(page,"Растительность",["Выкл.","Вкл."],int(map.trees),func(i):
		map.trees=bool(i)
		config.set_value("video","trees",map.trees)
		config.save("user://settings.cfg")
		if playing: map.refresh())
	button(page,"Переключить полный экран",func():
		var full := DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN))

func about() -> void:
	open_book("Об игре")
	label(page,"Dr. Stone · Rebirth of Civilization",24,GREEN)
	label(page,"Неофициальная одиночная стратегия. Версия 0.2. Процедурная графика и локальная симуляция на Godot 4. Исходный код распространяется по GPLv3.",18,INK,true)

func guide() -> void:
	open_book("Полевой справочник")
	for pair in [
		["01   Первые шаги","Основать поселение → заказать лесопилку → начать обжиг. Завершайте ходы. Стройте печь для стекла, шахту для руды и ферму для еды. Для следующих поселений отойдите на 5 клеток от любого города."],
		["02   Разведка","WASD или средняя кнопка мыши — карта, Q/E — поворот, колесо — масштаб. ЛКМ выбирает клетку, ПКМ ведёт отряд по точкам. Море доступно после паруса. Горы непроходимы. В руинах есть припасы, у статуй — люди."],
		["03   Встречи","Золотые знаки отмечают свободных специалистов. Подойдите на соседнюю клетку. Подарок повышает шанс найма. Красный лагерь можно атаковать раз за ход. В своём поселении отряд лечится."],
		["04   Возрождение","После оптики стройте лабораторию и исследуйте возрождение. Она начнёт превращать стекло в эликсир. Выберите профессию в разделе хозяйства. Следите за жильём и едой."],
		["05   Победа","По умолчанию побеждает первый, кто раскроет тайну окаменения или возродит 20 жителей при стабильности от 80 и запасе пищи. После 150 ходов сравниваются очки. Потеря отряда или нулевая стабильность означают поражение."],
		["06   Новые пути к победе","Мировой союз требует радиосвязи и соглашений с обеими державами. Военная победа наступает после выбытия соперников. Для промышленной соедините два внешних склада со столицей, постройте завод электроники и накопите 30 схем и 30 деталей."],
		["07   Остров","Морской отряд строится после паруса в прибрежном городе. Каждые 40 ходов Ибара посылает импульс. Запасите 4 стекла для отражения или уничтожьте цитадель на северном острове."],
		["08   Клавиши","Tab — панели · G — сетка ASCII · ПКМ по мини-карте — смена охвата · Пробел — ход · F — отряд · N — наука · B — хозяйство · F5 / F9 — быстрая запись и загрузка · Esc — меню. Автосохранение обновляется при старте игры и после каждого хода."]]:
		label(page,pair[0],21,GREEN)
		label(page,pair[1],17,INK,true)

func slots() -> void:
	open_book("Записи экспедиций")
	for i in Saves.SLOTS.size():
		var meta := saves.preview(i)
		var box := col(panel(page))
		label(box,Saves.SLOTS[i],20,GREEN)
		label(box,"Пусто" if meta.is_empty() else "%s · ход %d · мир %d · %s"%[meta.name,meta.turn,meta.seed,meta.time],16,INK,true)
		var buttons := row(box)
		button(buttons,"Загрузить",load_game.bind(i),false,"",not meta.is_empty())
		if playing and i>=2: button(buttons,"Записать" if meta.is_empty() else "Перезаписать",save_game.bind(i,true),true)

func save_game(i: int, manual: bool) -> void:
	if saves.save(game,i):
		save_error = ""
		if manual: game.notify("Сохранено · "+Saves.SLOTS[i])
	else: save_error = "Не удалось записать игру"
	if manual: hud()

func load_game(i: int) -> void:
	var restored := saves.restore(i)
	if restored:
		save_error = ""
		enter(restored)
	else:
		save_error = "Запись отсутствует или повреждена"
		resume()

func center() -> void:
	map.center(game.me.pos)
	select(game.me.pos,false)

func select(i: int, order: bool) -> void:
	selected = i
	if order:
		var collection: bool=game.grid.sites.has(i)
		var choices := game.paths(game.me)
		var walk: Array = [game.me.pos]+choices.get(i,{"route":[]}).route
		if game.move(game.me,i):
			soundtrack.cue(370)
			map.glyphs.travel_path(walk)
			if collection: map.glyphs.effect("harvest")
			game.me.auto = false
			map.refresh()
		else: game.notify("Маршрут недоступен. Проверьте запас хода и рельеф.")
	hud()

func end_turn() -> void:
	var project: String=game.me.research
	var old_hp: int=game.me.hp
	var built: int=game.me.built.size()
	game.next_turn()
	soundtrack.change(game.me.known.size(),prefs.audio>0)
	soundtrack.cue(220 if game.me.hp>=old_hp else 110)
	if game.me.hp<old_hp: map.glyphs.effect("hurt")
	elif built<game.me.built.size(): map.glyphs.effect("build")
	selected = game.me.pos
	map.refresh()
	save_game(0,false)
	hud()
	if modal==null and project and project in game.me.known: discovery(project)

func discovery(key: String) -> void:
	soundtrack.cue(880)
	open_book("Открытие   /   "+game.eco.tech[key].name)
	var scene := preload("res://scripts/ui/blueprint.gd").new()
	scene.key=key
	scene.moving=prefs.motion>0
	scene.custom_minimum_size.y=310
	page.add_child(scene)
	label(page,game.eco.tech[key].effect,22,GREEN,true)
	button(page,"Научная сеть",science)
	button(page,"К экспедиции",hud,true)

func hud() -> void:
	reset(false)
	map.controls = true
	var c := game.me
	var e := game.eco
	map.markers(selected)
	if compact:
		field_hud()
		check_events()
		return
	var epoch: int=mini(3,c.known.size()/3)
	var top := panel(ui,[PAPER,Color("112836"),Color("17344a"),Color("242247")][epoch],10)
	anchor(top,0,0,16,12,-16,88)
	top.anchor_right=1
	var bar := row(top,8)
	stat_tile(bar,"ХОД",game.s.turn,"",OCHRE)
	stat_tile(bar,"ЖИТЕЛИ",e.pop(c),"/%d"%e.beds(c),GREEN)
	stat_tile(bar,"ПИЩА",c.stock.food,"",GREEN)
	stat_tile(bar,"НАУКА",e.science(c),"",BLUE)
	stat_tile(bar,"ТРУД",e.labor(c),"",BLUE)
	stat_tile(bar,"ЭНЕРГИЯ",8 if "plant" in c.built else 0,"",OCHRE)
	stat_tile(bar,"ПОРЯДОК",c.stability,"%",GREEN)
	button(bar,"Панели" if compact else "Свернуть",toggle_panels)
	button(bar,"Записи",slots)
	button(bar,"Меню",pause)
	var left := panel(ui)
	anchor(left,0,0,18,104,311,653)
	left.visible=not compact
	var field := col(left)
	var identity := row(field)
	var face := portrait(identity,c.id,68,5)
	face.custom_minimum_size.x=65
	label(identity,e.civs[c.id].leader,18,GREEN,true)
	var target: Array = []
	e.chain(c.target,target)
	var remaining := target.filter(func(k): return k not in c.known)
	label(field,"Цель · "+e.tech[c.target].name,16,OCHRE,true)
	if remaining: label(field,"Далее · "+e.tech[remaining[0]].name,16)
	button(field,"Наука    N",science,true)
	button(field,"Хозяйство    B",economy)
	button(field,"Люди и торговля",diplomacy)
	var more:=row(field)
	grow(button(more,"Города",command.warehouses))
	grow(button(more,"Корпус",command.army))
	grow(button(more,"?",guide,false,"Справочник"))
	var diary := scroll(field)
	label(diary,"ПОЛЕВОЙ ЖУРНАЛ",15,OCHRE)
	if game.s.options.get("learn",1)==1:
		var step:=lesson()
		if step:
			var note:=label(diary,step,15,BLUE,true)
			if prefs.motion:
				note.modulate.a=.4
				note.create_tween().tween_property(note,"modulate:a",1.,.26)
	if save_error: label(diary,save_error,16,OCHRE,true)
	for message in game.s.news.slice(0,8): label(diary,message,15,INK,true)
	var right := panel(ui)
	anchor(right,1,0,-328,104,-18,653)
	right.visible=not compact
	inspect_cell(scroll(right))
	var bottom := panel(ui)
	anchor(bottom,0,1,18,-175,218,-18)
	var mini := Map.new()
	bottom.add_child(mini)
	mini.setup(map)
	bottom.visible=not compact
	var actions := panel(ui)
	anchor(actions,.5,1,-445,-146,445,-18)
	var commands := col(actions)
	var info := row(commands)
	grow(label(info,"%s     %d ОЗ    /    %d очк. хода" % [game.strategy.ROLES[c.role],c.hp,c.mp],18))
	button(info,"К отряду   F",center)
	button(info,"Стоп" if c.auto else "Авторазведка",func(): c.auto=not c.auto; hud())
	var actions_row := row(commands)
	var project: String = e.tech[c.research].name+"  %d/%d" % [c.points,ceilf(e.tech[c.research].points*e.speed)] if c.research else "Наука свободна"
	grow(label(actions_row,project,16,GREEN))
	button(actions_row,"Завершить ход   →",end_turn,true)
	if c.research: meter(commands,c.points,e.tech[c.research].points*e.speed,BLUE)
	elif c.queue: meter(commands,c.work,e.buildings[c.queue[0]].time*e.speed,OCHRE)
	check_events()

func field_hud() -> void:
	var c:=game.me
	var g:=game.grid
	var ink:=Color("061624")
	var status:=panel(ui,ink,18)
	anchor(status,0,0,22,20,310,122)
	var stats:=col(status,5)
	var header:=row(stats)
	grow(label(header,game.strategy.ROLES[c.role].to_upper(),16,INK))
	label(header,"%d / 100"%c.hp,18)
	var health:=row(stats,3)
	for i in 10:
		var tick:=ColorRect.new()
		tick.color=Color("69f6df") if c.hp>=10*(i+1) else Color("2a444e")
		if c.hp>i*10 and c.hp<(i+1)*10: tick.color=OCHRE
		tick.custom_minimum_size.y=10
		grow(tick)
		health.add_child(tick)
	var moves:=row(stats)
	grow(label(moves,"МАРШ   %02d"%c.mp,15,GREEN))
	label(moves,"ПИЩА   %02d"%c.stock.food,15,OCHRE)
	var chart:=panel(ui,ink,12)
	anchor(chart,1,0,-227,20,-22,228)
	var area:=col(chart,4)
	var location:=label(area,"КАРТА    %02d  /  %02d"%[c.pos%g.width,c.pos/g.width],16)
	location.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var mini:=Map.new()
	area.add_child(mini)
	mini.setup(map,true)
	var caption:=label(area,"ОТКРЫТО    %d %%"%roundi(100.*c.seen.size()/g.tiles.size()),15,OCHRE)
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var dock:=panel(ui,ink,14)
	anchor(dock,0,1,20,-73,-20,-18)
	dock.anchor_right=1
	var line:=row(dock,10)
	grow(label(line," ХОД   %03d"%game.s.turn,18,OCHRE))
	for item in [["[F]  К отряду",center],["Наука    N",science],["Хозяйство    B",economy],["[G]  Сетка",toggle_grid],["[Tab]  Панели",toggle_panels],["[Esc]  Меню",pause]]:
		if item[1]==toggle_grid and not map.ascii: continue
		var b:=button(line,item[0],item[1])
		b.add_theme_stylebox_override("normal",panel_style(Color.TRANSPARENT,Color.TRANSPARENT,8))
		b.add_theme_font_size_override("font_size",16)
		b.add_theme_color_override("font_color",GREEN if item[1]==toggle_grid and map.show_grid else Color("c2dfe5"))
	button(line,"[Пробел]   Завершить ход",end_turn,true)
	var hint:=lesson() if game.s.options.get("learn",1)==1 else ""
	if save_error: hint=save_error
	if selected!=c.pos:
		var found_cell: bool=c.seen.has(selected)
		var biome: String=Grid.NAMES[g.tiles[selected]] if found_cell else "Неизвестная земля"
		hint="%s   ·   %02d / %02d"%[biome,selected%g.width,selected/g.width]
		if found_cell and game.eco.rules.gather[g.tiles[selected]]:
			hint+="   ·   "+game.eco.resources[game.eco.rules.gather[g.tiles[selected]]]
		if map.ascii and map.glyphs.choices.has(selected): hint+="   ·   ПКМ  Идти за %d очк."%map.glyphs.choices[selected].cost
	if not c.cities or hint:
		var prompt:=panel(ui,ink,12)
		anchor(prompt,0,1,22,-139,285,-85)
		var context:=row(prompt)
		if not c.cities: button(context,"Основать поселение",found,true,"В текущей клетке отряда",game.can_found(c))
		if hint and (c.cities or selected!=c.pos or save_error): label(context,hint,16,INK)
		if selected!=c.pos:
			button(context,"Осмотреть",toggle_panels)
			for h in game.s.heroes:
				if h.pos==selected and c.visible.has(selected) and h.owner<0 and h.captor<0 and h.wake<=game.s.turn:
					button(context,game.eco.people[h.id].name,command.specialist.bind(h),true)
					break

func toggle_grid() -> void:
	if not map.ascii: return
	map.show_grid=not map.show_grid
	hud()

func check_events() -> void:
	if game.s.end!="": result()
	elif game.s.medusa==1: command.island()
	elif game.s.event>=0: event_dialog()

func lesson() -> String:
	var c:=game.me
	if not c.cities: return "01   Нажмите «Основать поселение»."
	if not c.built and not c.queue: return "02   Нажмите B и закажите лесопилку."
	if not c.research and not c.known: return "03   Нажмите N и начните обжиг."
	if not c.known: return "04   ПКМ — движение, G — сетка маршрутов, пробел — следующий ход."
	if "kiln" not in c.built: return "05   Закажите стекольную печь. Для оптики понадобится стекло."
	if "optics" not in c.known: return "06   Изучите оптику и постройте лабораторию."
	if "lab" not in c.built: return "07   Постройте лабораторию в хозяйстве."
	if "revival" not in c.known: return "08   Начните изучать возрождение."
	if not c.revived: return "09   Назначьте профессию нового жителя в хозяйстве."
	return ""

func toggle_panels() -> void:
	compact=not compact
	hud()

func inspect_cell(body: Control) -> void:
	var c := game.me
	var e := game.eco
	var g := game.grid
	var i := selected
	var known: bool = c.seen.has(i)
	var visible_now: bool = c.visible.has(i)
	label(body,"ГЕКС   %d  /  %d" % [i%g.width,i/g.width],15,OCHRE)
	label(body,Grid.NAMES[g.tiles[i]] if known else "Белое пятно",24)
	if known:
		var feature: String = c.seen[i]
		var item: String = e.rules.gather[g.tiles[i]]
		if item: label(body,"Добыча · "+e.resources[item],16)
		if feature.begins_with("city"): label(body,"Поселение · "+e.civs[int(feature.right(1))].leader,16,GREEN,true)
		elif feature: label(body,{"statue":"Статуи · 2","ruin":"Руины","camp":"Лагерь Ибары","cave":"Горная пещера"}[feature],18,OCHRE)
		if not visible_now: label(body,"По последним наблюдениям",15)
	var paths := game.paths(c)
	if paths.has(i): button(body,"Идти · %d очк."%paths[i].cost,select.bind(i,true),true)
	if visible_now and game.s.forts.has(i):
		if i==game.s.island: label(body,"Островная столица Ибары",16,OCHRE,true)
		label(body,"Прочность · %d"%game.s.forts[i])
	for p in g.near(c.pos):
		if game.s.forts.has(p):
			button(body,"Штурм · %d ОЗ"%game.s.forts[p],attack.bind(p),true,"Атака расходует остаток хода",c.mp>0)
	for h in game.s.heroes:
		if h.captor>=0 or h.owner>=0 or h.wake>game.s.turn or not c.visible.has(h.pos): continue
		var person: Dictionary = e.people[h.id]
		label(body,person.name+" · "+person.skill+" · %d кл."%g.dist(c.pos,h.pos),17,GREEN,true)
		button(body,"Переговоры" if game.available(c,h) else "Досье · "+person.name,command.specialist.bind(h),game.available(c,h))
	command.combat(body)
	body.add_child(HSeparator.new())
	label(body,"ПРИКАЗЫ ОТРЯДУ",15,OCHRE)
	if c.cities.size()<4 and c.pos not in c.cities:
		button(body,"Основать у отряда" if c.cities else "Основать поселение",found,true,"В текущей клетке отряда",game.can_found(c))
		if c.cities: label(body,"15 дерева · 10 камня · 10 пищи\nМежду городами от 5 клеток",15)
	button(body,e.civs[c.id].ability+(" · %d"%c.cool if c.cool else ""),use_skill,false,e.civs[c.id].description,c.cool==0)
	label(body,e.civs[c.id].description,15,INK,true)

func use_skill() -> void:
	if not game.ability(game.me): game.notify("Для способности не выполнены условия")
	hud()

func found() -> void:
	game.found(game.me)
	map.refresh()
	center()

func attack(p: int) -> void:
	soundtrack.cue(123)
	game.strike(game.me,p)
	map.glyphs.effect("attack" if game.s.forts.has(p) else "win")
	map.refresh()
	hud()

func science() -> void:
	open_book("Научная дорожная карта")
	var e := game.eco
	var c := game.me
	var chain := []
	e.chain(c.target,chain)
	var network := preload("res://scripts/ui/network.gd").new()
	var zoom_row := row(page)
	grow(label(zoom_row,"Сеть открытий  ·  %d%%"%roundi(zoom_chart*100),16,BLUE))
	button(zoom_row,"−",chart_scale.bind(-.25),false,"Уменьшить",zoom_chart>1.)
	button(zoom_row,"+",chart_scale.bind(.25),false,"Увеличить",zoom_chart<2.)
	var viewport := ScrollContainer.new()
	page.add_child(viewport)
	viewport.custom_minimum_size.y=205*zoom_chart
	viewport.add_child(network)
	grow(network)
	network.custom_minimum_size.x=745*zoom_chart
	network.scale_factor=zoom_chart
	network.setup(self,game,chain)
	label(page,"Щёлкните по открытию, чтобы закрепить цель. Зелёный — изучено, золотой — доступно, серый — нужны условия.",15,INK,true)
	var names := PackedStringArray()
	for k in chain: names.append(e.tech[k].name)
	label(page,"Цель   /   "+" → ".join(names),18,GREEN,true)
	var order_keys := chain.duplicate()
	for key in e.tech:
		if key not in order_keys: order_keys.append(key)
	for k in order_keys:
		if k in c.known: continue
		var t: Dictionary = e.tech[k]
		var missing := e.missing(c,k,true)
		var active: bool = c.research==k
		var color := (Color("51412a") if not missing or active else Color("192e42"))
		var card := col(panel(page,color))
		var line := row(card)
		grow(label(line,t.name,20))
		button(line,"Цель" if c.target==k else "Закрепить",pin.bind(k),false,"",c.target!=k)
		var cost := ceilf(t.points*e.speed)
		var title := ("Опыт · %d/%d"%[c.points,cost] if active else "Изучить · %d ход."%ceili(cost/e.science(c)))
		button(line,title,order.bind(k,true),true,missing,not missing and not c.research)
		label(card,t.effect,16,GREEN,true)
		if not active:
			label(card,"Расход · "+e.describe(e.price(c,t)),16,INK,true)
			if missing: label(card,"Требуется · "+missing,16,OCHRE,true)

func chart_scale(by: float) -> void:
	zoom_chart=clampf(zoom_chart+by,1.,2.)
	science()

func pin(key: String) -> void:
	game.me.target = key
	science()

func order(key: String, technology: bool) -> void:
	if game.eco.order(game.me,key,technology):
		if technology: hud()
		else: economy()

func economy() -> void:
	open_book("Хозяйство и возрождение")
	var e := game.eco
	var c := game.me
	var supply := PackedStringArray()
	for k in c.stock: supply.append("%s %d"%[e.resources[k],c.stock[k]])
	label(page,"    ·    ".join(supply),17,INK,true)
	var control_line:=row(page)
	button(control_line,"Местные склады",command.warehouses)
	button(control_line,"Замены сырья · "+("вкл." if c.alternate else "выкл."),alternative,c.alternate,"Если не хватает дерева, камня, стекла, досок или металла, использовать замену. Цена в карточках учитывает обмен.")
	label(page,"Дополнительные смены · %d из %d. Назначение удваивает выпуск предприятия и отнимает одного рабочего у стройки."%[c.staff.size(),c.jobs["Рабочий"]-1],16,BLUE,true)
	label(page,"Жители   /   %d из %d мест   ·   Возрождено %d"%[e.pop(c),e.beds(c),c.revived],20,GREEN,true)
	label(page,"Пробуждение стоит 1 статую, 1 эликсир и 5 пищи. Нужна технология возрождения.",16,INK,true)
	var jobs := row(page)
	for job in c.jobs:
		button(jobs,"+ "+job+"  %d"%c.jobs[job],revive.bind(job),false,"",c.stock.statue>0 and c.stock.serum>0 and c.stock.food>=5 and e.pop(c)<e.beds(c))
	var queue := PackedStringArray()
	for k in c.queue: queue.append(e.buildings[k].name)
	label(page,"Стройка   /   "+("Очередь свободна" if not queue else " → ".join(queue)),19,GREEN,true)
	if c.queue: label(page,"Вложено %d из %d труда"%[c.work,ceilf(e.buildings[c.queue[0]].time*e.speed)])
	for k in e.buildings:
		var b: Dictionary = e.buildings[k]
		var need := e.missing(c,k,false)
		var built: bool = k in c.built
		var queued: bool = k in c.queue
		var card := col(panel(page,Color("164338") if built else Color("192e42")))
		var line := row(card)
		grow(label(line,b.name,19))
		button(line,"Готово" if built else ("В очереди" if queued else "Строить · %d ход."%ceili(b.time*e.speed/e.labor(c))),order.bind(k,false),true,need,not need and not built and not queued)
		if not b.out.is_empty():
			var recipe: String = e.describe(b["in"])+" → "+e.describe(b.out)
			label(card,"За ход "+recipe,16,GREEN,true)
			if built: button(card,"Снять смену" if k in c.staff else "Назначить смену",assign.bind(k),false,"",k in c.staff or c.staff.size()<c.jobs["Рабочий"]-1)
			if built and not e.enough(c,b["in"]): label(card,"Простой · "+e.describe(b["in"],c),16,OCHRE,true)
		if b.has("effect"): label(card,b.effect,16,INK,true)
		if not built and not queued:
			label(card,"Цена · "+e.describe(e.price(c,b)),16,INK,true)
			if need: label(card,"Не хватает · "+need,16,OCHRE,true)

func alternative() -> void:
	game.me.alternate=not game.me.alternate
	economy()

func assign(key: String) -> void:
	game.eco.logistics.assign(game.me,key)
	economy()

func revive(job: String) -> void:
	if game.eco.revive(game.me,job):
		soundtrack.cue(700)
		map.glyphs.effect("revive")
		open_book("Пробуждение   /   "+job)
		var face:=portrait(page,{"Рабочий":7,"Фермер":11,"Учёный":10,"Инженер":5}[job],370,1)
		face.transform_kind="revive"
		label(page,"Жители · %d    /    Возрождено · %d"%[game.eco.pop(game.me),game.me.revived],21,GREEN)
		button(page,"Вернуться в хозяйство",economy,true)

func diplomacy() -> void:
	open_book("Люди и торговля")
	for c in game.s.nations:
		var box := col(panel(page))
		label(box,game.eco.civs[c.id].name,20,GREEN,true)
		if c.id==game.me.id: label(box,"Ваши очки · %d"%game.score(c))
		else:
			var relation :=game.strategy.tie(game,game.me.id,c.id)
			button(box,"%s  ·  %s  ·  Доверие %d"%[game.eco.civs[c.id].leader,relation.pact,relation.trust],command.diplomacy.bind(c.id),true)
			button(box,"6 пищи за 4 дерева и 4 камня",exchange.bind(c.id),false,"Один обмен за ход",game.s.traded[c.id]<game.s.turn and game.me.stock.food>=6 and not c.defeated and relation.pact!="Война")
		for h in game.s.heroes:
			if h.owner==c.id:
				var p: Dictionary = game.eco.people[h.id]
				var stat: String = {"trust":"доверие","work":"труд","food":"пища","vision":"обзор","attack":"атака","science":"наука"}[p.stat]
				button(box,"%s · %s · %s +%d · верность %d"%[p.name,p.skill,stat,p.value,h.loyalty],command.specialist.bind(h))
	label(page,"Свободные специалисты в поле зрения",20,GREEN)
	for h in game.s.heroes:
		if h.captor<0 and h.owner<0 and h.wake<=game.s.turn and game.me.visible.has(h.pos):
			button(page,game.eco.people[h.id].name+"   →   На карте",locate.bind(h.pos))

func locate(i: int) -> void:
	map.center(i)
	select(i,false)

func exchange(id: int) -> void:
	if game.trade(id): diplomacy()
	else: label(page,"У партнёра недостаточно материалов",17,OCHRE)

func pause() -> void:
	open_book("Экспедиция   /   Мир %d"%game.s.options.seed)
	button(page,"Вернуться на карту",resume,true)
	button(page,"Сохранить или загрузить",slots)
	button(page,"Настройки",settings)
	button(page,"Справочник",guide)
	button(page,"Записать в автосохранение и выйти в меню",leave)

func leave() -> void:
	save_game(0,false)
	if save_error=="": menu()
	else: hud()

func result() -> void:
	map.controls = false
	dialog("Итоги экспедиции",Callable(),740,435)
	label(page,game.s.end,23,GREEN,true)
	for c in game.s.nations:
		label(page,game.eco.civs[c.id].leader+" · %d очков"%game.score(c))
	if not game.me.defeated: button(page,"Продолжить без зачёта",func(): game.s.end=""; hud())
	button(page,"Главное меню",menu,true)

func event_dialog() -> void:
	map.controls = false
	dialog("Полевое донесение",Callable(),720,615)
	var e: Array = game.eco.rules.events[game.s.event]
	var r := game.eco.resources
	portrait(page,game.me.id,265,2)
	label(page,e[0],24,GREEN)
	button(page,"%s · %d %s → %d %s"%[e[1],e[3],r[e[2]],e[5],r[e[4]]],resolve.bind(true),true,"",game.me.stock[e[2]]>=e[3])
	button(page,"Отказаться · −4 стабильности",resolve.bind(false))

func resolve(yes: bool) -> void:
	game.resolve(yes)
	hud()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if modal!=null:
		if event.keycode==KEY_ESCAPE: resume()
		return
	if not playing: return
	match event.keycode:
		KEY_ESCAPE: pause()
		KEY_SPACE: end_turn()
		KEY_F: center()
		KEY_TAB: toggle_panels()
		KEY_G: toggle_grid()
		KEY_N: science()
		KEY_B: economy()
		KEY_F5: save_game(1,true)
		KEY_F9: load_game(1)
