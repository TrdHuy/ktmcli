extends RefCounted

var groups := []
var selected := 0
var route := 0
var points := 0
var remaining := 0
var added := {}
var source := []

func load_rows(faction:Dictionary,branch:int,level:int,available:int,learned,skills:Dictionary,basic:int):
	route = branch
	points = available
	source = learned.duplicate(true) if learned is Array else []
	groups = [{"id":0,"name":"Chung","rows":[]}]
	for sub in faction.get("Subs",{}).values():
		groups.append({"id":int(sub.ID),"name":sub.Name,"rows":[],"ids":sub.SkillIDs.map(func(value):return int(value))})
	for row in source:
		var id:int = row[2]
		var definition:Dictionary = skills.get(str(id),{})
		if not definition or (id>=1 and id<=9 and id!=basic):
			continue
		var requirement:int = definition.RequireLevel
		var entry := {"id":id,"name":definition.Name,"requirement":requirement,"level":row[3],"bonus":row[6],
			"maximum":mini(definition.MaxSkillLevel,level-requirement+1),"allowed":row[7]}
		var common := true
		for i in range(1,groups.size()):
			if id in groups[i].ids:
				common = false
				groups[i].rows.append(entry)
		if common:
			groups[0].rows.append(entry)
	for group in groups:
		group.rows.sort_custom(func(a,b):return a.requirement<b.requirement)
	choose(0)

func choose(index:int):
	if index>=0 and index<groups.size():
		selected = index
		remaining = points
		added.clear()

func editable(entry:Dictionary) -> bool:
	return selected>0 and entry.allowed and route in [0,groups[selected].id]

func adjust(index:int,delta:int):
	var rows:Array = groups[selected].rows
	if index<0 or index>=rows.size() or delta not in [-1,1]:
		return
	var row:Dictionary = rows[index]
	var value:int = added.get(row.id,0)+delta
	if not editable(row) or remaining<delta or value<0 or row.level+value>row.maximum:
		return
	if value==0:
		added.erase(row.id)
	else:
		added[row.id] = value
	remaining -= delta

func order() -> Dictionary:
	if not added:
		return {}
	return {"route":groups[selected].id,"changes":added.duplicate()}

func view() -> Dictionary:
	var rows := []
	for row in groups[selected].rows:
		var value:int = added.get(row.id,0)
		var total:int = row.level+value
		rows.append({"name":row.name,"level":total,"bonus":row.bonus,"maximum":row.maximum,"less":value>0,
			"more":editable(row) and remaining>0 and total<row.maximum})
	return {"names":groups.map(func(group):return group.name),"selected":selected,"rows":rows,"remaining":remaining,"changed":not added.is_empty()}
