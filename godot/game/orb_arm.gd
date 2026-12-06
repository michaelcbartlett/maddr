extends Node2D
## Independently aimed weapon mounted on the articulated end of the Bionic Arm.
const FIRST_SOURCE := -10
const MAGAZINE := 6
const Grapple := preload("res://game/grapple.gd")
var grapple := Grapple.new()
var heading := 0.0
var origin := Vector2.ZERO
var head := Vector2.ZERO
var flash := 0.0
var clock := 0.0
var reload_left := 0.0
var rounds := MAGAZINE
var held := false
var cooldowns := {}
var sustained := {}

static func owns_source(source: int) -> bool:
	return source <= FIRST_SOURCE

func reset() -> void:
	grapple.reset()
	heading = 0.0
	flash = 0.0
	reload_left = 0.0
	rounds = MAGAZINE
	held = false
	cooldowns.clear()
	sustained.clear()
	hide()

func revolver() -> bool:
	return Run.orb_mounted() and Run.FRAMES[int(Run.orb_weapon().frame)].get("required_ability", "") == "reload"

func reload_duration() -> float:
	return Run.REVOLVER_RELOAD_SECONDS * Run.GearQuality.cooldown_scale(Run.orb_part_quality("frame"))

func reload(a) -> bool:
	if a.state != "play" or not revolver() or reload_left > 0.0 or rounds >= MAGAZINE: return false
	reload_left = reload_duration()
	a.snd("capclick")
	return true

func pose(a) -> void:
	visible = Run.orb_mounted() and a.P.disguise_t <= 0.0
	if not visible: return
	clock = a.time
	origin = a.villain.off_shoulder_global()
	var reach: float = (31.0 + 2.0 * sin(clock * 5.1)) * a.P.size_scale
	var direction := Vector2.from_angle(heading)
	var distance: float = a.ray_len(origin.x, origin.y, direction.x, direction.y, reach)
	head = origin + direction * maxf(0.0, distance - 1.5)
	queue_redraw()

func muzzle(shot_index := -1) -> Vector2:
	var direction := Vector2.from_angle(heading)
	var spread := float(shot_index) - (float(Run.orb_derived.shots) - 1.0) * 0.5 if shot_index >= 0 else 0.0
	return head + direction * 6.0 + direction.orthogonal() * clampf(spread * 2.0, -6.0, 6.0)

func tick(a, dt: float, trigger: bool, blocked: bool) -> void:
	flash = maxf(0.0, flash - dt * 13.0)
	pose(a)
	if not visible:
		held = trigger
		grapple.reset()
		return
	if reload_left > 0.0:
		reload_left = maxf(0.0, reload_left - dt)
		if reload_left == 0.0: rounds = MAGAZINE; a.snd("pick")
	var pressed := trigger and not held
	var releasing := not trigger and held
	for i in Run.orb_stats.guns.size():
		var source: int = FIRST_SOURCE - i
		var ammo: String = Run.orb_stats.guns[i]
		cooldowns[source] = maxf(0.0, float(cooldowns.get(source, 0.0)) - dt)
		if ammo == "microwave":
			if trigger and not blocked and (not revolver() or (rounds > 0 and reload_left <= 0.0)):
				if a.microwave.fire(a, dt, source, heading, muzzle(), origin, 1.0):
					if revolver(): rounds -= 1
					flash = 1.0
			continue
		if ammo == "hook":
			if grapple.update(a, dt, trigger and not blocked, muzzle(), heading, Run.orb_derived, source) == "launch": flash = 1.0
			continue
		if ammo == "recall_disc" and pressed and not blocked and a.weapon_fire.recall(a, source): continue
		var mode := Run.capacitor_id(true) if ammo == "laser" else ""
		var charging := mode == "charge_capacitor"
		if blocked: a.laser_charge.erase(source)
		elif (charging and trigger) or (mode == "capacitor" and not trigger):
			a.laser_charge[source] = minf(a.CAPACITOR_TIME, float(a.laser_charge.get(source, 0.0)) + dt)
		var fire := releasing if charging else (pressed if ammo in ["pulse", "recall_disc"] else trigger)
		var sustainable: bool = ammo == "laser" and Run.orb_stats.sustain > 0 and not charging
		if blocked or not fire:
			sustained.erase(source)
			if charging and not trigger: a.laser_charge.erase(source)
			continue
		if i == 0 and revolver() and (rounds == 0 or reload_left > 0.0): continue
		if not sustainable and cooldowns[source] > 0.0: continue
		var sustain = null
		if sustainable:
			var left := float(sustained.get(source, 0.0)) - dt
			var damage_tick := left <= 0.000001
			sustained[source] = left + 0.1 if damage_tick else left
			sustain = {"tick":damage_tick}
		if sustain == null or sustain.tick:
			if i == 0 and revolver(): rounds -= 1
			flash = 1.0
		var start := muzzle()
		var crit: bool = mode == "rhythm_capacitor" and pressed and a.rhythm_ready(source)
		a.fire_gun(ammo, heading, 1.0 if i == 0 else 0.7, start.x, start.y, sustain, origin.x, origin.y, source, crit)
		if mode == "rhythm_capacitor" and (sustain == null or sustain.tick): a.rhythm_clock[source] = 0.0
		cooldowns[source] = Run.orb_derived.cd * (1.0 if i == 0 else 1.08)
	if Run.orb_stats.guns[0] != "hook" and grapple.is_out(): grapple.reset()
	held = trigger

func _draw() -> void:
	var back := to_local(origin)
	var tip := to_local(head)
	var span := tip - back
	var side := span.normalized().orthogonal()
	var path := PackedVector2Array([back])
	for i in range(1, 8):
		var t := float(i) / 8.0
		var ripple := sin(t * TAU + clock * 8.0) * sin(t * PI) * 6.0
		path.append(back + span * t + side * ripple)
	path.append(tip)
	draw_polyline(path, Color("#211b2b"), 8.0, true)
	draw_polyline(path, Color("#a46e62"), 5.0, true)
	draw_polyline(path, Color("#76b6b0"), 1.0, true)
	for i in range(1, path.size() - 1, 2):
		draw_circle(path[i], 2.8, Color("#e3a571"), true, -1.0, true)
	draw_circle(tip, 12.0 + flash * 5.0, Color(0.23, 0.94, 0.85, 0.16), true, -1.0, true)
	draw_circle(tip, 8.5, Color("#201d32"), true, -1.0, true)
	draw_circle(tip, 6.8, Color("#458d9c").lerp(Color("#d3ffee"), flash), true, -1.0, true)
	draw_arc(tip, 7.0, PI, TAU, 12, Color("#eeb481"), 2.0, true)
	var forward := (to_local(muzzle()) - tip).normalized()
	draw_line(tip + forward * 3.0, tip + forward * 8.0, Color("#d2ffde"), 2.0, true)
	var guide: int = Run.orb_stats.aimGuide
	if guide > 0:
		var target := tip + forward * minf(Run.orb_derived.range, 170.0 if guide == 1 else INF) / global_scale.x
		draw_arc(target, 7.0, 0.0, TAU, 16, Color(0.66, 1.0, 0.92, 0.68), 1.0, true)
