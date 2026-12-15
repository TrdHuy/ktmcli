extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
var category := 0
var replied := 0
var rows := []
var hint_steps := {}
var pending := {}
var roll := {}
var page := {}
var received_ms := 0
var monthly = preload("res://infra/network/driver/monthly.gd").new()

func clear():
	monthly.data = {}
	monthly.selected = -1
	category = 0
	replied = 0
	hint_steps.clear()
	roll = {}
	page = {}
	rows = []
	pending = {}

func snapshot(now:int=Time.get_ticks_msec(),delta:float=-1.0) -> Dictionary:
	if roll:
		# Start waiting after publishing the first frame. Live updates use
		# scaled frame time, while explicit timestamp replays supply no delta.
		if delta<0:
			roll.elapsed = (now-roll.start)/1000.0
		elif roll.published:
			roll.elapsed += delta
		roll.published = true
	if roll and Vector2(roll.elapsed,0).x>=7.0:
		received_ms = now
		page[4] = roll.record
		page[5] = roll.step
		for row in rows:
			if row.id==roll.step:
				row.goods = roll.goods
		roll = {}
		refresh()
	var value := pending
	pending = {}
	return value

func request(intent:Dictionary,role:int) -> Array:
	if intent.action=="close":
		clear()
	elif intent.action=="open" and intent.kind in [541,543,553,634,637,850]:
		clear()
		category = intent.kind
		rows = []
		return [category,str(role)]
	elif category==850 and intent.kind==850:
		return monthly.request(intent,role)
	elif intent.action=="claim" and category==intent.kind and not roll:
		if category in [541,543]:
			for row in rows:
				if row.state==1:
					return [category+1,str(role)]
			return []
		for row in rows:
			if row.id==intent.id and row.state==1:
				if category==637:
					if row.activity!=intent.activity:
						continue
					return [638,"%d:%d:%d"%[role,row.activity,row.id]]
				return [category+1,"%d:%d"%[role,row.id]]
	return []

static func state(kind:int,row:Dictionary,data:Dictionary,level:int) -> int:
	var id:int = row[1]
	if id<0 or row[2]>(data[4] if kind==553 else level):
		return 0
	if kind==553:
		return 2 if data[5] & (1<<mini(id,31)) else 1
	var bit := id*2+1
	var word := bit>>5
	return 2 if data[2] and word<data[2].size() and (data[2][word] & (1<<(bit%32))) else 1

func receive(code:int,body:PackedByteArray,level:int,tips:Array,now:int=Time.get_ticks_msec()):
	const Bonuses = preload("res://infra/network/driver/bonuses.gd")
	if code==category:
		replied = code
	if category==850:
		pending = monthly.update(code,body,tips)
		return
	if category==637:
		if code==637:
			# The overview belongs to 637. A 638 reply affects only the rows.
			pending["overview"] = {}
			rows = Bonuses.decode(body,pending["overview"])
		elif code!=638 or not Bonuses.apply(rows,body,tips):
			return
		pending["kind"] = category
		pending["rows"] = rows.duplicate(true)
		return
	if category==0:
		return
	if category in [541,543]:
		daily(code,body,now)
		return
	if code==category:
		var layout := "total_day_login_series" if code==553 else "level_up_gift_config"
		var data = Proto.decode(layout,Proto.unwrap(body))
		if not data:
			return
		page = data
		rows = []
		hint_steps.clear()
		if data[1]:
			for row in data[1]:
				# The badge uses the 1-based position, not the configured reward ID.
				var position := rows.size()+1
				if (code!=634 or data[2]!=null) and state(code,{1:position,2:row[2]},data,level)==1:
					hint_steps[position] = true
				rows.append({"id":row[1],"threshold":row[2],"goods":row[3] if row[3] else "","state":state(code,row,data,level)})
	elif code==category+1:
		var values := body.get_string_from_utf8().split(":")
		var index := 2 if code==554 else 0
		if values.size()!=(3 if code==554 else 2) or not values[1].is_valid_int() or not values[index].is_valid_int():
			return
		var result := values[index].to_int()
		if result!=1:
			var messages := {-101:"Cấp độ của bạn chưa đủ để nhận quà phúc lợi này.",-103:"Bạn đã nhận quà ở mốc này rồi, không thể nhận thêm.",-2:"Bạn đã nhận thưởng mốc này rồi!",-3:"Có lỗi khi nhận thưởng!"}
			if messages.has(result):
				tips.append(messages[result])
			return
		hint_steps.erase(values[1].to_int())
		for row in rows:
			if row.id==values[1].to_int():
				row.state = 2
				break
	else:
		return
	pending = {"kind":category,"rows":rows.duplicate(true),"hint":not hint_steps.is_empty(),
		"record":level if category==634 else page.get(4,0),"open":category==634 or page.get(3,false),"refresh":code==category}

func daily(code:int,body:PackedByteArray,now:int):
	if code==category:
		var online := code==541
		var data = Proto.decode("every_day_on_line_event" if online else "seven_days_login",Proto.unwrap(body))
		if not data:
			return
		page = data
		received_ms = now
		rows = []
		roll = {}
		var history = data[6].split("|") if data[6] else []
		var steps = data[3] if online else data[1]
		if data[2 if online else 3] and steps:
			for step in steps:
				var id:int = step[1 if online else 2]
				var threshold:int = step[2 if online else 3]
				if not online:
					id = threshold
				var prizes = step[3 if online else 1]
				var labels := PackedStringArray()
				var saved:PackedStringArray = history[id].split(",") if id>=0 and id<history.size() else PackedStringArray()
				if id<=data[5] and saved.size()==2 and saved[0].is_valid_int() and saved[1].is_valid_int():
					labels.append(history[id])
				elif prizes:
					for prize in prizes:
						labels.append("%d,%d"%[prize[1],prize[2]])
				rows.append({"id":id,"threshold":threshold,"goods":"|".join(labels),"state":0})
		refresh()
	elif code==category+1 and page and not roll:
		var fields := body.get_string_from_utf8().split(":")
		if fields.size()!=5 or fields[1]!="1" or not fields[2].is_valid_int() or not fields[3].is_valid_int():
			return
		var goods := fields[4].split(",")
		if goods.size()<2 or not goods[0].is_valid_int() or not goods[1].is_valid_int():
			return
		roll = {"start":now,"elapsed":0.0,"published":false,"record":fields[3].to_int(),"step":fields[2].to_int(),"goods":fields[4]}
		publish_daily()

func publish_daily():
	pending = {"open":page[2 if category==541 else 3],"kind":category,"rows":rows.duplicate(true),"record":page[4],"step":page[5],"received_ms":received_ms,
		"rolling":not roll.is_empty(),"roll_id":roll.get("step",-1),"prize":roll.get("goods","")}

func refresh():
	var next := -1
	for row in rows:
		row.state = 2 if row.id<=page[5] else 0
		if row.state==2 or page[4]<=row.threshold:
			continue
		if category==543 and row.id==page[5]+1:
			next = row.id
		elif category==541 and row.id<=rows.size() and (next==-1 or row.id<next):
			next = row.id
	for row in rows:
		if row.id==next and next!=-1:
			row.state = 1
	publish_daily()
