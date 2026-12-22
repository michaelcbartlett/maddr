extends RefCounted
## A timed objective wave. Reach the controls, collect the target, then extract.

const Lab = preload("res://levels/isotope_lab.gd")
const Prison = preload("res://levels/prison.gd")
const FinaleSite = preload("res://levels/finale_site.gd")   # rooftop, police HQ and spy HQ
const MIN_DURATION := 145.0
const REWARD := 45
const REACH := 57.0
const ISOTOPE_COLOR := Color("#6ef1e3")
const PRISON_COLOR := Color("#ffbc74")

enum Stage { INACTIVE, ACCESS, TARGET, EXTRACT, COMPLETE, MISSED }

var stage := Stage.INACTIVE
var kind := ""
var site: FinaleSite            # set for the three data-driven finales
var inmate: Inmate

class Inmate extends Node2D:
	const RADIUS := 16.0
	var x: float:
		get: return position.x
	var y: float:
		get: return position.y
	var r := RADIUS
	var nav_path := PackedVector2Array()
	var nav_timer := 0.0
	var nav_cursor := 0
	var nav_last := Vector2.INF
	var nav_side := 0.0
	var nav_dir := Vector2.ZERO
	var moving := false
	var phase := 0.0
	var face := 1
	var sheet: Dictionary
	var native := false

	func _ready() -> void:
		sheet = EnemyArt.sheet("civ_prisoner")
		native = EnemyView.Sheets.EditedArt.has("civ_prisoner", "run")

	func follow(navigation, player: Vector2, extracting: bool, dt: float) -> void:
		moving = false
		var goal := Prison.EXIT if extracting else player
		if position.distance_to(goal) > (24.0 if extracting else 64.0):
			var waypoint: Vector2 = navigation.waypoint(self, goal, dt)
			var next := position.move_toward(waypoint, 270.0 * dt)
			if navigation.clear_segment(position, next, RADIUS):
				moving = next.distance_squared_to(position) > 0.01
				if absf(next.x - position.x) > 0.2: face = 1 if next.x > position.x else -1
				position = next
		# The illustrated clips carry their own frame rate; the older drawn sheet steps a few frames a second.
		var state := "run" if moving else "idle"
		if native: phase = phase + dt * EnemyView.Sheets.EditedArt.fps("civ_prisoner", state, 12.0)
		else: phase += dt * (14.0 if moving else 3.0)
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2(0, 13), 0, Vector2(1.7, 0.46))
		draw_circle(Vector2.ZERO, 12, Color(0.03, 0.04, 0.05, 0.48), true, -1, true)
		draw_set_transform(Vector2(0, 14), 0, Vector2.ONE * (1.0 if native else 1.58))
		var state := ("run" if native else "walk") if moving else "idle"
		EnemyView.draw_sprite(self, sheet, state, int(phase), Vector2.ZERO, face)

func reset(arena, objective_wave: bool) -> void:
	_remove_inmate()
	kind = arena.level if arena.level in ["isotope_lab", "prison"] or FinaleSite.SITES.has(arena.level) else ""
	site = arena.arena_level.objective_site if FinaleSite.SITES.has(kind) else null
	stage = Stage.ACCESS if objective_wave and not kind.is_empty() else Stage.INACTIVE
	if stage == Stage.ACCESS and kind == "prison":
		inmate = Inmate.new()
		inmate.position = Prison.CELL
		arena.actors.add_child(inmate)

func in_progress() -> bool:
	return stage in [Stage.ACCESS, Stage.TARGET, Stage.EXTRACT]

func color() -> Color:
	if site != null: return site.data.color
	return PRISON_COLOR if kind == "prison" else ISOTOPE_COLOR

func zone(player: Vector2) -> String:
	if site != null: return site.zone_label(player)
	if kind == "prison": return "PRISON YARD" if Prison.in_yard(player) else "CELLBLOCK"
	return Lab.zone_label(player).to_upper()

func objective() -> String:
	if site != null: return site.data.text[stage - 1] if stage != Stage.INACTIVE else ""
	var prison := kind == "prison"
	match stage:
		Stage.ACCESS: return "Reach the cell controls" if prison else "Reach the decon console"
		Stage.TARGET: return "Reach the inmate's cell" if prison else "Take the isotope"
		Stage.EXTRACT: return "Lead the inmate to the yard extraction" if prison else "Bring the isotope to the freight elevator"
		Stage.COMPLETE: return "Inmate extracted" if prison else "Isotope secured"
		Stage.MISSED: return "Lockdown · inmate left behind" if prison else "Lockdown · isotope left behind"
	return ""

