extends Control
## RIG THE DEPOT: spend persistent Science (internally game/intel.gd) on modules to raise their odds in shop offers,
## and fund discovered blueprints (enemy drops kept by clearing their wave) so they unlock.
## The depot has direct buttons for weighting offers and funding blueprints. The Lab also opens this overlay.
## Controller: D-pad up/down picks a module, right / A adds a point, left / X removes one, Y clears the module,
## B closes. Mouse: left-click adds, right-click removes. Points move freely: removing one returns it to the pool.
## Browse filters expose locked module goals and starting-part requirements without spending Science.

signal closed

enum Section { ODDS, LOCKED_MODULES, STARTING_PARTS, BLUEPRINTS }
const HEADINGS := ["INFLUENCE SHOP ODDS", "LOCKED MODULES", "STARTING PARTS", "UNLOCK BLUEPRINTS"]
var title_l: Label
var free_l: Label
var info_l: Label
var odds_l: Label
var list: VBoxContainer
var scroll: ScrollContainer
var clear_btn: Button
var done_btn: Button
var catalog_filter: OptionButton
var catalog_l: Label
var invest_one: Button
var invest_rest: Button
var reserve_btn: Button
var _rows := {}           # item id -> Button
var _focused_id := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var s := UiKit.screen(900); add_child(s[0]); var vb: VBoxContainer = s[1]
	vb.add_theme_constant_override("separation", 6)
	var top := HBoxContainer.new(); vb.add_child(top)
	title_l = UiKit.label("", 20, UiKit.NEON); title_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(title_l)
	free_l = UiKit.label("", 16, INTEL); free_l.autowrap_mode = TextServer.AUTOWRAP_OFF; top.add_child(free_l)
	var filters := HBoxContainer.new(); vb.add_child(filters)
	catalog_filter = OptionButton.new(); catalog_filter.add_theme_font_size_override("font_size", 12)
	for title in ["Shop Odds", "Locked Modules", "Starting Parts", "Blueprints"]: catalog_filter.add_item(title)
	catalog_filter.item_selected.connect(_on_catalog_filter); filters.add_child(catalog_filter)
	catalog_l = UiKit.label("", 11, UiKit.DIM); catalog_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; filters.add_child(catalog_l)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 12); vb.add_child(row)
	scroll = ScrollContainer.new(); scroll.custom_minimum_size = Vector2(500, 250)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; scroll.follow_focus = true; row.add_child(scroll)
	list = VBoxContainer.new(); list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 3); scroll.add_child(list)
	var side := VBoxContainer.new(); side.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(side)
	info_l = UiKit.label("", 12, UiKit.TEXT); side.add_child(info_l)
	odds_l = UiKit.label("", 12, UiKit.GOLD); side.add_child(odds_l)
	var funding := HBoxContainer.new(); side.add_child(funding)
	invest_one=UiKit.button("Invest 1 Science",_invest.bind(1),true);invest_one.add_theme_font_size_override("font_size",11);funding.add_child(invest_one)
	invest_rest=UiKit.button("Fund remaining",_invest.bind(2147483647),true);invest_rest.add_theme_font_size_override("font_size",11);funding.add_child(invest_rest)
	invest_one.hide();invest_rest.hide()
	reserve_btn = UiKit.button("Reserve for opening depot", _toggle_reservation, true)
	reserve_btn.add_theme_font_size_override("font_size", 11); side.add_child(reserve_btn); reserve_btn.hide()
	var sp := Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; side.add_child(sp)
	var btns := HBoxContainer.new(); vb.add_child(btns)
	clear_btn = UiKit.button("Refund All", _on_clear_all, true); btns.add_child(clear_btn)
	var sp2 := Control.new(); sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; btns.add_child(sp2)
	done_btn = UiKit.button("Done", close); btns.add_child(done_btn)

const INTEL := Color("#ff6ad5")

