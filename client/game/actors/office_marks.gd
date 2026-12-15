extends RefCounted

# Rank effects belong to the actor, not to the text label. The rank stays
# applied across redraws, camera changes and temporary low render quality.
var ranks := {}

func sync(session:Dictionary,players:Dictionary,definitions:Array) -> Array:
	var changes := []
	var local:int = session.get("local_id",-1)
	if local>0 and session.has("role_extra"):
		refresh(local,session.role_extra.get(62,0),definitions,changes)
	var nearby:Dictionary = session.get("nearby",{})
	var bots:Dictionary = session.get("bot_headers",{})
	for id in players:
		var peer = nearby.get(id,bots.get(id))
		if peer and id!=local:
			refresh(id,peer.get(62,0),definitions,changes)
	return changes

func refresh(id:int,rank:int,definitions:Array,changes:Array):
	if ranks.get(id)==rank:
		return
	# Clear all office effects first. Some may originate in a buff snapshot.
	ranks[id] = rank
	var effect := 0
	for title in definitions:
		var key:int = title.get("EffectID",0)
		if key>0:
			changes.append({1:id,3:key,7:0})
		if title.ID==rank:
			effect = key
	if effect>0:
		changes.append({1:id,3:effect,5:-1,7:1})
