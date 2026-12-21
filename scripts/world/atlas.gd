extends Node3D

signal picked(cell: int, move_order: bool)
const Grid = preload("res://scripts/world/grid.gd")
const Ink = preload("res://shaders/ink.gdshader")
var camera := Camera3D.new()
var focus := Vector3.ZERO
var yaw := 0.1
var game: RefCounted
var grid: RefCounted
var batches := {}
var meshes := {}
var controls := true
var trees := true
var active := -1
var dragging := false
var previous_lod := false
var ascii := true
var density := 1.
var last_visible := {}
var surface := MeshInstance3D.new()
var field := ShaderMaterial.new()
var terrain: Image
var sampler: ImageTexture
var show_grid := false
var glyphs := preload("res://scripts/world/glyphs.gd").new()
const Typography = preload("res://shaders/terrain.gdshader")

func _ready() -> void:
	add_child(camera)
	add_child(surface)
	field.shader=Typography
	surface.material_override=field
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 7.6
	camera.far = 600
	camera.current = true
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("dfd6b7")
	camera.environment = env
	for key in ["land","paper","sea","trunk","peak","tree","roof","house","ring","star","rock","shade","grass"]:
		var shape: Mesh
		match key:
			"house": shape = BoxMesh.new()
			"rock":
				var stone := SphereMesh.new()
				stone.radial_segments = 6
				stone.rings = 3
				shape = stone
			"ring":
				var ring := TorusMesh.new()
				ring.inner_radius = 0.86
				ring.outer_radius = 0.96
				ring.rings = 24
				ring.ring_segments = 5
				shape = ring
			_:
				var cylinder := CylinderMesh.new()
				cylinder.radial_segments = 4 if key=="roof" else 6
				cylinder.rings = 0
				cylinder.height = 1
				cylinder.top_radius = 0 if key in ["peak","roof","tree","star","grass"] else 1
				cylinder.bottom_radius = 1
				shape = cylinder
		var material := ShaderMaterial.new()
		material.shader = Ink
		material.set_shader_parameter("kind",{"sea":1,"tree":2,"paper":3}.get(key,0))
		shape.material = material
		var batch := MultiMeshInstance3D.new()
		add_child(batch)
		batch.multimesh = MultiMesh.new()
		batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		batch.multimesh.use_colors = true
		batch.multimesh.mesh = shape
		meshes[key] = batch.multimesh
		batches[key] = []

func attach(session: RefCounted) -> void:
	game = session
	grid = game.grid
	terrain=null
	glyphs.bind(self)
	active = game.me.pos
	center(active)
	refresh()

func center(i: int) -> void:
	focus = grid.point(i,game.me.seen.has(i))
	focus.y = 0
	position_camera()

func position_camera() -> void:
	focus.x = clampf(focus.x,0,grid.width*sqrt(3.0))
	focus.z = clampf(focus.z,0,grid.height*1.5)
	camera.position = focus + Vector3(0,85,30 if ascii else 66).rotated(Vector3.UP,yaw)
	camera.look_at(focus)
	if ascii:
		field.set_shader_parameter("zoom",camera.size)
		glyphs.queue_redraw()
	if previous_lod != (camera.size>30): refresh()

func _process(delta: float) -> void:
	if not controls or game==null: return
	var v := Vector3(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),0,
		int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	var turn := int(Input.is_key_pressed(KEY_E))-int(Input.is_key_pressed(KEY_Q))
	if v==Vector3.ZERO and turn==0: return
	yaw += turn*delta*1.7
	focus += v.rotated(Vector3.UP,yaw)*delta*camera.size*0.85
	position_camera()

func _unhandled_input(event: InputEvent) -> void:
	if not controls or game==null: return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_MIDDLE: dragging = event.pressed
		if not event.pressed: return
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				camera.size = clampf(camera.size*(0.89 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.12),4.5,70)
				position_camera()
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				var i := pick(event.position)
				if i>=0: picked.emit(i,event.button_index==MOUSE_BUTTON_RIGHT)
	elif event is InputEventMouseMotion and dragging:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
			dragging = false
			return
		var v := Vector3(event.relative.x,0,event.relative.y*(1.06 if ascii else 1.27))
		focus -= v.rotated(Vector3.UP,yaw)*camera.size/get_viewport().get_visible_rect().size.y
		position_camera()

func pick(screen: Vector2) -> int:
	var origin := camera.project_ray_origin(screen)
	var ray := camera.project_ray_normal(screen)
	var flat := origin - ray*origin.y/ray.y
	var row := roundi(flat.z/1.5)
	var guess: int = grid.cell(clampi(roundi(flat.x/sqrt(3.0)-0.5*(row&1)),0,grid.width-1),clampi(row,0,grid.height-1))
	var best := -1
	var closest := INF
	for i in grid.disk(guess,2):
		var mid: Vector3 = grid.point(i,game.me.seen.has(i))
		if ascii: mid.y=0.
		var t := (mid.y-origin.y)/ray.y
		var delta := (origin + ray*t - mid).abs()
		if t<closest and delta.x<=0.867 and delta.z+delta.x/sqrt(3.0)<=1.004:
			closest = t
			best = i
	return best

