extends Node2D

var shop:=preload("res://scripts/world/printshop.gd").new()
const PALETTE := ["319bbc","83db94","37b18c","edab6f","afb9ed","efc673","87c9bf","e4efff","35a875","649fac"]
# Field equipment by specialist id. The badge stays visible at small scales.
const SPECIALISTS := [
	["scout","ffcb62"],["builder","ff995e"],["warrior","7ddffd"],
	["engineer","71eacf"],["worker","e5a5f2"],["scout","7bdc8b"],
	["scientist","87b5ff"],["worker","ff9865"],["builder","ff94b1"],
	["scientist","d0b4fe"],["scout","ffcf7a"],["warrior","9ebef8"],
	["scout","bded6f"]]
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
var pitch := 60.0
var actor_tracks := {}
var last_units := {}

func bind(atlas: Node3D) -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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

func letters(rows: Array, base: Vector2, height: float, tint: Color) -> void:
	var size_px := clampi(roundi(height/rows.size()*1.35),7,36)
	var step := Vector2(size_px*.57,size_px*.79)
	for y in rows.size():
		var line: String = rows[y]
		var rowpos := base-Vector2(step.x*line.length()*.5,step.y*(rows.size()-1-y))
		for x in line.length():
			var ch := line[x]
			if ch==" ": continue
			var at := rowpos + Vector2(x*step.x,0)
			var col := tint.lerp(Color.WHITE,.40*(1.-float(y)/rows.size()))
			if ch in ["@","#","%"]: col=col.lightened(.08)
			if ch in [">","+","*","$"] and tint.a>.6: col=Color("ffcd74")*(.88+.12*sin(clock*5+x))
			draw_char_outline(font,at,ch,size_px,3,Color(.01,.05,.09,.78*tint.a))
			draw_char(font,at,ch,size_px,col)

func stamp(key: String, foot: Vector2, height: float, variant:=0, tint:=Color.WHITE, step:=0, sway:=0., amount:=1.) -> void:
	var tex:=shop.stamp(key,variant,step)
	var size:=tex.get_size()*(height/tex.get_height())
	var dst:=Rect2(Vector2(-size.x*.5,-size.y*amount),Vector2(size.x,size.y*amount))
	var sub:=Rect2(0.,tex.get_height()*(1.-amount),tex.get_width(),tex.get_height()*amount)
	draw_set_transform(foot,sway)
	var gain:=1.29 if key in ["pine","palm","bush"] else 1.21
	draw_texture_rect_region(tex,dst,sub,tint*Color(gain,gain,gain))
	draw_set_transform(Vector2.ZERO)

func shadow(at: Vector2, radius: float) -> void:
	draw_set_transform(at,0.,Vector2(1.,.32))
	for i in 3:
		draw_circle(Vector2.ZERO,radius*(1.2-.17*i),Color(.008,.023,.052,.42))
	draw_set_transform(Vector2.ZERO)

func petrify(key: String, pose: Vector2, height: float, phase: float, reverse: bool) -> void:
	var tex:=shop.stamp(key,0,0)
	var full:=tex.get_size()
	var size:=full*(height/tex.get_height())
	var stone:=1.-phase if reverse else phase
	if stone<=0.: return
	var target:=Rect2(pose-Vector2(size.x*.5,size.y),Vector2(size.x,size.y*stone))
	draw_texture_rect_region(tex,target,Rect2(Vector2.ZERO,Vector2(full.x,full.y*stone)),Color("95969c"))
	for k in 14:
		var y: float=(k+1)/15.
		var crack:=Vector2(sin(k*1.7)*.12,-1.+y)
		if y<stone:
			letters(["/" if k%2 else "\\"],pose+crack*height,9,Color("3b4754"))
		elif reverse:
			var drop:=y-stone
			crack+=Vector2(sin(k*9.)*drop,drop*drop*1.4)
			letters(["%" if k%3 else "+"],pose+crack*height,10,Color(.86,.95,1.,1.-drop))

