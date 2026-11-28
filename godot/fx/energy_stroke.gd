extends RefCounted
## A single rounded polygon avoids the squared ends of wide draw_line effects.
static func capsule(g: CanvasItem, from: Vector2, to: Vector2, radius: float, tint: Color) -> void:
	if from.distance_squared_to(to)<0.001:
		g.draw_circle(from,radius,tint)
		return
	var angle:=(to-from).angle()
	var points:=PackedVector2Array()
	for i in 13:points.append(to+Vector2.from_angle(angle-PI/2.0+PI*i/12.0)*radius)
	for i in 13:points.append(from+Vector2.from_angle(angle+PI/2.0+PI*i/12.0)*radius)
	g.draw_colored_polygon(points,tint)
