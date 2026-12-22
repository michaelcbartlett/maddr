extends RefCounted
class_name EnemyView
## Rendering for Enemy nodes: picks an animation state from the enemy's (read-only) gameplay fields,
## draws the lit sprite + tint overlay, drives emissive FX, the detective muzzle flash and death corpses.
## Only enemy.gd's render functions call into this; nothing here changes gameplay state.
const Sheets = preload("res://enemies/enemy_sheets.gd")
const Corpse = preload("res://enemies/enemy_corpse.gd")
const Flash = preload("res://enemies/muzzle_flash.gd")
const Fx = preload("res://enemies/enemy_fx.gd")
const Vehicles = preload("res://enemies/vehicle_view.gd")
const ClayGround = preload("res://enemies/clay_ground.gd")
const PsychicArt = preload("res://enemies/psychic_art.gd")

const TINT_FLASH := Color(1, 1, 1, 0.85)
const TINT_ALLY := Color("#c46bff", 0.5)
const TINT_FROZEN := Color("#9ef0ff", 0.6)
const TINT_SICK := Color("#8fdc3a", 0.4)
const SHADOW := {"human": Vector2(11, 3.5), "hero": Vector2(20, 5.5), "dog": Vector2(15, 3.5), "drone": Vector2(9, 3), "vehicle":Vector2(43,18)}

static func sprite_key(e) -> String:
	return "drone" if e.type == "drone" or e.spr == "" else e.spr

## Called from Enemy._ready(): adds the emissive overlay node, and a muzzle flash for shooters.
static func attach(e) -> void:
	var g: Dictionary = e.gfx
	var fx := Fx.new(); fx.enemy = e; e.add_child(fx); g.fx = fx
	if e.ranged:
		var f := Flash.new(); e.add_child(f); g.flash = f
		if e.hero == "vex":
			var far := Flash.new(); e.add_child(far); g.flash_far = far
	if e.boss:
		var light := PointLight2D.new(); light.texture = preload("res://fx/light_pool.gd").light_tex()
		light.energy = 0.0; light.height = 22.0; light.texture_scale = 0.7; light.blend_mode = Light2D.BLEND_MODE_ADD
		e.add_child(light); g.light = light

## Called from Enemy.sync() once per frame: advances render-only bookkeeping and picks the frame.
static func update(e) -> void:
	var g: Dictionary = e.gfx
	var t: float = e.A.time if e.A != null else 0.0
	if not g.has("t"):
		g.merge({"t": t, "px": e.x, "py": e.y, "speed": 0.0, "shoot_cd": e.shoot_cd, "shot_t": 9.0, "blink_cd": e.blink_cd,
			"blink_t": 9.0, "shard_cd": e.shard_cd, "throw_t": 9.0, "slam_on": false, "land_t": 9.0, "seed": randf() * 10.0})
	var dt := clampf(t - g.t, 0.0, 0.1); g.t = t
	g.dt = dt
	if dt > 0.0:
		var v := Vector2(e.x - g.px, e.y - g.py).length() / dt
		g.speed = lerpf(g.speed, minf(v, 600.0), 0.35)
		g.moving = v > 12.0
	g.px = e.x; g.py = e.y
	# Render-only timers for the spring squash: time since the last fresh hit and since a facing flip.
	var flash: float = e.flash
	if flash > float(g.get("last_flash", 0.0)) + 0.0001: g.hit_age = 0.0
	else: g.hit_age = float(g.get("hit_age", 9.0)) + dt
	g.last_flash = flash
	if int(g.get("last_face", e.face)) != int(e.face): g.turn_age = 0.0
	else: g.turn_age = float(g.get("turn_age", 9.0)) + dt
	g.last_face = e.face
	g.shot_t += dt; g.blink_t += dt; g.throw_t += dt; g.land_t += dt
	# detect gameplay events by watching cooldowns reset (no gameplay hooks needed)
	if e.ranged and e.behavior == "" and e.shoot_cd > g.shoot_cd + 0.5: g.shot_t = 0.0; _fire_flash(e, g)
	g.shoot_cd = e.shoot_cd
	if e.boss:
		if e.hero == "surge" and e.blink_cd > g.blink_cd + 0.5: g.blink_t = 0.0
		if e.hero == "glacia" and e.shard_cd > g.shard_cd + 0.3: g.throw_t = 0.0
		if e.hero == "ironclad":
			if g.slam_on and e.slam == null: g.land_t = 0.0
			g.slam_on = e.slam != null
		g.blink_cd = e.blink_cd; g.shard_cd = e.shard_cd
	_pick(e, g, t)
	if g.has("flash"): g.flash.tick(dt)
	if g.has("flash_far"): g.flash_far.tick(dt)
	if g.has("light"): _boss_light(e, g, t)
	if g.has("fx"): g.fx.queue_redraw()
	if e.hero=="witch":load("res://game/witch_boss.gd").sync_visual(e)

