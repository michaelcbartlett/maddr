extends Node2D
class_name Arena
## One wave of play in the single Brotato-sized arena (levels/arena_level.gd), re-themed each wave.
## Port of index.html startWave/update/fireGun/hit/kill/... with Godot lights on top.
## Emits cleared() after the wave-clear vacuum, died() when the villain is busted.

signal cleared
signal died

var character_studio := false
## Playtest of the opening waves: the real wave, loot, health and shop rules on the rainy street, cops only.
var studio_waves := false
## Current-style arena progression; roster expands as replacement sprites are approved.
var arena_run := false
var ironclad_title_t:=0.0
var surge_title_t:=0.0
var mirage_title_t := 0.0
var _arena_detective_spawned := false
var _arena_dog_spawned := false
var _arena_swat_spawned := false
var roster_spawned: Dictionary={}
const Roster=preload("res://game/arena_roster.gd")
var _wave_pattern: Dictionary = Roster.PATTERNS[0]
var _wave_spawn_rng := RandomNumberGenerator.new()
var _wave_position_rng := RandomNumberGenerator.new()
var _cadence_step := 0
const ARENA_DETECTIVE_WAVE := 4
const ARENA_DOG_WAVE := 2
const ARENA_SWAT_WAVE := 3
## Enable only after the new dog art, animations and normals have passed review/import.
var arena_dog_ready := bool(ProjectSettings.get_setting("art/attack_dog_ready",false))
var arena_female_cop_ready := bool(ProjectSettings.get_setting("art/female_cop_ready",false))
## Claymation rollout switch (art/clay_ready, or --clay for a playtest): enemies with a clay set spawn in clay.
## Same type, stats and AI; only the sprite changes. CLAY_VARIANTS lists the finished sets.
const CLAY_VARIANTS := {"cop":"cop_clay","det":"det_clay"}
var arena_clay_ready := bool(ProjectSettings.get_setting("art/clay_ready",false)) or OS.get_cmdline_user_args().has("--clay")
var arena_swat_ready := bool(ProjectSettings.get_setting("art/swat_shield_ready",false))
var _cop_variant_rng:=RandomNumberGenerator.new()
const OpeningMission = preload("res://levels/opening_mission.gd")
var opening_mission: OpeningMission
var campaign_entry := false
const WORLD_WAVES := 5
func sandbox() -> bool: return character_studio and not studio_waves
var studio_outdoors := true
var water_reflections: Node2D

## World size of the current wave's level (the arena, or the longer train heist); set by _setup_level.
var AW: int = Levels.AW
var AH: int = Levels.AH
const VIEW_H := 540.0        # world units visible vertically (index.html shows about 880x580 at its min zoom)
const BlasterFx = preload("res://fx/blaster_fx.gd")
const MAX_LIGHTNING_ARCS := 48
const BOOM_LIFETIME := 0.3
const ShotGeometry = preload("res://game/shot_geometry.gd")
const MeleeMotion = preload("res://game/melee_motion.gd")
const OFF_HAND = -1
const UNBOUND_SHOT = -2
const ArenaLevel = preload("res://levels/arena_level.gd")
const TrainHeist = preload("res://game/train_heist.gd")
var heist = TrainHeist.new()    # train heist wave: goal, progress and boarding spawns
const SiteHeist = preload("res://game/site_heist.gd")
const IsotopeTransition = preload("res://levels/isotope_transition.gd")
var site_heist := SiteHeist.new()
const BankVault = preload("res://game/bank_vault.gd")
var bank_vault = BankVault.new()   # bank lobby robbery: a customer's vault key opens the vault
const WallIndex = preload("res://levels/wall_index.gd")
const BeamView = preload("res://fx/laser_beam.gd")
const Grapple = preload("res://game/grapple.gd")
const PhaseDash = preload("res://game/phase_dash.gd")
const EnergyStroke=preload("res://fx/energy_stroke.gd")
const Shove = preload("res://game/shove.gd")
const Guard = preload("res://game/guard.gd")
const Reflect = preload("res://game/reflect.gd")
const Consumables = preload("res://game/consumables.gd")
const Viper = preload("res://game/viper_boss.gd")
const BossAbilities = preload("res://game/boss_abilities.gd")
var boss_move: Dictionary = {}
var dash = PhaseDash.new()   # B / Shift phase dash and sprint
var shove = Shove.new()      # LT / right mouse palm shove while the off hand is empty
var guard = Guard.new()      # Guard Bracer ability on X/Y: a brief window that blocks damage and shots
var weapon_fire = preload("res://game/weapon_fire.gd").new()
var microwave = preload("res://game/microwave.gd").new()
var beam_audio = preload("res://fx/sustained_beam_audio.gd").new()
var action_cooldown := 0.0

const SceneryDamage = preload("res://game/scenery_damage.gd")

class PlayerState:
	var x := 800.0
	var y := 550.0
	var r := 11.0
	var hp := 30.0
	var inv := 0.0
	var aim := 0.0
	var moving := false
	var move_velocity := Vector2.ZERO
	var walk := 0.0
	var idle_t := 0.0
	var recoil := 0.0
	var flash_t := 0.0
	var firing_t := 0.0
	var zap_t := 0.0
	var flinch_t := 0.0
	var cackle_t := 0.0
	var burn_t := 0.0         # set by ignite_player()
	var burn_dps := 0.0
	var poison_t:=0.0
	var poison_dps:=0.0
	var poison_tick:=0.0
	var burn_tick := 0.0
	var burn_age := 0.0
	var slow_t := 0.0
	var recoil2 := 0.0
	var flash_t2 := 0.0
	var off_cd := 0.4
	var firing2_t := 0.0
	var boss_spawned := false
	var melee_cd := 0.0
	var melee_t := 0.0
	var melee_aim := 0.0
	var melee_hit := false
	var melee_swing := 0.26   # duration of the current swing (weapon specific)
	var melee_arc := 0.0      # angular sweep of the current swing, for the pose
	var primary_swinging := false
	var helmet_cd := 0.4
	var disguise_t := 0.0
	var size_t := 0.0
	var size_scale := 1.0
	var size_effect := ""

var P := PlayerState.new()
var state := "done"           # play | clear | done | over
var teleport_arrival: Node2D
var time := 0.0
var wave_t := 0.0
var wave_dur := 60.0
var spawn_t := 0.8
var fire_trails: Array = []
var witch_effects: Array=[]
var crate_t := 10.0
var clear_t := 0.0
var civ_t := 4.0
var banner_t := 0.0
var banner_txt := ""
var shake := 0.0
var orb_a := 0.0
var moon_t := 3.0
var mine_t := 0.0
var heal_budget := 0.0
var gun_cd: Array = []
var beam_tick: Array = []
var gun_flashes: Array = []
var blaster_fx = BlasterFx.new()
var juice = preload("res://fx/juice.gd").new()   # camera feel, hit-stop, impact flashes (render only)
var _main_trigger_held := false
const CAPACITOR_TIME := 1.5
const CAPACITOR_BONUS := 1.5
var laser_charge: Dictionary = {}   # independent charge for each gun; releasing its trigger charges it
const RHYTHM_BEAT := 0.75
const RHYTHM_WINDOW := 0.10
var rhythm_clock: Dictionary = {}
var _charge_held: Dictionary = {}
var _capacitor_mode := ""
var grapple = Grapple.new()   # Shock Grapple state (main gun with "hook" ammo)
const OrbArm = preload("res://game/orb_arm.gd")
var orb_arm := OrbArm.new()
var consumables = Consumables.new()
var disguise_view: Node2D
var boss: Enemy = null
var level := "street"       # current theme id (cosmetic only)
var _wall_index = WallIndex.new()
var walls: Array = []:
	set(value):
		walls = value
		_wall_index.rebuild(value)
var arena_level             # ArenaLevel: floor, props, lamps, navigation
var nav                     # navigation shared with enemies (A.nav.waypoint)
var siren_t := 0.0          # wave-intro siren flash

var enemies: Array[Enemy] = []
var beams: Array = []
var arcs: Array = []
var projs: Array = []
var ebul: Array = []
var pickups: Array = []
var _pickup_run_serial := -1
var parts: Array = []
var nums: Array = []
var markers: Array = []
var crates: Array = []
var strikes: Array = []
var booms: Array = []
var mines: Array = []
var novas: Array = []
var utility_fields: Array = []
var _primary_blade_previous: Dictionary = {}
var _primary_hit_cooldowns: Dictionary = {}
var _primary_swing_sound_cd := 0.0
var _secondary_blade_previous: Dictionary = {}
var _secondary_swing_hits: Dictionary = {}

# nodes
var bg: Sprite2D
var ground: Node2D
var mission_ground: Node2D
var actors: Node2D
var villain: VillainView
var fx_layer: CanvasLayer
var fx_add: Node2D
var ambient_fx: ArenaAmbient
var decals: Array = []      # scorch marks left by explosions ({x, y, r, t})
var fx_top: Node2D
var beam_layer: Node2D
var blast_fx = preload("res://fx/blast_fx.gd").new()
var _beam_views: Array[Node2D] = []
var lights: LightPool
var ambient: CanvasModulate
var gore: Node2D   # fx/gore.gd
var cam: Camera2D
var font: Font

func _ready() -> void:
	_cop_variant_rng.randomize()
	if not character_studio: EnemyArt.build()
	font = UiKit.mono()
	ambient = CanvasModulate.new(); add_child(ambient)
	bg = Sprite2D.new(); bg.centered = false; add_child(bg)
	arena_level = ArenaLevel.new(); add_child(arena_level); nav = arena_level.navigation
	# Mission floors must sit below gore, while pickups and ground effects stay above it.
	mission_ground = Node2D.new(); mission_ground.name = "MissionFloor"
	mission_ground.draw.connect(_draw_mission_ground.bind(mission_ground)); add_child(mission_ground)
	gore = preload("res://fx/gore.gd").new(); gore.setup(self); add_child(gore)
	ground = Node2D.new(); ground.draw.connect(_draw_ground.bind(ground)); add_child(ground)
	actors = Node2D.new(); actors.y_sort_enabled = true; add_child(actors)
	water_reflections=preload("res://fx/water_reflections.gd").new(); water_reflections.z_index=-5; add_child(water_reflections)
	villain = VillainView.new(); actors.add_child(villain)
	villain.add_child(orb_arm); orb_arm.hide()
	disguise_view=preload("res://game/disguise_view.gd").new();actors.add_child(disguise_view)
	arena_level.prop_parent = actors
	add_child(gore.air)
	lights = LightPool.new(); add_child(lights)
	# emissive FX: its own canvas layer (follows the camera) so the CanvasModulate darkness doesn't dim it
	fx_layer = CanvasLayer.new(); fx_layer.follow_viewport_enabled = true; fx_layer.layer = 1; add_child(fx_layer)
	ambient_fx = ArenaAmbient.new(); fx_layer.add_child(ambient_fx)
	fx_layer.add_child(blast_fx)
	fx_add = Node2D.new(); var m := CanvasItemMaterial.new(); m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD; fx_add.material = m
	fx_add.draw.connect(_draw_fx_add.bind(fx_add)); fx_layer.add_child(fx_add)
	beam_layer = Node2D.new(); fx_layer.add_child(beam_layer)
	fx_top = Node2D.new(); fx_top.draw.connect(_draw_fx_top.bind(fx_top)); fx_layer.add_child(fx_top)
	cam = Camera2D.new(); cam.limit_left = 0; cam.limit_top = 0; cam.limit_right = AW; cam.limit_bottom = AH
	add_child(cam)

func _apply_zoom() -> void:
	var vs := get_viewport_rect().size
	var z := vs.y / VIEW_H
	cam.zoom = Vector2(z, z)

# =============== FLOW ===============
func start_wave() -> void:
	_arena_detective_spawned=false
	_arena_dog_spawned=false
	ironclad_title_t=0.0
	surge_title_t=0.0
	mirage_title_t = 0.0
	_arena_swat_spawned=false
	roster_spawned.clear()
	if arena_run:
		_wave_spawn_rng.seed = Run.wave_seed("reinforcements")
		_wave_position_rng.seed = Run.wave_seed("approach")
		_wave_pattern = Roster.PATTERNS[_wave_spawn_rng.randi_range(0, Roster.PATTERNS.size() - 1)]
		_cadence_step = _wave_spawn_rng.randi_range(0, _wave_pattern.cadence.size() - 1)
	if teleport_arrival!=null:teleport_arrival.reset(self)
	juice.reset()
	Run.begin_wave_luck()
	Run.recompute()
	# Uncollected blueprints survive wave changes, but never carry into a different run.
	var carried := pickups.filter(func(p): return p.has("blueprint") and _pickup_run_serial == Run.run_serial)
	if sandbox(): carried.clear()
	if character_studio and not Run.is_test_process():
		for kind in _studio_wait: EnemyArt.sheet(kind)   # load their art before the first one appears
		if arena_female_cop_ready:EnemyArt.sheet("cop_female")
		if arena_clay_ready:
			for kind in CLAY_VARIANTS.values():EnemyArt.sheet(kind)
		if not arena_run and arena_dog_ready:EnemyArt.sheet("dog")
		if not arena_run and arena_swat_ready:EnemyArt.sheet("swat_shield")
		if arena_run:
			for kind in wave_sprite_kinds(Run.wave): EnemyArt.sheet(kind)
			var spec=boss_spec()
			if spec!=null:EnemyArt.sheet("hero_"+spec.id)
	_pickup_run_serial = Run.run_serial
	var D := Run.D; var S := Run.S
	P = PlayerState.new(); P.x = Levels.SPAWN.x; P.y = Levels.SPAWN.y; P.hp = D.maxHp
	consumables.reset(); boss_move = {}; action_cooldown = 0.0; dash.reset(); shove.reset(); guard.reset()
	for e in enemies: e.gfx.skip_corpse = true; e.queue_free()
	for child in actors.get_children():
		if child.is_in_group("enemy_corpses"): child.queue_free()
	enemies.clear(); beams.clear(); arcs.clear(); projs.clear(); ebul.clear(); pickups.clear(); parts.clear(); nums.clear()
	markers.clear(); crates.clear(); strikes.clear(); booms.clear(); mines.clear(); novas.clear(); utility_fields.clear(); beam_tick = []
	fire_trails.clear()
	witch_effects.clear();P.poison_t=0.0;P.poison_dps=0.0;P.poison_tick=0.0
	blaster_fx.clear(); gun_cd = []; gun_flashes = []; _main_trigger_held = false; grapple.reset(); microwave.reset()
	beam_audio.reset()
	orb_arm.reset()
	weapon_fire.reset()
	laser_charge.clear()
	rhythm_clock.clear();_charge_held.clear();_capacitor_mode=""
	_primary_blade_previous = {}; _primary_hit_cooldowns.clear()
	_primary_swing_sound_cd = 0.0
	_secondary_blade_previous = {}; _secondary_swing_hits.clear()
	for i in (S.guns as Array).size(): gun_cd.append(0.3 + i * 0.13); beam_tick.append(0.0); gun_flashes.append(0.0)
	boss = null; wave_dur = Run.wave_len(Run.wave, not arena_run); wave_t = wave_dur; spawn_t = 0.8; crate_t = randf_range(8, 14); moon_t = 3.0; mine_t = 0.0
	if arena_run and boss_spec()!=null:
		wave_dur*=float(boss_spec().get("time_multiplier",1.0));wave_t=wave_dur
	civ_t = randf_range(3, 6); heal_budget = 0.0
	_setup_level()
	P.x = arena_level.spawn.x; P.y = arena_level.spawn.y
	for p in carried:
		var nearby: Vector2 = arena_level.spawn + Vector2(90 + pickups.size() * 30, 40)
		drop_blueprint(_blueprint_key(p), safe_landing(nearby, 12.0, arena_level.spawn))
	heist.reset(self)
	bank_vault.reset(self)
	_place_civilians()
	var final_wave := int(Run.RULES.finale.to)
	site_heist.reset(self, Run.wave == (final_wave - 1 if level == "isotope_lab" else final_wave))
	if site_heist.in_progress():
		wave_dur = maxf(wave_dur, SiteHeist.MIN_DURATION)
		wave_t = wave_dur
	if opening_mission:
		wave_dur = 0; wave_t = 0; banner_txt = "MERCANTILE DISTRICT"; banner_t = 2; siren_t = 1
	elif sandbox():
		wave_dur = 0.0; wave_t = 0.0; banner_txt = ""; banner_t = 0.0; siren_t = 0.0
	else:
		var B = boss_spec() if not studio_waves or arena_run else null
		banner_txt = "WAVE %d · %s" % [Run.wave, arena_level.theme.name]
		if B != null: banner_txt += " · %s INCOMING" % B.name
		banner_t = 2.4; siren_t = 1.2; Sfx.play("siren")
	state = "play"
	_apply_zoom()
	cam.position = Vector2(P.x, P.y); cam.reset_smoothing()
	villain.set_items()
	villain.prepare_for_play()
	_sync_villain()
	_primary_blade_previous = villain.rig.melee_sample(true)

func begin_arrival() -> void:
	if teleport_arrival==null:
		teleport_arrival=preload("res://fx/teleport_arrival.gd").new();add_child(teleport_arrival)
	teleport_arrival.begin(self)

func _setup_level() -> void:
	level = ("rainy_street" if studio_outdoors else "blank") if character_studio else Run.theme_for_wave(Run.wave)
	cam.limit_left = 0
	cam.limit_top = 0
	opening_mission = OpeningMission.new() if campaign_entry and studio_waves and studio_outdoors and Run.wave == 1 else null
	var bank_chapter: bool=character_studio and studio_outdoors and arena_run and arena_level.BankHall.active(Run.wave)
	var finale_chapter: bool=character_studio and studio_outdoors and arena_run and Run.is_finale_wave(Run.wave)
	if bank_chapter:level="bank_hall";arena_level.build_bank_hall(Run.wave_seed("bank furniture"), Run.wave)
	elif finale_chapter:
		match Run.finale_theme():
			"isotope_lab":
				_build_isotope_chapter()
			"prison":
				level = "prison"
				arena_level.build_prison()
			"rooftop", "police", "spyhq":
				level = Run.finale_theme()
				var site := SiteHeist.FinaleSite.new(level, Run.finale_name(), Run.site_layout_seed)
				arena_level.build_objective_site(site)
				# The locked room opens up before the objective wave, so there is more floor to survive on.
				if Run.wave != int(Run.RULES.finale.to): site.open_gate(arena_level)
			_:
				level = "finale"
				arena_level.build_finale(Run.finale_theme(), Run.finale_name(), Run.wave, Run.wave_seed("finale cover"))
	elif character_studio and studio_outdoors:
		var parking := Run.wave_seed("street parking") if arena_run else -1
		var districts := Run.wave_seed("city districts", 0) if arena_run else -1
		var look := {}
		if arena_run and Run.wave >= 1 and Run.wave <= 15:
			look = arena_level.RainyStreet.wave_look(Run.wave, Run.wave_seed("street weather"))
		arena_level.build_rainy_street(opening_mission != null, Run.wave, parking, districts, look)
	elif character_studio: arena_level.build_blank()
	else: arena_level.build(level,Run.wave)
	bg.visible = false
	ambient.color = arena_level.theme.ambient
	if character_studio and not bank_chapter and not finale_chapter and not arena_level.theme.has("rain"):
		ambient.color = arena_level.STUDIO_TIMES[studio_time]
	if arena_level.finale_scenery != null:
		ambient.color = arena_level.finale_scenery.ambient
	elif level == "finale" and not arena_level.finale_outdoor():
		ambient.color = ambient.color.lerp(Color(0.88,0.87,0.83),0.55)
	ambient_fx.visible = not character_studio or studio_outdoors
	if ambient_fx.visible: ambient_fx.reset(self, arena_level)
	decals.clear(); gore.reset()
	walls = arena_level.walls
	AW = int(arena_level.size.x); AH = int(arena_level.size.y)
	cam.limit_right = AW; cam.limit_bottom = AH
	if opening_mission:
		cam.limit_top = 795; cam.limit_bottom = 1335
	ground.queue_redraw()

func _build_isotope_chapter() -> void:
	var final_wave := int(Run.RULES.finale.to)
	# Wave 20 (Sandra Sinclair's fight) happens back in the lab, with the isotope already taken on wave 19.
	if Run.wave == int(Run.RULES.finale.from):
		var transition := IsotopeTransition.new(Run.wave == final_wave)
		level = transition.site_id
		arena_level.build_objective_site(transition)
		return
	level = "isotope_lab"
	var lab := SiteHeist.Lab.new()
	lab.layout_seed = Run.site_layout_seed
	arena_level.build_objective_site(lab)
	if Run.wave < final_wave - 1 or Run.wave == final_wave:
		lab.open_containment(arena_level)
		lab.take_isotope()

## Kit abilities run in consumables.gd; boss blueprint moves run in BossAbilities.
func use_ability_slot(slot: String) -> bool:
	var id := Run.ability_slot(slot)
	if id == "": return false
	if id=="reload":
		var main: bool = weapon_fire.reload(self)
		return orb_arm.reload(self) or main
	if id=="guard":return guard.use(self)
	if Run.ABILITY_COOLDOWNS.has(id): return consumables.use_ability(self, id)
	return BossAbilities.start_action(self, id)

func ability_cooldown(id: String) -> float:
	if id=="reload":return maxf(weapon_fire.reload_left, orb_arm.reload_left)
	if id=="guard":return guard.cd
	return consumables.cooldown(id)

## Full length of an ability's cooldown, for the HUD gauge.
func ability_cooldown_max(id: String) -> float:
	if id == "reload":
		var main: float = Run.REVOLVER_RELOAD_SECONDS * Run.ability_recharge_scale(id) if Run.main_revolver() else 0.0
		return maxf(main, orb_arm.reload_duration() if orb_arm.revolver() else 0.0)
	return _base_ability_cooldown(id) * Run.ability_recharge_scale(id)

func _base_ability_cooldown(id: String) -> float:
	match id:
		"guard": return guard.cooldown_seconds()
		"teleport": return consumables.TELEPORT_COOLDOWN
		"zigzag": return 7.0
		"iron_slam": return 10.0
		"iron_charge": return Run.MODULE_COOLDOWNS.iron_charge
	return float(Run.ABILITY_COOLDOWNS.get(id, 1.0))

