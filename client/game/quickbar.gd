extends RefCounted

static func basic(skills:Dictionary,category:int) -> int:
	if not skills.has("1"):
		return -1
	for id in range(1,10):
		var row:Dictionary = skills.get(str(id),{})
		if not row.is_empty() and row.WeaponLimit!=0 and row.WeaponLimit==category:
			return id
	return 1

static func arrange(skills:Dictionary,encoded:String,category:int) -> Array:
	var parts := encoded.split("|")
	var result := []
	var initial := basic(skills,category)
	for i in 10:
		var id := int(parts[i]) if parts.size()==10 and parts[i].is_valid_int() else -1
		if (i==0 and id==-1) or (id>=1 and id<=9):
			id = initial
		result.append(id)
	return result

static func usable(skill:Dictionary,weapon:Dictionary,faction:int,route:int) -> bool:
	if skill.is_empty() or skill.Type==3:
		return false
	if skill.ID>=1 and skill.ID<=9 and skill.WeaponLimit!=0:
		if weapon.is_empty() and skill.WeaponLimit!=11:
			return false
		if weapon.has("Category") and weapon.Category!=skill.WeaponLimit:
			return false
	return skill.FactionID==0 or (skill.FactionID==faction and (skill.SubID==0 or skill.SubID==route))

static func cooldown(learned,id:int,now:int) -> Dictionary:
	if learned is Array:
		for row in learned:
			if row[2]==id:
				return {"duration":row[5]/1000.0,"left":maxf(0,(row[5]-now+row[4])/1000.0)}
	return {"duration":0.0,"left":0.0}

static func level(skill:Dictionary) -> int:
	return (int(skill[3]+skill[6])&255) if skill[3]>0 else 0

static func needs_target(skill:Dictionary) -> bool:
	return not skill.IsSkillNoTarget and skill.Type!=4 and (skill.Type==5 or skill.TargetType in ["enemy","ally","revivable"])

static func validate(skill:Dictionary,weapon:Dictionary,faction:int,route:int) -> String:
	if skill.Type==3:
		return "Kỹ năng này không thể sử dụng!"
	var kind := int(skill.WeaponLimit)
	if kind!=0 and ((weapon.is_empty() and kind!=11) or (weapon.has("Category") and weapon.Category!=kind)):
		var names := {11:"Triền thủ",12:"Kiếm",13:"Đao",14:"Côn",15:"Thương",16:"Chùy",21:"Phi đao",22:"Tụ tiễn"}
		return "Kỹ năng này yêu cầu vũ khí "+("tay không hoặc " if kind==11 else "")+names.get(kind,"")+"!"
	if skill.FactionID!=0:
		if skill.FactionID!=faction:
			return "Môn phái không thích hợp!"
		if skill.SubID!=0 and skill.SubID!=route:
			return "Hệ phái không phù hợp!"
	return ""

static func resources(skill:Dictionary,properties:Dictionary,bars:Array) -> String:
	if properties.has(1281):
		var kind := int(skill.SkillCostType)
		if kind<0 or kind>=3:
			return "Dữ liệu kỹ năng bị lỗi!"
		if bars[kind]<properties[1281].values[0]:
			return ["Sinh lực không đủ!","Nội lực không đủ!","Thể lực không đủ!"][kind]
	return ""

static func choices(learned,skills:Dictionary,bar:Array,aura:int,weapon:Dictionary,faction:int,route:int) -> Array:
	var groups := [[],[],[]]
	if not learned is Array:
		return groups
	for row in learned:
		var id:int = row[2]
		if row[3]<=0 or id==aura or id in bar:
			continue
		var skill:Dictionary = skills.get(str(id),{})
		if not usable(skill,weapon,faction,route):
			continue
		var entry := {"id":id,"name":skill.Name}
		if skill.Type in [4,5] or skill.TargetType=="enemy":
			groups[0].append(entry)
		groups[2 if skill.IsArua else 1].append(entry)
	return groups

static func assign(bar:Array,aura:String,index:int,id:int) -> Dictionary:
	if index==-1:
		return {"keys":"-1|-1|-1|-1|-1|-1|-1|-1|-1|-1","aura":"1_0"}
	if id<=0 or index<0 or index>5 or bar.size()!=10:
		return {}
	if index==5:
		return {"aura":"%d_%d"%[id,int(aura.get_slice("_",1)=="1") if "_" in aura else 0]}
	var keys := bar.duplicate()
	keys[index] = id
	return {"keys":"|".join(keys)}
