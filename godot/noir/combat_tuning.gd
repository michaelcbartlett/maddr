extends RefCounted
## Opening laser/pistol and wave-one cop, using the main game's data tables.
## This isolated art test never changes the campaign's saved build or difficulty.
static func opening() -> Dictionary:
	var stats:=Run.base_stats()
	Run.apply_def(stats,Run.AMMO[0]);Run.apply_def(stats,Run.FRAMES[0])
	var units_per_pixel:=3.6/float(stats.speed)
	var cop:Dictionary=Run.ET.cop
	return {"damage":maxf(1.0,stats.dmg*stats.dmgMul*(1.0+stats.dmgPct)),
		"fire_interval":maxf(.07,stats.cd/(1.0+stats.atkSpd)),
		"cop_health":float(cop.hp)*Run.tier("hp",1),
		"cop_speed":float(cop.spd)*Run.tier("speed",1)*units_per_pixel,
		"cop_damage":float(cop.dmg)*Run.tier("dmg",1),
		"invulnerability":float(Run.RULES.player.inv)}