## Both initial loading and shop transitions need every eligible appearance.
## Spawn limits still reflect the outgoing wave here and must not exclude art.
func wave_sprite_kinds(wave: int) -> Array:
	var kinds := []
	for row in Roster.ENTRIES:
		if row[0] == "k9" and not arena_dog_ready: continue
		if row[0] == "swat_shield" and not arena_swat_ready: continue
		if wave >= int(row[1]) and EnemyArt.Sheets.EditedArt.has(row[3], "idle"):
			kinds.append(row[3])
	for pair in [["brute", "brute_female"], ["medic", "medic_female"]]:
		if kinds.has(pair[0]) and EnemyArt.Sheets.EditedArt.has(pair[1], "idle"):
			kinds.append(pair[1])
	if civilian_cap(wave) > 0:
		for kind in EnemyArt.CIVPALS: kinds.append("civ_" + kind)
	return kinds

## Bystanders share the campaign's street and bank. Finale sites are closed to the public.
func civilian_cap(wave: int) -> int:
	var rules: Dictionary = Run.RULES.civilians
	if arena_level.BankHall.active(wave): return int(rules.bank)
	return int(rules.street) if wave < int(Run.RULES.finale.from) else 0

## Bank customers are already queuing when the villain arrives; the street has a few pedestrians.
func _place_civilians() -> void:
	if not arena_run or opening_mission or sandbox(): return
	civ_t = randf_range(5, 9)
	for i in civilian_cap(Run.wave): _spawn_civilian(420.0)

func _spawn_civilian(clearance: float) -> Enemy:
	var at := _outside_spawn(clearance)
	if level == "bank_hall":
		for attempt in 20:   # customers come in through the lobby, not behind the teller line
			if at.y > 900.0: break
			at = _outside_spawn(clearance)
	var e := make_enemy("civ", at.x, at.y)
	if e != null: e.bank = level == "bank_hall"   # the lobby doors lock once the villain walks in
	return e

func _update_civilians(dt: float) -> void:
	civ_t -= dt
	if civ_t > 0.0: return
	civ_t = randf_range(float(Run.RULES.civilians.every[0]), float(Run.RULES.civilians.every[1]))
	if enemies.filter(func(e): return e.civ and not e.dead).size() < civilian_cap(Run.wave): _spawn_civilian(520.0)

func make_enemy(type: String, x: float, y: float) -> Enemy:
	if sandbox() and not _studio_allow: return null
	var e := Enemy.new(); e.setup(self, type, x, y)
	# Appearance only: both officers keep the base cop's class, stats and AI.
	if type=="cop" and character_studio and arena_female_cop_ready and _cop_variant_rng.randf()<0.5:e.spr="cop_female"
	if type=="brute" and EnemyArt.Sheets.EditedArt.has("brute_female","idle") and _cop_variant_rng.randf()<0.5:e.spr="brute_female"
	if type=="medic" and EnemyArt.Sheets.EditedArt.has("medic_female","idle") and _cop_variant_rng.randf()<0.5:e.spr="medic_female"
	if arena_clay_ready and CLAY_VARIANTS.has(e.spr) and EnemyArt.Sheets.EditedArt.has(CLAY_VARIANTS[e.spr],"idle"):e.spr=CLAY_VARIANTS[e.spr]
	enemies.append(e); actors.add_child(e)
	if e.boss and e.hero=="ironclad" and not Run.is_test_process():preload("res://game/ironclad_arrival.gd").begin(e)
	if e.boss and e.hero=="surge" and not Run.is_test_process():preload("res://game/surge_arrival.gd").begin(e)
	if e.boss and e.hero == "psychic": mirage_title_t = 1.6
	if e.boss and e.hero=="witch":poof(e.x,e.y,Color("#bd64df"),40,160,7);e.arrival_t=0.6
	return e

func boss_spec() -> Variant:
	return Roster.boss_for(Run.wave,int(Run.difficulty)) if arena_run else Run.boss_for(Run.wave)

func required_boss_pending() -> bool:
	if not arena_run: return false
	var spec: Variant = boss_spec()
	return spec != null and bool(spec.get("hold", false)) and (not P.boss_spawned or
		markers.any(func(m): return m.type == "boss") or enemies.any(func(e): return e.boss and not e.dead))

func end_wave() -> void:
	if sandbox(): return
	microwave.reset()
	beam_audio.reset()
	# Unused Teleport Pads (B action) vanish with this wave's arena; the action cooldown only starts on a trip.
	consumables.pads.clear(); consumables.pads_armed = false
	P.burn_t = 0.0; P.burn_dps = 0.0; P.flinch_t = 0.0; P.cackle_t = 1.6; P.moving = false
	state = "clear"; clear_t = 1.6; banner_txt = "WAVE CLEARED!"; banner_t = 1.6
	if Run.wave == 10 and Run.unlocks.fresh.has("ammo:microwave"):
		banner_txt = "MICROWAVE GUN UNLOCKED AT THE BENCH"
	for e in enemies:
		if e.dead: continue
		e.dead = true
		if e.type == "k9": e.begin_retreat(Vector2(e.x - P.x, e.y - P.y))
		else: poof(e.x, e.y, Color("#88aabb"), 10)
	ebul.clear(); markers.clear(); projs.clear(); mines.clear(); novas.clear(); boss = null; grapple.reset(); boss_move = {}; dash.reset(); shove.reset(); guard.reset()
	orb_arm.reset()
	Sfx.play("clear1"); get_tree().create_timer(0.11).timeout.connect(Sfx.play.bind("clear2"))
	_seize_leftovers()

## Whatever loot is still lying around when the wave ends only pays Run.leftover_rate(): the rest is "seized as
## evidence". Values are scaled down here, so the end-of-wave vacuum and the timeout payout both pay the reduced amount.
func _seize_leftovers() -> void:
	var rate := Run.leftover_rate()
	if rate >= 1.0: return
	var seized := 0.0
	for p in pickups:
		if p.has("blueprint") or p.v <= 0.0: continue
		seized += Run.scrap_value(p.v * (1.0 - rate)); p.v *= rate
	for c in crates:
		seized += Run.scrap_value(c.v * (1.0 - rate)); c.v *= rate
	if seized >= 1.0: add_num(P.x, P.y - 70, "EVIDENCE SEIZED -%d" % roundi(seized), Color("#ff7a5a"), true)

func is_playing() -> bool: return state in ["play","clear"]

# =============== HELPERS ===============
func snd(n: String) -> void: Sfx.play(n)

func snd_prop_break(material: String) -> void:
	if not Sfx.play_group("glass_break" if material == "glass" else "prop_break"): snd("break")

func add_num(x: float, y: float, v, col: Color, big: bool) -> void:
	if nums.size() > 90: nums.pop_front()
	nums.append({"x": x + randf_range(-6, 6), "y": y, "t": 0.7, "life": 0.7, "txt": str(v), "col": col, "big": big, "vx": randf_range(-38.0, 38.0), "vy": -120.0 if big else -95.0})

func part(x: float, y: float, vx: float, vy: float, t: float, col: Color, s: float) -> void:
	parts.append({"x": x, "y": y, "vx": vx, "vy": vy, "t": t, "m": t, "col": col, "s": s})

func poof(x: float, y: float, col: Color, n := 8, sp := 120.0, sz := 4.0) -> void:
	for i in n:
		var a := randf() * TAU; var s := randf_range(sp * 0.3, sp)
		parts.append({"x": x, "y": y, "vx": cos(a) * s, "vy": sin(a) * s, "t": randf_range(0.3, 0.7), "m": 0.7, "col": col, "s": sz})
	if parts.size() > 900: parts = parts.slice(parts.size() - 900)

func gain_scrap(v: float) -> int: return Run.gain_scrap(v)

const FLINCH := 0.16
const BURN_TICK := 0.5
const BURN_POSE := 0.45        # the full panic pose; after this he fights on with flames on him

## Sets him alight. Nothing calls this yet: it is for a fire-wielding enemy. A dash puts it out.
func ignite_player(seconds := 3.0, dps := 4.0) -> void:
	if dash.safe() or state != "play": return
	if P.burn_t <= 0.0: P.burn_age = 0.0; P.burn_tick = BURN_TICK
	P.burn_t = maxf(P.burn_t,seconds); P.burn_dps = maxf(P.burn_dps,dps); P.cackle_t = 0.0

func _update_reactions(dt: float) -> void:
	P.flinch_t = maxf(0.0,P.flinch_t-dt)
	P.cackle_t = maxf(0.0,P.cackle_t-dt)
	if P.moving or P.firing_t > 0.0 or dash.active(): P.cackle_t = 0.0
	if P.burn_t <= 0.0: return
	if dash.active(): P.burn_t = 0.0; P.burn_dps = 0.0; poof(P.x,P.y-12.0,Color("#b8b8c0"),10,90,3.0); return
	P.burn_t -= dt; P.burn_age += dt; P.burn_tick -= dt
	if randf() < dt*26.0: part(P.x+randf_range(-10,10),P.y-randf_range(0,34),randf_range(-8,8),-randf_range(30,60),0.35,[Color("#ff7a2a"),Color("#ffc84a"),Color("#ff4a1a")].pick_random(),3.0)
	if P.burn_tick <= 0.0:
		P.burn_tick += BURN_TICK
		if not sandbox():
			# Burn damage ignores the hit grace and never grants one.
			var d := maxi(1,roundi(P.burn_dps*BURN_TICK)); P.hp -= d
			add_num(P.x,P.y-24,"-"+str(d),Color("#ff8a30"),false)
			if P.hp <= 0: P.hp = 0; state = "over"; died.emit()
	if P.burn_t <= 0.0: P.burn_t = 0.0; P.burn_dps = 0.0

func _reaction() -> Array:
	if P.flinch_t > 0.0: return ["hurt",FLINCH-P.flinch_t]
	if P.burn_t > 0.0 and P.burn_age < BURN_POSE: return ["burn",P.burn_age]
	if P.cackle_t > 0.0: return ["cackle",time]
	return ["",0.0]

var studio_time := 0
var _studio_allow := false
var studio_force := false             # tests switch sparring on
var studio_sparring := true          # 8 switches between waves and free practice
var _studio_wait := {"cop":1.0}

## Free practice: one cop, back a few seconds after he falls.
func _update_sparring(dt: float) -> void:
	if not studio_sparring or (Run.is_test_process() and not studio_force): return
	for kind in _studio_wait:
		if enemies.any(func(e): return e.type == kind and not e.dead): continue
		_studio_wait[kind] -= dt
		if _studio_wait[kind] <= 0.0: _studio_wait[kind] = 3.0; studio_target(kind,0.0,360.0)

## Practice targets for free practice: 6 cop, 7 detective. He takes no damage there.
func studio_target(kind: String, health := 0.0, distance := 150.0) -> void:
	var at := Vector2(P.x,P.y); var facing := P.aim
	for i in 24:
		# Straight ahead first, then further round until there is room.
		var spot := Vector2(P.x,P.y)+Vector2.from_angle(facing+(i/2)*0.26*(1 if i%2 == 0 else -1))*distance
		if spot.x<70 or spot.y<70 or spot.x>AW-70 or spot.y>AH-70 or in_wall(spot.x,spot.y,18.0): continue
		at = spot; break
	_studio_allow = true
	var e = make_enemy(kind,at.x,at.y)
	_studio_allow = false
	if e != null and health > 0.0: e.hp = health; e.max_hp = health
	if e != null: poof(at.x,at.y,Color("#b8c8e0"),8,70,3.0)

## Studio previews: 1 hurt, 2 cackle, 3 burn, 4 tazed (D-pad left, right, down on a pad); 5: time of day.
func _unhandled_input(e: InputEvent) -> void:
	if not character_studio or state != "play" or not e.is_pressed() or e.is_echo(): return
	# Practice shortcuts must not share keys with a player's remapped gameplay inputs.
	if arena_run or campaign_entry:return
	var key: int = e.physical_keycode if e is InputEventKey else 0
	var button: int = e.button_index if e is InputEventJoypadButton else -1
	if key == KEY_8: studio_mode(not studio_waves); return
	if key == KEY_9 and studio_waves: wave_t = 0.0; return
	if studio_waves and key != KEY_5: return
	if key == KEY_1 or button == JOY_BUTTON_DPAD_LEFT: P.flinch_t = FLINCH; P.inv = Run.hit_protection_duration(3.0)
	elif key == KEY_2 or button == JOY_BUTTON_DPAD_RIGHT: P.cackle_t = 1.6
	elif key == KEY_3 or button == JOY_BUTTON_DPAD_DOWN: ignite_player()
	elif key == KEY_4: P.zap_t = 0.8
	elif key == KEY_6: studio_target("cop")
	elif key == KEY_7: studio_target("det")
	elif key == KEY_5:
		studio_time = (studio_time+1)%arena_level.STUDIO_TIMES.size(); ambient.color = arena_level.STUDIO_TIMES[studio_time]

## Waves start over from wave 1; free practice empties the street.
func studio_mode(waves: bool) -> void:
	studio_waves = waves
	if waves: Run.new_run()
	start_wave()

func standing_in_blood() -> bool:
	return gore.in_blood_pool(Vector2(P.x, P.y))

func hurt_player(a: float, melee_attacker: Enemy = null) -> bool:
	# All attackers share the same damage grace. Tolerance avoids float residue
	# swallowing a contact that lands exactly when the window expires.
	if P.inv > 0.000001 or dash.safe() or state != "play": return false
	if guard.active(): guard.block(self, Vector2(P.x, P.y)); return false
	if sandbox():   # sparring: he reacts but never loses health
		if not Run.is_test_process() or studio_force:
			P.inv = Run.hit_protection_duration(a); P.flinch_t = FLINCH; P.cackle_t = 0.0; shake = maxf(shake, 4); Controls.rumble(0.2, 0.4, 110); snd("hurt")
			return true
		return false
	var armor: float = Run.S.armor
	if Run.S.bloodArmor > 0.0 and standing_in_blood(): armor += Run.S.bloodArmor
	var d := maxi(1, roundi(a * 15.0 / (15.0 + maxf(0.0, armor))))
	consumables.break_disguise(self)
	P.hp -= d; P.inv = Run.hit_protection_duration(d); P.flinch_t = FLINCH; P.cackle_t = 0.0; shake = maxf(shake, 6); Controls.rumble(0.3, 0.7, 160)
	gore.player_hurt(d, P.hp <= 0)
	juice.hitstop(0.06); juice.burst(Vector2(P.x, P.y - 4), 34.0, Color("#ff4a4a"), 0.25, false)
	add_num(P.x, P.y - 24, "-" + str(d), Color("#ff4a4a"), true); snd("hurt")
	if is_instance_valid(melee_attacker) and Run.S.meleeReflect > 0.0:
		hit(melee_attacker, d * Run.S.meleeReflect, {"col":Color("#c3d4e2"), "melee_reflection":true})
	if P.hp <= 0: P.hp = 0; state = "over"; died.emit()
	return true

func live_foes() -> Array:
	return enemies.filter(func(e): return e.targetable())

func nearest_foe(x: float, y: float, max_d := 1e9) -> Enemy:
	var best: Enemy = null; var bd := max_d * max_d
	for e in enemies:
		if not e.targetable(): continue
		var d := (e.x - x) * (e.x - x) + (e.y - y) * (e.y - y)
		if d < bd: bd = d; best = e
	return best

func safe_landing(at: Vector2,radius: float,fallback: Vector2) -> Vector2:
	for ring in 13:
		for angle in (1 if ring==0 else 16):
			var point: Vector2=(at+Vector2.from_angle(angle*TAU/16.0)*ring*16.0).clamp(Vector2.ONE*(20.0+radius),Vector2(AW,AH)-Vector2.ONE*(20.0+radius))
			if not in_wall(point.x,point.y,radius+1.0):return point
	return fallback

## Floor behind a finale's closed gate, where nothing could reach the villain.
func in_locked_room(x: float, y: float) -> bool:
	return site_heist.site != null and is_instance_valid(site_heist.site) and site_heist.site.locked_room().has_point(Vector2(x, y))

func in_wall(x: float, y: float, pad := 0.0) -> bool:
	for w in _wall_index.query(Rect2(Vector2(x-pad,y-pad),Vector2.ONE*(pad*2+1))):
		if w.open: continue
		var r: Rect2 = w.rect
		if x > r.position.x - pad and x < r.end.x + pad and y > r.position.y - pad and y < r.end.y + pad: return true
	return false

func collide_walls(o, r: float, prev := Vector2.INF) -> void:
	# a body that crossed a whole wall in one step is put back on the side it started from
	if prev!=Vector2.INF and not _wall_index.query(Rect2(prev,Vector2.ZERO).expand(Vector2(o.x,o.y)).grow(r)).is_empty():
		var step := Vector2(o.x,o.y)-prev
		if step.length()>1.0 and nav!=null and not nav.clear_segment(prev,Vector2(o.x,o.y),0.0): o.x = prev.x; o.y = prev.y
	for w in _wall_index.query(Rect2(Vector2(o.x,o.y)-Vector2.ONE*(r+32),Vector2.ONE*(r+32)*2)):
		if w.open: continue
		var R: Rect2 = w.rect
		var cx := clampf(o.x, R.position.x, R.end.x); var cy := clampf(o.y, R.position.y, R.end.y)
		var dx: float = o.x - cx; var dy: float = o.y - cy; var d2 := dx * dx + dy * dy
		if d2 >= r * r: continue
		if d2 > 0:
			var d := sqrt(d2); var p := r - d; o.x += dx / d * p; o.y += dy / d * p
		else:
			var l: float = o.x - R.position.x; var rr: float = R.end.x - o.x; var t: float = o.y - R.position.y; var b: float = R.end.y - o.y
			var m := minf(minf(l, rr), minf(t, b))
			if prev!=Vector2.INF and not R.has_point(prev):   # exit through the side we entered from
				if prev.x<R.position.x: m = l
				elif prev.x>R.end.x: m = rr
				elif prev.y<R.position.y: m = t
				else: m = b
			if m == l: o.x = R.position.x - r
			elif m == rr: o.x = R.end.x + r
			elif m == t: o.y = R.position.y - r
			else: o.y = R.end.y + r

func ray_len(x: float, y: float, cx: float, sy: float, length: float) -> float:
	if walls.is_empty(): return length
	var start = Vector2(x,y); var finish = start+Vector2(cx,sy)*length
	var fraction = 1.0
	for wall in _wall_index.query(Rect2(start,Vector2.ZERO).expand(finish)):
		if wall.open: continue
		var contact = ShotGeometry.rect_entry(start,finish,wall.get("shot_rect",wall.rect))
		if not contact.is_empty(): fraction = minf(fraction,contact.fraction)
	return length*fraction

# =============== COMBAT ===============
func hit(e: Enemy, amt: float, o := {}) -> void:
	if e.arrival_t>0.0:return
	if not e.targetable() or e.hp<=0.0: return
	var melee_reflection: bool = o.get("melee_reflection", false)
	if not melee_reflection:
		amt *= e.damage_taken(o.get("element", "physical"))
		var shield: float = Enemy.Tactics.shield_multiplier(e, o)
		if shield < 1.0 or amt > 0.0: _hit_sound(e, o, shield < 1.0)
		amt *= shield
	if amt <= 0.0: return
	if Run.S.bloodDamagePct > 0.0 and standing_in_blood(): amt *= 1.0 + Run.S.bloodDamagePct
	var orb := OrbArm.owns_source(int(o.get("source", UNBOUND_SHOT)))
	var S := Run.orb_stats if orb else Run.S
	var D := Run.orb_derived if orb else Run.D
	var counts := Run.orb_counts if orb else Run.CNT
	if not melee_reflection:
		if e.frozen_t > 0: amt *= S.frozenMul
		if e.acid_t > 0: amt *= 1.2
	if o.get("element", "") == "lightning": amt *= S.lightningMul
	var proc: bool = o.get("proc", false)
	var crit := false
	if o.get("laser",false):
		if counts.get("strong_capacitor",0)>0 and e.hp>=e.max_hp:amt*=2.0
		elif counts.get("weak_capacitor",0)>0:amt*=1.0+clampf(1.0-e.hp/maxf(1.0,e.max_hp),0.0,1.0)
	if proc and (o.get("crit",false) or randf() < S.crit): amt *= 2.0; crit = true
	if crit and _is_shot_hit(o): Sfx.play_group("crit_hit")
	e.hp -= amt; e.flash = 0.07
	_note_ironclad_research(e)
	gore.wound(e, amt, o, crit)
	if not o.get("silent", false):
		var impact := body_middle(e)
		juice.spray(impact, Vector2(float(o.get("kx", 0.0)), float(o.get("ky", 0.0))), Color("#ffe14a") if crit else Color("#ffd2a0"), 6 if crit else 3, 300.0 if crit else 220.0)
		if crit: juice.burst(impact, 14.0, Color("#ffe14a"), 0.16)
	if not o.get("silent", false): add_num(e.x, EnemyView.head_y(e) - 10, roundi(amt), Color("#ffe14a") if crit else o.get("col", Color.WHITE), crit)
	if not melee_reflection and S.lifesuck > 0 and heal_budget > 0:
		var hg := minf(heal_budget, amt * S.lifesuck); heal_budget -= hg; P.hp = minf(Run.D.maxHp, P.hp + hg)
	if proc:
		var pf: float = D.pf * o.get("pfm", 1.0)
		if o.has("kx") and not e.heavy: e.kx += o.kx * 70; e.ky += o.ky * 70
		if S.burn: e.burn_t = 3.0; e.burn_dps = maxf(e.burn_dps, S.burn * S.burnMul * (1.0 + S.dmgPct * 0.5)); e.burn_gen = 0; e.burn_spread = S.burnSpread
		if S.acid: e.acid_t = 3.0; e.acid_power = maxf(e.acid_power, S.acid)
		if S.poison and e.damage_taken("poison") > 0.0:
			e.poison_s = mini(8, e.poison_s + 1); e.poison_t = 5.0; e.poison_gen = 0; e.poison_spread = S.poisonSpread
			e.poison_power = maxf(e.poison_power, S.poison * S.poisonMul)
		if S.bleed: e.bleed_s = mini(10, e.bleed_s + 1); e.bleed_t = 4.0; e.bleed_power = maxf(e.bleed_power, S.bleed)
		if S.rad and e.damage_taken("radiation") > 0.0: irradiate(e, 1, 0.0, int(o.get("source", UNBOUND_SHOT)))
		if S.sick and randf() < S.sick * pf * 2.0: e.sick_t = 6.0
		if S.ebola: infect_ebola(e,4.0*S.ebola)
		if S.freeze and e.hp>0.0:
			e.chill += S.freeze * pf * (0.3 if e.boss else 1.0); e.slow_t = 2.0
			if e.chill >= 1.0:
				e.chill = 0.0; e.frozen_t = 0.5 if e.boss else 1.6; poof(e.x, e.y, Color("#bff4ff"), 8, 90); snd("frz")
		if S.explode and randf() < S.explode * pf: explode(e.x, e.y, (14.0 + D.dmg * 0.8) * S.boomMul, 55.0 * sqrt(S.boomMul), Color("#ffa030"))
		if S.bomb and e.bomb_t <= 0 and not e.boss and randf() < S.bomb * pf:
			e.bomb_t = 2.5; e.bomb_dmg = D.dmg * 3.0 * S.boomMul; e.bomb_radius = 65.0 * sqrt(S.boomMul)
		if S.remote and mines.size() < 8 and randf() < S.remote * pf:
			mines.append({"x": e.x + randf_range(-10, 10), "y": e.y + randf_range(-10, 10), "t": 0.0, "orb": orb})
			if mines.size() >= 8: detonate()
		if S.execute and not e.boss and e.hp > 0 and e.hp < e.max_hp * S.execute: e.hp = 0; e.disint = true
		if S.mind and not e.boss and not e.civ and e.hp > 0 and randf() < S.mind * pf: make_minion(e, orb); return
		if S.chain and o.get("chainable", true): chain_from(e, D.dmg * 0.6 * S.chainMul * o.get("mul", 1.0), int(o.get("source", UNBOUND_SHOT)))
	if e.hp <= 0:
		var fatal_options: Dictionary = o.duplicate()
		fatal_options["fatal_damage"] = amt
		kill(e, fatal_options)

