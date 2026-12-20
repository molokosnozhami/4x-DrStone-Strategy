extends Control

var world: Node3D
var chart: ImageTexture

func setup(view: Node3D) -> void:
	world = view
	custom_minimum_size = Vector2(172,129)
	mouse_default_cursor_shape = CURSOR_CROSS
	var g: RefCounted = view.grid
	var img := Image.create(g.width,g.height,false,Image.FORMAT_RGB8)
	img.fill(Color("071725"))
	for i in view.game.me.seen:
		img.set_pixel(i%g.width,i/g.width,Color(view.glyphs.PALETTE[g.tiles[i]]))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	chart = ImageTexture.create_from_image(img)

func _draw() -> void:
	if world==null: return
	draw_texture_rect(chart,Rect2(Vector2.ZERO,size),false)
	var g: RefCounted = world.grid
	var pt: int = world.game.me.pos
	var p := Vector2(pt%g.width+.5,pt/g.width+.5)*size/Vector2(g.width,g.height)
	draw_circle(p,5,Color("143f38"))
	draw_circle(p,3,Color("ffcd49"))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var g: RefCounted = world.grid
		var point: Vector2 = event.position/size*Vector2(g.width,g.height)
		var i: int = g.cell(int(point.x),int(point.y))
		if i>=0: world.center(i)
