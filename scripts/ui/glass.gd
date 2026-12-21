extends Node2D

var pane: Control
var shader := ShaderMaterial.new()

func setup(host: Control, bg: Color, prefs: Dictionary) -> void:
	pane=host
	shader.shader=preload("res://shaders/glass.gdshader")
	shader.set_shader_parameter("dye",bg)
	shader.set_shader_parameter("blur",float(prefs.blur))
	shader.set_shader_parameter("strength",[.96,.84,.69][prefs.alpha])
	shader.set_shader_parameter("motion",float(prefs.motion))
	material=shader
	pane.resized.connect(redraw)
	redraw()

func redraw() -> void:
	shader.set_shader_parameter("extent",pane.size)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,pane.size),Color.WHITE)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and is_visible_in_tree():
		shader.set_shader_parameter("cursor",pane.get_local_mouse_position())
