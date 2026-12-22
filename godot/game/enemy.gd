extends Node2D
class_name Enemy
## One cop / dog / drone / civilian / hero. Logic ported from index.html updateEnemies/civAI/bossAI/updateAlly.
## x, y are the gameplay position (synced to `position` every frame); A is the arena.

var A: Node  # Arena
var type := "cop"
var x := 0.0
var y := 0.0
var r := 11.0
var hp := 10.0
var max_hp := 10.0
var spd := 72.0
var dmg := 5.0
var scrap := 1.0
var spr := "cop"
var heavy := false
var size_class := "small"
var boss := false
var ranged := false
var fly := false
var civ := false
var bank := false
var has_key := false      # Bank Lobby robbery: this customer carries the vault key (game/bank_vault.gd)
var civ_kind := ""
var rich := 1.0
var juke := 0.0
var life := 0.0
var panic := false
var w_t := 0.0
var w_a := 0.0

var px := 0.0   # position at the start of this frame (wall push-out side)
var py := 0.0
var kx := 0.0
var ky := 0.0
var flash := 0.0
var atk_cd := 0.0
var shoot_cd := 0.0
var face := 1
var walk := 0.0
var chill := 0.0
var slow_t := 0.0
var frozen_t := 0.0
var time_lock := 0.0
var stun_t := 0.0         # knocked silly by a shove or slam; status damage still ticks
var burn_t := 0.0
var burn_dps := 0.0
var ability_poison_dps := 0.0
var ability_radiation_dps := 0.0
var acid_t := 0.0
var poison_s := 0
var poison_t := 0.0
## Spread generation: 0 = applied by a shot, 1-2 = caught from a neighbour (see _spread). Caps chain reactions.
var burn_gen := 0
var poison_gen := 0
var burn_spread := -1.0
var poison_spread := -1.0
var poison_power := 0.0
var radiation_power := 0.0
var acid_power := 0.0
var bleed_power := 0.0
var orb_minion := false
var bomb_radius := 0.0
var bleed_s := 0
var bleed_t := 0.0
var sick_t := 0.0
var ebola_t := 0.0
var ebola_dps := 0.0
var rad_s := 0
var shrink_meter := 0.0   # Shrink Ray build-up; at 1.0 the cop shrinks (shrunk_t)
var shrunk_t := 0.0
var stomp_cd := 0.0
var slide := Vector2.ZERO    # Freeze Ray: a kicked ice block sliding across the floor (Arena._update_ice)
var slide_from = null        # the frozen cop that was kicked into this one never re-hits it
var _full_r := 0.0
var _full_dmg := 0.0
var rad_t := 0.0
var dot_by_cause := {}
var death_cause := "physical"
var bomb_t := 0.0
var bomb_dmg := 0.0
var ally := false
var ally_t := 0.0
var tgt: Enemy = null
var tgt_t := 0.0
var orb_cd := 0.0
var dead := false
const RETREAT_TIME := 1.55
var retreat_t := 0.0
var retreat_dir := Vector2.ZERO
var disint := false
# boss
var hero := ""
var hero_name := ""
const PsychicBoss = preload("res://game/psychic_boss.gd")
var psychic: PsychicBoss
var charge_t := 3.0
var arrival_t:=0.0
var arrival_landed:=false
var arrival_from:=Vector2.ZERO
var arrival_to:=Vector2.ZERO
var charge_windup := 0.7
var charging := 0.0
var cvx := 0.0
var cvy := 0.0
var slam = null
var air := 0.0
var slam_cd := 4.0
var punch_cd := 0.0
var punch_t := 0.0
var recover_t := 0.0   # Ironclad stands winded after a charge or slam: no attacks, takes extra damage
const IRONCLAD_RECOVERY := 1.2
const IRONCLAD_RAGE_RECOVERY := 0.9
const IRONCLAD_RECOVERY_DAMAGE := 1.25
var punch_dir := Vector2.RIGHT
var blink_cd := 2.0
var fire_cd := 5.0
var fire_points := PackedVector2Array()
var fire_cursor := 0
var volley_t := 0.0       # Surge: wind-up left before the post-teleport lightning fan
var volley_rage := false  # Surge: that fan also releases the rage ring
var shard_cd := 1.5
var nova_cd := 4.0
var laser_cd := 3.0
var dive_cd := 5.0
var summon_cd := 6.0
var missile_cd := 1.8
var zig_points := PackedVector2Array()
var zig_cursor := 0
var laser = null
var hover := 0.0
var nav_path := PackedVector2Array()
var nav_cursor := 0
var nav_timer := 0.0
var nav_last := Vector2.ZERO   # position at the last re-plan (stuck detection)
var nav_side := 0.0            # seconds left in a sidestep
var nav_dir := Vector2.ZERO
const Tactics = preload("res://game/enemy_tactics.gd")
var behavior := ""
var vehicle := false
var aim_dir := Vector2.RIGHT
var action_dir := Vector2.RIGHT
var action_target := Vector2.ZERO
var action_phase := ""
var action_t := 0.0
var action_cd := 1.8
var burst_left := 0
var shield_flash := 0.0
var gadget_targets: Array[Vector2] = []
var attack_cycle := 0
var buff_t:=0.0
var age:=0.0
var boss_stage:=1
var summoner_id := 0
## Per-enemy approach angle: chasers fan out around the villain instead of queueing behind each other.
var flank := 0.0
## Own generator for flank angles and cosmetic dust, so seeded gameplay rolls stay reproducible.
static var _feel_rng := RandomNumberGenerator.new()

