extends RefCounted

const Format = preload("res://game/tasks.gd")
const CAPACITY := 100

static func screen(game,session:Dictionary) -> Dictionary:
	var state:Dictionary = session.warehouse
	var result := {"open":state.open,"can_move":game.alive and game.conditions.action_allowed(),
		"money":session.money,"silver":state.silver}
	if state.open or state.changed or session.bag_events:
		var slots := {}
		for row in state.rows:
			if row==null or row[7]!=1 or row[9]<=0 or row[3]>=0 or row[11]<0 or row[11]>=CAPACITY:
				continue
			if game.items.has(str(row[2])):
				var item:Dictionary = game.describe_item(row,row[9])
				item.db = row[1]
				slots[row[11]] = item
		var bag:Dictionary = game.bag()
		for index in bag.slots:
			bag.slots[index].db = game.inventory.slots[index][1]
		result.bag = bag
		result.store = {"capacity":CAPACITY,"slots":slots}
	result.hand_label = Format.money(session.money)
	result.store_label = Format.money(state.silver)
	return result
