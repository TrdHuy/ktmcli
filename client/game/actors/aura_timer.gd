extends RefCounted

var mode := str(ProjectSettings.get_setting("ktmcore/actor_turns","script"))
var bridge:RefCounted
static var announced := false

func _init():
	if mode in ["native","compare"]:
		if ClassDB.class_exists(&"KtmActorTurns"):
			bridge = ClassDB.instantiate(&"KtmActorTurns")
		if not bridge:
			push_error("KTM_TURNS missing extension")

# The renderer owns the only effect queue, including jobs waiting for a clip.
func expired(job:Dictionary,dt:float,dead:bool,due:bool,epsilon:float) -> bool:
	var shadow:Dictionary
	var result := false
	if bridge:
		if not announced:
			print("KTM_TURNS ",mode," AURA")
			announced = true
		if mode=="native":
			return bridge.expire(job,dt,dead,due)
		shadow = {"time":job.time}
		result = bridge.expire(shadow,dt,dead,due)
	job.time = maxf(0,job.time-dt)
	var original:bool = job.time<=epsilon and not dead and due
	if bridge and (result!=original or job.time!=shadow.time):
		push_error("KTM_TURNS mismatch aura timer")
	return original
