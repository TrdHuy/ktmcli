extends RefCounted

var pending := {}
var last := {}
var flying := []

func clear():
	pending.clear()
	last.clear()
	flying.clear()

func queue(event:Dictionary,point:Vector2):
	if not event.show or event.kind not in [1,2,3,4,5]:
		return
	var special := {1:"Né",2:"Hóa giải",3:"Miễn dịch"}
	var row := {"point":point,"leader":event.get("leader",false),"monster":event.monster,
		"number":event.kind>=4,"lift":120 if event.monster else 160,
		"text":special.get(event.kind,str(event.amount)),"size":30,"color":Color.WHITE}
	if event.kind>=4:
		if event.taken:
			row.color = Color(1,0,0.08880377)
		elif event.kind==5:
			row.color = Color(0.92993367,1,0)
			row.size = 46
		else:
			row.color = Color(1,0.7330102,0)
			row.size = 36
	pending.get_or_add(event.target,[]).append(row)

func advance(now:int,origin:Vector2,hero=null,players:Dictionary={},monsters:Dictionary={},fallen:Dictionary={}) -> Array:
	for id in last.keys():
		if now-last[id]>=100:
			last.erase(id)
	for id in pending.keys():
		if now-last.get(id,-100)<100:
			continue
		var row:Dictionary = pending[id].pop_front()
		# Read the actor once, when this individual label starts moving.
		if row.leader and hero is Vector2:
			row.point = hero
		elif row.monster:
			row.point = monsters.get(id,fallen.get(id,{})).get("point",row.point)
		elif players.has(id):
			row.point = players[id].point
		row.start = now
		flying.append(row)
		last[id] = now
		if pending[id].is_empty():
			pending.erase(id)
	for i in range(flying.size()-1,-1,-1):
		var row:Dictionary = flying[i]
		if now-row.start>=1500:
			flying.remove_at(i)
		else:
			row.screen = origin+row.point*Vector2(1,-1)-Vector2(0,row.lift+(now-row.start)/15.0)
	return flying
