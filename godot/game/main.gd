extends Node
## Game flow: title -> design -> difficulty -> waves (one arena) <-> shop -> game over / win at wave 20.
## Pause on Start / Esc.
## Port of index.html FLOW (show/newRun/startWave/openShop/gameOver).
## Test hooks (after `--`): --autoplay N  plays N seconds with a scripted pad-less bot and quits;
##                           --shot file.png  saves a screenshot at the end;  --wave W  start at wave W
##                           (add --heist for the train or --arena-run for the current campaign site).

var state := "title"
var arena: Arena
var ui: CanvasLayer
var fit: Control
var hud: Control
var title_s: Control
var game_select_s: Control
var design_s: Control
var shop_s: Control
var ability_s: Control
var difficulty_s: Control
var pause_s: Control
var over_s: Control
var over_title: Label
var over_text: Label
var level_music: AudioStreamPlayer
var character_studio := false
var continue_button: Button
var new_game_button: Button
var title_message: Label
var lab_s: Control
var relay_s: Control
var loading_s: Control
var _continue_screen := ""
var _wave_checkpoint: Dictionary = {}
var _shop_save_timer := 0.0
var settings_s: Control
var demo_s: Control
var _settings_return := "title"
var _settings_focus: Control
var _difficulty_return := "design"

