extends RefCounted

const Tab = preload("res://infra/network/driver/welfare.gd")
const CODES := [637,541,543,553,634,850]
var tabs := {}
var dismiss := false
var replied := 0
var waiting := 0

func clear():
	for tab in tabs.values():
		tab.clear()
	tabs.clear()
	dismiss = false
	replied = 0
	waiting = 0

func request(intent:Dictionary,role:int) -> Array:
	if intent.action=="close":
		clear()
		return []
	var code:int = intent.kind
	if code not in CODES:
		return []
	if intent.action=="open":
		if tabs.has(code):
			return []
		tabs[code] = Tab.new()
		waiting = code
	if not tabs.has(code):
		return []
	return tabs[code].request(intent,role)

func receive(code:int,body:PackedByteArray,level:int,tips:Array,now:int=Time.get_ticks_msec()):
	var category := code if code in CODES else code-1
	if not tabs.has(category) or dismiss:
		return
	var tab = tabs[category]
	if code==category:
		if waiting==code:
			replied = code
			waiting = 0
		tab.pending = {}
	tab.receive(code,body,level,tips,now)
	if code!=category:
		return
	if code==850 and not tab.pending:
		tab.monthly.data = {}
		tab.monthly.selected = -1
		tab.pending = {"kind":850,"empty_month":true}
		return
	var overview:Dictionary = tab.pending.get("overview",{})
	if not tab.pending or overview.get("invalid",false):
		tips.append("Có lỗi khi tải dữ liệu, hãy thông báo với hỗ trợ!")
		dismiss = true
	elif overview.get("invalid_total",false):
		tips.append("Có lỗi khi tải dữ liệu phúc lợi nạp thẻ, hãy báo hỗ trợ để được trợ giúp!")
		dismiss = true

func snapshot(now:int=Time.get_ticks_msec(),delta:float=-1.0) -> Dictionary:
	# Hidden tabs stay alive. Advance all timers once even when several replies
	# arrive together, then publish them in the same frame.
	if dismiss:
		clear()
		return {"dismiss":true,"kind":0}
	var updates := []
	for tab in tabs.values():
		var result:Dictionary = tab.snapshot(now,delta)
		if result:
			updates.append(result)
	if updates.size()>1:
		return {"updates":updates,"kind":updates.back().kind}
	return updates[0] if updates else {}
