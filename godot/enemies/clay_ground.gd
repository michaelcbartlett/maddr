extends RefCounted
## Grounding for clay (soft) enemy sprites, matched to the H3 lighting references:
##  - a tight dark contact sliver under each boot, nudged away from the light;
##  - a soft cast shadow of the silhouette, pivoting on the middle of the stance, pointing away from the
##    nearest lamp (or a faint moon direction when no lamp is near), blurred more toward its tip.
## Pixel-art enemies keep their simple ellipse. Prototype and tuning: game/tests/clay_light_orbit.gd.
const Sheets = preload("res://enemies/enemy_sheets.gd")
const SOFT_SHADOW = preload("res://fx/soft_shadow.gdshader")
const LAMP_REACH := 420.0                       # lamps further than this leave only the moon shadow
const MOON_AWAY := Vector2(0.35, 1.0)           # faint default: soft shadow falls down and a little right
static var _boots: Dictionary = {}              # "kind/state/frame" -> {"boots":[Vector2,Vector2],"half":[w,w],"top":row}

## The cast shadow is a child drawn behind the enemy, so it can carry the blur shader.
class ShadowNode extends Node2D:
	var tex: Texture2D
	var src := Rect2()
	var xform := Transform2D()
	var alpha := 0.0
	func _draw() -> void:
		if tex == null or alpha <= 0.01: return
		draw_set_transform_matrix(xform)
		draw_texture_rect_region(tex, Rect2(Vector2.ZERO, src.size), src, Color(1, 1, 1, alpha))
		draw_set_transform_matrix(Transform2D.IDENTITY)

## Boot sole points for one frame, in texels relative to the frame's foot origin (x right, y down).
static func boots(sheet: Dictionary, state: String, index: int) -> Dictionary:
	var key := "%s/%s/%d" % [sheet.kind, state, index]
	if _boots.has(key): return _boots[key]
	var src := Sheets.frame(sheet, state, index)
	var o := Sheets.frame_origin(sheet, state)
	var d := Sheets.frame_density(sheet, state)
	var img: Image = sheet.albedo
	var lows: Array = []
	for x in int(src.size.x):
		for y in range(int(o.y), maxi(0, int(o.y - 40.0 * d)), -1):
			if y < int(src.size.y) and img.get_pixel(int(src.position.x) + x, int(src.position.y) + y).a > 0.5:
				lows.append(Vector2(x, y)); break
	var top := int(src.size.y)
	var used: Rect2i = img.get_region(Rect2i(src)).get_used_rect()
	if used.size.y > 0: top = used.position.y
	var result := {"boots": [Vector2.ZERO, Vector2.ZERO], "half": [4.0, 4.0], "top": top}
	if lows.size() >= 2:
		var cut := lows.size() / 2; var gap := 0.0
		for k in range(1, lows.size()):
			if lows[k].x - lows[k - 1].x > gap: gap = lows[k].x - lows[k - 1].x; cut = k
		if gap < 3.0 * d: cut = lows.size() / 2
		var parts := [lows.slice(0, cut), lows.slice(cut)]
		for i in 2:
			var xs: Array = parts[i].map(func(p): return p.x); var ys: Array = parts[i].map(func(p): return p.y)
			result.boots[i] = Vector2((xs.min() + xs.max()) / 2.0 - o.x, ys.max() - o.y)
			result.half[i] = (xs.max() - xs.min()) / 2.0
	_boots[key] = result
	return result

## Direction the shadow falls (away from the light, foreshortened on the floor) and its length and strength.
static func light_for(e, foot_world: Vector2) -> Dictionary:
	var best := Vector2.INF; var best_d := LAMP_REACH
	if e.A != null and e.A.arena_level != null:
		for lamp in e.A.arena_level.lamps:
			var dist: float = (lamp as Vector2).distance_to(foot_world)
			if dist < best_d: best_d = dist; best = lamp
	if best == Vector2.INF:
		return {"away": MOON_AWAY.normalized(), "reach": 0.32, "alpha": 0.26}
	var away := foot_world - best
	if away.length() < 1.0: away = Vector2(0, 1)
	return {"away": away.normalized(), "reach": clampf(110.0 / maxf(away.length(), 40.0), 0.3, 0.75),
		"alpha": clampf(0.8 - away.length() / 900.0, 0.25, 0.6)}

## Draws the contact slivers (in the enemy's own canvas) and updates the cast-shadow child.
## `at` is the sprite's foot point in the enemy's local space.
static func draw(e, sheet: Dictionary, state: String, index: int, at: Vector2, face: int) -> void:
	var g: Dictionary = e.gfx
	var node: ShadowNode = g.get("clay_shadow")
	if node == null:
		node = ShadowNode.new(); node.show_behind_parent = true; node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var mat := ShaderMaterial.new(); mat.shader = SOFT_SHADOW; node.material = mat
		e.add_child(node); g.clay_shadow = node
	var d := Sheets.frame_density(sheet, state)
	var b := boots(sheet, state, index)
	var light := light_for(e, e.global_position + at)
	var away: Vector2 = light.away
	# Contact slivers: one under each boot, darkest on the side away from the light.
	for i in 2:
		var p: Vector2 = at + Vector2((b.boots[i] as Vector2).x * face, (b.boots[i] as Vector2).y) / d + away * Vector2(2.5, 1.2)
		var hw: float = maxf(4.0, float(b.half[i]) / d * 1.05)
		for k in 10:
			var s := 0.35 + 0.65 * (1.0 - k / 10.0)
			e.draw_set_transform(p, 0.0, Vector2(hw * s, hw * 0.3 * s))
			e.draw_circle(Vector2.ZERO, 1.0, Color(0, 0, 0, 0.1))
	e.draw_set_transform(Vector2.ZERO)
	# Cast shadow from the middle of the stance.
	var stance_t: Vector2 = ((b.boots[0] as Vector2) + (b.boots[1] as Vector2)) / 2.0   # texels from the foot origin
	var stance := Vector2(stance_t.x * face, stance_t.y) / d
	var src := Sheets.frame(sheet, state, index)
	var o := Sheets.frame_origin(sheet, state)
	var tex: Texture2D = sheet.sil
	if face < 0:
		src = Rect2(sheet.width - src.position.x - src.size.x, src.position.y, src.size.x, src.size.y)
		tex = sheet.sil_l
		o = Vector2(src.size.x - 1.0 - o.x, o.y)
	var v := away * Vector2(1.0, 0.55) * float(light.reach)
	# texel (relative to the frame's top-left) -> world: the stance row maps onto the pivot and "up" lies along -v.
	var pivot := at + stance
	var stance_row := o.y + stance_t.y
	var to_pivot := Transform2D(Vector2(1.0 / d, 0.0), -v / d, Vector2.ZERO)
	var start := pivot - to_pivot * Vector2(o.x + stance.x * d, stance_row)
	node.tex = tex; node.src = src; node.alpha = light.alpha
	node.xform = Transform2D(to_pivot.x, to_pivot.y, start)
	var size: Vector2 = tex.get_size()
	var mat: ShaderMaterial = node.material
	mat.set_shader_parameter("texel", Vector2.ONE / size)
	mat.set_shader_parameter("region", Vector4(src.position.x / size.x, src.position.y / size.y, src.size.x / size.x, src.size.y / size.y))
	mat.set_shader_parameter("pivot_v", (src.position.y + stance_row) / size.y)
	mat.set_shader_parameter("span_v", maxf(1.0, stance_row - float(b.top)) / size.y)
	mat.set_shader_parameter("max_blur", 16.0 * d)
	node.queue_redraw()