func setup(arena: Node, t: String, px: float, py: float) -> void:
	A = arena; type = t; x = px; y = py; position = Vector2(x, y)
	self.px = px; self.py = py
	var T: Dictionary = Run.ET[t]
	if t=="swat_shield" and A.arena_run and A.arena_swat_ready:
		T=T.duplicate(true)
		T.merge({"hp":4.0,"hp_wave":2.5,"spd":160.0,"dmg":4.0,"scrap":2.0,"ranged":0,"behavior":"charger"},true)
	var w := Run.wave - 1
	var sc: Dictionary = Run.SCALING
	var hp_m: float = 1.0 + sc.hp_lin * w + sc.hp_quad * w * w
	hp = T.hp * hp_m
	# Flat growth ("hp_wave") keeps fodder one-shot early on, like a Brotato Baby Alien: base + n per wave.
	if T.has("hp_wave"):
		hp = float(T.hp) + float(T.hp_wave) * w
		# ...then accelerate past the early waves so damage upgrades and medic heals keep mattering.
		var late := maxf(0.0, float(Run.wave) - float(sc.get("late_from", 1.0e9)))
		hp *= 1.0 + float(sc.get("late_lin", 0.0)) * late + float(sc.get("late_quad", 0.0)) * late * late
	if T.get("boss", 0): hp = T.hp * hp_m * (Run.wave / 5.0) * float((A.boss_spec() if A.boss_spec() != null else Run.BOSSES[20]).get("hp", 1.0))
	if T.get("boss",0) and A.arena_run and A.boss_spec()!=null:hp=float(A.boss_spec().base_hp)
	hp *= Run.tough_mult()
	max_hp = hp; r = T.r
	spd = T.spd * (1.0 + sc.spd * w) * Run.speed_mult() * randf_range(0.8, 1.2)   # wide jitter: a crowd of one type spreads out
	if not T.get("boss", 0) and not T.get("civ", 0):
		var movement: Dictionary = Run.RULES.get("enemies", {})
		spd *= float(movement.get("movement_speed_mult", 1.0))
		# Keep ground enemies slower than the villain's base speed so he can shake them off.
		if not T.get("fly", 0):
			spd = minf(spd, float(Run.base_stats().speed) * float(movement.get("chaser_speed_cap", 1.0e9)))
	dmg = T.dmg * (1.0 + sc.dmg * w) * Run.damage_mult()
	if T.get("boss", 0): dmg = T.dmg * (1.0 + sc.get("boss_dmg", sc.dmg) * w) * Run.damage_mult()   # bosses ramp slower: one touch must not erase a fresh HP bar
	scrap = T.scrap; spr = T.spr
	heavy = T.get("heavy", 0) == 1; boss = T.get("boss", 0) == 1; ranged = T.get("ranged", 0) == 1; fly = T.get("fly", 0) == 1
	behavior = T.get("behavior", ""); vehicle = T.get("vehicle", 0) == 1
	size_class = str(T.get("size_class","large" if boss or vehicle else ("medium" if heavy else "small")))
	aim_dir = Vector2(A.P.x - x, A.P.y - y).normalized(); action_dir = aim_dir
	action_cd = randf_range(1.3, 2.4)
	flank = _feel_rng.randf_range(-0.6, 0.6)
	if type == "undercover" and not A.arena_run and randf() < 0.5: spr = "undercover_hood"
	shoot_cd = randf_range(1, 2.5); walk = randf() * 10.0
	if T.get("civ", 0):
		civ = true; civ_kind = EnemyArt.CIVPALS.keys().pick_random(); spr = "civ_" + civ_kind
		rich = 1.6 if civ_kind == "suit" else 1.0; juke = randf() * TAU
	if boss:
		var B: Dictionary = A.boss_spec() if A.boss_spec() != null else Run.BOSSES[20]
		boss_stage=int(B.get("stage",1))
		hero = B.id; spr = "hero_" + hero; hero_name = B.name
		if hero == "paragon": fly = true
		if hero == "surge": spd *= 1.3
		if hero == "vex": spd *= float(B.get("speed",1.0)); ranged = true; action_cd = 1.8
		if hero == "psychic":
			psychic = PsychicBoss.new()
			action_cd = 1.15
		if hero == "ironclad":
			spd *= float(B.get("speed", 1.0)); charge_t = 1.25; charge_windup = 0.7; slam_cd = 2.4

func damage_taken(element: String) -> float:
	if psychic != null and psychic.cloaked: return 0.0
	var recovering := IRONCLAD_RECOVERY_DAMAGE if recover_t > 0.0 else 1.0
	return float(Run.ET[type].get("damage_taken", {}).get(element, 1.0))*(0.85 if buff_t>0.0 else 1.0)*recovering

func targetable() -> bool:
	return not dead and not ally and (psychic == null or not psychic.cloaked)

func begin_retreat(away: Vector2) -> void:
	var was_ally := ally
	cleanse_statuses()
	ally = was_ally
	bomb_t = 0.0
	disint = false
	flash = 0.0
	atk_cd = 0.0
	action_phase = ""
	gfx.skip_corpse = true
	retreat_t = RETREAT_TIME
	retreat_dir = away.normalized() if away.length_squared() > 0.01 else Vector2(face, 0)

func update_retreat(dt: float) -> void:
	retreat_t = maxf(0.0, retreat_t - dt)
	if A.in_wall(x, y, r * 0.65): A.collide_walls(self, r)
	var from := Vector2(x, y)
	var stride := 360.0 * dt
	var bounds := Rect2(Vector2.ONE * r, Vector2(A.AW, A.AH) - Vector2.ONE * r * 2.0)
	for angle in [0.0, PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0, PI]:
		var direction := retreat_dir.rotated(angle)
		var next := from + direction * stride
		if not bounds.has_point(next) or not A.nav.clear_segment(from, next, r * 0.65): continue
		x = next.x; y = next.y; retreat_dir = direction
		if absf(direction.x) > 0.1: face = 1 if direction.x > 0.0 else -1
		break
	modulate.a = minf(1.0, retreat_t / 0.28)

