extends RefCounted

const Bag = preload("res://game/bag_items.gd")
const Format = preload("res://game/tasks.gd")
const CAPACITY := 100

static func screen(game,session:Dictionary,context:Dictionary={}) -> Dictionary:
	var state:Dictionary = session.warehouse
	var result := {"owner":session.get("local_id",0),"open":state.open,"can_move":game.alive and game.conditions.action_allowed(),
		"money":session.money,"silver":state.silver}
	if state.open or state.changed or session.bag_events:
		result.reload = session.bag_events.any(func(change):return change.get("reload",false))
		var slots := {}
		for row in state.rows:
			if row==null or row[7]!=1 or row[9]<=0 or row[3]>=0 or row[11]<0 or row[11]>=CAPACITY:
				continue
			if game.items.has(str(row[2])):
				var item:Dictionary = game.describe_item(row,row[9])
				slots[row[11]] = item
		var bag:Dictionary = game.bag()
		result.bag = Bag.decorate(bag,game.items,context)
		result.store = Bag.decorate({"capacity":CAPACITY,"slots":slots},game.items,context)
	result.hand_label = Format.money(session.money)
	result.store_label = Format.money(state.silver)
	return result
