extends RefCounted
## A purchased copy's quality. The base catalog tier still controls when it can appear.
const NAMES := ["", "Common", "Rare", "Special", "Epic"]
const STRENGTH := [0.0, 0.0, 0.15, 0.30, 0.50]
const LOWER_IS_BETTER := ["cd", "dashCooldownPct", "spread"]
const SWITCHES := ["aimGuide", "beam", "ebola", "shoveParry", "moon"]
const COUNTS := ["shots", "pierce", "drill", "chain", "orbs", "sustain", "maxHp"]
const PERCENT_STATS := {
	"atkSpd":"fire rate", "dmgPct":"damage", "widthPct":"fire width", "dashCooldownPct":"dash cooldown",
	"dashDistancePct":"dash distance", "speedPct":"move speed", "hitProtection":"hit protection",
	"pickupPct":"pickup range", "dropPct":"scrap drop chance", "scrapPct":"scrap gained",
	"crit":"crit chance", "bomb":"bomb chance", "burnSpread":"fire spread", "poisonSpread":"poison spread",
	"execute":"execution chance", "explode":"explosion chance", "freeze":"freeze chance",
	"lifesuck":"life steal", "mind":"hypnosis chance", "remote":"remote bomb chance", "sick":"sickness chance",
	"meleeSpd":"melee speed", "meleeReach":"melee reach", "meleeDmg":"melee damage", "meleeReflect":"melee damage reflected",
	"cryoRecharge":"Freeze Ray and Time Freeze cooldown reduction", "statusRecharge":"Shrink Ray and Tesla Coil cooldown reduction",
	"shoveAreaPct":"push area", "shovePushPct":"push force", "grenadeDmgPct":"beaker damage", "grenadeRadiusPct":"beaker radius",
	"boomMul":"blast area", "burnMul":"burn damage", "poisonMul":"poison damage", "radMul":"radiation damage",
	"lightningMul":"lightning damage", "minionMul":"minion damage", "chainMul":"chain damage",
	"bloodDamagePct":"damage while standing in blood",
}
const STAT_NAMES := {
	"dmg":"base damage", "maxHp":"max HP", "armor":"armor", "regen":"HP/sec", "rangeAdd":"range", "luck":"Luck",
	"bloodArmor":"armor while standing in blood",
	"shots":"projectiles", "pierce":"pierce", "drill":"drill", "chain":"chain jumps", "orbs":"orbs",
	"sustain":"beam sustain", "acid":"acid damage", "bleed":"bleed", "burn":"burn damage",
	"poison":"poison damage/sec", "rad":"radiation damage/sec", "mindDur":"s hypnosis duration",
	"shoveArcAdd":"° push width", "shoveDamage":"push damage", "shoveBurn":"push burn damage",
	"shovePoison":"push poison", "shoveFrost":"s push freeze", "shoveShock":"push shock",
	"shoveRadiation":"push radiation", "dashBurn":"dash burn damage", "dashPoison":"dash poison",
	"dashFrost":"s dash freeze", "dashShock":"dash shock", "dashRadiation":"dash radiation",
}
const SET_NAMES := {"cd":"s between shots", "range":"range", "width":"shot width",
	"dmgMul":"× frame damage", "spread":"rad spread", "frozenMul":"× damage to frozen foes"}

static func valid(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and float(value) >= 1.0 and float(value) <= 4.0 and float(value) == floorf(float(value))

static func strength(quality: int) -> float:
	return STRENGTH[clampi(quality, 1, 4)]

static func cooldown_scale(quality: int) -> float:
	return 1.0 - strength(quality)

static func improve(value: float, neutral: float, stat: String, amount: float) -> float:
	var delta := value - neutral
	var beneficial := delta < 0.0 if stat in LOWER_IS_BETTER else delta > 0.0
	return neutral + delta * (1.0 + amount if beneficial else 1.0 - amount)

static func modifiers(definition: Dictionary, quality: int, frame_baseline := {}) -> Dictionary:
	var amount := strength(quality)
	if amount == 0.0: return definition
	var result := definition.duplicate()
	var changed := false
	for operation in ["set", "add", "mul"]:
		var values: Dictionary = definition.get(operation, {}).duplicate()
		for stat in values:
			if stat in SWITCHES: continue
			var original: float = values[stat]
			var neutral := 1.0 if operation == "mul" or (operation == "set" and stat == "frozenMul") else 0.0
			var value := original
			if operation == "set" and frame_baseline.has(stat):
				neutral = float(frame_baseline[stat])
				# Equal-to-standard frame stats still benefit from higher-quality construction.
				if is_equal_approx(original, neutral):
					value *= 1.0 + amount * (-0.35 if stat in LOWER_IS_BETTER else 0.35)
				else:
					value = improve(original, neutral, stat, amount)
			else:
				value = improve(original, neutral, stat, amount)
			if stat in COUNTS: value = roundf(value)
			values[stat] = value
			changed = changed or not is_equal_approx(value, original)
		result[operation] = values
	# Equipment with only a switch or an unchanged whole-number effect gets a small handling bonus.
	# Reusable abilities get shorter cooldowns through their own timers.
	if not changed and not (definition.has("action") or definition.has("consumable") or definition.has("arm") or definition.has("luck_dose")):
		result.add["atkSpd"] = float(result.add.get("atkSpd", 0.0)) + amount * 0.20
	return result

static func describe_stats(definition: Dictionary) -> String:
	var lines: PackedStringArray = []
	for operation in ["set", "add", "mul"]:
		var values: Dictionary = definition.get(operation, {})
		for stat in values:
			if stat in SWITCHES: continue
			var value: float = values[stat]
			if operation == "set":
				lines.append("%s %s" % [String.num(value, 3).trim_suffix(".0"), SET_NAMES.get(stat, stat)])
				continue
			if operation == "mul": value -= 1.0
			var percentage := PERCENT_STATS.has(stat)
			var amount := String.num(absf(value) * (100.0 if percentage else 1.0), 2).trim_suffix(".0")
			var label: String = PERCENT_STATS.get(stat, STAT_NAMES.get(stat, stat))
			lines.append("%s%s%s %s" % ["−" if value < 0.0 else "+", amount, "%" if percentage else "", label])
	return " · ".join(lines)
