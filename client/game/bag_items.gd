extends RefCounted

const Inventory = preload("res://game/inventory.gd")
const Details = preload("res://game/item_details.gd")
const Dates = preload("res://game/math/values.gd")

static func eligible(item:Dictionary,context:Dictionary) -> bool:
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

static func duration(seconds:int) -> String:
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
		var gear:bool = item.IsEquip
		var bound:bool = row[10]==1
		if cell.icon.is_empty():
			cell.icon = context.get("fallback_icon",[])
		cell.equip = gear
		cell.usable = Inventory.usable(item)
		cell.blocked = gear and not eligible(item,context)
		cell.unbound = not gear and not bound
		cell.strong = row.get(12,0) if gear else -1
		cell.tier = preload("res://game/equipment.gd").tier(int(cell.get("units",0))) if gear else 0
		var end := Dates.milliseconds(row[6]) if row.get(6) else 0
		cell.duration = duration((end-now)/1000) if end>now else ""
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
	return data
