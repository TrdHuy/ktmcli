extends RefCounted

const Intervals = preload("res://game/combat_intervals.gd")

const Quick = preload("res://game/quickbar.gd")
const HEAL := 98
const REVIVE := 110
var healer_at := 0
var positive_at := 0
var notices := []

func drain() -> Array:
	var result := notices
	notices = []
	return result

static func low(hp:int,limit:int,threshold:int) -> bool:
	# The party snapshot is separate from the live sprite. In particular,
	# the HP snapshot can still be zero after the actor has been revived.
	if limit==0:
		return false
	var scaled:int = ((hp*100+2147483648)&0xffffffff)-2147483648
	@warning_ignore("integer_division")
	return scaled/limit<threshold

static func patients(id:int,session:Dictionary,players:Dictionary,hero:Vector2) -> Array:
	var cfg:Dictionary = session.auto_config[1]
	if (id==HEAL and not cfg[5]) or (id==REVIVE and not cfg[7]):
		return []
	var stats:Dictionary = session.vitals
	if session.group_id==-1:
		if id==HEAL and low(stats.values[0],stats.limits[0],cfg[6]):
			return [{"target":session.role,"notice":"Tự buff máu cho bản thân"}]
		return []
	var rows := []
	for key in session.members:
		var member:Dictionary = session.members[key]
		var actor:Dictionary = players.get(key,{}) if key!=session.role else {"point":hero,"hp":stats.values[0]}
		if not actor:
			continue
		var distance := hero.distance_to(actor.point)
		var dead:bool = actor.get("dead",actor.hp<=0)
		if id==HEAL and not dead and low(member.hp,member.max_hp,cfg[6]):
			# Unity announces the heal before the strict range check.
			rows.append({"target":key if distance<600 else -1,
				"notice":"Thực hiện buff máu cho đồng đội: "+member.get("name","")})
		elif id==REVIVE and distance<500 and (dead or actor.hp==0):
			rows.append({"target":key,"notice":"Đã hồi sinh cho đồng đội: "+member.get("name","")})
	return rows

static func recipient(id:int,session:Dictionary,players:Dictionary,hero:Vector2) -> int:
	for patient in patients(id,session,players,hero):
		if patient.target>=0:
			return patient.target
	return -1

static func has_buff(id:int,session:Dictionary,effects:Dictionary) -> bool:
	# The server list includes effects no longer drawn in the timed strip.
	if session.has("effects"):
		if session.effects is Array:
			for entry in session.effects:
				if entry[1]==id:
					return true
		return false
	return effects.has(id)

static func available(row:Dictionary,session:Dictionary,book,weapon:Dictionary) -> Dictionary:
	var level := Quick.level(row)
	if not level or level>100:
		return {}
	var skill:Dictionary = book.skill(row[2])
	if not skill or Quick.validate(skill,weapon,session.faction,session.route):
		return {}
	if Quick.resources(skill,book.properties(row[2],level),session.vitals.values):
		return {}
	return skill

func select(now:int,session:Dictionary,book,players:Dictionary,hero:Vector2,effects:Dictionary,
		weapon:Dictionary,ready:=true,pk_enemy:=false) -> Dictionary:
	if not session.learned is Array or not session.auto_config:
		return {}
	var choice := {}
	# Both checks run before the waiting-for-skill gate. An unavailable
	# cast consumes the check; it must not be queued for a later target.
	if session.faction==5 and now>=healer_at:
		healer_at = now+Intervals.HEAL
		for row in session.learned:
			var id:int = row[2]
			if id not in [HEAL,REVIVE] or not available(row,session,book,weapon):
				continue
			var matches := patients(id,session,players,hero)
			for patient in matches:
				notices.append(patient.notice)
				if not ready or choice or patient.target<0:
					continue
				if Quick.cooldown(session.learned,id,session.now).left>0:
					notices.append("Kỹ năng đang trong trạng thái phục hồi!")
					continue
				# In PK, a nearby living enemy replaces the temporary target
				# and fails the revive skill's second validity check.
				if id==REVIVE and pk_enemy:
					notices.append("Không tìm thấy mục tiêu xung quanh!")
					continue
				choice = {"id":id,"target":patient.target}
			if matches and session.group_id==-1:
				break
	if now>=positive_at:
		positive_at = now+Intervals.BUFF
		if ready and not choice:
			for row in session.learned:
				var id:int = row[2]
				if id in [HEAL,REVIVE,861,839] or has_buff(id,session,effects):
					continue
				var skill:Dictionary = book.skill(id)
				if not skill or skill.Type!=2 or skill.TargetType not in ["self","team"]:
					continue
				if Quick.cooldown(session.learned,id,session.now).left>0:
					continue
				if available(row,session,book,weapon):
					return {"id":id,"target":-1}
	return choice
