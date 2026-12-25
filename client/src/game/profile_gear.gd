extends RefCounted

const Inspect = preload("res://game/inspection.gd")

static func snapshot(session:Dictionary,reserve:bool) -> Dictionary:
	return ClassDB.class_call_static(&"KtmInspection",&"snapshot",session,reserve)

static func build(state:Dictionary,visuals:Dictionary,elements:Dictionary,items:Dictionary,sex:int) -> Dictionary:
	var view := {1:state.id,2:state.name,3:sex,4:state.faction,5:state.level,27:[]}
	for index in state.gear:
		var row:Dictionary = state.gear[index].duplicate()
		row[3] = index
		view[27].append(row)
	var card := Inspect.build(111,view,visuals,elements,items)
	if card:
		# Keep server positions intact for tooltip actions on the reserve set.
		card.gear = state.gear
	return card

static func prepare(card:Dictionary,items:Dictionary,context:Dictionary):
	Inspect.prepare(card,items,context)
	for cell in card.get("slots",{}).values():
		var row:Dictionary = cell.source
		var item := {"role":card.id,"db":row[1],"id":row[2],"using":row[3],"site":row[7],
			"count":row[9],"binding":row[10],"index":row[11]}
		cell.actions = []
		for action in ["unequip","share"]:
			cell.actions.append({"label":"Tháo xuống" if action=="unequip" else "Quảng bá",
				"intent":{"op":"bag_action","action":action,"profile":true,"item":item}})
