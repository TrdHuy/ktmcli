extends RefCounted

# The map icon and GM readout track pixels independently of grid crossings.
const CELL := 20.0
var grid := Vector2i(-1,-1)
var sample := Vector2.ZERO

func reset():
	grid = Vector2i(-1,-1)
	sample = Vector2.ZERO

func observe(point:Vector2) -> bool:
	sample = Vector2(Vector2i(point))
	var current := Vector2i(sample/CELL)
	if current==grid:
		return false
	grid = current
	return true

static func restore_buffs(id:int,session:Dictionary,skills:Dictionary,icons:Dictionary,effects,magic):
	# A revive rebuilds one character. Keep the effects belonging to everyone else.
	for key in magic.auras.keys():
		if key.x==id:
			magic.auras.erase(key)
	var entries = session.get("effects")
	var now:int = session.get("now",0)
	effects.start(skills,icons,entries,now)
	magic.recover_buffs(id,entries,skills,now,session.get("rate",0))
