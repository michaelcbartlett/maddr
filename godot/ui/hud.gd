extends Control
## In-game HUD (index.html drawHUD + drawObjective). Drawn in the 960x540 UI space.

var A: Arena
var font: Font
var _last_hp := -1.0
var _hurt := 0.0     # seconds left on the red hit flash
var _last_player
var _last_t := 0.0

func _ready() -> void:
	font = UiKit.mono(); mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(_dt: float) -> void:
	# Main owns visibility, including title, shop, pause and ending screens.
	if visible: queue_redraw()

func _txt(p: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, shadow := true) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := p.x - (w / 2 if align == HORIZONTAL_ALIGNMENT_CENTER else (w if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
	if shadow: draw_string(font, Vector2(x + 2, p.y + 2), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, col.a * 0.8))
	draw_string(font, Vector2(x, p.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

## Instrument panels keep every figure readable against weather, reflections and combat effects.
func _panel(rect: Rect2, accent := UiKit.LINE) -> void:
	draw_rect(Rect2(rect.position + Vector2(0, 3), rect.size), Color(0, 0, 0, 0.28))
	draw_rect(rect, Color(0.035, 0.065, 0.064, 0.94))
	draw_rect(rect, Color(accent, 0.62), false, 1.0)
	draw_line(rect.position, rect.position + Vector2(26, 0), accent, 2.0)

func _binding(action: String) -> String:
	if Controls.has_method("action_label"): return Controls.call("action_label", action).to_upper()
	return "SPACE" if action == "detonate" else action.to_upper()

func _fitted(text: String, width: float, point_size: int) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, point_size).x <= width: return text
	while text.length() > 1 and font.get_string_size(text + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, point_size).x > width: text = text.left(-1)
	return text + "…"

func _draw() -> void:
	if A == null: return
	if A.sandbox():
		if A.P.size_t > 0.0: _txt(Vector2(16, 28), "%s · %.1fs" % [Run.CONSUMABLE_NAMES[A.P.size_effect], A.P.size_t], 12, Color("#c8abff"))
		elif not A.consumables.coils.is_empty(): _txt(Vector2(16, 28), "Tesla coils · %d" % A.consumables.coils.size(), 12, Color("#8beaff"))
		return
	var W := size.x; var H := size.y; var pad := 14.0
	var P := A.P; var D := Run.D
	var health := clampf(P.hp / maxf(float(D.maxHp), 1.0), 0.0, 1.0)
	_danger(W, H, health); _threats(W, H)
	# Keep persistent information small so the city and combat remain the focus.
	var hp_color := UiKit.BAD if health < LOW_HP else Color("#93e3ae")
	if health < LOW_HP and A.state == "play": hp_color = hp_color.lerp(Color.WHITE, 0.15 + 0.15 * sin(A.time * 7.0))
	_panel(Rect2(pad, pad, 160, 58), hp_color if health < LOW_HP else UiKit.LINE)
	_txt(Vector2(pad + 10, pad + 17), "HP", 10, hp_color, HORIZONTAL_ALIGNMENT_LEFT, false)
	_txt(Vector2(pad + 150, pad + 18), "%d / %d" % [ceili(P.hp), D.maxHp], 13, UiKit.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, false)
	draw_rect(Rect2(pad + 10, pad + 25, 140, 6), Color("#263333"))
	draw_rect(Rect2(pad + 10, pad + 25, 140 * health, 6), hp_color)
	_txt(Vector2(pad + 10, pad + 48), "SCRAP", 10, UiKit.DIM, HORIZONTAL_ALIGNMENT_LEFT, false)
	_txt(Vector2(pad + 150, pad + 48), str(Run.scrap), 14, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, false)
	var cx := W * 0.5
	if A.opening_mission:
		_txt(Vector2(cx, pad + 16), "MERCANTILE DISTRICT", 12, UiKit.NEON, HORIZONTAL_ALIGNMENT_CENTER)
		_txt(Vector2(cx, pad + 39), _fitted(A.opening_mission.objective(), 300, 13), 13, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_txt(Vector2(cx, pad + 17), "Wave %d" % Run.wave, 16, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		var seconds := maxi(0, ceili(A.wave_t))
		var clock := "%d:%02d" % [seconds / 60, seconds % 60]
		var overtime: bool = A.opening_boss_overtime() and A.state == "play"
		_txt(Vector2(cx, pad + 44), "DEFEAT IRONCLAD" if overtime else clock, 13 if overtime else 22, BAD_if(A.wave_t <= 5 and A.state == "play"), HORIZONTAL_ALIGNMENT_CENTER)
	# Arm equipment and temporary effects preserve all gameplay status feedback.
	var statuses: Array = []
	if Run.ability_required("reload"):
		statuses.append(["RELOADING" if A.weapon_fire.reload_left>0.0 else "%d / 6 ROUNDS" % A.weapon_fire.rounds,UiKit.GOLD])
	if not A.weapon_fire.active_discs(A,0).is_empty():statuses.append(["FIRE TO RECALL",Color("#7df9ff")])
	if Run.intel.pending > 0: statuses.append(["INTEL %d · CLEAR TO BANK" % Run.intel.pending, Color("#ff6ad5")])
	var arm_color := Color("#7defff")
	if Run.build.off != null:
		var kind: String = Run.arm_off().get("kind", "gun")
		if kind == "gun": statuses.append(["REAR GUN EQUIPPED", arm_color])
		else:
			var melee := not Run.melee_spec().is_empty()
			var cooldown: float = P.melee_cd if melee else float(Run.arm_cooldowns.get(kind, 0.0))
			arm_color = Color("#78dbff") if kind == "time_freeze" else (Color(A.MELEE_COLORS[kind]) if melee else Color("#ff9670"))
			statuses.append([Run.arm_name(kind).to_upper() + (" · READY" if cooldown <= 0 else " · %.1fs" % cooldown), arm_color])
	elif Run.CNT.get("bionic_arm", 0) > 0: statuses.append(["BIONIC FIST", UiKit.NEON])
	if P.poison_t > 0.0: statuses.append(["POISONED", Color("#a0e467")])
	if P.burn_t > 0.0: statuses.append(["BURNING", Color("#ff9670")])
	if P.disguise_t > 0.0: statuses.append(["DISGUISED · %.1fs" % P.disguise_t, Color("#bf9aff")])
	if P.size_t > 0.0: statuses.append(["%s · %.1fs" % [Run.CONSUMABLE_NAMES[P.size_effect], P.size_t], Color("#c8abff")])
	if A.consumables.pads.size() == 1: statuses.append(["PLACE SECOND PAD", Color("#bf9aff")])
	elif A.consumables.pads.size() == 2: statuses.append(["STEP ON A PAD · ONE TRIP", Color("#bf9aff")])
	if not A.consumables.coils.is_empty(): statuses.append(["TESLA COILS · %d" % A.consumables.coils.size(), Color("#8beaff")])
	if not A.mines.is_empty(): statuses.append(["%s  DETONATE · %d/8 MINES" % [_binding("detonate"), A.mines.size()], Color("#ff9670")])
	for i in statuses.size():
		var label: String = _fitted(statuses[i][0], 200, 10)
		var rect := Rect2(pad, pad + 65 + i * 23, minf(220, font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 20), 21)
		draw_rect(rect, Color(0.035, 0.065, 0.064, 0.90))
		draw_rect(Rect2(rect.position, Vector2(2, 21)), statuses[i][1])
		_txt(rect.position + Vector2(9, 14), label, 10, statuses[i][1], HORIZONTAL_ALIGNMENT_LEFT, false)
	var boss := A.boss
	if boss != null and not boss.dead:
		var bw := minf(280.0, W * 0.35)
		_panel(Rect2(cx - bw / 2, pad + 57, bw, 32), UiKit.GOLD)
		_txt(Vector2(cx, pad + 72), boss.hero_name.to_upper(), 11, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, false)
		draw_rect(Rect2(cx - bw / 2 + 10, pad + 79, bw - 20, 5), Color("#3a3520"))
		draw_rect(Rect2(cx - bw / 2 + 10, pad + 79, (bw - 20) * clampf(boss.hp / boss.max_hp, 0.0, 1.0), 5), UiKit.GOLD)
	if A.heist.active: _draw_heist(W, pad + 12)
	if A.bank_vault.active or A.bank_vault.message_t > 0.0:
		var bv = A.bank_vault
		var oy := pad + (112 if boss != null and not boss.dead else 72)
		_txt(Vector2(cx, oy), bv.objective(), 12, UiKit.GOLD if bv.opened else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		if not bv.opened and Run.ITEM.has(Run.bank_reward()):
			_txt(Vector2(cx, oy + 16), "VAULT REWARD: " + Run.ITEM[Run.bank_reward()].name.to_upper(), 10, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	if A.banner_t > 0:
		var alpha := minf(1.0, A.banner_t * 2)
		var banner_width := minf(W - 80, font.get_string_size(A.banner_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 56)
		draw_rect(Rect2(cx - banner_width / 2, H * 0.32 - 35, banner_width, 50), Color(0.02, 0.05, 0.04, 0.85 * alpha))
		_txt(Vector2(cx, H * 0.32), _fitted(A.banner_txt, banner_width - 28, 28), 28, Color(UiKit.NEON, alpha), HORIZONTAL_ALIGNMENT_CENTER)
	if A.ironclad_title_t > 0.0: _draw_boss_title(W, H, "CAPTAIN IRONCLAD", A.ironclad_title_t)
	if A.surge_title_t > 0.0: _draw_boss_title(W, H, "STATIC SURGE", A.surge_title_t)

func _draw_boss_title(width: float,height: float,label: String,remaining: float) -> void:
	var font=preload("res://fonts/bangers/Bangers-Regular.ttf")
	var elapsed: float=1.6-remaining
	var fade:=minf(1.0,remaining/0.3)
	var pop:=lerpf(1.35,1.0,smoothstep(0.0,0.18,elapsed))
	var center:=Vector2(width*0.5,height*0.65)
	draw_set_transform(center,-0.045,Vector2.ONE*pop)
	var span:=minf(760.0,width*0.84)
	var burst:=PackedVector2Array()
	for i in 24:
		var angle:=float(i)*TAU/24.0
		var radius:=1.0 if i%2==0 else 0.84
		burst.append(Vector2(cos(angle)*span*0.55,sin(angle)*72)*radius)
	draw_colored_polygon(burst,Color(Color("#d63a2f"),fade*0.95))
	var font_size:=mini(76,int(span/font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,76).x*76.0))
	var extent: Vector2=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size)
	var position:=Vector2(-extent.x*0.5,float(font_size)*0.33)
	draw_string_outline(font,position+Vector2(3,4),label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,8,Color(0.03,0.02,0.04,fade))
	draw_string(font,position,label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,Color(1.0,0.85,0.25,fade))
	draw_set_transform(Vector2.ZERO)

## Train heist: one segment per car, filled up to the villain; the vault is the gold block at the end.
func _draw_heist(W: float, pad: float) -> void:
	var h = A.heist; var n: int = h.car_count()
	var bw := minf(440.0, W * 0.5); var x0 := W / 2 - bw / 2; var y := pad + 56
	var seg := (bw - (n - 1) * 3.0) / n
	var prog: float = 1.0 if h.won else h.progress(A.P.x)
	draw_rect(Rect2(x0 - 3, y - 3, bw + 6, 16), Color("#0a0f0f"))
	for i in n:
		var sx := x0 + i * (seg + 3.0)
		var last := i == n - 1
		draw_rect(Rect2(sx, y, seg, 10), Color("#4a3a10") if last else Color("#2a2420"))
		var fill := clampf(prog * n - i, 0.0, 1.0)
		if fill > 0.0: draw_rect(Rect2(sx, y, seg * fill, 10), UiKit.GOLD if last else Color("#c8603a"))
	var px := x0 + bw * prog
	draw_rect(Rect2(px - 2, y - 4, 4, 18), Color.WHITE)
	_txt(Vector2(x0 + bw + 8, y + 10), "VAULT", 10, UiKit.GOLD)
	var text := ""
	if h.message_t > 0.0 or h.won or h.failed: text = h.message
	else:
		var car: int = h.car_at(A.P.x)
		text = "TRAIN HEIST · %s (%d/%d) · REACH THE VAULT BEFORE TIME RUNS OUT" % [h.car_name(car), car + 1, n]
	_txt(Vector2(W / 2, y + 30), text, 12, UiKit.GOLD if h.won else (UiKit.BAD if h.failed else Color.WHITE), HORIZONTAL_ALIGNMENT_CENTER)
	if not h.won and not h.failed:
		_txt(Vector2(W / 2, y + 46), "REWARD: " + Run.ITEM[Run.heist_reward()].name.to_upper() if Run.ITEM.has(Run.heist_reward()) else "", 10, Color(1, 0.86, 0.4, 0.8), HORIZONTAL_ALIGNMENT_CENTER)

func BAD_if(c: bool) -> Color: return UiKit.BAD if c else Color.WHITE

const LOW_HP := 0.3

## Red screen-edge flash on every hit, and a slow pulse while health is low.
func _danger(W: float, H: float, f: float) -> void:
	var dt := clampf(A.time - _last_t, 0.0, 0.1); _last_t = A.time
	if _last_player!=A.P:_last_hp=-1.0;_hurt=0.0;_last_player=A.P
	# A lower maximum from equipment is not a hit, nor is entering a new body/wave.
	if _last_hp >= 0.0 and A.P.hp < minf(_last_hp,float(Run.D.maxHp)) - 0.01: _hurt = 0.35
	_last_hp = A.P.hp
	_hurt = maxf(0.0, _hurt - dt)
	if A.state != "play": return
	var a := _hurt / 0.35 * 0.55
	if f < LOW_HP: a = maxf(a, (0.16 + 0.12 * sin(A.time * 5.0)) * (1.0 - f / LOW_HP * 0.5))
	if a <= 0.01: return
	for k in 6:   # soft border: stacked bands fading inward
		var t := 6.0 + k * 7.0; var c := Color(0.9, 0.06, 0.06, a * (1.0 - k / 6.0) * 0.45)
		draw_rect(Rect2(0, 0, W, t), c); draw_rect(Rect2(0, H - t, W, t), c)
		draw_rect(Rect2(0, t, t, H - t * 2), c); draw_rect(Rect2(W - t, t, t, H - t * 2), c)

## Edge arrows toward off-screen threats: the boss, vehicles, and anything winding up an attack.
func _threats(W: float, H: float) -> void:
	if A.state != "play" or A.cam == null: return
	var center: Vector2 = A.cam.get_screen_center_position()
	var half: Vector2 = get_viewport_rect().size / A.cam.zoom / 2.0
	var view := Rect2(center - half, half * 2.0)
	for e in A.enemies:
		if e.dead or e.ally or e.civ: continue
		var telegraph: bool = e.action_phase in ["windup", "swing"] or (e.hero == "ironclad" and (e.charge_t < 0.0 or e.slam != null)) or e.laser != null
		if not (e.boss or e.vehicle or telegraph): continue
		var w := Vector2(e.x, e.y)
		if view.grow(-8.0).has_point(w): continue
		var s := (w - view.position) / view.size * Vector2(W, H)
		var c := Vector2(W, H) / 2.0
		var dir := (s - c).normalized()
		# clamp to a margin inside the screen edge along the direction from the centre
		var m := Vector2(W / 2.0 - 22.0, H / 2.0 - 22.0)
		var k := minf(m.x / maxf(0.001, absf(dir.x)), m.y / maxf(0.001, absf(dir.y)))
		var p := c + dir * k
		var col := UiKit.GOLD if e.boss else Color("#ff7a3a")
		if telegraph: col = col.lerp(Color.WHITE, 0.2 + 0.2 * sin(A.time * 18.0))   # flicker, but keep the colour
		var size := 14.0 if e.boss else 10.0
		var side := dir.orthogonal()
		draw_colored_polygon(PackedVector2Array([p + dir * size, p - dir * size * 0.6 + side * size * 0.8, p - dir * size * 0.6 - side * size * 0.8]), Color(0, 0, 0, 0.6))
		draw_colored_polygon(PackedVector2Array([p + dir * (size - 2.0), p - dir * (size - 2.0) * 0.6 + side * (size - 2.0) * 0.8, p - dir * (size - 2.0) * 0.6 - side * (size - 2.0) * 0.8]), col)