## Direct weapon contact only. Explosions, lightning and damage over time carry their own cues or stay quiet.
func _is_shot_hit(o: Dictionary) -> bool:
	return o.get("proc", false) and o.has("source") and o.get("element", "physical") == "physical" and not o.get("microwave_burst", false) and not _is_beam_tick(o)

## Sustained beams damage ten times a second; they sizzle through beam_audio instead.
func _is_beam_tick(o: Dictionary) -> bool:
	return o.get("beam", false) and o.has("pfm")

func _hit_sound(e: Enemy, o: Dictionary, blocked: bool) -> void:
	if _is_beam_tick(o): beam_audio.touch(); return
	if not _is_shot_hit(o): return
	if blocked or gore.is_machine(e): Sfx.play_group("metal_hit")
	elif o.get("laser", false): Sfx.play_group("laser_hit")
	else: Sfx.play_group("bullet_hit")

## Bosses have their own defeat cue, and dogs run away instead of dying.
func _kill_sound(e: Enemy) -> void:
	if e.boss or e.ally or e.type == "k9": return
	Sfx.play_group("machine_death" if gore.is_machine(e) else "enemy_death")

## Ebola Ammo is a weapon coating. Robots, vehicles, civilians and allies cannot catch it.
func infect_ebola(e: Enemy, damage: float) -> void:
	if not e.targetable() or e.civ or e.damage_taken("poison") <= 0.0: return
	e.ebola_t = 8.0; e.ebola_dps = maxf(e.ebola_dps,damage)

const RAD_MAX := 12
## Uranium Slugs: each hit adds radiation dose. A full dose melts down: a burst on the cop, and its neighbours catch a third of the dose.
func irradiate(e: Enemy, dose: int, ability_dps := 0.0, source := UNBOUND_SHOT) -> void:
	if e.dead or e.ally or e.hp<=0.0 or e.damage_taken("radiation") <= 0.0: return
	var orb := OrbArm.owns_source(source)
	var stats := Run.orb_stats if orb else Run.S
	var derived := Run.orb_derived if orb else Run.D
	e.radiation_power = maxf(e.radiation_power, stats.rad * stats.radMul)
	e.ability_radiation_dps=maxf(e.ability_radiation_dps,ability_dps)
	e.rad_s = mini(RAD_MAX, e.rad_s + dose); e.rad_t = 6.0
	if e.rad_s < RAD_MAX: return
	e.rad_s = 0; e.rad_t = 0.0
	poof(e.x, e.y, Color("#b6ff3a"), 14, 110); snd("melt")
	for o in live_foes():
		if o != e and not o.civ and Vector2(o.x - e.x, o.y - e.y).length_squared() < 70.0 * 70.0: irradiate(o, RAD_MAX / 3, ability_dps, source)
	hit(e, (20.0 + derived.dmg * 2.0) * stats.radMul, {"col": Color("#b6ff3a"), "element": "radiation", "source": source})

## Arm-slot ray turrets: auto-fire an effect-only bolt (no damage) at the nearest cop in range.
const RAY_TURRETS := {"shrink_ray": {"bolt": "shrink", "cd": 0.7, "col": "#c08bff"}, "freeze_ray": {"bolt": "freeze", "cd": 0.85, "col": "#8fe6ff"}}
const RAY_RANGE := 420.0
const RAY_SPEED := 650.0
func _fire_ray_turret(kind: String) -> bool:
	var origin: Vector2 = villain.off_shoulder_global()
	var foes: Array = BossAbilities.targets(self, origin, RAY_RANGE)
	if foes.is_empty(): return false
	var spec: Dictionary = RAY_TURRETS[kind]
	# prefer the nearest cop that isn't already shrunk / frozen, so bolts aren't wasted
	var fresh: Array = foes.filter(func(e): return (e.shrunk_t <= 0.0) if spec.bolt == "shrink" else (e.frozen_t <= 0.0 and not e.vehicle))
	var target = fresh[0] if not fresh.is_empty() else foes[0]
	var direction := (Vector2(target.x, target.y) - origin).normalized()
	projs.append({"type": spec.bolt, "x": origin.x, "y": origin.y, "vx": direction.x * RAY_SPEED, "vy": direction.y * RAY_SPEED, "r": 4.5,
		"dmg": 0.0, "mul": 1.0, "pierce": 0, "life": RAY_RANGE / RAY_SPEED * 1.15, "hit": {}, "spin": 0.0, "bounces": 0,
		"trail": PackedVector2Array([origin]), "color": Color(spec.col), "source": UNBOUND_SHOT, "shot": 0})
	P.recoil2 = 0.6; P.flash_t2 = 0.05
	blaster_fx.muzzle(origin, direction, Color(spec.col), false)
	snd("zap")
	return true

## Shrink Ray: three hits shrink a cop for 4 s; bosses build up slowly and shrink briefly; vehicles can't shrink.
const SHRINK_PER_HIT := 0.34
const SHRINK_TIME := 4.0
const SHRINK_RADIUS := 120.0
const STOMP_COOLDOWN := 0.5
func _shrink_burst(center: Vector2) -> void:
	blast_visual(center, SHRINK_RADIUS, Color("#c08bff"), &"chemical")
	for e in enemies:
		if not e.targetable() or e.civ or e.vehicle:continue
		var target:=body_middle(e);var delta:=target-center
		if delta.length()>SHRINK_RADIUS+e.r:continue
		if delta.length()>0.01 and ray_len(center.x,center.y,delta.normalized().x,delta.normalized().y,delta.length())<delta.length()-0.01:continue
		_shrink_hit(e)

func _shrink_hit(e: Enemy) -> void:
	if e.vehicle or e.dead: return
	e.shrink_meter += SHRINK_PER_HIT * (0.25 if e.boss else 1.0)
	if e.shrink_meter < 1.0: return
	e.shrink_meter = 0.0
	var fresh: bool = e.shrunk_t <= 0.0
	e.shrink(1.5 if e.boss else SHRINK_TIME)
	if fresh: poof(e.x, e.y, Color("#c08bff"), 10, 90, 3); add_num(e.x, EnemyView.head_y(e) - 18, "SHRUNK!", Color("#d7b5ff"), false); snd("shrink")

## Freeze Ray: three hits freeze a cop solid; bosses freeze briefly after a long build-up; vehicles can't freeze.
const FREEZE_PER_HIT := 0.45   # outpaces chill decay (0.2/s) so three turret bolts freeze
const FREEZE_TIME := 3.5
const KICK_SPEED := 560.0
func _freeze_hit(e: Enemy) -> void:
	if e.vehicle or e.dead: return
	e.chill += FREEZE_PER_HIT * (0.25 if e.boss else 1.0)
	if e.chill < 1.0: return
	e.chill = 0.0
	var fresh: bool = e.frozen_t <= 0.0
	e.frozen_t = maxf(e.frozen_t, 0.8 if e.boss else FREEZE_TIME)
	if fresh: poof(e.x, e.y, Color("#bff4ff"), 10, 90, 3); add_num(e.x, EnemyView.head_y(e) - 18, "FROZEN!", Color("#bff4ff"), false); snd("frz")

## Walk into a frozen cop to kick it; the ice block slides and shatters into the first cop or wall it meets.
func _update_ice(dt: float) -> void:
	var player := Vector2(P.x, P.y)
	for e in live_foes():
		if e.frozen_t <= 0.0 or e.boss or e.vehicle or e.slide != Vector2.ZERO: continue
		var gap := Vector2(e.x, e.y) - player
		if gap.length() > P.r + e.r + 3.0 or gap.length() < 0.01: continue
		e.slide = gap.normalized() * KICK_SPEED; e.frozen_t = maxf(e.frozen_t, 1.5); e.slide_from = null
		poof(e.x, e.y, Color("#dff8ff"), 6, 80, 3); snd("kick"); Controls.rumble(0.3, 0.2, 60)
	for e in live_foes():
		if e.slide == Vector2.ZERO: continue
		var step: Vector2 = e.slide * dt
		e.x += step.x; e.y += step.y
		e.slide *= pow(0.25, dt)   # friction: slides a few hundred pixels
		if in_wall(e.x, e.y, e.r * 0.6) or e.x < e.r or e.y < e.r or e.x > AW - e.r or e.y > AH - e.r:
			_shatter(e, null); continue
		for o in live_foes():
			if o == e or o == e.slide_from or o.civ: continue
			if Vector2(o.x - e.x, o.y - e.y).length() < o.r + e.r:
				_shatter(e, o); break
		if not e.dead and e.slide.length() < 60.0: e.slide = Vector2.ZERO

func _shatter(block: Enemy, target) -> void:
	var dmg: float = 20.0 + Run.D.dmg * 2.5
	var center := Vector2(block.x, block.y)
	block.slide = Vector2.ZERO; block.frozen_t = 0.0
	if target != null:
		var push: Vector2 = (Vector2(target.x, target.y) - center).normalized()
		hit(target, dmg, {"col": Color("#bff4ff")})
		if not target.dead:
			target.chill += 0.6
			if not target.heavy: target.kx += push.x * 260.0; target.ky += push.y * 260.0
	hit(block, dmg * 1.2, {"col": Color("#bff4ff")})
	for i in 14: part(center.x, center.y, randf_range(-220, 220), randf_range(-220, 220), 0.45, [Color("#dff8ff"), Color("#8fe6ff"), Color("#ffffff")].pick_random(), 4)
	snd("shard"); shake = maxf(shake, 5)

## Walking over a shrunk cop stomps it.
func _update_stomps() -> void:
	for e in live_foes():
		var big_stomp: bool = P.size_scale>1.0 and P.moving and e.size_class == "small" and not e.boss and not e.vehicle and not e.fly
		if (e.shrunk_t <= 0.0 and not big_stomp) or e.stomp_cd > 0.0 or e.civ: continue
		if Vector2(P.x - e.x, P.y - e.y).length() > P.r + e.r + 4.0: continue
		e.stomp_cd = STOMP_COOLDOWN
		hit(e, (18.0 + Run.D.dmg * 2.5)*(1.5 if big_stomp else 1.0), {"col": Color("#d7b5ff")})
		poof(e.x, e.y, Color("#c08bff"), 12, 110, 4); snd("squish"); shake = maxf(shake, 4)
		Controls.rumble(0.4, 0.2, 80)

func chain_from(src: Enemy, dmg: float, source := UNBOUND_SHOT) -> void:
	var cur := src; var done := {src: true}
	var stats := Run.orb_stats if OrbArm.owns_source(source) else Run.S
	for i in int(stats.chain):
		var best: Enemy = null; var bd := 150.0 * 150.0
		for e in enemies:
			if not e.targetable() or done.has(e): continue
			var d := (e.x - cur.x) * (e.x - cur.x) + (e.y - cur.y) * (e.y - cur.y)
			if d < bd: bd = d; best = e
		if best == null: break
		done[best] = true
		add_lightning_arc(body_middle(cur), body_middle(best), Color("#fff36b"), 0.15)
		hit(best, dmg, {"col": Color("#fff36b"), "element":"lightning", "source":source}); cur = best
	if done.size() > 1 and not Sfx.play_group("chain_lightning"): snd("zap")

func add_lightning_arc(origin: Vector2, target: Vector2, color: Color, lifetime: float) -> Dictionary:
	var arc: Dictionary = blaster_fx.lightning(origin, target, color, lifetime)
	arcs.append(arc)
	if arcs.size() > MAX_LIGHTNING_ARCS: arcs.pop_front()
	return arc

func blast_visual(at: Vector2, radius: float, color: Color, style := &"fire", life := BOOM_LIFETIME) -> void:
	var seed_offset := float(posmod(hash(Vector3(at.x, at.y, time)), 97))
	booms.append({"x": at.x, "y": at.y, "r": radius, "t": life, "life": life, "col": color, "style": style, "visual_seed": seed_offset})
	blaster_fx.blast_sparks(at, radius, color, style)

func explode(x: float, y: float, dmg: float, rad: float, col: Color, direct_target: Enemy = null, source := UNBOUND_SHOT, sound_group := "", style := &"fire") -> void:
	blast_visual(Vector2(x, y), rad, col, style)
	if rad > 20.0:
		decals.append({"x": x, "y": y, "r": minf(rad * 0.6, 70.0), "t": 22.0, "a": randf() * TAU})
		if decals.size() > 40: decals.pop_front()
	poof(x, y, col, 14, rad * 3, 5); shake = maxf(shake, clampf(rad / 14.0, 3.0, 9.0))
	juice.burst(Vector2(x, y), rad * 1.1, col.lightened(0.3), 0.3)
	if sound_group.is_empty() or not Sfx.play_group(sound_group): snd("boom")
	Controls.rumble(0.2, 0.3, 90)
	SceneryDamage.blast(self, Vector2(x, y), dmg, rad)
	if dmg > 0.0:
		for b in ebul:
			if b.get("seeker",false) and Vector2(x,y).distance_to(Vector2(b.x,b.y)) < rad + b.r: Viper.destroy(self,b)
	for e in enemies.duplicate():
		if not e.targetable() or e == direct_target: continue
		if (e.x - x) * (e.x - x) + (e.y - y) * (e.y - y) < (rad + e.r) * (rad + e.r): hit(e, dmg, {"col": Color("#ffa030"), "gib": true, "source":source, "kx": (e.x - x) / maxf(rad, 1.0), "ky": (e.y - y) / maxf(rad, 1.0)})

func detonate() -> void:
	if mines.is_empty(): return
	var ms := mines.duplicate(); mines.clear()
	for m in ms:
		var orb: bool = m.get("orb", false)
		var stats := Run.orb_stats if orb else Run.S
		var derived := Run.orb_derived if orb else Run.D
		explode(m.x, m.y, (derived.dmg * 2.5 + 10) * stats.boomMul, 70.0 * sqrt(stats.boomMul), Color("#ff5030"))

func make_minion(e: Enemy, orb := false) -> void:
	e.orb_minion = orb
	var stats := Run.orb_stats if orb else Run.S
	e.ally = true; e.ally_t = stats.mindDur; e.frozen_t = 0; e.burn_t = 0; e.chill = 0; e.poison_s = 0; e.bleed_s = 0; e.sick_t = 0; e.acid_t = 0; e.bomb_t = 0; e.rad_s = 0; e.rad_t = 0.0; e.unshrink(); e.shrink_meter = 0.0
	e.ebola_t = 0.0; e.ebola_dps = 0.0; e.ability_poison_dps=0.0; e.ability_radiation_dps=0.0
	e.hp = maxf(e.hp, e.max_hp * 0.6); e.atk_cd = 0
	add_num(e.x, e.y - 26, "MINION!", Color("#d07bff"), true); poof(e.x, e.y, Color("#d07bff"), 10, 80); snd("mind")

func kill(e: Enemy, hit_options := {}) -> void:
	if e.dead: return
	e.dead = true; Run.kills += 1
	_kill_sound(e)
	if not e.civ and not e.ally:
		juice.burst(body_middle(e), 30.0 if e.heavy else 22.0, Color("#ffcf7a"), 0.24)
		# Crowds should never stall movement or aiming. Boss defeats have their own stop.
		if e.heavy: shake = maxf(shake, 3.5)
	if e.type == "k9" and not hit_options.get("microwave_burst", false):
		e.begin_retreat(Vector2(e.x - P.x, e.y - P.y))
	else:
		_enemy_death_effects(e, hit_options)
	if e.civ:
		var cash: float = (float(Run.RULES.civilians.cash) if arena_run else 5.0 + Run.wave) * e.rich
		for i in 3: pickups.append({"x": e.x, "y": e.y, "v": cash / 3.0, "vx": randf_range(-90, 90), "vy": randf_range(-90, 90), "cash": 1})
		add_num(e.x, e.y - 24, "$$$", Color("#5aff7a"), true)

	elif (e.boss or randf() < Run.drop_chance()):   # bosses always drop
		var v: float = 40.0 + Run.wave * 5.0 if e.boss else e.scrap * Run.kill_scrap_mult() * Run.drop_value_mult()
		var n := 24 if e.boss else clampi(int(e.scrap), 1, 4)
		for i in n: pickups.append({"x": e.x + randf_range(-8, 8), "y": e.y + randf_range(-8, 8), "v": v / n, "vx": randf_range(-60, 60), "vy": randf_range(-60, 60), "mag": false})
	if not e.civ and not e.ally and not sandbox():
		for i in Run.intel_drops(e.boss, randf()): drop_intel(Vector2(e.x, e.y))
		drop_kill_blueprints(e)
	if e.boss:
		var iron_encounter: bool=arena_run and e.hero=="ironclad" and boss_spec()!=null
		var optional_iron: bool=iron_encounter and bool(boss_spec().get("optional",false))
		var earned: bool=not optional_iron or wave_t>0.0
		var progression_kill := earned and not e.ally and not sandbox()
		var got: Array = []
		if progression_kill:
			got = Run.secure_boss_blueprints(e.hero)
		if iron_encounter and progression_kill:
			Run.save_slots.note_achievement("ironclad_overdrive_defeated" if e.boss_stage==2 else "ironclad_defeated")
		if arena_run and not site_heist.in_progress():wave_t=0.0
		if e.hero == "vex": preload("res://game/rival_scientist.gd").cleanup(e)
		if e.hero == "viper":
			for b in ebul:
				if b.get("seeker", false): Viper.destroy(self,b)
		boss = null; shake = 14; juice.hitstop(0.22); juice.burst(Vector2(e.x, e.y), 120.0, Color("#ffe6a0"), 0.6)
		explode(e.x, e.y, 0, 120, Color("#ffd23c"), null, UNBOUND_SHOT, "", &"metal")
		banner_txt = e.hero_name + " DEFEATED!"; banner_t = 1.8
		if iron_encounter and earned:banner_txt="ACHIEVEMENT · "+e.hero_name+" DEFEATED!"
		Controls.rumble(0.8, 1.0, 500)
		if progression_kill: Run.note_boss_defeated(Run.wave)
		if not got.is_empty():
			pickups = pickups.filter(func(p): return not p.has("blueprint") or not got.has(_blueprint_key(p)))
			banner_txt += "  ·  BLUEPRINT SECURED: " + ", ".join(got.map(Run.part_name))
			banner_t = 3.0
		snd("bosskill")

func _enemy_death_effects(e: Enemy, hit_options: Dictionary) -> void:
	e.death_cause=String(hit_options.get("death_cause",hit_options.get("element","physical")))
	if hit_options.get("beam", false) and e.death_cause == "physical" and not gore.is_machine(e) and e.type != "k9" and e.frozen_t <= 0.0 and not e.disint:
		e.gfx["beam_hole"]=true
	if hit_options.get("laser",false) and float(hit_options.get("fatal_damage",0.0))>=16.0 and e.death_cause=="physical" and not e.vehicle and e.frozen_t<=0.0 and not e.disint:
		var direction := Vector2(float(hit_options.get("kx",0.0)),float(hit_options.get("ky",0.0)))
		if direction.length_squared()<0.0001: direction=Vector2(e.x-P.x,e.y-P.y)
		if direction.length_squared()<0.0001: direction=Vector2.RIGHT
		var force := clampf(float(hit_options.fatal_damage)/16.0,1.0,2.5)
		e.gfx["death_launch"]=direction.normalized()*(360.0+120.0*(force-1.0))*(0.55 if e.heavy else 1.0)
	var S := Run.S
	if e.bomb_t > 0: explode(e.x, e.y, e.bomb_dmg, e.bomb_radius if e.bomb_radius > 0.0 else 65.0 * sqrt(S.boomMul), Color("#ff5030"))
	if e.disint:
		poof(e.x, e.y, Color("#ff4a2a"), 16, 120, 4); poof(e.x, e.y, Color("#555555"), 12, 60, 5); add_num(e.x, e.y - 20, "VAPORIZED", Color("#ff6a4a"), false)
	elif e.frozen_t > 0: poof(e.x, e.y, Color("#bff4ff"), 14, 140, 4)
	elif e.sick_t > 0: poof(e.x, e.y, Color("#9acd32"), 8, 100, 3)
	elif e.vehicle: poof(e.x, e.y, Color("#cc3333"), 8, 100, 3)
	if e.type == "drone" and not e.disint and e.frozen_t <= 0.0:
		blaster_fx.drone_burst(EnemyView.drone_lens_world(e), gore.floor_y(e))
	if gore.death(e, hit_options): e.gfx.skip_corpse = true
	if e.sick_t > 0:
		for o in enemies:
			if not o.dead and not o.ally and o != e and (o.x - e.x) * (o.x - e.x) + (o.y - e.y) * (o.y - e.y) < 70 * 70: o.sick_t = maxf(o.sick_t, 4)
		poof(e.x, e.y, Color("#b0e040"), 10, 80, 5)

## Science (internally "intel") is carried at risk until the round clears, then banked for this game slot.
func drop_intel(pos: Vector2) -> void:
	pickups.append({"x":pos.x + randf_range(-6, 6), "y":pos.y + randf_range(-6, 6), "v":0.0, "vx":randf_range(-70, 70), "vy":randf_range(-70, 70), "age":0.0, "mag":false, "intel":1})

func _collect_intel(p: Dictionary) -> void:
	if p.get("collected", false): return
	p.collected = true
	Run.intel.collect_pending(int(p.intel))
	add_num(p.x, p.y - 22, "+%d SCIENCE" % int(p.intel), Color("#ff6ad5"), false); snd("crate")

