extends RefCounted

const Core = preload("res://game/forge_core.gd")

var levels := {}
var stones := {}

func load_items(goods:Dictionary):
	for key in goods:
		var item:Dictionary = goods[key]
		if item.Category==0 and item.Genre==18 and item.DetailType==1 and int(item.ParticularType) in [1,114]:
			stones[int(key)] = item
			levels[int(item.Level)*2+int(item.BindType)] = int(key)

func combine(rows:Array,bound:bool) -> Dictionary:
	var bridge := Core.bridge()
	if not bridge:
		return script_combine(rows,bound)
	var actual:Dictionary = bridge.combine(levels,stones,rows,bound)
	if Core.mode=="native":
		return actual
	var expected := script_combine(rows,bound)
	Core.compare("crystals.combine",actual,expected)
	return expected

func script_combine(rows:Array,bound:bool) -> Dictionary:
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
var owner := 0
var products := []
var fee := 0
var refined_reset := false
var hidden := {}
var completed_gear := false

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
	# The original removes the bag icon before checking the fifteen input slots.
	hidden[row[1]] = true
	return "Túi Huyền Tinh đã đầy, không thể đặt thêm vào!"

func order(money:int,locked:int) -> Dictionary:
	var bridge := Core.bridge()
	if not bridge:
		return script_order(money,locked)
	var actual:Dictionary = bridge.crystal_order(levels,stones,{"mode":mode,"bound":bound,"minimum":minimum,
			"money":money,"locked":locked,"slots":slots})
	if Core.mode=="native":
		return actual
	var expected := script_order(money,locked)
	Core.compare("crystals.order",actual,expected)
	return expected

func script_order(money:int,locked:int) -> Dictionary:
	if mode:
		return split_order()
	var rows := selected()
	if not rows:
		return {"warning":"Hãy đặt vào Huyền Tinh!"}
	var quote := script_combine(rows,bound)
	if quote.fee<=0:
		return {"warning":"Hãy đặt vào tối thiểu 2 viên Huyền Tinh để tiến hành ghép!"}
	if (locked if bound else money)<quote.fee:
		return {"warning":("Bạc khóa" if bound else "Bạc")+" mang theo không đủ để ghép Huyền Tinh!"}
	return {"command":50048,"stones":rows.map(func(row):return row[1]),"currency":0 if bound else 1}

var stock := {}
var money := 0
var locked := 0

func sync(session:Dictionary):
	owner = session.get("local_id",0)
	money = session.money
	locked = session.locked
	stock = preload("res://game/bag_grid.gd").stock(session.goods,resources)
	for index in slots.keys():
		var before:Dictionary = slots[index]
		var row:Dictionary = stock.get(before[1],{})
		if not row or row[2]!=before[2] or not allowed(row):
			slots.erase(index)
			products.clear()
			fee = 0
		else:
			slots[index] = row
	if mode in [-1,-2] and not completed_gear:
		preview = split_stones(slots[0],resources,prices,ratio,mode==-1) if slots else []

static func identity(row:Dictionary) -> Array:
	return [row[1],row[2],row.get(11,-1),row.get(9,1),row[10],row.get(4,0)]

func current(intent:Dictionary,actor:int,goods:Array) -> bool:
	if actor!=owner or intent.owner!=owner or intent.mode!=mode:
		return false
	var live := preload("res://game/bag_grid.gd").stock(goods,resources)
	if intent.action=="add":
		var row:Dictionary = stock.get(intent.id,{})
		return row and live.has(intent.id) and identity(row)==intent.key and identity(live[intent.id])==intent.key and allowed(live[intent.id])
	if intent.action=="remove":
		return slots.has(intent.id) and identity(slots[intent.id])==intent.key
	if intent.action=="combine":
		if intent.keys!=selected().map(identity) or intent.bound!=bound:
			return false
		for row in selected():
			if not live.has(row[1]) or identity(live[row[1]])!=identity(row) or not allowed(live[row[1]]):
				return false
	return true

func remove(index:int):
	slots.erase(index)
	refined_reset = false
	completed_gear = false
	# The source handlers return early when the final input was removed.
	# Keep the quoted output visible. Orders still require real input slots.

func card(row:Dictionary,items:Dictionary,bag:Dictionary,index:int) -> Dictionary:
	var cell:Dictionary = bag.get("slots",{}).get(row.get(11,-1),{})
	if not cell or cell.source[1]!=row[1]:
		cell = {"icon":[],"source":row,"name":items[str(row[2])].Name,"id":row[2],"count":row.get(9,1)}
	var actions := []
	if index>=0 or allowed(row):
		var label := "Gỡ xuống" if mode==REFINE else "Tháo xuống"
		var action := {"op":"crystals","mode":mode,"owner":owner,"key":identity(row),
			"action":"remove" if index>=0 else "add","id":index if index>=0 else row[1]}
		actions.append({"label":label if index>=0 else "Đặt lên","intent":action})
	return {"cell":cell,"inspect":{"op":"inspect_item","row":row,"actions":actions}}

func product(item:Dictionary,id:int,count:int,binding:int,chance:="") -> Dictionary:
	var row := {1:-1,2:id,3:-1,4:0,7:0,9:count,10:binding,11:-1,12:100,13:int(item.get("Series",0))}
	return {"source":row,"id":id,"name":item.Name,"icon":[],"count":count,"chance":chance,"unbound":binding==0}

