extends RefCounted

const Grid = preload("res://game/bag_grid.gd")
var available := []
var request := {}
var stock := {}
var slots := {}
var equipment := {}
var items := {}
var include_gear := false

func open(data:Dictionary,goods,records:Dictionary):
	request = data
	items = records
	include_gear = data.command==50079
	slots.clear()
	equipment = {}
	sync(goods)

func sync(goods):
	stock = Grid.stock(goods,items)
	available = stock.keys()
	if equipment:
		equipment = retain(equipment)
	for index in slots.keys():
		var row := retain(slots[index])
		if row:
			slots[index] = row
		else:
			slots.erase(index)

func retain(previous:Dictionary) -> Dictionary:
	var current:Dictionary = stock.get(previous[1],{})
	if not current or current[2]!=previous[2]:
		return {}
	stock.erase(previous[1])
	return current

func put(id:int) -> String:
	if not stock.has(id):
		return ""
	var row:Dictionary = stock[id]
	if include_gear and items.get(str(row[2]),{}).get("IsEquip",false):
		if equipment:
			return "Hãy gỡ trang bị hiện tại xuống trước!"
		equipment = row
		stock.erase(id)
		return ""
	for key in 15:
		if not slots.has(key):
			slots[key] = row
			stock.erase(id)
			return ""
	return "Số lượng nguyên liệu đặt vào đã tối đa, không thể đặt thêm!" if include_gear else "Số lượng vật phẩm đặt vào đã tối đa, không thể đặt thêm!"

func remove(key:int):
	var row:Dictionary = equipment if key==-1 else slots.get(key,{})
	if not row:
		return
	stock[row[1]] = row
	if key==-1:
		equipment = {}
	else:
		slots.erase(key)

func submit() -> Dictionary:
	if include_gear and not equipment:
		return {"warning":"Hãy đặt vào trang bị!"}
	if (not include_gear or request.required) and not slots:
		return {"warning":"Chưa đặt vào vật phẩm!"}
	var ordered := []
	for i in 15:
		if slots.has(i):
			ordered.append(slots[i])
	return {"command":request.command,"gear":equipment,"rows":ordered,"tag":request.tag}

func name_of(row:Dictionary) -> String:
	return items.get(str(row[2]),{}).get("Name",str(row[2]))+" × "+str(row[9])

func view() -> Dictionary:
	var placed := []
	var bag := []
	for id in available:
		if stock.has(id):
			bag.append([name_of(stock[id]),id])
	if equipment:
		placed.append([name_of(equipment),-1])
	for i in 15:
		if slots.has(i):
			placed.append([name_of(slots[i]),i])
	return {"bag":bag,"placed":placed,"title":request.title,"message":request.message,"detail":request.detail}
