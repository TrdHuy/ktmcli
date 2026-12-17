extends RefCounted

const Core = preload("res://infra/network/driver/core_mode.gd")

# A name broadcast stops movement immediately, unlike the delayed sit command.
static func stop(posture,motion,selling:bool):
	motion.cancel()
	motion.packet = {}
	motion.held = false
	posture.cancel()
	posture.seated = selling

# ktmcore/gameplay: who sits or stands comes from ktmcore gameplay/commerce
# StallPoses. The host stops its own posture and motion objects.
static func update(vendors:Dictionary,nearby:Dictionary,players:Dictionary):
	var core = Core.stateless("gameplay",&"KtmStallPoses")
	if not core:
		script_update(vendors,nearby,players)
		return
	var titles := {}
	for id in nearby:
		var title = nearby[id].get(33)
		titles[id] = title if title else ""
	var health := {}
	for id in players:
		health[id] = players[id].hp
	var decided:Dictionary = core.update(vendors,titles,health)
	if Core.mode("gameplay")!="native":
		var stops := script_update(vendors,nearby,players)
		Core.check("gameplay","stall poses",[decided.vendors,decided.stops],[vendors,stops])
		return
	vendors.clear()
	vendors.merge(decided.vendors)
	for id in decided.stops:
		stop(players[id].posture,players[id].motion,decided.stops[id])

# Returns {id: selling} for each player it stopped.
static func script_update(vendors:Dictionary,nearby:Dictionary,players:Dictionary) -> Dictionary:
	var stops := {}
	for id in vendors.keys():
		if not players.has(id) or players[id].hp<=0 or not nearby.get(id,{}).get(33):
			vendors.erase(id)
			if players.has(id) and players[id].hp>0:
				stop(players[id].posture,players[id].motion,false)
				stops[id] = false
	for id in nearby:
		var title = nearby[id].get(33)
		if title and players.has(id) and players[id].hp>0 and vendors.get(id)!=title:
			stop(players[id].posture,players[id].motion,true)
			vendors[id] = title
			stops[id] = true
	return stops
