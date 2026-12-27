extends "welfare.gd"

const Monthly = preload("monthly.gd")
const Bonuses = preload("bonuses.gd")
const LAYOUTS := {541:"every_day_on_line_event",543:"seven_days_login",553:"total_day_login_series",634:"level_up_gift_config"}
var bridge:RefCounted
var awake := false
var loaded := false
var rolling := false
var shown_level := 0

func _init(kind:int):
	category = kind
	bridge = ClassDB.instantiate(&"KtmActivityCodec" if kind in [637,850] else &"KtmWelfare")

func request(intent:Dictionary,role:int) -> Array:
	if category==850:
		if monthly.data:
			return bridge.card_request(intent.action,intent.get("id",0),role)
		return []
	if category==637:
		# The claim names both the activity and the reward, not just its ID.
		return super.request(intent,role)
	if category==541 and intent.action=="claim":
		# Mốc vừa đủ giờ chỉ có trong bản đã gửi cho bảng, lõi C++ chưa biết.
		return [542,str(role)] if not rolling and shown.get("rows",[]).any(func(row): return row.state==1) else []
	if intent.action=="claim":
		return bridge.claim(role,intent.get("id",0))
	return []

func receive(code:int,body:PackedByteArray,level:int,tips:Array,now:int=Time.get_ticks_msec()):
	if category==850:
		card(code,body,tips)
		return
	if category==637:
		bonus(code,body,tips)
		return
	if code==category:
		var data = Proto.decode(LAYOUTS[code],Proto.unwrap(body))
		if not data:
			return
		if code in [541,543]:
			bridge.daily(code,data,now)
			days = data[4]
		else:
			bridge.milestones(code,data,level)
			shown_level = level
		# The tab owner checks for a successful load before the first tick.
		pending = {"kind":category}
		loaded = true
		awake = true
	elif not loaded:
		# A late acknowledgement can follow a close/reopen before the new
		# list arrives. No core page has been initialized for this tab yet.
		super.receive(code,body,level,tips,now)
	elif category in [541,543]:
		var reply := body.get_string_from_utf8()
		if reply.get_slice_count(":")==5 and reply.get_slice(":",1)!="1":
			refuse()
			return
		bridge.roll(steady(reply),now)
		received_ms = now
		awake = true
	else:
		var result = bridge.reward(body.get_string_from_utf8())
		if result==1:
			shown_level = level
			awake = true
		elif result!=null:
			# Error messages are localized by the host. No rows change on failure.
			super.receive(code,body,level,tips,now)

func snapshot(now:int=Time.get_ticks_msec(),delta:float=-1.0) -> Dictionary:
	if category in [637,850] or not loaded:
		return super.snapshot(now,delta)
	if not awake:
		return ripen(now)
	pending = {}
	var view:Dictionary = bridge.snapshot(now,delta)
	if view:
		if category==541:
			if view.rolling and shown:
				view.merge({"record":shown.record,"received_ms":shown.received_ms,"rows":shown.rows},true)
			elif rolling:                                    # số giây trong trả lời tính tới lúc trả lời, trước khi quay
				view.received_ms = received_ms
			shown = view
		rolling = view.get("rolling",false)
		if category==634:
			# A level change can arrive between the list and a claim response.
			view.record = shown_level
	awake = rolling
	return view if view else take_refusal()

func bonus(code:int,body:PackedByteArray,tips:Array):
	if code==637:
		var data = Proto.decode("rechage_acitivty",Proto.unwrap(body))
		if not data:
			rows = []
			pending = {"overview":{"invalid":true}}
			return
		var view:Array = bridge.bonuses(data)
		rows = view[0]
		pending = {"overview":view[1]}
	else:
		var result:Array = bridge.bonus_update(body.get_string_from_utf8(),rows)
		if result[1]!=null:
			Bonuses.apply([],body,tips)
		if not result[0]:
			return
	pending.kind = category
	pending.rows = rows.duplicate(true)

func card(code:int,body:PackedByteArray,tips:Array):
	pending = {}
	if code==850:
		var data = Proto.decode("yue_ka_data",Proto.unwrap(body))
		rows = bridge.card_load(data) if data else []
		if not rows:
			return
		monthly.data = data
	else:
		if not monthly.data:
			return
		var reply:Array = bridge.card_reply(body.get_string_from_utf8())
		if not reply:
			return
		var error:int = reply[0]
		if error>0 and error<Monthly.ERRORS.size():
			tips.append(Monthly.ERRORS[error])
		rows = reply[1]
	pending = {"refresh":code==850,"kind":850,"rows":rows,"owned":monthly.data[1],
		"remaining":monthly.data[4],"credit":monthly.data[6],"slogan":monthly.data[7]}
