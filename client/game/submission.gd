extends RefCounted

const Grid = preload("res://game/bag_grid.gd")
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
		# The equipment form checks for a slot component and replaces
		# its contents. Only the item-only form checks for an empty slot.
		if include_gear or not slots.has(key):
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

func cell(row:Dictionary,icons:Dictionary) -> Dictionary:
	var item:Dictionary = items[str(row[2])]
	var key:String = item.get("IconBundleDir","")+"/"+item.get("Icon","")
	var gear:bool = item.get("IsEquip",false)
	return {"source":row,"id":row[2],"name":item.Name,"count":row[9],"equip":gear,
		"strong":row.get(12,-1) if gear else -1,"unbound":not gear and row.get(10,0)==0,
		"icon":icons.get(key,icons.get("Icon/EquipIcon1.unity3d/hoicham",[]))}

func view(icons:Dictionary={},capacity:int=-1) -> Dictionary:
	var placed := {}
	var bag := {}
	var count := maxi(capacity,0)
	for row in stock.values():
		var index:int = row.get(11,bag.size())
		if capacity<0 or index<capacity:
			bag[index] = cell(row,icons)
			count = maxi(count,index+1)
	if equipment:
		placed[-1] = cell(equipment,icons)
	for index in slots:
		placed[index] = cell(slots[index],icons)
	return {"bag":bag,"capacity":count,"placed":placed,"include_gear":include_gear,
		"title":request.title,"message":request.message,"detail":request.detail}
