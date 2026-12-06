extends RefCounted
## Mirage alternates committed force attacks with a brief cloak and harmless projections.

const CLOAK := "psychic_cloak"
const WINDUP := "psychic_windup"
const RECOVER := "psychic_recover"
const PROJECTION_COLOR := Color("#bb9dff")
const FORCE_COLOR := Color("#ff947f")
const CLOAK_TIME := 1.75
const WINDUP_TIME := 0.88
const RECOVER_TIME := 0.82
const IMPACT_TIME := 0.32
const FORCE_RANGE := 490.0
const FORCE_WIDTH := 28.0
const PULSE_RADIUS := 135.0
const PsychicArt = preload("res://enemies/psychic_art.gd")
const EditedArt = preload("res://enemies/edited_art.gd")
const ProjectionMaterial = preload("res://fx/psychic_projection.gdshader")
const ForceMaterial = preload("res://fx/psychic_force.gdshader")

var cloaked := false
var _pulse := false
var _start := Vector2.ZERO
var _end := Vector2.ZERO
var _projections: Array[ProjectionSprite] = []
var _afterimage: Afterimage
var _overlay: ForceOverlay

## Visual actors use the boss's own sprite and never join the enemy or pickup lists.
class ProjectionSprite extends Node2D:
	var face: int
	var phase: float
	var life := 0.0
	var _sprite := Sprite2D.new()
	var _surface := ShaderMaterial.new()
	var _foot := PsychicArt.FOOT
	var _offset := Vector2(0, -PsychicArt.HEIGHT * 0.5)

	func _ready() -> void:
		var idle := EditedArt.clip("hero_psychic", "idle")
		if idle.is_empty():
			_sprite.texture = PsychicArt.DIFFUSE
			_sprite.scale = Vector2.ONE * (PsychicArt.HEIGHT / float(_sprite.texture.get_height()))
		else:
			# Her imported idle pose, placed on the same foot point as the real boss.
			_sprite.texture = ImageTexture.create_from_image(EditedArt.frame("hero_psychic", "idle", 0).art)
			_foot = float(EnemyArt.sheet("hero_psychic").foot)
			var origin := Vector2(float(idle.metadata.origin[0]), float(idle.metadata.origin[1]))
			_offset = Vector2(idle.cell) * 0.5 - origin
			if face < 0: _offset.x = -_offset.x
		_sprite.flip_h = face < 0
		_surface.shader = ProjectionMaterial
		_surface.set_shader_parameter("phase", phase)
		_sprite.material = _surface
		add_child(_sprite)
		advance(0.0)

	func advance(next_life: float) -> void:
		life = next_life
		var lift := 4.0 + sin(life * 4.5 + phase) * 3.0
		_sprite.position = Vector2(0, _foot - lift) + _offset
		_surface.set_shader_parameter("lifetime", life)
		_surface.set_shader_parameter("strength", _fade())
		queue_redraw()

	func _fade() -> float:
		return minf(smoothstep(0.0, 0.20, life), smoothstep(0.0, 0.26, CLOAK_TIME - life))

	func _draw() -> void:
		var fade := _fade()
		var orbit := life * 2.5 + phase
		draw_set_transform(Vector2(0, _foot), 0, Vector2(1, 0.38))
		draw_circle(Vector2.ZERO, 30.0, Color(PROJECTION_COLOR, fade * 0.08), true, -1.0, true)
		draw_arc(Vector2.ZERO, 26.0, orbit, orbit + TAU * 0.72, 36, Color(PROJECTION_COLOR, fade * 0.74), 1.6, true)
		draw_arc(Vector2.ZERO, 31.0, -orbit, -orbit + TAU * 0.33, 18, Color(PROJECTION_COLOR, fade * 0.32), 1.0, true)
		draw_set_transform(Vector2.ZERO)

