extends RefCounted
## Guard Bracer (X/Y ability "guard"): a brief guard window. While it is up, every hit is blocked
## (arena.hurt_player returns false) and hostile shots that reach the Doctor shatter on the guard.
## It uses the X/Y ability slots like the kit abilities; arena.use_ability_slot / ability_cooldown route it here.
## Tunables: rules.json "guard".

var t := 0.0         # guard time left
var cd := 0.0        # cooldown left (starts when the guard goes up)
var flash := 0.0     # brief brightening after each blocked hit
var blocked := 0     # hits blocked by the current guard

static func settings() -> Dictionary: return preload("res://game/reflect.gd").rules().get("guard", {})
static func duration() -> float: return float(settings().get("duration", 0.4))
static func cooldown_seconds() -> float: return float(settings().get("cooldown", 6.0))
static func color() -> Color: return Color(String(settings().get("color", "#9fd8ff")))

func reset() -> void:
	t = 0.0; cd = 0.0; flash = 0.0; blocked = 0

func active() -> bool: return t > 0.0

func use(a) -> bool:
	if a.state != "play" or cd > 0.0 or t > 0.0: return false
	t = duration(); cd = a.ability_cooldown_max("guard"); blocked = 0; flash = 0.0
	a.consumables.break_disguise(a)
	a.snd("frz")
	a.get_node("/root/Controls").rumble(0.1, 0.25, 60)
	return true

func update(dt: float) -> void:
	t = maxf(0.0, t - dt); cd = maxf(0.0, cd - dt); flash = maxf(0.0, flash - dt)

## Feedback for one blocked hit at `at` (a shot's position, or the Doctor himself for contact damage).
func block(a, at: Vector2) -> void:
	blocked += 1; flash = 0.18
	var c := color()
	a.blaster_fx.impact(at, (at - Vector2(a.P.x, a.P.y)).normalized(), c)
	a.poof(at.x, at.y, c, 6, 90, 2.0)
	a.snd("shard")
	a.shake = maxf(a.shake, 2.0)
	a.get_node("/root/Controls").rumble(0.15, 0.4, 80)
	if blocked == 1: a.add_num(a.P.x, a.P.y - 58 * a.P.size_scale, "BLOCKED!", c, false)

## A bright ring around the Doctor that fades as the window closes.
func draw(g: Node2D, a) -> void:
	if t <= 0.0: return
	var k := clampf(t / maxf(0.001, duration()), 0.0, 1.0)
	var center := Vector2(a.P.x, a.P.y - 18.0 * a.P.size_scale)
	var radius: float = (float(a.P.r) * 2.6 + 4.0) * a.P.size_scale
	var c := color()
	var alpha := 0.35 + 0.45 * k + (0.4 if flash > 0.0 else 0.0)
	g.draw_circle(center, radius, Color(c, 0.10 + 0.12 * k))
	g.draw_arc(center, radius, 0.0, TAU, 40, Color(c, minf(1.0, alpha)), 2.5, true)
	g.draw_arc(center, radius - 4.0, a.time * 6.0, a.time * 6.0 + PI, 20, Color(Color.WHITE, 0.5 * k), 1.5, true)
