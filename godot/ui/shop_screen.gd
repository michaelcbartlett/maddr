extends Control
## EVIL SUPPLY DEPOT: four rarity rolls, free price locks, paid rerolls and a free restock on a sellout.

signal next_wave

var title_l: Label
var scrap_l: Label
var name_l: Label
var stats_box: VBoxContainer
var offers_box: HBoxContainer
var owned_box: HFlowContainer
var reroll_btn: Button
var next_btn: Button
var sell_l: Label
var consumables_box: HFlowContainer
var abilities_heading: Label
var secondary_l: Label
var swap_btn: Button   # ⇄ trade the main-hand and Bionic Arm melee weapons
var arm_btn: Button    # 🦾 cycle which owned arm item is mounted
var shop_info_l: Label
var odds_box: GridContainer
var _offer_buy_buttons := {}
var _offer_lock_buttons := {}
const SUPPLY_DESCS := {"disguise":"Disguise · Lose pursuit for 4s. Firing reveals you.", "grenade":"Grenade · Throw along your aim; explodes after a short fuse.",
	"shrink_pill":"Shrinking Pill · 55% size and hitbox for 10s. Replaces enlargement.",
	"enlarge_pill":"Enlargement Pill · 160% size for 10s. Walk over small ground enemies to stomp them.",
	"tesla_coil":"Tesla Coil · Place for 15s. Stay within 240 units: random lightning pulses shock enemies between you and the coil. Walls block the link."}
var intel_btn: Button
var intel_s: Control     # RIG THE DEPOT overlay (ui/intel_screen.gd): Select/Back or the Intel button
var _panel: Control
var _confirm_id := ""   # owned item waiting for a second press to sell ("part:ammo"/"part:frame" = the main gun's parts)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var s := UiKit.screen(940); add_child(s[0]); var vb: VBoxContainer = s[1]; _panel = s[0]
	# A fixed logical-height panel keeps buy/lock/reroll targets stationary as the build grows.
	var shop_panel: PanelContainer = vb.get_parent()
	shop_panel.custom_minimum_size.y = 540
	var panel_style := UiKit.box(UiKit.PANEL, UiKit.LINE, 3, 14)
	panel_style.content_margin_top = 10; panel_style.content_margin_bottom = 8
	shop_panel.add_theme_stylebox_override("panel", panel_style)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 14); vb.add_child(row)
	var left := VBoxContainer.new(); left.custom_minimum_size.x = 238; row.add_child(left)
	left.add_child(VillainPreview.new(2.3, Vector2(238, 152)))
	name_l = UiKit.label("", 13, UiKit.NEON); left.add_child(name_l)
	shop_info_l = UiKit.label("", 11, UiKit.GOLD); left.add_child(shop_info_l)
	secondary_l = UiKit.label("", 10, UiKit.DIM); left.add_child(secondary_l)
	var loadout := HBoxContainer.new(); loadout.add_theme_constant_override("separation", 6); left.add_child(loadout)
	swap_btn = UiKit.button("⇄ Swap hands", _on_swap_hands, true); swap_btn.add_theme_font_size_override("font_size", 11); loadout.add_child(swap_btn)
	arm_btn = UiKit.button("🦾 Arm ▸", _on_cycle_arm, true); arm_btn.add_theme_font_size_override("font_size", 11); loadout.add_child(arm_btn)
	var stats_scroll := ScrollContainer.new(); stats_scroll.custom_minimum_size.y = 156
	stats_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; left.add_child(stats_scroll)
	stats_box = VBoxContainer.new(); stats_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; stats_scroll.add_child(stats_box)
	left.add_child(UiKit.label("RARITY ROLL", 11, UiKit.NEON))
	odds_box = GridContainer.new(); odds_box.columns = 2
	odds_box.add_theme_constant_override("h_separation", 12); odds_box.add_theme_constant_override("v_separation", 1); left.add_child(odds_box)
	var right := VBoxContainer.new(); right.size_flags_horizontal = Control.SIZE_EXPAND_FILL; right.add_theme_constant_override("separation", 4); row.add_child(right)
	var top := HBoxContainer.new(); right.add_child(top)
	title_l = UiKit.label("EVIL SUPPLY DEPOT", 18, UiKit.NEON); title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(title_l)
	scrap_l = UiKit.label("⚙ 0", 20, UiKit.GOLD); scrap_l.autowrap_mode = TextServer.AUTOWRAP_OFF; top.add_child(scrap_l)
	offers_box = HBoxContainer.new(); offers_box.add_theme_constant_override("separation", 8); right.add_child(offers_box)
	var btns := HBoxContainer.new(); right.add_child(btns)
	reroll_btn = UiKit.button("Reroll", _on_reroll, true); btns.add_child(reroll_btn)
	reroll_btn.custom_minimum_size.x = 156
	intel_btn = UiKit.button("🗂 Intel", open_intel, true); btns.add_child(intel_btn)
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; btns.add_child(sp)
	next_btn = UiKit.button("Next Wave ▶", func(): next_wave.emit()); btns.add_child(next_btn)
	next_btn.custom_minimum_size.x = 112
	abilities_heading=UiKit.label("ABILITIES",11,UiKit.NEON);right.add_child(abilities_heading)
	consumables_box = HFlowContainer.new(); consumables_box.add_theme_constant_override("h_separation", 6); right.add_child(consumables_box)
	var owned_head := HBoxContainer.new(); owned_head.add_theme_constant_override("separation", 12); right.add_child(owned_head)
	var owned_title := UiKit.label("INSTALLED MODULES", 14, UiKit.NEON); owned_title.autowrap_mode = TextServer.AUTOWRAP_OFF; owned_head.add_child(owned_title)
	# sell hint shares the heading row so hovering a module never shifts the layout
	sell_l = UiKit.label("", 11, UiKit.DIM); sell_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_l.autowrap_mode = TextServer.AUTOWRAP_OFF; sell_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; owned_head.add_child(sell_l)
	var owned_scroll := ScrollContainer.new(); owned_scroll.custom_minimum_size.y = 48
	owned_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; right.add_child(owned_scroll)
	owned_box = HFlowContainer.new(); owned_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	owned_box.add_theme_constant_override("h_separation", 5); owned_box.add_theme_constant_override("v_separation", 5); owned_scroll.add_child(owned_box)

