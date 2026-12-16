extends RefCounted

const Commerce = preload("res://game/commerce.gd")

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

static func select_slots(items:Dictionary,rows:Array) -> Dictionary:
	var slots := {}
	for i in mini(CAPACITY,rows.size()):
		var row = rows[i]
		if row and items.has(str(row[2])):
			slots[i] = row
	return slots

static func display_slots(game,slots:Dictionary,context:Dictionary) -> Dictionary:
	for i in slots:
		var row:Dictionary = slots[i]
		slots[i] = game.describe_item(row,row[9])
	return cells({"slots":slots,"capacity":CAPACITY},game.items,context)

static func grid(game,rows:Array,context:Dictionary) -> Dictionary:
	return display_slots(game,select_slots(game.items,rows),context)

static func screen(game,session:Dictionary,context:Dictionary={}) -> Dictionary:
	var data:Dictionary = session.trade.duplicate()
	if not data.open:
		return data
	var bridge := Commerce.bridge()
	var selection := {}
	if bridge:
		selection = bridge.exchange(data,session.money,game.items)
	if not bridge or Commerce.mode=="compare":
		var expected := project(data,session.money,game.items)
		if bridge:
			Commerce.compare("exchange",selection,expected)
		selection = expected
	data.merge(selection,true)
	data.bag = inventory(game,context)
	data.mine = display_slots(game,data.mine,context)
	data.theirs = display_slots(game,data.theirs,context)
	return data

static func project(data:Dictionary,money:int,items:Dictionary) -> Dictionary:
	# The client computes the tax on incoming silver using signed 32-bit ints.
	var product:int = (data.receive*10)&0xffffffff
	var tax:int = (product-0x100000000 if product>0x7fffffff else product)/100
	return {"full":data.mine.size()>CAPACITY or data.theirs.size()>CAPACITY,
		"mine":select_slots(items,data.mine),"theirs":select_slots(items,data.theirs),
		"available":money,"tax":tax,"labels":[Format.money(data.offer),Format.money(data.receive),Format.money(tax)]}
