extends SceneTree
## Render the real dash trails on a dark floor and check their rounded falloff.
## One row per coating, a mixed row and a nearly expired row.
const ROWS:=[{"Radiation":1.0},{"Burn":1.0},{"Poison":1.0},{"Frost":1.0},{"Shock":1.0},
	{"Burn":1.0,"Frost":1.0,"Shock":1.0},{"Poison":1.0}]
class TrailCanvas extends Node2D:
	var dash=preload("res://game/phase_dash.gd").new()
	var time:=0.37
	func _draw():
		dash.draw(self,{"time":time,"villain":{"rig":{"AMMO_COL":{},"ammo":"normal"}}})

func _initialize():call_deferred("_run")
func _run():
	var canvas:=TrailCanvas.new()
	var material:=CanvasItemMaterial.new();material.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	# Use the same additive layer as the arena; put the floor beneath it.
	var floor:=ColorRect.new();floor.color=Color("#16202c");floor.size=Vector2(960,540);root.add_child(floor)
	canvas.material=material
	for i in ROWS.size():
		var y:=60.0+70.0*i
		canvas.dash.trails.append({"a":Vector2(240,y),"b":Vector2(680,y),"t":0.09 if i==ROWS.size()-1 else 1.0,
			"effects":ROWS[i],"seed":17.0+31.0*i,"hit":{}})
	root.add_child(canvas)
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	var picture:=root.get_texture().get_image()
	picture.save_png("res://../.local/dash-trails-revised.png")
	# The window override renders above the 960x540 viewport; sample in viewport units.
	var k:=picture.get_width()/960.0
	var px:=func(x: float,y: float) -> Color: return picture.get_pixel(int(x*k),int(y*k))
	var failures:=0
	var y0:=60.0
	# Compare with the same floor outside the trail rather than fixed renderer colors.
	var base: float=px.call(400,y0-45).g
	if px.call(233,y0).g<=base+0.01:
		push_error("Dash glow must extend around the start cap");failures+=1
	if px.call(228,y0-12).g>base+0.005:
		push_error("Dash trail must leave the rectangular corner clear");failures+=1
	if px.call(400,y0+15).g>base+0.015:
		push_error("Dash trail edge must fade into the floor");failures+=1
	print("DASH TRAIL VISUAL CHECK: %d failures"%failures)
	canvas.free();floor.free();quit(1 if failures else 0)
