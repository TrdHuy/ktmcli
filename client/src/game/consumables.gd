extends RefCounted

const Intervals = preload("combat_intervals.gd")
const Inventory = preload("inventory.gd")

const NO_FOOD := "Không tìm thấy thức ăn!"

var next := 0
# Đã báo hết thức ăn. Unity báo lại mỗi 5 giây, cả khi không tự đánh; ở đây báo một lần mỗi lượt tự đánh (KiemTheMobile#543).
var hungry := false
# Loại thuốc đã báo hết. Unity báo lại mỗi 5 giây; ở đây mỗi loại báo một lần tới khi có lại, đổi loại hoặc bật lượt tự đánh mới (KiemTheMobile#546).
var told := []
var fought := false
# ktmcore/gameplay: food and medicine choices come from ktmcore
# gameplay/consumables. Item facts are read here.
var mirror := KtmConsumables.new()

# [id, name, usable, life growth or null, mana growth or null] for each id.
static func products(items:Dictionary,ids:Array) -> Array:
	var rows := []
	var seen := {}
	for id in ids:
		if seen.has(id) or not items.has(str(id)):
			continue
		seen[id] = true
		var item:Dictionary = items[str(id)]
		var life = null
		var mana = null
		if item.get("MedicineProp") is Array:
			for stat in item.MedicineProp:
				if stat.MagicName=="lifegrow_v":
					life = int(stat.Value)
				elif stat.MagicName=="managrow_v":
					mana = int(stat.Value)
		rows.append([id,item.get("Name",""),Inventory.usable(item),life,mana])
	return rows

# [db id, item id, count, binding] for each goods row, or null.
static func stock(goods) -> Variant:
	if not goods is Array:
		return null
	# Fixtures and partial updates may leave out the db id or the count.
	return goods.map(func(row): return [row.get(1,0),row.get(2,0),row.get(9,0),row.get(10,0)])

# Nhân vật đang ở trong chuỗi tân thủ (KiemTheMobile#517).
static func novice(session:Dictionary) -> bool:
	return session.get("dojo")!=null and session.dojo.stage>0

# Chuỗi tân thủ không phát thức ăn: tới khi hết thời gian mượn chiêu, hết thức ăn cũng không báo.
static func unfed(session:Dictionary) -> bool:
	return novice(session) or (session.get("dojo")!=null and session.dojo.fade>0)

# rows: kết quả của products().
static func has_food(goods,rows:Array) -> bool:
	var food := rows.filter(func(row): return row[3]!=null or row[4]!=null).map(func(row): return row[0])
	return goods is Array and goods.any(func(row): return row.get(9,0)>0 and food.has(row[2]))

# Loại thuốc nằm trong câu báo của ktmcore. lacking: các loại chọn sẵn đang hết, theo thứ tự ô; một câu có thể gộp cả hai.
static func named(messages:Array,lacking:Array,items:Dictionary) -> Array:
	for group in [lacking]+lacking.map(func(id): return [id]):
		if group and "Không tìm thấy %s!"%", ".join(group.map(func(id): return items[str(id)].get("Name",""))) in messages:
			return group
	return []

# Bình hồi sinh lực dùng được, không tính thức ăn.
static func potion(item:Dictionary) -> bool:
	return Inventory.usable(item) and item.get("MedicineProp") is Array and item.MedicineProp.any(func(stat): return stat.MagicName=="lifepotion_v")

# fighting: đang tự đánh, kể cả đánh quái nhiệm vụ. Có thức ăn thì luôn tự ăn, chỉ câu báo hết mới cần đang tự đánh.
func tick(now:int,session:Dictionary,items:Dictionary,fighting:bool) -> Dictionary:
	var auto:Dictionary = session.auto_config[1] if session.get("auto_config") else {}
	var ids := [auto[12],auto[13]] if auto else []
	if session.goods is Array:
		for row in session.goods:
			ids.append(row[2])
	var rows := products(items,ids)
	var fed := has_food(session.goods,rows)
	if fed or not fighting:
		hungry = false
	var lacking := []
	if auto and session.goods is Array:
		lacking = [auto[12],auto[13]].filter(func(id): return items.has(str(id)) and not session.goods.any(func(row): return row[2]==id and row.get(9,0)>0))
		told = told.filter(func(id): return id in lacking)
	if fighting and not fought:
		told = []
	fought = fighting
	var config = null
	if auto:
		# Loại đã báo hết thì đưa -1: trong túi không có nên việc dùng thuốc không đổi, ktmcore chỉ thôi nhắc.
		var medicine := [auto[12],auto[13]].map(func(id): return -1 if id in told else id)
		config = [bool(auto[4]) and (fed or (fighting and not hungry and not unfed(session))),bool(auto[1]),medicine[0],medicine[1],auto[2],auto[3]]
	var vitals:Dictionary = session.get("vitals",{})
	var body = null if vitals.is_empty() else [vitals.values[0],vitals.values[1],vitals.limits[0],vitals.limits[1]]
	var buffed:bool = session.get("effects") is Array and session.effects.any(func(buff): return buff[1]==100020)
	var result:Dictionary = mirror.tick(now,config,stock(session.goods),rows,buffed,body)
	if NO_FOOD in result.get("messages",[]):
		hungry = true
	told.append_array(named(result.get("messages",[]),lacking.filter(func(id): return id not in told),items))
	return result