func outgoing_damage() -> float:return dmg*(1.2 if buff_t>0.0 else 1.0)

## Shrink Ray: half size, a smaller hitbox and 30% damage until shrunk_t runs out (stomping is in Arena._update_stomps).
func shrink(duration: float) -> void:
	if shrunk_t <= 0.0:
		_full_r = r; _full_dmg = dmg
		r = maxf(5.0, r * 0.6); dmg *= 0.3
	shrunk_t = maxf(shrunk_t, duration)

func unshrink() -> void:
	shrunk_t = 0.0
	if _full_r > 0.0: r = _full_r; dmg = _full_dmg
	_full_r = 0.0

## Shared by medic triage and its treatment pulse. Attached bombs and captain buffs
## are equipment/buffs, and are deliberately retained when ailments are removed.
func needs_cleanse() -> bool:
	return burn_t>0.0 or acid_t>0.0 or poison_t>0.0 or bleed_t>0.0 or rad_t>0.0 or sick_t>0.0 or ebola_t>0.0 or chill>0.0 or slow_t>0.0 or frozen_t>0.0 or stun_t>0.0 or time_lock>0.0 or shrunk_t>0.0 or shrink_meter>0.0 or ally

func cleanse_statuses() -> void:
	burn_spread = -1.0; poison_spread = -1.0
	poison_power = 0.0; radiation_power = 0.0; acid_power = 0.0; bleed_power = 0.0
	burn_t=0.0;burn_dps=0.0;burn_gen=0
	acid_t=0.0;poison_t=0.0;poison_s=0;poison_gen=0;ability_poison_dps=0.0
	bleed_t=0.0;bleed_s=0;rad_t=0.0;rad_s=0;ability_radiation_dps=0.0
	sick_t=0.0;ebola_t=0.0;ebola_dps=0.0;dot_by_cause.clear()
	chill=0.0;slow_t=0.0;frozen_t=0.0;stun_t=0.0;time_lock=0.0
	unshrink();shrink_meter=0.0;slide=Vector2.ZERO;slide_from=null
	if ally:
		ally=false;ally_t=0.0;tgt=null;tgt_t=0.0;action_phase="";burst_left=0