func actor(at: Vector2, role: String, tint: Color, state: String, badge := "", player:=false) -> void:
	var height:=clampf(pitch*(1.13 if player else .76),28,199)
	var pose:=at-Vector2(0,1.8+sin(clock*3)*1.5)
	var phase:=clampf(clock-action_time,0.,1.)
	var hit:=sin(phase*PI)
	var step:=0
	var light:=Color(1.48,1.48,1.52) if player else tint.lightened(.45)
	if state in ["walk","run","retreat"]:
		step=1 if sin(clock*14.)>0. else -1
		pose.y-=absf(sin(clock*14.))*height*.055
	if state=="attack": pose.x+=hit*height*.34
	if state=="hurt": pose.x-=hit*10; light=light.lerp(Color.RED,hit)
	if state=="win": pose.y-=hit*16
	if state=="stone": pose.y=lerpf(pose.y,at.y,phase)
	shadow(at,height*.39)
	stamp(role,pose,height,0 if player else 1,light,step,hit*.24 if state=="attack" else 0.)
	if state in ["stone","revive"]: petrify(role,pose,height,phase,state=="revive")
	if state=="guard": draw_arc(at+Vector2.UP*height*.45,height*.57,-2.62,-.51,30,Color("65ffe9"),2.)
	if badge!="": letters([badge],pose+Vector2.UP*(height+5),14,Color("ffcd68"))
	elif not player: draw_line(at+Vector2(-10,1),at+Vector2(10,1),tint,2.)

func hexagon(i: int, color: Color) -> void:
	var corners:=PackedVector2Array()
	var center: Vector3=grid.point(i,false)
	center.y=0.
	for k in 7:
		var angle:=PI*k/3.
		corners.append(world.camera.unproject_position(center+Vector3(sin(angle),0.,cos(angle))))
	draw_polyline(corners,color,1.4,true)

