extends RefCounted

const Core = preload("res://infra/network/driver/core_mode.gd")

# One independent display limit per active floating-text prefab.
enum Style { STATUS, TAKEN, CRITICAL, DAMAGE }
const LIMIT_PER_STYLE := 500

var active := [0,0,0,0]
var pending := {}
var last := {}
var flying := []
# ktmcore/gameplay: queues, intervals, pools and flight come from ktmcore
# gameplay/feedback. In native mode the GDScript queues stay empty.
var mirror := Core.create("gameplay",&"KtmHits")

func clear():
	if mirror:
		mirror.clear()
	active.fill(0)
	pending.clear()
	last.clear()
	flying.clear()

# The actor left the scene: drop its queued labels and display interval.
func forget(id:int):
	if mirror:
		mirror.forget(id)
	pending.erase(id)
	last.erase(id)

# Targets with queued labels, in the order they were first queued.
func waiting() -> Array:
	if mirror and Core.mode("gameplay")=="native":
		return mirror.waiting()
	return pending.keys()

# Targets still inside their 100 ms interval, ascending.
func recent() -> Array:
	if mirror and Core.mode("gameplay")=="native":
		return mirror.recent()
	var ids := last.keys()
	ids.sort()
	return ids

func reset_intervals():
	if mirror:
		mirror.reset_intervals()
	last.clear()

func queue(event:Dictionary,point:Vector2):
	if mirror:
		mirror.queue(event,point)
		if Core.mode("gameplay")=="native":
			return
	if not event.show or event.kind not in [1,2,3,4,5]:
		return
	var special := {1:"Né",2:"Hóa giải",3:"Miễn dịch"}
	var row := {"style":Style.STATUS,"point":point,"leader":event.get("leader",false),"monster":event.monster,
		"number":event.kind>=4,"lift":120 if event.monster else 160,
		"text":special.get(event.kind,str(event.amount)),"size":30,"color":Color.WHITE}
	if event.kind>=4:
		if event.taken:
			row.style = Style.TAKEN
			row.color = Color(1,0,0.08880377)
		elif event.kind==5:
			row.style = Style.CRITICAL
			row.color = Color(0.92993367,1,0)
			row.size = 46
		else:
			row.style = Style.DAMAGE
			row.color = Color(1,0.7330102,0)
			row.size = 36
	pending.get_or_add(event.target,[]).append(row)

func advance(now:int,origin:Vector2,hero=null,players:Dictionary={},monsters:Dictionary={},fallen:Dictionary={},turns:Variant=null) -> Array:
	if not mirror:
		return script_advance(now,origin,hero,players,monsters,fallen,turns)
	var labels:Array = mirror.advance(now,origin,hero,players,monsters,fallen,turns)
	if Core.mode("gameplay")=="native":
		flying = labels
		return flying
	var original := script_advance(now,origin,hero,players,monsters,fallen,turns)
	Core.check("gameplay","hits advance",labels,original)
	return original

func script_advance(now:int,origin:Vector2,hero=null,players:Dictionary={},monsters:Dictionary={},fallen:Dictionary={},turns:Variant=null) -> Array:
	for id in last.keys():
		if now-last[id]>=100:
			last.erase(id)
	if turns!=null:
		# A hit may arrive before the population snapshot in the same frame.
		# Discard unknown targets only after that snapshot has been applied.
		for id in pending.keys():
			var first:Dictionary = pending[id][0]
			if first.monster and not monsters.has(id) and not fallen.has(id):
				pending.erase(id)
	for id in (pending.keys() if turns==null else turns):
		if not pending.has(id):
			continue
		if now-last.get(id,-100)<100:
			continue
		var row:Dictionary = pending[id].pop_front()
		last[id] = now
		if pending[id].is_empty():
			pending.erase(id)
		# A full pool consumes this attempt and the actor's 100 ms interval.
		if active[row.style]>=LIMIT_PER_STYLE:
			continue
		active[row.style] += 1
		# Read the actor once, when this individual label starts moving.
		if row.leader and hero is Vector2:
			row.point = hero
		elif row.monster:
			row.point = monsters.get(id,fallen.get(id,{})).get("point",row.point)
		elif players.has(id):
			row.point = players[id].point
		row.start = now
		flying.append(row)
	for i in range(flying.size()-1,-1,-1):
		var row:Dictionary = flying[i]
		if now-row.start>=1500:
			active[row.style] -= 1
			flying.remove_at(i)
		else:
			row.screen = origin+row.point*Vector2(1,-1)-Vector2(0,row.lift+(now-row.start)/15.0)
	return flying