func open(section := -1) -> void:
	if section >= 0:
		catalog_filter.select(section)
		_focused_id = ""
	visible = true
	_build()
	if _rows.is_empty():
		_focus_later(done_btn)
		return
	var first_id: String = _focused_id if _rows.has(_focused_id) else _rows.keys()[0]
	_show_info(first_id)
	_focus_later(_rows[first_id])

func close() -> void:
	if not visible: return
	visible = false
	closed.emit()

## Modules that can be rigged: every unlocked shop module, cheapest tier first.
func rig_ids() -> Array:
	var ids: Array = []
	for it in Run.ITEMS:
		if not Run.item_enabled(it):continue
		if Run.module_unlocked(it.id): ids.append(it.id)
	ids.sort_custom(func(a, b):
		var ta := int(Run.ITEM[a].t); var tb := int(Run.ITEM[b].t)
		return ta < tb or (ta == tb and String(Run.ITEM[a].name) < String(Run.ITEM[b].name)))
	# assigned modules that are no longer unlocked/listed still show, so their points can be moved back
	for id in Run.intel.alloc:
		if not ids.has(id) and Run.ITEM.has(id): ids.append(id)
	return ids

func _is_part(id: String) -> bool:
	return id.begins_with("ammo:") or id.begins_with("frame:")

func _definition(id: String) -> Dictionary:
	if not _is_part(id): return Run.ITEM[id]
	var part: String = id.get_slice(":", 0)
	var table: Array = Run.AMMO if part == "ammo" else Run.FRAMES
	for definition in table:
		if definition.id == id.get_slice(":", 1): return definition
	return {}

func catalog_ids() -> Array:
	if catalog_filter.selected == Section.ODDS: return rig_ids()
	if catalog_filter.selected == Section.BLUEPRINTS: return blueprint_ids()
	var ids: Array = []
	if catalog_filter.selected == Section.LOCKED_MODULES:
		for it in Run.ITEMS:
			if Run.item_enabled(it) and not Run.module_unlocked(it.id): ids.append(it.id)
		ids.sort_custom(func(a, b): return String(Run.ITEM[a].name) < String(Run.ITEM[b].name))
	else:
		for part in ["ammo", "frame"]:
			var table: Array = Run.AMMO if part == "ammo" else Run.FRAMES
			for definition in table:
				if definition.has("melee") and not Run.melee_enabled(): continue
				ids.append(part + ":" + String(definition.id))
	return ids

const BAN_ID := "depot_ban"   # pseudo-row: Science funds depot ban slots one at a time

## Discovered blueprints still waiting for Science (starting parts and modules), then the ones already funded.
## The depot-ban project always closes the list.
func blueprint_ids() -> Array:
	var waiting: Array = []; var funded: Array = []
	for rule in Run.unlocks.rules:
		if not Run.unlocks.is_unlocked(rule.part, rule.id): continue
		if rule.part == "item" and (not Run.ITEM.has(rule.id) or not Run.item_enabled(Run.ITEM[rule.id])): continue
		if rule.part == "ammo" and _definition("ammo:" + String(rule.id)).has("melee") and not Run.melee_enabled(): continue
		var id: String = rule.id if rule.part == "item" else rule.part + ":" + rule.id
		(waiting if Run.blueprint_awaiting_funding(rule.part, rule.id) else funded).append(id)
	return waiting + funded + [BAN_ID]

## "ammo:bullet" -> ["ammo", "bullet"]; "boots" -> ["item", "boots"].
func _part_id(id: String) -> Array:
	return [id.get_slice(":", 0), id.get_slice(":", 1)] if _is_part(id) else ["item", id]

func _on_catalog_filter(_index: int) -> void:
	_focused_id = ""
	_build()
	_focus_later(list.get_child(0) if list.get_child_count() > 0 else catalog_filter)

