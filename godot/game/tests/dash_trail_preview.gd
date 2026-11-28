extends SceneTree
## Render the real dash trails on a dark floor and check their rounded falloff.
class TrailCanvas extends Node2D:
	var dash=preload("res://game/phase_dash.gd").new()
	func _draw():
		dash.draw(self,{"time":0.0,"villain":{"rig":{"AMMO_COL":{},"ammo":"normal"}}})

func _initialize():call_deferred("_run")
func _run():
	var canvas:=TrailCanvas.new()
	var material:=CanvasItemMaterial.new();material.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	# Use the same additive layer as the arena; put the floor beneath it.
	var floor:=ColorRect.new();floor.color=Color("#16202c");floor.size=Vector2(960,540);root.add_child(floor)
	canvas.material=material
	canvas.dash.trails=[{"a":Vector2(240,120),"b":Vector2(680,120),"t":1.0,"effects":{"Radiation":1.0}},
		{"a":Vector2(240,260),"b":Vector2(680,260),"t":1.0,"effects":{"Burn":1.0}},
		{"a":Vector2(240,400),"b":Vector2(680,400),"t":0.09,"effects":{"Shock":1.0}}]
	root.add_child(canvas)
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	var picture:=root.get_texture().get_image()
	picture.save_png("res://../.local/dash-trails-revised.png")
	var failures:=0
	# Compare with the same floor outside the trail rather than fixed renderer colors.
	var base:=picture.get_pixel(400,70).g
	if picture.get_pixel(233,120).g<=base+0.01:
		push_error("Dash glow must extend around the start cap");failures+=1
	if picture.get_pixel(228,108).g>base+0.005:
		push_error("Dash trail must leave the rectangular corner clear");failures+=1
	if picture.get_pixel(400,133).g>base+0.015:
		push_error("Dash trail edge must fade into the floor");failures+=1
	print("DASH TRAIL VISUAL CHECK: %d failures"%failures)
	canvas.free();floor.free();quit(1 if failures else 0)