static func muzzle_local(e, anchor := "muzzle") -> Vector2:
	var sheet := EnemyArt.sheet(sprite_key(e))
	var st: String="shoot" if native(e) and e.gfx.get("state","")=="shoot" and Sheets.EditedArt.has(e.spr,"shoot") else "attack"
	var frame: int=int(e.gfx.get("frame",0)) if st=="shoot" else aim_frame(e) if native(e) else 1
	var m := Sheets.anchor(sheet, st, frame, anchor, Vector2(22, -30))
	return Vector2(0, sheet.foot) + Vector2(m.x * e.face, m.y)

static func muzzle_world(e, anchor := "muzzle") -> Vector2:
	return Vector2(e.x,e.y) + muzzle_local(e,anchor)

static func drone_lens_world(e) -> Vector2:
	var sheet := EnemyArt.sheet(sprite_key(e))
	var g: Dictionary = e.gfx
	var foot := Vector2(0, sheet.foot - float(g.get("lift", 0.0)))
	var lens := Fx.drone_lens(sheet, g.get("state", "idle"), g.get("frame", 0), e.face)
	return Vector2(roundf(e.x), roundf(e.y)) + foot + (g.get("jitter", Vector2.ZERO) as Vector2) + lens * _squash(e)

static func add_drone_light(e, pool: LightPool, clock: float) -> void:
	var lamp := drone_lens_world(e)
	var pulse := Fx.drone_pulse(clock, roundf(e.x))
	var scale := 0.5 if e.shrunk_t > 0.0 else 1.0
	pool.add(lamp + Vector2(10 * e.face, 19) * scale, Fx.DRONE_LAMP, 0.8 * pulse, 70.0 * scale, 30.0)

static func _fire_flash(e, g: Dictionary, shot_direction := Vector2.ZERO, anchor := "muzzle", flash_key := "flash", color := Color("#ffb347")) -> void:
	if not g.has(flash_key): return
	var at := muzzle_local(e,anchor)
	var f: Node2D = g[flash_key]
	f.position = at
	var target := shot_direction
	if target == Vector2.ZERO: target = Vector2(e.A.P.x,e.A.P.y) - muzzle_world(e) if e.A != null and e.A.P != null else Vector2(e.face,0)
	f.rotation = target.angle()
	f.fire(color)

## Enemies with a complete imported clip set (tools/pixelstudio/import_h3_enemies.py).
static func native(e) -> bool:
	return bool(Sheets.EditedArt.clip(e.spr, "idle").get("metadata", {}).get("native", false))

static var _heights: Dictionary = {}
## Drawn height of the standing sprite, in world px.
static func body_height(e) -> float:
	if _psychic_still(e): return PsychicArt.HEIGHT * (0.5 if e.shrunk_t > 0.0 else 1.0)
	var key := sprite_key(e)
	if not _heights.has(key):
		var sheet := EnemyArt.sheet(key)
		var cell := Rect2i(Sheets.frame(sheet, "idle", 0))
		var used: Rect2i = (sheet.albedo as Image).get_region(cell).get_used_rect()
		_heights[key] = (Sheets.frame_origin(sheet, "idle").y - used.position.y) / Sheets.frame_density(sheet, "idle")
	return float(_heights[key]) * (0.5 if e.shrunk_t > 0.0 else 1.0)

static func foot_y(e) -> float:
	return e.y + (PsychicArt.FOOT if _psychic_still(e) else float(EnemyArt.sheet(sprite_key(e)).foot))
## Just above the head: health bars, damage numbers and status marks.
static func head_y(e) -> float:
	if e.vehicle or e.fly: return e.y - e.r
	return foot_y(e) - body_height(e)

## Where shots and blades connect: the whole drawn body for the tall imported enemies, a circle for the rest.
const BODY_RADIUS := 16.0
static func hurt_shape(e) -> Dictionary:
	var at := Vector2(e.x, e.y)
	if e.hero != "psychic" and (e.vehicle or e.boss or not native(e)): return {"low": at, "high": at, "r": e.r}
	var k := 0.5 if e.shrunk_t > 0.0 else 1.0
	var radius := BODY_RADIUS * k; var foot := foot_y(e)
	return {"low": Vector2(e.x, foot - radius), "high": Vector2(e.x, foot - body_height(e) + radius), "r": radius}

## Frame of the aiming sweep that points at the villain; other attacks return 1.
static func aim_frame(e) -> int:
	var aims: Array = Sheets.EditedArt.clip(e.spr, "attack").get("metadata", {}).get("aim_degrees", [])
	if aims.is_empty() or e.A == null or e.A.P == null: return 0
	var foot: float = EnemyArt.sheet(sprite_key(e)).foot
	var to := Vector2(e.A.P.x - e.x, e.A.P.y - e.y - foot + 40.0)
	var wanted := rad_to_deg(atan2(to.y, absf(to.x)))
	var best := 0
	for i in aims.size():
		if absf(float(aims[i]) - wanted) < absf(float(aims[best]) - wanted): best = i
	return best