# test hooks
var _auto := -1.0
var _shot := ""
var _t := 0.0
var _recorded_run := -1
var _recorded_result := -1
var _lost_text := ""   # death summary for the lab: only what the death cost (unbanked Science and blueprints)

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	# Character art is the current default work surface. Combat scripts explicitly
	# exercise the preserved game; --character-studio lets its own test use startup.
	character_studio = bool(ProjectSettings.get_setting("art/character_studio",true)) and not args.has("--combat")
	if OS.get_cmdline_args().has("--script") and not args.has("--character-studio"): character_studio = false
	get_window().title = "The Diabolical Doctor"
	process_mode = Node.PROCESS_MODE_ALWAYS
	if bool(ProjectSettings.get_setting("art/negative_space", false)) and not args.has("--original-art"):
		add_child(preload("res://fx/noir_grade.gd").new())
	elif bool(ProjectSettings.get_setting("art/color_pass", true)) and not args.has("--original-art"):
		add_child(preload("res://fx/color_grade.gd").new())
	# Temporary run track; continues through shops and pauses with the game.
	level_music = AudioStreamPlayer.new()
	level_music.bus = "Music"
	level_music.volume_db = -10.0
	level_music.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(level_music)
	arena = Arena.new(); arena.character_studio = character_studio
	arena.studio_waves = character_studio and not args.has("--practice") and not Run.is_test_process()
	arena.campaign_entry = character_studio and args.has("--mission")
	arena.arena_run = character_studio and not args.has("--practice") and not arena.campaign_entry and not Run.is_test_process()
	if args.has("--mission"): arena.studio_waves = character_studio
	if character_studio and args.has("--wave") and args.has("--arena-run"):
		arena.studio_waves = true
		arena.arena_run = true
	arena.studio_outdoors = not args.has("--blank-studio")
	arena.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(arena)
	arena.cleared.connect(_on_cleared); arena.died.connect(func(): _game_over(false))
	arena.visible = false
	ui = CanvasLayer.new(); ui.layer = 10; add_child(ui)
	fit = Control.new(); fit.theme = UiKit.theme(); fit.size = UiKit.DESIGN; fit.mouse_filter = Control.MOUSE_FILTER_IGNORE; ui.add_child(fit)
	get_viewport().size_changed.connect(_fit); _fit()
	hud = preload("res://ui/hud.gd").new(); hud.A = arena; fit.add_child(hud)
	_build_title(); _build_pause(); _build_over()
	settings_s=preload("res://ui/settings_screen.gd").new();fit.add_child(settings_s);settings_s.hide()
	settings_s.closed.connect(_close_settings)
	demo_s=preload("res://ui/demo_end_screen.gd").new();fit.add_child(demo_s);demo_s.hide()
	demo_s.replay.connect(_enter_lab);demo_s.title_requested.connect(_return_to_title);demo_s.wishlist.connect(_open_wishlist)
	game_select_s=preload("res://ui/game_select.gd").new();fit.add_child(game_select_s)
	game_select_s.chosen.connect(_select_game);game_select_s.back.connect(func(): _show("title"))
	game_select_s.delete_requested.connect(_delete_game)
	design_s = preload("res://ui/design_screen.gd").new(); design_s.hide(); design_s.begin.connect(_open_difficulty); fit.add_child(design_s)
	shop_s = preload("res://ui/shop_screen.gd").new(); shop_s.hide(); shop_s.next_wave.connect(_start_wave); fit.add_child(shop_s)
	difficulty_s = preload("res://ui/difficulty_screen.gd").new(); fit.add_child(difficulty_s); difficulty_s.chosen.connect(func(_l): _start_wave())
	difficulty_s.back.connect(_close_difficulty)
	lab_s=preload("res://ui/clone_lab.gd").new();lab_s.hide();fit.add_child(lab_s)
	lab_s.launch.connect(_launch_from_lab)
	lab_s.weapon_bench.connect(func():design_s.refresh();_show("design"))
	lab_s.leave.connect(_return_to_title)
	# Science funded in the lab can install a free module on this run: keep it in the resume point.
	lab_s.science_closed.connect(func():if state=="lab":_save_checkpoint("lab"))
	relay_s=preload("res://ui/neural_relay.gd").new();fit.add_child(relay_s)
	relay_s.completed.connect(_receive_clone)
	loading_s=preload("res://ui/loading_screen.gd").new();fit.add_child(loading_s)
	ability_s=preload("res://ui/ability_loadout_screen.gd").new();ability_s.arena=arena;fit.add_child(ability_s)
	ability_s.closed.connect(_close_abilities)
	var i := args.find("--autoplay"); if i >= 0: _auto = float(args[i + 1])
	i = args.find("--shot"); if i >= 0: _shot = args[i + 1]
	_show("title")
	# Opening company logo (ui/splash.gd) over a hidden title screen; never in test runs or capture hooks.
	if not character_studio and not Run.is_test_process() and _shot == "":
		title_s.visible = false; state = "splash"
		var splash: Control = load("res://ui/splash.gd").new(); fit.add_child(splash)
		splash.finished.connect(func(): _show("title"))
	i = args.find("--wave")
	if i >= 0:
		Run.new_run(); Run.wave = int(args[i + 1])
		var preview_difficulty := args.find("--difficulty")
		if preview_difficulty >= 0 and preview_difficulty + 1 < args.size():
			Run.difficulty = clampi(int(args[preview_difficulty + 1]), 1, Run.DIFFICULTY.size())
			Run.heat = Run.OPENING_HEAT[Run.difficulty - 1]
		if args.has("--heist"): Run.heist_wave = Run.wave   # play this wave as the train heist
		var j := args.find("--items")
		if j >= 0:
			for id in (args[j + 1] as String).split(","): Run.build.items.append(id)
			if Run.build.items.has("offhand"): Run.build.off = {"ammo": 1, "frame": 0, "items": []}
		# --ammo / --frame take an index or an id (e.g. --ammo hook --frame rifle)
		var k := args.find("--ammo"); if k >= 0: Run.build.ammo = _part_index(Run.AMMO, args[k + 1])
		k = args.find("--frame"); if k >= 0: Run.build.frame = _part_index(Run.FRAMES, args[k + 1])
		Run._rebuild_off()
		Run.recompute()
		_start_wave()
	elif character_studio and (Run.is_test_process() or args.has("--practice")):
		Run.new_run(); _start_wave()

func _part_index(table: Array, value: String) -> int:
	if value.is_valid_int(): return clampi(int(value), 0, table.size() - 1)
	var i := table.find_custom(func(d): return d.id == value)
	if i < 0: push_warning("unknown part: " + value)
	return maxi(i, 0)

func _fit() -> void:
	var vs := get_viewport().get_visible_rect().size
	var s := minf(vs.x / UiKit.DESIGN.x, vs.y / UiKit.DESIGN.y)
	fit.scale = Vector2(s, s); fit.size = vs / s

func is_playing() -> bool: return state == "play"

# =============== SCREENS ===============
func _build_title() -> void:
	title_s=preload("res://ui/title_screen.gd").new();fit.add_child(title_s)
	continue_button=title_s.continue_button;new_game_button=title_s.new_game_button;title_message=title_s.message
	title_s.continued.connect(_continue_game);title_s.select_game.connect(_open_game_select)
	title_s.settings.connect(_open_settings);title_s.wishlist.connect(_open_wishlist)
	title_s.quit_requested.connect(func():get_tree().quit())

