extends Node2D

# Sprites share one canvas and one font atlas. Rows are on a fixed pitch grid.
const ART := {
	"pine":["   ^   ","  /#\\  "," /%#%\\ ","//@@#\\\\","  ||   "],
	"palm":["__\\|/__"," /^|^\\ ","   /   ","  //   "],
	"peak":["    /\\    ","   /^^\\   ","  /%  #\\  "," /#  /@@\\ ","/##_/@@@@\\"],
	"hill":["  .-^.  ","./::#%\\_"],
	"cave":["   ___   "," ./###\\. ","/#/   \\#\\"],
	"statue":[" .-. "," (:) "," /#\\ "," |%| ","_/_\\_"],
	"ruin":[" _    _","|:|_/|:","|:#| |.","| %|_#|"],
	"city":["    |>> ","  __|_  "," /%##%\\ ","/______\\"," |+[]+| ","_|_|/_|_"],
	"mill":[" i i  "," | |/|","|[]+||","|#@$||"],
	"camp":["  >X<  "," /| |\\ ","/X| |X\\","|#|_|#|"],
	"scout":[" _/^_ "," (o)  "," /#|> "," [@]  "," / \\  "],
	"warrior":["  ^ |"," [V]|","{}#-+"," /%\\|"," / \\ "],
	"ship":["   |>   ","  /|\\   "," /%|#\\  ","\\===== /"," ~~~~~~ "],
	"worker":[" ___ "," (:) "," /H/="," / \\ "],
	"builder":[" _^_ T"," (:) |"," /##-+"," / \\  "],
	"scientist":[" .^.  "," (8) !"," /Y\\/#"," | |  "],
	"engineer":[" __@ "," (o) "," +X/*"," / \\ "],
	"cart":["  __  ","=|##|>"," O  O "]
}
const PALETTE := ["319bbc","83db94","37b18c","edab6f","afb9ed","efc673","87c9bf","e4efff","35a875","649fac"]
var choices := {}
var region := []
var camera_key := Vector3.ZERO
var last_focus := Vector3.INF
var world: Node3D
var session: RefCounted
var grid: RefCounted
var font := ThemeDB.fallback_font
var clock := 0.0
var frame_time := 0.0
var speed := 1.0
var quality := 1
var route := []
var travel := 0.0
var action := ""
var action_time := 0.0
var known := {}
var reveal := {}
var river := {}
var previous_count := 0
var fresh := {}
var flash := 0.0
var pitch := 60.0
var actor_tracks := {}
var last_units := {}

func bind(atlas: Node3D) -> void:
	world = atlas
	grid = atlas.grid
	session = atlas.game
	last_focus=Vector3.INF
	known.clear()
	reveal.clear()
	route.clear()
	actor_tracks.clear()
	last_units.clear()
	previous_count = 0
	fresh.clear()
	river = grid.rivers
	action = ""
	sync()

func sync() -> void:
	var first:=known.is_empty()
	var now: Dictionary=session.me.seen if first else session.revealed
	for i in now:
		if not known.has(i):
			reveal[i] = clock
			known[i] = true
	var total: int = session.me.built.size()+session.me.cities.size()
	if total!=previous_count:
		if session.me.cities: fresh[session.me.cities[0]] = clock
		previous_count = 0
		previous_count=total
	for h in session.s.heroes:
		track(100+h.id,h.pos,h.wake<=session.s.turn and h.owner<0)
	for c in session.s.nations:
		track(c.id,c.pos,not c.defeated)
		for unit in c.units: track(200+unit.uid,unit.pos,not c.defeated)
	queue_redraw()

func track(id: int, pos: int, exists: bool) -> void:
	if not exists or not session.me.visible.has(pos):
		last_units.erase(id)
		actor_tracks.erase(id)
		return
	if last_units.has(id) and last_units[id]!=pos and speed>0:
		actor_tracks[id] = [last_units[id],pos,clock]
	last_units[id] = pos

func effect(key: String) -> void:
	if speed==0: return
	action = key
	action_time = clock
	flash = .38

func travel_path(path: Array) -> void:
	route = path.duplicate() if speed>0 else []
	travel = clock

func _process(dt: float) -> void:
	if world==null or not visible or speed==0: return
	frame_time += dt
	clock += dt*speed
	if frame_time < 1.0/[12.,24.,45.][quality] and route.is_empty() and not world.dragging: return
	frame_time = 0.
	if clock-action_time>1.1: action = ""
	if clock-travel>=maxi(0,route.size()-1)*.19: route.clear()
	flash=maxf(0.,flash-dt*2.)
	queue_redraw()

func screen(i: int) -> Vector2:
	var point: Vector3=grid.point(i,false)
	point.y=0.
	return world.camera.unproject_position(point)

func location(id: int,i: int) -> Vector2:
	if actor_tracks.has(id):
		var tr: Array = actor_tracks[id]
		var t: float = (clock-tr[2])/.43
		if t<1.: return screen(tr[0]).lerp(screen(i),smoothstep(0.,1.,t))
		actor_tracks.erase(id)
	return screen(i)