## Plays a state at its own frame rate from the moment it was entered.
## Ground speed each stride clip was made for; faster legs keep the feet from skating.
const STRIDE := {"walk": 85.0, "run": 120.0, "flee": 140.0, "backpedal": 62.0}
static func stride_rate(st: String, speed: float) -> float:
	return clampf(speed / float(STRIDE[st]), 0.85, 1.6) if STRIDE.has(st) else 1.0

static func _native_frame(e, g: Dictionary, st: String) -> int:
	if g.get("native_state", "") != st: g.native_state = st; g.native_t = 0.0
	else: g.native_t = g.get("native_t", 0.0) + g.get("dt", 0.0) * stride_rate(st, g.get("speed", 0.0))
	var meta: Dictionary = Sheets.EditedArt.clip(e.spr, st).get("metadata", {})
	var index := int(floor((g.native_t + (g.seed if meta.get("loop", false) else 0.0)) * float(meta.get("fps", 24.0)) + 0.000001))
	var count := int(meta.get("frame_count", 1))
	return posmod(index, count) if meta.get("loop", false) else mini(index, count - 1)

static func _pick_native(e, g: Dictionary) -> void:
	var has := func(state: String) -> bool: return Sheets.EditedArt.has(e.spr, state)
	var moving: bool = g.speed > 12.0
	var st := "idle"; var fixed := -1
	if moving:
		st = "walk"
		if has.call("run") and g.speed > 72.0: st = "run"
		if e.civ and e.panic and has.call("flee"): st = "flee"
	var away := Vector2(e.A.P.x - e.x, e.A.P.y - e.y) if e.A != null and e.A.P != null else Vector2(400, 0)
	if e.ranged and not e.ally:
		if e.action_phase == "flee": st = "flee" if moving else "idle"
		elif e.action_phase == "cornered": st = "cornered"
		elif g.shot_t < 0.3:
			fixed = aim_frame(e)
			st = "attack"
			var aims: Array = Sheets.EditedArt.clip(e.spr, "attack").metadata.get("aim_degrees", [0.0])
			if absf(float(aims[fixed])) < 14.0 and has.call("shoot"): st = "shoot"; fixed = -1
		elif e.action_phase == "aim" or (not moving and away.length() < 400.0): st = "attack"; fixed = aim_frame(e)
		elif moving and has.call("backpedal") and away.length() < 190.0: st = "backpedal"
	elif not e.ranged and e.action_phase == "swing":
		st = "attack"
		var strike: Dictionary = e.strike_profile()
		if not strike.is_empty(): fixed = strike_frame(strike, e.action_t)
	elif e.type=="k9" and e.atk_cd>0.25 and has.call("attack"):
		st="attack"
		var bite: Dictionary=Sheets.EditedArt.clip(e.spr,"attack").metadata
		fixed=clampi(int((1.0-e.atk_cd)*float(bite.fps)),0,int(bite.frame_count)-1)
	if e.behavior in ["charger","bruiser"]:
		if e.action_phase=="windup":st="windup";fixed=-1
		elif e.action_phase=="rush":st="charge";fixed=0 if e.behavior=="charger" else -1
		elif e.action_phase=="recover":st="recover";fixed=-1
	if e.action_phase=="kick" and has.call("kick"):
		st="kick";fixed=mini(int((0.7-e.action_t)*40.0),int(Sheets.EditedArt.clip(e.spr,"kick").metadata.frame_count)-1)
	if e.action_phase in ["heal","command"] and has.call(e.action_phase):st=e.action_phase;fixed=-1
	# Only a pose that suits sliding feet may replace movement.
	var calm: bool = st not in ["attack", "shoot", "cornered", "windup", "charge", "recover"]
	if calm and e.burn_t > 0.0 and has.call("burning"): st = "burning"
	elif calm and e.ally and moving and has.call("hypnotized"): st = "hypnotized"
	elif calm and g.speed < 22.0 and (e.sick_t > 0.0 or e.poison_t > 0.0 or e.ebola_t > 0.0) and has.call("sick"): st = "sick"
	if e.frozen_t > 0.0: st = "frozen"; fixed = 0
	elif e.time_lock > 0.0 or (e.stun_t > 0.0 and g.get("hurt_t", 9.0) > 0.2): st = "stunned"; fixed = -1
	else:
		if e.flash > 0.0 and g.get("hurt_t", 9.0) > 0.35: g.hurt_t = 0.0
		else: g.hurt_t = g.get("hurt_t", 9.0) + g.get("dt", 0.0)
		# A swing in progress keeps its wind-up readable; other poses flinch.
		if g.hurt_t < 0.2 and e.action_phase not in ["swing", "aim", "cornered"]: st = "hurt"; fixed = -1
	if e.rad_t > 0.0: g.rad_seen = g.get("t", 0.0)
	g.state = st
	g.frame = _native_frame(e, g, st) if fixed < 0 else fixed
	if fixed >= 0: g.native_state = ""
	var tint := Color(0, 0, 0, 0)
	if e.flash > 0.0: tint = Color(1, 1, 1, 0.45)
	elif e.ally: tint = TINT_ALLY
	elif e.frozen_t > 0.0: tint = Color(TINT_FROZEN, 0.45)
	elif e.time_lock > 0.0: tint = TINT_FROZEN
	elif e.ebola_t > 0.0: tint = Color("#c7da3a", 0.3 if st == "sick" else 0.5)
	elif e.sick_t > 0.0 and st != "sick": tint = TINT_SICK
	g.lift = 0.0; g.jitter = Vector2.ZERO; g.tint = tint