func directions() -> void:
	var target: int=world.active
	if world.show_grid:
		for i in region:
			if session.me.seen.has(i):
				hexagon(i,Color(.42,.85,.82,.16))
		for i in choices:
			draw_circle(screen(i),3.,Color("b8f5e8"))
	if target<0 or target==session.me.pos: return
	hexagon(target,Color("ffcd74bb"))
	if choices.has(target):
		var prev:=screen(session.me.pos)
		for i in choices[target].route:
			var next:=screen(i)
			draw_dashed_line(prev,next,Color("ffce7ad0"),2.,7.)
			prev=next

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
		var wind := sin(clock*1.5+i)*.033
		var light:=Color.WHITE if me.visible.has(i) else Color(.53,.57,.64)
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
						stamp("cart",at.lerp(screen(j),fmod(clock*.35,1.)),pitch*.27)
		if not far and code=="" and amount>.02:
			if tile in [2,8] and world.trees:
				for n in (3 if quality>0 else 1):
					var seedling: int=i*17+n*47
					var delta:=Vector2(.57*sin(seedling*4.8),.04+.23*n+.24*cos(seedling)) * pitch
					var height:=pitch*(1.39+.38*sin(seedling*.65))
					shadow(at+delta,height*.21)
					stamp("pine" if tile==2 else "palm",at+delta,height,seedling%5,light,0,wind,amount)
			elif tile in [3,4]:
				shadow(at+Vector2.DOWN*pitch*.35,pitch*.42)
				stamp("peak" if tile==4 else "hill",at+Vector2.DOWN*pitch*.35,pitch*(1.44 if tile==4 else .75+.17*sin(i*1.6)),i%4,light,0,0.,amount)
			elif tile not in [0,5,7] and world.trees and quality>0:
				for n in (1+i%3):
					var delta:=Vector2(sin(29.*i+n*7.)*.59,cos(i*13.+n*9.)*.58)*pitch
					stamp("bush",at+delta,pitch*(.27+.11*sin(n*14.+i)),(i+n)%5,light,0,wind*2.)
		if world.show_grid and pitch>70 and quality>0 and code=="":
			var resource: String=session.eco.rules.gather[tile]
			var icon: String={"food":"vYv","stone":"<o>","wood":"|||","sand":":::","":"~"}.get(resource,"")
			letters([icon],at+Vector2(-.37,.47)*pitch,10,tint.lightened(.36))
		if code=="" or amount<.2: continue
		if code.begins_with("city"):
			var id := int(code.right(1))
			var city_color := Color(session.eco.civs[id].color).lightened(.36)
			var build := clampf((clock-fresh.get(i,-10.))/.6,.15,1.) if speed>0 else 1.
			stamp("city",at+Vector2(-.28,.09)*pitch,clampf(pitch*.86,27,165),id,city_color.lightened(.48),0,0.,build)
			if not far and id==me.id and me.built:
				var side := at+Vector2(.44,.15)*pitch
				stamp("mill",side,pitch*.65,id,city_color,0,0.,build)
				for k in 4:
					var f := fmod(clock*.6+.25*k,1.)
					letters(["*" if f<.3 else ":"],side+Vector2(sin(f*6.)*.11,-.66-.51*f)*pitch,10,Color(.95,.94,.75,1.-f))
				if quality>0:
					var jobs := ["builder" if me.queue else "worker","scientist" if "lab" in me.built else "engineer","cart"]
					var worker: String=jobs[int(clock*.25+i)%3]
					var step:=0 if worker=="cart" else (1 if sin(clock*11.)>0. else -1)
					stamp(worker,at+Vector2(sin(clock)*.53,.47)*pitch,pitch*.36,0,light,step)
		elif code=="camp":
			stamp("camp",at,pitch*(1.3 if i==session.s.island else .95))
			if i==session.s.island: letters(["<< I >>"],at+Vector2.UP*pitch,15,Color("ffd276"))
		elif not far and code in ["ruin","cave","statue"]:
			stamp(code,at+Vector2.DOWN*.34*pitch,pitch*.86,i%3,light,0,0.,amount)
	directions()
	for h in session.s.heroes:
		if h.captor<0 and h.owner<0 and h.wake<=now and me.visible.has(h.pos):
			var badge: String = ["-O-O-","[^^]"," \\V/ "," <^> "," .oO. "," _/~ ","[=.=]","/^^^\\"," >o< "," =v= "," /|> ","[+^+]","(###)"][h.id%13]
			var gear: Array=SPECIALISTS[h.id]
			actor(location(100+h.id,h.pos)+Vector2(.27,.29)*pitch,gear[0],Color(gear[1]),"walk" if actor_tracks.has(100+h.id) else "",badge)
	for c in session.s.nations:
		if c.defeated: continue
		for u in c.get("units",[]):
			if me.visible.has(u.pos): actor(location(200+u.uid,u.pos)+Vector2(-.45,.49)*pitch,u.role,Color(session.eco.civs[c.id].color).lightened(.25),"")
		if not me.visible.has(c.pos): continue
		var pos := location(c.id,c.pos)
		var state := action if c.id==me.id else ""
		if state=="build": role_worker(pos,"builder")
		if state=="harvest" and route.is_empty(): role_worker(pos,"worker")
		if c.id==me.id and route.size()>1:
			var progress := minf((clock-travel)/.19,route.size()-1.001)
			var k := floori(progress)
			pos=screen(route[k]).lerp(screen(route[k+1]),progress-k)
			state="run" if route.size()>3 else "walk"
		var role: String = "ship" if grid.tiles[c.pos]==0 else c.get("role","scout")
		var feet:=Vector2(.32 if c.pos in c.cities else 0.,.54)*pitch
		actor(pos+feet,role,Color(session.eco.civs[c.id].color).lightened(.38),state,"",c.id==me.id)
	if quality>0 and speed>0:
		if quality>1:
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
	stamp(role,at+Vector2(-.40,.26)*pitch+Vector2.UP*absf(swing)*5.,pitch*.64,0,Color.WHITE,0,swing*.16)
