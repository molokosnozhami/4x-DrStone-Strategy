extends Node3D
## Physical terrain on a scientific plate; simulations stay in the model.

signal cell_clicked(cell: Vector2i, alternate: bool)

const ATLAS_SHADER = preload("res://scripts/world/atlas_surface.gdshader")
const TILE: float = 1.36
const SEA: float = 0.11
const TURN_SPEED: float = 0.0065
const AXIAL_Z: float = .8660254037844386
const HEX_RADIUS: float = TILE / 1.7320508075688772
const NEIGHBORS = [Vector2i(1,0), Vector2i(1,-1), Vector2i(0,-1),
	Vector2i(-1,0), Vector2i(-1,1), Vector2i(0,1)]
const PERIMETER = [Vector2(.8660254,.5), Vector2(0,1), Vector2(-.8660254,.5),
	Vector2(-.8660254,-.5), Vector2(0,-1), Vector2(.8660254,-.5)]
const TREE_CANOPY = Color("#477052")
const TREE_TRUNK = Color("#725438")
const PALETTES = {
	"water": Color("#397d87"), "plains": Color("#b1af67"),
	"forest": Color("#749553"), "hills": Color("#a49b64"),
	"mountains": Color("#aa9d83"),
}
const PLAYER = Color("#286a87")
const OTHER = Color("#a3573a")

var _camera: Camera3D
var _terrain: MeshInstance3D
var _board: MeshInstance3D
var _props: Node3D
var _markers: Node3D
var _select: MeshInstance3D
var _terrain_mat: ShaderMaterial
var _state: Variant
var _selected: Vector2i = Vector2i(-9999,-9999)
var _world: Dictionary = {}
var _known: Dictionary = {}
var _visible: Dictionary = {}
var _heights: Dictionary = {}
var _surface_samples: Dictionary = {}
var _geom_signature: int = 0
var _target = Vector3.ZERO
var _minimum = Vector2.ZERO
var _maximum = Vector2.ZERO
var _yaw: float = -.32
var _pitch: float = 1.01
var _zoom: float = 16.0
var _framed: bool = false
var _press: int = 0
var _click_origin = Vector2.ZERO
var _motion: bool = false
var _materials: Dictionary = {}


func _ready() -> void:
	_make_stage()
	if _state != null:
		refresh(_state, _selected)


func _read(source: Variant, key: String, fallback: Variant) -> Variant:
	if source is Dictionary:
		return source.get(key, fallback)
	if source is Object:
		var candidate = source.get(key)
		return fallback if candidate == null else candidate
	return fallback


func refresh(state: Variant, selected: Vector2i) -> void:
	_state = state
	_selected = selected
	if _terrain == null:
		return
	_world = _read(state, "world", {})
	_known = _read(state, "discovered", {})
	_visible = _read(state, "visible", {})
	var signature = hash([_world, _known, _visible])
	if _geom_signature != signature or _terrain.mesh == null:
		_geom_signature = signature
		_rebuild_geometry()
	_draw_pieces()
	_select.visible = _world.has(selected) and _is_known(selected)
	if _select.visible:
		_select.position = _at(selected,_height(selected)+.06)
	if not _framed and not _world.is_empty():
		_initial_camera()


func _make_stage() -> void:
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.current = true
	_camera.near = .1
	_camera.far = 150.0
	add_child(_camera)
	_terrain_mat = ShaderMaterial.new()
	_terrain_mat.shader = ATLAS_SHADER
	_terrain = MeshInstance3D.new()
	_terrain.name = "Relief"
	add_child(_terrain)
	_board = MeshInstance3D.new()
	_board.name = "CartographicPlate"
	_board.material_override = _mat(Color("#c5b794"), 1.0)
	add_child(_board)
	_props = Node3D.new()
	_props.name = "GrovesAndDeposits"
	add_child(_props)
	_markers = Node3D.new()
	_markers.name = "Civilizations"
	add_child(_markers)
	var ring = TorusMesh.new()
	ring.inner_radius = TILE*.43
	ring.outer_radius = TILE*.49
	ring.rings = 32
	ring.ring_segments = 8
	_select = MeshInstance3D.new()
	_select.mesh = ring
	_select.material_override = _mat(Color("#ffd28a"), .7, .45)
	_select.visible = false
	add_child(_select)
	var env_node = WorldEnvironment.new()
	var atmosphere = Environment.new()
	atmosphere.background_mode = Environment.BG_COLOR
	atmosphere.background_color = Color("#9c947f")
	atmosphere.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color = Color("#eff3ec")
	atmosphere.ambient_light_energy = .84
	atmosphere.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env_node.environment = atmosphere
	add_child(env_node)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55,-34,0)
	sun.light_color = Color("#fff0d6")
	sun.light_energy = 1.55
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 100.0
	add_child(sun)
	_update_camera()