# =============== UPDATE ===============
func tick(dt: float) -> void:
	if arrival_t>0.0:
		if hero=="surge":preload("res://game/surge_arrival.gd").tick(self,dt)
		elif hero=="witch":arrival_t=maxf(0.0,arrival_t-dt)
		else:preload("res://game/ironclad_arrival.gd").tick(self,dt)
		return
	if psychic != null and psychic.cloaked:
		psychic.tick(self, dt, spd)
		return
	if time_lock>0.0: time_lock = maxf(0.0,time_lock-dt); return
	age+=dt;buff_t=maxf(0.0,buff_t-dt)
	var S: Dictionary = Run.S
	flash -= dt; shield_flash = maxf(0.0, shield_flash - dt); orb_cd -= dt; atk_cd -= dt; walk += dt * 8.0
	# DOTs
	var dots: Array = []
	if burn_t > 0.0:
		burn_t -= dt; dots.append(["fire",burn_dps,Color("#ff8a30"),"fire"])
		if randf() < dt * 8.0: A.part(x + randf_range(-6, 6), y - r, 0, -50, 0.4, [Color("#ff7a2a"), Color("#ffd23c")].pick_random(), 3)
	if acid_t > 0.0:
		acid_t -= dt; dots.append(["acid",maxf(S.acid,acid_power),Color("#e8f040"),"acid"])
		if randf() < dt * 4.0: A.part(x + randf_range(-6, 6), y, 0, 30, 0.4, Color("#e8f040"), 3)
	else: acid_power = 0.0
	if damage_taken("poison") <= 0.0: poison_s = 0; poison_t = 0.0; ability_poison_dps=0.0
	if poison_t > 0.0:
		poison_t -= dt; dots.append(["poison",maxf(poison_power,maxf(S.poison,ability_poison_dps)*S.poisonMul)*poison_s,Color("#5aff5a"),"poison"])
		if randf() < dt * 4.0: A.part(x + randf_range(-8, 8), y - r, 0, -25, 0.6, Color("#5aff5a"), 3)
	else: poison_s = 0; ability_poison_dps=0.0; poison_power=0.0; poison_spread=-1.0
	if burn_t > 0.0 or poison_t > 0.0: _spread(dt, S)
	if bleed_t > 0.0:
		bleed_t -= dt; dots.append(["physical",maxf(bleed_power,S.bleed)*bleed_s,Color("#ff3040"),"bleed"])
		if randf() < dt * 5.0: A.part(x + randf_range(-5, 5), y, 0, 40, 0.35, Color("#c01828"), 3)
	else: bleed_s = 0; bleed_power = 0.0
	if damage_taken("radiation") <= 0.0: rad_s = 0; rad_t = 0.0; ability_radiation_dps=0.0
	if rad_t > 0.0:
		rad_t -= dt; dots.append(["radiation",maxf(radiation_power,maxf(S.rad,ability_radiation_dps)*S.radMul)*rad_s,Color("#b6ff3a"),"radiation"])
		if randf() < dt * 3.0: A.part(x + randf_range(-7, 7), y - r, 0, -20, 0.5, Color("#b6ff3a"), 2)
	else: rad_s = 0; ability_radiation_dps=0.0; radiation_power = 0.0
	if sick_t > 0.0:
		sick_t -= dt; dots.append(["poison",3.0*(1.0+Run.wave*0.1),Color("#b0e040"),"sick"])
		if randf() < dt * 0.8:
			for o in A.enemies:
				if not o.dead and not o.ally and o != self and o.sick_t <= 0.0 and _d2(o) < 60 * 60:
					o.sick_t = 5.0; break
	if ebola_t > 0.0:
		# Damage continues after leaving a body; only corpse contact spreads this infection.
		ebola_t = maxf(0.0,ebola_t-dt); dots.append(["poison",ebola_dps,Color("#c7da3a"),"ebola"])
	for effect in dots:
		var dps: float=effect[1];var cause: String=effect[3]
		if dps<=0.0 or ally:continue
		dot_by_cause[cause]=float(dot_by_cause.get(cause,0.0))+dps*dt
		if dot_by_cause[cause]>=maxf(1.0,dps*0.5):
			var damage: float=dot_by_cause[cause];dot_by_cause[cause]=0.0
			A.hit(self,damage,{"col":effect[2],"element":effect[0],"death_cause":cause})
			if dead:return
	if bomb_t > 0.0:
		bomb_t -= dt
		if bomb_t <= 0.0:
			bomb_t = 0.0; A.explode(x, y, bomb_dmg, bomb_radius if bomb_radius > 0.0 else 65.0 * sqrt(S.boomMul), Color("#ff5030"))
			if dead: return
	chill = maxf(0.0, chill - dt * 0.2)
	if slow_t > 0.0: slow_t -= dt
	stomp_cd = maxf(0.0, stomp_cd - dt)
	if shrunk_t > 0.0:
		shrunk_t -= dt
		if shrunk_t <= 0.0: unshrink()
	# knockback
	x += kx * dt; y += ky * dt; kx *= 0.85; ky *= 0.85
	if ally: _ally_ai(dt); return
	if frozen_t > 0.0: frozen_t -= dt; return
	if stun_t > 0.0: stun_t = maxf(0.0, stun_t - dt); return
	if civ: _civ_ai(dt); return
	if A.P.disguise_t > 0.0:
		# Search the last area without acquiring, firing at, or charging the disguised villain.
		if psychic != null: psychic.disengage(self)
		Tactics.distracted(self, dt)
		return
	if behavior in ["vex_sentry","vex_mine"]:
		preload("res://game/rival_scientist.gd").gadget_tick(self,dt)
		return
	var sp := spd * (0.55 if slow_t > 0.0 else 1.0) * (0.7 if sick_t > 0.0 or ebola_t > 0.0 else 1.0) * (0.6 if shrunk_t > 0.0 else 1.0)
	if buff_t>0.0:sp*=1.2
	if psychic != null:
		psychic.tick(self, dt, sp)
		return
	# Medics treat hypnotized teammates instead of switching to generic attack AI.
	if behavior=="medic":Tactics.tick(self,dt,sp);return
	var P = A.P
	var tx: float = P.x; var ty: float = P.y; var tgt_ally: Enemy = null
	tgt_t -= dt
	if tgt_t <= 0.0:
		tgt_t = 0.4; tgt = null; var bd := 140.0 * 140.0
		for o in A.enemies:
			if o.ally and not o.dead:
				var d := _d2(o)
				if d < bd: bd = d; tgt = o
	if tgt != null and not tgt.dead and tgt.ally: tgt_ally = tgt; tx = tgt.x; ty = tgt.y
	# Reinforcements share status effects and targeting, then use their own combat patterns.
	if behavior != "" and tgt_ally == null:
		Tactics.tick(self, dt, sp)
		return
	var navigating = false
	if not fly:
		var waypoint = A.nav.waypoint(self,Vector2(tx,ty),dt)
		navigating = waypoint.distance_to(Vector2(tx,ty))>1.0
		tx = waypoint.x; ty = waypoint.y
	var dx := tx - x; var dy := ty - y; var d := maxf(0.0001, sqrt(dx * dx + dy * dy))
	var pd := Vector2(P.x - x, P.y - y).length()
	if boss: _boss_ai(dt, dx, dy, d, sp)
	elif ranged and tgt_ally == null and not navigating:
		if d > 240: _move(dx / d * sp * dt, dy / d * sp * dt)
		elif d < 180: _move(-dx / d * sp * 0.6 * dt, -dy / d * sp * 0.6 * dt)
		shoot_cd -= dt
		if shoot_cd <= 0.0 and d < 380:
			shoot_cd = randf_range(1.8, 2.6); var bs := 190.0
			face = 1 if dx >= 0.0 else -1
			var muzzle := EnemyView.muzzle_world(self)
			var shot := (Vector2(P.x,P.y)-muzzle).normalized()
			if A.nav.clear_segment(Vector2(x,y),muzzle,0.0) and A.nav.clear_segment(muzzle,Vector2(P.x,P.y),0.0):
				A.ebul.append({"x":muzzle.x,"y":muzzle.y,"vx":shot.x*bs,"vy":shot.y*bs,"r":4.0,"dmg":dmg,"t":3.0})
				gfx.shot_t = 0.0; EnemyView._fire_flash(self,gfx,shot)
			A.snd("ebul")
	elif tgt_ally != null or navigating or pd > r + P.r:
		# chase, but stop at the villain's edge instead of stacking on its centre
		var step := sp * dt * _gait(pd)
		if action_phase == "swing": step *= _strike_follow_speed()
		if tgt_ally == null and not navigating: step = minf(step, maxf(0.0, pd - (r + P.r) * 0.85))
		var heading := Vector2(dx / d, dy / d)
		if tgt_ally == null and not navigating:
			# fan out at range, close in straight; drones weave so they are harder to track
			heading = heading.rotated(flank * clampf((pd - 110.0) / 220.0, 0.0, 1.0))
			if type == "drone": heading = (heading + heading.orthogonal() * sin(walk * 0.55 + flank * 9.0) * 0.55).normalized()
		_move(heading.x * step, heading.y * step)
	face = 1 if dx >= 0 else -1
	if tgt_ally == null and not boss and SWING.has(type):
		_swing(dt, pd)
	elif tgt_ally == null and pd < r + P.r and atk_cd <= 0.0 and not boss:
		atk_cd = 1.0; A.hurt_player(outgoing_damage(), self)
		# the bite knocks the biter back a step, so a contact attacker doesn't sit glued to you
		var kd := maxf(0.0001, pd); _move(-(P.x - x) / kd * BITE_KNOCKBACK, -(P.y - y) / kd * BITE_KNOCKBACK)

