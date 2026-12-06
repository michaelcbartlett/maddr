extends Node2D

const BlastShader = preload("res://fx/blast_wave.gdshader")
const EXTENT := 1.27

var _size := 1.0
var _surface := ShaderMaterial.new()

func _init() -> void:
	_surface.shader = BlastShader
	material = _surface

func configure(blast: Dictionary, profile: int) -> void:
	position = Vector2(blast.x, blast.y)
	scale.y = 0.54 if profile == 3 else 1.0
	var next_size: float = blast.r * EXTENT
	if next_size != _size:
		_size = next_size
		queue_redraw()
	_surface.set_shader_parameter("blast_color", blast.col)
	_surface.set_shader_parameter("seed_offset", blast.visual_seed)
	_surface.set_shader_parameter("profile", profile)
	_surface.set_shader_parameter("age", clampf(1.0 - blast.t / blast.life, 0.0, 1.0))
	show()

func _draw() -> void:
	var points := PackedVector2Array([Vector2(-_size, -_size), Vector2(_size, -_size), Vector2(_size, _size), Vector2(-_size, _size)])
	draw_polygon(points, PackedColorArray([Color.WHITE]), PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]))
