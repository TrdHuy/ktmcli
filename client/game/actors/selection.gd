extends RefCounted

static func locate(target:int,actors:Array,players:Array,display:Array) -> Variant:
	if target<=0:
		return null
	for player in players:
		if player.id==target and (not display or not player.get("prefs",display)[6]):
			return player.pos
	for entry in actors:
		if not entry.portal and entry.actor[0]==target and (not display or not entry.get("prefs",display)[7]):
			return entry.pos
	return null
