extends RefCounted
## Ability coatings are independent of gun procs; fatal contact damage happens first.
const COLORS := {"Burn":Color("#ff8a30"),"Poison":Color("#69d65a"),"Frost":Color("#9ee6ff"),"Shock":Color("#e5c8ff"),"Radiation":Color("#b6ff3a")}
static func coating(stats: Dictionary, prefix: String) -> Dictionary:
	var result:={}
	for key in COLORS:
		var amount:=float(stats.get(prefix+key,0.0))
		if amount>0.0:result[key]=amount
	return result
static func color(effects: Dictionary, time := 0.0) -> Color:
	var keys:=effects.keys()
	return COLORS[keys[posmod(int(time*4.0),keys.size())]] if not keys.is_empty() else Color("#c2e6ff")
static func apply(a, enemy, effects: Dictionary) -> void:
	if effects.is_empty() or enemy.dead or enemy.hp<=0.0 or enemy.ally or enemy.civ or enemy.arrival_t>0.0:return
	var stats: Dictionary=a.get_node("/root/Run").S
	if effects.has("Shock") and enemy.damage_taken("lightning")>0.0:
		a.hit(enemy,float(effects.Shock),{"element":"lightning","col":COLORS.Shock})
		if enemy.dead:return
		enemy.stun_t=maxf(enemy.stun_t,0.1 if enemy.boss else 0.4)
	if effects.has("Burn") and enemy.damage_taken("fire")>0.0:
		enemy.burn_t=maxf(enemy.burn_t,3.0);enemy.burn_gen=0
		enemy.burn_dps=maxf(enemy.burn_dps,float(effects.Burn)*float(stats.burnMul))
	if effects.has("Poison") and enemy.damage_taken("poison")>0.0:
		enemy.ability_poison_dps=maxf(enemy.ability_poison_dps,float(effects.Poison))
		enemy.poison_s=mini(8,enemy.poison_s+1);enemy.poison_t=5.0;enemy.poison_gen=0
	if effects.has("Frost") and enemy.damage_taken("ice")>0.0 and not enemy.vehicle:
		enemy.chill+=float(effects.Frost)*(0.3 if enemy.boss else 1.0);enemy.slow_t=maxf(enemy.slow_t,2.0)
		if enemy.chill>=1.0:
			enemy.chill=0.0;enemy.frozen_t=maxf(enemy.frozen_t,0.5 if enemy.boss else 1.6)
	if effects.has("Radiation") and enemy.damage_taken("radiation")>0.0:
		a.irradiate(enemy,int(effects.Radiation),0.5)
	a.poof(enemy.x,enemy.y-enemy.r,color(effects),3,35,1.5)