func piece(kind: String, p: Vector3, scale3: Vector3, color: Color, angle := 0.0) -> void:
	var basis3 := Basis(Vector3.UP,angle).scaled_local(scale3)
	batches[kind].append([Transform3D(basis3,p),color])

func flush(keys: Array) -> void:
	for key in keys:
		var multi: MultiMesh = meshes[key]
		var items: Array = batches[key]
		multi.instance_count = items.size()
		for i in items.size():
			multi.set_instance_transform(i,items[i][0])
			multi.set_instance_color(i,items[i][1])
		items.clear()

func markers(i: int) -> void:
	active = i
	if ascii:
		glyphs.choices = game.paths(game.me)
		glyphs.queue_redraw()
		return
	if active>=0:
		piece("ring",grid.point(active,game.me.seen.has(active))+Vector3.UP*.08,Vector3.ONE,Color("ffbf43"))
	var paths: Dictionary = game.paths(game.me)
	for k in paths:
		piece("ring",grid.point(k)+Vector3.UP*.045,Vector3.ONE*.15,Color("ffffdc"))
	if paths.has(active):
		for k in paths[active].route:
			piece("ring",grid.point(k)+Vector3.UP*.08,Vector3.ONE*.38,Color("ffb332"))
	flush(["ring"])

func refresh() -> void:
	previous_lod = camera.size>30
	surface.visible=ascii
	glyphs.visible = ascii and visible
	camera.environment.background_color = Color("07101a") if ascii else Color("dfd6b7")
	glyphs.sync()
	var me: Dictionary = game.me
	if ascii:
		refresh_type(me)
		markers(active)
		return
	terrain=null
	for i in grid.tiles.size():
		var known: bool = me.seen.has(i)
		var p: Vector3 = grid.point(i,known)
		var tile: int = grid.tiles[i]
		var tint := Color(Grid.COLORS[tile]) if known else Color("e3d8b7")
		if known and not me.visible.has(i): tint = tint.lerp(Color("475c65") if ascii else Color("989786"),.55)
		var kind := ("sea" if tile==0 else "land") if known else "paper"
		var depth := p.y+.42
		piece(kind,p-Vector3.UP*depth*.5,Vector3(.992,depth,.992),tint)
		if not known: continue
		var feature: String = me.seen[i]
		if not previous_lod and tile in [1,3,5,6,9]:
			details(p,i,tile,tint)
		if feature!="" or tile in [2,8,4]:
			piece("shade",p+Vector3(.07,.008,.04),Vector3(.76,.009,.64),tint.darkened(.24))
		if feature=="" and tile in [2,8] and trees:
			for n in (1 if previous_lod else 4):
				var t: Vector3 = p+Vector3(.39,0,0).rotated(Vector3.UP,1.57*n+i)
				var h: float = .52+.08*((n+i)%5)
				piece("trunk",t+Vector3.UP*.15,Vector3(.06,.3,.06),Color("6b5134"))
				piece("tree",t+Vector3.UP*(.20+h*.5),Vector3(.32,h,.32),Color("145745") if n%2 else Color("63974d"))
				piece("tree",t+Vector3.UP*(.22+h*.76),Vector3(.24,h*.78,.24),Color("79ab59"))
		if tile==4:
			piece("peak",p+Vector3.UP*.79,Vector3(.96,1.6,.96),Color("837f71"))
			piece("peak",p+Vector3.UP*1.39,Vector3(.31,.53,.31),Color("fff9df"))
		if feature=="statue":
			piece("trunk",p+Vector3.UP*.3,Vector3(.18,.6,.18),Color("7c8179"))
			piece("house",p+Vector3.UP*.72,Vector3.ONE*.28,Color("bab8a3"))
		if feature=="ruin":
			for j in 3:
				piece("house",p+Vector3((j-1)*.32,.2,0),Vector3(.2,.8-.18*j,.33),Color("c5ab82"))
		if feature.begins_with("city") or feature=="camp":
			var camp := feature=="camp"
			var id := -1 if camp else int(feature.right(1))
			var roof := Color("bd3829") if camp else Color(game.eco.civs[id].color)
			var count: int = 3 if id!=me.id else 1+me.built.size()
			for j in count:
				var home := p + Vector3(.54 if j>0 else 0.,0,0).rotated(Vector3.UP,TAU*j/maxi(1,count-1))
				var r := .48 if j==0 else .22
				piece("house",home+Vector3.UP*r*.49,Vector3.ONE*r,Color("fae3aa"))
				piece("roof",home+Vector3.UP*r*1.36,Vector3(r*.86,r*.87,r*.86),roof,PI*.25)
			piece("trunk",p+Vector3(-.32,.65,0),Vector3(.035,1.3,.035),Color("4b372a"))
			piece("house",p+Vector3(-.05,1.22,0),Vector3(.57,.33,.06),roof)
	for c in game.s.nations:
		if c.defeated: continue
		for u in c.units:
			if not me.visible.has(u.pos): continue
			var base: Vector3=grid.point(u.pos)
			piece("trunk",base+Vector3.UP*.45,Vector3(.28,.86,.27),Color(game.eco.civs[c.id].color))
			piece("peak",base+Vector3.UP,Vector3(.35,.34,.35),Color("ffcc78"))
		if not me.visible.has(c.pos): continue
		var foot: Vector3 = grid.point(c.pos)+Vector3(.41,.028,.54)
		var unit: Vector3 = foot+Vector3.UP*.48
		piece("trunk",foot,Vector3(.32,.08,.32),Color("143139"))
		piece("trunk",foot+Vector3.UP*.06,Vector3(.265,.055,.265),Color("ffcc63"))
		for dx in [-.09,.09]:
			piece("trunk",foot+Vector3(dx,.19,0),Vector3(.065,.19,.075),Color("492c27"))
		var color := Color(game.eco.civs[c.id].color)
		piece("trunk",unit,Vector3(.22,.42,.22),color)
		piece("trunk",unit+Vector3.UP*.32,Vector3(.17,.24,.17),Color("ffda9d"))
		piece("peak",unit+Vector3.UP*.50,Vector3(.31,.25,.31),Color("ffde89"))
		piece("house",unit+Vector3(.20,.05,0),Vector3(.13,.25,.24),Color("743b25"))
		if c.id==me.id:
			piece("star",unit+Vector3.UP*1.03,Vector3(.26,-.37,.26),Color("ffb329"))
	for h in game.s.heroes:
		if h.captor<0 and h.owner<0 and h.wake<=game.s.turn and me.visible.has(h.pos):
			var at: Vector3 = grid.point(h.pos)+Vector3(-.33,1.10,0)
			piece("star",at,Vector3(.26,.55,.26),Color("ffd365"))
			piece("trunk",at-Vector3.UP*.36,Vector3(.15,.43,.15),Color("89395c"))
	flush(meshes.keys())
	markers(active)

