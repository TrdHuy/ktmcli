extends RefCounted

const OPEN := 1
const CLOSED := 3

static var core:RefCounted

static func bridge() -> RefCounted:
	if not core:
		core = KtmCalendar.new()
	return core

static func definition(item:Dictionary,context:Dictionary) -> Dictionary:
	var copy := item.duplicate()
	copy.eligible = preload("res://game/bag_items.gd").eligible(item,context)
	return copy

static func listing(activity:Dictionary,now_ms:int) -> Dictionary:
	var extension := bridge()
	return extension.listing(activity,now_ms)

static func warning(activity:Dictionary,level:int,can_move:bool) -> String:
	var extension := bridge()
	return extension.warning(activity,level,can_move)

static func preview(id:int,item:Dictionary,icons:Dictionary,context:Dictionary) -> Dictionary:
	var extension := bridge()
	return extension.preview(id,definition(item,context),icons,context.get("fallback_icon",[]))

static func day(schedule:Dictionary,selected:int,now_ms:int,level:int,items:Dictionary,icons:Dictionary,context:Dictionary) -> Dictionary:
	var extension := bridge()
	var catalog := {}
	for activity in schedule.values():
		for raw in activity.ItemReward:
			var id := int(raw)
			if catalog.has(id):
				continue
			var item:Dictionary = items.get(str(id),{})
			if item:
				catalog[id] = definition(item,context)
	return extension.day(schedule.values(),selected,now_ms,level,catalog,icons,context.get("fallback_icon",[]))
