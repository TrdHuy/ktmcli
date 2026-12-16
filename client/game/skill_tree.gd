extends RefCounted

const Details = preload("res://game/item_details.gd")
const Equipment = preload("res://game/equipment.gd")

var groups := []
var edited := {}
var selected := 0
var route := 0
var points := 0
var remaining := 0
var added := {}
var source
var core_mode := str(ProjectSettings.get_setting("ktmcore/skill_tree","script"))
var core:RefCounted
var compare_indices := []
var compare_mismatches := 0
var compare_ties := 0

# A skill list refresh replaces the array. Cooldown updates only edit
# rows in place and should leave uncommitted points alone.
func needs_refresh(learned,branch:int,available:int) -> bool:
	return route!=branch or points!=available or not is_same(source,learned)

func load_rows(faction:Dictionary,branch:int,level:int,available:int,learned,skills:Dictionary,basic:int):
	route = branch
	points = available
	source = learned
	core = null
	compare_indices.clear()
	if core_mode in ["native","compare"]:
		if ClassDB.class_exists(&"KtmSkillTree"):
			core = ClassDB.instantiate(&"KtmSkillTree") as RefCounted
		var native_groups:Array = []
		if core:
			native_groups = core.load_groups(faction,branch,level,available,learned if learned is Array else [],skills,basic)
		if native_groups.is_empty():
			push_error("KTM_SKILL_TREE invalid configuration")
			core = null
		elif core_mode=="native":
			groups = native_groups
			print("KTM_SKILL_TREE native groups")
			choose(0)
			return
		else:
			script_groups(faction,level,skills,basic)
			if not compare_groups(native_groups):
				mismatch("groups")
				core = null
			return
	script_groups(faction,level,skills,basic)