## Ordinary combat drops share a budget. Bosses have their own rare rolls and signature rewards.
func drop_kill_blueprints(e) -> void:
	if not e.boss and not Run.random_blueprint_slot_open(): return
	var found: Array = Run.blueprint_drops(e.hero if e.boss and e.hero != "" else e.type, null, -1, _floor_blueprints())
	if not found.is_empty() and drop_blueprint(found.pick_random(), Vector2(e.x, e.y)) and not e.boss:
		Run.random_blueprint_waves.append(Run.wave)

func _blueprint_key(p: Dictionary) -> String:
	return Run.UnlocksT.key(p.get("part", "item"), p.blueprint)

func _floor_blueprints() -> Dictionary:
	var keys := {}
	for p in pickups:
		if p.has("blueprint") and not p.get("collected", false): keys[_blueprint_key(p)] = true
	return keys

## `id` is a shop module id ("boots") or an unlock key for any part ("ammo:pulse", "frame:rifle").
func drop_blueprint(id: String, pos: Vector2) -> bool:
	var part := "item"
	if id.contains(":"): part = id.get_slice(":", 0); id = id.get_slice(":", 1)
	if not Run.needs_blueprint(part, id): return false
	if _floor_blueprints().has(Run.UnlocksT.key(part, id)): return false
	var icon := part
	if part == "item" and (Run.ITEM[id].has("action") or Run.ITEM[id].has("consumable")): icon = "ability"
	pickups.append({"x":pos.x, "y":pos.y, "v":0.0, "vx":0.0, "vy":0.0, "age":0.0, "blueprint":id, "part":part,
		"icon":icon, "tint":UiKit.TIER[Run.blueprint_tier(part, id)], "label":Run.part_name(Run.UnlocksT.key(part, id)).to_upper() + " BLUEPRINT"})
	return true

## Grabbing a blueprint carries it; clearing the wave banks it into the Science menu (dying loses it, and the
## death screen lists what was lost).
func _collect_blueprint(p: Dictionary) -> void:
	if p.get("collected", false): return
	var part: String = p.get("part", "item")
	if Run.needs_blueprint(part, p.blueprint) and Run.unlocks.collect_blueprint(p.blueprint, part):
		banner_txt = "%s BLUEPRINT" % Run.part_name(_blueprint_key(p)).to_upper()
		banner_t = 2.0; snd("crate")
	p.collected = true

func damage_case(p: Dictionary, amount: float) -> void:
	if amount <= 0 or p.get("broken", false): return
	p.hp = maxf(0, p.hp - amount)
	var center: Vector2 = p.rect.get_center()
	if p.hp > 0: return
	arena_level.shatter_case(p)
	poof(center.x, center.y, Color("#a7efff"), 26, 150, 3); snd_prop_break("glass")
	add_num(center.x, center.y - 35, "SHATTERED!", Color("#a7efff"), true)
	for i in 3:
		pickups.append({"x":center.x + (i - 1) * 12, "y":p.rect.end.y + 18, "v":4.0, "vx":randf_range(-25, 25), "vy":20.0, "gem":true})
	# One hidden research cache per museum; subsequent museums can reveal the other designs.
	if int(p.variant) == 1:
		var candidates: Array = Run.research_case_blueprints(_floor_blueprints())
		if not candidates.is_empty(): drop_blueprint(candidates.pick_random(), Vector2(center.x, p.rect.end.y + 40))

func _damage_prop_ray(start: Vector2, finish: Vector2, amount: float, kind: String, pfm := 1.0, player_shot := true) -> void:
	var closest := 2.0; var target: Dictionary = {}; var point := finish
	for wall in _wall_index.query(Rect2(start, Vector2.ZERO).expand(finish).grow(1)):
		if wall.open: continue
		var contact := ShotGeometry.rect_entry(start, finish, wall.get("shot_rect",wall.rect))
		if not contact.is_empty() and contact.fraction < closest:
			closest = contact.fraction; target = wall; point = start.lerp(finish, closest)
	SceneryDamage.weapon_hit(self, target, amount, kind, point, pfm, player_shot)

# =============== FIRING ===============
func _shot_frame_id(source: int) -> String:
	if OrbArm.owns_source(source): return Run.FRAMES[int(Run.orb_weapon().frame)].id
	if source == OFF_HAND and Run.build.off != null:
		return Run.FRAMES[int(Run.build.off.get("frame", Run.build.frame))].id
	return Run.FRAMES[int(Run.build.frame)].id

## (bx, by) = shoulder end: hits are measured from there so point-blank enemies can't hide inside the barrel.
func fire_gun(type: String, ang: float, mul: float, ox: float, oy: float, sus, bx: float, by: float, source: int = UNBOUND_SHOT, timed_crit := false) -> void:
	var orb := OrbArm.owns_source(source)
	var S := Run.orb_stats if orb else Run.S
	var D := Run.orb_derived if orb else Run.D
	var counts := Run.orb_counts if orb else Run.CNT
	var n: int = D.shots
	var spr := minf(1.2, (S.spread if S.spread else 0.14) * (n - 1) / 2.0 + 0.1 * (n - 1)) if n > 1 else 0.0
	var dmg: float = D.dmg * mul * Run.blaster_power_mult(P.hp,Run.D.maxHp,P.moving,orb)
	var charge := 0.0
	var played_heavy_laser := false
	var wide: bool = type=="laser" and counts.get("charge_capacitor",0)>0
	var width_mult := 1.0
	if type == "laser" and (counts.get("capacitor",0)>0 or wide) and (sus == null or sus.tick):
		charge = laser_charge_ratio(source)
		if charge >= 0.5:
			played_heavy_laser = Sfx.play_group("heavy_laser")
			if not played_heavy_laser: snd("capshot")
		laser_charge[source] = 0.0   # spend once per volley, so all split nozzles get the same bonus
		dmg *= 1.0 + (2.0 if wide else CAPACITOR_BONUS) * charge
		if wide:width_mult=1.0+2.0*charge
	if sus != null: dmg *= (0.1 / D.cd) * (1.15 + 0.15 * (S.sustain - 1))   # per 0.1 s tick
	for i in n:
		if source!=UNBOUND_SHOT:
			var muzzle = _shot_muzzle(source,i); ox = muzzle.x; oy = muzzle.y
		var a := ang + ((-spr / 2.0 + spr * i / (n - 1)) if n > 1 else 0.0) + (randf_range(-0.03, 0.03) if type != "laser" else 0.0)
		var cx := cos(a); var sy := sin(a)
		var color = Color("#ff4a4a") if type=="laser" else (Color("#ffd76a") if type=="bullet" else (Color("#b98cff") if type=="pulse" else (Color("#7df9ff") if type=="recall_disc" else (Color("#bfefff") if type=="mirror" else (Color("#9dc8ff") if type=="repulsor" else Color("#dfe6ec"))))))
		if charge>0.0: color = color.lerp(Color("#fff0b0"), charge * 0.8)
		if wide:color=Color("#63dcff")
		if timed_crit:color=Color("#aaff63")
		# A long barrel may visually extend beyond a vault wall. It must not spawn
		# a shot on the far side of that wall or sweep point-blank damage through it.
		var barrel = Vector2(ox-bx,oy-by)
		if not walls.is_empty() and barrel.length_squared()>0.0001:
			var direction = barrel.normalized()
			var clear_length = ray_len(bx,by,direction.x,direction.y,barrel.length())
			if clear_length<barrel.length()-0.001:
				if sus==null or sus.tick: blaster_fx.impact(Vector2(bx,by)+direction*clear_length,-direction,color,sus!=null)
				if sus==null or sus.tick: _damage_prop_ray(Vector2(bx,by), Vector2(ox,oy), dmg, type, 0.1 / D.cd if sus != null else 1.0)
				continue
		if sus==null or sus.tick: blaster_fx.muzzle(Vector2(ox,oy),Vector2(cx,sy),color,sus!=null)
		# Lasers fire bolts (stop at the first cop) until a Focusing Lens (S.beam) makes them piercing beams.
		# Sustained beams only exist with the lens (the shop requires it).
		if type == "laser" and (S.beam or sus != null):
			var length := ray_len(ox, oy, cx, sy, D.range); var x2 := ox + cx * length; var y2 := oy + sy * length
			var w: float = D.width * width_mult * ((0.85 + 0.15 * sin(time * 40)) if sus != null else 1.0)
			var lifetime = 0.05 if sus!=null else 0.12
			var beam = {"x1":ox,"y1":oy,"x2":x2,"y2":y2,"w":w,"t":lifetime,"m":lifetime,"col":color,"sus":sus!=null,"source":source,"shot":i,"angle_offset":a-ang,"range":float(D.range),"fresh":true}
			var existing = -1
			if sus!=null and source!=UNBOUND_SHOT:
				existing = beams.find_custom(func(b): return b.sus and b.source==source and b.shot==i)
			if existing>=0: beams[existing] = beam
			else: beams.append(beam)
			if sus != null and not sus.tick: continue
			_damage_prop_ray(Vector2(ox, oy), Vector2(ox, oy) + Vector2(cx, sy) * D.range, dmg, "laser", 0.1 / D.cd if sus != null else 1.0)
			Viper.intercept(self, Vector2(ox,oy), Vector2(x2,y2), w * 0.5)
			var impact_distance: float = length if length<D.range else INF
			var back := Vector2(ox - bx, oy - by).length()
			for e in enemies.duplicate():
				if not e.targetable(): continue
				var px: float = e.x - bx; var py: float = e.y - by; var proj: float = px * cx + py * sy
				var touching := not orb and touching_body(e, cx, sy)
				var tall := tall_body(e)
				if not touching and not tall and (proj < -e.r or proj > back + length + e.r): continue
				var perp := absf(px * sy - py * cx)
				var along := Vector2(cx, sy) * (back + length)
				if touching or (ShotGeometry.body_fraction(Vector2(bx, by), Vector2(bx, by) + along, EnemyView.hurt_shape(e), w / 2.0) >= 0.0 if tall else perp <= w / 2.0 + e.r):
					impact_distance = minf(impact_distance,maxf(0.0,Vector2(e.x-ox,e.y-oy).dot(Vector2(cx,sy))-e.r))
					if sus != null: hit(e, dmg, {"source": source, "proc": true, "laser":true,"beam":true,"crit":timed_crit,"mul": mul, "pfm": 0.1 / D.cd, "silent": randf() < 0.6, "col": Color("#ff9a9a")})
					else: hit(e, dmg, {"source": source, "proc": true,"laser":true,"beam":true,"crit":timed_crit, "kx": cx * 0.3, "ky": sy * 0.3, "mul": mul})
			if is_finite(impact_distance): blaster_fx.impact(Vector2(ox,oy)+Vector2(cx,sy)*impact_distance,-Vector2(cx,sy),color,sus!=null)
			if sus != null and randf() < 0.5:
				var k := randf() * length
				part(x2 - cx * k, y2 - sy * k, randf_range(-30, 30), randf_range(-30, 30), 0.2, Color("#ff8a8a"), 2)
		else:
			var ptype := "bolt" if type == "laser" else type   # laser bolt: fastest projectile, red, no ricochet
			var sp := 620.0 if type == "bullet" or type=="repulsor" else (900.0 if ptype == "bolt" or type=="pulse" else (520.0 if type=="recall_disc" or type=="mirror" else 380.0))
			var r := Run.shot_radius(type, orb)*width_mult
			var pr := {"type": ptype, "x": ox, "y": oy, "vx": cx * sp, "vy": sy * sp, "r": r, "dmg": dmg, "mul": mul, "pierce": int(S.pierce),
				"life": D.range / sp * (1.6 if type == "razor" else 1.0), "hit": {}, "spin": 0.0, "bounces": 2 if type == "razor" else 0,
				"trail":PackedVector2Array([Vector2(ox,oy)]),"color":color,"source":source,"shot":i}
			pr["crit"]=timed_crit
			if type=="recall_disc":
				pr.life=10.0;pr.flight_left=D.range/sp;pr.returning=false;pr.pierce=1000000
			# point-blank sweep: shoulder -> muzzle
			var back := Vector2(ox - bx, oy - by).length()
			var near := enemies.filter(func(e):
				if not e.targetable(): return false
				var px: float = e.x - bx; var py: float = e.y - by; var proj := px * cx + py * sy
				var touching := not orb and touching_body(e, cx, sy)
				if tall_body(e): return touching or ShotGeometry.body_fraction(Vector2(bx,by),Vector2(bx,by)+Vector2(cx,sy)*back,EnemyView.hurt_shape(e),r) >= 0.0
				return touching or (proj > -e.r and proj < back + e.r and absf(px * sy - py * cx) <= r + e.r))
			near.sort_custom(func(p, q): return (p.x - bx) * cx + (p.y - by) * sy < (q.x - bx) * cx + (q.y - by) * sy)
			for e in near:
				pr.hit[e] = true; hit(e, dmg, {"source": source, "proc": true,"laser":type=="laser", "razor":type=="razor", "crit":timed_crit, "kx": cx * 0.4, "ky": sy * 0.4, "mul": mul})
				blaster_fx.impact(body_middle(e),-Vector2(cx,sy),color)
				if type == "razor": poof(e.x, e.y, Color("#c01828"), 3, 60, 2)
				if type == "repulsor": repulse(e, Vector2(cx, sy))
				pr.pierce -= 1
				if pr.pierce < 0: pr.life = 0.0; break
			if pr.life > 0: projs.append(pr)
	if sus != null: return
	if type == "pulse": snd("capshot")
	elif type == "recall_disc": snd("throw")
	elif type == "mirror": snd("shard")
	elif type == "repulsor": snd("punch")
	elif type == "laser":
		if not played_heavy_laser and (not S.beam or not Sfx.play_group("focused_laser")):
			if not Sfx.play_group("laser_" + _shot_frame_id(source)): snd("las")
	elif type == "bullet":
		var frame_id := _shot_frame_id(source)
		if frame_id == "repeater" and Sfx.play_group("light_shot"): return
		var frame_sound := frame_id == "rifle" and Sfx.play_group("heavy_shot")
		var muzzle_punch := Sfx.play_group("slug_muzzle", -3.0 if frame_sound else 0.0)
		if not frame_sound: frame_sound = Sfx.play_group("gun_" + frame_id, -7.0 if muzzle_punch else 0.0)
		if not frame_sound and not muzzle_punch: snd("bul")
	elif not Sfx.play_group("blade"): snd("raz")

## Repulsor ammo: every hit shoves the target back along the shot, through the palm shove's slide
## (stun, wind-up break, wall slams and crowd bumps). Heavy foes move less; bosses and vehicles hold.
func repulse(e: Enemy, direction: Vector2) -> void:
	if e.dead or e.ally or e.boss or e.vehicle or direction.length_squared() < 0.0001: return
	var cfg: Dictionary = Run.RULES.get("repulsor_ammo", {})
	var distance := float(cfg.get("push", 70.0)) * (float(cfg.get("heavy_share", Shove.HEAVY_SHARE)) if e.heavy else 1.0)
	if distance <= 0.0: return
	shove._send(e, direction.normalized(), distance, [])
	poof(e.x, e.y, Color("#9dc8ff"), 4, 70, 2.0)

## Point-blank rule: a foe pressed against the villain's body on the side the shot goes is always hit, even
## when it sits behind the shoulder/barrel line (small fast K9s used to hide there and chew through you).
const BODY_HIT_PAD := 8.0
const GUARD_PAD := 10.0   # the guard ring sits slightly outside the body, so shots break on it first
func touching_body(e: Enemy, cx: float, sy: float) -> bool:
	var dx: float = e.x - P.x; var dy: float = e.y - P.y
	var reach: float = P.r + e.r + BODY_HIT_PAD
	var d2 := dx * dx + dy * dy
	if d2 > reach * reach: return false
	return dx * cx + dy * sy >= -0.35 * sqrt(d2)   # in front of / beside the body, not behind it

func tall_body(e: Enemy) -> bool:
	var shape := EnemyView.hurt_shape(e); return not Vector2(shape.low).is_equal_approx(shape.high)
func body_middle(e: Enemy) -> Vector2:
	var shape := EnemyView.hurt_shape(e); return (Vector2(shape.low)+Vector2(shape.high))*0.5

## Bullets strike his drawn torso and legs, not only his shins. Slimmer than the art, so near misses miss.
func bullet_hits_player(at: Vector2, radius: float) -> bool:
	var nearest := Vector2(P.x,clampf(at.y,P.y-44.0*P.size_scale,P.y-11.0*P.size_scale))
	return at.distance_squared_to(nearest) < (radius+P.r)*(radius+P.r)

func _shot_muzzle(source: int, shot_index: int = -1) -> Vector2:
	if OrbArm.owns_source(source): return orb_arm.muzzle(shot_index)
	return villain.off_muzzle_global(shot_index) if source==OFF_HAND else villain.muzzle_global(source,shot_index)

func _refresh_beams() -> void:
	# Beam visuals stay on the rendered muzzle through walk bob, recoil, turns and hurt poses.
	# Only fire_gun applies damage; refreshing a fading pulse never applies another hit.
	for beam in beams:
		if beam.source==UNBOUND_SHOT or beam.get("microwave",false): continue
		var origin = _shot_muzzle(beam.source,beam.shot)
		var heading: float = orb_arm.heading if OrbArm.owns_source(beam.source) else (villain.off_aim if beam.source==OFF_HAND else villain.aim)
		var angle: float = heading + beam.angle_offset
		var direction = Vector2.from_angle(angle)
		var length = ray_len(origin.x,origin.y,direction.x,direction.y,beam.range)
		beam.x1 = origin.x; beam.y1 = origin.y
		beam.x2 = origin.x+direction.x*length; beam.y2 = origin.y+direction.y*length

func _sync_beam_views() -> void:
	var count = mini(beams.size(),128)
	while _beam_views.size()<count:
		var visual = BeamView.new(); beam_layer.add_child(visual); _beam_views.append(visual)
	for i in _beam_views.size():
		if i>=count: _beam_views[i].visible = false; continue
		var beam: Dictionary = beams[i]
		_beam_views[i].configure(Vector2(beam.x1,beam.y1),Vector2(beam.x2,beam.y2),beam.w,beam.col,beam.t/beam.m,time,Run.orb_stats if OrbArm.owns_source(beam.source) else Run.S)

func laser_charge_ratio(source: int = 0) -> float:
	var counts := Run.orb_counts if OrbArm.owns_source(source) else Run.CNT
	if counts.get("rhythm_capacitor",0)>0:
		return 1.0 if rhythm_ready(source) and float(rhythm_clock.get(source,0.0))>=rhythm_beat(source) else 0.0
	if counts.get("capacitor",0)==0 and counts.get("charge_capacitor",0)==0: return 0.0
	return clampf(float(laser_charge.get(source,0.0)) / CAPACITOR_TIME,0.0,1.0)

func rhythm_ready(source: int) -> bool:
	return rhythm_clock.has(source) and absf(float(rhythm_clock[source])-rhythm_beat(source))<=RHYTHM_WINDOW+0.000001

func rhythm_beat(source: int) -> float:
	# Slow frames must be ready to fire before the timing window opens.
	var rate: float = Run.orb_derived.cd if OrbArm.owns_source(source) else Run.D.cd
	var recovery: float=rate*(1.15 if source==OFF_HAND else (1.08 if source>0 or source<OrbArm.FIRST_SOURCE else 1.0))
	return maxf(RHYTHM_BEAT,recovery+RHYTHM_WINDOW)

func laser_charge_display(off := false) -> float:
	if off: return laser_charge_ratio(OFF_HAND)
	var charge := 0.0
	for i in Run.S.guns.size():
		if Run.S.guns[i]=="laser": charge = maxf(charge,laser_charge_ratio(i))
	return charge

