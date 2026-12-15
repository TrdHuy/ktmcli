extends RefCounted

static func locate(target:int,actors:Array,players:Array,display:Array) -> Variant:
	if target<=0:
		return null
	for player in players:
		if player.id==target and (not display or not player.get("prefs",display)[6]):
			return player.pos
	const Index = preload("res://game/actors/sprite_index.gd")
	for entry in actors:
		if entry.portal:
			continue
		var id:int = entry.actor[0]
		if entry.actor.size()==3 and not entry.actor[2]:
			id += Index.NPC_BASE
		if id==target and (not display or not entry.get("prefs",display)[7]):
			return entry.pos
	return null