func refresh(focus_idx := -1) -> void:
	Run.recompute()
	title_l.text = "EVIL SUPPLY DEPOT"
	shop_info_l.text = "CLEARED %d  →  WAVE %d" % [Run.shop_wave(), Run.wave]
	next_btn.text = "Wave %d ▶" % Run.wave
	for c in odds_box.get_children(): odds_box.remove_child(c); c.queue_free()
	var chances: Array = Run.shop_tier_chances()
	for tier in range(1, 5):
		var odds := UiKit.label("%s %.1f%%" % [Run.RULES.shop.tier_names[tier], float(chances[tier]) * 100.0], 10, UiKit.TIER[tier])
		odds.autowrap_mode = TextServer.AUTOWRAP_OFF; odds_box.add_child(odds)
	scrap_l.text = "⚙ %d" % Run.scrap
	name_l.text = Run.display_name()
	secondary_l.text = ""
	if Run.build.off != null:
		var kind: String = Run.build.off.get("kind","gun")
		secondary_l.text = "SECONDARY · " + ("Rear weapon" if kind=="gun" else Run.arm_name(kind))
	if Run.has_primary_melee() and Run.build.off != null:
		var arm_kind: String = Run.arm_off().get("kind", "gun")
		secondary_l.text = "MAIN · %s   ARM · %s" % [Run.arm_name(Run.primary_kind()), "Rear weapon" if arm_kind == "gun" else Run.arm_name(arm_kind)]
	secondary_l.visible=Run.build.off!=null
	swap_btn.visible = Run.can_swap_hands()
	var arms := Run.arm_options()
	arm_btn.visible = arms.size() > 1
	if arm_btn.visible:
		var nxt: String = arms[(arms.find(Run.mounted_arm_id()) + 1) % arms.size()]
		arm_btn.text = "🦾 Mount %s" % Run.ITEM[nxt].name
	for c in stats_box.get_children(): stats_box.remove_child(c); c.queue_free()
	var stat_grid := UiKit.stats_grid(Run.stats_rows())
	for i in stat_grid.get_child_count():
		var stat: Label = stat_grid.get_child(i)
		stat.tooltip_text = stat.text
		if stat.text == "Luck" or (i > 0 and stat_grid.get_child(i - 1).text == "Luck"):
			stat.tooltip_text = Run.luck_description()
			stat.mouse_filter = Control.MOUSE_FILTER_STOP
		stat.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		stat.custom_minimum_size.x = 80 if i % 2 else 104
	stats_box.add_child(stat_grid)
	for c in offers_box.get_children(): offers_box.remove_child(c); c.queue_free()   # detach now: focus_default() must never pick a card that is about to be freed
	_offer_buy_buttons.clear(); _offer_lock_buttons.clear()
	var focus_me: Control = null
	for i in Run.offers.size():
		if not Run.item_enabled(Run.offers[i].it):continue
		if Run.offers[i].it.get("swap","")=="ammo" and Run.AMMO[int(Run.offers[i].it.idx)].has("melee") and not Run.melee_enabled():continue
		# Saved offers and a just-bought barrel may predate the current loadout.
		if not Run.offers[i].sold and Run.owned_ammo_offer(Run.offers[i].it):continue
		var card := _offer(i); offers_box.add_child(card[0])
		if i == focus_idx: focus_me = card[1]
	intel_btn.text = "🗂 Intel %d" % Run.intel.unspent
	var reroll_price: int = Run.current_reroll_cost()
	reroll_btn.text = "Free reroll (%d)" % Run.free_rerolls if Run.free_rerolls > 0 else "Reroll ⚙ %d" % reroll_price
	var held := Run.offers.filter(func(o): return not o.sold and o.get("locked", false)).size()
	reroll_btn.disabled = Run.scrap < reroll_price or (not Run.offers.is_empty() and held == Run.offers.size())
	reroll_btn.tooltip_text = "All offers are locked." if not Run.offers.is_empty() and held == Run.offers.size() else ""
	_focusable(reroll_btn)
	for c in consumables_box.get_children(): consumables_box.remove_child(c); c.queue_free()
	abilities_heading.visible=not Run.owned_abilities().is_empty();consumables_box.visible=abilities_heading.visible
	# Each owned ability: its name, then X and Y buttons to assign it (the current button is highlighted).
	for id in Run.owned_abilities():
		var seconds: float = Run.ABILITY_COOLDOWNS.get(id, 0.0)
		var desc: String = "Required by the Revolver" if id=="reload" else SUPPLY_DESCS.get(id, Run.ability_name(id))
		var name_l := UiKit.label("%s%s" % [Run.ability_name(id), (" · %ds" % seconds) if seconds > 0.0 else ""], 10, UiKit.DIM)
		name_l.autowrap_mode = TextServer.AUTOWRAP_OFF
		name_l.tooltip_text = desc; name_l.mouse_filter = Control.MOUSE_FILTER_STOP
		consumables_box.add_child(name_l)
		for slot in ["x","y"]:
			var on: bool = Run.ability_slot(slot) == id
			var button := UiKit.button(slot.to_upper(), _on_assign.bind(id, slot), not on)
			button.set_meta("ability", id + ":" + slot)
			button.disabled=not Run.can_assign_ability(id,slot)
			if button.disabled:button.tooltip_text="Move Reload to the other slot first."
			button.add_theme_font_size_override("font_size",10)
			button.custom_minimum_size = Vector2(26, 24)
			for state in ["normal", "hover", "pressed", "focus", "disabled"]:
				var border: Color = Color.WHITE if state == "focus" else (UiKit.NEON if on else UiKit.LINE)
				button.add_theme_stylebox_override(state, UiKit.box(Color("#223031"), border, 1, 4))
			consumables_box.add_child(button)
	for c in owned_box.get_children(): owned_box.remove_child(c); c.queue_free()   # detach now so a stale button can never be pressed
	for id in ["part:ammo", "part:frame"] + Run.CNT.keys():
		var b := _sell_chip(id)
		if focus_idx < 0 and id == _confirm_id: focus_me = b
	if not _owned(_confirm_id): _confirm_id = ""
	_wire_focus()
	if focus_me and not focus_me.disabled: _focus_later(focus_me)
	elif focus_idx >= 0: _focus_later(_after_buy_target(focus_idx))

