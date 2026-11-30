extends RefCounted
## Only imported replacements enter the arena; legacy enemies stay in legacy modes.
const Edited=preload("res://enemies/edited_art.gd")
const ENTRIES := [
	["cop",1,10.0,"cop"],["k9",2,4.0,"dog"],["swat_shield",3,2.0,"swat_shield"],
	["det",4,3.0,"det"],["medic",7,0.8,"medic"],["brute",8,1.8,"brute"],["drone",11,1.6,"drone"],
	["fbi",14,1.5,"fbi"],["undercover",15,2.0,"undercover"],["police_captain",16,0.7,"police_captain"]]
static func available(a,wave: int) -> Array:
	return ENTRIES.filter(func(row):
		if wave<int(row[1]):return false
		if row[0]=="k9" and not a.arena_dog_ready:return false
		if row[0]=="swat_shield" and not a.arena_swat_ready:return false
		var cap:=int(Run.ET[row[0]].get("max_alive",9999))
		var count: int=a.enemies.filter(func(e):return not e.dead and e.type==row[0]).size()+a.markers.filter(func(m):return m.type==row[0]).size()
		if count>=cap:return false
		return Edited.has(row[3],"idle"))
static func pick(a,wave: int) -> String:
	var entries:=available(a,wave)
	# Guarantee one introduction per newly eligible class each wave.
	for row in entries:
		if row[0]!="cop" and not a.roster_spawned.has(row[0]):return row[0]
	var total:=0.0
	for row in entries:total+=float(row[2])
	var roll:=randf()*total
	for row in entries:
		roll-=float(row[2])
		if roll<=0.0:return row[0]
	return "cop"
static func boss_for(wave: int,difficulty: int) -> Variant:
	if wave==5:return {"id":"ironclad","hp":1.2,"base_hp":1800.0,"speed":1.75,"name":"CAPTAIN IRONCLAD","optional":false,"time_multiplier":2.0}
	if wave==10:return {"id":"surge","hp":1.5,"base_hp":1300.0,"name":"STATIC SURGE"}
	if wave==20:return {"id":"ironclad","hp":1.6,"base_hp":3200.0,"speed":2.0,"stage":2,"name":"CAPTAIN IRONCLAD — OVERDRIVE","optional":true,"time_multiplier":2.0}
	if difficulty>1 and wave==15 and Edited.has("hero_witch","idle"):return {"id":"witch","hp":0.85,"base_hp":1800.0,"name":"DR. VIOLET HEX"}
	return null
