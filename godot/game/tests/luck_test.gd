extends SceneTree
## Luck reward odds, progression gates and consumed-tonic/save lifecycle.
var checks := 0
var failures := 0
var run: Node

func _initialize() -> void: call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1; push_error("FAIL: " + label)

func dose() -> void:
	run.offers = [{"it":run.ITEM.fortune_tonic,"price":8,"sold":false,"locked":false}]

func _run() -> void:
	run = root.get_node("Run"); run.save_slots=preload("res://game/save_slots.gd").new(true)
	run.unlocks.reset(); run.intel.reset(); run.new_run()
	var base_drop: float = run.drop_chance()
	var base_value: float = run.drop_value_mult()
	check(run.effective_luck()==0.0 and is_equal_approx(base_drop,0.65),"fresh profile preserves original scrap chance")
	for chance in [0.0,0.005,0.2,0.65,1.0]:
		check(is_equal_approx(run.luck_chance(chance),chance),"zero Luck leaves reward odds unchanged: %s" % chance)
	var base_shop: Array = run.shop_tier_chances(20)
	run.build.items=["pocket_clover","pocket_clover","pocket_clover"]; run.recompute()
	check(run.effective_luck()==30.0 and run.S.luck==30.0,"module Luck stacks in the visible build stat")
	check(run.drop_chance()>base_drop and run.drop_chance()<1.0,"Luck improves scrap chance without guaranteeing drops")
	check(run.drop_value_mult()==base_value,"Luck does not also multiply each drop's scrap value")
	check(run.luck_chance(0.0)==0.0 and run.luck_chance(1.0)==1.0,"Luck preserves impossible and guaranteed rewards")
	check(run.shop_tier_chances(20)[4]>base_shop[4],"Luck improves eligible legendary odds")
	for w in range(1,21):
		var odds: Array=run.shop_tier_chances(w)
		check(odds.all(func(p):return p>=0.0) and is_equal_approx(float(odds.reduce(func(a,b):return a+b,0.0)),1.0),"valid lucky shop probabilities at wave %d" % w)
		check((w>=2 or odds[2]==0.0) and (w>=4 or odds[3]==0.0) and (w>=8 or odds[4]==0.0),"Luck respects rarity introduction wave %d" % w)
	check(not run.item_available(run.ITEM.moon),"Luck does not grant locked blueprints")
	check(run.intel_drops(false,0.0,2)==0,"Luck respects Intel's minimum wave")
	check(run.intel_drops(true,0.99,3)==1,"guaranteed boss Intel count stays unchanged")
	check(run.intel_drops(false,0.0055,3)==1,"Luck affects ordinary random Intel drops")
	# Blueprint drops (rules.json unlocks drops) use the same Luck transform, rolled per entry.
	run.new_run()
	var rng:=RandomNumberGenerator.new(); rng.seed=8128
	var plain:=0
	for i in 20000: plain+=run.blueprint_drops("viper",rng,12).filter(func(k):return k=="item:seeker_rack").size()
	run.build.items=["pocket_clover","pocket_clover","pocket_clover"]; run.recompute()
	rng.seed=8128
	var lucky:=0
	for i in 20000: lucky+=run.blueprint_drops("viper",rng,12).filter(func(k):return k=="item:seeker_rack").size()
	check(plain>240 and plain<360,"zero Luck keeps the 1.5%% Viper seeker rack blueprint rate (%d / 20000)" % plain)
	check(lucky>plain and lucky<=plain*2,"Luck improves rare blueprint drops with diminishing returns (%d -> %d)" % [plain,lucky])
	run.unlocks.collect_blueprint("seeker_rack")
	var redrops:=0
	for i in 2000: redrops+=run.blueprint_drops("viper",rng,12).filter(func(k):return k=="item:seeker_rack").size()
	check(redrops==0,"Luck never re-drops a carried blueprint")
	run.unlocks.reset()
	var previous:=0.0
	for points in [0.0,10.0,30.0,100.0,10000.0]:
		run.S.luck=points
		var chance: float=run.luck_chance(0.2)
		check(chance>=previous and chance<=0.36+0.000001,"diminishing Luck stays monotone and bounded at %s" % points)
		previous=chance
	# Sample the actual random tier roller; this detects invalid cumulative/disjoint distributions.
	run.S.luck=30.0; seed(291126)
	var hits: Array=[0,0,0,0,0]; var expected: Array=run.shop_tier_chances(20)
	for sample in 30000: hits[run.roll_shop_tier(20)]+=1
	for tier in range(1,5):
		check(absf(float(hits[tier])/30000.0-float(expected[tier]))<0.012,"actual lucky tier rolls match displayed odds, tier %d" % tier)
	# A dose is a real single-use purchase, with no permanent module or refundable inventory.
	run.unlocks.unlocked.append("item:fortune_tonic"); run.unlocks.prefunded.append("item:fortune_tonic")
	run.new_run(); run.wave=2; run.scrap=40; dose()
	check(run.buy(0) and run.scrap==32,"Fortune Tonic consumes exactly its quoted scrap price")
	check(run.tonic_luck==30.0 and run.tonic_wave==2 and run.effective_luck()==30.0,"tonic applies immediately to the next fight")
	check(not run.build.items.has("fortune_tonic") and not run.CNT.has("fortune_tonic"),"consumed dose cannot become a permanent or recyclable module")
	dose(); check(not run.buy(0) and run.scrap==32,"another dose for the same fight is refused without charging")
	run.begin_wave_luck(); check(run.effective_luck()==30.0,"entering the dose's fight preserves Luck")
	run.open_shop_for_next_wave(); check(run.wave==3 and run.effective_luck()==30.0,"following shop retains tonic Luck")
	var snapshot: Dictionary=run.run_snapshot()
	var stale: Dictionary=snapshot.duplicate(true); stale.wave=5
	check(not run.valid_snapshot(stale),"checkpoint rejects a tonic that should have expired before this wave")
	stale=snapshot.duplicate(true); stale.tonic_wave=2.5
	check(not run.valid_snapshot(stale),"checkpoint rejects fractional tonic expiry waves")
	check(run.restore_snapshot(snapshot) and run.effective_luck()==30.0,"shop checkpoint roundtrip preserves tonic expiry")
	run.begin_wave_luck(); check(run.effective_luck()==0.0 and run.tonic_wave==0,"entering a later fight expires the dose")
	check(run.restore_snapshot(snapshot),"can restore lucky shop for refresh experiment")
	dose(); check(run.buy(0) and run.tonic_wave==3 and run.effective_luck()==30.0,"following shop can refresh duration without stacking Luck")
	run.begin_wave_luck(); check(run.effective_luck()==30.0,"refreshed dose lasts through its new fight")
	snapshot=run.run_snapshot(); snapshot.erase("tonic_luck"); snapshot.erase("tonic_wave")
	check(run.restore_snapshot(snapshot) and run.effective_luck()==0.0,"older checkpoints without Luck fields migrate to no tonic")
	run.new_run(); check(run.effective_luck()==0.0 and run.tonic_wave==0,"death/new-run reset grants no persistent Luck")
	print("LUCK TESTS: %d checks, %d failures" % [checks,failures]); quit(1 if failures else 0)