func target() -> Vector2:
	if site != null: return site.data[["control", "target", "exit"][stage - 1]] if in_progress() else Vector2.INF
	var prison := kind == "prison"
	match stage:
		Stage.ACCESS: return Prison.CONTROL if prison else Lab.CONTROL
		Stage.TARGET: return Prison.CELL if prison else Lab.ISOTOPE
		Stage.EXTRACT: return Prison.EXIT if prison else Lab.EXIT
	return Vector2.INF

func update(arena, dt: float) -> void:
	if not in_progress(): return
	var player := Vector2(arena.P.x, arena.P.y)
	var next := target()
	var reached: bool = player.distance_to(next) <= REACH and arena.nav.clear_segment(player, next, 0.0)
	match stage:
		Stage.ACCESS:
			if not reached: return
			if site != null: site.open_gate(arena.arena_level)
			elif kind == "prison": arena.arena_level.release_prison_cell()
			else: arena.arena_level.objective_site.open_containment(arena.arena_level)
			stage = Stage.TARGET
			_notify(arena, site.data.calls[0] if site != null else "CELL UNLOCKED" if kind == "prison" else "CONTAINMENT OPEN", "gotkey")
		Stage.TARGET:
			if not reached: return
			if site != null: site.take_item(arena.arena_level)
			elif kind == "isotope_lab": arena.arena_level.objective_site.take_isotope()
			stage = Stage.EXTRACT
			_notify(arena, site.data.calls[1] if site != null else "INMATE FREED" if kind == "prison" else "ISOTOPE ACQUIRED", "gotkey")
		Stage.EXTRACT:
			if is_instance_valid(inmate):
				inmate.follow(arena.nav, player, reached, dt)
				if inmate.position.distance_to(next) > 78.0: return
			if not reached: return
			stage = Stage.COMPLETE
			_remove_inmate()
			var payout: int = arena.gain_scrap(REWARD)
			arena.end_wave()
			_notify(arena, "%s  ·  +%d SCRAP" % [objective().to_upper(), payout], "vault")

func timeout(arena) -> void:
	if not in_progress(): return
	stage = Stage.MISSED
	_remove_inmate()
	arena.banner_txt = objective().to_upper()
	arena.banner_t = 1.6

func _notify(arena, message: String, sound: String) -> void:
	arena.banner_txt = message
	arena.banner_t = 1.5
	arena.snd(sound)

func _remove_inmate() -> void:
	if is_instance_valid(inmate):
		inmate.hide()
		inmate.queue_free()
	inmate = null

func draw_markers(arena, canvas: Node2D) -> void:
	if not in_progress(): return
	var tint := color()
	var at := target()
	var pulse := 0.5 + 0.5 * sin(arena.time * 4.0)
	canvas.draw_circle(at, 24, Color(tint, 0.07 + pulse * 0.07))
	canvas.draw_arc(at, 24, 0, TAU, 32, Color(tint, 0.85), 2, true)
	canvas.draw_arc(at, 30 + 7 * pulse, -PI * 0.32, PI * 0.32, 14, Color(tint, 0.45), 2, true)
	canvas.draw_arc(at, 30 + 7 * pulse, PI * 0.68, PI * 1.32, 14, Color(tint, 0.45), 2, true)
	if stage != Stage.EXTRACT: return
	if is_instance_valid(inmate):
		var badge := inmate.position - Vector2(0, 102)
		canvas.draw_colored_polygon(PackedVector2Array([badge + Vector2(0, 7), badge + Vector2(-6, 0),
			badge + Vector2(0, -7), badge + Vector2(6, 0)]), tint)
	else:
		var canister := Vector2(arena.P.x - 5, arena.P.y - 111)
		canvas.draw_rect(Rect2(canister, Vector2(10, 17)), Color("#10242e"))
		canvas.draw_rect(Rect2(canister + Vector2(2, 4), Vector2(6, 9)), tint)
		canvas.draw_rect(Rect2(canister + Vector2(3, 4), Vector2(2, 7)), tint.lightened(0.70))
		for offset in [1, 14]:
			canvas.draw_rect(Rect2(canister + Vector2(1, offset), Vector2(8, 2)), Color("#789ca1"))
