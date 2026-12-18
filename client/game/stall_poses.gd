extends RefCounted

# A name broadcast stops movement immediately, unlike the delayed sit command.
static func stop(posture,motion,selling:bool):
	motion.cancel()
	motion.packet = {}
	motion.held = false
	posture.cancel()
	posture.seated = selling

static func update(vendors:Dictionary,nearby:Dictionary,players:Dictionary):
	for id in vendors.keys():
		if not players.has(id) or players[id].hp<=0 or not nearby.get(id,{}).get(33):
			vendors.erase(id)
			if players.has(id) and players[id].hp>0:
				stop(players[id].posture,players[id].motion,false)
	for id in nearby:
		var title = nearby[id].get(33)
		if title and players.has(id) and players[id].hp>0 and vendors.get(id)!=title:
			stop(players[id].posture,players[id].motion,true)
			vendors[id] = title
