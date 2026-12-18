extends RefCounted

const Registry = preload("res://game/actors/scene_objects.gd")

const Intervals = preload("res://game/combat_intervals.gd")

const Auto = preload("res://game/automation.gd")
const SCAN_MS := Intervals.DROP
const PAUSE_MS := Intervals.LOOP*2
var check_at := 0
var reset_at := 0
var attempted := {}

func refresh(now:int):
	if now>=reset_at:
		attempted.clear()
		reset_at = now+Intervals.CLEAR_DROPS

static func accepts(row:Dictionary,item:Dictionary,options:Dictionary) -> bool:
	if Auto.crystal_level(row[5])>0:
		return options[3] and Auto.crystal_allowed(row[5],options[4])
	if item.get("IsEquip",false):
		return options[5] and row.get(10,0)>options[6]
	return options[10]

static func full(goods) -> bool:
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
	# The standalone walk-by coroutine is disabled. Only combat polls for drops.
	if fighting:
		refresh(now)
	if not fighting or not idle or now<check_at or not options[1]:
		return -1
	check_at = now+SCAN_MS
	if drops.is_empty() or full(goods) or options[2]<0:
		return -1
	var selected := -1
	var best := INF
	var radius_sq := float(options[2])*float(options[2])
	for row in Registry.matches(Registry.Kind.DROP,Registry.Family.GOODS,drops,order):
		var distance := hero.distance_squared_to(Vector2(row[3],row[4]))
		if distance<=radius_sq and distance<best and accepts(row,items.get(str(row[5]),{}),options):
			selected = row[2]
			best = distance
	# The reference records IDs but never filters by them. A pack still
	# on the ground can be retried on the next 500 ms scan.
	if selected>=0:
		attempted[selected] = true
	return selected
