extends RefCounted

const INTERVAL := 10000
const NPC := 6781
const Pickup = preload("res://game/pickup.gd")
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

func track(now:int,mode:int):
	if mode!=fight:
		fight = mode
		next = now+INTERVAL

func start(now:int,settings:Dictionary,goods,map_id:int,point:Vector2,role:=-1) -> bool:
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

func announce(now:int) -> bool:
	if not active or (selling and not intro) or now<next_message:
		return false
	intro = false
	next_message = now+1000
	return true

static func eligible(row:Dictionary,item:Dictionary) -> bool:
	# Slot zero is equipped too. The original >0 test left it exposed.
	return row[3]<0 and row.get(7,0)==0 and row[4]<=0 and item.get("IsEquip",false) and item.BindType<3

static func below(score:Dictionary,threshold:int) -> bool:
	return not score.is_empty() and score.StarLevel/2.0<threshold

func collect(goods:Array,items:Dictionary,rating:RefCounted,threshold:int,now:int):
	if not active or selling:
		return
	pending.clear()
	for row in goods:
		var item:Dictionary = items.get(str(row[2]),{})
		if eligible(row,item):
			var score:Dictionary = rating.calculate(item,row[4],row[14] if row.get(14)!=null else {})
			if below(score,threshold):
				pending.append({"sell":row[1],"owner":owner,"snapshot":row.duplicate(true),
					"label":rating.label(item,row[4])})
	ready(now)

func ready(now:int):
	due = now
	selling = true
	had_items = false

func tick(now:int,settings:Dictionary,goods:Array) -> Dictionary:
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

func stop():
	returning = false
	target = Vector2.INF
	active = false
	selling = false
	pending.clear()
	home = {}
	owner = -1
	fight = 0
