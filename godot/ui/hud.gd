extends Control
## Combat HUD, drawn in the scaled UI space.

const LOW_HP := 0.3
const VITAL := Color("#a6efb7")
const TRACK := Color("#263638")

var A: Arena
var font: Font
var _last_hp := -1.0
var _banner_txt := ""
var _banner_last_t := 0.0
var _banner_start := 0
var _hurt := 0.0     # seconds left on the red hit flash
var _health_trail := 1.0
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

func _panel(rect: Rect2, accent: Color, opacity := 1.0) -> void:
	var p := rect.position
	var e := rect.end
	var outline := PackedVector2Array([p + Vector2(5, 0), Vector2(e.x, p.y), e - Vector2(0, 5),
		e - Vector2(5, 0), Vector2(p.x, e.y), p + Vector2(0, 5)])
	draw_colored_polygon(outline, Color(0.042, 0.072, 0.083, 0.95 * opacity))
	outline.append(outline[0])
	draw_polyline(outline, Color(accent.lerp(UiKit.PANEL, 0.60), opacity), 1.0, true)
	draw_line(outline[0], outline[0] + Vector2(26, 0), Color(accent, 0.9 * opacity), 1.0, true)

func _meter(rect: Rect2, ratio: float, tint: Color, trail := 0.0) -> void:
	draw_rect(rect, TRACK)
	if trail > ratio:
		draw_rect(Rect2(rect.position, Vector2(rect.size.x * trail, rect.size.y)), tint.lerp(TRACK, 0.55))
	if ratio <= 0.0: return
	var width := rect.size.x * ratio
	draw_rect(Rect2(rect.position, Vector2(width, rect.size.y)), tint)
	if rect.size.y >= 4.0:
		draw_rect(Rect2(rect.position, Vector2(width, 1)), tint.lerp(Color.WHITE, 0.35))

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
	var W := size.x; var H := size.y; var pad := 16.0
	var P := A.P; var D := Run.D
	var health := clampf(P.hp / maxf(float(D.maxHp), 1.0), 0.0, 1.0)
	_danger(W, H, health)
	var hp_color := UiKit.BAD if health < LOW_HP else VITAL
	var vitals := Rect2(pad, pad, 159, 62)
	var panels: Array[Rect2] = [vitals]
	_panel(vitals, hp_color)
	_txt(Vector2(pad + 11, pad + 19), "HP", 11, hp_color, HORIZONTAL_ALIGNMENT_LEFT, false)
	_txt(Vector2(vitals.end.x - 11, pad + 20), "%d / %d" % [ceili(P.hp), D.maxHp], 15, UiKit.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, false)
	_meter(Rect2(pad + 11, pad + 27, vitals.size.x - 22, 6), health, hp_color, _health_trail)
	_txt(Vector2(pad + 11, pad + 51), "SCRAP", 10, UiKit.DIM, HORIZONTAL_ALIGNMENT_LEFT, false)
	_txt(Vector2(vitals.end.x - 11, pad + 51), str(Run.scrap), 14, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, false)
	var cx := W * 0.5
	var center_y := pad
	if A.opening_mission:
		var objective := _fitted(A.opening_mission.objective(), minf(460, W * 0.48), 13)
		var width := maxf(260, font.get_string_size(objective, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 28)
		var mission := Rect2(cx - width * 0.5, pad, width, 50)
		panels.append(mission)
		_panel(mission, UiKit.NEON)
		_txt(Vector2(cx, pad + 18), "MERCANTILE DISTRICT", 10, UiKit.NEON, HORIZONTAL_ALIGNMENT_CENTER, false)
		_txt(Vector2(cx, pad + 37), objective, 13, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER, false)
		center_y = mission.end.y + 6
	else:
		var seconds := maxi(0, ceili(A.wave_t))
		var overtime := A.state == "play" and A.wave_t <= 0.0 and A.required_boss_pending()
		var clock := "DEFEAT BOSS" if overtime else "%d:%02d" % [seconds / 60, seconds % 60]
		var clock_color := UiKit.BAD if A.wave_t <= 5.0 and A.state == "play" else UiKit.NEON
		var timer := Rect2(cx - 80, pad, 160, 62)
		panels.append(timer)
		_panel(timer, clock_color, 0.58)
		_txt(Vector2(cx, pad + 17), "WAVE %02d" % Run.wave, 11, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		_txt(Vector2(cx, pad + 42), clock, 19 if overtime else 24,
			clock_color if clock_color == UiKit.BAD else UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		_meter(Rect2(cx - 63, pad + 51, 126, 2), clampf(A.wave_t / maxf(A.wave_dur, 1.0), 0.0, 1.0), clock_color)
		center_y = timer.end.y + 6
	# Arm equipment and temporary effects preserve all gameplay status feedback.
	var statuses: Array = []
	if Run.main_revolver():
		statuses.append(["RELOADING" if A.weapon_fire.reload_left>0.0 else "%d / 6 ROUNDS" % A.weapon_fire.rounds,UiKit.GOLD])
	if A.orb_arm.revolver():
		statuses.append(["ORB RELOADING" if A.orb_arm.reload_left > 0.0 else "ORB · %d / 6 ROUNDS" % A.orb_arm.rounds, UiKit.GOLD])
	if not A.weapon_fire.active_discs(A,0).is_empty():statuses.append(["FIRE TO RECALL",Color("#7df9ff")])
	if Run.intel.pending > 0: statuses.append(["SCIENCE +%d" % Run.intel.pending, Color("#ff6ad5")])
	var arm_color := Color("#7defff")
	if Run.build.off != null:
		var kind: String = Run.arm_off().get("kind", "gun")
		if kind == "gun": statuses.append(["REAR GUN EQUIPPED", arm_color])
		elif kind == "orb":
			var control := "RIGHT STICK" if Controls.aim_src == "pad" else _binding("fire_off")
			statuses.append(["ORB · " + control, arm_color])
		else:
			var melee := not Run.melee_spec().is_empty()
			var cooldown: float = P.melee_cd if melee else float(Run.arm_cooldowns.get(kind, 0.0))
			arm_color = Color("#78dbff") if kind == "time_freeze" else (Color(A.MELEE_COLORS[kind]) if melee else Color("#ff9670"))
			statuses.append([Run.arm_name(kind).to_upper() + (" · READY" if cooldown <= 0 else " · %.1fs" % cooldown), arm_color])
	elif Run.CNT.get("bionic_arm", 0) > 0: statuses.append(["BIONIC ARM · SHOVE", UiKit.NEON])
	if P.poison_t > 0.0: statuses.append(["POISONED", Color("#a0e467")])
	if P.burn_t > 0.0: statuses.append(["BURNING", Color("#ff9670")])
	if (Run.S.bloodDamagePct > 0.0 or Run.S.bloodArmor > 0.0) and A.standing_in_blood():
		var bonuses: PackedStringArray = []
		if Run.S.bloodDamagePct > 0.0: bonuses.append("+%d%% DMG" % roundi(Run.S.bloodDamagePct * 100.0))
		if Run.S.bloodArmor > 0.0: bonuses.append("+%s ARMOR" % String.num(Run.S.bloodArmor, 1))
		statuses.append(["BLOOD · " + " · ".join(bonuses), Color("#ff9a9a")])
	if P.disguise_t > 0.0: statuses.append(["DISGUISED · %.1fs" % P.disguise_t, Color("#bf9aff")])
	if P.size_t > 0.0: statuses.append(["%s · %.1fs" % [Run.CONSUMABLE_NAMES[P.size_effect], P.size_t], Color("#c8abff")])
	if A.consumables.pads.size() == 1: statuses.append(["PLACE SECOND PAD", Color("#bf9aff")])
	elif A.consumables.pads.size() == 2: statuses.append(["STEP ON A PAD · ONE TRIP", Color("#bf9aff")])
	if not A.consumables.coils.is_empty(): statuses.append(["TESLA COILS · %d" % A.consumables.coils.size(), Color("#8beaff")])
	if not A.mines.is_empty(): statuses.append(["%s  DETONATE · %d/8 MINES" % [_binding("detonate"), A.mines.size()], Color("#ff9670")])
	for i in statuses.size():
		var label: String = _fitted(statuses[i][0], 200, 10)
		var rect := Rect2(pad, vitals.end.y + 6 + i * 21, font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 23, 18)
		panels.append(rect)
		draw_rect(rect, Color(0.042, 0.072, 0.083, 0.92))
		var icon := rect.position + Vector2(8, 9)
		draw_colored_polygon(PackedVector2Array([icon + Vector2(0, -3), icon + Vector2(3, 0),
			icon + Vector2(0, 3), icon + Vector2(-3, 0)]), statuses[i][1])
		_txt(rect.position + Vector2(15, 13), label, 10, statuses[i][1], HORIZONTAL_ALIGNMENT_LEFT, false)
	_ability_slots(H, pad, panels)
	var boss := A.boss
	if boss != null and not boss.dead:
		var bw := minf(290.0, W * 0.35)
		var boss_rect := Rect2(cx - bw * 0.5, center_y, bw, 31)
		panels.append(boss_rect)
		_panel(boss_rect, UiKit.GOLD)
		_txt(Vector2(cx, center_y + 14), boss.hero_name.to_upper(), 11, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, false)
		_meter(Rect2(boss_rect.position.x + 12, center_y + 21, bw - 24, 4), clampf(boss.hp / boss.max_hp, 0.0, 1.0), UiKit.GOLD)
		center_y = boss_rect.end.y + 6
	var site := A.site_heist
	if site.stage != A.SiteHeist.Stage.INACTIVE:
		var site_rect := Rect2(cx - 179, center_y, 358, 54)
		panels.append(site_rect)
		_draw_site_heist(site_rect, Vector2(P.x, P.y))
		center_y = site_rect.end.y + 6
	if A.heist.active:
		var heist_rect := Rect2(cx - minf(250.0, W * 0.30), center_y, minf(500.0, W * 0.60), 54)
		panels.append(heist_rect)
		_draw_heist(heist_rect)
		center_y = heist_rect.end.y + 6
	if A.bank_vault.active or A.bank_vault.message_t > 0.0:
		var bv = A.bank_vault
		var reward: bool = not bv.opened and Run.ITEM.has(Run.bank_reward())
		var prize: String = "" if not reward else ("VAULT REWARD · %s BLUEPRINT" % Run.ITEM[Run.bank_reward()].name.to_upper()
			if Run.bank_blueprint_waiting() else "VAULT REWARD · %d SCRAP" % Run.bank_payout())
		var width := minf(430, W * 0.5)
		var vault := Rect2(cx - width * 0.5, center_y, width, 42 if reward else 26)
		panels.append(vault)
		_panel(vault, UiKit.GOLD)
		_txt(Vector2(cx, center_y + 17), _fitted(bv.objective(), width - 20, 12), 12,
			UiKit.GOLD if bv.opened else UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER, false)
		if reward:
			_txt(Vector2(cx, center_y + 32), prize, 10, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, false)
		center_y = vault.end.y + 6
	_threats(W, H, panels)
	if site.in_progress(): _site_direction(W, H, panels, site.target(), site.color())
	elif A.bank_vault.hall and A.bank_vault.target() != Vector2.INF:
		_site_direction(W, H, panels, A.bank_vault.target(), UiKit.GOLD)
	if A.banner_t > 0:
		# A fresh banner opens out from the centre (ease-out cubic) instead of appearing in one frame.
		if A.banner_txt != _banner_txt or A.banner_t > _banner_last_t + 0.01: _banner_start = Time.get_ticks_msec()
		_banner_txt = A.banner_txt; _banner_last_t = A.banner_t
		var opening := 1.0 - pow(1.0 - clampf((Time.get_ticks_msec() - _banner_start) / 220.0, 0.0, 1.0), 3.0)
		var alpha := minf(1.0, A.banner_t * 2) * opening
		var banner_width := minf(W * 0.86, font.get_string_size(A.banner_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 56) * lerpf(0.55, 1.0, opening)
		var banner_y := maxf(H * 0.33, center_y + 31) - (1.0 - opening) * 10.0
		var banner_color := UiKit.NEON if site.kind.is_empty() else site.color()
		if site.stage == A.SiteHeist.Stage.MISSED: banner_color = UiKit.BAD
		_panel(Rect2(cx - banner_width * 0.5, banner_y - 28, banner_width, 42), banner_color, alpha * 0.44)
		_txt(Vector2(cx, banner_y), _fitted(A.banner_txt, banner_width - 32, 20), 20,
			Color(banner_color, alpha), HORIZONTAL_ALIGNMENT_CENTER)
	if A.ironclad_title_t > 0.0:
		_draw_boss_title(W, H, "CAPTAIN IRONCLAD", A.ironclad_title_t, Color("#b63e30"), Color("#ffe25c"))
	if A.surge_title_t > 0.0:
		_draw_boss_title(W, H, "STATIC SURGE", A.surge_title_t, Color("#345595"), Color("#a9f4ff"))
	if A.mirage_title_t > 0.0:
		_draw_boss_title(W, H, "SANDRA SINCLAIR", A.mirage_title_t, Color("#694085"), Color("#fee2ad"))

const ABILITY_COLORS := {"disguise":"#bf9aff", "grenade":"#7dff5a", "tesla_coil":"#8beaff", "shrink_pill":"#c8abff",
	"enlarge_pill":"#c8abff", "teleport":"#b48bff", "zigzag":"#ff6ad5", "iron_slam":"#ffd23c", "iron_charge":"#ffd23c", "reload":"#ffd23c"}

## X / Y ability buttons, bottom left: an icon in a tank that fills from the bottom as the cooldown recovers.
func _ability_slots(H: float, pad: float, panels: Array[Rect2]) -> void:
	var side := 46.0
	var x := pad
	for slot in ["x", "y"]:
		var id := Run.ability_slot(slot)
		if id == "": continue
		var rect := Rect2(x, H - pad - side - 14, side, side)
		panels.append(rect.grow_individual(0, 0, 0, 14))
		x += side + 10
		var tint := A.guard.color() if id == "guard" else Color(ABILITY_COLORS.get(id, "#9fd8ff"))
		var left: float = A.ability_cooldown(id)
		var full: float = maxf(A.ability_cooldown_max(id), 0.01)
		var ready := left <= 0.0
		var charge := 1.0 if ready else clampf(1.0 - left / full, 0.0, 1.0)
		draw_rect(rect, Color(0.042, 0.072, 0.083, 0.92))
		var fill_h := (side - 4) * charge
		draw_rect(Rect2(rect.position.x + 2, rect.end.y - 2 - fill_h, side - 4, fill_h), Color(tint, 0.30 if ready else 0.22))
		if not ready: draw_line(Vector2(rect.position.x + 2, rect.end.y - 2 - fill_h), Vector2(rect.end.x - 2, rect.end.y - 2 - fill_h), Color(tint, 0.8), 1.0)
		var border := tint if ready else tint.lerp(TRACK, 0.55)
		if ready: border = border.lerp(Color.WHITE, 0.15 + 0.15 * sin(A.time * 4.0))
		draw_rect(rect, border, false, 2.0 if ready else 1.0)
		_ability_icon(id, rect.get_center(), tint if ready else Color(tint.lerp(Color("#55656a"), 0.6), 0.55))
		if not ready:
			var secs := "%.1f" % left if left < 10.0 else str(ceili(left))
			var tw := font.get_string_size(secs, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			draw_rect(Rect2(rect.get_center() + Vector2(-tw * 0.5 - 4, -9), Vector2(tw + 8, 18)), Color(0.02, 0.03, 0.04, 0.82))
			_txt(rect.get_center() + Vector2(0, 5), secs, 14, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER, false)
		_txt(Vector2(rect.get_center().x, rect.end.y + 12), _binding("consume" if slot == "x" else "boss_action"), 10, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER, false)

## Small vector pictures for each ability (drawn, so they read at any UI scale).
func _ability_icon(id: String, c: Vector2, col: Color) -> void:
	var ink := Color(0.03, 0.05, 0.06, 0.9)
	match id:
		"grenade":   # a lab beaker of volatile green compound
			var flask := PackedVector2Array([c + Vector2(-4, -14), c + Vector2(4, -14), c + Vector2(4, -5), c + Vector2(13, 12), c + Vector2(-13, 12), c + Vector2(-4, -5)])
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 2), c + Vector2(8, 2), c + Vector2(13, 12), c + Vector2(-13, 12)]), col)
			var glass := Color(col.lerp(Color.WHITE, 0.7), col.a)
			flask.append(flask[0]); draw_polyline(flask, glass, 2.0, true)
			draw_line(c + Vector2(-6, -14), c + Vector2(6, -14), glass, 2.0)
			draw_circle(c + Vector2(-3, 7), 1.6, glass); draw_circle(c + Vector2(4, 5), 1.1, glass)
		"disguise":   # fedora and dark glasses
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -12), c + Vector2(8, -12), c + Vector2(10, -3), c + Vector2(-10, -3)]), col)
			draw_line(c + Vector2(-16, -2), c + Vector2(16, -2), col, 3.0)
			draw_circle(c + Vector2(-6, 6), 4.5, col); draw_circle(c + Vector2(6, 6), 4.5, col)
			draw_line(c + Vector2(-2, 6), c + Vector2(2, 6), col, 2.0)
		"tesla_coil", "zigzag":
			var bolt := PackedVector2Array([c + Vector2(3, -15), c + Vector2(-7, 2), c + Vector2(1, 2), c + Vector2(-3, 15), c + Vector2(8, -3), c + Vector2(0, -3)])
			if id == "zigzag": draw_polyline(PackedVector2Array([c + Vector2(-14, 10), c + Vector2(-6, -8), c + Vector2(0, 8), c + Vector2(6, -8), c + Vector2(14, 10)]), col, 3.5, true)
			else: draw_colored_polygon(bolt, col)
		"shrink_pill", "enlarge_pill":
			var big := id == "enlarge_pill"
			draw_set_transform(c, -PI / 4.0)
			var half := 12.0 if big else 8.0; var r := 6.0 if big else 4.0
			draw_circle(Vector2(-half + r, 0), r, col); draw_circle(Vector2(half - r, 0), r, Color(col, col.a * 0.55))
			draw_rect(Rect2(-half + r, -r, half - r, r * 2), col); draw_rect(Rect2(0, -r, half - r, r * 2), Color(col, col.a * 0.55))
			draw_set_transform(Vector2.ZERO)
		"teleport":
			draw_arc(c + Vector2(-7, 4), 7, 0, TAU, 16, col, 2.5, true); draw_arc(c + Vector2(7, -4), 7, 0, TAU, 16, col, 2.5, true)
			draw_line(c + Vector2(-2, 0), c + Vector2(2, 0), col, 2.0)
		"iron_slam":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -14), c + Vector2(5, -14), c + Vector2(5, -2), c + Vector2(11, -2), c + Vector2(0, 9), c + Vector2(-11, -2), c + Vector2(-5, -2)]), col)
			draw_line(c + Vector2(-15, 13), c + Vector2(15, 13), col, 2.5)
		"iron_charge":
			draw_polyline(PackedVector2Array([c + Vector2(-2, -10), c + Vector2(12, 0), c + Vector2(-2, 10)]), col, 3.5, true)
			for y in [-6, 0, 6]: draw_line(c + Vector2(-14, y), c + Vector2(0, y), col, 2.5, true)
		"guard":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-11, -12), c + Vector2(11, -12), c + Vector2(10, 2), c + Vector2(0, 14), c + Vector2(-10, 2)]), col)
			draw_line(c + Vector2(0, -9), c + Vector2(0, 9), ink, 2.0)
		"reload":
			draw_arc(c, 11, -PI * 0.3, PI * 1.4, 20, col, 3.0, true)
			var tip := c + Vector2.from_angle(-PI * 0.3) * 11
			draw_colored_polygon(PackedVector2Array([tip + Vector2(-5, -3), tip + Vector2(5, -4), tip + Vector2(1, 5)]), col)
		_:
			draw_circle(c, 9, col)