## Visual-only: where she stood when the cloak began, she spreads her arms (duplicate cast), covers her face and fades.
## The real boss is already hidden and untargetable; this never joins any enemy list.
class Afterimage extends Node2D:
	const CAST_TIME := 0.32
	const VANISH_TIME := 0.42
	var face: int
	var life := 0.0
	var _sheet: Dictionary

	func _ready() -> void:
		_sheet = EnemyArt.sheet("hero_psychic")

	func done() -> bool:
		return life >= CAST_TIME + VANISH_TIME

	func advance(next_life: float) -> void:
		life = next_life
		queue_redraw()

	func _draw() -> void:
		if done(): return
		var casting := life < CAST_TIME
		var state := "cast" if casting else "vanish"
		var count := int(EditedArt.clip("hero_psychic", state).get("metadata", {}).get("frame_count", 1))
		# The cast plays its first half (arms opening); the vanish plays whole while fading out.
		var k := life / CAST_TIME * 0.5 if casting else (life - CAST_TIME) / VANISH_TIME
		var alpha := 1.0 if casting else 1.0 - smoothstep(0.25, 1.0, k)
		EnemyView.draw_sprite(self, _sheet, state, mini(int(k * count), count - 1), Vector2(0, _sheet.foot), face, Color(PROJECTION_COLOR, 0.35 * (1.0 - alpha)), alpha)

class ForceOverlay extends Node2D:
	var enemy: WeakRef
	var _field := ColorRect.new()
	var _surface := ShaderMaterial.new()
	var _charging := false
	var _progress := 0.0

	func _ready() -> void:
		_surface.shader = ForceMaterial
		_field.material = _surface
		_field.show_behind_parent = true
		_field.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_field.hide()
		add_child(_field)

	func update_fx() -> void:
		queue_redraw()
		_field.hide()
		var caster = enemy.get_ref()
		if not is_instance_valid(caster) or caster.dead: return
		_charging = caster.action_phase == WINDUP
		if not _charging and caster.action_phase != RECOVER: return
		_progress = clampf(1.0 - float(caster.action_t) / WINDUP_TIME, 0.0, 1.0) if _charging else (RECOVER_TIME - float(caster.action_t)) / IMPACT_TIME
		if not _charging and _progress >= 1.0: return
		var brain = caster.psychic
		var radial: bool = brain._pulse
		var span: float = PULSE_RADIUS if radial else brain._start.distance_to(brain._end)
		if span <= 1.0: return
		if radial:
			_field.position = brain._start - Vector2.ONE * PULSE_RADIUS
			_field.size = Vector2.ONE * (PULSE_RADIUS * 2.0)
			_field.rotation = 0.0
		else:
			var direction := Vector2(caster.action_dir)
			# The rect's local +y maps to -orthogonal() once rotated, so start from the +orthogonal edge.
			_field.position = brain._start + direction.orthogonal() * FORCE_WIDTH
			_field.size = Vector2(span, FORCE_WIDTH * 2.0)
			_field.rotation = direction.angle()
		_surface.set_shader_parameter("radial", radial)
		_surface.set_shader_parameter("span", span)
		_surface.set_shader_parameter("charging", _charging)
		_surface.set_shader_parameter("phase", maxf(0.0, _progress))
		_field.show()

	func _draw() -> void:
		var caster = enemy.get_ref()
		if _field.visible and is_instance_valid(caster) and not caster.dead:
			caster.psychic.draw_force(self, caster, _charging, _progress)

func attach(e) -> void:
	_overlay = ForceOverlay.new()
	_overlay.enemy = weakref(e)
	e.A.fx_layer.add_child(_overlay)

func dispose(e) -> void:
	_clear_projections()
	_clear_afterimage()
	if is_instance_valid(_overlay) and not _overlay.is_queued_for_deletion(): _overlay.queue_free()
	if e.dead and e.A.is_inside_tree():
		e.A.poof(e.x, e.y, PROJECTION_COLOR, 30, 180, 5)

func sync_visual() -> void:
	if is_instance_valid(_overlay): _overlay.update_fx()

