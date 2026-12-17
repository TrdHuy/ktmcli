extends RefCounted

const Inventory = preload("res://game/inventory.gd")
const Details = preload("res://game/item_details.gd")
const Dates = preload("res://game/math/values.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
const ACTIONS := ["equip","use","discard","split","share"]
const LABELS := {"equip":"Trang bị","use":"Sử dụng","discard":"Vứt bỏ","split":"Tách","share":"Quảng bá"}

# ktmcore/scene: eligibility, lifetime text and each cell's flags, actions and
# request snapshot come from ktmcore state/inventory. Icons and dates stay here.
static func eligible(item:Dictionary,context:Dictionary) -> bool:
	return Core.route("scene",&"KtmBag","eligible",func(core): return core.eligible(item,context),script_eligible.bind(item,context))

static func duration(seconds:int) -> String:
	return Core.route("scene",&"KtmBag","duration",func(core): return core.duration(seconds),script_duration.bind(seconds))

static func script_eligible(item:Dictionary,context:Dictionary) -> bool:
	if not item.get("IsEquip",false):
		return false
	var faction:Dictionary = context.get("factions",{}).get(str(context.get("faction",-1)),{})
	for req in item.get("ListReqProp",[]):
		var value:int = req.ReqPropValue
		match int(req.ReqPropType):
			1:
				if context.get("route",-1)!=value:
					return false
			5:
				if context.get("level",0)<value:
					return false
			6:
				if context.get("faction",-1)!=value:
					return false
			7:
				if not faction or faction.Elemental!=value:
					return false
			8:
				if context.get("sex",-1)!=value:
					return false
	return true

static func script_duration(seconds:int) -> String:
	if seconds<0:
		return ""
	if seconds<=3600:
		return "< 1h"
	return "%dh"%(seconds/3600) if seconds<86400 else "%dd"%(seconds/86400)

static func decorate(data:Dictionary,items:Dictionary,context:Dictionary) -> Dictionary:
	var now:int = context.get("now",Dates.milliseconds(Time.get_datetime_string_from_system(false)))
	for cell in data.slots.values():
		var row:Dictionary = cell.source
		var item:Dictionary = items[str(row[2])]
		if cell.icon.is_empty():
			cell.icon = context.get("fallback_icon",[])
		var units := int(cell.get("units",0))
		cell.merge(Core.route("scene",&"KtmBag","bag cell",func(core): return core_cell(core,row,item,context,units),
			script_cell.bind(row,item,context,units)),true)
		var end := Dates.milliseconds(row[6]) if row.get(6) else 0
		cell.duration = duration((end-now)/1000) if end>now else ""
	return data

static func core_cell(core:RefCounted,row:Dictionary,item:Dictionary,context:Dictionary,units:int) -> Dictionary:
	var value:Dictionary = core.decorate(row,item,context,units)
	var actions := []
	for action in value.actions:
		var op:String = ACTIONS[action]
		actions.append({"label":LABELS[op],"intent":{"op":"bag_action","action":op,"item":value.snapshot}})
	return {"equip":value.equip,"usable":value.usable,"blocked":value.blocked,"unbound":value.unbound,
		"strong":value.strong,"tier":value.tier,"actions":actions}

static func script_cell(row:Dictionary,item:Dictionary,context:Dictionary,units:int) -> Dictionary:
	var gear:bool = item.IsEquip
	var bound:bool = row[10]==1
	var cell := {}
	cell.equip = gear
	cell.usable = Inventory.script_usable(item)
	cell.blocked = gear and not script_eligible(item,context)
	cell.unbound = not gear and not bound
	cell.strong = row.get(12,0) if gear else -1
	cell.tier = preload("res://game/equipment.gd").tier(units) if gear else 0
	var choices := {}
	if gear:
		choices["equip"] = "Trang bị"
	elif cell.usable:
		choices["use"] = "Sử dụng"
	if row[10]==0:
		choices["discard"] = "Vứt bỏ"
	if row[9]>1:
		choices["split"] = "Tách"
	choices["share"] = "Quảng bá"
	cell.actions = []
	var snapshot := {"db":row[1],"id":row[2],"index":row[11],"count":row[9],"binding":row[10]}
	if gear:
		var detail:int = item.DetailType
		if detail>0 and detail<Details.POSITIONS.size():
			snapshot.position = Details.POSITIONS[detail]+(100 if context.get("reserve",false) else 0)
	for op in choices:
		cell.actions.append({"label":choices[op],"intent":{"op":"bag_action","action":op,"item":snapshot}})
	return cell