func _build_pause() -> void:
	var s := UiKit.screen(860); pause_s = s[0]; fit.add_child(pause_s); var outer: VBoxContainer = s[1]
	outer.add_child(UiKit.title("PAUSED", 40))
	# Buttons on the left, the full build's stats on the right (refreshed each time the game pauses).
	var columns := HBoxContainer.new(); columns.add_theme_constant_override("separation", 28); outer.add_child(columns)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 10); columns.add_child(vb)
	var stats := HBoxContainer.new(); stats.add_theme_constant_override("separation", 22); stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(stats); pause_s.set_meta("stats", stats)
	var row := HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 12); vb.add_child(row)
	var r := UiKit.button("Resume", _resume); row.add_child(r)
	var second := UiKit.button("Weapon Lab",_enter_lab) if character_studio else UiKit.button("Give Up", func(): _game_over(false), true)
	row.add_child(second)
	var column: Array[Control] = [r]
	var settings_button:=UiKit.button("Settings",_open_settings,true);vb.add_child(settings_button);column.append(settings_button)
	if character_studio and OS.get_cmdline_user_args().has("--practice"):
		for id in ["shrink_pill","enlarge_pill","tesla_coil"]:
			var test_b := UiKit.button("Test "+Run.CONSUMABLE_NAMES[id],_studio_supply.bind(id)); vb.add_child(test_b); column.append(test_b)
	var title_b := UiKit.button("Title Screen",_return_to_title,true); vb.add_child(title_b); column.append(title_b)
	# Explicit D-pad neighbours: the geometric guess sent Right from Resume down to the wide
	# Title Screen button and nothing led back to Resume (playtest).
	r.focus_neighbor_right = r.get_path_to(second); second.focus_neighbor_left = second.get_path_to(r)
	r.focus_neighbor_left = r.get_path_to(r); second.focus_neighbor_right = second.get_path_to(second)
	second.focus_neighbor_bottom = second.get_path_to(column[1])
	second.focus_neighbor_top = second.get_path_to(second)
	for i in column.size():
		var c: Control = column[i]
		c.focus_neighbor_top = c.get_path_to(column[i - 1] if i > 0 else c)
		c.focus_neighbor_bottom = c.get_path_to(column[i + 1] if i + 1 < column.size() else c)
		if i > 0: c.focus_neighbor_left = c.get_path_to(c); c.focus_neighbor_right = c.get_path_to(c)
	pause_s.set_meta("focus", r)

func _refresh_pause_stats() -> void:
	var stats: HBoxContainer = pause_s.get_meta("stats")
	for c in stats.get_children(): c.queue_free()
	var rows: Array = Run.stats_rows()
	var half := ceili(rows.size() / 2.0)
	for part in [rows.slice(0, half), rows.slice(half)]:
		var grid := UiKit.stats_grid(part); grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL; stats.add_child(grid)

func _build_over() -> void:
	var s := UiKit.screen(600); over_s = s[0]; fit.add_child(over_s); var vb: VBoxContainer = s[1]
	over_title = UiKit.title("BUSTED!", 44, UiKit.BAD); vb.add_child(over_title)
	over_text = UiKit.label("", 16, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER); vb.add_child(over_text)
	var b := UiKit.button("Back to the Lab", _enter_lab); b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; vb.add_child(b)
	over_s.set_meta("focus", b)

