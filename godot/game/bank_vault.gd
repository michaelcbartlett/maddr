extends RefCounted
## Optional bank robbery, once per run: one random customer carries the vault key. Catch or drop them and the key
## falls out; carry it to the vault door. The first vault on each difficulty holds a blueprint (saved, and a free copy
## goes straight onto the gun). Every later one pays a large amount of scrap instead (rules.json bank.payout).
## Customers are locked in during the robbery, so the key holder can't escape at the edges.
## Ignoring it costs nothing: it never holds up the wave, and it stays available through waves 6-10.

const BankHall = preload("res://levels/bank_hall.gd")
const DOOR := Vector2(58, 550)      # old Bank Lobby theme: door set into the west wall (clear of the HUD)
const HALL_DOOR := Vector2(1600, 236)   # campaign bank hall: floor in front of the drawn vault on the north wall
const DOOR_REACH := 70.0
const CATCH_REACH := 8.0            # touching the key holder shakes the key loose
const NOTES := 40                   # cash pickups the payout is split into
const KEY_REACH := 26.0
const HINT_RANGE := 130.0           # the key glints above its holder once the villain is this close

var active := false
var holder = null                   # Enemy carrying the key (null until a customer has walked in)
var key_pos = null                  # Vector2 of the dropped key, null when not on the floor
var has_key := false
var opened := false
var reward := ""
var unlocked := false
var message := ""
var message_t := 0.0
var hall := false                   # the campaign bank hall, whose vault is a drawn prop
var door := DOOR
var payout := 0                     # scrap paid by a repeat vault

func reset(a) -> void:
	hall = a.level == "bank_hall"
	door = HALL_DOOR if hall else DOOR
	active = (a.level == "bank" or (hall and a.arena_run)) and not Run.bank_cracked
	payout = 0
	holder = null; key_pos = null; has_key = false; opened = false
	reward = ""; unlocked = false; message = ""; message_t = 0.0
	if hall and Run.bank_cracked: show_open(a)   # robbed earlier in this run

## Called from Arena._update_play every frame.
func update(a, dt: float) -> void:
	if message_t > 0.0: message_t -= dt
	if not active or opened: return
	for e in a.enemies:
		if e.civ: e.bank = true
	if holder == null and key_pos == null and not has_key:
		var customers: Array = a.enemies.filter(func(e): return e.civ and not e.dead and not e.ally)
		if not customers.is_empty(): holder = customers.pick_random(); holder.has_key = true
	elif holder != null:
		var at := Vector2(holder.x, holder.y)
		if holder.dead or at.distance_to(Vector2(a.P.x, a.P.y)) < holder.r + a.P.r + CATCH_REACH:
			drop_key(a, a.safe_landing(at, 12.0, at))
	if key_pos != null and Vector2(a.P.x, a.P.y).distance_to(key_pos) < KEY_REACH:
		key_pos = null; has_key = true
		a.banner_txt = "GOT THE KEY! TO THE VAULT"; a.banner_t = 2.0; a.snd("gotkey")
	if has_key and Vector2(a.P.x, a.P.y).distance_to(door) < DOOR_REACH: open(a)

func drop_key(a, at: Vector2) -> void:
	if holder != null: holder.has_key = false
	holder = null; key_pos = at
	a.add_num(at.x, at.y - 40, "🔑 VAULT KEY!", Color("#ffd23c"), true)
	a.banner_txt = "THE KEY! GRAB IT!"; a.banner_t = 1.6; a.snd("key")

func open(a) -> void:
	opened = true; has_key = false
	Run.bank_cracked = true
	var got: Dictionary = Run.claim_bank()
	reward = got.id; unlocked = got.unlocked; payout = got.payout
	if unlocked: a.villain.set_items()
	# a repeat vault spills its cash into the lobby, away from the wall
	var mouth := door + (Vector2(0, 24) if hall else Vector2(40, 0))
	var outward := PI / 2.0 if hall else 0.0
	for i in (NOTES if payout > 0 else 0):
		var angle := outward + randf_range(-PI / 2.0 + 0.15, PI / 2.0 - 0.15)
		var speed := randf_range(120.0, 320.0)
		a.pickups.append({"x": mouth.x, "y": mouth.y, "v": float(payout) / NOTES, "vx": cos(angle) * speed, "vy": sin(angle) * speed, "cash": 1})
	if hall: show_open(a)
	var item_name: String = Run.ITEM[reward].name.to_upper() if Run.ITEM.has(reward) else "LOOT"
	a.banner_txt = "VAULT OPEN!"; a.banner_t = 2.4
	message = "%s BLUEPRINT SECURED · INSTALLED" % item_name if unlocked else "VAULT EMPTIED · +%d SCRAP" % payout
	message_t = 4.0
	a.snd("vault"); a.shake = 10.0
	Controls.rumble(0.6, 1.0, 400)

