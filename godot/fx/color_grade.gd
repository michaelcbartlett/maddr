extends CanvasLayer
## Top-down color finish, below the HUD and lab. Keep authored hues and status colors.
func _ready() -> void:
	layer=5
	var surface:=ColorRect.new()
	surface.mouse_filter=Control.MOUSE_FILTER_IGNORE
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var material:=ShaderMaterial.new()
	material.shader=preload("res://fx/color_grade.gdshader")
	surface.material=material
	add_child(surface)
