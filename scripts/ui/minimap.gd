extends Control

var world: Node3D
var chart: ImageTexture
var atlas:=Rect2()
var local:=true
const TONES:=["122239","32716a","225952","667362","7c919a","9a8052","507973","a1b5b7","10564f","285765"]

func setup(view: Node3D, near_view:=false) -> void:
	world=view
	clip_contents=true
	custom_minimum_size=Vector2(172,129)
	mouse_default_cursor_shape=CURSOR_CROSS
	tooltip_text="ЛКМ — центр камеры   ·   ПКМ — весь мир / окрестности"
	var g: RefCounted=view.grid
	var img:=Image.create(g.width,g.height,false,Image.FORMAT_RGB8)
	img.fill(Color("071725"))
	for i in view.game.me.seen:
		img.set_pixel(i%g.width,i/g.width,Color(TONES[g.tiles[i]]))
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	chart=ImageTexture.create_from_image(img)
	local=near_view

func coord(i: int) -> Vector2:
	var g: RefCounted=world.grid
	var row:=floori(float(i)/g.width)
	return Vector2(i%g.width+0.5+(.5*(row&1) if local else 0.),row+0.5)

func spot(i: int) -> Vector2:
	return (coord(i)-atlas.position)*size/atlas.size

func _draw() -> void:
	if world==null: return
	var me: Dictionary=world.game.me
	var dims:=chart.get_size()
	atlas=Rect2(Vector2.ZERO,dims)
	if local:
		atlas.size=Vector2(14,11)
		atlas.position=(coord(me.pos)-atlas.size*.5).clamp(Vector2.ZERO,dims-atlas.size)
		for i in world.grid.disk(me.pos,10):
			if not me.seen.has(i) or not atlas.grow(1.).has_point(coord(i)): continue
			var polygon:=PackedVector2Array()
			var center:=spot(i)
			for k in 6:
				var a: float=PI*k/3.
				polygon.append(center+Vector2(.60*sin(a),.69*cos(a))*size/atlas.size)
			draw_colored_polygon(polygon,Color(TONES[world.grid.tiles[i]]))
	else:
		draw_texture_rect_region(chart,Rect2(Vector2.ZERO,size),atlas)
	for i in me.seen:
		var feature: String=me.seen[i]
		if feature=="" or not atlas.has_point(coord(i)): continue
		var point:=spot(i)
		var tint:=Color("edbf71")
		if feature=="camp": tint=Color("ff6965")
		if feature.begins_with("city"): tint=Color("50ffd1")
		var d:=3.7 if local else 2.
		draw_colored_polygon(PackedVector2Array([point+Vector2.UP*d,point+Vector2.RIGHT*d,point+Vector2.DOWN*d,point+Vector2.LEFT*d]),tint)
	for h in world.game.s.heroes:
		if h.owner<0 and h.captor<0 and h.wake<=world.game.s.turn and me.visible.has(h.pos) and atlas.has_point(coord(h.pos)):
			draw_circle(spot(h.pos),3.2,Color("ffb448"))
	draw_circle(spot(me.pos),6,Color("09202b"))
	draw_circle(spot(me.pos),3.5,Color("fafffc"))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			local=not local
			queue_redraw()
		elif event.button_index==MOUSE_BUTTON_LEFT:
			var point: Vector2=atlas.position+event.position/size*atlas.size
			if local: point.x-=.5*(int(point.y)&1)
			var i: int=world.grid.cell(floori(point.x),floori(point.y))
			if i>=0: world.center(i)
