extends RefCounted

const Intervals = preload("combat_intervals.gd")

const Quick = preload("quickbar.gd")
const HEAL := 98
const REVIVE := 110
var healer_at := 0
var positive_at := 0
var notices := []
# ktmcore/gameplay: heal, revive and self buff choices come from ktmcore
# gameplay/combat_run, with skills from the shared ktmcore spell book.
var mirror := KtmAid.new()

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

# [faction, route, weapon category or null, equipped] as the core reads it.
static func school(session:Dictionary,weapon:Dictionary) -> Array:
	return [session.get("faction",0),session.get("route",0),weapon.get("Category"),not weapon.is_empty()]

# Mã các buff đang có trên người: server gửi thì theo server, chưa gửi thì theo hiệu ứng đang vẽ.
static func buffs(session:Dictionary,effects:Dictionary) -> Array:
	if not session.has("effects"):
		return effects.keys()
	return session.effects.map(func(entry): return entry[1]) if session.effects is Array else []

static func party(session:Dictionary,players:Dictionary,hero:Vector2,effects:Dictionary):
	if not session.auto_config:
		return null
	var cfg:Dictionary = session.auto_config[1]
	var members := []
	var actors := []
	for key in session.get("members",{}):
		var member:Dictionary = session.members[key]
		members.append([key,member.hp,member.max_hp,member.get("name","")])
		var actor:Dictionary = players.get(key,{})
		if key!=session.get("role",-1) and actor:
			actors.append([key,actor.point,actor.hp,actor.get("dead")])
	var server = null
	if session.has("effects"):
		server = buffs(session,effects)
	# The script reads these only when a check needs them; absent ones stay neutral.
	return {"role":session.get("role",-1),"grouped":session.get("group_id",-1)!=-1,"heal":bool(cfg.get(5,false)),"revive":bool(cfg.get(7,false)),
		"threshold":cfg.get(6,0),"maximum":session.get("vitals",{}).get("limits",[0])[0],"hero":hero,"members":members,"players":actors,
		"effects":effects.keys(),"server_effects":server}

func select(now:int,session:Dictionary,book,players:Dictionary,hero:Vector2,effects:Dictionary,
		weapon:Dictionary,ready:=true,pk_enemy:=false) -> Dictionary:
	var spells = book.core_book()
	if not spells:
		return {}
	var decided:Dictionary = mirror.select(now,spells,school(session,weapon),session.get("learned"),session.get("vitals",{}).get("values",[]),
		session.get("now",0),party(session,players,hero,effects),ready,pk_enemy)
	var choice := {}
	if decided.cast:
		choice = {"id":decided.cast[0],"target":decided.cast[1]}
	notices.append_array(decided.notices)
	healer_at = decided.healer_at
	positive_at = decided.positive_at
	return choice
