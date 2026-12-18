extends RefCounted

static var stall_poses_core := KtmStallPoses.new()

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
	var titles := {}
	for id in nearby:
		var title = nearby[id].get(33)
		titles[id] = title if title else ""
	var health := {}
	for id in players:
		health[id] = players[id].hp
	var decided:Dictionary = stall_poses_core.update(vendors,titles,health)
	vendors.clear()
	vendors.merge(decided.vendors)
	for id in decided.stops:
		stop(players[id].posture,players[id].motion,decided.stops[id])