func _build() -> void:
	title_l.text = "🔬 " + HEADINGS[catalog_filter.selected]
	invest_one.hide()
	invest_rest.hide()
	reserve_btn.hide()
	for c in list.get_children(): list.remove_child(c); c.queue_free()
	_rows = {}
	for id in catalog_ids():
		var b := Button.new(); b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_stylebox_override("normal", UiKit.box(Color("#141d1c"), UiKit.LINE, 2, 5))
		b.add_theme_stylebox_override("hover", UiKit.box(Color("#1c2827"), UiKit.DIM, 2, 5))
		b.add_theme_stylebox_override("focus", UiKit.box(Color("#1c2827"), Color.WHITE, 2, 5))
		b.add_theme_stylebox_override("pressed", UiKit.box(Color("#2a1a28"), INTEL, 2, 5))
		b.pressed.connect(_adjust.bind(id, 1))
		b.gui_input.connect(_row_input.bind(id))
		b.focus_entered.connect(_on_focus.bind(id))
		b.focus_entered.connect(Sfx.play.bind("ui"))
		b.mouse_entered.connect(_show_info.bind(id))
		list.add_child(b); _rows[id] = b
	_link_done()
	_refresh_rows()

## Controller paths to Done: down from the last row, and down/right from the side-panel buttons.
func _link_done() -> void:
	var done := done_btn.get_path()
	for b in [invest_one, invest_rest, reserve_btn]: b.focus_neighbor_bottom = done
	invest_rest.focus_neighbor_right = done
	if _rows.is_empty():
		done_btn.focus_neighbor_top = catalog_filter.get_path(); return
	var rows: Array = _rows.values()
	rows[-1].focus_neighbor_bottom = done
	if not _rows.has(_focused_id): done_btn.focus_neighbor_top = rows[0].get_path()

func _ban_text() -> String:
	var n: int = Run.next_ban_slot()
	if n == 0: return "✓ Depot Bans · %d / %d slots" % [Run.MAX_BAN_SLOTS, Run.MAX_BAN_SLOTS]
	return "🚫 Depot Ban slot %d · %d / %d Science" % [n, Run.intel.investment(Run.ban_slot_key(n)), Run.ban_slot_cost(n)]

func _row_text(id: String) -> String:
	if id == BAN_ID: return _ban_text()
	var it := _definition(id)
	if _is_part(id):
		var part: String = id.get_slice(":", 0)
		var kind: String = "AMMO" if part == "ammo" else "FRAME"
		if Run.blueprint_awaiting_funding(part, it.id):
			return "🔬 %s · %s · %d / %d Science" % [it.name, kind, Run.science_invested(it.id, part), Run.unlock_cost(it.id, part)]
		return "%s %s · %s" % ["✓" if Run.part_ready(part, it.id) else "🔒", it.name, kind]
	var n: int = Run.intel.points(id); var cap: int = Run.intel.max_per_item()
	if Run.unlock_cost(id)>0 and not Run.module_unlocked(id) and Run.unlocks.is_unlocked("item",id):
		return "🔬 %s · %d / %d Science" % [it.name,Run.intel.investment(id),Run.unlock_cost(id)]
	if catalog_filter.selected == Section.BLUEPRINTS:
		return "✓ %s · %s" % [it.name, "Reserved" if Run.intel.depot_reservation == id else "Unlocked"]
	if not Run.unlocks.is_unlocked("item", id): return "🔒 %s%s" % [it.name, " · %d Science to refund" % n if n > 0 else ""]
	var pips := "◆".repeat(n) + "◇".repeat(maxi(0, cap - n))
	return "%s %-24s %s  ×%.1f" % [it.ic, String(it.name).left(24), pips, Run.intel.weight(id)]

