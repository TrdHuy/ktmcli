extends RefCounted

const Registry = preload("res://game/actors/scene_objects.gd")

const Intervals = preload("res://game/combat_intervals.gd")

const Auto = preload("res://game/automation.gd")
static var pickup_core := KtmPickup.new()
var check_at := 0
var reset_at := 0
var attempted := {}
# ktmcore/gameplay: the scan clock, the attempted packs and the choice come
# from ktmcore gameplay/pickup Pickup. The host keeps copies of its fields.
var mirror := KtmPickup.new()

func adopt():
	var value:Dictionary = mirror.state()
	check_at = value.check_at
	reset_at = value.reset_at
	attempted.clear()
	for id in value.attempted:
		attempted[id] = true

# Scene changes forget the packs tried so far.
func clear_attempted():
	mirror.clear_attempted()
	attempted.clear()

func refresh(now:int):
	mirror.refresh(now)
	adopt()

# [id, item, x, y, stars]
static func drop_row(row:Dictionary) -> Array:
	return [row.get(2,-1),row[5],row.get(3,0),row.get(4,0),row.get(10,0)]

static func accepts(row:Dictionary,item:Dictionary,options:Dictionary) -> bool:
	return pickup_core.accepts(drop_row(row),item.get("IsEquip",false),options)

static func full(goods) -> bool:
	return pickup_core.full(goods)

func choose(now:int,hero:Vector2,drops:Dictionary,items:Dictionary,goods,options:Dictionary,fighting:bool,idle:bool,order:Variant=null) -> int:
	var rows := []
	var equipment := PackedInt64Array()
	for row in Registry.matches(Registry.Kind.DROP,Registry.Family.GOODS,drops,order):
		rows.append(drop_row(row))
		if items.get(str(row[5]),{}).get("IsEquip",false):
			equipment.append(row[5])
	var selected:int = mirror.choose(now,hero,rows,equipment,goods,options,fighting,idle)
	adopt()
	return selected
