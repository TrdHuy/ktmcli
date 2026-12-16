extends RefCounted

const Inspect = preload("res://game/inspection.gd")

static func snapshot(session:Dictionary,reserve:bool) -> Dictionary:
	var mode := str(ProjectSettings.get_setting("ktmcore/gear","script"))
	if mode in ["native","compare"] and ClassDB.class_exists(&"KtmInspection"):
		var candidate:Dictionary = ClassDB.class_call_static(&"KtmInspection",&"snapshot",session,reserve)
		if mode=="native":
			return candidate
		var reference := script_snapshot(session,reserve)
		if candidate!=reference:
			push_error("KTM_GEAR mismatch profile")
		return reference
	return script_snapshot(session,reserve)

static func script_snapshot(session:Dictionary,reserve:bool) -> Dictionary:
	var state := {"id":session.local_id,"name":session.name,"level":session.vitals.get("level",0),
		"faction":session.faction,"world":session.honor,"prestige":session.prestige,
		"wealth":int(session.wealth)/10000,"reserve":reserve,"gear":{}}
	if session.goods is Array:
		for row in session.goods:
			var index:int = row[3]-(100 if reserve else 0)
			if index>=0 and index<17:
				state.gear[index] = row
	return state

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