static func _pick(e, g: Dictionary, t: float) -> void:
	if e.retreat_t > 0.0:
		g.state = "run" if Sheets.EditedArt.has(e.spr, "run") else "walk"
		g.frame = _native_frame(e, g, g.state) if native(e) else int(t * 14.0)
		g.lift = 0.0; g.jitter = Vector2.ZERO; g.tint = Color.TRANSPARENT
		return
	if not e.boss and not e.vehicle and native(e):
		_pick_native(e, g)
		return
	var idle_fps := Sheets.EditedArt.fps(e.spr, "idle", 6.0 if e.spr == "cop" else 2.4)
	var st := "idle"; var fi := int(t * idle_fps + g.seed)
	var moving: bool = g.speed > 12.0
	var walk_i := int(e.walk * 0.9)
	if moving: st = "walk"; fi = walk_i
	var gait: String = g.get("move_gait", "walk")
	if Sheets.EditedArt.has(e.spr, gait + "_start") and Sheets.EditedArt.has(e.spr, gait + "_stop"):
		moving = g.get("moving", false)
		var motion := locomotion(e.spr, g, moving, g.get("dt", 0.0), gait)
		st = motion[0]; fi = motion[1]
	var lift := 0.0; var jitter := Vector2.ZERO
	if e.civ:
		if e.panic: st = "panic"; fi = walk_i
	elif e.boss:
		var r := _boss_state(e, g, t, st, fi)
		st = r[0]; fi = r[1]; lift = r[2]; jitter = r[3]
	elif e.ranged:
		if g.shot_t < 0.12: st = "attack"; fi = 1
		elif g.shot_t < 0.3 or (not moving and e.A != null and Vector2(e.A.P.x - e.x, e.A.P.y - e.y).length() < 400): st = "attack"; fi = 0
	else:
		var strike: Dictionary = e.strike_profile()
		if not strike.is_empty():
			# The native clip contains its own wind-up, both swings and recovery.
			if e.action_phase == "swing":
				st = "attack"; fi = strike_frame(strike, e.action_t)
		else:
			var window := 0.25 if e.ally else 0.4
			var start := 0.5 if e.ally else 1.0
			var k: float = (start - e.atk_cd) / window
			var swinger: bool = e.swings() and not e.ally
			if e.action_phase == "swing": st = "attack"; fi = 0   # wind-up: baton raised / shield drawn back
			elif e.atk_cd > 0.0 and k >= 0.0 and k < 1.0:
				st = "attack"; fi = 1 + mini(1, int(k * 2.0)) if swinger else int(k * 3.0)
	if e.type == "drone": lift = 0.0
	if e.action_phase == "rush": st = "attack"; fi = int(t * 12.0) % 3
	# status overrides
	var tint := Color(0, 0, 0, 0)
	if e.frozen_t > 0.0: st = "frozen"; fi = 0
	elif e.time_lock > 0.0 or e.stun_t > 0.0: st = "stunned"; fi = int(t * 4.0)
	elif e.flash > 0.0: st = "hurt"; fi = 0
	if st not in ["idle", "walk", "walk_start", "walk_stop", "run", "run_start", "run_stop"]:
		g.move_phase = "idle"; g.move_time = 0.0
	if e.flash > 0.0: tint = TINT_FLASH
	elif e.ally: tint = TINT_ALLY
	elif e.frozen_t > 0.0: tint = Color(TINT_FROZEN, 0.3)
	elif e.time_lock > 0.0: tint = TINT_FROZEN
	elif e.ebola_t > 0.0: tint = Color("#c7da3a",0.5)
	elif e.sick_t > 0.0: tint = TINT_SICK
	g.state = st; g.frame = fi; g.lift = lift; g.jitter = jitter; g.tint = tint

static func strike_frame(profile: Dictionary, remaining: float) -> int:
	return clampi(int(floor(float(profile.frame_count) - remaining * float(profile.fps) + 0.000001)), 0, int(profile.frame_count) - 1)