func _show(st: String) -> void:
	state = st
	if st != "play": arena.beam_audio.reset()
	settings_s.visible=st=="settings";demo_s.visible=st=="demo_end"
	loading_s.visible=st=="loading"
	title_s.visible = st == "title"; design_s.visible = st == "design"; shop_s.visible = st == "shop"
	difficulty_s.visible = st == "difficulty"
	game_select_s.visible=st=="game_select"
	lab_s.visible=st=="lab";relay_s.visible=st=="relay"
	pause_s.visible = st == "paused"; over_s.visible = st == "over"
	ability_s.visible = st == "abilities"
	var combat_visible: bool=st in ["play","paused","abilities"] or (st=="settings" and _settings_return=="paused")
	hud.visible = not arena.sandbox() and combat_visible
	arena.visible = combat_visible
	# A hidden arena must not keep fighting while the title or a menu is open.
	arena.process_mode = Node.PROCESS_MODE_PAUSABLE if combat_visible else Node.PROCESS_MODE_DISABLED
	arena.fx_layer.visible = arena.visible
	get_tree().paused = st in ["paused", "abilities"] or (st=="settings" and _settings_return=="paused")
	if st in ["play", "shop"]:
		if level_music.stream==null:
			level_music.stream=Sfx.recording("res://audio/doctor_diabolical_scratch.mp3")
			if level_music.stream!=null:level_music.stream.loop=true
		if level_music.stream!=null and not level_music.playing: level_music.play()
	elif st not in ["paused", "abilities"] and not (st=="settings" and _settings_return=="paused"):
		level_music.stop()
	match st:
		"title":
			title_s.refresh_edition(demo_enabled(),demo_last_wave(),not steam_url().is_empty())
			continue_button.disabled = _continue_screen=="" and _saved_game().is_empty()
			continue_button.focus_mode = Control.FOCUS_NONE if continue_button.disabled else Control.FOCUS_ALL
			title_message.text=""
			(continue_button if not continue_button.disabled else new_game_button).grab_focus()
		"game_select": game_select_s.call_deferred("focus_default")
		"paused": _refresh_pause_stats(); (pause_s.get_meta("focus") as Control).grab_focus()
		"settings": settings_s.call_deferred("focus_default")
		"demo_end": demo_s.call_deferred("focus_default")
		"abilities": ability_s.call_deferred("focus_default")
		"over": (over_s.get_meta("focus") as Control).grab_focus()
		"design": design_s.call_deferred("focus_default")
		"shop": shop_s.call_deferred("focus_default")
		"difficulty": difficulty_s.call_deferred("focus_default")
		"lab": lab_s.grab_focus()
		"play": var f := get_viewport().gui_get_focus_owner(); if f: f.release_focus()

# =============== FLOW ===============
func _open_settings() -> void:
	if state not in ["title","paused"]:return
	_settings_return=state;_settings_focus=get_viewport().gui_get_focus_owner()
	_show("settings");settings_s.open()

func _close_settings() -> void:
	if state!="settings":return
	_show(_settings_return)
	if is_instance_valid(_settings_focus):_settings_focus.call_deferred("grab_focus")

func demo_enabled() -> bool:
	var args:=OS.get_cmdline_user_args()
	return bool(ProjectSettings.get_setting("game/demo_enabled",true)) and not args.has("--practice") and not args.has("--full-game")

func demo_last_wave() -> int:
	return clampi(int(ProjectSettings.get_setting("game/demo_last_wave",15)),1,int(Run.RULES.waves.last))

func steam_url() -> String:
	var url:=String(ProjectSettings.get_setting("game/steam_store_url","")).strip_edges()
	if url.begins_with("https://store.steampowered.com/app/"):return url
	var app_id:=String(ProjectSettings.get_setting("game/steam_app_id","")).strip_edges()
	return "https://store.steampowered.com/app/%s/"%app_id if app_id.is_valid_int() and int(app_id)>0 else ""

func _open_wishlist() -> void:
	var url:=steam_url()
	if not url.is_empty():OS.shell_open(url)

func _complete_demo() -> void:
	_continue_screen="";_wave_checkpoint.clear()
	if not Run.save_slots.clear_resume():push_warning(Run.save_slots.error)
	if not Run.save_slots.note_achievement("demo_complete"):push_warning(Run.save_slots.error)
	_recorded_result=Run.run_serial;arena.state="over"
	demo_s.refresh(demo_last_wave(),not steam_url().is_empty());Sfx.play("win");_show("demo_end")

func _open_game_select() -> void:
	if state=="loading":return
	_show("loading")
	await get_tree().process_frame
	await get_tree().process_frame
	game_select_s.refresh();_show("game_select")

func _select_game(slot: int) -> void:
	if state=="loading":return
	if slot==Run.save_slots.active_slot and _continue_screen!="":
		var screen:=_continue_screen;_continue_screen="";_show(screen);return
	_show("loading")
	await get_tree().process_frame
	await get_tree().process_frame
	var game:=_saved_game(slot)
	if not game.is_empty():
		await _preload_enemy_art(false,game.checkpoint)
		_restore_game(game);return
	var summary: Dictionary=Run.save_slots.summary(slot)
	if summary.has("resume"):
		game_select_s.message.text="This saved run could not be loaded.";_show("game_select");return
	if not Run.select_save_slot(slot):
		game_select_s.message.text=Run.save_slots.error;_show("game_select");return
	_continue_screen=""
	Run.new_run()
	# Arena development uses the current sprite style and approved roster.
	arena.campaign_entry = character_studio and OS.get_cmdline_user_args().has("--mission")
	arena.arena_run = character_studio and not arena.campaign_entry
	arena.studio_waves=character_studio
	await _preload_enemy_art()
	if _can_choose_arena_difficulty():
		_choose_difficulty("game_select")
		return
	_start_wave()
	if Run.is_test_process():arena.begin_arrival()

