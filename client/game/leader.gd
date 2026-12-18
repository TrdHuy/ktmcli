extends RefCounted

# The map icon and GM readout track pixels independently of grid crossings.
const CELL := 20.0
var grid := Vector2i(-1,-1)
var sample := Vector2.ZERO

# ktmcore/gameplay: the sample and the cell come from ktmcore gameplay/buffs
# Leader. Buff recovery stays here until effects and magic run in the core.
var mirror := KtmLeader.new()

func reset():
	mirror.reset()
	clear_view()

func clear_view():
	grid = Vector2i(-1,-1)
	sample = Vector2.ZERO

func observe(point:Vector2) -> bool:
	var changed:bool = mirror.observe(point)
	grid = mirror.grid()
	sample = mirror.sample()
	return changed

static func restore_buffs(id:int,session:Dictionary,skills:Dictionary,icons:Dictionary,effects,magic):
	# A revive rebuilds one character. Keep the effects belonging to everyone else.
	for key in magic.auras.keys():
		if key.x==id:
			magic.auras.erase(key)
	var entries = session.get("effects")
	var now:int = session.get("now",0)
	effects.start(skills,icons,entries,now)
	magic.recover_buffs(id,entries,skills,now,session.get("rate",0))
