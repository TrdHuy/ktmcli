extends RefCounted

const Bag = preload("res://game/bag_items.gd")
const Format = preload("res://game/tasks.gd")
const CAPACITY := 10

static func cells(data:Dictionary,items:Dictionary,context:Dictionary) -> Dictionary:
	Bag.decorate(data,items,context)
	for cell in data.slots.values():
		cell.erase("actions")
	return data

static func inventory(game,context:Dictionary) -> Dictionary:
	return cells(game.bag(),game.items,context)

static func grid(game,rows:Array,context:Dictionary) -> Dictionary:
	var slots := {}
	for i in mini(CAPACITY,rows.size()):
		var row = rows[i]
		if row and game.items.has(str(row[2])):
			slots[i] = game.describe_item(row,row[9])
	return cells({"slots":slots,"capacity":CAPACITY},game.items,context)

static func screen(game,session:Dictionary,context:Dictionary={}) -> Dictionary:
	var data:Dictionary = session.trade.duplicate()
	if not data.open:
		return data
	data.full = data.mine.size()>CAPACITY or data.theirs.size()>CAPACITY
	data.bag = inventory(game,context)
	data.mine = grid(game,data.mine,context)
	data.theirs = grid(game,data.theirs,context)
	data.available = session.money
	# The client computes the tax on incoming silver using signed 32-bit ints.
	var product:int = (data.receive*10)&0xffffffff
	data.tax = (product-0x100000000 if product>0x7fffffff else product)/100
	data.labels = [Format.money(data.offer),Format.money(data.receive),Format.money(data.tax)]
	return data
