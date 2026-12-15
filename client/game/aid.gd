extends RefCounted

const Quick = preload("res://game/quickbar.gd")
var healer_at := 0
var positive_at := 0

static func low(hp:int,limit:int,threshold:int) -> bool:
	return hp>0 and limit>0 and int(hp*100.0/limit)<threshold

static func recipient(id:int,session:Dictionary,players:Dictionary,hero:Vector2) -> int:
	var cfg:Dictionary = session.auto_config[1]
	if id==98 and not cfg[5] or id==110 and not cfg[7]:
		return -1
	var stats:Dictionary = session.vitals
	if session.group_id==-1:
		if id==98 and low(stats.values[0],stats.limits[0],cfg[6]):
			return session.role
		return -1
	for key in session.members:
		var member:Dictionary = session.members[key]
		var actor:Dictionary = players.get(key,{}) if key!=session.role else {"point":hero,"hp":stats.values[0]}
		if not actor:
			continue
		var distance := hero.distance_to(actor.point)
		if id==98 and actor.hp>0 and distance<600 and low(member.hp,member.max_hp,cfg[6]):
			return key
		if id==110 and actor.hp==0 and distance<500:
			return key
	return -1

func select(now:int,session:Dictionary,book,players:Dictionary,hero:Vector2,effects:Dictionary,weapon:Dictionary) -> Dictionary:
	if not session.learned is Array or not session.auto_config:
		return {}
	var healing:bool = session.faction==5 and now>=healer_at
	var positive := now>=positive_at
	if not healing and not positive:
		return {}
	if healing:
		healer_at = now+1000
	if positive:
		positive_at = now+10000
	for group in [0,1]:
		if (group==0 and not healing) or (group==1 and not positive):
			continue
		for learned in session.learned:
			var id:int = learned[2]
			var level := Quick.level(learned)
			if not level or level>100 or id in [861,839] or (group==0)!=(id in [98,110]):
				continue
			var skill:Dictionary = book.skill(id)
			if not skill or Quick.cooldown(session.learned,id,session.now).left>0:
				continue
			var target := -1
			if group==0:
				target = recipient(id,session,players,hero)
				if target<0:
					continue
			elif skill.Type!=2 or skill.TargetType not in ["self","team"] or effects.has(id):
				continue
			if Quick.validate(skill,weapon,session.faction,session.route):
				continue
			if Quick.resources(skill,book.properties(id,level),session.vitals.values):
				continue
			return {"id":id,"target":target}
	return {}
