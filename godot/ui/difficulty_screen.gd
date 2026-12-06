extends Control
## CHOOSE YOUR DIFFICULTY after the weapon design screen (like Brotato's danger levels).
## Five cards, Petty Crook to Arch-Nemesis. The pick is constant for the run: enemy HP, damage,
## spawn rate and speed go up; payout per cop goes down (Run.TIER). Controller: stick / d-pad + A.

signal chosen(level: int)
signal back

const COLORS := [Color("#b4ff3c"), Color("#7ad0ff"), Color("#ffd23c"), Color("#ff8a3a"), Color("#ff5a5a")]
var detail: Label
var first_button: Button
var buttons: Array[Button] = []
var cards: Array[PanelContainer] = []
var back_button: Button
var _show_finales := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel = UiKit.screen(940); add_child(panel[0]); var column: VBoxContainer = panel[1]
	column.add_child(UiKit.title("CHOOSE YOUR DIFFICULTY", 28))
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10); row.custom_minimum_size.y = 300; column.add_child(row)
	for level in range(1, 6):
		var card := PanelContainer.new(); card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UiKit.box(Color("#172126"), COLORS[level - 1], 2, 10)); row.add_child(card)
		cards.append(card)
		var col := VBoxContainer.new(); col.add_theme_constant_override("separation", 8); card.add_child(col)
		col.add_child(UiKit.label("THREAT LEVEL %02d"%level,10,COLORS[level-1],HORIZONTAL_ALIGNMENT_CENTER))
		col.add_child(UiKit.label(Run.DIFFICULTY[level - 1], 15, COLORS[level - 1], HORIZONTAL_ALIGNMENT_CENTER))
		var info := UiKit.label("Enemy HP ×%.2f\nDamage ×%.2f\nReinforcements ×%.2f\nEnemy speed ×%.2f\nScrap payout ×%.2f" % [Run.tier("hp", level), Run.tier("dmg", level), Run.tier("spawn", level), Run.tier("speed", level), Run.payout_for(level)], 11, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		info.size_flags_vertical = Control.SIZE_EXPAND_FILL; col.add_child(info)
		var b := UiKit.button("PICK", _pick.bind(level)); col.add_child(b); buttons.append(b)
		b.focus_entered.connect(_describe.bind(level))
		b.mouse_entered.connect(_describe.bind(level))
		if level == 1: first_button = b
	detail = UiKit.label("", 13, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER); column.add_child(detail)
	detail.custom_minimum_size.y=34
	back_button=UiKit.button("Back to Weapon Lab",func():back.emit(),true);back_button.size_flags_horizontal=Control.SIZE_SHRINK_CENTER;column.add_child(back_button)

func _describe(level: int) -> void:
	if not Run.unlocks.difficulty_available(level):
		detail.text="Reach wave 20 as %s in the full game to unlock %s."%[Run.DIFFICULTY[maxi(0,level-2)],Run.DIFFICULTY[level-1]]
	elif _show_finales: detail.text = "Finale · " + Run.finale_name(level)
	else: detail.text = ""
	detail.visible = not detail.text.is_empty()

func _pick(level: int) -> void:
	if Run.set_difficulty(level): chosen.emit(level)

func refresh(show_finales := false) -> void:
	_show_finales = show_finales
	for i in buttons.size():
		var unlocked: bool = Run.unlocks.difficulty_available(i + 1)
		buttons[i].disabled = not unlocked
		buttons[i].focus_mode=Control.FOCUS_ALL if unlocked else Control.FOCUS_NONE
		buttons[i].text = "PLAY" if unlocked else "LOCKED"
		buttons[i].tooltip_text = "" if unlocked else "Reach wave 20 as %s in the full game to unlock."%Run.DIFFICULTY[maxi(0,i-1)]
		cards[i].modulate=Color.WHITE if unlocked else Color(.58,.65,.63)
		buttons[i].focus_neighbor_top=buttons[i].get_path_to(buttons[i])
		buttons[i].focus_neighbor_bottom=buttons[i].get_path_to(back_button)
	var available: Array[Button]=[]
	for button in buttons:
		if not button.disabled:available.append(button)
	for i in available.size():
		available[i].focus_neighbor_left=available[i].get_path_to(available[maxi(0,i-1)])
		available[i].focus_neighbor_right=available[i].get_path_to(available[mini(available.size()-1,i+1)])
	if not available.is_empty():back_button.focus_neighbor_top=back_button.get_path_to(available[0])
	_describe(Run.difficulty)

func focus_default() -> void:
	var preferred:=buttons[clampi(Run.difficulty-1,0,4)]
	if preferred.disabled:
		for button in buttons:
			if not button.disabled:preferred=button;break
	if not preferred.disabled:preferred.grab_focus()
	else:back_button.grab_focus()