func _fire_weapons(dt: float, firing: bool, firing_off: bool, blocked := false, main_trigger = null) -> void:
	weapon_fire.begin_frame(self,dt,main_trigger)
	microwave.begin_frame(dt)
	var events: Array = []
	var guns: Array = Run.S.guns
	var mode:=Run.capacitor_id()
	if mode!=_capacitor_mode:
		laser_charge.clear();rhythm_clock.clear();_charge_held.clear();_capacitor_mode=mode
	if blocked:laser_charge.clear();_charge_held.clear()
	var charging:=mode=="charge_capacitor"
	var rhythm:=mode=="rhythm_capacitor"
	for source in rhythm_clock:
		var before:=float(rhythm_clock[source]);rhythm_clock[source]=before+dt
		var beat:=rhythm_beat(source)
		if before<beat and rhythm_clock[source]>=beat:snd("capclick")
	if Run.CNT.get("capacitor",0)>0:
		for i in guns.size():
			if guns[i]=="laser" and not firing: laser_charge[i] = minf(CAPACITOR_TIME,float(laser_charge.get(i,0.0))+dt)
		if Run.build.off!=null and Run.build.off.get("kind","gun")=="gun" and Run.ammo_id(Run.build.off.ammo)=="laser" and not firing_off:
			laser_charge[OFF_HAND] = minf(CAPACITOR_TIME,float(laser_charge.get(OFF_HAND,0.0))+dt)
	elif not charging:
		for source in laser_charge.keys():
			if not OrbArm.owns_source(source): laser_charge.erase(source)
	for i in guns.size():
		if i == 0 and Run.has_primary_melee(): continue
		gun_cd[i] -= dt; gun_flashes[i] = maxf(0.0,gun_flashes[i]-dt)
		if guns[i] == "microwave": continue
		if guns[i]=="recall_disc":
			if firing and weapon_fire.main_pressed and not blocked:
				if weapon_fire.active_discs(self,i).is_empty():
					if gun_cd[i]<=0.0 and (i!=0 or weapon_fire.primary_ready(Run)):gun_cd[i]=Run.D.cd;events.append({"source":i,"type":"recall_disc","mul":1.0 if i==0 else 0.7,"sustain":null})
				else:weapon_fire.recall(self,i)
			continue
		if i==0 and not weapon_fire.primary_ready(Run):continue
		if guns[i]=="pulse" and not weapon_fire.main_pressed:continue
		if guns[i]=="hook": continue   # the grapple is driven by game/grapple.gd below
		if charging and guns[i]=="laser":
			if firing and not blocked:laser_charge[i]=minf(CAPACITOR_TIME,float(laser_charge.get(i,0.0))+dt)
			elif not blocked and _charge_held.get(i,false) and gun_cd[i]<=0.0:
				gun_cd[i]=Run.D.cd;gun_flashes[i]=0.06
				events.append({"source":i,"type":"laser","mul":1.0 if i==0 else 0.7,"sustain":null})
				if i==0:P.recoil=1.0;P.flash_t=0.06
			elif not firing:laser_charge[i]=0.0
			_charge_held[i]=firing and not blocked
		elif Run.S.sustain and guns[i]=="laser":
			if firing:
				var tick = not _main_trigger_held
				if tick: beam_tick[i] = 0.1
				else:
					beam_tick[i] -= dt
					tick = beam_tick[i]<=0.000001
					if tick: beam_tick[i] += 0.1
				events.append({"source":i,"type":"laser","mul":1.0 if i==0 else 0.7,"sustain":{"tick":tick}})
				gun_flashes[i] = 0.05
				if i==0: P.flash_t = 0.05; P.recoil = maxf(P.recoil,0.35)
				if tick: Controls.rumble(0.08,0.0,100)
		elif firing and gun_cd[i]<=0.0:
			gun_cd[i] = Run.D.cd*(1.0 if i==0 else 1.08); gun_flashes[i] = 0.06
			events.append({"source":i,"type":guns[i],"mul":1.0 if i==0 else 0.7,"sustain":null})
			if i==0: P.recoil = 1.0; P.flash_t = 0.06
			Controls.rumble(0.0,0.18,40)
	var rear_gun: bool = Run.build.off != null and Run.build.off.get("kind", "gun") == "gun"
	var rear_microwave: bool = rear_gun and Run.ammo_id(Run.build.off.ammo) == "microwave"
	if rear_gun and not rear_microwave:
		P.off_cd -= dt
		if Run.ammo_id(Run.build.off.ammo)=="recall_disc":
			if firing_off and weapon_fire.off_pressed and not blocked:
				if weapon_fire.active_discs(self,OFF_HAND).is_empty():
					if P.off_cd<=0.0:P.off_cd=Run.D.cd*1.15;events.append({"source":OFF_HAND,"type":"recall_disc","mul":0.7,"sustain":null})
				else:weapon_fire.recall(self,OFF_HAND)
		elif charging and Run.ammo_id(Run.build.off.ammo)=="laser":
			if firing_off and not blocked:laser_charge[OFF_HAND]=minf(CAPACITOR_TIME,float(laser_charge.get(OFF_HAND,0.0))+dt)
			elif not blocked and _charge_held.get(OFF_HAND,false) and P.off_cd<=0.0:
				P.off_cd=Run.D.cd*1.15;P.recoil2=1.0;P.flash_t2=0.06
				events.append({"source":OFF_HAND,"type":"laser","mul":0.7,"sustain":null})
			elif not firing_off:laser_charge[OFF_HAND]=0.0
			_charge_held[OFF_HAND]=firing_off and not blocked
		elif firing_off and P.off_cd<=0.0 and (Run.ammo_id(Run.build.off.ammo)!="pulse" or weapon_fire.off_pressed):
			P.off_cd = Run.D.cd*1.15; P.recoil2 = 1.0; P.flash_t2 = 0.06
			events.append({"source":OFF_HAND,"type":Run.ammo_id(Run.build.off.ammo),"mul":0.7,"sustain":null})
			Controls.rumble(0.12,0.0,40)
	# Set every recoil first, then sample the exact pose that will be rendered.
	_sync_villain()
	if not blocked and firing and guns[0] == "microwave" and weapon_fire.primary_ready(Run):
		if microwave.fire(self, dt, 0, P.aim, _shot_muzzle(0), villain.gun_back_global(0), 1.0):
			weapon_fire.spent_primary(Run)
	if not blocked and firing_off and rear_microwave:
		microwave.fire(self, dt, OFF_HAND, P.aim + PI, _shot_muzzle(OFF_HAND), villain.off_shoulder_global(), 0.7)
	if Run.has_hook():
		var hook_event: String = grapple.update(self,dt,firing,villain.muzzle_global(0),P.aim,Run.D)
		if hook_event=="launch": P.recoil = 1.0; P.flash_t = 0.06; gun_flashes[0] = 0.06; Controls.rumble(0.0,0.25,50)
		elif hook_event=="bite": Controls.rumble(0.25,0.35,90)
	elif grapple.is_out(): grapple.reset()
	for event in events:
		if event.source==0 and (event.sustain==null or event.sustain.tick):weapon_fire.spent_primary(Run)
		var fresh: bool=not _charge_held.get("rear_trigger",false) if event.source==OFF_HAND else not _main_trigger_held
		var timed_crit: bool=rhythm and event.type=="laser" and fresh and rhythm_ready(event.source)
		var origin = _shot_muzzle(event.source)
		var back = villain.off_shoulder_global() if event.source==OFF_HAND else villain.gun_back_global(event.source)
		fire_gun(event.type,P.aim+PI if event.source==OFF_HAND else P.aim,event.mul,origin.x,origin.y,event.sustain,back.x,back.y,event.source,timed_crit)
		if rhythm and event.type=="laser" and (event.sustain==null or event.sustain.tick):rhythm_clock[event.source]=0.0
	_charge_held["rear_trigger"]=firing_off
	_main_trigger_held = firing

func _melee_progress() -> float:
	return clampf(1.0-P.melee_t/P.melee_swing,0.0,1.0) if P.melee_t>0.0 else 0.0

func _melee_extension() -> float:
	return sin(_melee_progress()*PI) if P.melee_t>0.0 else 0.0

## Arm angle shown on the villain: arc weapons sweep across their arc during the swing.
func _melee_pose_aim() -> float:
	return P.melee_aim + (_melee_progress()-0.5)*P.melee_arc

const MELEE_COLORS := {"knife":"#e8eef4","katana":"#ff5ad0","whip":"#7df9ff"}

## An installed blade swings at nearby enemies and waits out its own cooldown.
func _update_melee(dt: float) -> void:
	P.melee_cd = maxf(0.0,P.melee_cd-dt)
	var spec: Dictionary = Run.melee_spec()
	if spec.is_empty(): P.melee_t = 0.0; _secondary_blade_previous = {}; return
	var origin = villain.off_shoulder_global()
	if P.melee_t>0.0:
		var remaining := maxf(0.0,P.melee_t-dt)
		P.melee_t = maxf(0.000001,remaining)
		_sync_villain()
		var current: Dictionary = villain.rig.melee_sample(false)
		var samples := MeleeMotion.sweep(_secondary_blade_previous,current)
		_record_blade_trail(spec,samples,false)
		_sweep_melee_damage(spec,samples,_secondary_swing_hits)
		_secondary_blade_previous = current
		P.melee_t = remaining
	elif P.melee_cd<=0.0:
		var target := _melee_target(origin,float(spec.reach)+14.0)
		if target!=null:
			P.melee_aim = (Vector2(target.x,target.y)-origin).angle()
			P.melee_swing = float(spec.swing); P.melee_arc = float(spec.arc)
			P.melee_t = P.melee_swing; P.melee_cd = float(spec.cd)
			_secondary_swing_hits.clear()
			_sync_villain(); _secondary_blade_previous = villain.rig.melee_sample(false)
			snd({"knife":"stab","katana":"slash","whip":"whip"}[spec.kind])

func _update_primary_melee(dt: float) -> void:
	_primary_swing_sound_cd = maxf(0.0,_primary_swing_sound_cd-dt)
	for id in _primary_hit_cooldowns.keys():
		_primary_hit_cooldowns[id] -= dt
		if _primary_hit_cooldowns[id] <= 0.0: _primary_hit_cooldowns.erase(id)
	var spec := Run.primary_melee_spec()
	if spec.is_empty(): _primary_blade_previous = {}; return
	_sync_villain()
	var current: Dictionary = villain.rig.melee_sample(true)
	if not _primary_blade_previous.is_empty():
		var turn := absf(wrapf(current.angle-_primary_blade_previous.angle,-PI,PI)) / maxf(dt,0.00001)
		if turn >= MeleeMotion.CUT_SPEED and P.disguise_t <= 0.0:
			if _primary_swing_sound_cd <= 0.0:
				snd({"knife":"stab","katana":"slash","whip":"whip"}[spec.kind]); _primary_swing_sound_cd = maxf(0.14,float(spec.cd))
			var samples := MeleeMotion.sweep(_primary_blade_previous,current)
			_record_blade_trail(spec,samples,true)
			_sweep_melee_damage(spec,samples,_primary_hit_cooldowns,true)
	_primary_blade_previous = current

func _record_blade_trail(spec: Dictionary, samples: Array, primary: bool) -> void:
	for i in range(1,samples.size()):
		var previous: PackedVector2Array = samples[i-1]; var current: PackedVector2Array = samples[i]
		if previous[previous.size()-1].distance_squared_to(current[current.size()-1]) < 0.02: continue
		utility_fields.append({"kind":"slash","weapon":spec.kind,"primary":primary,"previous":previous,"current":current,
			"time":MeleeMotion.TRAIL_LIFE,"life":MeleeMotion.TRAIL_LIFE,"col":Color(MELEE_COLORS[spec.kind])})

## Substeps follow the same centerline as the rendered blade, including fast, low-FPS cuts.
func _sweep_melee_damage(spec: Dictionary, samples: Array, struck: Dictionary, primary := false) -> void:
	if samples.is_empty(): return
	var limit := int(spec.targets) if primary else maxi(0,int(spec.targets)-struck.size())
	if limit <= 0: return
	var origin: Vector2 = villain.shoulder_global() if primary else villain.off_shoulder_global()
	var victims: Array = []
	for enemy in live_foes():
		if enemy.civ or struck.has(enemy.get_instance_id()): continue
		var point := Vector2(enemy.x,enemy.y)
		if origin.distance_to(point) > float(spec.reach)+enemy.r+20.0+(50.0 if tall_body(enemy) else 0.0): continue
		var contact := false
		var shape := EnemyView.hurt_shape(enemy)
		for path in samples:
			for j in range(path.size()-1):
				if ShotGeometry.body_fraction(path[j],path[j+1],shape,2.0) >= 0.0:
					contact = true; break
			if contact: break
		if not contact: continue
		var delta := point-origin; var distance := delta.length()
		if ray_len(origin.x,origin.y,delta.normalized().x,delta.normalized().y,distance) < distance-0.01: continue
		victims.append([distance,enemy])
	victims.sort_custom(func(a,b): return a[0]<b[0])
	var color := Color(MELEE_COLORS[spec.kind])
	for pair in victims.slice(0,limit):
		var enemy: Enemy = pair[1]; var point := Vector2(enemy.x,enemy.y)
		struck[enemy.get_instance_id()] = float(spec.cd) if primary else 1.0
		hit(enemy,float(spec.dmg)+Run.D.dmg*float(spec.scale),{"col":color,"proc":true})
		if not enemy.heavy:
			var push := (point-origin).normalized()*float(spec.knock); enemy.kx += push.x; enemy.ky += push.y
		if spec.has("stun") and not enemy.boss and not enemy.dead: enemy.time_lock = maxf(enemy.time_lock,float(spec.stun))
		blaster_fx.impact(point,(origin-point).normalized(),color)
	if not victims.is_empty(): snd("thud"); Controls.rumble(0.2,0.1,50)

func _melee_target(origin: Vector2, max_d: float) -> Enemy:
	var best: Enemy = null; var best_d := max_d*max_d
	for e in enemies:
		if not e.targetable() or e.civ: continue
		var point := Vector2(e.x,e.y)
		var d := origin.distance_squared_to(point)
		if d>=best_d: continue
		var delta := point-origin; var distance := sqrt(d)
		if ray_len(origin.x,origin.y,delta.normalized().x,delta.normalized().y,distance)<distance-0.01: continue
		best_d = d; best = e
	return best

## Swing trail: a crescent for blades, a crackling line for the whip.
func _draw_slash(g: Node2D, field: Dictionary, fade: float) -> void:
	MeleeMotion.draw_trail(g,field,fade)

func _update_helmet(dt: float) -> void:
	if Run.CNT.get("tesla_helmet", 0) == 0: return
	P.helmet_cd = maxf(0, P.helmet_cd - dt)
	if P.helmet_cd > 0: return
	var candidates := enemies.filter(func(e): return e.targetable() and not e.civ and Vector2(e.x - P.x, e.y - P.y).length_squared() <= 110.0 * 110.0)
	var origin := Vector2(P.x, P.y)
	var source := villain.anchor("helmet")
	var previous: Enemy = null
	var used := false
	for jump in 3:
		var target: Enemy = null; var distance := INF
		for e in candidates:
			var point := Vector2(e.x, e.y); var d := origin.distance_to(point)
			if d < distance and (jump == 0 or d <= 80) and nav.clear_segment(origin, point, 0): target = e; distance = d
		if target == null: break
		candidates.erase(target)
		var arc := add_lightning_arc(source, Vector2(target.x, target.y - 10), Color("#90dfff"), 0.18)
		arc.merge({"helmet": jump == 0, "from_enemy": weakref(previous) if previous != null else null, "to_enemy": weakref(target)})
		hit(target, 3.0, {"col":Color("#9cdeff"), "element":"lightning"})
		origin = Vector2(target.x, target.y); source = origin - Vector2(0, 10); previous = target; used = true
	if used: P.helmet_cd = 1.5; snd("zap")

## Only the visual endpoints follow their actors; damage is applied once at discharge.
func _refresh_helmet_arcs() -> void:
	for arc in arcs:
		if not arc.has("helmet"): continue
		if arc.helmet:
			var source := villain.anchor("helmet")
			arc.x1 = source.x; arc.y1 = source.y
		elif arc.from_enemy != null:
			var source = arc.from_enemy.get_ref()
			if is_instance_valid(source): arc.x1 = source.x; arc.y1 = source.y - 10.0
		var target = arc.to_enemy.get_ref()
		if is_instance_valid(target): arc.x2 = target.x; arc.y2 = target.y - 10.0

func _update_utility(dt: float) -> void:
	for kind in Run.arm_cooldowns: Run.arm_cooldowns[kind] = maxf(0.0,Run.arm_cooldowns[kind]-dt)
	if Run.build.off==null: return
	var kind: String = Run.build.off.get("kind","gun")
	if kind=="gun" or Run.arm_cooldowns.get(kind,1.0)>0.0: return
	var recharge := Run.GearQuality.cooldown_scale(Run.item_quality(Run.mounted_arm_id())) * Run.status_recharge_scale(kind)
	if kind=="seeker_rack":
		if BossAbilities.launch_rockets(self): Run.arm_cooldowns[kind] = 5.0 * recharge
		return
	if kind in RAY_TURRETS:
		if _fire_ray_turret(kind): Run.arm_cooldowns[kind] = RAY_TURRETS[kind].cd * recharge
		return
	var center = Vector2(P.x,P.y)
	var radius = 240.0 if kind=="time_freeze" else 140.0*sqrt(Run.S.boomMul)
	if nearest_foe(P.x,P.y,radius)==null and not Controls.firing_off(): return
	if kind=="time_freeze":
		Run.arm_cooldowns[kind] = 15.0 * recharge
		for enemy in live_foes():
			if center.distance_to(Vector2(enemy.x,enemy.y))<=radius+enemy.r: enemy.time_lock = maxf(enemy.time_lock,1.0 if enemy.boss else 2.8)
		for bullet in ebul:
			if center.distance_to(Vector2(bullet.x,bullet.y))<=radius: bullet.time_lock = 2.8
		utility_fields.append({"kind":kind,"position":center,"radius":radius,"time":2.8,"life":2.8})
		snd("frz")
	else:
		Run.arm_cooldowns[kind] = 12.0 * recharge
		explode(P.x,P.y,(24.0+Run.D.dmg)*Run.S.boomMul,radius,Color("#ff8060"))
		utility_fields.append({"kind":kind,"position":center,"radius":radius,"time":0.45,"life":0.45})
	Controls.rumble(0.35,0.45,180)


# =============== SPAWNING ===============
func pick_type() -> String:
	var w := Run.wave; var tbl := []; var tot := 0.0
	for row in Run.SPAWN_TABLE:
		var wt: float = (row[1] + row[3] * w) if w + int(Run.tier("unlock")) >= row[2] else 0.0
		var themes: Array = Run.ET[row[0]].get("themes", [])
		if not themes.is_empty() and not themes.has(level): wt = 0.0
		var limit := int(Run.ET[row[0]].get("max_alive", 9999))
		var present := enemies.filter(func(e): return not e.dead and e.type == row[0]).size() + markers.filter(func(m): return m.type == row[0]).size()
		if present >= limit: wt = 0.0
		tbl.append([row[0], wt]); tot += wt
	var r := randf() * tot
	for t in tbl:
		r -= t[1]
		if t[1] > 0.0 and r <= 0: return t[0]
	return "cop"

## A free spot in the arena at least `radius_min` from the villain (index.html spawnGroup).
func _outside_spawn(radius_min: float = 260.0) -> Vector2:
	if heist.active: return heist.spawn_point(self, radius_min)
	var point := Vector2(P.x, P.y)
	for attempt in 40:
		point = Vector2(randf_range(60, AW - 60), randf_range(60, AH - 60))
		if point.distance_squared_to(Vector2(P.x, P.y)) >= radius_min * radius_min and not in_wall(point.x, point.y, 28) and not in_locked_room(point.x, point.y): return point
	return point

## The street is far larger than the view: keep the fight near the villain instead of across the map.
func _street_spawn(approach: float = INF) -> Vector2:
	for attempt in 40:
		var angle: float
		if is_finite(approach) and attempt < 6:
			angle = approach + _wave_position_rng.randf_range(-1.1, 1.1)
		else:
			angle = _wave_position_rng.randf_range(0.0, TAU) if arena_run else randf() * TAU
		var distance := randf_range(340.0, 720.0) if not arena_run else _wave_position_rng.randf_range(340.0, 720.0)
		var point := Vector2(P.x, P.y) + Vector2.from_angle(angle) * distance
		if point.x < 60 or point.y < 60 or point.x > AW - 60 or point.y > AH - 60 or in_wall(point.x, point.y, 28) or in_locked_room(point.x, point.y): continue
		return point
	return _outside_spawn()

const ENEMY_SPAWN_SPACING := 220.0

func _enemy_spawn_clearance(point: Vector2) -> float:
	var clearance := INF
	for marker in markers:
		clearance = minf(clearance, point.distance_to(Vector2(marker.x,marker.y)))
	for enemy in enemies:
		if not enemy.dead and not enemy.civ and not enemy.ally: clearance = minf(clearance, point.distance_to(Vector2(enemy.x,enemy.y)))
	return clearance

func _spread_enemy_spawn(radius: float, approach: float = INF) -> Vector2:
	var best := Vector2.INF
	var best_clearance := -1.0
	for attempt in 80:
		var candidate := _street_spawn(approach if attempt < 8 else INF) if studio_waves else _outside_spawn()
		candidate = candidate.clamp(Vector2.ONE*(radius+5.0),Vector2(AW-radius-5.0,AH-radius-5.0))
		if in_wall(candidate.x,candidate.y,radius+3.0) or candidate.distance_to(Vector2(P.x,P.y)) <= 230.0: continue
		var clearance := _enemy_spawn_clearance(candidate)
		if clearance > best_clearance: best = candidate; best_clearance = clearance
		if clearance >= ENEMY_SPAWN_SPACING: return candidate
	# In a crowded arena, retain the spawn count at the widest valid gap found.
	return best

func spawn_group() -> void:
	if sandbox(): return
	var cap := 30 + Run.wave * 5
	var room := cap - enemies.filter(func(enemy): return not enemy.dead).size() - markers.size()
	if room <= 0: return
	var count := (_wave_spawn_rng.randi_range(1, 3) if arena_run else randi_range(1, 3)) + floori(Run.wave / 4.0)
	var type := Roster.pick(self, Run.wave, _wave_spawn_rng, _wave_pattern.weights) if arena_run else ("cop" if studio_waves else pick_type())
	if type.is_empty(): return
	count = mini(room, mini(count, int(Run.ET[type].get("group_size", 99))))
	var specialist_count := count
	var approach := INF
	if arena_run:
		count = mini(count, Roster.remaining(self, type))
		specialist_count = count
		if type != "cop" and count > 1 and roster_spawned.has(type) and _wave_spawn_rng.randf() < float(_wave_pattern.escort):
			specialist_count = ceili(count * 0.5)
			count = mini(count, specialist_count + Roster.remaining(self, "cop"))
		if _wave_pattern.directed: approach = _wave_position_rng.randf_range(0.0, TAU)
	for i in count:
		var unit_type := type if i < specialist_count else "cop"
		if type == "swat_shield" and i > 0 and not arena_run: unit_type = "swat"
		var radius := float(Run.ET[unit_type].r)
		var pos := _spread_enemy_spawn(radius, approach)
		if pos.is_finite():
			roster_spawned[unit_type]=true
			var warning := 1.3 if radius > 25 else 0.9
			markers.append({"x": pos.x, "y": pos.y, "t": warning, "duration": warning, "type": unit_type})
			if unit_type=="det":_arena_detective_spawned=true
			if unit_type=="k9":_arena_dog_spawned=true
			if unit_type=="swat_shield":_arena_swat_spawned=true

func _next_spawn_delay() -> float:
	var interval := maxf(0.5, 1.7 - Run.wave * 0.06) / Run.spawn_mult()
	if not arena_run: return interval * randf_range(0.7, 1.3)
	var cadence: Array = _wave_pattern.cadence
	var beat := float(cadence[_cadence_step % cadence.size()])
	_cadence_step += 1
	if Run.wave == 1: beat = lerpf(1.0, beat, 0.55)
	return interval * beat * _wave_spawn_rng.randf_range(0.88, 1.12)

# =============== UPDATE ===============
func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	if state == "over": return
	dt = juice.scale_dt(dt)
	time += dt
	ironclad_title_t=maxf(0.0,ironclad_title_t-dt)
	surge_title_t=maxf(0.0,surge_title_t-dt)
	mirage_title_t = maxf(0.0, mirage_title_t - dt)
	if banner_t > 0: banner_t -= dt
	lights.begin()
	if state == "clear":
		clear_t -= dt
		for p in pickups:
			p.age = p.get("age", 0.0) + dt
			if p.has("blueprint"):
				if Vector2(P.x - p.x, P.y - p.y).length() < 24: _collect_blueprint(p)
				continue
			var dv := Vector2(P.x - p.x, P.y - p.y); var d := maxf(0.001, dv.length())
			p.x += dv.x / d * 700 * dt; p.y += dv.y / d * 700 * dt
			if d < 16:
				if p.has("intel"): _collect_intel(p)
				else: gain_scrap(p.v); p.v = 0.0
		pickups = pickups.filter(func(p): return not p.get("collected", false) and (p.has("blueprint") or p.has("intel") or p.v > 0))
		_update_fx(dt); _sync(dt)
		if clear_t <= 0:
			for p in pickups:
				if p.has("intel"): _collect_intel(p)
				elif not p.has("blueprint"): gain_scrap(p.v)
			for c in crates: gain_scrap(c.v)
			pickups = pickups.filter(func(p): return p.has("blueprint")); crates.clear()
			if not Run.intel.bank_pending(int(Run.RULES.intel.get("wave_clear", 1))):
				push_warning("Could not bank this round's Science.")
			var secured: Array = Run.unlocks.bank_pending()
			if not secured.is_empty():
				banner_txt = "🔬 BLUEPRINT SECURED: %s · fund it with Science" % ", ".join(secured.map(Run.part_name)); banner_t = 2.5
			state = "done"; cleared.emit()
		return
	if state != "play": return
	_update_play(dt)
	if state == "play" or state == "clear": _update_fx(dt)
	_sync(dt)

