extends RefCounted

const Core = preload("res://infra/network/driver/core_mode.gd")

# The map icon and GM readout track pixels independently of grid crossings.
const CELL := 20.0
var grid := Vector2i(-1,-1)
var sample := Vector2.ZERO

# ktmcore/gameplay: the sample and the cell come from ktmcore gameplay/buffs
# Leader. Buff recovery stays here until effects and magic run in the core.
var mirror := Core.create("gameplay",&"KtmLeader")

func native() -> bool:
	return mirror!=null and Core.mode("gameplay")=="native"

func reset():
	if mirror:
		mirror.reset()
	script_reset()

func script_reset():
	grid = Vector2i(-1,-1)
	sample = Vector2.ZERO

func observe(point:Vector2) -> bool:
	if not mirror:
		return script_observe(point)
	var changed:bool = mirror.observe(point)
	if native():
		grid = mirror.grid()
		sample = mirror.sample()
		return changed
	var expected := script_observe(point)
	Core.check("gameplay","leader observe",[changed,mirror.grid(),mirror.sample()],[expected,grid,sample])
	return expected

func script_observe(point:Vector2) -> bool:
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