func details(p: Vector3, index: int, tile: int, tint: Color) -> void:
	# A stable local pattern keeps decorative variation out of the simulation RNG.
	for patch in 3:
		var angle := index*.79+patch*2.08
		var at := p+Vector3(.47+.11*sin(index*3.1+patch),0,0).rotated(Vector3.UP,angle)
		if tile==3:
			var size_factor := .15+.15*absf(sin(angle))
			piece("rock",at,Vector3(size_factor*1.65,size_factor,size_factor),Color("968163"),angle)
			piece("rock",at+Vector3(.15,0,.1),Vector3(.21,.17,.22),Color("d4b37a"))
		elif tile==5:
			piece("rock",at,Vector3(.55,.056,.12),Color("f0cf88"),.32)
		else:
			piece("shade",at,Vector3(.19,.012,.12),tint.darkened(.1),angle)
			for j in 3:
				var pos := at+Vector3((j-1)*.067,.064,0).rotated(Vector3.UP,angle)
				piece("grass",pos,Vector3(.048,.12+.07*sin(j+angle),.05),Color("6d9954") if j!=1 else Color("cee083"))
			if (index+patch)%7==0:
				piece("rock",at+Vector3.UP*.17,Vector3(.10,.09,.10),Color("fff4bc"))

# One flat surface. The data texture contains only observed cells.
# R = coverage, G = land, B = memory brightness, A = biome.
func refresh_type(me: Dictionary) -> void:
	var rebuild:=terrain==null
	if rebuild:
		for key in meshes: meshes[key].instance_count=0
		var plane:=PlaneMesh.new()
		plane.size=Vector2((grid.width+.5)*sqrt(3.),grid.height*1.5+.5)
		surface.mesh=plane
		surface.position=Vector3(plane.size.x*.5-sqrt(3.)*.5,0.,plane.size.y*.5-1.)
		terrain=Image.create(grid.width,grid.height,false,Image.FORMAT_RGBA8)
		terrain.fill(Color(0,0,0,0))
		last_visible.clear()
	field.set_shader_parameter("density",density)
	field.set_shader_parameter("motion",glyphs.speed)
	field.set_shader_parameter("zoom",camera.size)
	var dirty: Dictionary=last_visible.duplicate()
	dirty.merge(me.visible)
	dirty.merge(game.revealed)
	game.revealed.clear()
	last_visible=me.visible.duplicate()
	for i in (me.seen if rebuild else dirty):
		if not me.seen.has(i): continue
		var tile: int=grid.tiles[i]
		var data:=Color(1.,0. if tile==0 else 1.,1. if me.visible.has(i) else .43,tile/10.)
		terrain.set_pixel(i%grid.width,i/grid.width,data)
	if rebuild:
		sampler=ImageTexture.create_from_image(terrain)
		field.set_shader_parameter("biomes",sampler)
	else:
		sampler.update(terrain)