func _refresh_rows() -> void:
	for id in _rows:
		var b: Button = _rows[id]
		b.text = _row_text(id)
		var col: Color = INTEL if not _is_part(id) and Run.intel.points(id) > 0 else UiKit.TEXT
		b.add_theme_color_override("font_color", col); b.add_theme_color_override("font_hover_color", col)
		b.add_theme_color_override("font_focus_color", Color.WHITE)
	free_l.text = "SCIENCE %d free · %d total" % [Run.intel.unspent, Run.intel.total()]
	var total := 0; var unlocked := 0
	if catalog_filter.selected >= Section.STARTING_PARTS:
		for id in catalog_ids():
			if id == BAN_ID: continue
			total += 1
			var pi := _part_id(id)
			if Run.part_ready(pi[0], pi[1]): unlocked += 1
	else:
		for it in Run.ITEMS:
			if not Run.item_enabled(it): continue
			total += 1
			if Run.module_unlocked(it.id): unlocked += 1
	catalog_l.text = "%d / %d unlocked · %d locked" % [unlocked, total, total - unlocked]
	clear_btn.visible = catalog_filter.selected != Section.BLUEPRINTS
	clear_btn.disabled = Run.intel.alloc.is_empty()
	if _focused_id != "": _show_info(_focused_id)
	elif _rows.is_empty():
		info_l.text = ["No modules to display.", "All available modules unlocked.", "No modules to display.", "No blueprints yet. Clear the wave with a pickup or defeat a boss to secure its signature blueprint."][catalog_filter.selected]
		odds_l.text = ""

func _on_focus(id: String) -> void:
	_focused_id = id; _show_info(id)
	if _rows.has(id): done_btn.focus_neighbor_top = _rows[id].get_path()

## Conditional pool before slot exclusions: only enabled modules eligible for the current build.
func _tier_pool(id: String) -> Array:
	var t := int(Run.ITEM[id].t)
	return Run.ITEMS.filter(func(it): return int(it.t) == t and Run.item_available(it))

func _availability(id: String) -> String:
	var it: Dictionary = Run.ITEM[id]
	if not Run.item_enabled(it): return "Archived module. Assigned Science can be refunded."
	if not Run.unlocks.is_unlocked("item", id): return "Unlock: " + Run.unlocks.requirement("item", id)
	if not Run.module_unlocked(id):return "Blueprint discovered · invest %d / %d Science to unlock depot stock." % [Run.intel.investment(id),Run.unlock_cost(id)]
	if it.has("max_count") and int(Run.CNT.get(id, 0)) >= int(it.max_count): return "Installed limit reached (%d)." % int(it.max_count)
	if Run.shop_wave() < int(it.get("min_wave", 1)): return "Available from Shop %d." % int(it.min_wave)
	match String(it.get("requires_effect", "")):
		"poison":
			if not (Run.S.poison or Run.S.shovePoison or Run.S.dashPoison): return "Add poison to your weapon, shove or dash first."
		"radiation":
			if not (Run.S.rad or Run.S.shoveRadiation or Run.S.dashRadiation): return "Add radiation to your weapon, shove or dash first."
		"bleed":
			if not Run.S.bleed: return "Add bleeding to your weapon first."
	var rule: Dictionary = Run.unlocks.rule_for("item", id)
	if Run.wave < int(rule.get("min_wave", 1)): return "Available from wave %d." % int(rule.min_wave)
	if Run.item_available(it):
		if float(Run.shop_tier_chances()[int(it.t)]) <= 0.0:
			var rarity: Dictionary = Run.RULES.shop.get("rarity", {}).get(str(int(it.t)), {})
			return "Unlocked · enters depot stock from Shop %d." % int(rarity.get("min_wave", 1))
		return "Unlocked · eligible for this build."
	if (id == "offhand" or it.has("arm") or it.has("needs_arm")) and Run.CNT.get("bionic_arm", 0) == 0:
		return "Install a Bionic Arm to use this equipment."
	if id in Run.CAPACITORS and not Run.has_laser(): return "Equip a laser to use this capacitor."
	if id in ["napalm", "bellows"]: return "Add fire to your weapon, shove or dash first."
	if id in ["spores", "venom"]: return "Add poison to your weapon, shove or dash first."
	if id == "geiger": return "Add radiation to your weapon, shove or dash first."
	if id == "windings": return "Add an electrical weapon or effect first."
	if id == "payraise": return "Install hypnosis first."
	if it.has("gun") and not Run.part_ready("ammo", it.gun): return "Fund the %s ammo blueprint first." % Run.part_name("ammo:" + String(it.gun))
	if it.has("consumable") or Run.CNT.get(id, 0) > 0: return "Already owned, or the installed limit has been reached."
	return "Requires a compatible weapon or supporting module."