func _update_play(dt: float) -> void:
	preload("res://game/witch_boss.gd").update(self,dt)
	if teleport_arrival!=null and teleport_arrival.active:
		teleport_arrival.tick(self,dt);return
	var S := Run.S; var D := Run.D
	if sandbox(): _update_sparring(dt)
	if not sandbox() and not opening_mission: wave_t = maxf(0.0,wave_t-dt)
	if siren_t > 0: siren_t -= dt
	if not sandbox() and not opening_mission and wave_t <= 0 and not required_boss_pending():
		wave_t = 0
		var escaped: Array = enemies.filter(func(e): return e.boss and not e.dead)
		end_wave()
		if not escaped.is_empty(): banner_txt = escaped[0].hero_name + " ESCAPED!"; banner_t = 2.0
		heist.timeout(self)
		site_heist.timeout(self)
		return
	if heist.update(self, dt): return
	bank_vault.update(self, dt)
	SceneryDamage.tick(self, dt)
	if state != "play": return
	var surge_overtime := arena_run and Run.wave == 10 and wave_t <= 0.0
	heal_budget = minf(6.0, heal_budget + dt * 4.0)
	# ---- movement: left stick or WASD ----
	var primary_melee := Run.has_primary_melee()
	var mv := Controls.move_vec()
	var rs := Controls.aim_stick()
	var twin := Run.orb_mounted()
	var gamepad_twin: bool = twin and Controls.aim_src == "pad"
	var main_trigger: bool = mv != Vector2.ZERO if gamepad_twin else Controls.firing()
	var orb_trigger: bool = twin and (rs != Vector2.ZERO if gamepad_twin else Controls.firing_off())
	var firing := main_trigger and not primary_melee
	var rear_firing: bool = Controls.firing_off() and Run.build.off != null and Run.build.off.get("kind","gun") == "gun"
	rear_firing = rear_firing or orb_trigger
	# The primary blade follows the stick itself, with a bounded turn rate like twinStick.
	var ang := P.aim
	if twin:
		if mv != Vector2.ZERO: ang = mv.angle()
		if rs != Vector2.ZERO: orb_arm.heading = rs.angle()
		elif not gamepad_twin:
			orb_arm.heading = (get_global_mouse_position() - villain.off_shoulder_global()).angle()
	elif rs != Vector2.ZERO: ang = rs.angle()
	elif Controls.aim_src == "mouse":
		var delta := get_global_mouse_position() - villain.shoulder_global()
		if not primary_melee or delta.length_squared() > 64.0: ang = delta.angle()
	var da := wrapf(ang - P.aim, -PI, PI)
	var aim_step := clampf(da,-MeleeMotion.TURN_SPEED*dt,MeleeMotion.TURN_SPEED*dt) if primary_melee else da * (1.0 if twin else minf(1.0,dt*20.0))
	P.primary_swinging = primary_melee and absf(aim_step) / maxf(dt,0.00001) >= MeleeMotion.CUT_SPEED
	var move_from := Vector2(P.x,P.y)
	var ml := minf(1.0, mv.length()); P.moving = ml > 0.0
	# Any deliberate action ends the disguise before that action is evaluated.
	if P.disguise_t>0.0 and (main_trigger or rear_firing or P.primary_swinging or Input.is_action_pressed("dash") or Input.is_action_pressed("shove") or Input.is_action_just_pressed("boss_action") or Input.is_action_just_pressed("consume") or Input.is_action_pressed("detonate")):
		consumables.break_disguise(self)
	# X and Y each fire their equipped ability; D-up / E swaps what sits on X.
	if Input.is_action_just_pressed("consume_cycle"): Run.cycle_ability_x()
	if Input.is_action_just_pressed("consume"): use_ability_slot("x")
	if Input.is_action_just_pressed("boss_action"): use_ability_slot("y")
	guard.update(dt)
	var acting := not boss_move.is_empty()
	BossAbilities.update_action(self,dt)
	if Input.is_action_just_pressed("dash"): dash.press()
	if Input.is_action_just_pressed("shove"): shove.press()
	var dashing: bool = dash.update(self,dt,mv,P.aim,Input.is_action_pressed("dash"),firing or rear_firing)
	if dashing: firing = false; rear_firing = false; P.primary_swinging = false
	if ml > 0.0 and not acting and not dashing:
		var k := ml * (0.55 if P.slow_t > 0 else 1.0)
		if dash.sprinting: k *= PhaseDash.SPRINT
		if not firing and not rear_firing and not P.primary_swinging: k *= 1.1
		P.x += mv.normalized().x * k * D.speed * dt; P.y += mv.normalized().y * k * D.speed * dt
		P.walk += dt * 10.0 * k * (D.speed / 150.0); P.idle_t = 0.0
	else: P.idle_t += dt
	P.x = clampf(P.x, 28, AW - 28); P.y = clampf(P.y, 28, AH - 28)
	if not walls.is_empty(): collide_walls(P, P.r)
	P.move_velocity=(Vector2(P.x,P.y)-move_from)/maxf(dt,0.00001)
	if P.inv > 0: P.inv -= dt
	preload("res://game/surge_fire.gd").update(self,dt,move_from,dashing)
	if P.slow_t > 0: P.slow_t -= dt
	P.hp = minf(D.maxHp, P.hp + S.regen * dt)
	consumables.tick(self, dt, firing or rear_firing or P.primary_swinging)
	P.firing_t = 0.2 if firing or P.primary_swinging else P.firing_t - dt
	P.aim += aim_step
	shove.update(self,dt,Run,dashing or acting or P.disguise_t > 0.0,ang)
	# Shove or shoot, never both. Holding fire resumes when the arm is back.
	var shoving: bool = shove.active()
	if shoving: firing = false; rear_firing = false; P.firing_t = 0.0; P.primary_swinging = false
	P.recoil = maxf(0.0, P.recoil - dt * 9.0); P.flash_t -= dt
	if P.zap_t > 0: P.zap_t -= dt
	_update_reactions(dt)
	if state != "play": return
	P.recoil2 = maxf(0.0,P.recoil2-dt*9.0); P.flash_t2 -= dt
	var firing2 = Run.build.off!=null and Run.build.off.get("kind","gun")=="gun" and (Controls.firing_off() or firing) and not dashing and not shoving
	P.firing2_t = 0.2 if firing2 else P.firing2_t-dt
	var blocked := dashing or shoving or acting or P.disguise_t > 0.0
	_fire_weapons(dt,firing,firing2,blocked,main_trigger)
	orb_arm.tick(self,dt,orb_trigger,blocked)
	microwave.finish_frame()
	_update_primary_melee(dt)
	if P.disguise_t <= 0.0: _update_melee(dt)
	_update_stomps()
	_update_ice(dt)
	if P.disguise_t <= 0.0: _update_utility(dt)
	if P.disguise_t <= 0.0: _update_helmet(dt)
	# ---- orbs ----
	orb_a += dt * 3.0
	if S.orbs:
		for i in int(S.orbs):
			var a: float = orb_a + i * TAU / S.orbs; var ox := P.x + cos(a) * 62; var oy := P.y + sin(a) * 62
			for e in enemies.duplicate():
				if not e.targetable() or e.orb_cd > 0: continue
				if (e.x - ox) * (e.x - ox) + (e.y - oy) * (e.y - oy) < (12 + e.r) * (12 + e.r):
					e.orb_cd = 0.45; hit(e, 6.0 + D.dmg * 0.45, {"col": Color("#b4ff3c")})
	# ---- moon laser ----
	if S.moon:
		moon_t -= dt
		if moon_t <= 0:
			moon_t = 3.0 / S.moon; var fs := live_foes()
			if fs.size() > 0:
				var e: Enemy = fs.pick_random(); strikes.append({"x": e.x, "y": e.y, "t": 0.55, "done": false, "fade": 0.0})
	for s in strikes:
		s.t -= dt
		if s.t <= 0 and not s.done:
			s.done = true; s.fade = 0.3; shake = maxf(shake, 5); snd("moon"); Controls.rumble(0.3, 0.5, 150)
			blast_visual(Vector2(s.x, s.y), 55.0, Color("#fff6a0"), &"metal")
			for e in enemies.duplicate():
				if e.targetable() and (e.x - s.x) * (e.x - s.x) + (e.y - s.y) * (e.y - s.y) < (55 + e.r) * (55 + e.r): hit(e, 30.0 + D.dmg * 4.0, {"col": Color("#fff6a0")})
		if s.done: s.fade -= dt
	strikes = strikes.filter(func(s): return not s.done or s.fade > 0)
	# ---- mines ----
	if mines.size() > 0: mine_t += dt
	else: mine_t = 0.0
	if Input.is_action_just_pressed("detonate") and mines.size() > 0: detonate()
	if opening_mission:
		opening_mission.update(self,dt)
		if state != "play": return
	elif not sandbox():
		site_heist.update(self, dt)
		if state != "play": return
		# ---- spawning ----
		spawn_t -= dt
		if spawn_t <= 0 and not surge_overtime:
			spawn_t = _next_spawn_delay()
			spawn_group()
		if (not studio_waves or arena_run) and boss_spec() != null and boss == null and wave_t < wave_dur - 3 and not enemies.any(func(e): return e.boss) and not P.boss_spawned:
			P.boss_spawned = true
			var entry := Vector2(AW - 150.0 if P.x < AW / 2.0 else 150.0, AH / 2.0)
			if level == "isotope_elevator": entry = arena_level.objective_site.boss_entry
			elif level == "isotope_lab" and Run.wave == int(Run.RULES.finale.to): entry = SiteHeist.Lab.ISOTOPE + Vector2(0, 60)   # Sandra appears at the empty isotope cradle
			markers.append({"x": entry.x, "y": entry.y, "t": 1.4, "type": "boss"})
		# ---- civilians wander in, panic, drop cash when hit and escape at the edges ----
		if arena_run: _update_civilians(dt)
		elif not studio_waves:
			civ_t -= dt
			if civ_t <= 0:
				civ_t = randf_range(4, 8)
				if enemies.filter(func(e): return e.civ and not e.dead).size() < 6:
					var n := randi_range(1, 2); var x := 0.0; var y := 0.0; var tr := 0
					while true:
						var point = _outside_spawn(300); x = point.x; y = point.y; tr += 1
						if Vector2(x - P.x, y - P.y).length() >= 300 or tr >= 20: break
					for i in n: make_enemy("civ", x + randf_range(-30, 30), y + randf_range(-30, 30))
	for nv in novas:
		nv.r += 320 * dt
		if not nv.hit and absf(Vector2(P.x - nv.x, P.y - nv.y).length() - nv.r) < 16:
			nv.hit = true; hurt_player(nv.dmg); P.slow_t = 2.5; add_num(P.x, P.y - 36, "FROZEN!", Color("#9ef0ff"), true)
	novas = novas.filter(func(nv): return nv.r < nv.max)
	if not sandbox():
		for m in markers:
			m.t -= dt
			if m.t <= 0:
				var e := make_enemy(m.type, m.x, m.y)
				if e.boss: boss = e; Controls.rumble(0.5, 0.8, 300)
				poof(m.x, m.y, Color("#4a6ad8"), 6, 60)
		markers = markers.filter(func(m): return m.t > 0)
	# ---- plutonium crates ----
	if not sandbox() and not opening_mission and not surge_overtime:
		crate_t -= dt
		if crate_t <= 0:
			crate_t = randf_range(10, 16); var x := 0.0; var y := 0.0; var tr := 0
			while true:
				var point = _outside_spawn(120); x = point.x; y = point.y; tr += 1
				if not in_wall(x,y,24) or tr >= 30: break
			crates.append({"x": x, "y": y, "v": 4 + Run.wave, "t": 0.0, "got": false})
	for c in crates:
		c.t += dt
		if (c.x - P.x) * (c.x - P.x) + (c.y - P.y) * (c.y - P.y) < 30 * 30:
			c.got = true; gain_scrap(c.v); P.hp = minf(D.maxHp, P.hp + D.maxHp * 0.15)
			add_num(c.x, c.y - 20, "+%d ⚙  +HP" % c.v, Color("#b4ff3c"), true); snd("crate"); Controls.rumble(0.2, 0.2, 80)
	crates = crates.filter(func(c): return not c.got)
	_update_enemies(dt)
	if state != "play": return
	_update_projs(dt)
	# ---- enemy bullets ----
	for b in ebul:
		if b.t <= 0.0: continue
		if b.get("seeker",false): Viper.update_missile(self,b,dt); continue
		if b.get("reflected",false): Reflect.travel(self,b,dt); continue
		if b.get("time_lock",0.0)>0.0: b.time_lock = maxf(0.0,b.time_lock-dt); continue
		var old := Vector2(b.x, b.y)
		b.x += b.vx * dt; b.y += b.vy * dt; b.t -= dt
		var motion := Vector2(b.x, b.y) - old
		var wall_distance := ray_len(old.x, old.y, motion.normalized().x, motion.normalized().y, motion.length())
		if wall_distance < motion.length() - 0.001:
			var impact := old + motion.normalized() * wall_distance
			if not b.has("blast"):
				_damage_prop_ray(old, Vector2(b.x, b.y), b.dmg, "laser" if b.get("zap", false) else "bullet", 1.0, false)
				blaster_fx.impact(impact, -motion.normalized(), b.get("col", Color("#ffd76a")))
			b.x = impact.x; b.y = impact.y; b.t = 0.0
		if b.t > 0.0 and guard.active() and bullet_hits_player(Vector2(b.x,b.y),b.r+GUARD_PAD):
			# The guard shatters the shot; a rocket still bursts, but hurt_player is blocked too.
			b.t = 0.0; guard.block(self, Vector2(b.x,b.y))
		elif b.t > 0.0 and not dash.safe() and bullet_hits_player(Vector2(b.x,b.y),b.r):
			b.t = 0.0
			if not b.has("blast"): hurt_player(b.dmg)
			if b.get("slow", false): P.slow_t = 1.5
			if b.get("zap", false): P.zap_t = 0.6
			if b.has("poison"):P.poison_t=maxf(P.poison_t,3.0);P.poison_dps=maxf(P.poison_dps,float(b.poison))
		if b.t <= 0.0 and b.has("blast"):
			SceneryDamage.blast(self, Vector2(b.x, b.y), b.dmg, b.blast)
			blast_visual(Vector2(b.x, b.y), b.blast, Color("#ffbd68"), &"metal")
			poof(b.x, b.y, Color("#ffb35c"), 18, 180); snd("boom"); shake = maxf(shake, 4.0)
			var delta := Vector2(P.x - b.x, P.y - b.y)
			if delta.length() < b.blast + P.r and nav.clear_segment(Vector2(b.x,b.y), Vector2(P.x,P.y),0): hurt_player(b.dmg)
	ebul = ebul.filter(func(b): return b.t > 0 and b.x > 0 and b.y > 0 and b.x < AW and b.y < AH)
	# ---- pickups ----
	for p in pickups:
		if p.has("blueprint"):
			p.age = p.get("age", 0.0) + dt
			if Vector2(P.x - p.x, P.y - p.y).length() < 24: _collect_blueprint(p)
			continue
		p.x += p.vx * dt; p.y += p.vy * dt; p.vx *= 0.9; p.vy *= 0.9; p.age = p.get("age", 0.0) + dt
		var dx: float = P.x - p.x; var dy: float = P.y - p.y; var d := maxf(0.001, sqrt(dx * dx + dy * dy))
		if d < D.pickup: p.mag = true
		if p.get("mag", false):
			var sp: float = 420.0 + (D.pickup - d) * 2.0; p.x += dx / d * sp * dt; p.y += dy / d * sp * dt
		if d < 16:
			if p.has("intel"): _collect_intel(p)
			else: gain_scrap(p.v); p.v = 0.0; snd("cash" if p.has("cash") else "pick")
	pickups = pickups.filter(func(p): return not p.get("collected", false) and (p.has("blueprint") or p.has("intel") or p.v>0))

func _note_ironclad_research(e: Enemy) -> void:
	if arena_run and not sandbox() and Run.wave == 5 and e.boss and e.hero == "ironclad":
		var discoveries := Run.note_ironclad_progress(1.0 - maxf(0.0, e.hp) / maxf(1.0, e.max_hp))
		if not discoveries.is_empty():
			pickups = pickups.filter(func(p): return not p.has("blueprint") or not discoveries.has(_blueprint_key(p)))
			banner_txt = "FOCUSED EMITTER BLUEPRINT · CLEAR THE WAVE TO SECURE IT"
			banner_t = 3.0

func _update_enemies(dt: float) -> void:
	for e in enemies.duplicate():
		if e.dead: continue
		e.gfx.airborne_move=false
		e.px = e.x; e.py = e.y
		if not e.boss and not e.ally and Vector2(e.x-P.x,e.y-P.y).length_squared()>1800.0*1800.0:
			e.dead = true; continue
		e.tick(dt)
		_note_ironclad_research(e)
		if state != "play": return
	# separation
	var list := enemies
	for i in list.size():
		var a := list[i]
		if a.dead or a.air>0.0: continue
		for j in range(i + 1, list.size()):
			var b := list[j]
			if b.dead or b.air>0.0: continue
			var dx := b.x - a.x; var dy := b.y - a.y; var rr := a.r + b.r
			if absf(dx) > rr or absf(dy) > rr: continue
			var d2 := dx * dx + dy * dy
			if d2 >= rr * rr or d2 == 0: continue
			var d := sqrt(d2); var push := minf((rr - d) / 2.0, 4.0); var nx := dx / d; var ny := dy / d
			var wa := 0.0 if a.time_lock>0.0 else (0.1 if a.boss else 1.0); var wb := 0.0 if b.time_lock>0.0 else (0.1 if b.boss else 1.0)
			a.x -= nx * push * wa; a.y -= ny * push * wa; b.x += nx * push * wb; b.y += ny * push * wb
	for e in list:
		if e.retreat_t > 0.0: continue
		e.x = clampf(e.x, 20, AW - 20); e.y = clampf(e.y, 20, AH - 20)
		if not walls.is_empty() and not e.fly and not e.gfx.get("airborne_move",false):collide_walls(e,e.r,Vector2(e.px,e.py))

const WALL_SHOT_R := 6.0     # wide shots still slip past cars and lamps
func _update_projs(dt: float) -> void:
	for projectile in projs:
		if projectile.type=="recall_disc":weapon_fire.update_disc(self,projectile,dt);continue
		if projectile.type == "rocket": BossAbilities.update_rocket(self,projectile,dt); continue
		projectile.life -= dt; projectile.spin += dt*25.0
		if projectile.life<=0.0: continue
		var tail := Vector2(projectile.x, projectile.y)
		if projectile.type in ["bullet", "freeze", "shrink"]:
			# Retain a short exposure at high refresh rates. Never extend behind spawn.
			var motion := Vector2(projectile.vx, projectile.vy)
			var exposure := maxf(0.0, 0.032 - dt)
			var age: float = projectile.get("tracer_age", 0.0)
			tail -= motion * minf(age, exposure)
			projectile.tracer_age = age + dt
		projectile.trail = PackedVector2Array([tail])
		var remaining = dt
		# At most two ricochets plus the final segment in a frame.
		for segment in 3:
			var start = Vector2(projectile.x,projectile.y)
			var velocity = Vector2(projectile.vx,projectile.vy)
			var finish = start+velocity*remaining
			var wall = _projectile_wall_hit(start,finish,minf(projectile.r,WALL_SHOT_R))
			if not wall.is_empty(): finish = start.lerp(finish,wall.fraction)
			var contacts: Array = []
			for enemy in enemies:
				if not enemy.targetable() or projectile.hit.has(enemy): continue
				var fraction := ShotGeometry.body_fraction(start,finish,EnemyView.hurt_shape(enemy),projectile.r)
				if fraction>=0.0: contacts.append({"enemy":enemy,"fraction":fraction})
			for b in ebul:
				var mirror_hit: bool = projectile.type=="mirror" and Reflect.can_reflect(b)
				if (not b.get("seeker",false) and not mirror_hit) or b.t <= 0.0: continue
				var fraction := ShotGeometry.circle_fraction(start,finish,Vector2(b.x,b.y),b.r+projectile.r)
				if fraction >= 0.0: contacts.append({"reflect" if mirror_hit else "missile":b,"fraction":fraction})
			contacts.sort_custom(func(a,b): return a.fraction<b.fraction)
			for contact in contacts:
				if contact.has("reflect"):
					# Mirror ammo: a touched hostile shot turns around; the mirror keeps flying.
					if Reflect.can_reflect(contact.reflect): Reflect.reflect(self,contact.reflect,velocity.normalized(),Reflect.settings("mirror")); snd("shard")
					continue
				if contact.has("missile"):
					if contact.missile.t <= 0.0: continue
					Viper.destroy(self,contact.missile); projectile.pierce -= 1
					if projectile.pierce < 0:
						projectile.life = 0.0; finish = start.lerp(finish,contact.fraction); break
					continue
				var enemy: Enemy = contact.enemy
				if not enemy.targetable(): continue
				var point = start.lerp(finish,contact.fraction)
				projectile.hit[enemy] = true
				var direction = velocity.normalized()
				# Shrink / Freeze Ray turret bolts do no damage: they only shrink or freeze (see _fire_ray_turret)
				if projectile.type == "shrink": _shrink_burst(point)
				elif projectile.type == "freeze": _freeze_hit(enemy)
				else: hit(enemy,projectile.dmg,{"source":projectile.get("source",UNBOUND_SHOT),"proc":true,"laser":projectile.type=="bolt","razor":projectile.type=="razor","crit":projectile.get("crit",false),"kx":direction.x*0.4,"ky":direction.y*0.4,"mul":projectile.mul})
				if projectile.type == "repulsor": repulse(enemy,direction)
				blaster_fx.impact(point,-direction,projectile.color)
				projectile.pierce -= 1
				if projectile.pierce<0:
					projectile.life = 0.0; finish = point; break
			projectile.x = finish.x; projectile.y = finish.y; projectile.trail.append(finish)
			if projectile.life<=0.0 or wall.is_empty(): break
			SceneryDamage.weapon_hit(self, wall.get("wall", {}), projectile.dmg, projectile.type, finish)
			if projectile.type=="shrink":_shrink_burst(finish-velocity.normalized())
			blaster_fx.impact(finish,wall.normal,projectile.color)
			if projectile.type=="bullet": Sfx.play_group("ricochet")
			if projectile.type!="razor" or projectile.bounces<=0:
				projectile.life = 0.0; break
			velocity = velocity.bounce(wall.normal); Sfx.play_group("blade_ping")
			projectile.vx = velocity.x; projectile.vy = velocity.y; projectile.bounces -= 1
			projectile.x += wall.normal.x*0.5; projectile.y += wall.normal.y*0.5
			remaining *= 1.0-wall.fraction
			if remaining<0.00001: break
	projs = projs.filter(func(p): return p.life>0.0)

