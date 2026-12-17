extends RefCounted

const Grid = preload("res://game/bag_grid.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
const FALLBACK_ICON := "Icon/EquipIcon1.unity3d/hoicham"
var request := {}
var stock := {}
var slots := {}
var equipment := {}
var items := {}
var include_gear := false
# ktmcore/gameplay: placement, limits, warnings and the bag view come from
# ktmcore gameplay/bag Submission. The core holds database ids; `sources`
# maps them to the latest goods rows the host shows and sends.
var mirror := Core.create("gameplay",&"KtmSubmission")
var sources := {}

func native() -> bool:
	return mirror!=null and Core.mode("gameplay")=="native"

func open(data:Dictionary,goods,records:Dictionary):
	request = data
	items = records
	include_gear = data.command==50079
	if mirror:
		mirror.open(data,goods,records)
	sources = Grid.stock(goods,items)
	if native():
		return
	slots.clear()
	equipment = {}
	script_sync(goods)

func sync(goods):
	sources = Grid.stock(goods,items)
	if mirror:
		mirror.sync(goods)
	if not native():
		script_sync(goods)

func script_sync(goods):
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
	if not mirror:
		return script_put(id)
	var result:String = mirror.put(id)
	if native():
		return result
	var expected := script_put(id)
	Core.check("gameplay","submission put",result,expected)
	return expected

func script_put(id:int) -> String:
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
	if mirror:
		mirror.remove(key)
	if not native():
		script_remove(key)

func script_remove(key:int):
	var row:Dictionary = equipment if key==-1 else slots.get(key,{})
	if not row:
		return
	stock[row[1]] = row
	if key==-1:
		equipment = {}
	else:
		slots.erase(key)

func submit() -> Dictionary:
	if not mirror:
		return script_submit()
	var order := order_of(mirror.submit())
	if native():
		return order
	var expected := script_submit()
	Core.check("gameplay","submission submit",order,expected)
	return expected

# The core order names rows by database id; send the matching goods rows.
func order_of(value:Dictionary) -> Dictionary:
	if value.has("warning"):
		return value
	return {"command":value.command,"gear":sources.get(value.gear,{}),
		"rows":value.rows.map(func(db): return sources[db]),"tag":request.tag}

func script_submit() -> Dictionary:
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

func icon_key(row:Dictionary) -> String:
	var item:Dictionary = items[str(row[2])]
	return item.get("IconBundleDir","")+"/"+item.get("Icon","")

func view(icons:Dictionary={},capacity:int=-1) -> Dictionary:
	if not mirror:
		return script_view(icons,capacity)
	# Only the icons these rows can use, so the core needn't copy the atlas list.
	var loaded := [FALLBACK_ICON] if icons.has(FALLBACK_ICON) else []
	for row in sources.values():
		var key := icon_key(row)
		if icons.has(key):
			loaded.append(key)
	var value:Dictionary = mirror.view(loaded,capacity)
	var result := {"bag":{},"capacity":value.capacity,"placed":{},"include_gear":value.include_gear,
		"title":request.title,"message":request.message,"detail":request.detail}
	for part in ["bag","placed"]:
		for index in value[part]:
			var core_cell:Dictionary = value[part][index]
			var row:Dictionary = sources[core_cell.db]
			result[part][index] = {"source":row,"id":row[2],"name":core_cell.name,"count":row[9],
				"equip":core_cell.equip,"strong":core_cell.strong,"unbound":core_cell.unbound,
				"icon":icons.get(core_cell.icon,[]) if core_cell.icon else []}
	if native():
		return result
	var expected := script_view(icons,capacity)
	Core.check("gameplay","submission view",result,expected)
	return expected

func script_view(icons:Dictionary={},capacity:int=-1) -> Dictionary:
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