## Render-only movement sequencing: the lead-in/out play once; only the middle loops.
## Playback is elapsed time at the clip's fps, independent of movement speed.
static func locomotion(kind: String, g: Dictionary, moving: bool, dt: float, gait := "walk") -> Array:
	var phase: String = g.get("move_phase", "idle")
	var elapsed: float = g.get("move_time", 0.0) + dt
	if moving and phase not in [gait, gait + "_start"]:
		phase = gait + "_start"; elapsed = 0.0
	elif not moving and phase in ["run_start", "run", "walk_start", "walk"]:
		phase = phase.trim_suffix("_start") + "_stop"; elapsed = 0.0
	if phase.ends_with("_start") or phase.ends_with("_stop"):
		var source := Sheets.EditedArt.clip(kind, phase)
		var duration := float(source.metadata.frame_count) / float(source.metadata.fps)
		if elapsed + 0.000001 >= duration:
			elapsed = maxf(0.0, elapsed - duration)
			phase = gait if moving else "idle"
	g.move_phase = phase; g.move_time = elapsed
	var fps := Sheets.EditedArt.fps(kind, phase, 24.0)
	var count := int(Sheets.EditedArt.clip(kind, phase).get("metadata", {}).get("frame_count", 1))
	return [phase, int(floor(elapsed * fps + 0.000001)) % count]

const PSYCHIC_REVEAL := 0.5
static func _boss_state(e, g: Dictionary, t: float, st: String, fi: int) -> Array:
	var lift := 0.0; var jitter := Vector2.ZERO
	match e.hero:
		"witch":
			st="walk" if g.speed>12.0 else "idle"
			if e.action_phase=="witch_throw":st="throw_windup"
			elif e.action_phase=="witch_magic":st="cast"
			elif e.action_phase in ["witch_beam_windup","witch_beam"]:st="channel"
			elif e.action_phase=="witch_recover":st="idle"
			fi=_native_frame(e,g,st)
		"psychic":
			# Mirage: walk in, backpedal when crowded, gather (windup), push (blast), then ease back (recover).
			var crowded: bool = e.A != null and e.A.P != null and Vector2(e.A.P.x - e.x, e.A.P.y - e.y).length() < 180.0
			st = ("backpedal" if crowded else "walk") if g.speed > 12.0 else "idle"
			# Leaving the cloak she rises out of a crouch and fades in; the force warning is already on the floor.
			g.reveal_t = 0.0 if e.psychic.cloaked else float(g.get("reveal_t", 9.0)) + float(g.get("dt", 0.0))
			g.alpha = smoothstep(0.0, 0.18, g.reveal_t) if g.reveal_t < 0.18 else 1.0
			if e.psychic.cloaked: st = "idle"
			elif g.reveal_t < PSYCHIC_REVEAL and Sheets.EditedArt.has(e.spr, "reveal"): st = "reveal"
			elif e.action_phase == e.PsychicBoss.WINDUP: st = "windup"
			elif e.action_phase == e.PsychicBoss.RECOVER:
				st = "blast" if e.action_t > e.PsychicBoss.RECOVER_TIME - 0.45 else "recover"
			fi = _native_frame(e, g, st)
		"vex":
			if e.action_phase == "vex_aim": st = "aim"; fi = 1 if e.action_t < 0.4 else 0
			elif e.action_phase == "vex_burst": st = "attack"; fi = 1
			elif e.action_phase in ["vex_deploy","vex_mines"]: st = "deploy"; fi = int(t*5.0)%2
		"ironclad":
			if e.arrival_t>0.0:
				var entrance=preload("res://game/ironclad_arrival.gd")
				st="slam" if e.arrival_landed else "air";fi=0;lift=entrance.lift(e.arrival_t)
			elif e.slam != null:
				var s: Dictionary = e.slam
				var k: float = 1.0 - maxf(0.0, s.t) / s.T
				lift = e.air * 70.0
				if k < 0.18: st = "windup"; fi = 0 if k < 0.09 else 1
				else: st = "air"; fi = 0
			elif g.land_t < 0.4: st = "slam"; fi = 0
			elif e.punch_t>0.0:
				st="punch" if Sheets.EditedArt.has(e.spr,"punch") else "charge"
				fi=int((0.6-e.punch_t)*Sheets.EditedArt.fps(e.spr,st,24.0))
			elif e.charging > 0.0: st = "charge"; fi = int(t * 12.0);lift=14.0
			elif e.charge_t < 0.0:
				st = "windup"; fi = 1 if e.charge_t < -e.charge_windup * 0.5 else 0
				jitter = Vector2(randf_range(-2, 2), randf_range(-1, 1))
		"surge":
			if e.arrival_t>0.0:st="run" if e.arrival_t>0.4 else "idle";fi=int(t*20.0)
			elif e.action_phase=="fire_run":st="run";fi=int(t*20.0)
			elif e.action_phase=="fire_brace":st="idle";fi=0
			elif e.action_phase=="fire_recover":st="idle";fi=0
			elif e.blink_cd < 0.24: st = "blink"; fi = clampi(int((0.24 - e.blink_cd) / 0.08), 0, 2)
			elif g.blink_t < 0.2: st = "blink"; fi = clampi(2 - int(g.blink_t / 0.07), 0, 2)
			elif g.blink_t < 0.55: st = "cast"; fi = 1 if g.blink_t < 0.38 else 0
		"viper":
			if e.action_phase == "zigzag": st = "charge"; fi = int(t * 14.0)
			elif e.action_phase == "windup": st = "windup"; fi = 1 if e.action_t < 0.28 else 0
			elif e.missile_cd > (3.25 if e.hp < e.max_hp * 0.5 else 4.25): st = "cast"; fi = int(t * 8.0) % 2
		"glacia":
			if e.nova_cd < 0.5: st = "nova"; fi = clampi(int((0.5 - e.nova_cd) / 0.5 * 3.0), 0, 2)
			elif e.nova_cd > 5.6: st = "nova"; fi = 2
			elif g.throw_t < 0.22: st = "throw"; fi = 1
			elif e.shard_cd < 0.3: st = "throw"; fi = 0
		"paragon":
			lift = 6.0 + sin(t * 3.0 + g.seed) * 3.0
			if e.laser != null: st = "laser"; fi = 1 if e.laser.phase == "fire" else 0
			elif e.charging > 0.0: st = "dive"; fi = 0
	return [st, fi, lift, jitter]

