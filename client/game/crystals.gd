extends RefCounted

var levels := {}
var stones := {}

func load_items(goods:Dictionary):
	for key in goods:
		var item:Dictionary = goods[key]
		if item.Category==0 and item.Genre==18 and item.DetailType==1 and int(item.ParticularType) in [1,114]:
			stones[int(key)] = item
			levels[int(item.Level)*2+int(item.BindType)] = int(key)

func combine(rows:Array,bound:bool) -> Dictionary:
	var quote := {"fee":0,"low":-1,"high":-1,"lo":0,"hi":0}
	var total := 0
	for row in rows:
		if not stones.has(row[2]):
			return quote
		if row[10]==1:
			bound = true
		total += int(stones[row[2]].ItemValue)
	if total<=0:
		return quote
	for level in range(12,0,-1):
		var low:int = levels.get(level*2+int(bound),-1)
		if low<0 or stones[low].ItemValue>total:
			continue
		quote.fee = int(total/10.0)
		quote.low = low
		quote.high = levels.get((level+1)*2+int(bound),-1)
		if level>=12:
			quote.hi = 1
			break
		var left := int(stones[quote.high].ItemValue)-total
		var right := total-int(stones[low].ItemValue)
		quote.lo = probability(left,left+right)
		quote.hi = probability(right,left+right)
		break
	return quote

static func probability(weight:int,total:int) -> int:
	var scaled := Vector2(weight,0)*100.0/Vector2(total,1).x
	return floori(scaled.x+0.5)

var slots := {}
var bound := true

func selected() -> Array:
	var rows := []
	for i in 15:
		if slots.has(i):
			rows.append(slots[i])
	return rows

func add(row:Dictionary) -> String:
	if mode:
		return choose(row)
	if not stones.has(row[2]) or selected().any(func(item):return item[1]==row[1]):
		return ""
	for i in 15:
		if not slots.has(i):
			slots[i] = row
			return ""
	return "Túi Huyền Tinh đã đầy, không thể đặt thêm vào!"

func order(money:int,locked:int) -> Dictionary:
	if mode:
		return split_order()
	var rows := selected()
	if not rows:
		return {"warning":"Hãy đặt vào Huyền Tinh!"}
	var quote := combine(rows,bound)
	if quote.fee<=0:
		return {"warning":"Hãy đặt vào tối thiểu 2 viên Huyền Tinh để tiến hành ghép!"}
	if (locked if bound else money)<quote.fee:
		return {"warning":("Bạc khóa" if bound else "Bạc")+" mang theo không đủ để ghép Huyền Tinh!"}
	return {"command":50048,"stones":rows.map(func(row):return row[1]),"currency":0 if bound else 1}

var stock := {}
var money := 0
var locked := 0

func sync(session:Dictionary):
	money = session.money
	locked = session.locked
	stock = preload("res://game/bag_grid.gd").stock(session.goods,resources)
	for index in slots.keys():
		var before:Dictionary = slots[index]
		var row:Dictionary = stock.get(before[1],{})
		if not row or row[2]!=before[2] or not allowed(row):
			slots.erase(index)
		else:
			slots[index] = row
	if mode in [-1,-2]:
		preview = split_stones(slots[0],resources,prices,ratio,mode==-1) if slots else []

func view(items:Dictionary) -> Dictionary:
	var rows := selected()
	var ids := rows.map(func(row):return row[1])
	var result := {"slots":[],"bag":[],"bound":bound,"text":"Phí 0"}
	for id in stock:
		var item:Dictionary = items.get(str(stock[id][2]),{})
		if item and not ids.has(id):
			result.bag.append([item.Name,id if allowed(stock[id]) else null])
	for i in 15:
		if slots.has(i):
			result.slots.append([items[str(slots[i][2])].Name,i])
	result.mode = mode
	if mode==REFINE:
		var amount := maxi(0,quantity(slots[0])) if slots else 0
		result.text = "%s × %d"%[items[STONE].Name,amount]
		return result
	if mode:
		var products := PackedStringArray()
		var counts := {}
		if slots:
			for id in preview:
				counts[id] = counts.get(id,0)+1
		for id in counts:
			products.append("%s × %d (khóa)"%[stones[id].Name,counts[id]])
		result.text = "\n".join(products)
		return result
	var quote := combine(rows,bound)
	if quote.fee>0:
		result.text = "Phí %d"%quote.fee
		for key in [["low","lo"],["high","hi"]]:
			if stones.has(quote[key[0]]):
				result.text += "\n%s · %d%%"%[stones[quote[key[0]]].Name,quote[key[1]]]
	return result