func _is_known(cell: Vector2i) -> bool:
	return bool(_known.get(cell,false)) or bool(_visible.get(cell,false))


func _is_visible(cell: Vector2i) -> bool:
	return bool(_visible.get(cell,false))


func _at(cell: Vector2i, y: float = 0.) -> Vector3:
	return Vector3((float(cell.x)+float(cell.y)*.5)*TILE,y,float(cell.y)*TILE*AXIAL_Z)


func _height(cell: Vector2i) -> float:
	return float(_heights.get(cell, SEA))


func _relief(cell: Vector2i, tile: Dictionary) -> float:
	if not _is_known(cell):
		return .115
	var h = clampf(float(tile.get("elevation", .35)), 0.0, 1.0)
	match str(tile.get("biome","plains")):
		"water": return SEA
		"plains": return .23 + h*.21
		"forest": return .29 + h*.26
		"hills": return .43 + h*.64
		"mountains": return .73 + h*1.20
	return .24


func _cell_color(cell: Vector2i, tile: Dictionary) -> Color:
	if not _is_known(cell):
		return Color(.42,.43,.365,.13)
	var biome = str(tile.get("biome","plains"))
	var shape = (_rand(cell,19)-.5)*.12
	var c: Color = PALETTES.get(biome, PALETTES["plains"])
	if biome == "water":
		var coast = false
		for off in NEIGHBORS:
			var neighbor = cell+off
			if _world.has(neighbor) and _is_known(neighbor) and _world[neighbor].get("biome") != "water":
				coast = true
				break
		c = (Color("#59a59c") if coast else Color("#347c91")).lightened(shape)
		if not _is_visible(cell):
			c = c.lerp(Color("#4b6463"), .38)
		c.a = 1.0
		return c
	c=c.lightened(shape)
	if not _is_visible(cell):
		c=c.lerp(Color("#6d725b"), .47)
	c.a = .69 if _is_visible(cell) else .49
	return c


func _rand(cell: Vector2i, salt: int) -> float:
	var key = hash(Vector3i(cell.x,cell.y,salt))
	return float(posmod(key,10007))/10007.0


func _vertex_height(cell: Vector2i, offset: Vector2, height: float) -> float:
	var here = _at(cell)
	var total: float = height
	var weight: float = 1.0
	for off: Vector2i in NEIGHBORS:
		if _heights.has(cell+off):
			var delta = _at(cell+off)-here
			if Vector2(delta.x,delta.z).distance_to(offset*HEX_RADIUS) <= HEX_RADIUS+.005:
				total += _height(cell+off)
				weight += 1.
	return total/weight


