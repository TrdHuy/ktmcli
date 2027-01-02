extends RefCounted

const Details = preload("item_details.gd")
const Equipment = preload("equipment.gd")

var groups := []
var edited := {}
var selected := 0
var route := 0
var points := 0
var remaining := 0
var added := {}
var source
var borrowed := {}             # chiêu đang mượn sau bái sư (KiemTheMobile#517): mã -> cấp đang dùng được
var core := KtmSkillTree.new()

# A skill list refresh replaces the array. Cooldown updates only edit
# rows in place and should leave uncommitted points alone.
func needs_refresh(learned,branch:int,available:int) -> bool:
	return route!=branch or points!=available or not is_same(source,learned)

func load_rows(faction:Dictionary,branch:int,level:int,available:int,learned,skills:Dictionary,basic:int):
	route = branch
	points = available
	source = learned
	groups = core.load_groups(faction,branch,level,available,earned(learned if learned is Array else []),skills,basic)
	if groups.is_empty():
		push_error("KTM_SKILL_TREE invalid configuration")
		groups = core.load_groups({},branch,level,available,[],{},basic)
	else:
		print("KTM_SKILL_TREE native groups")
	choose(0)

# Điểm cộng, cấp tối đa và điều kiện tính trên cấp đã học, không tính cấp mượn. Chỉ bảng này cần: ra chiêu vẫn dùng đủ cấp.
func earned(learned:Array) -> Array:
	borrowed = {}
	return learned.map(func(row):
		var extra:int = row.get(9,0)
		if extra<=0:
			return row
		borrowed[row[2]] = row[3]
		return row.merged({3:row[3]-extra},true))

func choose(index:int):
	if index>=0 and index<groups.size():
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
	var left:int = core.adjust(index,delta)
	if remaining!=left:
		edited[rows[index].id] = true
		remaining = left
		added = core.order().get("changes",{})

func order() -> Dictionary:
	return core.order()

# Cấp dùng được là số lớn hơn giữa cấp đã học và cấp mượn, nên cộng thêm điểm thì phần mượn bớt đi.
func lend(row:Dictionary) -> Dictionary:
	var extra:int = borrowed.get(row.id,0)-row.level
	return row.merged({"lent":extra}) if extra>0 else row

func view() -> Dictionary:
	var result:Dictionary = core.view()
	result.rows = result.rows.map(lend)
	return result

func details(index:int,spells,symbols:Dictionary,factions:Dictionary,faction:int) -> Dictionary:
	if index<0 or index>=groups[selected].rows.size():
		return {}
	return card(lend(groups[selected].rows[index]),source,route,spells,symbols,factions,faction)

# Một mục của khung chi tiết từ dãy dòng [chữ, màu, chữ có thẻ màu]. Dòng trống chỉ để giãn, bỏ ở đầu và cuối mục.
static func section(kind:String,title:String,value:String,lines:Array) -> Dictionary:
	var rows := lines.map(func(line): return {"text":line[-1] if line.size()>2 else line[0],"value":"","tint":line[1],"change":0})
	while rows and rows[-1].text=="":
		rows.pop_back()
	while rows and rows[0].text=="":
		rows.pop_front()
	return {"kind":kind,"title":title,"value":value,"rows":rows}

# Khung chi tiết của một kỹ năng. row gồm id, name, icon, short, level là cấp đã học, bonus; đang mượn thì có lent là số cấp mượn.
static func card(row:Dictionary,learned,branch:int,spells,symbols:Dictionary,factions:Dictionary,faction:int) -> Dictionary:
	var skill:Dictionary = spells.skill(row.id)
	if skill.is_empty():
		return {}
	var formatter := Details.new()
	var support:Dictionary = spells.support(learned,faction,branch)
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
		var wanted := int(skill.get("SubID",0))
		if required!=faction or wanted==0:
			if required!=faction:
				lines.append(["Yêu cầu môn phái: "+school.Name,"ff0000"])
			else:
				lines.append(formatter.colored_row("Yêu cầu môn phái: "+Details.tinted(school.Name,color)))
		elif school.Subs.has(str(wanted)):
			var label:String = school.Subs[str(wanted)].Name
			if wanted!=branch:
				lines.append(["Yêu cầu hệ phái: "+label,"ff0000"])
			else:
				lines.append(formatter.colored_row("Yêu cầu hệ phái: "+Details.tinted(label,color)))
	var parts := [section("intro","Mô tả","",lines.slice(0,1)),section("basic","Thông tin cơ bản","",lines.slice(2))]
	if lines.size()>2:
		lines.append(["","ffffff"])
	var maximum:int = skill.MaxSkillLevel
	var lent:int = row.get("lent",0)
	var usable:int = row.level+lent
	var level:int = usable+row.bonus
	if usable>=0:
		var first:int = 1 if usable==0 else level
		var caption := "Cấp học" if usable==0 else "Cấp hiện tại"
		var from := lines.size()+1
		lines.append(formatter.colored_row(caption+": "+Details.tinted("%d/%d"%[first,maximum],"ffdd00"),"3dfff5"))
		if lent>0:
			lines.append(["Đã học %d, đang mượn %d cấp"%[row.level,lent],"00ff00"])
		if row.level>0 and row.level>=maximum:
			lines.append(["Đã đạt cấp cao nhất","ff0f0f"])
		formatter.skill_lines(skill,spells.properties(row.id,first),first,spells,symbols,lines,support)
		parts.append(section("skill",caption,Details.tinted("%d/%d"%[first,maximum],"ffdd00"),lines.slice(from)))
		if usable>0 and level<maximum:
			lines.append(["","ffffff"])
			from = lines.size()+1
			lines.append(formatter.colored_row("Cấp kế tiếp: "+Details.tinted("%d/%d"%[level+1,maximum],"ffdd00"),"3dfff5"))
			if skill.get("AttackRadius",0)>0:
				lines.append(formatter.colored_row("Cự ly thi triển: "+Details.tinted(str(int(skill.AttackRadius)),"ffff1a"),"3d9eff"))
			formatter.skill_lines(skill,spells.properties(row.id,level+1),level+1,spells,symbols,lines,support)
			parts.append(section("skill","Cấp kế tiếp",Details.tinted("%d/%d"%[level+1,maximum],"ffdd00"),lines.slice(from)))
	return {"main":{"name":row.name,"title":row.name,"forge":0,"color":Color.WHITE,"lines":lines,"tags":[],
		"sections":parts.filter(func(part): return part.rows or part.value),"units":0,"quality":"","icon":row.icon,"skill":true,
		"short":row.short,"author":"","price":"","coin":-1},"other":{},"actions":[]}
