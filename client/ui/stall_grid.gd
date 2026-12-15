extends ScrollContainer

const Item = preload("res://ui/item_box.gd")
var grid := GridContainer.new()
var selected := -1
var slots := []

func _ready():
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	grid.columns = 4
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	add_child(grid)

func select(index:int):
	selected = index if index>=0 and index<slots.size() else -1

func display(rows:Array,textures:Dictionary,capacity:int):
	selected = -1
	slots = []
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	var records := {}
	slots.resize(rows.size())
	for position in rows.size():
		var index:int = rows[position].source.get(11,-1)
		if index<0 or index>=capacity or records.has(index):
			index = records.size()
			while records.has(index):
				index += 1
		records[index] = position
		capacity = maxi(capacity,index+1)
	for index in capacity:
		var cell := Item.new()
		grid.add_child(cell)
		if not records.has(index):
			cell.display({},textures,false)
			continue
		var row:Dictionary = rows[records[index]]
		slots[records[index]] = cell
		cell.display({"name":row.name,"icon":row.get("icon",[]),"id":row.id,"count":row.amount,
			"unbound":not row.locked,"tier":row.get("tier",0)},textures,false)