func _rebuild_geometry() -> void:
	_heights.clear()
	_surface_samples.clear()
	if _world.is_empty():
		_terrain.mesh=null
		_board.mesh=null
		_clear(_props)
		return
	_minimum = Vector2(INF,INF)
	_maximum = Vector2(-INF,-INF)
	for cell: Vector2i in _world:
		_heights[cell] = _relief(cell,_world[cell])
		var board_position = _at(cell)
		var centre = Vector2(board_position.x,board_position.z)
		_minimum = Vector2(minf(_minimum.x,centre.x),minf(_minimum.y,centre.y))
		_maximum = Vector2(maxf(_maximum.x,centre.x),maxf(_maximum.y,centre.y))
	var sr = SurfaceTool.new()
	sr.begin(Mesh.PRIMITIVE_TRIANGLES)
	sr.set_material(_terrain_mat)
	_clear(_props)
	var grove: Array[Transform3D] = []
	var trunks: Array[Transform3D] = []
	var tree_colors: Array[Color] = []
	var rocks: Array[Transform3D] = []
	var rock_colors: Array[Color] = []
	for cell: Vector2i in _world:
		var tile: Dictionary = _world[cell]
		var biome = str(tile.get("biome","plains"))
		var y = _height(cell)
		var c = _cell_color(cell,tile)
		var rough = 0.
		if biome == "mountains" and _is_known(cell):
			rough=.18 + _rand(cell,9)*.26
		elif biome == "hills" and _is_known(cell):
			rough=.07
		var center = _at(cell,y+rough)
		var points: Array[Vector3] = []
		for edge: Vector2 in PERIMETER:
			var edge_height = _vertex_height(cell,edge,y)
			points.append(center + Vector3(edge.x*HEX_RADIUS,edge_height-center.y,edge.y*HEX_RADIUS))
		_surface_samples[cell] = [center, points]
		for j in range(PERIMETER.size()):
			var k = (j+1)%PERIMETER.size()
			var normal = (points[k]-center).cross(points[j]-center).normalized()
			if normal.y < 0:
				normal *= -1.
			_record(sr,center,normal,Vector2(.5,.5),c)
			_record(sr,points[j],normal,(PERIMETER[j]+Vector2.ONE)*.5,c)
			_record(sr,points[k],normal,(PERIMETER[k]+Vector2.ONE)*.5,c)
		if not _is_known(cell):
			continue
		if biome == "forest":
			for tree_id in range(3 if _is_visible(cell) else 2):
				var pair = Vector2(_rand(cell,30+tree_id*4)-.5,_rand(cell,33+tree_id*5)-.5)*TILE*.72
				var tree_h = .62+_rand(cell,36+tree_id)*.42
				var pos = center+Vector3(pair.x,-.075,pair.y)
				var canopy = Basis.from_scale(Vector3(tree_h*.43,tree_h,tree_h*.40))
				grove.append(Transform3D(canopy,pos+Vector3.UP*tree_h*.50))
				grove.append(Transform3D(canopy.scaled(Vector3(.76,.71,.76)),pos+Vector3.UP*tree_h*.73))
				trunks.append(Transform3D(Basis.from_scale(Vector3(tree_h*.080,tree_h*.72,tree_h*.08)),
						pos+Vector3.UP*tree_h*.27))
				var shade = (_rand(cell,43+tree_id)-.49)*.16
				tree_colors.append(TREE_CANOPY.lightened(shade))
				tree_colors.append(TREE_CANOPY.lightened(shade+.08))
		elif biome == "mountains":
			var rise = .5+_rand(cell,58)*.56
			var rock_basis = Basis.from_scale(Vector3(.58+rise*.14,rise,.58))
			rocks.append(Transform3D(rock_basis,center+Vector3.UP*rise*.24))
			rock_colors.append(Color("#a8a493").lightened((_rand(cell,47)-.5)*.18))
		var resource = str(tile.get("resource",""))
		if _is_visible(cell) and not resource.is_empty() and resource != "none" and biome != "water":
			var supply_scale = .29+_rand(cell,61)*.10
			var resource_base = center+Vector3(.32,.14,-.27)
			for i in range(3):
				var x = (float(i)-1.)*.16
				rocks.append(Transform3D(Basis.from_scale(Vector3(.27,supply_scale+float(i%2)*.13,.24)),
					resource_base+Vector3(x,.0,-x*.45)))
				rock_colors.append(_resource_tint(resource).lightened(float(i)*.07))
	_terrain.mesh=sr.commit()
	var conifer=CylinderMesh.new()
	conifer.top_radius=.025
	conifer.bottom_radius=.54
	conifer.height=1.0
	conifer.radial_segments=6
	conifer.rings=1
	var stem=CylinderMesh.new()
	stem.top_radius=.34
	stem.bottom_radius=.54
	stem.radial_segments=5
	stem.rings=1
	var boulder=SphereMesh.new()
	boulder.radius=.69
	boulder.height=1.15
	boulder.radial_segments=5
	boulder.rings=2
	_batch(conifer,grove,tree_colors,TREE_CANOPY)
	_batch(stem,trunks,[],TREE_TRUNK)
	_batch(boulder,rocks,rock_colors,Color("#867152"))
	_refresh_board()


func _record(sr: SurfaceTool, pos: Vector3, normal: Vector3, uv: Vector2, color: Color) -> void:
	sr.set_uv(uv)
	sr.set_color(color)
	sr.set_normal(normal)
	sr.add_vertex(pos)