## Explicit D-pad neighbours. Godot's geometric guess sent Right from a Buy button down to Reroll,
## and with the other cards sold nothing to the right qualified, so Next Wave was unreachable.
## Left/Right walk the usable buttons of a row (cards → Next Wave at the end); Up/Down move between
## a card's Lock and Buy and the Reroll/Intel/Next Wave row.
func _wire_focus() -> void:
	var usable := func(c: Control) -> bool: return c != null and c.visible and c.focus_mode != Control.FOCUS_NONE
	var keys: Array = _offer_buy_buttons.keys(); keys.sort()
	var buys: Array = keys.map(func(k): return _offer_buy_buttons[k]).filter(usable)
	var locks: Array = keys.map(func(k): return _offer_lock_buttons[k]).filter(usable)
	var actions: Array = [reroll_btn, intel_btn, next_btn].filter(usable)
	var link := func(a: Control, side: StringName, b: Control) -> void:
		a.set(side, a.get_path_to(b) if b != null else NodePath(""))
	var chain := func(row: Array, tail: Control) -> void:
		for i in row.size():
			link.call(row[i], &"focus_neighbor_left", row[i - 1] if i > 0 else null)
			link.call(row[i], &"focus_neighbor_right", row[i + 1] if i + 1 < row.size() else tail)
	chain.call(buys, next_btn if usable.call(next_btn) else null)
	chain.call(locks, next_btn if usable.call(next_btn) else null)
	chain.call(actions, null)
	# Cards on the left half drop to Reroll/Intel; cards on the right half drop to Next Wave.
	var below := func(k: int) -> Control:
		var pick: Control = next_btn if k >= 2 else (reroll_btn if k == 0 else intel_btn)
		return pick if usable.call(pick) else (actions[actions.size() - 1] if k >= 2 and not actions.is_empty() else (actions[0] if not actions.is_empty() else null))
	for k in keys:
		var buy: Control = _offer_buy_buttons[k]; var lock: Control = _offer_lock_buttons[k]
		var down: Control = below.call(int(k))
		if usable.call(lock):
			link.call(lock, &"focus_neighbor_bottom", buy if usable.call(buy) else down)
		if usable.call(buy):
			link.call(buy, &"focus_neighbor_bottom", down)
			if usable.call(lock): link.call(buy, &"focus_neighbor_top", lock)
	# Up from the action row returns to the nearest usable card (Buy first, then Lock).
	var up_target: Control = buys[buys.size() - 1] if not buys.is_empty() else (locks[locks.size() - 1] if not locks.is_empty() else null)
	var up_left: Control = buys[0] if not buys.is_empty() else (locks[0] if not locks.is_empty() else null)
	for a in actions: link.call(a, &"focus_neighbor_top", up_target if a == next_btn else up_left)