static func _boss_light(e, g: Dictionary, t: float) -> void:
	var light: PointLight2D = g.light
	var sheet := EnemyArt.sheet(sprite_key(e))
	var face: int = e.face
	var energy := 0.0; var col := Color.WHITE; var at := Vector2.ZERO
	var st: String = g.get("state", "idle"); var fi: int = g.get("frame", 0)
	var base := Vector2(0, sheet.foot - g.get("lift", 0.0))
	match e.hero:
		"vex":
			col = Color("#6bf5ef"); energy = 1.1 if st in ["aim","attack","deploy"] else 0.25
			at = Sheets.anchor(sheet,st,fi,"chest")
		"surge":
			col = Color("#fff36b"); energy = 0.5 + 0.35 * absf(sin(t * 23.0)); at = Sheets.anchor(sheet, st, fi, "chest")
			if st == "blink" or st == "cast": energy = 1.6
		"viper":
			col = Color("#ff70b8"); energy = 0.5 if st in ["windup","charge","cast"] else 0.15
			at = Sheets.anchor(sheet,st,fi,"chest")
		"glacia":
			col = Color("#9ef0ff"); energy = 0.4; at = Sheets.anchor(sheet, st, fi, "chest")
			if st == "nova": energy = 1.0 + fi * 0.5; at = Sheets.anchor(sheet, st, fi, "hand_n")
			elif st == "throw": energy = 1.0; at = Sheets.anchor(sheet, st, fi, "hand_n")
		"ironclad":
			col = Color("#ffd890")
			if st == "windup" or st == "slam": energy = 1.3; at = Sheets.anchor(sheet, st, fi, "hand_n")
		"paragon":
			col = Color("#ff8a20"); at = Sheets.anchor(sheet, st, fi, "eye"); energy = 0.35
			if st == "laser": energy = 1.0 + fi * 1.2
	if e.frozen_t > 0.0 or e.time_lock > 0.0: energy *= 0.3
	light.color = col; light.energy = energy; light.position = base + Vector2(at.x * face, at.y)