## Baton cops and riot police telegraph their hit: a short wind-up (raised baton / shield drawn back),
## then the blow lands only if the villain is still in reach. K9s and drones keep their instant bite.
## windup s, extra reach px, lunge px/s during the wind-up.
const SWING := {"cop": [0.26, 12.0, 0.0], "riot": [0.42, 16.0, 150.0]}
const SWING_SLOW := 0.35
const COP_SWING_FOLLOW := 0.75
const COP_CLUB_REACH := 52.0
const COP_STRIKE_STEP := 16.0
## Called by EnemyView (dynamically, so the view never compiles this script ahead of the Run autoload).
func swings() -> bool: return SWING.has(type) or type=="brute"

func strike_profile() -> Dictionary:
	if type not in ["cop","brute"]: return {}
	var clip := EnemyView.Sheets.EditedArt.clip(spr, "attack")
	if clip.is_empty() or not clip.metadata.has("hit_frames"): return {}
	return clip.metadata

func _strike_follow_speed() -> float:
	var profile := strike_profile()
	if not profile.is_empty() and not profile.hit_frames.is_empty():
		var last_contact := float(profile.hit_frames[-1]) / float(profile.fps)
		if float(profile.frame_count) / float(profile.fps) - action_t <= last_contact:
			return COP_SWING_FOLLOW
	return SWING_SLOW

## One clock drives the authored combo. Each swing can connect once, provided
## the shared damage grace has expired by its contact frame.
func _strike(dt: float, pd: float, profile: Dictionary, victim = null) -> void:
	var duration := float(profile.frame_count) / float(profile.fps)
	var hits: Array = profile.hit_frames
	var radius: float = victim.r if victim != null else A.P.r
	var start_reach := r + radius + float(SWING.cop[1])
	var scale := 0.5 if shrunk_t > 0.0 else 1.0
	var reach := COP_CLUB_REACH * scale + radius
	if action_phase != "swing":
		if pd < start_reach and atk_cd <= 0.0:
			action_phase = "swing"; action_t = duration
		return
	var before := duration - action_t
	action_t = maxf(0.0, action_t - dt)
	var after := duration - action_t
	var target := Vector2(victim.x, victim.y) if victim != null else Vector2(A.P.x, A.P.y)
	# A short planted step follows the first wind-up, rather than stopping dead.
	var first_contact := maxf(float(hits[0]) / float(profile.fps),0.001)
	var progress := clampf(after / first_contact,0.0,1.0) - clampf(before / first_contact,0.0,1.0)
	var gap := target - Vector2(x,y)
	var step := minf(COP_STRIKE_STEP * scale * progress,maxf(0.0,gap.length()-(r+radius)*0.85))
	if step > 0.0:
		var from := Vector2(x,y); var direction := gap.normalized()
		_move(direction.x*step,direction.y*step)
		if A.has_method("collide_walls"): A.collide_walls(self,r,from)
	for frame in hits:
		var contact := float(frame) / float(profile.fps)
		if before + 0.000001 < contact and after + 0.000001 >= contact:
			var clear: bool = not A.has_method("in_wall") or A.nav.clear_segment(Vector2(x,y),target,0.0)
			if Vector2(x, y).distance_to(target) < reach and clear:
				if victim != null:
					A.hit(victim, _minion_damage(2.0 * dmg, 0.5) / hits.size(), {"col": Color("#d07bff")})
					hp -= victim.dmg * (1.0 if victim.boss else 0.6) / hits.size()
				elif A.hurt_player(outgoing_damage() / hits.size(), self):
					var away := (Vector2(x, y) - target).normalized()
					_move(away.x * BITE_KNOCKBACK * 0.6 / hits.size(), away.y * BITE_KNOCKBACK * 0.6 / hits.size())
	if action_t <= 0.0:
		action_phase = ""; atk_cd = 0.5 if ally else 0.75

func _swing(dt: float, pd: float) -> void:
	var profile := strike_profile()
	if not profile.is_empty():
		_strike(dt, pd, profile)
		return
	var P = A.P
	var spec: Array = SWING[type]
	var reach: float = r + P.r + spec[1]
	if action_phase == "swing":
		action_t -= dt
		if spec[2] > 0.0 and pd > r + P.r * 0.8:   # riot shield charge: step into the bash
			var kd := maxf(0.0001, pd); _move((P.x - x) / kd * spec[2] * dt, (P.y - y) / kd * spec[2] * dt)
		if action_t <= 0.0:
			action_phase = ""; atk_cd = 1.0
			if Vector2(P.x - x, P.y - y).length() < reach + 4.0:
				A.hurt_player(dmg, self)
				var kd2 := maxf(0.0001, pd); _move(-(P.x - x) / kd2 * BITE_KNOCKBACK * 0.6, -(P.y - y) / kd2 * BITE_KNOCKBACK * 0.6)
				if type == "riot": A.shake = maxf(A.shake, 3.0)
	elif pd < reach and atk_cd <= 0.0:
		action_phase = "swing"; action_t = spec[0]
		if type == "riot": A.poof(x, y + 12, Color("#a89878"), 5, 60, 3)   # boots dig in for the shield charge

## K9s gallop: speed surges and eases with each bound (same average pace).
func _gait(pd: float) -> float:
	if type == "k9":
		if _feel_rng.randf() < 0.04 and pd > 60.0: A.part(x - face * 6, y + 8, -face * 25.0, -12.0, 0.3, Color("#a89878"), 2)   # paw dust
		return 0.94 + 0.12 * sin(walk * 0.75)   # peaks stay under the chaser speed cap
	if type == "drone" and pd < 170.0 and pd > 50.0: return 1.3   # swoop in for the hit
	return 1.0