func split_stones(row:Dictionary,items:Dictionary,prices:Dictionary,percent:int,gear:bool) -> Array:
	var item:Dictionary = items.get(str(row[2]),{})
	if not item:
		return []
	var amount := int(item.ItemValue)
	if gear:
		amount = 0
		for entry in prices.List_Enhance_Value:
			if entry.EnhanceTimes<=row[4]:
				amount += int(entry.Value)
		for entry in prices.List_Equip_Type_Rate:
			if entry.EquipType==item.DetailType:
				amount *= int(entry.Value/100.0)
				break
	var rate := Vector2(percent/100.0,0).x
	var value := Vector2(Vector2(amount,0).x*rate,0).x
	var output := []
	for pass_index in 9:
		for level in range(12,0,-1):
			var id:int = levels[level*2+row[10]]
			var unit:float = stones[id].ItemValue
			var quotient := Vector2(value/Vector2(unit,0).x,0).x if gear else value/unit
			var count := floori(quotient)
			if count>1:
				if level>4:
					for i in count:
						output.append(id)
				value = Vector2(fmod(value,Vector2(unit,0).x),0).x if gear else fmod(value,unit)
				break
		if value<stones[levels[2]].ItemValue:
			break
	return output

const REFINE := 50138
const STONE := "506"
var mode := 0
var minimum := 0
var ratio := 0
var preview := []
var resources := {}
var prices := {}

func configure(name:String,args,items:Dictionary,values:Dictionary) -> bool:
	if name=="UIEquipRefineToFS":
		mode = REFINE
	elif name!="UICrystalStoneSynthesis":
		if not args is Array or args.size()<2:
			return false
		mode = -1 if name=="UISplitEquipCrystalStones" else -2
		minimum = args[0]
		ratio = args[1]
	resources = items
	prices = values
	load_items(items)
	return true

# Zero is a valid preview for an eligible mantle. Negative means ineligible.
static func refined(row:Dictionary,item:Dictionary,now:int) -> int:
	if not item.get("IsEquip",false) or row[4]>0:
		return -1
	var cost := int(item.MakeCost)
	if item.DetailType==17:
		if not row.get(6):
			return int(cost/1000.0)
		var expiry := preload("res://game/math/values.gd").milliseconds(row[6])
		var days := floori((expiry-now)/86400000.0)
		return int(days*cost/30000.0) if days>=1 else -1
	if not row.get(14) or not row[14].get(3) or row[10]==1 or item.Level<7 or cost<1000:
		return -1
	return int(cost/1000.0)

func quantity(row:Dictionary) -> int:
	var now := preload("res://game/math/values.gd").milliseconds(Time.get_datetime_string_from_system(false))
	return refined(row,resources.get(str(row[2]),{}),now)

func allowed(row:Dictionary) -> bool:
	if mode==REFINE:
		return quantity(row)>=0
	if mode==-1:
		return resources.get(str(row[2]),{}).get("IsEquip",false)
	return stones.has(row[2])

func choose(row:Dictionary) -> String:
	if not allowed(row):
		return ""
	if slots:
		return "Hãy gỡ trang bị hiện tại xuống trước!" if mode in [-1,REFINE] else "Hãy gỡ Huyền Tinh hiện tại xuống trước!"
	if mode==-1 and row[4]<minimum:
		return "Chỉ có trang bị sau khi cường hóa cấp %d trở lên mới có thể tách Huyền Tinh!"%minimum
	if mode==-2 and stones[row[2]].Level<minimum:
		return "Chỉ có Huyền Tinh từ cấp %d trở lên mới có thể tách!"%minimum
	slots[0] = row
	if mode==REFINE:
		return ""
	preview = split_stones(row,resources,prices,ratio,mode==-1)
	return ""

func split_order() -> Dictionary:
	if mode==REFINE:
		return {"command":REFINE,"item":slots[0][1]} if slots else {"warning":"Hãy đặt vào trang bị!"}
	if not slots:
		return {"warning":"Hãy đặt vào trang bị cần tách!" if mode==-1 else "Hãy đặt vào Huyền Tinh cần tách!"}
	var row:Dictionary = slots[0]
	if mode==-1 and row[4]<minimum:
		return {"warning":"Chỉ có trang bị sau khi tách cấp %d trở lên mới có thể tách Huyền Tinh!"%minimum}
	return {"command":50049,"item":row[1],"currency":mode}

func command() -> int:
	if mode==REFINE:
		return REFINE
	return 50049 if mode else 50048

func complete():
	preview.clear()
	if mode!=-1:
		slots.clear()
	elif slots and stock.has(slots[0][1]):
		slots[0] = stock[slots[0][1]]
