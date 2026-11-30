extends Control
## Paused mid-wave assignment; the arena owns cooldowns and never resets them here.
signal closed

var arena: Node
var title_l: Label
var slots_l: Label
var scroll: ScrollContainer
var rows: VBoxContainer
var resume_btn: Button
var _buttons := {}
var _focused_id := ""
var _focused_slot := "x"
var _panel: PanelContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var screen := UiKit.screen(800); add_child(screen[0]); var body: VBoxContainer = screen[1]
	_panel = body.get_parent(); body.add_theme_constant_override("separation", 8)
	title_l = UiKit.label("ABILITY LOADOUT", 24, UiKit.NEON); body.add_child(title_l)
	slots_l = UiKit.label("", 13, UiKit.GOLD); body.add_child(slots_l)
	scroll = ScrollContainer.new(); scroll.custom_minimum_size = Vector2(0, 248)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; scroll.follow_focus = true; body.add_child(scroll)
	rows = VBoxContainer.new(); rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 6); scroll.add_child(rows)
	resume_btn = UiKit.button("Resume wave", func(): closed.emit()); body.add_child(resume_btn)

func refresh() -> void:
	title_l.text = "ABILITY LOADOUT · WAVE %d" % Run.wave
	slots_l.text = "%s: %s     %s: %s" % [_binding("consume"), _slot_name("x"), _binding("boss_action"), _slot_name("y")]
	for child in rows.get_children(): rows.remove_child(child); child.queue_free()
	_buttons.clear()
	var abilities: Array = Run.owned_abilities()
	if abilities.is_empty():
		var empty := UiKit.label("No abilities owned.", 14, UiKit.DIM)
		empty.custom_minimum_size.y = 100; rows.add_child(empty)
	for id in abilities: _row(id)
	_wire_focus(abilities)

func _binding(action: String) -> String:
	if Controls.has_method("action_label"): return Controls.call("action_label", action)
	return {"consume":"Q", "boss_action":"F", "ability_menu":"Tab"}.get(action, action)

func _slot_name(slot: String) -> String:
	var id: String = Run.ability_slot(slot)
	return "Empty" if id == "" else Run.ability_name(id)

func _description(id: String) -> String:
	if id=="reload":return "Required by the Revolver"
	for it in Run.ITEMS:
		if it.get("consumable", "") == id or it.get("action", "") == id: return it.desc
	return Run.ability_name(id)

func _row(id: String) -> void:
	var panel := PanelContainer.new(); panel.add_theme_stylebox_override("panel", UiKit.box(Color("#141d1c"), UiKit.LINE, 1, 6)); rows.add_child(panel)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); panel.add_child(row)
	var info := VBoxContainer.new(); info.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(info)
	info.add_child(UiKit.label(Run.ability_name(id), 13, UiKit.TEXT))
	var description := UiKit.label(_description(id), 10, UiKit.DIM)
	description.max_lines_visible = 3; description.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	description.tooltip_text = description.text; info.add_child(description)
	var cooldown: float = arena.ability_cooldown(id) if arena != null else 0.0
	var status := UiKit.label("%.1fs left" % cooldown if cooldown > 0.0 else "READY", 11, UiKit.GOLD if cooldown > 0.0 else UiKit.NEON, HORIZONTAL_ALIGNMENT_CENTER)
	status.custom_minimum_size.x = 74; status.autowrap_mode = TextServer.AUTOWRAP_OFF; row.add_child(status)
	for slot in ["x", "y"]:
		var assigned: bool = Run.ability_slot(slot) == id
		var button := UiKit.button((_binding("consume") if slot == "x" else _binding("boss_action")) + (" ✓" if assigned else ""), _assign.bind(id, slot), not assigned)
		button.custom_minimum_size = Vector2(100, 40); button.add_theme_font_size_override("font_size", 13)
		button.tooltip_text = "Assign %s to %s. If it occupies the other slot, the two assignments swap." % [Run.ability_name(id), slot.to_upper()]
		button.set_meta("ability", id); button.set_meta("slot", slot)
		button.disabled=not Run.can_assign_ability(id,slot)
		if button.disabled:button.tooltip_text="Move Reload to the other slot first."
		button.focus_entered.connect(func(): _focused_id = id; _focused_slot = slot)
		row.add_child(button); _buttons[id + ":" + slot] = button

func _wire_focus(abilities: Array) -> void:
	for i in abilities.size():
		for slot in ["x", "y"]:
			var button: Button = _buttons[abilities[i] + ":" + slot]
			var other: Button = _buttons[abilities[i] + (":y" if slot == "x" else ":x")]
			button.focus_neighbor_left = button.get_path_to(other); button.focus_neighbor_right = button.get_path_to(other)
			var above: Control = resume_btn if i == 0 else _buttons[abilities[i - 1] + ":" + slot]
			var below: Control = resume_btn if i == abilities.size() - 1 else _buttons[abilities[i + 1] + ":" + slot]
			button.focus_neighbor_top = button.get_path_to(above); button.focus_neighbor_bottom = button.get_path_to(below)
	if not abilities.is_empty():
		resume_btn.focus_neighbor_top = resume_btn.get_path_to(_buttons[abilities.back() + ":" + _focused_slot])
		resume_btn.focus_neighbor_bottom = resume_btn.get_path_to(_buttons[abilities.front() + ":" + _focused_slot])

func _assign(id: String, slot: String) -> void:
	Run.assign_ability(id, slot); refresh()
	_focus_later(_buttons[id + ":" + slot])

func focus_default() -> void:
	var preferred: Button = _buttons.get(_focused_id + ":" + _focused_slot)
	if preferred == null and not _buttons.is_empty(): preferred = _buttons.values()[0]
	(preferred if preferred != null else resume_btn).grab_focus()

func _focus_later(control: Control) -> void:
	var focus := func():
		if is_instance_valid(control) and control.is_inside_tree() and visible: control.grab_focus()
	focus.call_deferred()