func _batch(mesh: Mesh, transforms: Array[Transform3D], colors: Array[Color], color: Color) -> void:
	if transforms.is_empty():
		return
	var instances = MultiMesh.new()
	instances.transform_format=MultiMesh.TRANSFORM_3D
	instances.use_colors=not colors.is_empty()
	instances.mesh=mesh
	instances.instance_count=transforms.size()
	for i in range(transforms.size()):
		instances.set_instance_transform(i,transforms[i])
		if not colors.is_empty():
			instances.set_instance_color(i,colors[i])
	var surface=MultiMeshInstance3D.new()
	var material=StandardMaterial3D.new()
	material.albedo_color=Color.WHITE if not colors.is_empty() else color
	material.vertex_color_use_as_albedo=not colors.is_empty()
	material.roughness=.91
	surface.material_override=material
	surface.multimesh=instances
	_props.add_child(surface)


func _refresh_board() -> void:
	var size = _maximum-_minimum + Vector2.ONE*TILE
	var midpoint = (_minimum+_maximum)*.5
	var mesa=BoxMesh.new()
	mesa.size=Vector3(size.x+.90,.19,size.y+.90)
	_board.mesh=mesa
	_board.position=Vector3(midpoint.x,-.062,midpoint.y)
	var line=BoxMesh.new()
	for i in range(4):
		var dim=Vector3(size.x+1.0,.084,.085) if i<2 else Vector3(.085,.084,size.y+1.0)
		line=BoxMesh.new()
		line.size=dim
		var edge=MeshInstance3D.new()
		edge.mesh=line
		edge.material_override=_mat(Color("#6a634c"),.91)
		var offset = Vector3(0,.01,(size.y+.91)*(float(i)*.5-.25)*2.) if i<2 else Vector3((size.x+.91)*(float(i-2)*.5-.25)*2.,.01,0)
		edge.position=Vector3(midpoint.x,0,midpoint.y)+offset
		_props.add_child(edge)


func _resource_tint(resource: String) -> Color:
	match resource.to_lower():
		"iron","ore": return Color("#94634d")
		"stone": return Color("#9295a0")
		"fruit","berries","food": return Color("#b38e44")
		"wood","timber": return Color("#986f48")
		"sulfur","sulphur": return Color("#d0b750")
		"salt","sand": return Color("#e0cba0")
	return Color("#77b2a1")


func _mat(color: Color, roughness: float, emit: float=.0) -> StandardMaterial3D:
	var key = [color.to_html(),roughness,emit]
	var m: StandardMaterial3D = _materials.get(key)
	if m == null:
		m=StandardMaterial3D.new()
		m.albedo_color=color
		m.roughness=roughness
		if emit>0:
			m.emission_enabled=true
			m.emission=color
			m.emission_energy_multiplier=emit
		_materials[key]=m
	return m


func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _piece(container: Node3D, mesh: Mesh, color: Color, pos: Vector3) -> MeshInstance3D:
	var result=MeshInstance3D.new()
	result.mesh=mesh
	result.material_override=_mat(color,.77)
	result.position=pos
	container.add_child(result)
	return result


func _cuboid(container: Node3D, color: Color, dimensions: Vector3, pos: Vector3) -> MeshInstance3D:
	var mesh=BoxMesh.new()
	mesh.size=dimensions
	return _piece(container,mesh,color,pos)


func _pedestal(container: Node3D, color: Color, y: float, radius: float, height: float) -> void:
	var piece=CylinderMesh.new()
	piece.top_radius=radius*.90
	piece.bottom_radius=radius
	piece.height=height
	piece.radial_segments=12
	_piece(container,piece,color,Vector3(0,y,0))


func _label_at(container: Node3D, message: String, pos: Vector3, paint: Color) -> void:
	if message.is_empty():
		return
	var tag=Label3D.new()
	tag.text=message.left(22)
	tag.font_size=42
	tag.outline_size=8
	tag.outline_modulate=Color("#142122")
	tag.modulate=paint
	tag.pixel_size=.007
	tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	tag.position=pos
	container.add_child(tag)


