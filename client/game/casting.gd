extends RefCounted

const Relations = preload("res://game/relations.gd")
const Quick = preload("res://game/quickbar.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
const Aid = preload("res://game/aid.gd")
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

# ktmcore/gameplay: target choice and cast preparation run in ktmcore
# gameplay/targeting on the state kept here. The scene also writes these
# fields directly, so each step loads them and writes the new values back.
func state() -> Dictionary:
	return {"directional":directional,"waiting":waiting,"selected":selected,"pending":pending,
		"chasing":chasing,"radius":radius}

func apply(next:Dictionary):
	directional = next.directional
	waiting = next.waiting
	selected = next.selected
	pending = next.pending
	chasing = next.chasing
	radius = next.radius

# [id, x, y, hp, camp, type, live point or null] in scene order.
static func mob_rows(monsters:Dictionary,creatures:Dictionary={}) -> Array:
	var rows := []
	for id in monsters:
		var row:Dictionary = monsters[id]
		if row.is_empty():
			continue
		rows.append([id,row[6],row[7],row[9],row.get(12,-1),row.get(17,-1),creatures[id].point if creatures.has(id) else null])
	return rows

# [id, point, nearby, alive, attackable] from the relation layer.
static func people_rows(data:Dictionary,players:Dictionary,allowed:bool) -> Array:
	var rows := []
	for id in players:
		var unit:Dictionary = players[id]
		rows.append([id,unit.point,data.get("nearby",{}).has(id),Relations.alive(data,id,unit),Relations.attackable(data,id,allowed)])
	return rows

func routed(label:String,native:Callable,script:Callable):
	var core = Core.stateless("gameplay",&"KtmCasting")
	if not core:
		return script.call()
	var decided:Dictionary = native.call(core,state())
	var next:Dictionary = decided
	var result = null
	if decided.has("state"):
		next = decided.state
		result = decided.duplicate()
		result.erase("state")
	if Core.mode("gameplay")=="native":
		apply(next)
		return result
	var original = script.call()
	Core.check("gameplay",label,[result,next],[original,state()])
	return original

func reset():
	routed("cast reset",func(core,cast): return core.reset(cast),script_reset)

func script_reset():
	directional = false
	waiting = false
	selected = -1
	pending = -1
	chasing = -1
	radius = 0

func resolve(code:int) -> String:
	var message = routed("cast resolve",func(core,cast): return core.resolve(cast,code),
		func(): return {"message":script_resolve(code)})
	return message.message

func script_resolve(code:int) -> String:
	waiting = false
	if code in [2,7,9]:
		selected = -1
	return MESSAGES.get(code,"")

static func eligible(row:Dictionary,camp:int) -> bool:
	return not row.is_empty() and row[9]>0 and Relations.camp_enemy(camp,row[12],row[17])

func closest(monsters:Dictionary,camp:int,pos:Vector2) -> int:
	return Core.route("gameplay",&"KtmCasting","cast closest",func(core): return core.closest(state(),mob_rows(monsters),camp,pos),
		script_closest.bind(monsters,camp,pos))

func script_closest(monsters:Dictionary,camp:int,pos:Vector2) -> int:
	if eligible(monsters.get(selected,{}),camp):
		return selected
	var nearest := -1
	var best := 800.0
	for key in monsters:
		var row:Dictionary = monsters[key]
		if not eligible(row,camp):
			continue
		var distance := pos.distance_to(Vector2(row[6],row[7]))
		if distance<=best and (nearest==-1 or int(distance-best)<0):
			best = distance
			nearest = key
	return nearest

static func mob_position(id:int,row:Dictionary,creatures:Dictionary) -> Vector2:
	if creatures.has(id):
		return creatures[id].point
	return Vector2(row[6],row[7])

# This second pass happens just before casting, after the attack-range priorities.
# It uses only distance and the live target state, never the HP/element ordering.
func choose_target(skill:Dictionary,data:Dictionary,hero:Vector2,players:Dictionary,allowed:bool,
		training:bool,find_nearest:bool,creatures:Dictionary) -> Dictionary:
	return Core.route("gameplay",&"KtmCasting","cast target",func(core):
		return core.choose_target(state(),skill.Type,skill.TargetType,mob_rows(data.get("monsters",{}),creatures),
			people_rows(data,players,allowed),hero,data.get("camp",0),allowed,training,find_nearest),
		script_choose_target.bind(skill,data,hero,players,allowed,training,find_nearest,creatures))

func script_choose_target(skill:Dictionary,data:Dictionary,hero:Vector2,players:Dictionary,allowed:bool,
		training:bool,find_nearest:bool,creatures:Dictionary) -> Dictionary:
	var none := {"id":-1}
	var chosen := {}
	var valid := false
	var revive:bool = skill.TargetType=="revivable"
	var monsters:Dictionary = data.get("monsters",{})
	if players.has(selected) and data.get("nearby",{}).has(selected):
		var unit:Dictionary = players[selected]
		chosen = {"id":selected,"point":unit.point}
		valid = Relations.alive(data,selected,unit)!=revive and Relations.attackable(data,selected,allowed)!=revive
	elif monsters.has(selected):
		var row:Dictionary = monsters[selected]
		chosen = {"id":selected,"point":mob_position(selected,row,creatures)}
		valid = not revive and eligible(row,data.camp)
	if valid and training:
		return chosen
	if not valid and (not find_nearest or skill.Type==2):
		# The original type-2 revive branch keeps an explicitly selected
		# target, even when it has already recovered. The server decides.
		return chosen if revive and chosen else none
	var nearest := Relations.nearest_enemy(data,players,hero,allowed)
	var distance := hero.distance_to(nearest.point) if nearest else 800.0
	if not training and nearest:
		# Revalidate the replacement against the requested skill.
		return none if revive else nearest
	if valid:
		return chosen
	if revive:
		return none
	for id in monsters:
		var row:Dictionary = monsters[id]
		if not eligible(row,data.camp):
			continue
		var point := mob_position(id,row,creatures)
		var gap := hero.distance_to(point)
		if gap<=distance and (not nearest or int(gap-distance)<0):
			distance = gap
			nearest = {"id":id,"point":point}
	return nearest if nearest else none

func prepare(id:int,book,weapon:Dictionary,session:Dictionary,pos:Vector2,direction:int,again:bool,ally:int=-1,peer:Dictionary={},ignore_target:=false) -> Dictionary:
	var spells = book.core_book() if book.has_method("core_book") else null
	if not spells:
		return script_prepare(id,book,weapon,session,pos,direction,again,ally,peer,ignore_target)
	return routed("cast prepare",func(core,cast):
		return core.prepare(cast,id,spells,Aid.school(session,weapon),session.get("learned"),
			session.get("vitals",{}).get("values",[]),session.get("now",0),mob_rows(session.get("monsters",{})),pos,
			session.get("camp",0),direction,again,session.get("has_stall",false),ally,[peer.id,peer.point] if peer else null,ignore_target),
		script_prepare.bind(id,book,weapon,session,pos,direction,again,ally,peer,ignore_target))

func script_prepare(id:int,book,weapon:Dictionary,session:Dictionary,pos:Vector2,direction:int,again:bool,ally:int=-1,peer:Dictionary={},ignore_target:=false) -> Dictionary:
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
			if selected==-1:
				return {"warning":"Không tìm thấy mục tiêu xung quanh!"}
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
