extends RefCounted

const Quick = preload("res://game/quickbar.gd")
const DEAD := "Các hạ đã tử nạn, không thể sử dụng kỹ năng!"
const STALL := "Trong trạng thái bán hàng không thể sử dụng kỹ năng!"
const MESSAGES := {
	1:"Không có đỗi tượng xuất chiêu!",2:"Mục tiêu không nằm trong phạm vi!",
	3:"Nội lực không đủ!",4:"Không có kỹ năng tương ứng!",5:"Kỹ năng bị động không thể sử dụng!",
	6:"Kỹ năng chưa sẵn sàng!",7:"Không có mục tiêu!",8:"Không tìm thấy thông tin đạn!",
	9:"Không thể tấn công mục tiêu trong trạng thái hòa bình!",
	12:"Không thể sử dụng kỹ năng khi đang trong trạng thái bị khống chế!",
	13:"Không thể sử dụng kỹ năng này trong trạng thái cưỡi!",14:"Vũ khí không thích hợp!",
	15:"Môn phái không thích hợp!",16:"Hệ phái không thích hợp!"
}
var directional := false
var waiting := false
var selected := -1
var pending := -1
var chasing := -1
var radius := 0

func reset():
	directional = false
	waiting = false
	selected = -1
	pending = -1
	chasing = -1
	radius = 0

func resolve(code:int) -> String:
	waiting = false
	if code in [2,7,9]:
		selected = -1
	return MESSAGES.get(code,"")

static func eligible(row:Dictionary,camp:int) -> bool:
	return not row.is_empty() and row[9]>0 and row[12]!=-1 and row[12]!=camp and row[17]!=10

func closest(monsters:Dictionary,camp:int,pos:Vector2) -> int:
	if eligible(monsters.get(selected,{}),camp):
		return selected
	var nearest := -1
	var best := 800.0
	for key in monsters:
		var row:Dictionary = monsters[key]
		if not eligible(row,camp):
			continue
		var distance := pos.distance_to(Vector2(row[6],row[7]))
		if distance<best or (distance==best and nearest==-1):
			best = distance
			nearest = key
	return nearest

func prepare(id:int,book,weapon:Dictionary,session:Dictionary,pos:Vector2,direction:int,again:bool,ally:int=-1,peer:Dictionary={},ignore_target:=false) -> Dictionary:
	if waiting:
		return {}
	if session.vitals.values[0]<=0:
		return {"warning":DEAD}
	if session.get("has_stall",false):
		return {"warning":STALL}
	var skill:Dictionary = book.skill(id)
	if skill.is_empty():
		return {"warning":"Kỹ năng không tồn tại!"}
	if Quick.cooldown(session.learned,id,session.now).left>0:
		return {"warning":"Kỹ năng đang trong trạng thái phục hồi!"}
	var level := 0
	if session.learned is Array:
		for row in session.learned:
			if row[2]==id:
				level = Quick.level(row)
				break
	if level<=0 or level>100:
		return {"warning":"Dữ liệu kỹ năng không tồn tại!"}
	var props:Dictionary = book.properties(id,level)
	var reason := Quick.resources(skill,props,session.vitals.values)
	if reason.is_empty():
		reason = Quick.validate(skill,weapon,session.faction,session.route)
	if not reason.is_empty():
		return {"warning":reason}
	var target := -1
	if ignore_target:
		waiting = true
		return {"skill":id,"direction":direction,"target":-1,"point":Vector2i(pos)}
	if ally>=0 and id in [98,110] and Quick.needs_target(skill):
		target = ally
	elif Quick.needs_target(skill):
		var point:Vector2
		if peer:
			selected = peer.id
			point = peer.point
		else:
			if skill.Type!=2 and skill.TargetType!="revivable":
				selected = closest(session.monsters,session.camp,pos)
			if selected==-1 or not session.monsters.has(selected):
				return {"warning":"Không tìm thấy mục tiêu xung quanh!"}
			var unit:Dictionary = session.monsters[selected]
			point = Vector2(unit[6],unit[7])
		radius = props[1301].values[0] if props.has(1301) else skill.AttackRadius
		var distance := pos.distance_to(point)
		if distance>radius+(100 if again else 0):
			chasing = id
			return {"approach":point,"stop":maxi(0,radius-20)}
		if distance>radius:
			selected = -1
		target = selected
	waiting = true
	return {"skill":id,"direction":direction,"target":target,"point":Vector2i(pos)}
