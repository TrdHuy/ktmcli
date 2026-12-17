extends RefCounted

const INTERVAL := 10000
const NPC := 6781
const Pickup = preload("res://game/pickup.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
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
var mirror := Core.create("gameplay",&"KtmMerchant")

func native() -> bool:
	return mirror!=null and Core.mode("gameplay")=="native"

const FIELDS := ["next","due","active","selling","had_items","returning","target","fight","owner","next_message","intro"]

func core_state() -> Dictionary:
	return mirror.state()

func script_state() -> Dictionary:
	var result := {"pending":pending.size()}
	for name in FIELDS:
		result[name] = get(name)
	return result

func adopt():
	var value:Dictionary = mirror.state()
	for name in FIELDS:
		set(name,value[name])
	# The core pops sales from the front.
	while pending.size()>value.pending:
		pending.pop_front()

# Run one step in the core and keep the script result in compare.
func step(label:String,method:StringName,args:Array,script_call:Callable):
	if not mirror:
		return script_call.call()
	var result = mirror.callv(method,args)
	if native():
		adopt()
		return result
	var expected = script_call.call()
	Core.check("gameplay","merchant "+label,[result,core_state()],[expected,script_state()])
	return expected

func track(now:int,mode:int):
	step("track",&"track",[now,mode],script_track.bind(now,mode))

func start(now:int,settings:Dictionary,goods,map_id:int,point:Vector2,role:=-1) -> bool:
	var started:bool = step("start",&"start",[now,settings.get(8,false),goods,map_id,point,role],
		script_start.bind(now,settings,goods,map_id,point,role))
	if started and native():
		home = {"map":map_id,"point":point}
	return started

func announce(now:int) -> bool:
	return step("announce",&"announce",[now],script_announce.bind(now))

# The NPC the scene found for the sale, or Vector2.INF.
func aim(point:Vector2):
	if mirror:
		mirror.aim(point)
	target = point

static func eligible(row:Dictionary,item:Dictionary) -> bool:
	return Core.route("gameplay",&"KtmMerchant","merchant eligible",func(core): return core.eligible(row,item),
		script_eligible.bind(row,item))

static func below(score:Dictionary,threshold:int) -> bool:
	return Core.route("gameplay",&"KtmMerchant","merchant below",
		func(core): return core.below(score.get("StarLevel"),threshold),script_below.bind(score,threshold))

func collect(goods:Array,items:Dictionary,rating:RefCounted,threshold:int,now:int):
	if not mirror:
		script_collect(goods,items,rating,threshold,now)
		return
	var snapshots := {}
	for row in goods:
		snapshots.get_or_add(row[1],row.duplicate(true))
	var acting := active and not selling
	var queued:Array = mirror.collect(goods,items,rating,threshold,now)
	if native():
		if acting:
			pending.clear()
			for entry in queued:
				pending.append({"sell":entry[0],"owner":owner,"snapshot":snapshots[entry[0]],"label":entry[1]})
		adopt()
		return
	script_collect(goods,items,rating,threshold,now)
	var expected := pending.map(func(order): return [order.sell,order.label])
	Core.check("gameplay","merchant collect",[queued,core_state()],[expected,script_state()])

func ready(now:int):
	step("ready",&"ready",[now],script_ready.bind(now))

func tick(now:int,settings:Dictionary,goods:Array) -> Dictionary:
	if not mirror:
		return script_tick(now,settings,goods)
	var decided:Dictionary = mirror.tick(now,settings.get(7,false),settings.get(8,false),goods)
	if native():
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
	var core_view := [decided.get("sell"),decided.get("back",{}).get("map"),decided.get("sort"),core_state()]
	var expected := script_tick(now,settings,goods)
	Core.check("gameplay","merchant tick",core_view,[expected.get("sell"),expected.get("back",{}).get("map"),
		expected.get("sort"),script_state()])
	return expected

func stop():
	step("stop",&"stop",[],script_stop)
	if native():
		pending.clear()
		home = {}

func script_track(now:int,mode:int):
	if mode!=fight:
		fight = mode
		next = now+INTERVAL

func script_start(now:int,settings:Dictionary,goods,map_id:int,point:Vector2,role:=-1) -> bool:
	if active or not settings.get(8,false) or now<next:
		return false
	next = now+INTERVAL
	if not Pickup.full(goods):
		return false
	home = {"map":map_id,"point":point}
	owner = role
	active = true
	intro = true
	next_message = now
	return true

func script_announce(now:int) -> bool:
	if not active or (selling and not intro) or now<next_message:
		return false
	intro = false
	next_message = now+1000
	return true

static func script_eligible(row:Dictionary,item:Dictionary) -> bool:
	# Slot zero is equipped too. The original >0 test left it exposed.
	return row[3]<0 and row.get(7,0)==0 and row[4]<=0 and item.get("IsEquip",false) and item.BindType<3

static func script_below(score:Dictionary,threshold:int) -> bool:
	return not score.is_empty() and score.StarLevel/2.0<threshold

func script_collect(goods:Array,items:Dictionary,rating:RefCounted,threshold:int,now:int):
	if not active or selling:
		return
	pending.clear()
	for row in goods:
		var item:Dictionary = items.get(str(row[2]),{})
		if script_eligible(row,item):
			var score:Dictionary = rating.calculate(item,row[4],row[14] if row.get(14)!=null else {})
			if script_below(score,threshold):
				pending.append({"sell":row[1],"owner":owner,"snapshot":row.duplicate(true),
					"label":rating.label(item,row[4])})
	script_ready(now)

func script_ready(now:int):
	due = now
	selling = true
	had_items = false

func script_tick(now:int,settings:Dictionary,goods:Array) -> Dictionary:
	if not active or not selling or now<due:
		return {}
	while pending:
		var order:Dictionary = pending.pop_front()
		if order.snapshot not in goods:
			continue
		due = now+1000
		had_items = true
		return order
	var result := {"back":home,"sort":had_items and settings.get(7,false)}
	returning = true
	target = home.point
	# The post-sale guard counts the entire list, including equipped items.
	if goods.size()>=100:
		settings[8] = false
	selling = false
	return result

func script_stop():
	returning = false
	target = Vector2.INF
	active = false
	selling = false
	pending.clear()
	home = {}
	owner = -1
	fight = 0