func _projectile_wall_hit(start: Vector2, finish: Vector2, radius: float) -> Dictionary:
	var closest: Dictionary = {}
	var delta = finish-start
	# The arena edge is a surface too; clamp ricochets at the surface before reflecting.
	for axis in 2:
		var low = 20.0+radius; var high = (AW if axis==0 else AH)-20.0-radius
		var normal = Vector2.ZERO; var fraction = INF
		if finish[axis]<low:
			normal[axis] = 1.0; fraction = (low-start[axis])/delta[axis] if absf(delta[axis])>0.00001 else 0.0
		elif finish[axis]>high:
			normal[axis] = -1.0; fraction = (high-start[axis])/delta[axis] if absf(delta[axis])>0.00001 else 0.0
		if is_finite(fraction):
			fraction = clampf(fraction,0.0,1.0)
			if closest.is_empty() or fraction<closest.fraction: closest = {"fraction":fraction,"normal":normal}
	for wall in _wall_index.query(Rect2(start,Vector2.ZERO).expand(finish).grow(radius)):
		if wall.open: continue
		var contact = ShotGeometry.rect_entry(start,finish,(wall.get("shot_rect",wall.rect) as Rect2).grow(radius))
		if not contact.is_empty(): contact.wall = wall
		if not contact.is_empty() and (closest.is_empty() or contact.fraction<closest.fraction): closest = contact
	return closest

func _update_fx(dt: float) -> void:
	beam_audio.update(self, state == "play" and beams.any(func(beam): return beam.sus and beam.fresh), dt)
	blaster_fx.update(dt); gore.update(dt); juice.update(dt)
	for field in utility_fields: field.time -= dt
	utility_fields = utility_fields.filter(func(field): return field.time>0.0)
	var drag := pow(0.92, dt * 60.0)
	var travel := (1.0 - drag) / (60.0 * 0.08)
	for p in parts: p.x += p.vx * travel; p.y += p.vy * travel; p.vx *= drag; p.vy *= drag; p.t -= dt
	parts = parts.filter(func(p): return p.t > 0)
	for n in nums:
		n.t -= dt
		if n.has("vy"):   # pop up, drift sideways, settle under a little gravity
			n.x += n.vx * dt; n.y += n.vy * dt; n.vx *= pow(0.05, dt); n.vy += 260.0 * dt
		else: n.y -= 40 * dt
	nums = nums.filter(func(n): return n.t > 0)
	for b in beams:
		# A shot emitted this simulation step must survive its first rendered frame,
		# including at 20 FPS where dt equals a sustained beam's fade duration.
		if b.fresh: b.fresh = false
		else: b.t -= dt
	beams = beams.filter(func(b): return b.t > 0)
	for a in arcs: a.t -= dt
	arcs = arcs.filter(func(a): return a.t > 0)
	for d in decals: d.t -= dt
	decals = decals.filter(func(d): return d.t > 0.0)
	for b in booms: b.t -= dt
	booms = booms.filter(func(b): return b.t > 0)
	if shake > 0: shake = maxf(0.0, shake - dt * 30.0)

# =============== SYNC NODES + LIGHTS ===============
func _sync(dt: float) -> void:
	# remove dead enemies
	var alive: Array[Enemy] = []
	for e in enemies:
		if e.retreat_t > 0.0: e.update_retreat(dt)
		if e.dead and e.retreat_t <= 0.0: e.queue_free()
		else: alive.append(e); e.sync()
	enemies = alive
	_sync_villain()
	_refresh_helmet_arcs()
	_refresh_beams()
	_sync_beam_views()
	var view_size := get_viewport_rect().size / cam.zoom
	blast_fx.sync(booms, Rect2(cam.get_screen_center_position() - view_size * 0.5, view_size).grow(48.0))
	for prop in arena_level.prop_nodes:
		if prop.has_method("update_visual"): prop.update_visual(time)
	var wet_emitters: Array=[]
	if teleport_arrival!=null and teleport_arrival.active:
		wet_emitters.append({"pos":Vector2(P.x,P.y+8.),"col":teleport_arrival.COLOR,"e":teleport_arrival.strength()*2.0})
	if arena_level.theme.floor in ["street", "marble"]:
		blaster_fx.reflect_flashes(wet_emitters)
	for prop in arena_level.prop_nodes:
		if prop.has_method("wet_emissions") and prop.global_position.distance_squared_to(Vector2(P.x,P.y))<800.0*800.0:
			wet_emitters.append_array(prop.wet_emissions())
	arena_level.update_wet_reflections(beams,projs,time,wet_emitters)
	water_reflections.enabled=level in ["rainy_street","bank_hall"]
	water_reflections.polished=level=="bank_hall"
	water_reflections.polish_size=arena_level.size
	water_reflections.wet_sheen = float(arena_level.theme.get("wet", 1.0))
	water_reflections.water_texture=arena_level.water_texture
	water_reflections.sync(actors,Rect2(cam.get_screen_center_position()-get_viewport_rect().size/cam.zoom/2.0,get_viewport_rect().size/cam.zoom),time)
	# camera
	var follow := not opening_mission or opening_mission.bank.room.is_empty()
	var focus := Vector2(P.x,P.y)
	if arena_run and Run.wave==5: focus.y-=clampf((1100.0-P.y)*0.5,0.0,150.0)
	var leaning := state == "play" and P.disguise_t <= 0.0
	juice.camera(cam, follow, focus, P.aim, P.move_velocity, P.recoil, shake, dt, 1.0 if leaning else 0.0)
	if juice.enabled:
		lights.limit_to(Rect2(cam.get_screen_center_position() - view_size * 0.5, view_size).grow(48.0))
	_add_lights()
	if ambient_fx.visible: ambient_fx.update(dt, cam.get_screen_center_position(), get_viewport_rect().size / cam.zoom / 2.0)
	mission_ground.queue_redraw(); ground.queue_redraw(); fx_add.queue_redraw(); fx_top.queue_redraw()

func _sync_villain() -> void:
	var lift := sin(clampf(float(boss_move.get("time",0.0)) / 0.65,0.0,1.0) * PI) * 65.0 if boss_move.get("kind","") == "iron_slam" else 0.0
	# Body, arms and weapons share a foot-anchored rig. Sorting/collision remain
	# on the street when pills scale the art or an airborne pose lifts it.
	villain.scale = Vector2.ONE*P.size_scale
	villain.position = Vector2(roundf(P.x), roundf(P.y))
	villain.set_ground_lift(lift)
	villain.visible = P.disguise_t <= 0.0
	disguise_view.sync(self)
	var react := _reaction()
	# Reuse the open-palm art for the throw without starting a gameplay shove.
	var showing_shove := shove.active() and not dash.active()
	var hand_progress: float = shove.progress() if showing_shove else consumables.grenade_throw_progress()
	var hand_aim: float = shove.aim if showing_shove else consumables.grenade_throw_aim
	villain.set_state({"reaction":react[0],"reaction_time":react[1],"aim": P.aim, "off_aim": P.aim+PI, "moving": P.moving, "move_velocity":P.move_velocity,"move_speed":float(Run.D.speed), "walk_phase": fposmod(P.walk / 8.0, 1.0), "recoil": P.recoil, "flash": P.flash_t,
		"recoil2": P.recoil2, "flash2": P.flash_t2, "firing": P.firing_t > 0, "firing2": P.firing2_t > 0,
		"white": P.flinch_t > FLINCH-0.1, "zap": P.zap_t > 0,"gun_flashes":gun_flashes,"time":time,"melee_extension":_melee_extension(),"melee_aim":_melee_pose_aim(),"melee_active":P.melee_t>0.0,"hook_out":grapple.is_out(),
		"shove":hand_progress,"shove_aim":hand_aim,"dash_dir":dash.dir if dash.active() else Vector2.ZERO,"dash_progress":dash.progress(),"sprinting":dash.sprinting and P.moving,"sprint_dir":-1 if Controls.move_vec().x<0.0 else 1,
		"capacitor_charge":laser_charge_display(),"capacitor_charge_off":laser_charge_display(true),"coat_blood":gore.coat_blood})
	villain.modulate=Color("#c0ffb0") if P.poison_t>0.0 else Color.WHITE
	villain.modulate.a = 0.5 if P.inv > 0 and P.flinch_t <= FLINCH-0.1 and sin(time * 50) > 0 else 1.0
	if teleport_arrival!=null:teleport_arrival.apply(self)

func _add_lights() -> void:
	var S := Run.S
	if teleport_arrival!=null and teleport_arrival.active:
		lights.add(Vector2(P.x,P.y-30),teleport_arrival.COLOR,teleport_arrival.strength()*2.2,170,60)
	# Keep the player readable even when many projectiles request lights.
	lights.add(Vector2(P.x-40,P.y-60),Color.WHITE if character_studio else Color("#fff2dc"),0.25 if character_studio else 0.55,140,60)
	if character_studio and arena_level.theme.floor == "street":
		lights.add(Vector2(P.x+24,P.y-49), Color("#80caff"), 0.48, 88, 26)
	if arena_level.finale_scenery != null:
		var visible_size := get_viewport_rect().size / cam.zoom
		var visible_area := Rect2(cam.get_screen_center_position() - visible_size * 0.5, visible_size)
		arena_level.finale_scenery.update_lighting(lights, time, visible_area)
	if P.burn_t > 0.0: lights.add(Vector2(P.x,P.y-24),Color("#ff8a3a"),0.8+randf()*0.3,80,30)
	for coil in consumables.coils:
		lights.add(coil.position+Vector2(0,-28),Color("#74cfff"),0.75 if coil.arc_t>0.0 else 0.25,65,28)
	for field in utility_fields:
		if field.kind=="time_freeze": lights.add(field.position,Color("#62dfff"),0.45*field.time/field.life,field.radius,80)
	# theme lamps (only the ones near the camera)
	for lamp in arena_level.lamps:
		if lamp.distance_squared_to(Vector2(P.x,P.y)) < 900.0 * 900.0:
			if level=="bank_hall":
				lights.add(lamp + Vector2(0, -56), arena_level.theme.lamp, 0.32 * float(arena_level.theme.fixture_power), 310, 90)
				continue
			if level=="finale" and not arena_level.finale_outdoor():continue
			if character_studio:
				if studio_outdoors:
					lights.add_downlight(lamp+arena_level.STUDIO_LAMP_BULB,arena_level.theme.lamp,2.4,300,24)
					continue
				# The glow hangs at the bulb; the key light sits lower so it rakes across his body as he circles.
				lights.add(lamp+arena_level.STUDIO_LAMP_BULB+Vector2(0,18),arena_level.theme.lamp,2.1,300,24)
				lights.add(lamp+arena_level.STUDIO_LAMP_BULB,arena_level.theme.lamp,0.9,46,16)
				continue
			if arena_level.theme.floor in ["street", "planks"]: lights.add_downlight(lamp+arena_level.StreetlightArt.BULB_OFFSET,arena_level.theme.lamp,1.15,240,24)
			else: lights.add(lamp, arena_level.theme.lamp, 0.75, 230, 50)
	# prop emissives: police light bar, headlights, monitors, server racks, museum gems
	for n in arena_level.prop_nodes:
		if is_instance_valid(n) and n.global_position.distance_squared_to(Vector2(P.x, P.y)) < 800.0 * 800.0:
			for e in n.glows():
				if e.r > 0.0: lights.add(e.pos, e.col, e.e, e.r, float(e.get("height",30.0)))
	# wave-intro siren: red / blue sweep around the villain
	if siren_t > 0:
		var red := fmod(siren_t, 0.4) > 0.2
		lights.add(Vector2(P.x + (-160 if red else 160), P.y - 80), Color("#ff2a2a") if red else Color("#2a5aff"), 0.9 * minf(1.0, siren_t * 2), 360, 60)
	for i in gun_flashes.size():
		if gun_flashes[i]>0.0:
			var index = Run.AMMO.find_custom(func(ammo): return ammo.id==S.guns[i])
			lights.add(villain.muzzle_global(i),Color(Run.AMMO[index].col),2.1,70,18)
	if P.flash_t2 > 0 and Run.build.off != null and Run.build.off.get("kind","gun")=="gun": lights.add(villain.off_muzzle_global(), Color(Run.AMMO[Run.build.off.ammo].col), 1.8, 70, 18)
	blaster_fx.add_lights(lights)
	if grapple.anchored():
		var origin = villain.muzzle_global(0); var steps := clampi(int(origin.distance_to(grapple.head)/110.0),1,4)
		for k in steps+1: lights.add(origin.lerp(grapple.head,float(k)/steps),Grapple.COLOR,0.8+randf()*0.4,50,14)
	# laser beams: a few lights along each beam
	var nb := 0
	for b in beams:
		if nb >= 6: break
		var a := Vector2(b.x1, b.y1); var c := Vector2(b.x2, b.y2); var f: float = b.t / b.m
		var steps := clampi(int(a.distance_to(c) / 120.0), 1, 3)
		for k in steps + 1:
			var color: Color = b.col
			if S.burn>0: color = color.lerp(Color("#ff6028"),0.65)
			if S.chain>0 and k%2==1: color = color.lerp(Color("#fff36b"),0.65)
			lights.add(a.lerp(c,float(k)/steps),color,(1.15 if S.burn>0 else 0.9)*minf(1.0,f),45+b.w*2,14)
		nb += 1
	for b in booms: lights.add(Vector2(b.x, b.y), b.col, (1.1 if b.style == &"dust" else 2.6) * (b.t / b.life), b.r * 2.4, 30)
	for s in strikes:
		if s.done: lights.add(Vector2(s.x, s.y), Color("#fff6a0"), 3.0 * s.fade / 0.3, 180, 40)
		else: lights.add(Vector2(s.x, s.y), Color("#fff6a0"), 0.5, 70, 30)
	if S.orbs:
		for i in int(S.orbs):
			var a: float = orb_a + i * TAU / S.orbs
			lights.add(Vector2(P.x + cos(a) * 62, P.y + sin(a) * 62), Color("#b4ff3c"), 1.3, 70, 16)
	for i in mini(arcs.size(), 8):
		var arc: Dictionary = arcs[arcs.size() - 1 - i]
		lights.add(Vector2(arc.x2, arc.y2), arc.col, 1.35 * arc.t / arc.life, 64, 16)
	for c in crates: lights.add(Vector2(c.x, c.y), Color("#7dff3a"), 0.9 + sin(c.t * 4) * 0.2, 70, 20)
	for m in mines: lights.add(Vector2(m.x, m.y), Color("#ff3030"), 0.6 if sin(time * 10) > 0 else 0.15, 30, 10)
	for p in projs:
		if lights.count() > 80: break
		lights.add(Vector2(p.x, p.y), Color("#ffd76a") if p.type == "bullet" else (Color("#ff4a4a") if p.type == "bolt" else (Color("#c08bff") if p.type == "shrink" else (Color("#8fe6ff") if p.type == "freeze" else Color("#dfe6ec")))), 0.6, 34, 12)
	for b in ebul:
		if lights.count() > 86: break
		lights.add(Vector2(b.x, b.y), b.get("col", Color("#ff4040")), 0.5, 28, 10)
	for e in enemies:
		if e.boss and e.laser != null and e.laser.phase == "fire":
			var o := Vector2(e.x, e.y - 34); var dv := Vector2(cos(e.laser.a), sin(e.laser.a)); var length := ray_len(o.x, o.y, dv.x, dv.y, 760)
			for k in 5: lights.add(o + dv * length * k / 4.0, Color("#ff8a20"), 1.4, 90, 20)
		if (e.psychic == null or not e.psychic.cloaked) and e.burn_t > 0 and lights.count() < 90: lights.add(Vector2(e.x, e.y - e.r), Color("#ff7a2a"), 0.7, 34, 12)
	# worn glows: isotope pack, reactor
	var core := Run.worn_core()
	if core == "isotope": lights.add(villain.anchor("backpack"), Color("#7dff3a"), 0.8 + sin(time * 3) * 0.2, 46, 20)
	if Run.CNT.has("reactor") or Run.CNT.has("reactor_mk2"): lights.add(villain.anchor("chest"), Color("#7dff3a"), 0.9 + sin(time * 5) * 0.25, 40, 20)
	var drone_lights := 0
	var player_pos := Vector2(P.x, P.y)
	for e in enemies:
		if drone_lights >= 6 or lights.count() >= LightPool.MAX: break
		if e.type != "drone" or e.dead or e.frozen_t > 0.0 or e.time_lock > 0.0: continue
		if player_pos.distance_squared_to(Vector2(e.x, e.y)) > 680.0 * 680.0: continue
		EnemyView.add_drone_light(e, lights, time)
		drone_lights += 1
# =============== DRAW ===============
func _draw_mission_ground(g: Node2D) -> void:
	if opening_mission:
		if opening_mission.bank.room.is_empty(): opening_mission.draw_street(self, g)
		else: opening_mission.bank.draw(g, font)

func _draw_ground(g: Node2D) -> void:
	var t := time
	preload("res://game/surge_fire.gd").draw(self,g)
	consumables.draw_ground(self, g)
	bank_vault.draw_door(self, g)
	for d in decals:   # scorch marks
		var al: float = minf(1.0, d.t / 6.0)
		g.draw_circle(Vector2(d.x, d.y), d.r, Color(0.04, 0.03, 0.03, 0.22 * al))
		g.draw_circle(Vector2(d.x, d.y), d.r * 0.7, Color(0.04, 0.03, 0.03, 0.25 * al))
		g.draw_circle(Vector2(d.x, d.y), d.r * 0.4, Color(0.02, 0.02, 0.02, 0.35 * al))
		for k in 7:
			var dir := Vector2.from_angle(d.a + k * TAU / 7.0)
			g.draw_line(Vector2(d.x, d.y) + dir * d.r * 0.5, Vector2(d.x, d.y) + dir * d.r * (1.05 + 0.25 * sin(k * 3.7)), Color(0.03, 0.02, 0.02, 0.3 * al), 3.0)
	for m in mines:
		g.draw_rect(Rect2(m.x - 6, m.y - 3, 12, 6), Color("#333333"))
		g.draw_rect(Rect2(m.x - 2, m.y - 5, 4, 3), Color("#ff3030") if sin(t * 10) > 0 else Color("#550000"))
	for c in crates: _crate_icon(g, c)
	for p in pickups:
		if p.has("blueprint"): continue # bright blueprint markers are drawn above the ambient darkness
		elif p.has("gem"):
			var center := Vector2(p.x, p.y - pickup_hop(p))
			g.draw_colored_polygon(PackedVector2Array([center + Vector2(-6, -3), center + Vector2(0, -8), center + Vector2(6, -3), center + Vector2(0, 6)]), Color("#6eeaff"))
			g.draw_line(center + Vector2(0, -7), center + Vector2(4, -3), Color.WHITE, 2)
		elif p.has("cash"): _cash_icon(g, p.x, p.y, p.cash, p)
		elif p.has("intel"): _intel_icon(g, p)
		else: _gear_icon(g, p.x, p.y, p.v, p)
	for m in markers:
		_draw_spawn_marker(g, m)
	for nv in novas:
		g.draw_arc(Vector2(nv.x, nv.y), nv.r, 0, TAU, 64, Color(0.7, 0.94, 1, 0.85), 6)
		g.draw_arc(Vector2(nv.x, nv.y), nv.r - 5, 0, TAU, 64, Color(1, 1, 1, 0.6), 2)
	for e in enemies:
		if e.dead or not e.boss: continue
		if e.slam != null:
			var s: Dictionary = e.slam; var f: float = 1.0 - s.t / s.T
			var radius: float = s.get("radius", 105.0)
			g.draw_circle(Vector2(s.x, s.y), radius, Color(1, 0.24, 0.16, 0.15 + 0.25 * f))
			g.draw_arc(Vector2(s.x, s.y), maxf(1.0, radius * f), 0, TAU, 48, Color("#ff4030"), 2)
		if e.recover_t > 0.0:   # Ironclad is winded: a pulsing gold ring at his feet marks the punish window
			var pulse: float = 0.5 + 0.5 * sin(e.recover_t * 18.0)
			g.draw_arc(Vector2(e.x, e.y + 4), e.r + 14.0, 0, TAU, 40, Color(1, 0.84, 0.3, 0.45 + 0.4 * pulse), 3)
		if e.charge_t < 0 and e.charging <= 0 and e.hero != "paragon":
			g.draw_line(Vector2(e.x, e.y), Vector2(P.x, P.y), Color(1, 0.24, 0.16, 0.6), 3)
	for s in strikes:
		if not s.done: g.draw_arc(Vector2(s.x, s.y), 55 * (s.t / 0.55) + 4, 0, TAU, 40, Color("#fff6a0"), 2)
	# player shadow + pickup radius
	g.draw_set_transform(Vector2(P.x,P.y+1),0,Vector2(1,0.2))
	g.draw_circle(Vector2.ZERO,15,Color(0,0,0,0.35),true,-1,true)
	g.draw_set_transform(Vector2.ZERO)
	if Run.S.pickupPct > 0.3: g.draw_arc(Vector2(P.x, P.y), Run.D.pickup, 0, TAU, 64, Color(1, 0.82, 0.24, 0.07), 1)

func _draw_spawn_marker(g: Node2D, marker: Dictionary) -> void:
	var at := Vector2(marker.x, marker.y)
	var boss_marker: bool = marker.type == "boss"
	var radius := 30.0 if boss_marker else 15.0
	var color := Color("#ffd479") if boss_marker else Color("#ff745d")
	var time_left := float(marker.t)
	var progress := 1.0 - clampf(time_left / float(marker.get("duration", 1.4 if boss_marker else 0.9)), 0.0, 1.0)
	g.draw_circle(at, radius, Color(0.03, 0.02, 0.035, 0.72), true, -1.0, true)
	g.draw_arc(at, radius, 0, TAU, 28, Color(color, 0.46), 2.0, true)
	g.draw_arc(at, radius, -PI * 0.5, -PI * 0.5 + TAU * progress, 28, color, 3.0, true)
	var center := radius * (0.31 - progress * 0.11)
	for axis in [Vector2(1.0, 1.0), Vector2(1.0, -1.0)]:
		g.draw_line(at - axis * center, at + axis * center, color, 2.0, true)