func _preload_enemy_art(force:=false,checkpoint: Dictionary={}) -> void:
	if Run.is_test_process() and not force:return
	var studio: bool=checkpoint.get("character_studio",character_studio)
	var kinds: Array=arena._studio_wait.keys() if studio else EnemyArt.Painter.KINDS.duplicate()
	if studio:
		for pair in [[arena.arena_female_cop_ready,"cop_female"],[arena.arena_dog_ready,"dog"],[arena.arena_swat_ready,"swat_shield"]]:
			if pair[0] and (pair[1]=="cop_female" or not checkpoint.get("arena_run",arena.arena_run)):kinds.append(pair[1])
		if checkpoint.get("arena_run",arena.arena_run):
			var wave: int=checkpoint.get("run",{}).get("wave",Run.wave)
			var difficulty: int=checkpoint.get("run",{}).get("difficulty",Run.difficulty)
			var roster=preload("res://game/arena_roster.gd")
			for row in roster.ENTRIES:
				if row[0]=="k9" and not arena.arena_dog_ready:continue
				if row[0]=="swat_shield" and not arena.arena_swat_ready:continue
				if wave>=int(row[1]) and EnemyArt.Sheets.EditedArt.has(row[3],"idle"):kinds.append(row[3])
			for pair in [["brute","brute_female"],["medic","medic_female"]]:
				if kinds.has(pair[0]) and EnemyArt.Sheets.EditedArt.has(pair[1],"idle"):kinds.append(pair[1])
			var boss_spec: Variant=roster.boss_for(wave,difficulty)
			if boss_spec!=null:kinds.append("hero_"+boss_spec.id)
	if arena.arena_clay_ready:
		for base in arena.CLAY_VARIANTS:
			if kinds.has(base):kinds.append(arena.CLAY_VARIANTS[base])
	kinds=kinds.filter(func(kind):return not EnemyArt.SPR.has(kind))
	if kinds.is_empty():return
	# This task touches image/resources only. Scene nodes remain on the main thread.
	var task:=WorkerThreadPool.add_task(EnemyArt.prepare.bind(kinds))
	while not WorkerThreadPool.is_task_completed(task):await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)

func _delete_game(slot: int) -> void:
	var was_active: bool=Run.save_slots.active_slot==slot
	if not Run.delete_save_slot(slot):
		game_select_s.message.text=Run.save_slots.error;return
	if was_active:
		_continue_screen="";_wave_checkpoint.clear();_recorded_run=-1;_recorded_result=-1
	game_select_s.refresh();game_select_s.buttons[slot-1].grab_focus()

func _return_to_title() -> void:
	if Run.save_slots.active_slot>0 and not arena.sandbox() and state in ["play","paused","abilities","shop","design","difficulty","lab"]:
		_continue_screen="play" if state in ["paused", "abilities"] else state
		if state=="shop":_save_checkpoint("shop")
		if state=="lab":_save_checkpoint("lab")
	_show("title")

func _saved_game(slot:=0) -> Dictionary:
	for game in Run.save_slots.resume_games():
		if slot>0 and int(game.slot)!=slot:continue
		var checkpoint: Dictionary=game.checkpoint
		if checkpoint.get("version")!=1 or checkpoint.get("screen") not in ["play","shop","lab"]:continue
		if not checkpoint.get("run") is Dictionary or not Run.valid_snapshot(checkpoint.run):continue
		if not checkpoint.get("character_studio") is bool or not checkpoint.get("arena_run") is bool or not checkpoint.get("campaign_entry") is bool:continue
		return game
	return {}

func _continue_game() -> void:
	if state=="loading":return
	if _continue_screen!="":
		var screen:=_continue_screen;_continue_screen="";_show(screen);return
	var game:=_saved_game()
	if game.is_empty():return
	_show("loading")
	await get_tree().process_frame
	await get_tree().process_frame
	await _preload_enemy_art(false,game.checkpoint)
	_restore_game(game)

