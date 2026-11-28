extends CanvasLayer
## Shared transition grade. Authored negative-space art supplies the silhouettes;
## this does not replace the per-character normals or lens material masks.

func _ready() -> void:
	layer = 5 # world and effects below; HUD and menus on layer 10 stay readable
	var surface := ColorRect.new()
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://fx/noir_grade.gdshader")
	surface.material = ink
	add_child(surface)
