extends RefCounted

const Dates = preload("res://game/math/values.gd")
static var bag_core := KtmBag.new()
const ACTIONS := ["equip","use","discard","split","share"]
const LABELS := {"equip":"Trang bị","use":"Sử dụng","discard":"Vứt bỏ","split":"Tách","share":"Quảng bá"}

# ktmcore/scene: eligibility, lifetime text and each cell's flags, actions and
# request snapshot come from ktmcore state/inventory. Icons and dates stay here.
static func eligible(item:Dictionary,context:Dictionary) -> bool:
	return bag_core.eligible(item,context)

static func duration(seconds:int) -> String:
	return bag_core.duration(seconds)

static func decorate(data:Dictionary,items:Dictionary,context:Dictionary) -> Dictionary:
	var now:int = context.get("now",Dates.milliseconds(Time.get_datetime_string_from_system(false)))
	for cell in data.slots.values():
		var row:Dictionary = cell.source
		var item:Dictionary = items[str(row[2])]
		if cell.icon.is_empty():
			cell.icon = context.get("fallback_icon",[])
		var units := int(cell.get("units",0))
		cell.merge(core_cell(row,item,context,units),true)
		var end := Dates.milliseconds(row[6]) if row.get(6) else 0
		cell.duration = duration((end-now)/1000) if end>now else ""
	return data

static func core_cell(row:Dictionary,item:Dictionary,context:Dictionary,units:int) -> Dictionary:
	var value:Dictionary = bag_core.decorate(row,item,context,units)
	var actions := []
	for action in value.actions:
		var op:String = ACTIONS[action]
		actions.append({"label":LABELS[op],"intent":{"op":"bag_action","action":op,"item":value.snapshot}})
	return {"equip":value.equip,"usable":value.usable,"blocked":value.blocked,"unbound":value.unbound,
		"strong":value.strong,"tier":value.tier,"actions":actions}