## The lit sprite (called from Enemy._draw()).
static func draw(e) -> void:
	if e.psychic != null and e.psychic.cloaked: return
	if _psychic_still(e):
		_draw_psychic(e)
		return
	var g: Dictionary = e.gfx
	if not g.has("state") or not g.has("lift"): update(e)
	e.Tactics.draw_warning(e)
	var key := sprite_key(e)
	if e.vehicle:
		e.draw_set_transform(Vector2.ZERO, 0.0, Vector2(e.r * 1.10,e.r * 0.55))
		e.draw_circle(Vector2.ZERO,1.0,Color(0,0,0,0.32)); e.draw_set_transform(Vector2.ZERO)
		Vehicles.draw(e,e.type,e.aim_dir,Vector2.ZERO,e.A.time,g.tint)
		return
	var sheet := EnemyArt.sheet(key)
	var fam: String = sheet.family
	var lift: float = g.lift
	var foot := Vector2(0, sheet.foot)
	# ground shadow (shrinks while airborne)
	var at: Vector2 = foot + Vector2(0, -lift) + g.jitter
	if sheet.get("soft", false) and lift < 1.0 and Sheets.EditedArt.has(sheet.kind, g.state):
		ClayGround.draw(e, sheet, g.state, g.frame, foot + g.jitter, e.face)   # clay: boot slivers + soft cast shadow
	else:
		if g.has("clay_shadow"): g.clay_shadow.alpha = 0.0; g.clay_shadow.queue_redraw()
		var sh: Vector2 = SHADOW[fam]
		var shrink := maxf(0.4, 1.0 - lift / 120.0)
		var sy := foot.y + (9.0 if fam == "drone" else 0.0)
		e.draw_set_transform(Vector2(0, sy), 0.0, Vector2(sh.x * shrink, sh.y * shrink))
		e.draw_circle(Vector2.ZERO, 1.0, Color(0, 0, 0, 0.32))
		e.draw_set_transform(Vector2.ZERO)
	var sq := _squash(e)
	if sq != Vector2.ONE:   # scaled about the foot point, so the feet stay planted on the shadow
		e.draw_set_transform(at, 0.0, sq)
		draw_sprite(e, sheet, g.state, g.frame, Vector2.ZERO, e.face, g.tint, g.get("alpha", 1.0))
		e.draw_set_transform(Vector2.ZERO)
	else:
		draw_sprite(e, sheet, g.state, g.frame, at, e.face, g.tint, g.get("alpha", 1.0))
	if e.civ and e.panic and sin(e.A.time * 12.0 + e.juke) > 0.0:
		var head := Sheets.anchor(sheet, g.state, g.frame, "head", Vector2(0, -44))
		var hx: float = at.x + head.x * e.face; var hy: float = at.y + head.y - 20.0
		e.draw_rect(Rect2(hx - 1, hy, 3, 7), Color.WHITE); e.draw_rect(Rect2(hx - 1, hy + 9, 3, 2), Color.WHITE)

## Sandra falls back to her illustrated still only when her imported clips are missing.
static func _psychic_still(e) -> bool:
	return e.hero == "psychic" and not Sheets.EditedArt.has("hero_psychic", "idle")

static func _draw_psychic(e) -> void:
	var at := Vector2(0, PsychicArt.FOOT)
	var lift := 4.0 + sin(e.A.time * 4.5) * 3.0
	e.draw_ellipse(at, 26, 8, Color(0.025, 0.016, 0.05, 0.31))
	var pose := Vector2.ONE * (0.5 if e.shrunk_t > 0.0 else 1.0)
	if e.action_phase == e.PsychicBoss.WINDUP: pose *= Vector2(0.97, 1.04)
	if e.flash > 0.0: pose *= Vector2(1.03, 0.96)
	PsychicArt.draw_sprite(e, at - Vector2(0, lift), e.face, Color.WHITE, pose)

## Brief squash and stretch for weight: stretch while winding up a blow, squash on impact and when hit.
static func _squash(e) -> Vector2:
	var k := 0.5 if e.shrunk_t > 0.0 else 1.0   # Shrink Ray
	return _squash_pose(e) * k

static func _squash_pose(e) -> Vector2:
	if e.boss or e.vehicle or e.civ or e.frozen_t > 0.0 or e.time_lock > 0.0: return Vector2.ONE
	var g: Dictionary = e.gfx
	var spring := Vector2.ONE
	# A damped spring after each hit (wide → tall → settle) instead of a one-frame squash.
	var hit_age := float(g.get("hit_age", 9.0))
	if hit_age < 0.3:
		var k := exp(-hit_age * 14.0) * cos(hit_age * 38.0) * 0.12
		spring *= Vector2(1.0 + k, 1.0 - k)
	# Turning around: a quick narrow squeeze sells the flip between mirrored frames.
	var turn_age := float(g.get("turn_age", 9.0))
	if turn_age < 0.12: spring.x *= lerpf(0.8, 1.0, turn_age / 0.12)
	if spring != Vector2.ONE: return spring
	if e.flash > 0.0: return Vector2(1.1, 0.9)
	if not e.strike_profile().is_empty(): return Vector2.ONE
	if e.action_phase == "swing": return Vector2(0.94, 1.07)
	if not e.ally and e.atk_cd > 0.9 and e.atk_cd <= 1.0 and (e.swings() or e.type == "k9"): return Vector2(1.12, 0.9)
	return Vector2.ONE

## Draws one frame with its foot point at `at` (node space). Left-facing sprites use the baked mirror
## atlas (normal x inverted), so they stay on their shadow and light correctly.
static func draw_sprite(ci: CanvasItem, sheet: Dictionary, state: String, index: int, at: Vector2, face: int, tint := Color(0, 0, 0, 0), alpha := 1.0) -> void:
	var sprite := _sprite_region(sheet, state, index, at, face)
	ci.draw_texture_rect_region(sprite.tex, sprite.dest, sprite.src, Color(1, 1, 1, alpha))
	if tint.a > 0.0:
		ci.draw_texture_rect_region(sprite.sil, sprite.dest, sprite.src, Color(tint.r, tint.g, tint.b, tint.a * alpha))

