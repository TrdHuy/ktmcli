extends RefCounted

const INTERVAL := 10000
const NPC := 6781
var next := 0
var due := 0
var active := false
var selling := false
var home := {}
var pending := []
var had_items := false
var returning := false
var target := Vector2.INF

func start(now:int,settings:Dictionary,goods,map_id:int,point:Vector2) -> bool:
	if active or not settings.get(8,false) or now<next:
		return false
	next = now+INTERVAL
	if not goods is Array:
		return false
	var used := 0
	for row in goods:
		if row[3]<0:
			used += 1
	if used<100:
		return false
	home = {"map":map_id,"point":point}
	active = true
	return true

static func eligible(row:Dictionary,item:Dictionary) -> bool:
	return row[3]<=0 and row[4]<=0 and item.get("IsEquip",false) and item.BindType<3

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
				pending.append(row[1])
	ready(now)

func ready(now:int):
	due = now
	selling = true
	had_items = not pending.is_empty()

func tick(now:int,settings:Dictionary,goods:Array) -> Dictionary:
	if not active or not selling or now<due:
		return {}
	if pending:
		due = now+1000
		return {"sell":pending.pop_front()}
	var result := {"back":home,"sort":had_items and settings.get(7,false)}
	returning = true
	target = home.point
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
