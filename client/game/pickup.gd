extends RefCounted

const Registry = preload("res://game/actors/scene_objects.gd")

const Intervals = preload("res://game/combat_intervals.gd")

const Auto = preload("res://game/automation.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
const SCAN_MS := Intervals.DROP
const PAUSE_MS := Intervals.LOOP*2
var check_at := 0
var reset_at := 0
var attempted := {}
# ktmcore/gameplay: the scan clock, the attempted packs and the choice come
# from ktmcore gameplay/pickup Pickup. The host keeps copies of its fields.
var mirror := Core.create("gameplay",&"KtmPickup")

func native() -> bool:
	return mirror!=null and Core.mode("gameplay")=="native"

# The mirror's fields, with attempted ids sorted for compare.
func core_state() -> Array:
	var value:Dictionary = mirror.state()
	var ids:Array = value.attempted
	ids.sort()
	return [value.check_at,value.reset_at,ids]

func script_state() -> Array:
	var ids := attempted.keys()
	ids.sort()
	return [check_at,reset_at,ids]

func adopt():
	var value:Dictionary = mirror.state()
	check_at = value.check_at
	reset_at = value.reset_at
	attempted.clear()
	for id in value.attempted:
		attempted[id] = true

# Scene changes forget the packs tried so far.
func clear_attempted():
	if mirror:
		mirror.clear_attempted()
	attempted.clear()

func refresh(now:int):
	if not mirror:
		script_refresh(now)
		return
	mirror.refresh(now)
	if native():
		adopt()
		return
	script_refresh(now)
	Core.check("gameplay","pickup refresh",core_state(),script_state())

func script_refresh(now:int):
	if now>=reset_at:
		attempted.clear()
		reset_at = now+Intervals.CLEAR_DROPS

# [id, item, x, y, stars]
static func drop_row(row:Dictionary) -> Array:
	return [row.get(2,-1),row[5],row.get(3,0),row.get(4,0),row.get(10,0)]

static func accepts(row:Dictionary,item:Dictionary,options:Dictionary) -> bool:
	return Core.route("gameplay",&"KtmPickup","pickup accepts",
		func(core): return core.accepts(drop_row(row),item.get("IsEquip",false),options),
		script_accepts.bind(row,item,options))

static func script_accepts(row:Dictionary,item:Dictionary,options:Dictionary) -> bool:
	if Auto.crystal_level(row[5])>0:
		return options[3] and Auto.crystal_allowed(row[5],options[4])
	if item.get("IsEquip",false):
		return options[5] and row.get(10,0)>options[6]
	return options[10]

static func full(goods) -> bool:
	return Core.route("gameplay",&"KtmPickup","pickup full",func(core): return core.full(goods),script_full.bind(goods))

static func script_full(goods) -> bool:
	if not goods is Array:
		return false
	var slots := 0
	for piece in goods:
		if piece[3]<0:
			slots += 1
			if slots>=100:
				return true
	return false

func choose(now:int,hero:Vector2,drops:Dictionary,items:Dictionary,goods,options:Dictionary,fighting:bool,idle:bool,order:Variant=null) -> int:
	if not mirror:
		return script_choose(now,hero,drops,items,goods,options,fighting,idle,order)
	var rows := []
	var equipment := PackedInt64Array()
	for row in Registry.matches(Registry.Kind.DROP,Registry.Family.GOODS,drops,order):
		rows.append(drop_row(row))
		if items.get(str(row[5]),{}).get("IsEquip",false):
			equipment.append(row[5])
	var selected:int = mirror.choose(now,hero,rows,equipment,goods,options,fighting,idle)
	if native():
		adopt()
		return selected
	var expected := script_choose(now,hero,drops,items,goods,options,fighting,idle,order)
	Core.check("gameplay","pickup choose",[selected,core_state()],[expected,script_state()])
	return expected

func script_choose(now:int,hero:Vector2,drops:Dictionary,items:Dictionary,goods,options:Dictionary,fighting:bool,idle:bool,order:Variant=null) -> int:
	# The standalone walk-by coroutine is disabled. Only combat polls for drops.
	if fighting:
		script_refresh(now)
	if not fighting or not idle or now<check_at or not options[1]:
		return -1
	check_at = now+SCAN_MS
	if drops.is_empty() or script_full(goods) or options[2]<0:
		return -1
	var selected := -1
	var best := INF
	var radius_sq := float(options[2])*float(options[2])
	for row in Registry.matches(Registry.Kind.DROP,Registry.Family.GOODS,drops,order):
		var distance := hero.distance_squared_to(Vector2(row[3],row[4]))
		if distance<=radius_sq and distance<best and script_accepts(row,items.get(str(row[5]),{}),options):
			selected = row[2]
			best = distance
	# The reference records IDs but never filters by them. A pack still
	# on the ground can be retried on the next 500 ms scan.
	if selected>=0:
		attempted[selected] = true
	return selected
