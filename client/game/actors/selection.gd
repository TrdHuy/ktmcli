extends RefCounted

static func locate(target:int,actors:Array,players:Array,display:Array) -> Variant:
	if target<=0:
		return null
	if not display or not display[6]:
		for player in players:
			if player.id==target:
				return player.pos
	if not display or not display[7]:
		for entry in actors:
			if not entry.portal and entry.actor[0]==target:
				return entry.pos
	return null
