extends RefCounted
# Món có tên hình không nằm trong gói được trỏ sang hình khác ngay khi nạp gói, nên mọi bảng cùng thấy một hình.
# Gói có hình đúng tên thì hình đó luôn thắng. item_art.json: real là hình thật đã soi bằng mắt, borrowed là hình mượn tạm.
const SOURCE = preload("item_art.json")
static var table:Dictionary = SOURCE.data
const PLACES := ["Icon/EquipIcon1.unity3d/","Icon/EquipIcon2.unity3d/","Resources/Item/MapSprite.unity3d/MapSprite/"]
const SEX := 8

static func find(sprite:String,icons:Dictionary) -> String:
	if sprite.is_empty():
		return ""
	for place in PLACES:
		if icons.has(place+sprite):
			return place+sprite
	return ""

# Cùng một hình được cắt hai cỡ: "tên" là cỡ lớn, "tên_s" là cỡ nhỏ.
static func same_name(sprite:String,icons:Dictionary) -> String:
	var small := sprite+"_s"
	for name in ([sprite.trim_suffix("_s"),sprite] if sprite.ends_with("_s") else [sprite,small]):
		var key := find(name,icons)
		if key:
			return key
	return ""

static func listed(sprite:String) -> String:
	if table.borrowed.has(sprite):
		return table.borrowed[sprite]
	for pattern in table.borrowed:
		if "*" in pattern and sprite.match(pattern):
			return table.borrowed[pattern]
	return ""

static func sex(item:Dictionary) -> int:
	for need in item.get("ListReqProp",[]):
		if int(need.ReqPropType)==SEX:
			return int(need.ReqPropValue)
	return -1

# Trang bị cùng loại, mặc được cho cùng giới, ưu tiên cùng bộ, cùng cấp rồi giá trị gần nhất.
static func nearest(item:Dictionary,items:Dictionary,lenders:Array) -> String:
	var gender := sex(item)
	var best := ""
	var rank := []
	for id in lenders:
		var other:Dictionary = items[id]
		# Phần lớn món khác nhóm hoặc khác cấp: bỏ sớm, khỏi so từng mục.
		if best and rank[0]==0 and rank[2]==0 and (other.Genre!=item.Genre or (other.Level!=item.Level and other.SuiteID!=item.SuiteID)):
			continue
		var score := [int(other.Genre!=item.Genre),int(item.SuiteID<=0 or other.SuiteID!=item.SuiteID),
			absi(int(other.Level-item.Level)),absi(int(other.ItemValue-item.ItemValue)),
			int(other.Series!=item.Series),absi(int(other.ItemID-item.ItemID))]
		if best and not score<rank:
			continue
		var fit := sex(other)
		if fit==-1 or fit==gender:
			best = id
			rank = score
	return best

# Các món có hình, xếp theo loại trang bị.
static func shelves(items:Dictionary,missing:Dictionary) -> Dictionary:
	var result := {}
	for id in items:
		var item:Dictionary = items[id]
		if not missing.has(id) and item.get("IsEquip",false):
			result.get_or_add(item.DetailType,[]).append(id)
	return result

# Trả về mã món -> {key, real, by}: by là "tên", "bảng", "món <mã>" hoặc "mặc định".
static func choose(items:Dictionary,icons:Dictionary) -> Dictionary:
	var missing := {}
	for id in items:
		var item:Dictionary = items[id]
		if not icons.has(item.get("IconBundleDir","")+"/"+item.get("Icon","")):
			missing[id] = {}
	var known := {}
	var lenders := {}
	for id in missing:
		var item:Dictionary = items[id]
		var sprite:String = item.get("Icon","")
		var key := find(table.real_items.get(id,table.real.get(sprite,"")),icons)
		if key:
			missing[id] = {"key":key,"real":true,"by":"bảng"}
			continue
		key = same_name(sprite,icons)
		if key:
			missing[id] = {"key":key,"real":true,"by":"tên"}
			continue
		key = find(table.borrowed_items.get(id,""),icons)
		if not key:
			key = find(listed(sprite),icons)
		if key:
			missing[id] = {"key":key,"real":false,"by":"bảng"}
			continue
		if item.get("IsEquip",false):
			var group := [item.DetailType,sprite,sex(item),item.Level,item.SuiteID]
			if not known.has(group):
				if lenders.is_empty():
					lenders = shelves(items,missing)
				known[group] = nearest(item,items,lenders.get(item.DetailType,[]))
			var lender:String = known[group]
			if lender:
				missing[id] = {"key":items[lender].IconBundleDir+"/"+items[lender].Icon,"real":false,"by":"món "+lender}
				continue
		key = find(table.default,icons)
		if key:
			missing[id] = {"key":key,"real":false,"by":"mặc định"}
	return missing

static func apply(items:Dictionary,icons:Dictionary):
	var chosen := choose(items,icons)
	for id in chosen:
		if chosen[id]:
			var key:String = chosen[id].key
			items[id].IconBundleDir = key.get_base_dir()
			items[id].Icon = key.get_file()