func letters(rows: Array, base: Vector2, height: float, tint: Color, sway := 0., amount := 1., state := "") -> void:
	var size_px := clampi(roundi(height/rows.size()*1.35),7,36)
	var step := Vector2(size_px*.57,size_px*.79)
	var phase := clampf((clock-action_time)/.95,0.,1.)
	for y in rows.size():
		var line: String = rows[y]
		if y==rows.size()-1 and state in ["walk","run","retreat"] and int(clock*13)%2:
			line = "  >| "
		var rowpos := base-Vector2(step.x*line.length()*.5,step.y*(rows.size()-1-y))
		rowpos.x += sway*(1.-float(y)/rows.size())
		for x in line.length():
			var ch := line[x]
			if ch==" " or y<(1.-amount)*rows.size(): continue
			var at := rowpos + Vector2(x*step.x,0)
			var col := tint.lerp(Color.WHITE,.40*(1.-float(y)/rows.size()))
			if ch in ["@","#","%"]: col=col.lightened(.08)
			if ch in [">","+","*","$"] and tint.a>.6: col=Color("ffcd74")*(.88+.12*sin(clock*5+x))
			if state in ["stone","revive"]:
				var rock := phase if state=="stone" else 1.-phase
				if float(y)/rows.size()<rock:
					col=Color("8b9baa")
					if (x+y)%3==0: ch="/"
					if state=="revive": at.y+=phase*phase*height
			draw_char_outline(font,at,ch,size_px,3,Color(.01,.05,.09,.78*tint.a))
			draw_char(font,at,ch,size_px,col)

func actor(at: Vector2, role: String, tint: Color, state: String, badge := "") -> void:
	var scale_px := clampf(pitch*.94,29,116)
	var pose := at+Vector2(0,-2.0+sin(clock*3)*1.4)
	var hit := sin(clampf(clock-action_time,0.,1.)*PI)
	if state in ["walk","run","retreat"]: pose.y -= absf(sin(clock*13))*5
	if state=="attack": pose.x += hit*scale_px*.33
	if state=="hurt": pose.x -= hit*8; tint=tint.lerp(Color.RED,hit)
	if state=="guard": letters(["[ ]"],pose,scale_px*.35,Color.CYAN)
	if state=="win": pose.y -= hit*15
	draw_circle(at,scale_px*.28,Color(.025,.055,.11,.73))
	draw_arc(at,scale_px*.31,0,TAU,24,tint,2.)
	var rows: Array = ART.get(role,ART.scout).duplicate()
	if badge!="": rows[0]=badge
	letters(rows,pose,scale_px,tint,1.5*sin(clock*2),1.,state)