func script_groups(faction:Dictionary,level:int,skills:Dictionary,basic:int):
	groups = [{"id":0,"name":"Chung","rows":[]}]
	for sub in faction.get("Subs",{}).values():
		groups.append({"id":int(sub.ID),"name":sub.Name,"rows":[],"ids":sub.SkillIDs.map(func(value):return int(value))})
	if not faction or not source is Array:
		choose(0)
		return
	if basic<1:
		basic = 1
	for row in source:
		var id:int = row[2]
		var definition:Dictionary = skills.get(str(id),{})
		if not definition or (id>=1 and id<=9 and id!=basic):
			continue
		var requirement:int = definition.RequireLevel
		var entry := {"id":id,"short":definition.get("ShortDesc",""),"icon":definition.get("Icon",""),"name":definition.Name,"requirement":requirement,"level":row[3],"bonus":row[6],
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

func mismatch(stage:String):
	compare_mismatches += 1
	push_error("KTM_SKILL_TREE mismatch "+stage)

# Unity sorts before filtering weapon skills. Godot can permute equal-level
# rows differently. In compare mode keep the visible script order and send
# edits to the same skill ID. Never remap a different requirement or row.
func compare_groups(candidate:Array) -> bool:
	if groups.size()!=candidate.size():
		return false
	for tab in groups.size():
		var a:Dictionary = groups[tab]
		var b:Dictionary = candidate[tab]
		if a.id!=b.id or a.name!=b.name or a.get("ids",[])!=b.get("ids",[]) or a.rows.size()!=b.rows.size():
			return false
		var indices := []
		for i in a.rows.size():
			if a.rows[i].requirement!=b.rows[i].requirement:
				return false
			var j:int = i
			if a.rows[i]!=b.rows[i] or j in indices:
				j = b.rows.find(a.rows[i])
				while j>=0 and j in indices:
					j = b.rows.find(a.rows[i],j+1)
				if j<0:
					return false
			indices.append(j)
			if i!=j:
				compare_ties += 1
		compare_indices.append(indices)
	return true

func choose(index:int):
	if index>=0 and index<groups.size():
		if core:
			core.choose(index)
		selected = index
		remaining = points
		added.clear()
		edited.clear()

func editable(entry:Dictionary) -> bool:
	return selected>0 and entry.allowed and route in [0,groups[selected].id]

func adjust(index:int,delta:int):
	var rows:Array = groups[selected].rows
	if index<0 or index>=rows.size() or delta not in [-1,1]:
		return
	var row:Dictionary = rows[index]
	if core:
		var native_index:int = compare_indices[selected][index] if core_mode=="compare" else index
		var left:int = core.adjust(native_index,delta)
		if core_mode=="native":
			if remaining!=left:
				edited[row.id] = true
				remaining = left
				added = core.order().get("changes",{})
			return
	var value:int = added.get(row.id,0)+delta
	if not editable(row) or remaining<delta or value<0 or row.level+value>row.maximum:
		return
	edited[row.id] = true
	if value==0:
		added.erase(row.id)
	else:
		added[row.id] = value
	remaining -= delta

func order() -> Dictionary:
	if core:
		var candidate:Dictionary = core.order()
		if core_mode=="native":
			return candidate
		var reference := script_order()
		if candidate!=reference or candidate.get("changes",{}).keys()!=reference.get("changes",{}).keys():
			mismatch("order")
		return reference
	return script_order()

func script_order() -> Dictionary:
	if not added:
		return {}
	return {"route":groups[selected].id,"changes":added.duplicate()}

func view() -> Dictionary:
	if core:
		var candidate:Dictionary = core.view()
		if core_mode=="native":
			return candidate
		var reference := script_view()
		var rows:Array = candidate.rows
		candidate.rows = compare_indices[selected].map(func(i):return rows[i])
		if candidate!=reference:
			mismatch("view")
		return reference
	return script_view()

func script_view() -> Dictionary:
	var rows := []
	for row in groups[selected].rows:
		var value:int = added.get(row.id,0)
		var total:int = row.level+value
		# The original updates only the number while distributing. Tint and bonus
		# continue to represent the saved level, including after undoing to zero.
		rows.append({"id":row.id,"name":row.name,"short":row.short,"icon":row.icon,"level":total,
			"display":str(total) if row.level>0 or edited.has(row.id) else "Chưa học",
			"learned":row.level>0,"bonus":row.bonus,"maximum":row.maximum,"less":value>0,
			"buttons":editable(row) and row.maximum>0,"more":editable(row) and remaining>0 and total<row.maximum})
	return {"names":groups.map(func(group):return group.name),"selected":selected,"rows":rows,"remaining":remaining,"changed":not added.is_empty()}

func details(index:int,spells,symbols:Dictionary,factions:Dictionary,faction:int) -> Dictionary:
	if index<0 or index>=groups[selected].rows.size():
		return {}
	var row:Dictionary = groups[selected].rows[index]
	var skill:Dictionary = spells.skill(row.id)
	if skill.is_empty():
		return {}
	var formatter := Details.new()
	var support:Dictionary = spells.support(source,faction,route)
	var desc:String = skill.get("FullDesc","")
	var lines := [formatter.colored_row(desc,"b8f2ff"),["","ffffff"]]
	var element := int(skill.get("ElementalSeries",0))
	if element!=0:
		lines.append(formatter.colored_row("Ngũ hành: "+Details.element_text(element)))
	var weapon := int(skill.get("WeaponLimit",0))
	if weapon:
		lines.append(formatter.colored_row("Vũ khí: "+Details.tinted(Equipment.WEAPONS.get(weapon,""),"ffd70f")))
	if skill.get("HorseLimit",false):
		lines.append(["Không thể thi triển khi cưỡi","ffffff"])
	var required := int(skill.get("FactionID",0))
	var school:Dictionary = factions.get(str(required),{})
	if required and school:
		var color:String = Details.HUES[clampi(int(school.Elemental),0,5)]
		var branch := int(skill.get("SubID",0))
		if required!=faction or branch==0:
			if required!=faction:
				lines.append(["Yêu cầu môn phái: "+school.Name,"ff0000"])
			else:
				lines.append(formatter.colored_row("Yêu cầu môn phái: "+Details.tinted(school.Name,color)))
		elif school.Subs.has(str(branch)):
			var label:String = school.Subs[str(branch)].Name
			if branch!=route:
				lines.append(["Yêu cầu hệ phái: "+label,"ff0000"])
			else:
				lines.append(formatter.colored_row("Yêu cầu hệ phái: "+Details.tinted(label,color)))
	if lines.size()>2:
		lines.append(["","ffffff"])
	var maximum:int = skill.MaxSkillLevel
	var level:int = row.level+row.bonus
	if row.level>=0:
		var first:int = 1 if row.level==0 else level
		var caption := "Cấp học" if row.level==0 else "Cấp hiện tại"
		lines.append(formatter.colored_row(caption+": "+Details.tinted("%d/%d"%[first,maximum],"ffdd00"),"3dfff5"))
		if row.level>0 and row.level>=maximum:
			lines.append(["Đã đạt cấp cao nhất","ff0f0f"])
		formatter.skill_lines(skill,spells.properties(row.id,first),first,spells,symbols,lines,support)
		if row.level>0 and level<maximum:
			lines.append(["","ffffff"])
			lines.append(formatter.colored_row("Cấp kế tiếp: "+Details.tinted("%d/%d"%[level+1,maximum],"ffdd00"),"3dfff5"))
			if skill.get("AttackRadius",0)>0:
				lines.append(formatter.colored_row("Cự ly thi triển: "+Details.tinted(str(int(skill.AttackRadius)),"ffff1a"),"3d9eff"))
			formatter.skill_lines(skill,spells.properties(row.id,level+1),level+1,spells,symbols,lines,support)
	return {"main":{"name":row.name,"color":Color.WHITE,"lines":lines,"units":0,"quality":"",
		"icon":row.icon,"skill":true,"short":row.short,"author":"","price":""},"other":{},"actions":[]}