func _show_info(id: String) -> void:
	_focused_id=id
	invest_one.hide();invest_rest.hide();reserve_btn.hide()
	if id == BAN_ID:
		var n: int = Run.next_ban_slot()
		info_l.text = ("No blueprints yet. Clear the wave with a pickup or defeat a boss to secure its signature blueprint.\n\n" if _rows.size() <= 1 else "") + "🚫 DEPOT BANS · %d / %d slots\nEach slot bans one module for the rest of a run: press Ban on a shop card and it is never stocked again until the next game." % [Run.ban_slots(), Run.MAX_BAN_SLOTS]
		if n == 0: odds_l.text = "All ban slots funded."
		else:
			odds_l.text = "Slot %d funding: %d / %d Science" % [n, Run.intel.investment(Run.ban_slot_key(n)), Run.ban_slot_cost(n)]
			_show_invest(id)
		return
	var it := _definition(id)
	if _is_part(id):
		var part: String = id.get_slice(":", 0)
		var shop_only: bool = it.get("no_start", false)
		info_l.text = "%s · %s %s\n%s" % [it.name, "DEPOT" if shop_only else "STARTING", part.to_upper(), it.desc]
		if Run.part_ready(part, it.id): odds_l.text = "Unlocked"
		elif Run.blueprint_awaiting_funding(part, it.id):
			odds_l.text = "Blueprint funding: %d / %d Science\n%s" % [Run.science_invested(it.id, part), Run.unlock_cost(it.id, part),
				"Once funded, find it in the depot." if shop_only else "Once funded, choose it at the bench or find it in the depot."]
			_show_invest(id)
		else: odds_l.text = "Unlock: " + Run.unlocks.requirement(part, it.id)
		return
	info_l.text = "%s %s\nBase ⚙ %d · now ⚙ %d\n%s\n\n%s" % [it.ic, it.name, int(it.c), Run.wave_price(float(it.c)), it.desc, _availability(id)]
	var cost: int=Run.unlock_cost(id)
	if cost>0 and not Run.module_unlocked(id):
		var found: bool=Run.unlocks.is_unlocked("item",id)
		odds_l.text="Blueprint funding: %d / %d Science\nOnce funded, buy this upgrade with scrap each run." % [Run.intel.investment(id),cost]
		if found:_show_invest(id)
		else:odds_l.text+="\nUnlock: "+Run.unlocks.requirement("item",id)
		return
	if Run.can_reserve_depot_item(id) or Run.intel.depot_reservation == id:
		reserve_btn.text = "Clear depot reservation" if Run.intel.depot_reservation == id else "Reserve for opening depot"
		reserve_btn.tooltip_text = "One module per run. It appears at its normal scrap price in Shops 1–3 when eligible."
		if _rows.has(id): reserve_btn.focus_neighbor_left = _rows[id].get_path()
		reserve_btn.show()
	if catalog_filter.selected == Section.BLUEPRINTS:
		odds_l.text = "Unlocked for the depot."
		if Run.intel.depot_reservation == id: odds_l.text = "Reserved in Shops 1–3 when eligible · normal scrap price."
		return
	var pool := _tier_pool(id)
	var share: float = Run.pick_share(pool, id)
	var base: float = 1.0 / pool.size() if pool.has(it) and pool.size() > 0 else 0.0
	var n: int = Run.intel.points(id)
	odds_l.text = "%d / %d Science · weight ×%.1f\n%.1f%% of its eligible stock pool (base %.1f%%)" % [n, Run.intel.max_per_item(), Run.intel.weight(id), share * 100.0, base * 100.0]