func quote_products(items:Dictionary,rows:Array):
	if mode==REFINE:
		var amount = quantity(slots[0]) if slots else null
		products = [product(items[STONE],int(STONE),0 if amount==null else amount,0)]
	elif mode:
		if not slots:
			return
		products.clear()
		var counts := {}
		for id in preview:
			counts[id] = counts.get(id,0)+1
		for id in counts:
			products.append(product(stones[id],id,counts[id],1))
	elif rows:
		var quote := combine(rows,bound)
		fee = quote.fee
		products.clear()
		if fee>0:
			for pair in [["low","lo"],["high","hi"]]:
				var id:int = quote[pair[0]]
				if stones.has(id):
					products.append(product(stones[id],id,1,int(bound),"%d%%"%quote[pair[1]]))

func view(items:Dictionary,bag:Dictionary={},icons:Dictionary={}) -> Dictionary:
	var rows := selected()
	var ids := rows.map(func(row):return row[1])
	var result := {"mode":mode,"owner":owner,"slots":{},"bag":{},"bound":bound,"capacity":bag.get("capacity",0),
		"enabled":mode!=REFINE or not slots.is_empty() or refined_reset,"keys":rows.map(identity)}
	for id in stock:
		var row:Dictionary = stock[id]
		var position:int = row.get(11,result.bag.size())
		result.capacity = maxi(result.capacity,position+1)
		if not ids.has(id) and not hidden.has(id):
			result.bag[position] = card(row,items,bag,-1)
	for index in slots:
		result.slots[index] = card(slots[index],items,bag,index)
	quote_products(items,rows)
	for entry in products:
		var item:Dictionary = items[str(entry.id)]
		entry.icon = icons.get(item.get("IconBundleDir","")+"/"+item.get("Icon",""),[])
	result.products = products
	result.fee = preload("res://game/tasks.gd").money(fee)
	return result

func split_stones(row:Dictionary,items:Dictionary,prices:Dictionary,percent:int,gear:bool) -> Array:
	var bridge := Core.bridge()
	if not bridge:
		return script_split_stones(row,items,prices,percent,gear)
	var actual:Array = bridge.split(levels,stones,row,items.get(str(row[2]),{}),prices,percent,gear)
	if Core.mode=="native":
		return actual
	var expected := script_split_stones(row,items,prices,percent,gear)
	Core.compare("crystals.split_stones",actual,expected)
	return expected

func script_split_stones(row:Dictionary,items:Dictionary,prices:Dictionary,percent:int,gear:bool) -> Array:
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

# Eligibility and the signed quantity are independent. Only null is ineligible.
static func refined(row:Dictionary,item:Dictionary,now:int) -> Variant:
	var bridge := Core.bridge()
	if not bridge:
		return script_refined(row,item,now)
	var expires:bool = int(item.get("DetailType",0))==17 and row.get(6)
	var expiry := preload("res://game/math/values.gd").milliseconds(row[6]) if expires else 0
	var actual:Variant = bridge.refined(row,item,now,expiry,expires)
	if Core.mode=="native":
		return actual
	var expected:Variant = script_refined(row,item,now)
	Core.compare("crystals.refined",actual,expected)
	return expected

static func script_refined(row:Dictionary,item:Dictionary,now:int) -> Variant:
	if not item.get("IsEquip",false) or row[4]>0:
		return null
	var cost := int(item.MakeCost)
	if item.DetailType==17:
		if not row.get(6):
			return int(cost/1000.0)
		var expiry := preload("res://game/math/values.gd").milliseconds(row[6])
		var days := floori((expiry-now)/86400000.0)
		if days<1:
			return null
		# Both the client and the server multiply as a signed 32-bit integer.
		var total := ((days*cost)<<32)>>32
		return int(total/30000.0)
	if not row.get(14) or not row[14].get(3) or row[10]==1 or item.Level<7 or cost<1000:
		return null
	return int(cost/1000.0)

func quantity(row:Dictionary) -> Variant:
	var now := preload("res://game/math/values.gd").milliseconds(Time.get_datetime_string_from_system(false))
	return refined(row,resources.get(str(row[2]),{}),now)

func allowed(row:Dictionary) -> bool:
	if mode==REFINE:
		return quantity(row)!=null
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
	completed_gear = false
	refined_reset = false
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
	if mode==-2 and stones[row[2]].Level<minimum:
		return {"warning":"Chỉ có Huyền Tinh cấp %d trở lên mới có thể tách!"%minimum}
	return {"command":50049,"item":row[1],"currency":mode}

func command() -> int:
	if mode==REFINE:
		return REFINE
	return 50049 if mode else 50048

func complete():
	preview.clear()
	products.clear()
	fee = 0
	refined_reset = mode==REFINE
	completed_gear = mode==-1
	if mode!=-1:
		slots.clear()
	elif slots and stock.has(slots[0][1]):
		slots[0] = stock[slots[0][1]]

# Separate windows share one panel. Only dismiss the requested one.
func accepts_window(window:Dictionary,visible:bool,enhancing:bool) -> bool:
	var target:int
	match window.name:
		"UICrystalStoneSynthesis": target = 0
		"UISplitEquipCrystalStones": target = -1
		"UISplitCrystalStone": target = -2
		"UIEquipRefineToFS": target = REFINE
		_: return false
	if not window.open:
		return visible and target==mode and target!=REFINE
	# The first two check the enhancement panel, even on a repeated request.
	if target in [0,-1]:
		return not enhancing
	return not visible or mode!=target
