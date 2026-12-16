extends RefCounted

const Commerce = preload("res://game/commerce.gd")

const Bag = preload("res://game/bag_items.gd")
const Format = preload("res://game/tasks.gd")
const CAPACITY := 100

static func screen(game,session:Dictionary,context:Dictionary={}) -> Dictionary:
	var bridge := Commerce.bridge()
	var can_move:bool = game.alive and game.conditions.action_allowed()
	var result := {}
	if bridge:
		result = bridge.warehouse(session,game.items,can_move)
	if not bridge or Commerce.mode=="compare":
		var expected := project(session,game.items,can_move)
		if bridge:
			Commerce.compare("warehouse",result,expected)
		result = expected
	if result.has("slots"):
		var slots:Dictionary = result.slots
		result.erase("slots")
		for key in slots:
			var row:Dictionary = slots[key]
			slots[key] = game.describe_item(row,row[9])
		result.bag = Bag.decorate(game.bag(),game.items,context)
		result.store = Bag.decorate({"capacity":CAPACITY,"slots":slots},game.items,context)
	return result

static func project(session:Dictionary,items:Dictionary,can_move:bool) -> Dictionary:
	var state:Dictionary = session.warehouse
	var result := {"owner":session.get("local_id",0),"open":state.open,"can_move":can_move,
		"money":session.money,"silver":state.silver}
	if state.open or state.changed or session.bag_events:
		result.reload = session.bag_events.any(func(change):return change.get("reload",false))
		var slots := {}
		for row in state.rows:
			if row==null or row[7]!=1 or row[9]<=0 or row[3]>=0 or row[11]<0 or row[11]>=CAPACITY:
				continue
			if items.has(str(row[2])):
				slots[row[11]] = row
		result.slots = slots
	result.hand_label = Format.money(session.money)
	result.store_label = Format.money(state.silver)
	return result
