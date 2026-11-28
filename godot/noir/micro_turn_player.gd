extends RefCounted
## Reviewed adjacent-facing drawings; the reverse turn reuses them backwards.
var frames:Array=[]
var time:=0.0
var fps:=15.0
func begin(from_view:String,to_view:String,bank:Dictionary) -> bool:
	frames=[];time=0.0
	var key:=from_view+">"+to_view;var reverse:=false
	if not bank.has(key):key=to_view+">"+from_view;reverse=true
	if not bank.has(key):return false
	frames=bank[key].frames.duplicate();fps=float(bank[key].fps)
	if reverse:frames.reverse()
	return not frames.is_empty()
func advance(dt:float) -> Dictionary:
	if frames.is_empty():return {}
	time+=maxf(0,dt)
	if time>=frames.size()/fps:frames=[];return {}
	return frames[mini(int(time*fps),frames.size()-1)]
func active() -> bool:return not frames.is_empty()
