extends RefCounted

const Activity = preload("activity.gd")
const Proto = preload("proto.gd")
var category := 0
var replied := 0
var rows := []
var hint_steps := {}
var pending := {}
# Máy chủ từ chối trao quà (túi thiếu ô trống...): báo cho bảng mở lại nút Nhận.
var refused := {}
var roll := {}
var page := {}
var received_ms := 0
# Số ngày đăng nhập liên tiếp lúc mở bảng.
var days := 0
# Bản gần nhất đã gửi cho bảng ở thẻ Online ngày và Đăng nhập.
var shown := {}
var monthly = preload("monthly.gd").new()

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
	refused = {}
	shown = {}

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
		received_ms = roll.start                          # số giây trong trả lời tính tới lúc trả lời, trước khi quay
		page[4] = roll.record
		page[5] = roll.step
		for row in rows:
			if row.id==roll.step:
				row.goods = roll.goods
		roll = {}
		refresh()
	if not pending:
		return ripen(now)
	var value := pending
	pending = {}
	if category==541:
		shown = value
	return value

# Đang mở bảng mà online đủ giờ: mở quà của mốc kế, không chờ mở lại bảng (KiemTheMobile#358). Đang quay hoặc còn quà
# chưa nhận thì giữ nguyên, nên một lần bấm Nhận đang chờ trả lời không bị mở lại nút.
func ripen(now:int) -> Dictionary:
	if category!=541 or not shown.get("open",false) or shown.rolling or shown.rows.any(func(row): return row.state==1):
		return take_refusal()
	@warning_ignore("integer_division")
	var passed:int = (now-shown.received_ms)/1000
	var next = null
	for row in shown.rows:
		if row.id>shown.step and shown.record+passed>row.threshold and (next==null or row.id<next.id):      # server cũng so lớn hơn
			next = row
	if next==null:
		return take_refusal()
	shown = shown.duplicate(true)
	for row in shown.rows:
		if row.id==next.id:
			row.state = 1
	shown.merge({"record":shown.record+passed,"received_ms":shown.received_ms+passed*1000,"refresh":false},true)
	if page:
		rows = shown.rows.duplicate(true)
		received_ms = shown.received_ms
		page[4] = shown.record
	return shown

func refuse(id:=0):
	refused = {"kind":category,"refused":id}

func take_refusal() -> Dictionary:
	var value := refused
	refused = {}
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

func receive(code:int,body:PackedByteArray,level:int,tips:Array,now:int=Time.get_ticks_msec()):
	const Bonuses = preload("bonuses.gd")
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
		var flags:Array = [data[5]] if code==553 else (data[2] if data[2] else [])
		var progress:int = data[4] if code==553 else level
		if data[1]:
			for row in data[1]:
				var position := rows.size()+1
				var eligible:bool = progress>=row[2]
				if eligible and flags and not Activity.flagged(flags,Activity.reward_bit(position,code==634,true)):
					hint_steps[position] = true
				var status := 0
				if eligible and row[1]>=0:
					status = 2 if Activity.flagged(flags,Activity.reward_bit(row[1],code==634,false)) else 1
				var goods := PackedStringArray()
				for pair in Activity.items(row[3] if row[3] else ""):
					goods.append("%d,%d"%pair)
				rows.append({"id":row[1],"threshold":row[2],"goods":"|".join(goods),"state":status})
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
			if result not in [-2,-103]:                      # hai mã này là đã nhận rồi, nút Nhận khóa luôn
				refuse(values[1].to_int())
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

# Nhận quà không đổi số ngày. Máy chủ bản cũ trả lời bằng số thật, còn lúc mở bảng gửi số thật cộng 1, nên giữ số lúc mở bảng.
func steady(reply:String) -> String:
	var fields := reply.split(":")
	if category==543 and fields.size()==5:
		fields[3] = str(days)
	return ":".join(fields)

func daily(code:int,body:PackedByteArray,now:int):
	if code==category:
		var online := code==541
		var data = Proto.decode("every_day_on_line_event" if online else "seven_days_login",Proto.unwrap(body))
		if not data:
			return
		page = data
		days = data[4]
		received_ms = now
		rows = []
		roll = {}
		var history:String = data[6] if data[6] else ""
		var steps = data[3] if online else data[1]
		if data[2 if online else 3] and steps:
			for step in steps:
				var id:int = step[1 if online else 2]
				var threshold:int = step[2 if online else 3]
				if not online:
					id = threshold
				var prizes = step[3 if online else 1]
				var labels := PackedStringArray()
				var saved := Activity.received(history,id)
				if id<=data[5] and saved[0]:
					labels.append("%d,%d"%[saved[1],saved[2]])
				elif prizes:
					for prize in prizes:
						labels.append("%d,%d"%[prize[1],prize[2]])
				rows.append({"id":id,"threshold":threshold,"goods":"|".join(labels),"state":0})
		refresh()
	elif code==category+1 and page and not roll:
		var fields := steady(body.get_string_from_utf8()).split(":")
		if fields.size()==5 and fields[1]!="1":
			refuse()
			return
		if fields.size()!=5 or not fields[2].is_valid_int() or not fields[3].is_valid_int():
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
	if rows:
		if category==541:
			next = Activity.online(page,received_ms,received_ms).current
		else:
			var weekly := Activity.week(page)
			if weekly.info:
				next = weekly.info[3]
	for row in rows:
		row.state = 2 if row.id<=page[5] else int(row.id==next and next!=-1)
	publish_daily()
