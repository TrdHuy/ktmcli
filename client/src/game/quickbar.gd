extends RefCounted

const Equipment = preload("equipment.gd")
const SKILLS := 8                                            # ô kỹ năng trên vòng nút. Chuỗi lưu có 10 chỗ, hai chỗ cuối để trống
const AURA := 8                                              # số của ô Vòng sáng, đi sau các ô kỹ năng và lưu ở khóa riêng

static func basic(skills:Dictionary,category:int) -> int:
	# The skill tree may still match a weapon when the hand entry is absent.
	for id in range(1,10):
		var row:Dictionary = skills.get(str(id),{})
		if not row.is_empty() and row.WeaponLimit!=0 and row.WeaponLimit==category:
			return id
	return 1 if skills.has("1") else -1

static func saved_slots(encoded:String) -> Array:
	var parts := encoded.split("|")
	var result := []
	for i in 10:
		result.append(parsed_key(parts[i]) if parts.size()==10 else -1)
	return result

static func arrange(skills:Dictionary,encoded:String,category:int) -> Array:
	var result := saved_slots(encoded)
	# Both replacement paths on the shortcut bar require the hand entry.
	if not skills.has("1"):
		return result
	var initial := basic(skills,category)
	for i in 10:
		var id:int = result[i]
		if (i==0 and id==-1) or (id>=1 and id<=9):
			result[i] = initial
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

# Chiêu đánh: nhắm vào địch, không phải buff, vòng sáng, khinh công hay cưỡi ngựa.
static func strikes(skill:Dictionary) -> bool:
	if skill.is_empty() or skill.Type in [3,4] or skill.get("IsArua",false):
		return false
	return skill.TargetType=="enemy" or (skill.Type==5 and skill.TargetType!="self")

# Chiêu không có tiếng nào của riêng nó: không vung vũ khí (CastActionID 9), không có tiếng xuất chiêu. Chiêu nhắm vào địch thì đạn hoặc cú
# trúng đòn kêu, client không biết trước chiêu nào dùng đạn nào nên coi là có tiếng (KiemTheMobile#416).
static func quiet(skill:Dictionary) -> bool:
	return skill.get("CastActionID",0)!=9 and not skill.get("MaleCastSound","") and not skill.get("FemaleCastSound","") and skill.get("TargetType","")!="enemy"

# Chiêu đánh trên vòng nút, theo thứ tự nút. Đòn đánh thường của vũ khí không tính.
static func attacks(skills:Dictionary,bar:Array) -> Array:
	return bar.slice(0,SKILLS).filter(func(id):
		var skill:Dictionary = skills.get(str(id),{})
		return strikes(skill) and basic(skills,skill.WeaponLimit)!=id)

static func validate(skill:Dictionary,weapon:Dictionary,faction:int,route:int) -> String:
	if skill.Type==3:
		return "Kỹ năng này không thể sử dụng!"
	var kind := int(skill.WeaponLimit)
	if kind!=0 and ((weapon.is_empty() and kind!=11) or (weapon.has("Category") and weapon.Category!=kind)):
		return "Kỹ năng này yêu cầu vũ khí "+("tay không hoặc " if kind==11 else "")+Equipment.WEAPONS.get(kind,"")+"!"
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

static func slot(skill:Dictionary,id:int,icons:Dictionary,learned) -> Dictionary:
	if not skill:
		return {}
	var row := known(learned,id)
	return {"id":id,"name":skill.Name,"icon":icons.get(skill.get("Icon",""),[]),"level":level(row) if row else 0}

# Dòng của một kỹ năng trong danh sách đã học, rỗng khi chưa học.
static func known(learned,id:int) -> Dictionary:
	if learned is Array:
		for row in learned:
			if row[2]==id:
				return row
	return {}

# Vòng sáng đang đặt, -1 khi ô trống. "Đặt lại" lưu "1_0" mà 1 là đòn đánh thường tay không, nên chiêu không phải vòng sáng thì coi như
# chưa đặt (KiemTheMobile#480).
static func aura_id(key:String,skills:Dictionary) -> int:
	var parts := key.split("_")
	var id := parsed_key(parts[0]) if parts.size()==2 else -1
	return id if skills.get(str(id),{}).get("IsArua",false) else -1

# bar là thanh nút sau arrange(), nên bảng này luôn khớp với vòng nút đánh.
static func editor(bar:Array,aura:String,learned,skills:Dictionary,weapon:Dictionary,faction:int,route:int,icons:Dictionary) -> Dictionary:
	var held := aura_id(aura,skills)
	var slots := []
	for i in AURA+1:
		var id:int = held if i==AURA else (bar[i] if i<bar.size() else -1)
		slots.append(slot(skills.get(str(id),{}),id,icons,learned))
	return {"slots":slots,"groups":choices(learned,skills,bar.slice(0,SKILLS),held,weapon,faction,route,icons)}

static func parsed_key(value:String) -> int:
	var key := value.strip_edges()
	if not key.is_valid_int() or key.to_int()>2147483647 or key.to_int()<-2147483648:
		return -1
	return key.to_int()

static func choices(learned,skills:Dictionary,bar:Array,aura:int,weapon:Dictionary,faction:int,route:int,icons:Dictionary={}) -> Array:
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
		var entry := slot(skill,id,icons,learned)
		if skill.Type in [4,5] or skill.TargetType=="enemy":
			groups[0].append(entry)
		groups[2 if skill.IsArua else 1].append(entry)
	return groups

static func assign(bar:Array,aura:String,index:int,id:int) -> Dictionary:
	if index==-1:
		return {"keys":"-1|-1|-1|-1|-1|-1|-1|-1|-1|-1","aura":"1_0"}
	if id<=0 or index<0 or index>AURA or bar.size()!=10:
		return {}
	if index==AURA:
		return {"aura":"%d_%d"%[id,int(aura.get_slice("_",1)=="1") if "_" in aura else 0]}
	var keys := bar.duplicate()
	keys[index] = id
	return {"keys":"|".join(keys)}