func _show_invest(id: String) -> void:
	invest_one.show();invest_rest.show();invest_one.disabled=Run.intel.unspent<=0;invest_rest.disabled=Run.intel.unspent<=0
	if _rows.has(id): invest_one.focus_neighbor_left = _rows[id].get_path()
	invest_one.focus_neighbor_right = invest_rest.get_path()
	invest_rest.focus_neighbor_left = invest_one.get_path()

## +1 / −1 point on a module. Feedback on refusals (no free points, cap reached, nothing to remove).
func _adjust(id: String, delta: int) -> void:
	if id == BAN_ID or _is_part(id) or catalog_filter.selected == Section.BLUEPRINTS:
		_show_info(id)
		if delta > 0 and invest_one.visible and not invest_one.disabled: _focus_later(invest_one)
		elif delta > 0 and reserve_btn.visible: _focus_later(reserve_btn)
		elif delta > 0: _focus_later(done_btn)
		return
	if delta > 0 and (not Run.item_enabled(Run.ITEM[id]) or not Run.module_unlocked(id)):
		Sfx.play("ui"); _show_info(id)
		if invest_one.visible and not invest_one.disabled: _focus_later(invest_one)
		else: _focus_later(done_btn)
		return
	if Run.intel.assign(id, delta):
		Sfx.play("select" if delta > 0 else "reroll")
		_refresh_rows()
	else:
		Sfx.play("ui")
		if delta > 0:
			odds_l.text = ("Max %d points per module." % Run.intel.max_per_item()) if Run.intel.points(id) >= Run.intel.max_per_item() else "No free Science."
		else: odds_l.text = "No points on this module."

func _row_input(e: InputEvent, id: String) -> void:
	if e.is_action_pressed("ui_right"): _adjust(id, 1); accept_event()
	elif e.is_action_pressed("ui_left"): _adjust(id, -1); accept_event()
	elif e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_X: _adjust(id, -1); accept_event()
	elif e.is_action_pressed("reroll"):
		if catalog_filter.selected != Section.BLUEPRINTS and not _is_part(id) and Run.intel.clear(id): Sfx.play("reroll"); _refresh_rows()
		accept_event()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT: _adjust(id, -1); accept_event()

func _on_clear_all() -> void:
	if Run.intel.clear_all(): _refresh_rows()

func _toggle_reservation() -> void:
	if Run.toggle_depot_reservation(_focused_id):
		Sfx.play("select")
		_refresh_rows()
	else:
		odds_l.text = "Could not save the depot reservation."

func _invest(amount: int) -> void:
	var id:=_focused_id
	if id=="":return
	var pi := _part_id(id)
	var at: int = _rows.keys().find(id)
	if id == BAN_ID:
		if Run.invest_ban_slot(amount): Sfx.play("select"); _refresh_rows(); _show_info(id); _focus_later(_rows[id])
		else: Sfx.play("ui"); _show_info(id)
		return
	if Run.invest_unlock(pi[1],amount,pi[0]):
		Sfx.play("select");_build()
		# A funded module leaves the Locked Modules list: keep the cursor where it was, or on Done if the list emptied.
		# A funded module leaves the Locked Modules list: go to Done, with Up returning to where the row was.
		if _rows.has(id):
			_show_info(id); _focus_later(_rows[id]); return
		if not _rows.is_empty():
			var near: Button = _rows.values()[clampi(at, 0, _rows.size() - 1)]
			_on_focus(_rows.find_key(near)); done_btn.focus_neighbor_top = near.get_path()
		_focus_later(done_btn)
	else:
		Sfx.play("ui");_show_info(id)

func _focus_later(c: Control) -> void:
	var f := func():
		if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree(): c.grab_focus()
	f.call_deferred()

func _unhandled_input(e: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if e.is_action_pressed("menu_back") or (e is InputEventJoypadButton and e.pressed and e.button_index in [JOY_BUTTON_BACK, JOY_BUTTON_START]):
		close(); get_viewport().set_input_as_handled()
	elif e.is_action_pressed("reroll") or (e is InputEventJoypadButton and e.pressed):
		get_viewport().set_input_as_handled()   # Y / other pad buttons must not reach the screen underneath