## Swaps the drawn vault to its open art.
func show_open(a) -> void:
	for node in a.arena_level.prop_nodes:
		if node.get("kind") == "bank_vault": node.open_vault()

## Where the HUD pointer leads, or Vector2.INF. The holder stays a surprise: only a loose key or the door is marked.
func target() -> Vector2:
	if not active or opened: return Vector2.INF
	if has_key: return door
	if key_pos != null: return key_pos
	return Vector2.INF

## HUD objective line.
func objective() -> String:
	if message_t > 0.0 or opened: return message
	if has_key: return "🔑 TAKE THE KEY TO THE VAULT DOOR"
	if key_pos != null: return "🔑 GRAB THE VAULT KEY!"
	return "🔑 OPTIONAL · ONE OF THE CUSTOMERS HAS THE VAULT KEY"

## Vault door (ground layer) plus the key / holder glint (top layer).
func draw_door(a, g: Node2D) -> void:
	if not active and not opened: return
	if hall:
		if has_key:
			var pulse := 0.5 + 0.5 * sin(a.time * 4.0)
			g.draw_arc(door, 30.0 + pulse * 6.0, 0, TAU, 32, Color(1.0, 0.82, 0.24, 0.45 + pulse * 0.4), 3)
		return
	var c := DOOR
	g.draw_rect(Rect2(c.x - 48, c.y - 74, 82, 148), Color("#2c2f36"))
	g.draw_rect(Rect2(c.x - 48, c.y - 74, 82, 148), Color("#c9a227"), false, 3)
	if opened:
		g.draw_circle(c, 34, Color("#120f08"))
		for i in 6: g.draw_rect(Rect2(c.x - 6 + (i % 2) * 6, c.y - 26 + i * 9, 5, 8), Color("#e8b820"))
		g.draw_circle(c + Vector2(30, 58), 30, Color("#7d8590")); g.draw_arc(c + Vector2(30, 58), 30, 0, TAU, 32, Color("#c9a227"), 3)
		return
	g.draw_circle(c, 34, Color("#7d8590"))
	g.draw_arc(c, 34, 0, TAU, 40, Color("#c9a227"), 3)
	g.draw_arc(c, 24, 0, TAU, 32, Color("#4c535c"), 2)
	for i in 4:
		var d := Vector2.from_angle(i * PI / 2.0 + 0.4)
		g.draw_line(c + d * 6, c + d * 20, Color("#d6dbe0"), 3)
	g.draw_circle(c, 6, Color("#c9a227"))
	var lit := Color("#7dff3a") if has_key and sin(a.time * 8.0) > 0.0 else Color("#ff3030")
	g.draw_rect(Rect2(c.x - 4, c.y - 62, 7, 7), lit)

func draw_top(a, g: Node2D) -> void:
	if not active or opened: return
	var font: Font = a.font
	if key_pos != null:
		var p: Vector2 = key_pos + Vector2(0, -8 - sin(a.time * 4.0) * 3.0)
		g.draw_circle(key_pos, 20, Color(1.0, 0.82, 0.2, 0.18))
		g.draw_arc(key_pos, 18, a.time, a.time + TAU * 0.8, 24, Color("#ffd23c"), 2)
		g.draw_string(font, p + Vector2(-10, 8), "🔑", HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
	elif holder != null and not holder.dead and Vector2(a.P.x, a.P.y).distance_to(Vector2(holder.x, holder.y)) < HINT_RANGE:
		if sin(a.time * 5.0) > -0.2:
			g.draw_string(font, Vector2(holder.x - 7, holder.y - holder.r - 22), "🔑", HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