## Disabled buttons (unaffordable, SOLD, reroll without scrap) are skipped by the D-pad instead of being dead stops.
func _focusable(b: Button) -> void:
	b.focus_mode = Control.FOCUS_NONE if b.disabled else Control.FOCUS_ALL

## After a purchase the bought card is SOLD. Stay among the offers (next affordable card, nearest first),
## then Reroll, and only fall back to Next Wave when nothing else can be pressed: a second A press must
## never start the wave by accident.
func _after_buy_target(bought: int) -> Control:
	var order: Array = _offer_buy_buttons.keys()
	order.sort_custom(func(x, y): return absi(x - bought) < absi(y - bought) or (absi(x - bought) == absi(y - bought) and x > y))
	for k in order:
		if not _offer_buy_buttons[k].disabled: return _offer_buy_buttons[k]
	if not reroll_btn.disabled: return reroll_btn
	for k in order:
		if not _offer_lock_buttons[k].disabled: return _offer_lock_buttons[k]
	for c in consumables_box.get_children():
		if c is Button and not c.disabled: return c
	return next_btn

func _on_assign(id: String, slot: String) -> void:
	Run.assign_ability(id, slot); Sfx.play("ui"); refresh()
	# Rebuilt buttons lose focus: return to this ability's row (its other button, now the actionable one).
	for c in consumables_box.get_children():
		if c is Button and c.get_meta("ability", "") == id + (":y" if slot == "x" else ":x"): _focus_later(c); return
	call_deferred("focus_default")