func _draw_pieces() -> void:
	_clear(_markers)
	var settlements: Variant = _read(_state,"settlements",{})
	var occupied: Dictionary = {}
	for key in settlements:
		var note: Dictionary = settlements[key] if settlements is Dictionary else key
		var cell: Vector2i = note.get("cell",key if key is Vector2i else Vector2i(-999,-999))
		var owner = int(note.get("owner",0))
		if not _world.has(cell) or (owner != 0 and not _is_visible(cell)):
			continue
		occupied[cell]=true
		var site=Node3D.new()
		site.position=_at(cell,_height(cell)+.19)
		_markers.add_child(site)
		_pedestal(site,Color("#dcc594"),.06,.53,.12)
		var banner = PLAYER if owner==0 else OTHER
		for j in range(3):
			var z = .17 if j!=1 else -.25
			var x = float(j-1)*.27
			_cuboid(site,Color("#cba67a"),Vector3(.22,.40,.26),Vector3(x,.30,z))
			var roof=CylinderMesh.new()
			roof.top_radius=.01
			roof.bottom_radius=.22
			roof.height=.23
			roof.radial_segments=4
			roof.rings=1
			var cap=_piece(site,roof,banner.lightened(float(j)*.06),Vector3(x,.56,z))
			cap.rotation.y=PI*.25
		_cuboid(site,Color("#59452a"),Vector3(.035,.88,.04),Vector3(.29,.56,-.23))
		_cuboid(site,banner.lightened(.14),Vector3(.37,.23,.035),Vector3(.47,.87,-.23))
		_label_at(site,str(note.get("name","")),Vector3(0,1.01,0),Color("#fff0c8"))
	var units: Array = _read(_state,"units",[])
	var stacks: Dictionary = {}
	for unit: Dictionary in units:
		var cell: Vector2i = unit.get("cell",Vector2i(-999,-999))
		var owner = int(unit.get("owner",0))
		if not _world.has(cell) or (owner != 0 and not _is_visible(cell)):
			continue
		var count = int(stacks.get(cell,0))
		stacks[cell]=count+1
		if count>=4:
			continue
		var token=Node3D.new()
		var offset=Vector3.ZERO if count==0 and not occupied.has(cell) else Vector3(-.39+.29*count,0,.49)
		token.position=_at(cell,_height(cell)+.21)+offset
		_markers.add_child(token)
		var finish = PLAYER if owner==0 else OTHER
		if int(unit.get("moves",1)) <= 0:
			finish = finish.darkened(.36)
		_pedestal(token,Color("#e6cca2"),.035,.25,.07)
		_pedestal(token,finish,.108,.216,.09)
		var kind = str(unit.get("kind","scout"))
		var pole=Color("#5f4c38")
		_cuboid(token,pole,Vector3(.038,.57,.038),Vector3(-.13,.34,.02))
		_cuboid(token,finish.lightened(.27),Vector3(.32,.22,.033),Vector3(.03,.54,.02))
		if kind == "settler":
			_cuboid(token,Color("#d0b48b"),Vector3(.18,.21,.23),Vector3(.045,.263,.03))
		elif kind == "scientist":
			var sample=SphereMesh.new()
			sample.radius=.092
			sample.height=.19
			sample.radial_segments=8
			sample.rings=4
			_piece(token,sample,Color("#b9d1c0"),Vector3(.03,.27,.03))


func _initial_camera() -> void:
	_framed=true
	var midpoint=(_minimum+_maximum)*.5
	_target=Vector3(midpoint.x,0,midpoint.y)
	var found=false
	for unit: Dictionary in _read(_state,"units",[]):
		var cell: Vector2i = unit.get("cell",Vector2i(-999,-999))
		if _world.has(cell) and int(unit.get("owner",0)) == 0:
			_target=_at(cell)
			found=true
			break
	if not found:
		var settlements: Variant = _read(_state,"settlements",{})
		for key in settlements:
			var site: Dictionary = settlements[key] if settlements is Dictionary else key
			var cell: Vector2i = site.get("cell",key if key is Vector2i else Vector2i(-999,-999))
			if _world.has(cell) and int(site.get("owner",0)) == 0:
				_target=_at(cell)
				found=true
				break
	var span=float(maxf(_maximum.x-_minimum.x,_maximum.y-_minimum.y))
	_zoom=clampf(15. if found else span*.78+3.,7.,37.)
	_update_camera()


func focus_cell(cell: Vector2i) -> void:
	if _world.has(cell):
		_target=_at(cell)
		_limit_target()
		_update_camera()