func disengage(e) -> void:
	if e.action_phase == WINDUP:
		e.action_phase = ""
		e.action_cd = 0.9

func tick(e, dt: float, speed: float) -> void:
	var at := Vector2(e.x, e.y)
	var player := Vector2(e.A.P.x, e.A.P.y)
	if e.action_phase.is_empty():
		e.action_cd -= dt
		if e.action_cd <= 0.0 and at.distance_to(player) < FORCE_RANGE - 45.0 and e.A.nav.clear_segment(at, player, 0.0):
			if e.attack_cycle % 3 == 1: _begin_cloak(e, at, player)
			else: _windup(e, at, player, e.attack_cycle % 3 == 2 and at.distance_to(player) < PULSE_RADIUS + 65.0)
		else: _position(e, at, player, speed, dt)
		return

	e.action_t -= dt
	match e.action_phase:
		CLOAK:
			if e.action_t > 0.0:
				_position(e, at, player, speed * 1.10, dt)
				for projection in _projections:
					projection.advance(CLOAK_TIME - e.action_t)
				if is_instance_valid(_afterimage):
					_afterimage.advance(CLOAK_TIME - e.action_t)
					if _afterimage.done(): _clear_afterimage()
				return
			cloaked = false
			e.show()
			_clear_projections()
			_clear_afterimage()
			e.A.poof(at.x, at.y, PROJECTION_COLOR, 10, 100, 3)
			if e.A.P.disguise_t > 0.0 or not e.A.nav.clear_segment(at, player, 0.0):
				e.action_phase = ""
				e.action_cd = 0.8
				e.attack_cycle += 1
			else:
				_windup(e, at, player, at.distance_to(player) < PULSE_RADIUS)
		WINDUP:
			if e.action_t <= 0.0:
				_blast(e, player)
				e.action_phase = RECOVER
				e.action_t = RECOVER_TIME
		RECOVER:
			if e.action_t <= 0.0:
				e.action_phase = ""
				e.action_cd = 0.8 if e.hp < e.max_hp * 0.5 else 1.1
				e.attack_cycle += 1

func _position(e, at: Vector2, player: Vector2, speed: float, dt: float) -> void:
	var direction := at.direction_to(player)
	var distance := at.distance_to(player)
	e.face = 1 if direction.x >= 0.0 else -1
	if distance > 325.0 or not e.A.nav.clear_segment(at, player, 0.0):
		e.Tactics._advance(e, player, speed, dt)
	elif distance < 176.0:
		var back := -direction * speed * dt * 0.78
		if e.A.nav.clear_segment(at, at + back, e.r): e._move(back.x, back.y)
	else:
		var drift := direction.orthogonal() * speed * dt * (-0.52 if e.attack_cycle % 2 == 0 else 0.52)
		if e.A.nav.clear_segment(at, at + drift, e.r): e._move(drift.x, drift.y)

func _begin_cloak(e, at: Vector2, player: Vector2) -> void:
	cloaked = true
	e.hide()
	e.action_phase = CLOAK
	e.action_t = CLOAK_TIME
	e.A.poof(at.x, at.y, PROJECTION_COLOR, 12, 95, 3)
	e.A.snd("mind")
	_fade_out(e, at)
	_project(e, at, player)
	var along := at.direction_to(player)
	for side in [-1.0, 1.0]:
		for attempt in 6:
			var offset := along.rotated(side * (0.7 + 0.28 * attempt)) * 152.0
			var point := at + offset
			if e.A.in_wall(point.x, point.y, e.r + 6.0) or not e.A.nav.clear_segment(at, point, 0.0): continue
			if point.distance_to(player) < 82.0: continue
			_project(e, point, player)
			break

func _fade_out(e, at: Vector2) -> void:
	_clear_afterimage()
	if not EditedArt.has("hero_psychic", "vanish"): return
	_afterimage = Afterimage.new()
	_afterimage.face = e.face
	_afterimage.position = at
	e.A.actors.add_child(_afterimage)