func _restore_game(game: Dictionary) -> void:
	if not Run.select_save_slot(int(game.slot)):
		_show("title");title_message.text=Run.save_slots.error;return
	var checkpoint: Dictionary=game.checkpoint
	if not Run.restore_snapshot(checkpoint.run):_show("title");title_message.text="This saved run could not be loaded.";return
	_continue_screen=""
	_recorded_run=Run.run_serial if checkpoint.screen!="lab" else -1
	character_studio=checkpoint.character_studio;arena.character_studio=character_studio
	arena.arena_run=checkpoint.arena_run;arena.campaign_entry=checkpoint.campaign_entry
	arena.studio_waves=character_studio
	if checkpoint.screen!="lab" and demo_enabled() and Run.wave>demo_last_wave():_complete_demo();return
	if checkpoint.screen=="lab":lab_s.begin();_show("lab")
	elif checkpoint.screen=="shop":
		arena.start_wave();shop_s.refresh();_show("shop")
	else:_start_wave()

func _save_checkpoint(screen: String) -> void:
	if Run.save_slots.active_slot==0 or arena.sandbox():return
	var checkpoint: Dictionary
	if screen=="play" and not _wave_checkpoint.is_empty():checkpoint=_wave_checkpoint
	else:
		checkpoint={"version":1,"screen":screen,"run":Run.run_snapshot(),"character_studio":character_studio,"arena_run":arena.arena_run,"campaign_entry":arena.campaign_entry}
	if not Run.save_slots.save_resume(checkpoint):push_warning(Run.save_slots.error)

func _enter_lab() -> void:
	if Run.save_slots.active_slot==0 and not Run.is_test_process():_open_game_select();return
	arena.state="done"
	Run.new_run();lab_s.begin();_show("lab");_save_checkpoint("lab")

func _launch_from_lab() -> void:
	if state!="lab":return
	if _can_choose_arena_difficulty():
		_choose_difficulty("lab")
		return
	_start_wave()
	if Run.is_test_process():arena.begin_arrival()

## What dying threw away: Science and blueprints carried since the last cleared wave.
func _death_losses() -> String:
	var lost: Array=[]
	if Run.intel.pending>0:lost.append("%d Science"%Run.intel.pending)
	for k in Run.unlocks.pending:lost.append(Run.part_name(k)+" blueprint")
	return "LOST: "+", ".join(lost) if not lost.is_empty() else "Nothing lost"

func _receive_clone() -> void:
	if state!="relay":return
	var result:=_lost_text;_lost_text=""
	Run.new_run();lab_s.begin(true,result);_show("lab");_save_checkpoint("lab")

## After designing the weapon: pick the run's difficulty.
func _open_difficulty() -> void:
	if character_studio: _show("lab");_save_checkpoint("lab");return
	_choose_difficulty("design")

func _can_choose_arena_difficulty() -> bool:
	return arena.arena_run and not demo_enabled() and Run.unlocks.difficulty_available(2)

func _choose_difficulty(return_screen: String) -> void:
	_difficulty_return = return_screen
	difficulty_s.back_button.text = "Back to Game Select" if return_screen == "game_select" else "Back to Weapon Lab"
	difficulty_s.refresh(arena.arena_run)
	_show("difficulty")

func _close_difficulty() -> void:
	if _difficulty_return == "lab": lab_s.begin()
	_show(_difficulty_return)

func _start_wave() -> void:
	# Older full-game checkpoints may have progressed beyond the demo boundary.
	if demo_enabled() and Run.wave>demo_last_wave():_complete_demo();return
	if Run.save_slots.active_slot>0:
		if _recorded_run!=Run.run_serial:
			Run.save_slots.note_run();_recorded_run=Run.run_serial
		Run.save_slots.note_wave(Run.wave)
	if not character_studio or arena.arena_run: Run.note_wave_reached(Run.wave)   # meta unlocks: "reach wave N"
	arena.start_wave()
	_wave_checkpoint={"version":1,"screen":"play","run":Run.run_snapshot(),"character_studio":character_studio,"arena_run":arena.arena_run,"campaign_entry":arena.campaign_entry}
	_save_checkpoint("play")
	if Run.wave==1 and not Run.is_test_process():arena.begin_arrival()
	_show("play")

func _on_cleared() -> void:
	if state!="play":return
	if demo_enabled() and Run.wave>=demo_last_wave():_complete_demo();return
	if arena.opening_mission and _auto >= 0:
		print("Opening mission cleared at %.1fs with %.1f HP" % [_t, arena.P.hp])
	if Run.wave >= (Arena.WORLD_WAVES if character_studio and not arena.arena_run else int(Run.RULES.waves.last)): _game_over(true); return
	Run.open_shop_for_next_wave(); shop_s.refresh(); _show("shop")
	_save_checkpoint("shop")

