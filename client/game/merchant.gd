extends RefCounted

const INTERVAL := 10000
const NPC := 6781
const Pickup = preload("res://game/pickup.gd")
static var merchant_core := KtmMerchant.new()
var next := 0
var due := 0
var active := false
var selling := false
var home := {}
var pending := []
var had_items := false
var returning := false
var target := Vector2.INF
var fight := 0
var owner := -1
var next_message := 0
var intro := false
# ktmcore/gameplay: the trip, the sale queue and its checks come from
# ktmcore gameplay/merchant Merchant. The host copies its fields after each
# step and keeps the row snapshots of the queued sales.
var mirror := KtmMerchant.new()

const FIELDS := ["next","due","active","selling","had_items","returning","target","fight","owner","next_message","intro"]

func adopt():
	var value:Dictionary = mirror.state()
	for name in FIELDS:
		set(name,value[name])
	# The core pops sales from the front.
	while pending.size()>value.pending:
		pending.pop_front()

# Run one step in the core and copy its fields back.
func step(method:StringName,args:Array):
	var result = mirror.callv(method,args)
	adopt()
	return result

func track(now:int,mode:int):
	step(&"track",[now,mode])

func start(now:int,settings:Dictionary,goods,map_id:int,point:Vector2,role:=-1) -> bool:
	var started:bool = step(&"start",[now,settings.get(8,false),goods,map_id,point,role])
	if started:
		home = {"map":map_id,"point":point}
	return started

func announce(now:int) -> bool:
	return step(&"announce",[now])

# The NPC the scene found for the sale, or Vector2.INF.
func aim(point:Vector2):
	mirror.aim(point)
	target = point

static func eligible(row:Dictionary,item:Dictionary) -> bool:
	return merchant_core.eligible(row,item)

static func below(score:Dictionary,threshold:int) -> bool:
	return merchant_core.below(score.get("StarLevel"),threshold)

func collect(goods:Array,items:Dictionary,rating:RefCounted,threshold:int,now:int):
	var snapshots := {}
	for row in goods:
		snapshots.get_or_add(row[1],row.duplicate(true))
	var acting := active and not selling
	var queued:Array = mirror.collect(goods,items,rating,threshold,now)
	if acting:
		pending.clear()
		for entry in queued:
			pending.append({"sell":entry[0],"owner":owner,"snapshot":snapshots[entry[0]],"label":entry[1]})
	adopt()

func ready(now:int):
	step(&"ready",[now])

func tick(now:int,settings:Dictionary,goods:Array) -> Dictionary:
	var decided:Dictionary = mirror.tick(now,settings.get(7,false),settings.get(8,false),goods)
	var result := {}
	if decided.has("sell"):
		# Skip the stale sales the core dropped before this one.
		while pending and result.is_empty():
			var order:Dictionary = pending.pop_front()
			if order.sell==decided.sell:
				result = order
	elif decided.has("back"):
		result = {"back":home,"sort":decided.sort}
	if decided.get("disable",false):
		settings[8] = false
	adopt()
	return result

func stop():
	step(&"stop",[])
	pending.clear()
	home = {}
