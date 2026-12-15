extends RefCounted

static func entry(db:int,count:int) -> Dictionary:
	return {"id":7,"db":db,"name":"Sample","icon":[],"color":Color.WHITE,"count":count,
		"usable":true,"source":{1:db,2:7,3:-1,7:0,9:count,11:2}}

static func run(root,bag,inventory):
	root.add_child(bag)
	var first := entry(12,3)
	var second := entry(15,5)
	var worn := {1:8,2:2,3:0,7:0,9:1,11:0}
	inventory.load_role([null,first.source,worn,{1:19,2:7,3:-1,7:1,9:1,11:1},{1:20,2:7,3:-1,7:0,9:0,11:3}])
	assert(inventory.slots=={2:first.source} and inventory.first(0)==worn)
	var data := {"capacity":36,"used":1,"slots":{2:first}}
	bag.layout(Vector2(2230,1080))
	bag.display(data,{})
	var grid = bag.grid
	assert(grid.get_child_count()==36 and grid.custom_minimum_size==Vector2(1240,540))
	assert(grid.get_child(0).position==Vector2.ZERO)
	assert(grid.get_child(3).position==Vector2(0,420))
	assert(grid.get_child(4).position==Vector2(140,0))
	assert(grid.get_child(35).position==Vector2(1120,420))
	var slot = grid.get_child(2)
	assert(not slot.disabled and not slot.locked and grid.get_child(1).disabled)
	assert(slot.get_global_rect().size.is_equal_approx(Vector2(120,120)))
	slot.pressed.emit()
	assert(bag.events.pop_front().row[1]==12)
	data.slots[2] = second
	bag.display(data,{})
	slot.pressed.emit()
	assert(bag.events.pop_front().row[1]==15 and grid.get_child(2)==slot)
	second.count = 2
	bag.display(data,{})
	assert(slot.use_time==0)
	bag.before_update([{"reload":true}])
	data.slots = {8:second}
	bag.display(data,{})
	assert(slot.disabled and not slot.entry and grid.get_child(8).use_time<0)
	slot.pressed.emit()
	assert(not bag.events)
	bag.hide()
	assert(not grid.get_child(8).entry)
	bag.display({"capacity":0,"used":0,"slots":{}},{})
	assert(grid.get_child_count()==0 and grid.custom_minimum_size==Vector2.ZERO)
	bag.display(data,{})
	grid.get_child(8).pressed.emit()
	assert(bag.events.size()==1 and bag.events.front().row[1]==15)
	bag.free()
	print("PASS bag column order, bounds, role filters, replacement, reload and reopen")