func _clear_afterimage() -> void:
	if is_instance_valid(_afterimage) and not _afterimage.is_queued_for_deletion():
		_afterimage.hide()
		_afterimage.queue_free()
	_afterimage = null

func _project(e, point: Vector2, player: Vector2) -> void:
	var projection := ProjectionSprite.new()
	projection.face = 1 if player.x >= point.x else -1
	projection.phase = float(_projections.size()) * 1.7
	projection.position = point
	var unlit := CanvasItemMaterial.new()
	unlit.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	projection.material = unlit
	e.A.actors.add_child(projection)
	_projections.append(projection)

func _clear_projections() -> void:
	for projection in _projections:
		if is_instance_valid(projection) and not projection.is_queued_for_deletion():
			projection.hide()
			projection.queue_free()
	_projections.clear()

func _windup(e, at: Vector2, player: Vector2, pulse: bool) -> void:
	_start = at
	_pulse = pulse
	e.action_dir = at.direction_to(player) if not player.is_equal_approx(at) else Vector2(e.face, 0)
	e.action_t = WINDUP_TIME
	e.action_phase = WINDUP
	e.face = 1 if e.action_dir.x >= 0.0 else -1
	var length: float = e.A.ray_len(at.x, at.y, e.action_dir.x, e.action_dir.y, FORCE_RANGE)
	_end = at + e.action_dir * length
	e.A.snd("charge")

func _blast(e, player: Vector2) -> void:
	var arena = e.A
	arena.poof(_start.x, _start.y, FORCE_COLOR, 14, 190, 4)
	arena.shake = maxf(arena.shake, 4.0)
	arena.snd("nova")
	var hit: bool
	if _pulse:
		hit = _start.distance_to(player) <= PULSE_RADIUS + arena.P.r
	else:
		var forward: float = (player - _start).dot(e.action_dir)
		hit = forward >= 0.0 and _start.distance_to(_end) > 1.0 and Geometry2D.get_closest_point_to_segment(player, _start, _end).distance_to(player) <= FORCE_WIDTH + arena.P.r
	if not hit or not arena.nav.clear_segment(_start, player, 0.0) or not arena.hurt_player(e.dmg * (0.56 if _pulse else 0.68)): return
	if arena.state != "play": return
	var direction := _start.direction_to(player) if _pulse else Vector2(e.action_dir)
	for push in [64.0, 48.0, 32.0, 16.0]:
		var landing: Vector2 = (player + direction * push).clamp(Vector2(28, 28), Vector2(arena.AW - 28, arena.AH - 28))
		if not arena.nav.clear_segment(player, landing, arena.P.r): continue
		arena.P.x = landing.x
		arena.P.y = landing.y
		break

func draw_force(g: Node2D, e, charge: bool, progress: float) -> void:
	var opacity := (0.74 + progress * 0.20) if charge else (1.0 - progress) * 0.67
	var warning := Color(FORCE_COLOR, opacity)
	var outline := Color(0.16, 0.05, 0.04, opacity * 0.72)
	if _pulse:
		g.draw_arc(_start, PULSE_RADIUS, 0.0, TAU, 64, outline, 4.0, true)
		g.draw_arc(_start, PULSE_RADIUS, 0.0, TAU, 64, warning, 1.6, true)
		if charge:
			for index in 4:
				var axis := Vector2.from_angle(PI * 0.5 * index)
				g.draw_line(_start + axis * (PULSE_RADIUS - 9.0), _start + axis * PULSE_RADIUS, warning, 2.0, true)
	else:
		var side := Vector2(e.action_dir).orthogonal() * FORCE_WIDTH
		var perimeter := PackedVector2Array([_start - side, _end - side, _end + side, _start + side, _start - side])
		g.draw_polyline(perimeter, outline, 4.0, true)
		g.draw_polyline(perimeter, warning, 1.5, true)
