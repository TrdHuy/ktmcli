extends RefCounted

var bridge:RefCounted
static var announced := false

func _init():
	bridge = KtmActorTurns.new()

# The renderer owns the only effect queue, including jobs waiting for a clip.
func expired(job:Dictionary,dt:float,dead:bool,due:bool,epsilon:float) -> bool:
	var shadow:Dictionary
	if not announced:
		print("KTM_TURNS native AURA")
		announced = true
	return bridge.expire(job,dt,dead,due)
