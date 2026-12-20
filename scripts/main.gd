extends Node

func _ready() -> void:
	var paper := ColorRect.new()
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.material = ShaderMaterial.new()
	paper.material.shader = preload("res://shaders/globe.gdshader")
	add_child(paper)