## Fire and poison spread (like Sickness): each second, a burning / poisoned cop has a S.burnSpread /
## S.poisonSpread chance (stat, can exceed 1 = several catches a second) to pass it to one cop within SPREAD_R.
## A caught fire burns 2 s at 75% of the source's dps; caught poison carries half the stacks (min 1).
## Each catch is one generation further; generation SPREAD_HOPS can't pass it on, so a crowd can't burn forever.
const BITE_KNOCKBACK := 26.0
const SPREAD_R := 70.0
const SPREAD_HOPS := 2
func _spread(dt: float, S: Dictionary) -> void:
	if ally: return
	var fire_rate: float = S.burnSpread if burn_spread < 0.0 else burn_spread
	var poison_rate: float = S.poisonSpread if poison_spread < 0.0 else poison_spread
	var fire: bool = burn_t > 0.0 and fire_rate > 0.0 and burn_gen < SPREAD_HOPS and randf() < fire_rate * dt
	var tox: bool = poison_t > 0.0 and poison_rate > 0.0 and poison_gen < SPREAD_HOPS and randf() < poison_rate * dt
	if not fire and not tox: return
	for o in A.enemies:
		if o.dead or o.ally or o == self or o.civ or _d2(o) > SPREAD_R * SPREAD_R: continue
		if fire and o.burn_t <= 0.0:
			o.burn_t = 2.0; o.burn_dps = burn_dps * 0.75; o.burn_gen = burn_gen + 1; fire = false
			o.burn_spread = burn_spread
			A.part(o.x, o.y - o.r, 0, -60, 0.5, Color("#ffb040"), 4)
		if tox and o.poison_t <= 0.0 and o.damage_taken("poison") > 0.0:
			o.poison_s = maxi(1, int(poison_s / 2.0)); o.poison_t = 4.0; o.poison_gen = poison_gen + 1; tox = false
			o.ability_poison_dps=maxf(o.ability_poison_dps,ability_poison_dps)
			o.poison_power = poison_power; o.poison_spread = poison_spread
			A.part(o.x, o.y - o.r, 0, -40, 0.6, Color("#7aff5a"), 4)
		if not fire and not tox: return

func _d2(o: Enemy) -> float: return (o.x - x) * (o.x - x) + (o.y - y) * (o.y - y)
func _move(mx: float, my: float) -> void: x += mx; y += my

func _civ_ai(dt: float) -> void:
	life += dt
	var P = A.P
	var dx: float = x - P.x; var dy: float = y - P.y; var d := maxf(0.0001, sqrt(dx * dx + dy * dy))
	var sp := spd * (0.55 if slow_t > 0.0 else 1.0) * (0.7 if sick_t > 0.0 else 1.0) * (0.6 if shrunk_t > 0.0 else 1.0)
	var vx := 0.0; var vy := 0.0; var k := 1.0
	var AW: float = A.AW; var AH: float = A.AH
	if d < 340:
		panic = true; var j := sin(A.time * 5.0 + juke) * 1.1; var nx := dx / d; var ny := dy / d
		vx = nx - ny * j; vy = ny + nx * j
		if x < 60 or x > AW - 60: vx *= 0.2
		if y < 60 or y > AH - 60: vy *= 0.2
		if randf() < dt * 0.35: A.add_num(x, y - 26, ["AAAH!", "HELP!", "EEK!", "NOOO!", "MY WALLET!"].pick_random(), Color.WHITE, false)
	else:
		panic = false; w_t -= dt
		if w_t <= 0.0: w_t = randf_range(1, 2.5); w_a = randf() * TAU
		vx = cos(w_a); vy = sin(w_a); k = 0.3
	var l := maxf(0.0001, sqrt(vx * vx + vy * vy))
	x += vx / l * sp * k * dt; y += vy / l * sp * k * dt; face = 1 if vx >= 0 else -1
	if panic: walk += dt * 6.0
	# escape at the arena edges (never inside the bank: they're locked in)
	if not bank and panic and life > 3.0 and (x < 30 or x > AW - 30 or y < 30 or y > AH - 30):
		dead = true; A.add_num(x, y - 20, "ESCAPED", Color("#99aabb"), false); A.poof(x, y, Color("#99aabb"), 6)

func _ally_ai(dt: float) -> void:
	var S: Dictionary = Run.S
	ally_t -= dt; tgt_t -= dt
	var profile := strike_profile()
	if action_phase == "swing" and profile.is_empty(): action_phase = ""
	if tgt_t <= 0.0 or tgt == null or not tgt.targetable(): tgt_t = 0.3; tgt = A.nearest_foe(x, y)
	var t := tgt
	if t != null:
		var dx := t.x - x; var dy := t.y - y; var d := maxf(0.0001, sqrt(dx * dx + dy * dy)); face = 1 if dx >= 0 else -1
		if action_phase == "swing" and not profile.is_empty():
			_strike(dt, d, profile, t)
		elif d > r+t.r:
			var waypoint = A.nav.waypoint(self,Vector2(t.x,t.y),dt) if not fly else Vector2(t.x,t.y)
			var direction = (waypoint-Vector2(x,y)).normalized()
			_move(direction.x*spd*1.25*dt,direction.y*spd*1.25*dt)
		elif atk_cd <= 0.0:
			if not profile.is_empty(): _strike(dt, d, profile, t)
			else:
				atk_cd = 0.5; A.hit(t, _minion_damage(2.0 * dmg, 0.5), {"col": Color("#d07bff")})
				hp -= t.dmg * (1.0 if t.boss else 0.6)
	elif action_phase == "swing": action_phase = ""; action_t = 0.0
	if ally_t <= 0.0 or hp <= 0.0:   # brain overload
		dead = true; A.explode(x, y, _minion_damage(10.0, 1.0), 70, Color("#d07bff"))
		var n := maxi(1, int(scrap))
		for i in n: A.pickups.append({"x": x, "y": y, "v": scrap / n, "vx": randf_range(-60, 60), "vy": randf_range(-60, 60)})