func _update_camera() -> void:
	if _camera==null:
		return
	var cosine=cos(_pitch)
	var zoom_distance = maxf(34.,_zoom*1.25)
	_camera.size=_zoom
	_camera.position=_target+Vector3(sin(_yaw)*cosine,sin(_pitch),cos(_yaw)*cosine)*zoom_distance
	_camera.look_at(_target,Vector3.UP)


func _limit_target() -> void:
	_target.x=clampf(_target.x,_minimum.x-4.,_maximum.x+4.)
	_target.z=clampf(_target.z,_minimum.y-4.,_maximum.y+4.)


func _process(delta: float) -> void:
	if not _framed or not is_visible_in_tree():
		return
	var focus = get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	var sideways = (1.0 if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT) else 0.0)
	sideways -= 1.0 if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT) else 0.0
	var depth = (1.0 if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN) else 0.0)
	depth -= 1.0 if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP) else 0.0
	if not is_zero_approx(sideways) or not is_zero_approx(depth):
		_pan(Vector2(-sideways,-depth)*delta*520.0)
	if Input.is_physical_key_pressed(KEY_Q) or Input.is_physical_key_pressed(KEY_E):
		_yaw+=delta*(1. if Input.is_physical_key_pressed(KEY_Q) else -1.)
		_update_camera()


func _pan(relative: Vector2) -> void:
	var scale = _zoom / maxf(200.,get_viewport().get_visible_rect().size.y)
	var right=Vector3(cos(_yaw),0,-sin(_yaw))
	var toward=Vector3(sin(_yaw),0,cos(_yaw))
	_target-=right*relative.x*scale+toward*relative.y*scale/maxf(.55,sin(_pitch))
	_limit_target()
	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	if not _framed or not is_visible_in_tree():
		return
	if event is InputEventMouseButton:
		var button = event.button_index
		if event.pressed and button in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var factor = .89 if button == MOUSE_BUTTON_WHEEL_UP else 1.0/.89
			_zoom=clampf(_zoom*factor,4.0,70.0)
			_update_camera()
			get_viewport().set_input_as_handled()
		elif button in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]:
			if event.pressed:
				_press=button
				_motion=false
				_click_origin=event.position
			elif button == _press:
				var click = not _motion and event.position.distance_to(_click_origin)<7.
				_press=0
				if click and button != MOUSE_BUTTON_MIDDLE:
					var pick = _pick(event.position)
					if pick is Vector2i:
						cell_clicked.emit(pick,button==MOUSE_BUTTON_RIGHT)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _press!=0:
		if (event.button_mask & (1 << (_press-1))) == 0:
			# A release over a HUD control may not reach this handler.
			_press=0
			_motion=false
			return
		if event.position.distance_to(_click_origin)>=6.:
			_motion=true
		if _motion:
			if _press == MOUSE_BUTTON_RIGHT:
				_yaw -= event.relative.x*TURN_SPEED
				_pitch=clampf(_pitch+event.relative.y*TURN_SPEED,.50,1.46)
				_update_camera()
			else:
				_pan(event.relative)
			get_viewport().set_input_as_handled()


func _pick(screen: Vector2) -> Variant:
	var origin = _camera.project_ray_origin(screen)
	var direction = _camera.project_ray_normal(screen)
	if absf(direction.y)<.001:
		return null
	var distance = (SEA-origin.y)/direction.y
	var floor_hit=origin+direction*distance
	var rz = floor_hit.z/(TILE*AXIAL_Z)
	var base=Vector2i(roundi(floor_hit.x/TILE-rz*.5),roundi(rz))
	var best: Variant = null
	var best_dist: float = INF
	for dz in range(-4,5):
		for dx in range(-4,5):
			var cell = base+Vector2i(dx,dz)
			if not _surface_samples.has(cell):
				continue
			var sample: Array = _surface_samples[cell]
			var center: Vector3 = sample[0]
			var points: Array = sample[1]
			for i in range(points.size()):
				var hit = Geometry3D.ray_intersects_triangle(origin,direction,center,
						points[i],points[(i+1)%points.size()])
				if hit is Vector3:
					var d = origin.distance_squared_to(hit)
					if d < best_dist:
						best=cell
						best_dist=d
	return best
