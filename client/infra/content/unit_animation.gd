extends RefCounted

const ACTIONS := {"NormalStand":"normalstand1","FightStand":"fightstand","Run":"normalrun",
	"RunAttack":"normalrun","NormalAttack":"attack1","CritAttack":"attack2","Wound":"wound","Die":"die"}

# Named actions and already resolved region keys share the same animation and cue.
static func motion(action:String) -> String:
	if ACTIONS.has(action):
		return ACTIONS[action]
	return action if action in ["normalstand1","normalrun","fightstand","attack1","attack2","wound","die"] else ""

static func body(index:Dictionary,resource:String,direction:int) -> Dictionary:
	if resource.is_empty():
		return {}
	var name = index["keys"].get(resource)
	if not name is String or name.is_empty():
		return {}
	var options = index.clips.get(name)
	if not options is Array or options.size() not in [1,8]:
		return {}
	var slot := 0 if options.size()==1 else direction
	if slot<0 or slot>=options.size() or not preload("res://infra/content/region.gd").item(options[slot]):
		return {}
	return options[slot]

static func sound(index:Dictionary,resource:String,action:String) -> Dictionary:
	if resource.is_empty():
		return {}
	var options = index.actors.get(resource)
	if not options is Dictionary:
		return {}
	var name = options.get(motion(action))
	if not name is String or name.is_empty():
		return {}
	var item = index.clips.get(name)
	return item if item is Dictionary else {}