func _minion_damage(base: float, weapon_share: float) -> float:
	var stats := Run.orb_stats if orb_minion else Run.S
	var derived := Run.orb_derived if orb_minion else Run.D
	return (base + derived.dmg * weapon_share) * stats.minionMul

## Ironclad's punish window after a charge or slam lands near the villain. Far from the fight he keeps closing
## in (recovering out of range only stretches the wave); Overdrive keeps its original relentless rhythm.
const IRONCLAD_RECOVERY_RANGE := 280.0
func _ironclad_recover(rage: bool, overdrive: bool) -> void:
	if overdrive or Vector2(A.P.x - x, A.P.y - y).length() > IRONCLAD_RECOVERY_RANGE: return
	recover_t = IRONCLAD_RAGE_RECOVERY if rage else IRONCLAD_RECOVERY

func _boss_ai(dt: float, dx: float, dy: float, d: float, sp: float) -> void:
	var P = A.P
	var AW: float = A.AW; var AH: float = A.AH
	match hero:
		"witch":
			preload("res://game/witch_boss.gd").tick(self,dt,sp)
		"vex":
			preload("res://game/rival_scientist.gd").tick(self,dt,sp)
		"ironclad":   # armored bruiser: flying rush, rocket slam and proximity punch
			var rage := hp < max_hp * 0.5 or boss_stage==2
			punch_cd=maxf(0.0,punch_cd-dt)
			var overdrive := boss_stage==2
			# Overdrive keeps the old quick tells; the wave-5 fight gives slower players time to read the charge.
			charge_windup = 0.45 if overdrive else (0.6 if rage else 0.7)
			if rage: sp *= 1.18
			if recover_t > 0.0:   # winded after a charge or slam: the punish window
				recover_t = maxf(0.0, recover_t - dt); air = 0.0
				return
			if slam != null:
				gfx.airborne_move=true
				var s: Dictionary = slam; s.t -= dt; var k: float = 1.0 - maxf(0.0, s.t) / s.T
				x = s.sx + (s.x - s.sx) * k; y = s.sy + (s.y - s.sy) * k; air = sin(k * PI)
				if s.t <= 0.0:
					air = 0.0; var rr: float = s.get("radius", 115.0)
					A.collide_walls(self,r)
					s.x=x;s.y=y
					A.blast_visual(Vector2(x, y), rr, Color("#d8c8a8"), &"dust", 0.4)
					A.poof(x, y, Color("#a89878"), 26, 280, 5)
					A.shake = 12.0; Controls.rumble(0.6, 1.0, 300)
					if not Sfx.play_group("ironclad_landing"): A.snd("slam")
					if Vector2(P.x-x,P.y-y).length()<rr+P.r and A.nav.clear_segment(Vector2(x,y),Vector2(P.x,P.y),0.0):A.hurt_player(dmg*1.2)
					slam = null
					_ironclad_recover(rage, overdrive)
				return
			if punch_t>0.0:
				var before:=punch_t;punch_t=maxf(0.0,punch_t-dt)
				if before>0.3 and punch_t<=0.3:
					var delta:=Vector2(P.x-x,P.y-y)
					A.snd("punch")
					if delta.length()<=r+P.r+40.0 and (delta.length()<1.0 or delta.normalized().dot(punch_dir)>=0.5):A.hurt_player(dmg*0.9, self)
				return
			if charging<=0.0 and charge_t>=0.0 and punch_cd<=0.0 and Vector2(P.x-x,P.y-y).length()<=r+P.r+40.0:
				punch_t=0.6;punch_cd=1.0 if rage else 1.4;air=0.0
				punch_dir=Vector2(P.x-x,P.y-y).normalized()
				if punch_dir==Vector2.ZERO:punch_dir=Vector2.RIGHT
				return
			if charging > 0.0:
				charging -= dt; x += cvx * dt; y += cvy * dt
				if randf() < 0.5: A.poof(x, y + 20, Color("#888888"), 1, 30)
				if charging <= 0.0:
					_ironclad_recover(rage, overdrive)
					slam_cd = maxf(slam_cd, 1.0)   # never chain a leap straight off the end of a charge
			elif charge_t < 0.0:
				charge_t -= dt
				if charge_t < -charge_windup:
					charge_t = randf_range(1.35, 1.9) if rage else randf_range(2.0, 2.8)
					charging = 0.75 if rage else 0.65
					var direction := action_dir   # aimed when the windup began, so a sidestep during the telegraph dodges it
					var speed := sp * (3.8 if rage else 3.6)
					cvx = direction.x * speed; cvy = direction.y * speed; A.snd("charge")
			else:
				_move(dx / d * sp * dt, dy / d * sp * dt); charge_t -= dt
				if charge_t <= 0.0: charge_t = -0.001; action_dir = Vector2(P.x - x, P.y - y).normalized()
				slam_cd -= dt
				if slam_cd <= 0.0 and Vector2(P.x - x, P.y - y).length() < 450:
					slam_cd = randf_range(2.5, 3.2) if rage else randf_range(3.2, 4.0)
					var duration := 0.85 if rage else 1.0   # leap airtime: long enough to run out of the circle after seeing it
					var landing: Vector2=A.safe_landing(Vector2(P.x,P.y),r,Vector2(x,y))
					slam = {"sx": x, "sy": y, "x": landing.x, "y": landing.y, "t": duration, "T": duration, "radius":115.0 if rage else 100.0}; A.snd("leap")
		"viper":
			preload("res://game/viper_boss.gd").tick(self, dt, sp)
		"surge":   # speedster: blink + lightning volleys
			if preload("res://game/surge_fire.gd").tick(self,dt):return
			if preload("res://game/surge_fire.gd").tick_windup(self,dt):return
			blink_cd -= dt
			if blink_cd <= 0.0:
				var rage := hp < max_hp * 0.5; blink_cd = 1.5 if rage else 2.3
				var nx := 0.0; var ny := 0.0; var tr := 0
				while true:
					var a := randf() * TAU; var rr := randf_range(170, 260)
					nx = clampf(P.x + cos(a) * rr, 40, AW - 40); ny = clampf(P.y + sin(a) * rr, 40, AH - 40); tr += 1
					if not A.in_wall(nx, ny, 24) or tr >= 15: break
				A.poof(x, y, Color("#fff36b"), 14, 160)
				A.add_lightning_arc(Vector2(x, y), Vector2(nx, ny), Color("#fff36b"), 0.25)
				x = nx; y = ny; A.poof(x, y, Color("#fff36b"), 14, 160); A.snd("blink")
				# The fan no longer fires on landing: a short visible wind-up gives the player time to react.
				preload("res://game/surge_fire.gd").telegraph(self, rage)
			else:
				var want := 1.0 if d > 230 else (-1.0 if d < 170 else 0.0)
				_move((dx / d * want - dy / d * 0.8) * sp * dt, (dy / d * want + dx / d * 0.8) * sp * dt)
			if randf() < dt * 6.0: A.part(x + randf_range(-14, 14), y + randf_range(-30, 10), 0, 0, 0.1, Color("#fff36b"), 2)
		"glacia":   # ice: shard fans + frost nova
			var want := 1.0 if d > 270 else (-1.0 if d < 200 else 0.0)
			_move((dx / d * want - dy / d * 0.5) * sp * dt, (dy / d * want + dx / d * 0.5) * sp * dt)
			shard_cd -= dt
			if shard_cd <= 0.0:
				shard_cd = 1.1 if hp < max_hp * 0.5 else 1.6; var a0 := atan2(dy, dx)
				for i in range(-2, 3):
					var a := a0 + i * 0.16
					A.ebul.append({"x": x, "y": y - 10, "vx": cos(a) * 240, "vy": sin(a) * 240, "r": 5.0, "dmg": dmg * 0.5, "t": 3.0, "col": Color("#9ef0ff"), "slow": true})
				A.snd("shard")
			nova_cd -= dt
			if nova_cd <= 0.0:
				nova_cd = 6.0; A.novas.append({"x": x, "y": y, "r": 10.0, "max": 360.0, "dmg": dmg * 0.7, "hit": false}); A.snd("nova")
			if randf() < dt * 5.0: A.part(x + randf_range(-20, 20), y - 30, randf_range(-10, 10), 30, 0.8, Color("#e8ffff"), 2)
		"paragon":   # flying powerhouse: eye lasers, dives, backup
			if laser != null:
				var L: Dictionary = laser; L.t -= dt
				if L.phase == "aim":
					L.a = atan2(P.y - (y - 34), P.x - x)
					if L.t <= 0.0:
						L.phase = "fire"; L.t = 0.9; L.dir = -1.0 if randf() < 0.5 else 1.0; A.snd("eyelaser"); Controls.rumble(0.4, 0.6, 800)
				else:
					L.a += L.dir * 0.7 * dt
					var ca := cos(L.a); var sa := sin(L.a); var px: float = P.x - x; var py: float = P.y - (y - 34)
					var proj := px * ca + py * sa; var perp := absf(px * sa - py * ca)
					if proj > 0 and proj < A.ray_len(x, y - 34, ca, sa, 760) and perp < 16: A.hurt_player(dmg * 0.7)
					if L.t <= 0.0: laser = null
				return
			if charging > 0.0: charging -= dt; x += cvx * dt; y += cvy * dt
			else:
				var f := 1.0 if d > 160 else 0.2
				_move(dx / d * sp * f * dt, dy / d * sp * f * dt)
				laser_cd -= dt
				if laser_cd <= 0.0: laser_cd = randf_range(4, 6); laser = {"phase": "aim", "t": 0.9, "a": 0.0, "dir": 1.0}
				dive_cd -= dt
				if dive_cd <= 0.0:
					dive_cd = randf_range(5, 7); charging = 0.7; var s3 := sp * 5.0; cvx = dx / d * s3; cvy = dy / d * s3; A.snd("charge")
				summon_cd -= dt
				if summon_cd <= 0.0:
					summon_cd = 7.0
					for i in 4:
						var spawn: Vector2 = A._spread_enemy_spawn(float(Run.ET.swat.r))
						if spawn.is_finite(): A.markers.append({"x":spawn.x,"y":spawn.y,"t":0.9,"type":"swat"})
	if Vector2(P.x - x, P.y - y).length() < r + P.r and atk_cd <= 0.0 and air <= 0.0:
		atk_cd = 1.0; A.hurt_player(dmg, self)
		if hero == "surge": P.zap_t = 0.6

# =============== DRAW ===============
## Rendering only: sprite selection, FX and corpses live in res://enemies/enemy_view.gd.
var gfx := {}

func _ready() -> void:
	if psychic != null: psychic.attach(self)
	EnemyView.attach(self)

func sync() -> void:
	position = Vector2(roundf(x), roundf(y))
	if psychic != null: psychic.sync_visual()
	EnemyView.update(self)
	queue_redraw()

func _draw() -> void:
	EnemyView.draw(self)

func _exit_tree() -> void:
	if psychic != null: psychic.dispose(self)
	if dead: EnemyView.leave_corpse(self)