func _resume() -> void:
	for action in ["dash","consume","boss_action","consume_cycle","detonate","fire","fire_off","shove"]:Input.action_release(action)
	_show("play")

func _studio_supply(id: String) -> void:
	Run.consumables_owned[id] = true; Run.ability_slots.x = id
	arena.consumables.use_cd = 0.0; arena.consumables.cooldowns.erase(id); arena.consumables.use_ability(arena, id)
	_resume()

func _game_over(win: bool) -> void:
	arena.microwave.reset()
	if not win:
		_lost_text=_death_losses()
		Run.intel.discard_pending(); Run.unlocks.discard_pending()
	else: Run.unlocks.bank_pending()
	_continue_screen="";_wave_checkpoint={}
	if not Run.save_slots.clear_resume():push_warning(Run.save_slots.error)
	if _recorded_result!=Run.run_serial:
		Run.save_slots.note_result(win,arena.P.hp<=0.0);_recorded_result=Run.run_serial
	arena.state = "over"
	over_title.text = "CITY CONQUERED!" if win else ["BUSTED!","FOILED AGAIN!","CURSES!","MEDDLING COPPERS!"].pick_random()
	over_title.add_theme_color_override("font_color", UiKit.NEON if win else UiKit.BAD)
	if win and character_studio:
		over_title.text = "ARENA CLEARED!" if arena.arena_run else "STREET CLEARED!"
		over_text.text = "You survived waves 1-%d.\n%d cops defeated · %d scrap looted" % [Run.wave, Run.kills, Run.total_scrap]
	elif win: over_text.text = "You survived all 20 waves on %s.\nThe city is yours.\n%d cops defeated · %d scrap looted" % [Run.difficulty_name(), Run.kills, Run.total_scrap]
	else: over_text.text = "Arrested on wave %d (%s).\n%d cops defeated · %d scrap looted · %d modules" % [Run.wave, Run.difficulty_name(), Run.kills, Run.total_scrap, Run.build.items.size()]
	over_text.text += "\n" + Run.display_name()
	if not win and Run.unlocks.best_wave > 0: over_text.text += "  ·  furthest: wave %d" % Run.unlocks.best_wave
	if not Run.unlocks.fresh.is_empty():
		over_text.text += "\n\n🔓 Blueprints secured: %s" % ", ".join(Run.unlocks.fresh.map(Run.part_name))
	if Run.unlocks.fresh_difficulty > 0:
		over_text.text += "\n\n🔓 " + Run.difficulty_name(Run.unlocks.fresh_difficulty)
	Sfx.play("win" if win else "lose")
	if not win:
		var frame: Texture2D=null
		if DisplayServer.get_name()!="headless":
			var image:=get_viewport().get_texture().get_image()
			if image!=null:frame=ImageTexture.create_from_image(image)
		var head: Vector2=arena.villain.anchor("head")
		var screen_head:=arena.get_viewport().get_canvas_transform()*head
		screen_head/=fit.scale
		relay_s.begin(screen_head,frame);_show("relay")
	else:_show("over")

func _open_abilities() -> void:
	if state != "play" or arena.state != "play": return
	ability_s.refresh(); _show("abilities"); Sfx.play("ui")

func _close_abilities() -> void:
	if state != "abilities": return
	# B is also Dash. Clearing combat presses prevents a close or a menu-time trigger
	# from leaking into the first resumed frame; cooldowns and the wave stay untouched.
	for action in ["dash", "consume", "boss_action", "consume_cycle", "detonate", "fire", "fire_off", "shove"]:
		Input.action_release(action)
	_show("play"); Sfx.play("ui")

func _input(e: InputEvent) -> void:
	# Tab normally moves native focus, so the modal closes before GUI consumes it.
	if state == "abilities" and (e.is_action_pressed("ability_menu") or e.is_action_pressed("menu_back") or e.is_action_pressed("pause")):
		_close_abilities(); get_viewport().set_input_as_handled()