## Deferred focus that skips a button a later refresh() already removed (two presses in one frame).
func _focus_later(c: Control) -> void:
	var f := func():
		if is_instance_valid(c) and c.is_inside_tree(): c.grab_focus()
	f.call_deferred()

func _chip(txt: String, col: Color, tip := "") -> void:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", UiKit.box(Color("#141d1c"), UiKit.LINE, 2, 4)); p.tooltip_text = tip
	var l := UiKit.label(txt, 11, col); l.autowrap_mode = TextServer.AUTOWRAP_OFF; p.add_child(l); owned_box.add_child(p)

func _owned(id: String) -> bool: return id.begins_with("part:") or Run.CNT.has(id)

## Display info for an owned thing: a module id, or "part:ammo" / "part:frame" for the main gun's current parts.
func _info(id: String) -> Dictionary:
	if id.begins_with("part:"):
		var part := id.substr(5); var i: int = Run.build[part]
		var d: Dictionary = Run.AMMO[i] if part == "ammo" else Run.FRAMES[i]
		var bought := Run.sell_block_reason(id) == ""
		return {"name": d.name, "ic": "💥" if part == "ammo" else "🔧", "desc": d.desc, "n": 1,
			"col": UiKit.TIER[int(Run.part_def(part, i).get("t", 1))] if bought else UiKit.TEXT}
	var it: Dictionary = Run.ITEM[id]
	return {"name": it.name, "ic": it.ic, "desc": it.desc, "n": int(Run.CNT[id]), "col": UiKit.TIER[int(it.t)]}

func _chip_text(id: String) -> String:
	var f := _info(id)
	return "%s %s%s" % [f.ic, f.name, (" ×%d" % f.n) if f.n > 1 else ""]

## An owned module (or gun part) as a focusable button: first press arms the sale, second press sells one copy.
func _sell_chip(id: String) -> Button:
	var it := _info(id)
	var nm := _chip_text(id)
	var b := Button.new(); b.tooltip_text = it.desc
	b.text = ("SELL %s for ⚙ %d?" % [it.name, Run.sell_price(id)]) if id == _confirm_id else nm
	var col: Color = UiKit.BAD if id == _confirm_id else it.col
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_color_override("font_color", col); b.add_theme_color_override("font_hover_color", col)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", UiKit.box(Color("#141d1c"), UiKit.BAD if id == _confirm_id else UiKit.LINE, 2, 4))
	b.add_theme_stylebox_override("hover", UiKit.box(Color("#1c2827"), UiKit.DIM, 2, 4))
	b.add_theme_stylebox_override("focus", UiKit.box(Color("#1c2827"), Color.WHITE, 2, 4))
	b.add_theme_stylebox_override("pressed", UiKit.box(Color("#2a1616"), UiKit.BAD, 2, 4))
	b.pressed.connect(_on_sell.bind(id))
	b.focus_entered.connect(_on_chip_focus.bind(id))
	b.focus_entered.connect(Sfx.play.bind("ui"))
	owned_box.add_child(b)
	return b

func _on_chip_focus(id: String) -> void:
	if _confirm_id != "" and id != _confirm_id:
		# moving to another module cancels the pending sale
		for c in owned_box.get_children():
			if c is Button and c.text.begins_with("SELL "):
				var old: String = _confirm_id
				c.text = _chip_text(old)
				c.add_theme_color_override("font_color", _info(old).col)
				c.add_theme_stylebox_override("normal", UiKit.box(Color("#141d1c"), UiKit.LINE, 2, 4))
		_confirm_id = ""
	if id == _confirm_id: return
	var why := Run.sell_block_reason(id)
	var what: String = _info(id).name
	sell_l.text = why if why != "" else "%s · ⚙ %d" % [what, Run.sell_price(id)]
	sell_l.add_theme_color_override("font_color", UiKit.BAD if why != "" else UiKit.DIM)