func _draw_site_heist(rect: Rect2, player: Vector2) -> void:
	var site := A.site_heist
	var tint := UiKit.BAD if site.stage == A.SiteHeist.Stage.MISSED else site.color()
	var cx := rect.get_center().x
	_panel(rect, tint)
	_txt(Vector2(cx, rect.position.y + 15), site.zone(player), 10, tint, HORIZONTAL_ALIGNMENT_CENTER, false)
	_txt(Vector2(cx, rect.position.y + 34), _fitted(site.objective(), rect.size.x - 20, 13), 13,
		UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER, false)
	for i in 3:
		var meter := Rect2(cx - 38 + i * 26, rect.end.y - 9, 23, 2)
		var filled := i < site.stage and site.stage != A.SiteHeist.Stage.MISSED
		draw_rect(meter, (tint if i == site.stage - 1 else tint.lerp(TRACK, 0.50)) if filled else TRACK)

func _draw_boss_title(width: float, height: float, label: String, remaining: float, ink: Color, type_color: Color) -> void:
	var display := UiKit.display()
	var fade := minf(1.0, remaining / 0.3)
	var pop := lerpf(1.17, 1.0, smoothstep(0.0, 0.18, 1.6 - remaining))
	var font_size := 61
	var extent := display.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var half_width := minf(width * 0.40, extent.x * 0.5 + 82.0)
	draw_set_transform(Vector2(width * 0.5, height * 0.76), -0.045, Vector2.ONE * pop)
	var burst := PackedVector2Array([Vector2(-half_width, -22), Vector2(half_width - 55, -43),
		Vector2(half_width - 27, -26), Vector2(half_width, -31), Vector2(half_width - 31, 5),
		Vector2(half_width - 17, 24), Vector2(-half_width + 39, 43), Vector2(-half_width + 19, 29),
		Vector2(-half_width, 33), Vector2(-half_width + 27, 1)])
	draw_colored_polygon(burst, Color(ink, fade * 0.96))
	var position := Vector2(-extent.x * 0.5, 20)
	draw_string_outline(display, position + Vector2(2, 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 9, Color(0.03, 0.02, 0.04, fade))
	draw_string(display, position, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(type_color, fade))
	draw_set_transform(Vector2.ZERO)

## Train heist: one segment per car. The vault is the gold block at the end.
func _draw_heist(rect: Rect2) -> void:
	var h = A.heist; var n: int = h.car_count()
	var bw := rect.size.x - 62; var x0 := rect.position.x + 12; var y := rect.position.y + 10
	var seg := (bw - (n - 1) * 3.0) / n
	var prog: float = 1.0 if h.won else h.progress(A.P.x)
	_panel(rect, UiKit.GOLD)
	for i in n:
		var sx := x0 + i * (seg + 3.0)
		var last := i == n - 1
		draw_rect(Rect2(sx, y, seg, 10), Color("#4a3a10") if last else Color("#2a2420"))
		var fill := clampf(prog * n - i, 0.0, 1.0)
		if fill > 0.0: draw_rect(Rect2(sx, y, seg * fill, 10), UiKit.GOLD if last else Color("#c8603a"))
	var px := x0 + bw * prog
	draw_rect(Rect2(px - 1, y - 2, 2, 14), Color.WHITE)
	_txt(Vector2(x0 + bw + 8, y + 9), "VAULT", 10, UiKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT, false)
	var text := ""
	if h.message_t > 0.0 or h.won or h.failed: text = h.message
	else:
		var car: int = h.car_at(A.P.x)
		text = "TRAIN HEIST · %s (%d/%d) · REACH THE VAULT BEFORE TIME RUNS OUT" % [h.car_name(car), car + 1, n]
	var cx := rect.get_center().x
	_txt(Vector2(cx, y + 25), _fitted(text, rect.size.x - 22, 11), 11,
		UiKit.GOLD if h.won else (UiKit.BAD if h.failed else UiKit.TEXT), HORIZONTAL_ALIGNMENT_CENTER, false)
	if not h.won and not h.failed:
		_txt(Vector2(cx, y + 39), "REWARD · " + Run.ITEM[Run.heist_reward()].name.to_upper() if Run.ITEM.has(Run.heist_reward()) else "",
			10, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, false)

## Red screen-edge flash on every hit, and a stronger, wider pulse as health falls.
func _danger(W: float, H: float, f: float) -> void:
	var dt := clampf(A.time - _last_t, 0.0, 0.1)
	_last_t = A.time
	if _last_player != A.P:
		_last_hp = -1.0
		_hurt = 0.0
		_health_trail = f
		_last_player = A.P
	# A change in maximum HP, or entering a new body, should not cause a hit flash.
	if _last_hp >= 0.0 and A.P.hp < minf(_last_hp, float(Run.D.maxHp)) - 0.01: _hurt = 0.35
	_last_hp = A.P.hp
	_hurt = maxf(0.0, _hurt - dt)
	_health_trail = maxf(f, move_toward(_health_trail, f, dt * 0.85))
	if A.state != "play": return
	var severity := clampf(1.0 - f / LOW_HP, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(A.time * TAU / 1.2)
	var low_health_alpha := severity * lerpf(0.24, 0.58, pulse)
	var a := maxf(_hurt / 0.35 * 0.57, low_health_alpha)
	if a <= 0.0: return
	var t := minf(W, H) * lerpf(0.085, 0.24, severity)
	var outside := PackedVector2Array([Vector2.ZERO, Vector2(W, 0), Vector2(W, H), Vector2(0, H)])
	var inside := PackedVector2Array([Vector2(t, t), Vector2(W - t, t), Vector2(W - t, H - t), Vector2(t, H - t)])
	var edge := Color(0.88, 0.05, 0.10, a)
	var transparent := Color(edge, 0)
	var colors := PackedColorArray([edge, edge, transparent, transparent])
	for i in 4:
		var j := (i + 1) % 4
		draw_polygon(PackedVector2Array([outside[i], outside[j], inside[j], inside[i]]), colors)

## Edge arrows toward off-screen bosses, vehicles, and attacks winding up.
func _threats(W: float, H: float, panels: Array[Rect2]) -> void:
	if A.state != "play" or A.cam == null: return
	var center: Vector2 = A.cam.get_screen_center_position()
	var half: Vector2 = get_viewport_rect().size / A.cam.zoom / 2.0
	var view := Rect2(center - half, half * 2.0)
	for e in A.enemies:
		if not e.targetable() or e.civ: continue
		var telegraph: bool = e.action_phase in ["windup", "swing"] or (e.hero == "ironclad" and (e.charge_t < 0.0 or e.slam != null)) or e.laser != null
		if not (e.boss or e.vehicle or telegraph): continue
		var w := Vector2(e.x, e.y)
		if view.grow(-8.0).has_point(w): continue
		var s := (w - view.position) / view.size * Vector2(W, H)
		var center_screen := Vector2(W, H) * 0.5
		var dir := (s - center_screen).normalized()
		var col := UiKit.GOLD if e.boss else Color("#ff7a3a")
		if telegraph: col = col.lerp(Color.WHITE, 0.20 + 0.14 * sin(A.time * 12.0))
		var radius := 14.0 if e.boss else 10.0
		var p := _edge_point(center_screen, dir, radius, panels)
		var side := dir.orthogonal()
		var head := p + dir * radius
		var left := p - dir * radius * 0.65 + side * radius * 0.72
		var right := p - dir * radius * 0.65 - side * radius * 0.72
		draw_colored_polygon(PackedVector2Array([head, left, p, right]), Color(0.025, 0.04, 0.05, 0.96))
		draw_polyline(PackedVector2Array([left, head, right]), col, 2.0, true)

func _site_direction(width: float, height: float, panels: Array[Rect2], target: Vector2, tint: Color) -> void:
	if A.state != "play": return
	var screen_size := Vector2(width, height)
	var screen := A.get_canvas_transform() * target / get_viewport_rect().size * screen_size
	var visible_area := Rect2(Vector2.ZERO, screen_size).grow(-28.0)
	if visible_area.has_point(screen) and not panels.any(func(panel): return panel.grow(28).has_point(screen)): return
	var dir := (screen - screen_size * 0.5).normalized()
	var at := _edge_point(screen_size * 0.5, dir, 12, panels)
	var side := dir.orthogonal()
	var diamond := PackedVector2Array([at + dir * 14, at + side * 9, at - dir * 7, at - side * 9])
	draw_colored_polygon(diamond, Color(0.035, 0.063, 0.075, 0.96))
	diamond.append(diamond[0])
	draw_polyline(diamond, tint, 2, true)

func _edge_point(center: Vector2, dir: Vector2, radius: float, panels: Array[Rect2]) -> Vector2:
	var margin := center - Vector2(22, 22)
	var distance := minf(margin.x / maxf(0.001, absf(dir.x)), margin.y / maxf(0.001, absf(dir.y)))
	var point := center + dir * distance
	# Keep the bearing while pulling indicators clear of the panels.
	for panel in panels:
		var bounds := panel.grow(radius + 4.0)
		if not bounds.has_point(point): continue
		var dx := INF if absf(dir.x) < 0.001 else ((bounds.position.x if dir.x > 0 else bounds.end.x) - point.x) / -dir.x
		var dy := INF if absf(dir.y) < 0.001 else ((bounds.position.y if dir.y > 0 else bounds.end.y) - point.y) / -dir.y
		point -= dir * (minf(dx, dy) + 1.0)
	return point