## Little hop when a pickup is dropped (world px above the floor).
func pickup_hop(p: Dictionary) -> float:
	var age: float = p.get("age", 1.0)
	if age < 0.45: return sin(age / 0.45 * PI) * 12.0
	if age < 0.65: return sin((age - 0.45) / 0.2 * PI) * 3.0
	return 0.0

func _cash_icon(g: Node2D, x: float, y: float, _k: int, p := {}) -> void:
	var hop := pickup_hop(p)
	g.draw_circle(Vector2(x, y + 3), 6.0 - hop * 0.2, Color(0, 0, 0, 0.3))
	var flut := sin(time * 5.0 + x * 0.3)
	g.draw_set_transform(Vector2(x, y - 2 - hop - absf(flut) * 1.5), 0.18 * flut, Vector2(1.0, 0.85 + 0.15 * cos(time * 4.0 + y)))
	g.draw_rect(Rect2(-10, -6, 20, 12), Color("#1a4a1a")); g.draw_rect(Rect2(-9, -5, 18, 10), Color("#5ac85a"))
	g.draw_rect(Rect2(-9, -5, 18, 1), Color("#b8f0b8")); g.draw_rect(Rect2(-7, -3, 14, 6), Color("#48b048"), false, 1.0)
	g.draw_circle(Vector2.ZERO, 3.0, Color("#2a8a2a"))
	g.draw_rect(Rect2(-1, -3, 2, 6), Color("#d8ffd8")); g.draw_rect(Rect2(-2, -2, 4, 1), Color("#d8ffd8")); g.draw_rect(Rect2(-2, 1, 4, 1), Color("#d8ffd8"))
	g.draw_set_transform(Vector2.ZERO)

## Science dossier: a pink-tabbed manila folder marked with a skull dot, pulsing so it reads as rarer than scrap.
func _intel_icon(g: Node2D, p: Dictionary) -> void:
	var hop := pickup_hop(p)
	var c := Vector2(p.x, p.y - hop - 2.0 - sin(time * 3.0 + p.x) * 1.0)
	g.draw_circle(Vector2(p.x, p.y + 4), 7.0, Color(0, 0, 0, 0.3))
	g.draw_circle(c, 13.0 + sin(time * 5.0) * 1.5, Color(1.0, 0.42, 0.84, 0.16))
	g.draw_rect(Rect2(c + Vector2(-8, -8), Vector2(6, 3)), Color("#ff6ad5"))
	g.draw_rect(Rect2(c + Vector2(-9, -6), Vector2(18, 13)), Color("#3a2a10"))
	g.draw_rect(Rect2(c + Vector2(-8, -5), Vector2(16, 11)), Color("#e2b860"))
	g.draw_rect(Rect2(c + Vector2(-8, -5), Vector2(16, 1)), Color("#fff0b8"))
	g.draw_circle(c + Vector2(0, 1), 2.5, Color("#2a1a20"))
	g.draw_line(c + Vector2(-5, 4), c + Vector2(5, 4), Color("#ff6ad5"), 1.0)

func _gear_icon(g: Node2D, x: float, y: float, v: float, p := {}) -> void:
	var s := 8.0 if v >= 3 else (6.5 if v >= 1.5 else 5.0)
	var hop := pickup_hop(p)
	g.draw_circle(Vector2(x, y + s * 0.6), s * 0.9, Color(0, 0, 0, 0.28 - hop * 0.01))
	var c := Vector2(x, y - hop - 1.0 - sin(time * 3.0 + x) * 1.0)
	var rot := time * 1.6 + x * 0.05
	g.draw_set_transform(c, rot)
	var pts := PackedVector2Array(); var outline := PackedVector2Array()
	for i in 32:
		var r := s * (1.32 if (i / 2) % 2 == 0 else 1.0)
		var dir := Vector2.from_angle(i * TAU / 32.0)
		pts.append(dir * r); outline.append(dir * (r + 1.2))
	g.draw_colored_polygon(outline, Color("#5a4808"))
	g.draw_colored_polygon(pts, Color("#ffd23c"))
	g.draw_set_transform(Vector2.ZERO)
	g.draw_circle(c + Vector2(-s * 0.15, -s * 0.15), s * 0.7, Color("#ffe680"))
	g.draw_circle(c, s * 0.55, Color("#d8a820"))
	g.draw_circle(c, s * 0.32, Color("#3a2c06"))
	g.draw_arc(c, s * 0.85, PI * 1.05, PI * 1.6, 8, Color(1, 1, 0.85, 0.9), 1.2)

func _crate_icon(g: Node2D, c: Dictionary) -> void:
	var x: float = c.x; var y: float = c.y
	var land := minf(1.0, c.t / 0.35)
	var b := sin(c.t * 4) * 1.5 - (1.0 - land) * 80.0   # drops in from above, then bobs
	g.draw_circle(Vector2(x, y + 2), 13.0 * (0.5 + 0.5 * land), Color(0, 0, 0, 0.35))
	g.draw_circle(Vector2(x, y + 2), 22, Color(0.5, 1, 0.2, 0.10 + 0.06 * sin(c.t * 4)))
	var top := y - 30 + b
	# barrel body: shaded yellow with dark hoops
	var n := 8
	for i in n:
		var u := (i + 0.5) / n
		var lit := clampf(0.55 + 0.6 * cos((u - 0.3) * PI), 0.35, 1.15)
		g.draw_rect(Rect2(x - 11 + 22.0 * i / n, top + 4, 22.0 / n + 0.4, 24), Color(1.0 * lit, 0.82 * lit, 0.24 * lit))
	for hy in [top + 8, top + 22]: g.draw_rect(Rect2(x - 11, hy, 22, 2), Color("#3a3010"))
	# radiation trefoil
	var tc := Vector2(x, top + 15.5)
	g.draw_circle(tc, 5.5, Color("#1a1a10"))
	for k in 3:
		var a0 := -PI / 2 + k * TAU / 3.0
		g.draw_colored_polygon(PackedVector2Array([tc, tc + Vector2.from_angle(a0 - 0.5) * 5.0, tc + Vector2.from_angle(a0 + 0.5) * 5.0]), Color("#ffd23c"))
	g.draw_circle(tc, 1.4, Color("#1a1a10"))
	# lid with glowing ooze
	g.draw_set_transform(Vector2(x, top + 4), 0.0, Vector2(1.0, 0.45))
	g.draw_circle(Vector2.ZERO, 11, Color("#8a7a20")); g.draw_circle(Vector2.ZERO, 8, Color("#7dff3a"))
	g.draw_circle(Vector2(-2, -2), 4, Color("#e0ffb0"))
	g.draw_set_transform(Vector2.ZERO)
	g.draw_rect(Rect2(x - 9, top + 4, 2, 23), Color(1, 1, 0.8, 0.45))

func _draw_fx_add(g: Node2D) -> void:
	var S := Run.S
	preload("res://game/witch_boss.gd").draw(self,g)
	blaster_fx.draw_glow(g)
	_draw_shot_glow(g)
	juice.draw(g)
	grapple.draw_glow(g,villain.muzzle_global(0),time)
	orb_arm.grapple.draw_glow(g,orb_arm.muzzle(),time)
	dash.draw(g,self)
	shove.draw(g,self)
	guard.draw(g,self)
	if boss_move.get("kind","") == "iron_slam":
		var landing: Vector2 = boss_move.points[0]
		g.draw_arc(landing,115.0 * sqrt(S.boomMul),0,TAU,48,Color("#ffd890",0.6),2.0)
	for field in utility_fields:
		var fade: float = field.time/field.life
		if field.kind=="time_freeze":
			g.draw_circle(field.position,field.radius,Color(0.2,0.65,1.0,0.055*fade))
			g.draw_arc(field.position,field.radius,0,TAU,80,Color(0.35,0.8,1.0,0.5*fade),2)
			for i in 12:
				var direction = Vector2.from_angle(i*TAU/12.0)
				g.draw_line(field.position+direction*(field.radius-10),field.position+direction*field.radius,Color(0.6,0.95,1,fade),2)
			g.draw_line(field.position,field.position+Vector2.from_angle(-PI/2+time*0.5)*26,Color(0.4,0.9,1,0.6*fade),2)
		elif field.kind=="slash":
			_draw_slash(g,field,fade)
		else:
			g.draw_arc(field.position,field.radius*(1.0-fade),0,TAU,80,Color(1.0,0.35,0.12,fade),5)
	if siren_t > 0:
		var red := fmod(siren_t, 0.4) > 0.2
		g.draw_rect(Rect2(0, 0, AW, AH), Color(1, 0.1, 0.1, 0.10 * minf(1.0, siren_t * 2)) if red else Color(0.1, 0.25, 1, 0.10 * minf(1.0, siren_t * 2)))
	# orbs (glow)
	if S.orbs:
		for i in int(S.orbs):
			var a: float = orb_a + i * TAU / S.orbs; var o := Vector2(P.x + cos(a) * 62, P.y + sin(a) * 62)
			g.draw_circle(o, 13, Color(0.7, 1, 0.24, 0.25))
	# arcs
	for arc in arcs: BlasterFx.draw_lightning(g, arc)
	# moon strike beams
	for s in strikes:
		if s.done:
			var al: float = s.fade / 0.3
			g.draw_rect(Rect2(s.x - 22, s.y - 1000, 44, 1000), Color(1, 0.96, 0.63, al)); g.draw_rect(Rect2(s.x - 10, s.y - 1000, 20, 1000), Color(1, 1, 1, al))
	# hero eye laser
	for e in enemies:
		if e.dead or e.laser == null: continue
		var L: Dictionary = e.laser; var o := Vector2(e.x + cos(L.a) * 6, e.y - 34 + (sin(e.hover * 3) * 3 if e.hover else 0.0) - 12)
		var dv := Vector2(cos(L.a), sin(L.a)); var length := ray_len(o.x, o.y, dv.x, dv.y, 760); var end := o + dv * length
		if L.phase == "aim": g.draw_line(o, end, Color(1, 0.31, 0.16, 0.7 if sin(time * 40) > 0 else 0.25), 1.5)
		else:
			g.draw_line(o, end, Color(1, 0.54, 0.13, 0.5), 22); g.draw_line(o, end, Color("#ffd0a0"), 8); g.draw_line(o, end, Color.WHITE, 3)
			if randf() < 0.6: poof(end.x, end.y, Color("#ff8a20"), 2, 120, 3)

const SHOT_GLOW := {"bolt": Color(1.0, 0.3, 0.25), "pulse": Color(0.72, 0.5, 1.0), "bullet": Color(1.0, 0.8, 0.4),
	"freeze": Color(0.5, 0.9, 1.0), "shrink": Color(0.75, 0.5, 1.0), "recall_disc": Color(0.45, 0.95, 1.0)}
## Soft additive halos under projectiles: the cores stay crisp on fx_top, the halo lights the street around them.
func _draw_shot_glow(g: Node2D) -> void:
	for p in projs:
		if not SHOT_GLOW.has(p.type): continue
		var col: Color = SHOT_GLOW[p.type]; var at := Vector2(p.x, p.y); var r := maxf(3.0, float(p.r))
		var extent := Vector2.ONE * clampf(r * 8.0, 26.0, 56.0)
		g.draw_texture_rect(LightPool.light_tex(), Rect2(at - extent, extent * 2), false, Color(col, 0.32))
		g.draw_circle(at, r * 2.4, Color(col, 0.16))
	for b in ebul:
		if b.get("seeker", false): continue
		var col: Color = b.get("col", Color("#ff4040")); var r := maxf(2.5, float(b.r))
		g.draw_circle(Vector2(b.x, b.y), r * 4.0, Color(col, 0.08)); g.draw_circle(Vector2(b.x, b.y), r * 2.2, Color(col, 0.18))

func _draw_blueprint(g: Node2D, p: Dictionary) -> void:
	var ground_pos := Vector2(p.x, p.y)
	var pos := ground_pos + Vector2(0, -12 - sin(time * 3) * 3)
	var tint: Color = p.tint
	var ink := tint.lightened(0.36)
	g.draw_circle(ground_pos, 23, Color(tint, 0.19))
	g.draw_arc(ground_pos, 21, time, time + TAU * 0.82, 24, tint, 2.0, true)
	var paper := Rect2(pos - Vector2(13, 14), Vector2(26, 28))
	g.draw_rect(paper, Color("#101b2a"))
	g.draw_rect(paper, tint, false, 2)
	match p.icon:
		"ammo":
			for x in [-6, 0, 6]:
				var tip := pos + Vector2(x, -7)
				g.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(2, 4), tip + Vector2(2, 14), tip + Vector2(-2, 14), tip + Vector2(-2, 4)]), ink)
		"frame":
			g.draw_rect(Rect2(pos + Vector2(-9, -5), Vector2(18, 5)), ink)
			g.draw_colored_polygon(PackedVector2Array([pos + Vector2(-7, 0), pos + Vector2(-1, 0), pos + Vector2(-4, 8), pos + Vector2(-9, 8)]), ink)
			g.draw_rect(Rect2(pos + Vector2(-2, 0), Vector2(7, 5)), ink, false, 1)
		"ability":
			g.draw_colored_polygon(PackedVector2Array([pos + Vector2(2, -9), pos + Vector2(-7, 2), pos, pos + Vector2(-2, 9), pos + Vector2(7, -2), pos + Vector2(2, -2)]), ink)
		_:
			g.draw_rect(Rect2(pos - Vector2(6, 6), Vector2(12, 12)), ink, false, 2)
			for y in [-4, 0, 4]:
				g.draw_line(pos + Vector2(-9, y), pos + Vector2(-6, y), ink)
				g.draw_line(pos + Vector2(6, y), pos + Vector2(9, y), ink)
			g.draw_circle(pos, 2.0, ink)
	var width := font.get_string_size(p.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	g.draw_string(font, pos + Vector2(-width * 0.5, -22), p.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink)

func _draw_fx_top(g: Node2D) -> void:
	site_heist.draw_markers(self, g)
	preload("res://game/surge_arrival.gd").draw(self,g)
	consumables.draw_fx(self, g)
	bank_vault.draw_top(self, g)
	var S := Run.S
	for p in pickups:
		if not p.has("blueprint"): continue
		_draw_blueprint(g, p)
	blaster_fx.draw_core(g)
	microwave.draw_charge(g, beams)
	grapple.draw_chain(g,villain.muzzle_global(0))
	orb_arm.grapple.draw_chain(g,orb_arm.muzzle())
	if S.orbs:
		for i in int(S.orbs):
			var a: float = orb_a + i * TAU / S.orbs; var o := Vector2(P.x + cos(a) * 62, P.y + sin(a) * 62)
			g.draw_rect(Rect2(o.x - 6, o.y - 6, 12, 12), Color("#b4ff3c")); g.draw_rect(Rect2(o.x - 3, o.y - 3, 6, 6), Color("#f0ffd0"))
	for p in projs:
		if p.type == "rocket": Viper.draw_missile(g,p,true)
		elif p.type=="recall_disc":
			var center:=Vector2(p.x,p.y)
			if p.trail.size()>1:g.draw_polyline(p.trail,Color("#7df9ff",0.5),maxf(1.5,p.r))
			g.draw_arc(center,maxf(6.0,p.r*1.8),p.spin,p.spin+TAU,20,p.color,2.0,true)
			g.draw_line(center+Vector2.from_angle(p.spin)*7,center-Vector2.from_angle(p.spin)*7,Color.WHITE,2.0)
		elif p.type=="pulse":
			var head:=Vector2(p.x,p.y);var direction:=Vector2(p.vx,p.vy).normalized()
			EnergyStroke.capsule(g,head-direction*24.0,head,p.r*1.5,Color("#b98cff",0.65))
			g.draw_circle(head,p.r,Color("#f1e5ff"))
		elif p.type == "bullet":
			if p.trail.size()>1: g.draw_polyline(p.trail,Color(1,0.84,0.42,0.7),maxf(1.0,p.r*0.7))
			g.draw_rect(Rect2(p.x - p.r * 0.8, p.y - p.r * 0.8, p.r * 1.6, p.r * 1.6), Color("#ffe9a0"))
		elif p.type == "freeze":
			# a spinning ice crystal with a frosty trail
			if p.trail.size()>1: g.draw_polyline(p.trail,Color(0.7,0.95,1.0,0.55),maxf(1.0,p.r*0.9))
			g.draw_set_transform(Vector2(p.x, p.y), p.spin * 0.5)
			var r2: float = p.r * 1.4
			g.draw_colored_polygon(PackedVector2Array([Vector2(r2, 0), Vector2(0, r2 * 0.55), Vector2(-r2, 0), Vector2(0, -r2 * 0.55)]), Color("#bff4ff"))
			g.draw_colored_polygon(PackedVector2Array([Vector2(r2 * 0.5, 0), Vector2(0, r2 * 0.3), Vector2(-r2 * 0.5, 0), Vector2(0, -r2 * 0.3)]), Color("#ffffff"))
			g.draw_set_transform(Vector2.ZERO)
		elif p.type == "shrink":
			# a pulsing violet ring with a white core
			var pulse := 1.0 + 0.25 * sin(time * 30.0 + p.x * 0.05)
			if p.trail.size()>1: g.draw_polyline(p.trail,Color(0.75,0.55,1.0,0.5),maxf(1.0,p.r*0.8))
			g.draw_arc(Vector2(p.x, p.y), p.r * 1.3 * pulse, 0, TAU, 16, Color("#c08bff"), 2.0)
			g.draw_circle(Vector2(p.x, p.y), p.r * 0.6, Color("#f3e8ff"))
		elif p.type == "bolt":
			# short red dash: glow streak behind a white-hot core
			var dir := Vector2(p.vx, p.vy).normalized(); var head := Vector2(p.x, p.y)
			EnergyStroke.capsule(g,head-dir*26.0,head,p.r,Color(1,0.29,0.29,0.55))
			EnergyStroke.capsule(g,head-dir*16.0,head,maxf(0.75,p.r*0.35),Color("#ffb0b0"))
			g.draw_circle(head, p.r * 0.6, Color("#fff0f0"))
		else:
			var r: float = p.r
			g.draw_set_transform(Vector2(p.x, p.y), p.spin)
			g.draw_rect(Rect2(-r, -r * 0.35, r * 2, r * 0.7), Color("#dfe6ec")); g.draw_rect(Rect2(-r * 0.35, -r, r * 0.7, r * 2), Color("#dfe6ec"))
			g.draw_set_transform(Vector2(p.x, p.y), p.spin + 0.785)
			g.draw_rect(Rect2(-r * 0.8, -r * 0.3, r * 1.6, r * 0.6), Color("#aab4be")); g.draw_rect(Rect2(-r * 0.3, -r * 0.8, r * 0.6, r * 1.6), Color("#aab4be"))
			g.draw_rect(Rect2(-2, -2, 4, 4), Color("#333333"))
			g.draw_set_transform(Vector2.ZERO)
	for b in ebul:
		if b.get("seeker",false): Viper.draw_missile(g,b); continue
		if b.get("laser_bolt",false):
			var point := Vector2(b.x,b.y); var direction := Vector2(b.vx,b.vy).normalized()
			g.draw_line(point-direction*14,point,b.col,5.0)
			g.draw_line(point-direction*11,point,Color.WHITE,2.0)
			continue
		# hostile shot: dark outline for contrast on any floor, a trail showing its heading, white-hot core
		var bp := Vector2(b.x, b.y); var bc: Color = b.get("col", Color("#ff4040"))
		var bv := Vector2(b.vx, b.vy); var br: float = b.r
		if bv.length() > 1.0: g.draw_line(bp - bv.normalized() * br * 3.5, bp, Color(bc, 0.35), br * 1.3)
		g.draw_circle(bp, br + 1.5, Color(0.05, 0.02, 0.03, 0.75)); g.draw_circle(bp, br, bc)
		g.draw_circle(bp, maxf(1.0, br * 0.45), Color.WHITE)
	# enemy status bars, bombs
	for e in enemies:
		if e.dead or (e.psychic != null and e.psychic.cloaked): continue
		var top: float = EnemyView.head_y(e) - 8.0
		if e.bomb_t > 0:
			g.draw_rect(Rect2(e.x - 4, top - 8, 8, 8), Color("#222222"))
			g.draw_rect(Rect2(e.x - 2, top - 6, 4, 4), Color("#ff2020") if sin(time * (20 / maxf(0.3, e.bomb_t))) > 0 else Color("#660000"))
		if e.ally: g.draw_rect(Rect2(e.x - 10, top, 20 * e.ally_t / S.mindDur, 3), Color("#d07bff"))
		elif e.hp < e.max_hp and not e.boss and not e.civ:
			g.draw_rect(Rect2(e.x - 10, top, 20, 3), Color("#330000")); g.draw_rect(Rect2(e.x - 10, top, 20 * maxf(0, e.hp / e.max_hp), 3), Color("#ee3333"))
		if e.chill > 0 and e.frozen_t <= 0: g.draw_rect(Rect2(e.x - 10, top + 4, 20 * minf(1, e.chill), 2), Color("#8ff0ff"))
	for p in parts:
		# Particles shrink as they fade, so bursts dissolve instead of blinking out as squares.
		var life := clampf(p.t / p.m, 0.0, 1.0)
		var size: float = maxf(1.0, p.s * (0.35 + 0.65 * life))
		g.draw_rect(Rect2(p.x - size / 2, p.y - size / 2, size, size), Color(p.col, minf(1.0, p.t / (p.m * 0.5))))
	for n in nums:
		var sz := 16 if n.big else 12; var al := minf(1.0, n.t * 3)
		# Overshoot pop on spawn (1.6x → 1x in ~0.12s); crits jitter while fresh.
		var age: float = float(n.get("life", 0.7)) - n.t
		var pop := 1.0 + 0.6 * exp(-age * 22.0) * cos(age * 18.0) if n.has("life") else 1.0
		var at := Vector2(n.x, n.y)
		if n.big and age < 0.18: at += Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
		var w := font.get_string_size(n.txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		g.draw_set_transform(at, 0.0, Vector2.ONE * pop)
		var outline := Color(0, 0, 0, al * 0.85)
		for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)]:
			g.draw_string(font, Vector2(-w / 2, 0) + o, n.txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, outline)
		g.draw_string(font, Vector2(-w / 2, 0), n.txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(n.col.lightened(0.5 * exp(-age * 14.0)), al))
		g.draw_set_transform(Vector2.ZERO)
