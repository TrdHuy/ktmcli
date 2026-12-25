extends RefCounted

# The ring follows the actor's root, independently of the character model,
# its lift during a jump, and the next target proposed by automatic combat.
static func locate(id:int,origin:Vector2,players:Dictionary,monsters:Dictionary,
		fallen:Dictionary,residents:Dictionary) -> Variant:
	if id<=0:
		return null
	var point:Vector2
	if players.has(id):
		point = players[id].point
	elif monsters.has(id):
		point = monsters[id].point
	elif fallen.has(id):
		point = fallen[id].point
	elif residents.has(id):
		var npc:Dictionary = residents[id]
		point = Vector2(npc[5],npc[6])
	else:
		return null
	return origin+point*Vector2(1,-1)
