extends RefCounted

# The trip and the one-second delay between sales can change the bag.
# Check the authoritative role snapshot again at dispatch, not just the db id.
static func request(order:Dictionary,role:int,character:Dictionary) -> String:
	if role<=0 or role!=order.get("owner",-1) or character.get(1,-1)!=role:
		return ""
	var expected:Dictionary = order.get("snapshot",{})
	if not expected or not character.get(27) is Array:
		return ""
	for row in character[27]:
		if row and row.get(1,-1)==order.get("sell",-1):
			if row[1]>0 and row[3]<0 and row[7]==0 and row[4]<=0 and row[9]>0 and row==expected:
				return "%d:%d"%[role,row[1]]
			return ""
	return ""