static func _sprite_region(sheet: Dictionary, state: String, index: int, at: Vector2, face: int) -> Dictionary:
	var src := Sheets.frame(sheet, state, index)
	var o := Sheets.frame_origin(sheet, state)
	var d := Sheets.frame_density(sheet, state)   # texels per world px (2 for clay)
	var tex: Texture2D = sheet.tex; var sil: Texture2D = sheet.sil
	var dest := Rect2(at.x - o.x / d, at.y - o.y / d, src.size.x / d, src.size.y / d)
	if face < 0:   # baked mirror atlas: same cell, mirrored; the foot column lands on `at` again
		src = Rect2(sheet.width - src.position.x - src.size.x, src.position.y, src.size.x, src.size.y)
		dest = Rect2(at.x - (src.size.x - 1.0 - o.x) / d, at.y - o.y / d, src.size.x / d, src.size.y / d)
		tex = sheet.tex_l; sil = sheet.sil_l
	return {"tex": tex, "sil": sil, "dest": dest, "src": src, "density": d}

static func death_snapshot(e) -> Dictionary:
	var sheet := EnemyArt.sheet(sprite_key(e))
	var state: String = e.gfx.get("state", "idle")
	var index: int = e.gfx.get("frame", 0)
	var snapshot := _sprite_region(sheet, state, index, Vector2.ZERO, e.face)
	snapshot.foot = Vector2(roundf(e.x), roundf(e.y) + float(sheet.foot)) + e.gfx.get("jitter", Vector2.ZERO)
	snapshot.lift = e.gfx.get("lift", 0.0)
	var facing := Vector2(e.face, 1)
	var height := body_height(e)
	snapshot.head = Sheets.anchor(sheet, state, index, "head", Vector2(0, -height + 9.0)) * facing
	snapshot.chest = Sheets.anchor(sheet, state, index, "chest", Vector2(0, -height * 0.55)) * facing
	snapshot.near_hand = Sheets.anchor(sheet, state, index, "hand_n", Vector2(16, -height * 0.5)) * facing
	snapshot.far_hand = Sheets.anchor(sheet, state, index, "hand_f", Vector2(-16, -height * 0.5)) * facing
	snapshot.scale = 0.5 if e.shrunk_t > 0.0 else 1.0
	return snapshot

static func draw_death_fragment(canvas: CanvasItem, snapshot: Dictionary, region: Rect2, alpha: float, offset := Vector2.ZERO) -> void:
	if not region.has_area(): return
	var src := Rect2(snapshot.src.position + (region.position - snapshot.dest.position) * snapshot.density, region.size * snapshot.density)
	canvas.draw_texture_rect_region(snapshot.tex, Rect2(region.position + offset, region.size), src, Color(1, 1, 1, alpha))

## The fatal damage chooses the special animation, not unrelated active statuses.
static func corpse_mode(e) -> String:
	if e.frozen_t > 0.0: return "shatter"
	if e.disint: return "vaporize"
	if e.death_cause=="ebola": return "ebola"
	if native(e):
		if e.death_cause=="radiation": return "melt"
		if e.death_cause=="fire": return "burnt"
		if e.death_cause=="poison": return "poison"
	return "sick" if e.death_cause=="sick" else ""

## Called when a dead enemy leaves the tree: leaves a short-lived corpse playing the death animation.
static func leave_corpse(e) -> void:
	if e.type == "k9" or not e.dead or e.hp > 0.0: return
	if e.gfx.get("skip_corpse",false): return
	var parent: Node = e.get_parent()
	if parent == null or parent.is_queued_for_deletion() or not parent.is_inside_tree(): return
	if Corpse.live >= Corpse.MAX_LIVE: return
	var c := Corpse.new()
	c.setup(EnemyArt.sheet(sprite_key(e)), e.face, Vector2(roundf(e.x), roundf(e.y)), corpse_mode(e), e.boss, e.gfx.get("lift", 0.0))
	if e.gfx.has("death_launch") and c.mode=="":
		c.arena=e.A
		c.launch(e.gfx.death_launch)
	if e.gfx.get("beam_hole",false) and c.mode=="":
		c.arena=e.A
		c.burn_hole(clampf(e.r * 0.32, 4.0, 7.0))
	if e.ebola_t>0.0 and c.mode not in ["shatter","vaporize"]:
		c.arena = e.A; c.infection_dps = e.ebola_dps; c.infection_radius = clampf(e.r+8.0,18.0,32.0)
	if e.vehicle: c.vehicle_angle = e.aim_dir.angle(); c.vehicle_kind = e.type; c.face = 1
	parent.add_child.call_deferred(c)
