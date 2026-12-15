extends RefCounted

static func run(queue):
	var roles := {2:{},1:{}}
	var monsters := {1:{}}
	var residents := {1:{}}
	var bots := {2:true}
	var old := [0]
	var saved := [1]
	queue.start(old,roles,bots,monsters,residents)
	queue.advance()
	assert(queue.settings(queue.PEER,1,roles[1],saved)==old)
	queue.advance()
	assert(queue.settings(queue.PEER,1,roles[1],saved)==saved)
	assert(queue.settings(queue.PEER,2,roles[2],saved)==old)
	var latest := [2]
	queue.start(saved,roles,bots,monsters,residents)
	queue.advance()
	assert(queue.settings(queue.PEER,1,roles[1],latest)==saved)
	assert(queue.settings(queue.PEER,2,roles[2],latest)==old)
	queue.advance()
	queue.advance()
	assert(queue.settings(queue.PEER,2,roles[2],latest)==latest)
	assert(queue.settings(queue.MONSTER,1,monsters[1],latest)==old)
	queue.advance()
	assert(queue.settings(queue.MONSTER,1,monsters[1],latest)==latest)
	assert(queue.settings(queue.NPC,1,residents[1],latest)==old)
	residents[1] = {}
	assert(queue.settings(queue.NPC,1,residents[1],latest)==latest)
	queue.advance()
	assert(queue.order.is_empty())
	queue.start(saved,roles,bots,monsters,residents)
	queue.reset()
	assert(queue.settings(queue.PEER,2,roles[2],latest)==latest)
