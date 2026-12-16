extends RefCounted

const JOIN := 0
const OPEN := 1
const ENDED := 2
const CLOSED := 3

static var mode := str(ProjectSettings.get_setting("ktmcore/calendar","script"))
static var core:RefCounted
static var mismatches := 0

static func bridge() -> RefCounted:
	if not core and mode in ["compare","native"]:
		if ClassDB.class_exists(&"KtmCalendar"):
			core = ClassDB.instantiate(&"KtmCalendar") as RefCounted
		else:
			push_error("KTM_CALENDAR missing extension")
	return core

static func compare(operation:String,actual,expected):
	if actual!=expected:
		mismatches += 1
		push_error("KTM_CALENDAR mismatch "+operation)

static func definition(item:Dictionary,context:Dictionary) -> Dictionary:
	var copy := item.duplicate()
	copy.eligible = preload("res://game/bag_items.gd").eligible(item,context)
	return copy

static func listing(activity:Dictionary,now_ms:int) -> Dictionary:
	var extension := bridge()
	if not extension:
		return script_listing(activity,now_ms)
	var actual:Dictionary = extension.listing(activity,now_ms)
	if mode=="native":
		return actual
	var expected := script_listing(activity,now_ms)
	compare("listing",actual,expected)
	return expected

static func script_listing(activity:Dictionary,now_ms:int) -> Dictionary:
	var minute_of_day := int(now_ms/60000.0)%1440
	var hour := floori(minute_of_day/60.0)
	var minute := minute_of_day%60
	var status:int = activity.State
	var labels := PackedStringArray()
	var remaining := []
	var first := -1
	var later := false
	if activity.Time==null:
		return {"state":status,"all":"Toàn ngày","next":"Toàn ngày"}
	for slot in activity.Time:
		var h := int(slot.Hour)
		var m := int(slot.Minute)
		var label := "%02d:%02d"%[h,m]
		labels.append(label)
		if h==hour and first==-1:
			first = m
		if h>hour:
			later = true
		if (h*60+m)*60000>=now_ms%86400000:
			remaining.append(label)
	if status!=CLOSED:
		if activity.Time.is_empty():
			status = JOIN
		elif first<0:
			status = JOIN if later else ENDED
		elif minute<=first:
			status = JOIN
		elif minute-first>=5 and minute-first<10:
			status = OPEN
		elif minute-first>10:
			status = ENDED
	remaining.sort()
	return {"state":status,"all":", ".join(labels),"next":", ".join(remaining.slice(0,2))}

static func warning(activity:Dictionary,level:int,can_move:bool) -> String:
	var extension := bridge()
	if not extension:
		return script_warning(activity,level,can_move)
	var actual:String = extension.warning(activity,level,can_move)
	if mode=="native":
		return actual
	var expected := script_warning(activity,level,can_move)
	compare("warning",actual,expected)
	return expected

static func script_warning(activity:Dictionary,level:int,can_move:bool) -> String:
	if int(activity.ID)==5 and level<int(activity.LevelJoin):
		return "Bạch Hổ Đường yêu cầu cấp %d!"%activity.LevelJoin
	if activity.MsgTips:
		return activity.MsgTips
	return "" if can_move else "Bạn đang bị trạng thái khống chế, không thể di chuyển!"

static func preview(id:int,item:Dictionary,icons:Dictionary,context:Dictionary) -> Dictionary:
	var extension := bridge()
	if not extension:
		return script_preview(id,item,icons,context)
	var actual:Dictionary = extension.preview(id,definition(item,context),icons,context.get("fallback_icon",[]))
	if mode=="native":
		return actual
	var expected := script_preview(id,item,icons,context)
	compare("preview",actual,expected)
	return expected

static func script_preview(id:int,item:Dictionary,icons:Dictionary,context:Dictionary) -> Dictionary:
	var source := {1:0,2:id,3:0,4:0,5:"",6:"",7:0,8:"",9:1,10:0,11:0,12:100,13:int(item.get("Series",0)),14:{}}
	var key:String = item.get("IconBundleDir","")+"/"+item.get("Icon","")
	var gear:bool = item.get("IsEquip",false)
	return {"source":source,"name":item.Name,"id":id,"count":1,"equip":gear,"unbound":not gear,
		"strong":100 if gear else -1,"icon":icons.get(key,context.get("fallback_icon",[])),
		"blocked":gear and not preload("res://game/bag_items.gd").eligible(item,context)}

static func day(schedule:Dictionary,selected:int,now_ms:int,level:int,items:Dictionary,icons:Dictionary,context:Dictionary) -> Dictionary:
	var extension := bridge()
	if not extension:
		return script_day(schedule,selected,now_ms,level,items,icons,context)
	var catalog := {}
	for activity in schedule.values():
		for raw in activity.ItemReward:
			var id := int(raw)
			if catalog.has(id):
				continue
			var item:Dictionary = items.get(str(id),{})
			if item:
				catalog[id] = definition(item,context)
	var actual:Dictionary = extension.day(schedule.values(),selected,now_ms,level,catalog,icons,context.get("fallback_icon",[]))
	if mode=="native":
		return actual
	var expected := script_day(schedule,selected,now_ms,level,items,icons,context)
	compare("day",actual,expected)
	return expected

static func script_day(schedule:Dictionary,selected:int,now_ms:int,level:int,items:Dictionary,icons:Dictionary,context:Dictionary) -> Dictionary:
	var weekday := selected if selected else 2+floori(now_ms/86400000.0)%7
	var entries := []
	for activity in schedule.values():
		if not activity.DayOfWeek.any(func(value): return int(value)==weekday):
			continue
		var timing := script_listing(activity,now_ms)
		var rewards := []
		for raw in activity.ItemReward:
			var id := int(raw)
			var item:Dictionary = items.get(str(id),{})
			if item:
				rewards.append(script_preview(id,item,icons,context))
		entries.append({"id":int(activity.ID),"name":activity.ActivityName,"time":timing.next,"level":int(activity.LevelJoin),
			"rewards":rewards,"map":int(activity.MapCode),"npc":int(activity.NPCID),"state":timing.state})
	return {"level":level,"day":weekday,"entries":entries}
