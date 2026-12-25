extends RefCounted

const Inspect = preload("res://game/inspection.gd")
const Gear = preload("res://game/profile_gear.gd")

static func build(members:Dictionary,session:Dictionary,visuals:Dictionary,items:Dictionary,reserve:bool,sex:int) -> Dictionary:
	var cards := {}
	for id in members:
		var member:Dictionary = members[id]
		# Local creation (50017) only carries the team ID.
		if not member.has("outfit"):
			if id==session.local_id:
				cards[id] = Gear.build(Gear.snapshot(session,reserve),visuals,{},items,sex)
			continue
		var gear := []
		for slot in [1,3,0,15]:
			var item:int = member.outfit[slot]
			if item>0:
				gear.append({2:item,3:slot,4:member.forge,13:member.series})
		var row := {1:id,3:member.sex,4:member.faction,27:gear}
		cards[id] = Inspect.build(111,row,visuals,{},items)
	return cards