func _draw() -> void:
	if not world or not world.visible or not session: return
	var bounds := get_viewport_rect().grow(100)
	pitch = get_viewport_rect().size.y/world.camera.size
	var me: Dictionary = session.me
	var far := pitch<28
	var now: int = session.s.turn
	var view_key:=Vector3(world.camera.size,bounds.size.x,bounds.size.y)
	if last_focus.distance_to(world.focus)>2. or view_key!=camera_key:
		last_focus=world.focus
		camera_key=view_key
		var size_x:int=grid.width
		var size_y:int=grid.height
		var reach:=ceili(bounds.size.length()/pitch*.53)+4
		var x:=int(last_focus.x/1.732)
		var y:=int(last_focus.z/1.5)
		region.clear()
		for j in range(maxi(0,y-reach),mini(size_y,y+reach+1)):
			for k in range(maxi(0,x-reach),mini(size_x,x+reach+1)):
				region.append(j*size_x+k)
	for i in region:
		if not me.seen.has(i): continue
		var at := screen(i)
		if not bounds.has_point(at): continue
		var amount := 1.
		if reveal.has(i):
			amount=clampf((clock-reveal[i])/.38,0.,1.) if speed>0 else 1.
			if amount<1.: draw_circle(at,pitch*.78,Color(.04,.08,.14,1.-amount))
			else: reveal.erase(i)
		var tile: int = grid.tiles[i]
		var tint := Color(PALETTE[tile])
		if not me.visible.has(i): tint=tint.lerp(Color("44586d"),.55)
		var code: String = me.seen[i]
		var wind := sin(clock*1.5+i)*pitch*.05
		if river.has(i) and me.seen.has(river[i]):
			var dest := screen(river[i])
			draw_line(at,dest,Color("196782"),maxf(2,pitch*.14))
			if not far:
				for n in 4:
					var f := fmod(clock*.45+n*.25,1.)
					letters(["||" if grid.tiles[i] in [3,4] else "~~"],at.lerp(dest,f),9,Color("8eeeff"))
		if me.has("roads") and me.roads.has(i):
			for j in me.roads[i]:
				if me.seen.has(j):
					draw_dashed_line(at,screen(j),Color("ffc785"),3.,6.)
					if not far and quality>0 and i%3==0:
						letters(ART.cart,at.lerp(screen(j),fmod(clock*.35,1.)),20,Color("ffd378"))
		if not far and code=="":
			if tile in [2,8] and world.trees:
				for n in (3 if quality>0 else 1):
					var delta := Vector2((n-1)*.41,.2+.22*(n%2))*pitch
					letters(ART.pine if tile==2 else ART.palm,at+delta,pitch*(.68+.17*(n%2)),tint,wind,amount)
			elif tile in [3,4]:
				letters(ART.peak if tile==4 else ART.hill,at+Vector2.DOWN*pitch*.25,pitch*(1.12 if tile==4 else .48),tint,0.,amount)
			elif pitch>73 and tile!=0:
				letters(["  .  "," '\\/' "],at+Vector2.LEFT*.31*pitch,pitch*.22,tint,wind)
		if pitch>70 and quality>0 and code=="":
			var resource: String=session.eco.rules.gather[tile]
			var icon: String={"food":"vYv","stone":"<o>","wood":"|||","sand":":::","":"~"}.get(resource,"")
			letters([icon],at+Vector2(-.37,.47)*pitch,10,tint.lightened(.36))
		if code=="" or amount<.2: continue
		if code.begins_with("city"):
			var id := int(code.right(1))
			var city_color := Color(session.eco.civs[id].color).lightened(.36)
			var build := clampf((clock-fresh.get(i,-10.))/.6,.15,1.) if speed>0 else 1.
			letters(ART.city,at+Vector2(-.18,.19)*pitch,clampf(pitch,33,125),city_color,0.,build)
			if not far and id==me.id and me.built:
				var side := at+Vector2(.44,.15)*pitch
				letters(ART.mill,side,pitch*.65,city_color,0.,build)
				for k in 4:
					var f := fmod(clock*.6+.25*k,1.)
					letters(["*" if f<.3 else ":"],side+Vector2(sin(f*6.)*.11,-.66-.51*f)*pitch,10,Color(.95,.94,.75,1.-f))
				if quality>0:
					var jobs := ["builder" if me.queue else "worker","scientist" if "lab" in me.built else "engineer","cart"]
					letters(ART[jobs[int(clock*.25+i)%3]],at+Vector2(sin(clock)*.53,.47)*pitch,pitch*.36,Color("ffb25f"),1.,1.,"walk")
		elif code=="camp":
			letters(ART.camp,at,pitch*(1.3 if i==session.s.island else .95),Color("ff6a61"))
			if i==session.s.island: letters(["<< I >>"],at+Vector2.UP*pitch,15,Color("ffd276"))
		elif not far and ART.has(code): letters(ART[code],at+Vector2.DOWN*.2*pitch,pitch*.65,Color("c5cede"),0.,amount)
	for h in session.s.heroes:
		if h.captor<0 and h.owner<0 and h.wake<=now and me.visible.has(h.pos):
			var badge: String = ["-O-O-","[^^]"," \\V/ "," <^> "," .oO. "," _/~ ","[=.=]","/^^^\\"," >o< "," =v= "," /|> ","[+^+]","(###)"][h.id%13]
			actor(location(100+h.id,h.pos)+Vector2(-.23,.33)*pitch,"scout",Color("ffbb57"),"walk" if actor_tracks.has(100+h.id) else "",badge)
	for c in session.s.nations:
		if c.defeated: continue
		for u in c.get("units",[]):
			if me.visible.has(u.pos): actor(location(200+u.uid,u.pos),u.role,Color(session.eco.civs[c.id].color).lightened(.25),"")
		if not me.visible.has(c.pos): continue
		var pos := location(c.id,c.pos)
		var state := action if c.id==me.id else ""
		if state=="build": role_worker(pos,"builder")
		if state=="harvest": role_worker(pos,"worker")
		if c.id==me.id and route.size()>1:
			var progress := minf((clock-travel)/.19,route.size()-1.001)
			var k := floori(progress)
			pos=screen(route[k]).lerp(screen(route[k+1]),progress-k)
			state="run" if route.size()>3 else "walk"
		var role: String = "ship" if grid.tiles[c.pos]==0 else c.get("role","scout")
		actor(pos+Vector2(.26,.39)*pitch,role,Color(session.eco.civs[c.id].color).lightened(.38),state)
	if quality>0 and speed>0:
		if quality>0:
			for k in 3:
				var pos:=Vector2(fposmod(clock*12.+k*527.,bounds.size.x)-85.,80.+k*240.+sin(clock*.22)*14.)
				for layer in 3:
					letters(["..:-~~~~~-:..","  '  - - -   "],pos+Vector2(layer*29.,layer*8.),17,Color(.45,.75,1.,.11))
		var snow: bool = grid.tiles[me.pos] in [6,7]
		var window := get_viewport_rect().size
		for i in (84 if snow or now%7==0 else 28):
			var p := Vector2(fposmod(i*193+clock*17,window.x),fposmod(i*79+clock*(35 if snow or now%7!=0 else 265),window.y))
			draw_char(font,p,"*" if snow else ("/" if now%7==0 else "."),14,Color(.71,.95,1.,.43))


func role_worker(at: Vector2, role: String) -> void:
	var swing:=sin((clock-action_time)*15.)
	letters(ART[role],at+Vector2(-.40,.26)*pitch+Vector2.UP*absf(swing)*5.,pitch*.64,Color("ffdb88"),swing*3.)