func _on_sell(id: String) -> void:
	var why := Run.sell_block_reason(id)
	if why != "":
		sell_l.text = why; sell_l.add_theme_color_override("font_color", UiKit.BAD); Sfx.play("ui"); return
	if _confirm_id != id:
		_confirm_id = id; refresh()
		sell_l.text = ""
		sell_l.add_theme_color_override("font_color", UiKit.GOLD)
		return
	var nm: String = _info(id).name
	var got := Run.sell(id); _confirm_id = ""
	Sfx.play("reroll")
	refresh()
	sell_l.text = "Sold %s for ⚙ %d." % [nm, got]; sell_l.add_theme_color_override("font_color", UiKit.NEON)
	# keep the controller on the owned list
	var target: Control = null
	for c in owned_box.get_children():
		if c is Button and Run.CNT.has(id) and c.text.contains(Run.ITEM[id].name): target = c
		elif c is Button and id.begins_with("part:") and c.text == _chip_text(id): target = c
	if target == null:
		for c in owned_box.get_children():
			if c is Button: target = c
	if target: _focus_later(target)
	else: call_deferred("focus_default")

func _offer(i: int) -> Array:
	var o: Dictionary = Run.offers[i]; var it: Dictionary = o.it; var tc: Color = UiKit.TIER[int(it.t)]
	var locked: bool = bool(o.get("locked", false)) and not o.sold
	var p := PanelContainer.new(); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; p.custom_minimum_size = Vector2(0, 276)
	p.set_meta("offer_index", i)
	p.add_theme_stylebox_override("panel", UiKit.box(Color("#1d2d27") if locked else Color("#141d1c"), tc, 3, 7))
	if o.sold: p.modulate.a = 0.25
	var vb := VBoxContainer.new(); p.add_child(vb)
	vb.add_child(UiKit.label(it.ic, 28, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	var name_text: String = it.name
	var description: String = it.desc
	if it.id in Run.CAPACITORS and Run.capacitor_id()!="":
		description += "\nReplaces " + Run.ITEM[Run.capacitor_id()].name
	if it.id == "telescope" and Run.aim_guide_level() >= 1:
		name_text += " II"
		description = "Crosshair at max range. Mouse aim: follows the cursor."
	vb.add_child(UiKit.label(name_text, 13, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var tier_text: String = Run.RULES.shop.tier_names[int(it.t)]
	if it.has("luck_dose"): tier_text += " · CONSUMABLE"
	# Stacking modules show how many are already installed.
	var owned := int(Run.CNT.get(it.id, 0))
	if owned > 0 and not o.sold: tier_text += " · owned ×%d" % owned
	vb.add_child(UiKit.label(tier_text, 10, tc, HORIZONTAL_ALIGNMENT_CENTER))
	var d := UiKit.label(description, 11, UiKit.TEXT); d.size_flags_vertical = Control.SIZE_EXPAND_FILL; vb.add_child(d)
	var back := 0
	if it.has("swap"):
		# ammo/frame swap: a bought part being replaced is traded in towards the price
		back = Run.part_trade_in(it.swap)
		var cur: String = (Run.AMMO[Run.build.ammo] if it.swap == "ammo" else Run.FRAMES[Run.build.frame]).name
		vb.add_child(UiKit.label(("Trade in %s: −⚙ %d" % [cur, back]) if back > 0 else "Replaces %s" % cur, 10, UiKit.GOLD))
		if not Run.has_primary_melee() and Run.ammo_id() != "hook" and not (it.swap == "ammo" and (Run.AMMO[int(it.idx)].id == "hook" or Run.AMMO[int(it.idx)].has("melee"))):
			var dps := Run.part_dps_change(it)
			var pellets: String = " (all pellets hit)" if it.swap == "frame" and int(Run.FRAMES[int(it.idx)].get("add", {}).get("shots", 0)) > 0 else ""
			vb.add_child(UiKit.label("Gun DPS %+d%%%s" % [roundi(dps * 100.0), pellets], 10, Color("#7dff8a") if dps >= 0.0 else Color("#ff7a7a")))
	var short: int = o.price - back - Run.scrap   # scrap still missing; offers are only ever disabled for this (or SOLD)
	if not o.sold and short > 0:
		var need := UiKit.label("Need ⚙ %d more" % short, 10, UiKit.BAD, HORIZONTAL_ALIGNMENT_CENTER); need.name = "NeedScrap"; vb.add_child(need)
	var lock := UiKit.button("HELD · Unlock" if locked else "Lock", _on_lock.bind(i), true)
	lock.name = "LockOffer"; lock.add_theme_font_size_override("font_size", 10)
	lock.custom_minimum_size.y = 28
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var border: Color = Color.WHITE if state == "focus" else (UiKit.GOLD if locked else UiKit.LINE)
		lock.add_theme_stylebox_override(state, UiKit.box(Color("#2c3c3d") if state in ["hover", "focus"] else Color("#223031"), border, 1, 3))
	lock.disabled = o.sold; _focusable(lock); vb.add_child(lock)
	_offer_lock_buttons[i] = lock
	var b := UiKit.button("SOLD" if o.sold else ("⚙ %d" % (o.price - back)), _on_buy.bind(i))
	b.disabled = o.sold or short > 0 or not Run.item_available(it); _focusable(b)
	if it.has("luck_dose"):
		if not o.sold: b.text = "Drink · ⚙ %d" % o.price
		b.tooltip_text = "Tonic already active for wave %d." % Run.tonic_wave if not o.sold and not Run.item_available(it) else it.desc
	vb.add_child(b)
	_offer_buy_buttons[i] = b
	return [p, b]

func _on_buy(i: int) -> void:
	if i < 0 or i >= Run.offers.size(): return
	var it: Dictionary = Run.offers[i].it
	_confirm_id = ""
	if Run.buy(i):
		Sfx.play("buy1"); get_tree().create_timer(0.07).timeout.connect(Sfx.play.bind("buy2"))
		refresh(i)
		if (it.has("arm") or (it.has("swap") and it.swap == "ammo")) and Run.can_swap_hands():
			# offer the hand choice for the new weapon: A on the highlighted button swaps it into the other hand
			_focus_later(swap_btn)

func _on_lock(i: int) -> void:
	if not Run.toggle_offer_lock(i): return
	_confirm_id = ""; Sfx.play("ui"); refresh()
	if _offer_lock_buttons.has(i): _focus_later(_offer_lock_buttons[i])

func _on_swap_hands() -> void:
	if not Run.swap_hands(): return
	refresh(); _focus_later(swap_btn)

func _on_cycle_arm() -> void:
	var arms := Run.arm_options()
	if arms.size() < 2: return
	Run.mount_arm(arms[(arms.find(Run.mounted_arm_id()) + 1) % arms.size()])
	refresh(); _focus_later(arm_btn if arm_btn.visible else next_btn)

func _on_reroll() -> void:
	if not Run.reroll(): return
	Sfx.play("reroll"); refresh()
	if not reroll_btn.disabled: reroll_btn.call_deferred("grab_focus")
	else: call_deferred("focus_default")

func focus_default() -> void:
	for b in _offer_buy_buttons.values():
		if not b.disabled: b.grab_focus(); return
	for b in _offer_lock_buttons.values():
		if not b.disabled: b.grab_focus(); return
	if not reroll_btn.disabled: reroll_btn.grab_focus(); return
	next_btn.grab_focus()

func open_intel() -> void:
	if intel_s == null:
		intel_s = preload("res://ui/intel_screen.gd").new(); add_child(intel_s)
		intel_s.closed.connect(func():
			_panel.visible = true; refresh(); _focus_later(intel_btn))
	_panel.visible = false; intel_s.open()

func _unhandled_input(e: InputEvent) -> void:
	if not visible or (intel_s != null and intel_s.visible): return
	if e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_BACK: open_intel(); get_viewport().set_input_as_handled(); return
	if e.is_action_pressed("menu_back") and _confirm_id != "":
		# B backs out of a pending sale and keeps the controller on that module
		var id := _confirm_id; _confirm_id = ""; refresh(); sell_l.text = "Sale cancelled"
		for c in owned_box.get_children():
			if c is Button and c.text == _chip_text(id): _focus_later(c)
		Sfx.play("ui"); get_viewport().set_input_as_handled(); return
	if e.is_action_pressed("reroll") and not (get_viewport().gui_get_focus_owner() is LineEdit): _on_reroll(); get_viewport().set_input_as_handled()
	elif e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_START: next_wave.emit(); get_viewport().set_input_as_handled()
