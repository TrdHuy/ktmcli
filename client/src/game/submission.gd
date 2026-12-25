extends RefCounted

const Grid = preload("res://game/bag_grid.gd")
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
var mirror := KtmSubmission.new()
var sources := {}

func open(data:Dictionary,goods,records:Dictionary):
	request = data
	items = records
	include_gear = data.command==50079
	mirror.open(data,goods,records)
	sources = Grid.stock(goods,items)

func sync(goods):
	sources = Grid.stock(goods,items)
	mirror.sync(goods)

func put(id:int) -> String:
	return mirror.put(id)

func remove(key:int):
	mirror.remove(key)

func submit() -> Dictionary:
	return order_of(mirror.submit())

# The core order names rows by database id; send the matching goods rows.
func order_of(value:Dictionary) -> Dictionary:
	if value.has("warning"):
		return value
	return {"command":value.command,"gear":sources.get(value.gear,{}),
		"rows":value.rows.map(func(db): return sources[db]),"tag":request.tag}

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
	return result