func _unhandled_input(e: InputEvent) -> void:
	if state=="settings":return
	if state=="demo_end" and (e.is_action_pressed("menu_back") or e.is_action_pressed("pause")):
		_return_to_title();get_viewport().set_input_as_handled();return
	if state == "play" and e.is_action_pressed("ability_menu"):
		_open_abilities(); get_viewport().set_input_as_handled(); return
	if (e.is_action_pressed("menu_back") or e.is_action_pressed("pause")) and state=="game_select":
		_show("title");get_viewport().set_input_as_handled();return
	if e.is_action_pressed("menu_back") and state in ["design","difficulty"]:
		if state == "difficulty": _close_difficulty()
		else: _show("lab")
		Sfx.play("ui"); get_viewport().set_input_as_handled(); return
	if e.is_action_pressed("menu_back") and state == "paused":
		_resume(); Sfx.play("ui"); get_viewport().set_input_as_handled(); return
	if e.is_action_pressed("pause"):
		if state == "play": _show("paused"); get_viewport().set_input_as_handled()
		elif state == "paused": _resume(); get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == "play" and _auto < 0: _show("paused")
	if what == NOTIFICATION_WM_CLOSE_REQUEST and state=="shop":_save_checkpoint("shop")
	if what == NOTIFICATION_WM_CLOSE_REQUEST and state=="lab":_save_checkpoint("lab")

# =============== TEST HOOKS ===============
func _process(dt: float) -> void:
	if state=="shop":
		_shop_save_timer+=dt
		if _shop_save_timer>=1.0:_shop_save_timer=0.0;_save_checkpoint("shop")
	if arena.sandbox() and state == "play":
		hud.visible = arena.P.size_t>0.0 or not arena.consumables.coils.is_empty() or not Run.owned_abilities().is_empty()
	if _auto < 0: return
	if arena.opening_mission and state in ["shop", "over"] and OS.get_cmdline_user_args().has("--mission"):
		_finish(); return
	_t += dt
	if state == "title": _enter_lab()
	elif state == "lab" and lab_s.phase=="idle":lab_s.enter_chamber()
	elif state == "design" and _t > 0.5: _open_difficulty()
	elif state == "difficulty": difficulty_s.first_button.pressed.emit()
	elif state == "shop":
		for i in Run.offers.size(): Run.buy(i)
		_start_wave()
	elif state == "over" and _t < _auto - 0.5: _enter_lab()
	if state == "play": _bot(dt)
	if _t >= _auto: _finish()

func _bot(_dt: float) -> void:
	# a dumb bot: circle the arena centre, aim at the nearest cop, hold fire (via the input actions)
	var P := arena.P
	var c: Vector2 = arena.arena_level.spawn + Vector2(cos(_t * 0.7), sin(_t * 0.7)) * 220
	if arena.opening_mission or arena.site_heist.in_progress():
		c = arena.opening_mission.bot_target(arena, _t) if arena.opening_mission else arena.site_heist.target()
		var here := Vector2(P.x,P.y)
		if not arena.nav.clear_segment(here,c,P.r + 2):
			var path: PackedVector2Array = arena.nav.path(here,c)
			for i in range(path.size()-1,-1,-1):
				if here.distance_to(path[i]) > 12 and arena.nav.clear_segment(here,path[i],P.r + 1):
					c = path[i]
					break
	var mv := (c - Vector2(P.x, P.y)).limit_length(60) / 60.0
	_axis("move_right", maxf(0, mv.x)); _axis("move_left", maxf(0, -mv.x)); _axis("move_down", maxf(0, mv.y)); _axis("move_up", maxf(0, -mv.y))
	var e := arena.nearest_foe(P.x, P.y)
	if e:
		if arena.opening_mission:
			var hitbox := EnemyView.hurt_shape(e)
			var target: Vector2 = (hitbox.high + hitbox.low) / 2
			P.aim = (target - arena.villain.shoulder_global()).angle()
		else: P.aim = atan2(e.y - P.y, e.x - P.x)
	Controls.aim_src = "pad"
	if e: Input.action_press("fire")
	else: Input.action_release("fire")
	if Run.build.off != null: Input.action_press("fire_off")
	if arena.mines.size() > 3: Input.action_press("detonate")
	else: Input.action_release("detonate")

func _axis(a: String, v: float) -> void:
	if v > 0.05: Input.action_press(a, v)
	else: Input.action_release(a)

func _finish() -> void:
	if arena.opening_mission:
		print("Mission progress: %d roadblocks, room=%s, player=(%d,%d)" % [arena.opening_mission.block, arena.opening_mission.bank.room, arena.P.x, arena.P.y])
	_auto = -1
	print("AUTOPLAY done: state=%s wave=%d kills=%d scrap=%d hp=%.1f enemies=%d lights=%d" % [state, Run.wave, Run.kills, Run.scrap, arena.P.hp, arena.enemies.size(), arena.lights.count()])
	if _shot != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_shot)
		print("shot saved: ", _shot)
	get_tree().quit()
